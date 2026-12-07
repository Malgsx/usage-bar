#!/bin/bash
# Builds Usage Bar, installs it to /Applications, and registers a login
# LaunchAgent so it starts at login and relaunches if it ever crashes or is
# killed. Clicking Quit in the popover still quits it for good (until next login).
#
#   ./install.sh              build, install, enable the LaunchAgent, launch
#   ./install.sh --uninstall  remove the LaunchAgent and the app
set -euo pipefail
cd "$(dirname "$0")"

LABEL="dev.maljch.usagebar"
APP="/Applications/UsageBar.app"
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

stop_agent() {
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  pkill -x UsageBar 2>/dev/null || true
  sleep 1
}

if [[ "${1:-}" == "--uninstall" ]]; then
  stop_agent
  rm -f "$AGENT"
  rm -rf "$APP"
  for d in /opt/homebrew/bin /usr/local/bin "$HOME/.local/bin"; do
    [[ -f "$d/usagebar" ]] && grep -q "dev.maljch.usagebar" "$d/usagebar" && rm -f "$d/usagebar"
  done
  echo "Usage Bar removed."
  exit 0
fi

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
sleep 2
if pgrep -x UsageBar >/dev/null; then
  echo "Usage Bar is installed, running, and will start at login."
else
  echo "Usage Bar installed, but it is not running yet. Check: launchctl print $DOMAIN/$LABEL" >&2
  exit 1
fi
