#!/bin/sh
# Build and install (or upgrade) the keep-awake LaunchAgent for the current user. No sudo needed.
set -eu
cd "$(dirname "$0")"
LABEL=com.ao.keep-touchbar-awake
DOMAIN="gui/$(id -u)"
DIR="$HOME/Library/Application Support/KeepTouchBarAwake"
BIN="$DIR/keep-touchbar-awake"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

make build/keep-touchbar-awake
mkdir -p "$DIR" "$HOME/Library/LaunchAgents"
cp build/keep-touchbar-awake "$BIN.new" && mv -f "$BIN.new" "$BIN"
sed "s|__BINARY__|$BIN|" launchd/keep-touchbar-awake.plist.in > "$PLIST.new"

if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1 && cmp -s "$PLIST.new" "$PLIST"; then
  rm -f "$PLIST.new"
  launchctl kickstart -k "$DOMAIN/$LABEL"          # same plist: just restart on the new binary
else
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  i=0; while launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1 && [ $i -lt 25 ]; do sleep 0.2; i=$((i+1)); done
  mv -f "$PLIST.new" "$PLIST"
  launchctl bootstrap "$DOMAIN" "$PLIST"
fi
sleep 1
launchctl print "$DOMAIN/$LABEL" | grep -E "^\s*(state|pid) ="
