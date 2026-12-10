#!/bin/sh
# Integration check for the keep-awake agent. Run on the Touch Bar Mac itself, as the logged-in user.
# It blanks the display for a few seconds and simulates macOS dimming/turning off the Touch Bar,
# then checks the agent restores full brightness (tbState=2 dimStep=1) within 3 seconds.
# Cases that need an unlocked screen, or the lid closed, can't be scripted remotely; test those by hand.
set -u
cd "$(dirname "$0")/.."
TB=./build/tbctl
[ -x "$TB" ] || { echo "build tools first: make tools"; exit 2; }
pass=0; fail=0
expect_full() { # $1 = case name
  sleep 3
  s=$("$TB" state | sed 's/.*-> //')
  case "$s" in *"tbState=2 dimStep=1 "*) echo "PASS  $1  ($s)"; pass=$((pass+1));;
                *) echo "FAIL  $1  ($s)"; fail=$((fail+1));; esac
}
echo "== display awake (locked or unlocked)"
caffeinate -u -t 2; sleep 3
"$TB" dim 4 >/dev/null;  expect_full "awake: dimmed to step 4"
"$TB" off >/dev/null;    expect_full "awake: switched off"
echo "== display asleep"
pmset displaysleepnow; sleep 5
"$TB" dim 4 >/dev/null;  expect_full "asleep: dimmed to step 4"
"$TB" off >/dev/null;    expect_full "asleep: switched off"
# Never leave the Touch Bar in a flickering state, whatever the result.
"$TB" on >/dev/null; "$TB" dim 1 >/dev/null
echo "== $pass passed, $fail failed"
[ "$fail" -eq 0 ]
