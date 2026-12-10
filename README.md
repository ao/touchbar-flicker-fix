# touchbar-flicker-fix

Stops the flicker on the right-hand side of a degraded Touch Bar on 2018–2019 MacBook Pros
(tested on MacBookPro15,1, macOS 15.8). A small user LaunchAgent holds the Touch Bar at full
brightness whenever the Mac is awake. No sudo, Accessibility permission or synthetic input events.

## Why

macOS dims the Touch Bar a few seconds after you stop typing (dimming steps 2, 3, 4), and switches
it off when the screen sleeps. On an affected Touch Bar, **every state below full brightness
flickers**, including "off". Only full brightness (dimming step 1) is stable, so the agent holds it there:

- while you use the Mac, on AC and on battery;
- while the screen is asleep or locked (otherwise the bar flickers in the dark);
- except when the lid is closed, where it lets macOS turn the bar off.

It uses the private `DFRBrightness.framework` (`DFRBrightnessClient`): it restores full brightness
on every HID activity notification, on every Touch Bar display-state change, and on a 1-second timer.

Trade-off: the Touch Bar stays lit while the screen is off and the Mac is awake, which costs a little
battery and OLED wear. When the Mac fully sleeps the agent can't run, and the bar turns off.

## Install

```sh
git clone https://github.com/ao/touchbar-flicker-fix && cd touchbar-flicker-fix
./install.sh        # builds with clang, installs the binary and LaunchAgent, starts it
```

Needs the Xcode Command Line Tools (`xcode-select --install`). Re-run `./install.sh` to upgrade.

## Uninstall

```sh
./uninstall.sh
```

## Diagnose and test

```sh
make tools                     # build/tbctl and build/tbstate
build/tbstate >> tbstate.log   # log power, screen, lock and Touch Bar state changes (read-only)
build/tbctl state|on|off|dim N # read or set the Touch Bar state (N = dimming step 1-4)
make test                      # integration test: blanks the screen briefly, simulates dimming
```

## Versions

- `v2.0.0`: holds full brightness while the screen is asleep or locked too; skips a closed lid.
- `v1.0.0`: held full brightness only while the screen was awake and unlocked, so the bar still
  flickered on the lock screen and after the screen went to sleep (sooner on battery).
