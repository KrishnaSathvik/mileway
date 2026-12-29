#!/bin/bash
# Opens the built app in the iPhone simulator and takes a picture of each screen, light and dark.
# Usage: scripts/screenshots.sh <path to Mileway.app> <output folder> <simulator id> [part of a name]
# With LOOK=light or LOOK=dark only those are taken, so that two simulators can share the work.
set -euo pipefail
app="$1"; out="$2"; sim="$3"; only="${4:-}"; id=com.krishnasathvik.mileway
mkdir -p "$out"
xcrun simctl install "$sim" "$app"
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""
# No typing tips from iOS over the keyboard.
xcrun simctl spawn "$sim" defaults write com.apple.Preferences DidShowContinuousPathIntroduction -bool true || true

shot() { # name, light or dark, seconds to wait, launch arguments
  local name="$1" look="$2" wait="$3"; shift 3
  if [[ -n "$only" && "$name" != warmup && ! "$name" =~ $only ]]; then return; fi
  if [[ -n "${LOOK:-}" && "$name" != warmup && "$look" != "$LOOK" ]]; then return; fi
  xcrun simctl ui "$sim" appearance "$look"
  xcrun simctl terminate "$sim" $id 2>/dev/null || true
  xcrun simctl launch "$sim" $id -mwReset YES -AppleLanguages "(en-US)" -AppleLocale en_US "$@" >/dev/null
  sleep "$wait"
  # A slow Mac may not have drawn the screen yet: an empty one makes a very small file.
  local tries=0
  if ! xcrun simctl spawn "$sim" launchctl list | grep -c mileway > /dev/null; then
    echo "::error title=closed::$name closed by itself"; "$(dirname "$0")/why.sh" "$sim" "$@" || true
  fi
  while xcrun simctl io "$sim" screenshot "$out/$name.png" >/dev/null 2>&1; (( tries++ < 9 && $(stat -f %z "$out/$name.png" 2>/dev/null || echo 0) < 130000 )); do sleep 4; done
}
shot warmup "${LOOK:-light}" 25
rm -f "$out/warmup.png"
while read -r name wait open rest; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  for look in light dark; do shot "$name-$look" $look "$wait" -mwOpen "$open" $rest; done
done < scripts/screens.txt
