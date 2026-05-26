#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HERMES_REPO_URL="${HERMES_REPO_URL:-https://github.com/NousResearch/hermes-agent.git}"
HERMES_REF="${HERMES_REF:-main}"
SRC_DIR="${HERMES_SRC_DIR:-$ROOT_DIR/vendor/hermes-agent}"
VENV_DIR="${HERMES_VENV_DIR:-$SRC_DIR/venv}"
HERMES_MODEL_PROVIDER="${HERMES_MODEL_PROVIDER:-}"
HERMES_MODEL_ID="${HERMES_MODEL_ID:-gemini-3.1-flash-lite}"
SKIP_BROWSER=0
UPDATE_EXISTING=0

usage() {
  cat <<'EOF'
Usage: ./setup.sh [options]

Options:
  --skip-browser   Skip Playwright Chromium installation
  --update         Update an existing Hermes checkout in the source directory
  --ref <ref>      Git branch, tag, or commit to check out (default: main)
  --help           Show this help message

Environment overrides:
  HERMES_REPO_URL  Source repo URL
  HERMES_REF       Branch, tag, or commit to check out
  HERMES_SRC_DIR   Where Hermes source should live
  HERMES_VENV_DIR  Where the Python virtualenv should live
  HERMES_MODEL_PROVIDER  Optional provider to configure automatically
  HERMES_MODEL_ID   Model id to set when auto-configuring a provider
EOF
}

log() {
  printf '\n==> %s\n' "$1"
}

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

ensure_path_in_shell_rc() {
  local shell_name rc_file path_line
  shell_name="$(basename "${SHELL:-}")"
  path_line='export PATH="$HOME/.local/bin:$PATH"'

  case "$shell_name" in
    zsh)
      rc_file="$HOME/.zshrc"
      ;;
    bash)
      rc_file="$HOME/.bashrc"
      ;;
    *)
      return 0
      ;;
  esac

  touch "$rc_file"
  if ! grep -Fqx "$path_line" "$rc_file"; then
    printf '\n%s\n' "$path_line" >>"$rc_file"
  fi
}

upsert_env_line() {
  local env_file="$1"
  local key="$2"
  local value="$3"

  touch "$env_file"
  if grep -q "^${key}=" "$env_file"; then
    perl -0pi -e "s#^${key}=.*#${key}=${value}#m" "$env_file"
  else
    printf '%s=%s\n' "$key" "$value" >>"$env_file"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-browser)
      SKIP_BROWSER=1
      shift
      ;;
    --update)
      UPDATE_EXISTING=1
      shift
      ;;
    --ref)
      HERMES_REF="${2:-}"
      if [[ -z "$HERMES_REF" ]]; then
        echo "--ref requires a value" >&2
        exit 1
      fi
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

need_cmd git
need_cmd uv
need_cmd npm

mkdir -p "$(dirname "$SRC_DIR")"

if [[ -d "$SRC_DIR/.git" ]]; then
  if [[ "$UPDATE_EXISTING" -eq 1 ]]; then
    log "Updating Hermes source in $SRC_DIR"
    git -C "$SRC_DIR" fetch origin
    git -C "$SRC_DIR" checkout "$HERMES_REF"
    git -C "$SRC_DIR" pull --ff-only origin "$HERMES_REF"
  else
    log "Using existing Hermes source in $SRC_DIR"
  fi
else
  log "Cloning Hermes source into $SRC_DIR"
  git clone --depth 1 --branch "$HERMES_REF" "$HERMES_REPO_URL" "$SRC_DIR"
fi

log "Creating Python virtual environment in $VENV_DIR"
uv venv "$VENV_DIR" --python 3.11

log "Installing Hermes Python package"
uv pip install --python "$VENV_DIR/bin/python" -e "${SRC_DIR}[all,dev]"

log "Installing Hermes Node dependencies"
npm install --prefix "$SRC_DIR"

if [[ "$SKIP_BROWSER" -eq 0 ]]; then
  log "Installing Playwright Chromium"
  (cd "$SRC_DIR" && npx playwright install chromium)
fi

log "Creating Hermes home directories"
mkdir -p "$HOME/.hermes"/{cron,sessions,logs,memories,skills} "$HOME/.local/bin"
touch "$HOME/.hermes/.env"

log "Ensuring ~/.local/bin is on PATH for future shells"
ensure_path_in_shell_rc

log "Linking hermes CLI into ~/.local/bin"
ln -sf "$VENV_DIR/bin/hermes" "$HOME/.local/bin/hermes"

if [[ -n "${GOOGLE_API_KEY:-}" || -n "${GEMINI_API_KEY:-}" ]]; then
  log "Configuring Hermes for Google Gemini"
  GEMINI_KEY="${GOOGLE_API_KEY:-${GEMINI_API_KEY:-}}"
  upsert_env_line "$HOME/.hermes/.env" "GOOGLE_API_KEY" "$GEMINI_KEY"
  "$HOME/.local/bin/hermes" config set model.provider gemini
  "$HOME/.local/bin/hermes" config set model.base_url https://generativelanguage.googleapis.com/v1beta
  "$HOME/.local/bin/hermes" config set model.default "$HERMES_MODEL_ID"
elif [[ "$HERMES_MODEL_PROVIDER" == "gemini" ]]; then
  log "Gemini provider requested, but GOOGLE_API_KEY / GEMINI_API_KEY was not set"
  echo "Set GOOGLE_API_KEY or GEMINI_API_KEY before running setup.sh." >&2
fi

log "Running Hermes doctor auto-fix"
"$HOME/.local/bin/hermes" doctor --fix || true

log "Hermes version"
"$HOME/.local/bin/hermes" version

cat <<EOF

Setup complete.

Hermes source: $SRC_DIR
Virtualenv:    $VENV_DIR
CLI link:      $HOME/.local/bin/hermes

Next step:
  source ~/.zshrc && hermes chat

Optional:
  ./setup.sh --update     Refresh the existing Hermes checkout
  ./setup.sh --skip-browser
EOF
