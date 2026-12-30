#!/bin/bash
# A thorough look: every page from top to bottom, also on the smallest iPhone, in the dark and with very large letters.
# After that: how fast the app opens, how much memory it holds, and whether saved things survive an update.
# Usage: scripts/audit.sh <built app> <output folder> <iPhone simulator> <small iPhone simulator> [part of a name] [audit-big or audit-big-1 to 4|audit-small|audit-pace]
set -uo pipefail
id=com.krishnasathvik.mileway
app="$1"; out="$(mkdir -p "$2"; cd "$2"; pwd)"; big="$3"; small="$4"; only="${5:-.}"; what="${6:-audit}"; here="$(cd "$(dirname "$0")/.."; pwd)"
walk() { # simulator, one test, copy of the build
  xcodebuild test-without-building -project Mileway.xcodeproj -scheme Mileway -destination "id=$1" -only-testing:"MilewayUITests/AuditTests/$2" -derivedDataPath "$3" 2>&1 | grep -E "error:|Test Case.*(passed|failed)|average|Typed" | cut -c1-500
}
start=$SECONDS
pages() { # simulator, list, mark at the end of the names, more switches
  local list left; list="$(mktemp)"; left="$(mktemp)"; grep -E "^($only)" "$2" > "$list"
  # audit-big-1 to audit-big-4 each take a quarter of the pages.
  [[ "$what" =~ big-([1-4])$ ]] && { awk -v n="${BASH_REMATCH[1]}" 'NR % 4 == n % 4' "$list" > "$left"; cp "$left" "$list"; }
  local wait=5 name most open rest n last file tries; [[ "$(uname -m)" == arm64 ]] || wait=11
  xcrun simctl install "$1" "$app"
  while read -r name most rest <&3; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    (( SECONDS - start < 58 * 60 )) || { echo "No time left for $name"; continue; }
    last=
    for (( n = 1; n <= most; n++ )); do
      file="$out/$name-$n$3.png"; tries=0
      xcrun simctl terminate "$1" $id 2> /dev/null
      xcrun simctl launch "$1" $id -mwReset YES -AppleLanguages "(en-US)" -AppleLocale en_US -mwDown $((n - 1)) -mwOpen $rest ${4:-} > /dev/null || { echo "$name did not open"; continue; }
      sleep $((wait + (n + 1) / 2)); [[ "$rest" != map* && "$rest" != atlas* && "$rest" != follow* ]] || sleep $wait
      while xcrun simctl io "$1" screenshot "$file" > /dev/null 2>&1; (( tries++ < 5 && $(stat -f %z "$file" 2> /dev/null || echo 0) < 60000 )); do sleep 4; done
      xcrun simctl spawn "$1" launchctl list | grep -c mileway > /dev/null || echo "::error title=closed::$name $n closed by itself"
      if [[ -n "$last" ]] && cmp -s "$last" "$file"; then rm "$file"; break; fi
      last="$file"
      # Into the log at once, so that nothing is lost when a slow Mac runs out of time.
      sips -Z 1250 -s format jpeg -s formatOptions 55 "$file" --out "$file.jpg" > /dev/null && base64 -b 3000 -i "$file.jpg" | sed "s/^/ONE:$name-$n$3:/"; rm -f "$file.jpg"
    done
  done 3< "$list"
}
for s in "$big" "$small"; do xcrun simctl bootstatus "$s" -b > /dev/null; xcrun simctl status_bar "$s" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3; done
if [[ "$what" != audit-pace ]]; then
  [[ "$what" == audit-big* ]] || {
    xcrun simctl ui "$small" appearance dark
    { pages "$small" "$here/scripts/audit-small.txt" -se-dark
      xcrun simctl ui "$small" appearance light
      only="(welcome|hint|I-90-[1456]|disc|city|compare-r|saved|here|settings|ways|atlas|follow |search)"; pages "$small" "$here/scripts/audit-small.txt" -se-huge "-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL"; } & other=$!
  }
  [[ "$what" == audit-small ]] || pages "$big" "$here/scripts/audit-pages.txt" ""
  [[ "$what" == audit-big* ]] || wait $other
fi
[[ "$what" == audit || "$what" == audit-pace ]] || exit 0
[[ "$only" == . ]] || exit 0
export TEST_RUNNER_AUDIT_PACE=yes
echo "How long it takes to open:"; walk "$big" testOpeningTime build
echo "Memory during a long visit, in MB:"
memory() { while sleep 5; do p=$(pgrep -f "Mileway.app/Mileway( |$)" | head -1); [ -n "$p" ] && ps -o rss= -p "$p" | awk '{printf "%d ", $1/1024}'; done; }
memory > "$out/memory.txt" & watch=$!
walk "$big" testLongVisit build; kill $watch; echo "MEMORY visit $(cat "$out/memory.txt")"
python3 "$here/scripts/crash.py" 8
memory > "$out/memory.txt" & watch=$!
walk "$big" testLongDrive build; kill $watch; echo "MEMORY drive $(cat "$out/memory.txt")"; rm -f "$out/memory.txt"
python3 "$here/scripts/crash.py" 8
echo "Saved things, over an update:"; walk "$big" testLeaveThings build
plist="$app/Info.plist"; /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 2" -c "Set :CFBundleShortVersionString 1.0.1" "$plist"
xcrun simctl install "$big" "$app"; xcrun simctl listapps "$big" | plutil -convert json -o - - | jq -r '.["com.krishnasathvik.mileway"].CFBundleVersion'
walk "$big" testThingsAreStillThere build
