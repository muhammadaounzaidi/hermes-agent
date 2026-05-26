# Hermes Bootstrap

Clone this repo and run one file to install Hermes Agent locally while keeping the upstream Hermes source in a separate directory.

## Quick Start

```bash
export GOOGLE_API_KEY=your_gemini_key
./setup.sh
source ~/.zshrc
hermes chat
```

That script will:

- clone the official Hermes repo into `vendor/hermes-agent/`
- create a Python 3.11 virtualenv in `vendor/hermes-agent/venv/`
- install Hermes with the full dev extras
- install the Node/browser dependencies
- link `hermes` into `~/.local/bin/hermes`
- run `hermes doctor --fix`
- auto-configure Gemini if `GOOGLE_API_KEY` or `GEMINI_API_KEY` is already set

## Commands To Run

Fresh install:

```bash
git clone <your-repo-url>
cd hermes-agent
export GOOGLE_API_KEY=your_gemini_key
./setup.sh
source ~/.zshrc
hermes chat
```

Update Hermes later:

```bash
./setup.sh --update
source ~/.zshrc
```

Run Hermes directly if your shell has not reloaded yet:

```bash
~/.local/bin/hermes chat
```

## Resulting Layout

```text
.
├── setup.sh
└── vendor/
    └── hermes-agent/
        └── venv/
```

## Useful Options

```bash
./setup.sh --skip-browser
./setup.sh --update
./setup.sh --ref v0.14.0
```

Environment overrides:

- `HERMES_REPO_URL`
- `HERMES_REF`
- `HERMES_SRC_DIR`
- `HERMES_VENV_DIR`
- `HERMES_MODEL_ID`
- `HERMES_MODEL_PROVIDER`

## Gemini Setup

Hermes’ official Gemini guide says the native provider accepts either `GOOGLE_API_KEY` or `GEMINI_API_KEY`. This bootstrap script detects either one and configures:

- `model.provider: gemini`
- `model.base_url: https://generativelanguage.googleapis.com/v1beta`
- `model.default: gemini-3.1-flash-lite` by default

You can override the model id:

```bash
export GOOGLE_API_KEY=your_gemini_key
export HERMES_MODEL_ID=gemini-2.5-pro
./setup.sh
```

You can also switch models later:

```bash
hermes config edit
```

Current recommended value in `~/.hermes/config.yaml`:

```yaml
model:
  provider: gemini
  base_url: https://generativelanguage.googleapis.com/v1beta
  default: gemini-3.1-flash-lite
```

## WhatsApp Setup

Pair WhatsApp:

```bash
hermes whatsapp
```

The wizard will show a QR code. Scan it with the WhatsApp account you want Hermes to use.

For self-chat mode, keep this in `~/.hermes/.env`:

```bash
WHATSAPP_ENABLED=true
WHATSAPP_MODE=self-chat
WHATSAPP_ALLOWED_USERS=923044403663
```

For bot mode on a dedicated number:

```bash
WHATSAPP_ENABLED=true
WHATSAPP_MODE=bot
WHATSAPP_ALLOWED_USERS=923044403663
```

If you only want WhatsApp, remove old Telegram and Slack tokens from `~/.hermes/.env` so the gateway does not try those platforms too.

Start the WhatsApp gateway:

```bash
hermes gateway
```

Reset WhatsApp pairing from scratch:

```bash
rm -rf ~/.hermes/platforms/whatsapp
hermes whatsapp
```

## After Setup

Run:

```bash
hermes chat
```

If you did not export a Gemini key before setup, then run `hermes setup` or `hermes model` afterward to choose and configure a provider manually.
