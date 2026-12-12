#!/bin/bash
# Builds Usage Bar, installs it to /Applications, registers a login LaunchAgent,
# and opens it in your macOS menu bar. Clicking Quit in the popover still quits
# it for good (until next login).
#
# One-line install (no git clone needed):
#   curl -fsSL https://raw.githubusercontent.com/Malgsx/usage-bar/main/install.sh | bash
#
# Local repo usage:
#   ./install.sh              build, install, enable the LaunchAgent, launch & open
#   ./install.sh --uninstall  remove the LaunchAgent, CLI, and app
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Usage Bar requires macOS." >&2
  exit 1
fi

LABEL="dev.maljch.usagebar"
APP="/Applications/UsageBar.app"
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
MARKER="$HOME/Library/Caches/$LABEL/show-on-launch"
DOMAIN="gui/$(id -u)"
REPO="${USAGEBAR_REPO:-Malgsx/usage-bar}"
REF="${USAGEBAR_REF:-main}"

stop_agent() {
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  pkill -x UsageBar 2>/dev/null || true
  sleep 1
}

if [[ "${1:-}" == "--uninstall" ]]; then
  stop_agent
  rm -f "$AGENT" "$MARKER"
  rm -rf "$APP"
  for d in /opt/homebrew/bin /usr/local/bin "$HOME/.local/bin"; do
    [[ -f "$d/usagebar" ]] && grep -q "dev.maljch.usagebar" "$d/usagebar" && rm -f "$d/usagebar"
  done
  echo "Usage Bar removed."
  exit 0
fi

if ! xcode-select -p >/dev/null 2>&1 || ! command -v swiftc >/dev/null 2>&1; then
  echo "Xcode Command Line Tools are required to build Usage Bar (full Xcode is not needed)." >&2
  echo "Run: xcode-select --install" >&2
  echo "Once installed, re-run this installer." >&2
  exit 1
fi

TMP_DIR=""
cleanup() {
  [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]] && rm -rf "$TMP_DIR"
}
trap cleanup EXIT

SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/build.sh" && -d "$SCRIPT_DIR/Sources" ]]; then
  SRC_DIR="$SCRIPT_DIR"
else
  TMP_DIR="$(mktemp -d)"
  SRC_DIR="$TMP_DIR"
  echo "Downloading Usage Bar ($REPO@$REF)..."
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/$REF.tar.gz" \
    | tar -xzf - -C "$SRC_DIR" --strip-components=1
fi

cd "$SRC_DIR"
echo "Building Usage Bar..."
./build.sh
stop_agent

rm -rf "$APP"
cp -R UsageBar.app "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
# Register the usagebar:// URL scheme with LaunchServices
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" 2>/dev/null || true

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$APP/Contents/MacOS/UsageBar</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <dict>
    <key>SuccessfulExit</key>
    <false/>
  </dict>
  <key>ThrottleInterval</key>
  <integer>10</integer>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
</dict>
</plist>
PLIST

# Pop open in the menu bar immediately after launch
mkdir -p "$(dirname "$MARKER")"
touch "$MARKER"

launchctl bootstrap "$DOMAIN" "$AGENT"

# Install the `usagebar` command into the first writable folder on PATH
CLI_DIR=""
for d in /opt/homebrew/bin /usr/local/bin "$HOME/.local/bin"; do
  if [[ -d "$d" && -w "$d" ]]; then CLI_DIR="$d"; break; fi
done
if [[ -z "$CLI_DIR" ]]; then
  CLI_DIR="$HOME/.local/bin"
  mkdir -p "$CLI_DIR"
fi
cp bin/usagebar "$CLI_DIR/usagebar"
chmod +x "$CLI_DIR/usagebar"
echo "Installed the usagebar command to $CLI_DIR/usagebar"
case ":$PATH:" in
  *":$CLI_DIR:"*) ;;
  *) echo "Add it to your PATH: echo 'export PATH=\"$CLI_DIR:\$PATH\"' >> ~/.zshrc && source ~/.zshrc" ;;
esac

for _ in $(seq 1 25); do
  pgrep -x UsageBar >/dev/null && break
  sleep 0.2
done

if pgrep -x UsageBar >/dev/null; then
  echo "Usage Bar is installed, running in your menu bar, and will start at login."
else
  rm -f "$MARKER"
  echo "Usage Bar installed, but it is not running yet. Check: launchctl print $DOMAIN/$LABEL" >&2
  exit 1
fi
