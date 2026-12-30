#!/bin/bash
# Opens the built app in the iPhone simulator and takes a picture of each screen, light and dark.
# Usage: scripts/screenshots.sh <path to Mileway.app> <output folder> <simulator id> [part of a name]
# With LOOK=light or LOOK=dark only those are taken, so that two simulators can share the work.
set -euo pipefail
app="$1"; out="$2"; sim="$3"; only="${4:-}"; id=com.krishnasathvik.mileway
mkdir -p "$out"
xcrun simctl install "$sim" "$app"
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""

shot() { # name, light or dark, seconds to wait, launch arguments
  local name="$1" look="$2" wait="$3"; shift 3
  # GitHub stops a job after 100 minutes, and then nothing is left. Better a few pictures less.
  (( SECONDS < 60 * 60 )) || { echo "No time left for $name"; return; }
  if [[ -n "$only" && "$name" != warmup && ! "$name" =~ $only ]]; then return; fi
  if [[ -n "${LOOK:-}" && "$name" != warmup && "$look" != "$LOOK" ]]; then return; fi
  xcrun simctl ui "$sim" appearance "$look"
  xcrun simctl terminate "$sim" $id 2>/dev/null || true
  xcrun simctl launch "$sim" $id -mwReset YES -AppleLanguages "(en-US)" -AppleLocale en_US "$@" >/dev/null
  # The older Macs draw much more slowly.
  [[ "$(uname -m)" == arm64 ]] || wait=$(( wait * 5 / 2 + 6 ))
  sleep "$wait"
  # A slow Mac may not have drawn the screen yet: an empty one makes a very small file.
  local tries=0
  if ! xcrun simctl spawn "$sim" launchctl list | grep -c mileway > /dev/null; then
    echo "::error title=closed::$name closed by itself"; "$(dirname "$0")/why.sh" "$sim" "$@" || true
  fi
  while xcrun simctl io "$sim" screenshot "$out/$name.png" >/dev/null 2>&1; (( tries++ < 9 && $(stat -f %z "$out/$name.png" 2>/dev/null || echo 0) < 95000 )); do sleep 4; done
}
shot warmup "${LOOK:-light}" 25
rm -f "$out/warmup.png"
while read -r name wait open rest; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  for look in light dark; do shot "$name-$look" $look "$wait" -mwOpen "$open" $rest; done
done < scripts/screens.txt
# A look at the largest letters, for people who need them. Only for checking.
if [[ "${LOOK:-light}" == light ]]; then
  xcrun simctl ui "$sim" content_size accessibility-large || true
  shot 90-large-atlas-light light 7 -mwOpen atlas -mwPart I-70
  shot 91-large-road-light light 7 -mwOpen road -mwPart I-70
  shot 92-large-follow-light light 14 -mwOpen follow -mwPart I-70 -mwAt 428
  shot 93-large-here-light light 9 -mwOpen here -mwAt W106.0288,39.6451,234
  shot 94-large-compare-light light 7 -mwOpen compare -mwPart I-70/I-80
  shot 95-large-saved-light light 7 -mwOpen saved -mwExample YES
  shot 96-large-explained-light light 7 -mwOpen city -mwPart denver -mwAt 7
  shot 97-large-hint-light light 7 -mwOpen atlas -mwAt hint
  shot 98-large-welcome-light light 6 -mwOpen welcome
  shot 99-large-discover-light light 7 -mwOpen discover
  xcrun simctl ui "$sim" content_size large || true
fi
