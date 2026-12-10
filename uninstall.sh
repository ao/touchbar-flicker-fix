#!/bin/sh
# Stop and remove the keep-awake LaunchAgent.
set -u
LABEL=com.ao.keep-touchbar-awake
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
rm -rf "$HOME/Library/Application Support/KeepTouchBarAwake"
echo "removed $LABEL"
