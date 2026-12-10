# touchbar-flicker-fix

Keeps the Touch Bar on 2018–2019 MacBook Pros (e.g. MacBookPro15,1) out of the idle-dimmed
state in which a degraded Touch Bar flickers on its right-hand side.

A small user LaunchAgent uses the private `DFRBrightness.framework` (`DFRBrightnessClient`)
to hold the Touch Bar at full brightness while the display is awake and the session is unlocked.
No sudo, Accessibility permission or synthetic input events are needed.

## Status

`v1.0.0` is the first working version: it stops the flicker on AC power with the screen on.
It does not yet cover battery power or the screen being asleep or locked.

## Build and install (v1)

```sh
mkdir -p ~/Library/Application\ Support/KeepTouchBarAwake
clang -fobjc-arc -Wall -Wextra -Werror -O2 \
  -framework Foundation -framework CoreGraphics -framework IOKit \
  -o ~/Library/Application\ Support/KeepTouchBarAwake/keep-touchbar-awake src/main.m
cp launchd/com.ao.keep-touchbar-awake.plist ~/Library/LaunchAgents/
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/com.ao.keep-touchbar-awake.plist
```

## Uninstall

```sh
launchctl bootout "gui/$(id -u)/com.ao.keep-touchbar-awake"
rm -rf ~/Library/LaunchAgents/com.ao.keep-touchbar-awake.plist ~/Library/Application\ Support/KeepTouchBarAwake
```
