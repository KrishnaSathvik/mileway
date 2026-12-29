#!/bin/bash
# A thorough look: every page from top to bottom, also on the smallest iPhone, in the dark and with very large letters.
# After that: how fast the app opens, how much memory it holds, and whether saved things survive an update.
# Usage: scripts/audit.sh <built app> <output folder> <iPhone simulator> <small iPhone simulator> [part of a name] [audit-big or audit-big-1 to 4|audit-small|audit-pace]
set -uo pipefail
app="$1"; out="$(mkdir -p "$2"; cd "$2"; pwd)"; big="$3"; small="$4"; only="${5:-.}"; what="${6:-audit}"; here="$(cd "$(dirname "$0")/.."; pwd)"
walk() { # simulator, one test, copy of the build
  xcodebuild test-without-building -project Mileway.xcodeproj -scheme Mileway -destination "id=$1" -only-testing:"MilewayUITests/AuditTests/$2" -derivedDataPath "$3" 2>&1 | grep -E "error:|Test Case.*(passed|failed)|average|Typed" | cut -c1-500
}
start=$SECONDS
pages() { # simulator, list, mark at the end of the names, copy of the build, more switches
  local list left try; list="$(mktemp)"; left="$(mktemp)"; grep -E "^($only)" "$2" > "$list"
  # audit-big-1 to audit-big-4 each take a quarter of the pages.
  [[ "$what" =~ big-([1-4])$ ]] && { awk -v n="${BASH_REMATCH[1]}" 'NR % 4 == n % 4' "$list" > "$left"; cp "$left" "$list"; }
  # A slow simulator gives up now and then. Then the pages that are missing are tried again.
  for try in 1 2 3 4 5; do
    while read -r name rest; do [[ -e "$out/$name-1$3.png" ]] || echo "$name $rest"; done < "$list" > "$left"
    local minutes=$(( 72 - (SECONDS - start) / 60 ))
    [[ -s "$left" && $minutes -gt 3 ]] || break
    [[ $try == 1 ]] || { echo "Again, $(wc -l < "$left") pages left"; xcrun simctl shutdown "$1"; xcrun simctl bootstatus "$1" -b > /dev/null; }
    TEST_RUNNER_AUDIT_MINUTES=$minutes TEST_RUNNER_AUDIT_LIST="$left" TEST_RUNNER_AUDIT_OUT="$out" TEST_RUNNER_AUDIT_MARK="$3" TEST_RUNNER_AUDIT_MORE="${5:-}" walk "$1" testEveryPage "$4"
  done
}
for s in "$big" "$small"; do xcrun simctl bootstatus "$s" -b > /dev/null; xcrun simctl status_bar "$s" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3; done
if [[ "$what" != audit-pace ]]; then
  [[ "$what" == audit-big* ]] || {
    cp -Rc build build-small 2> /dev/null || cp -R build build-small
    xcrun simctl ui "$small" appearance dark
    { pages "$small" "$here/scripts/audit-small.txt" -se-dark build-small
      xcrun simctl ui "$small" appearance light
      only="(I-90-[1456]|disc|city|compare-r|saved|here|settings|ways|atlas|follow |search)"; pages "$small" "$here/scripts/audit-small.txt" -se-huge build-small "-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL"; } > "$out/small.txt" 2>&1 & other=$!
  }
  [[ "$what" == audit-small ]] || pages "$big" "$here/scripts/audit-pages.txt" "" build
  [[ "$what" == audit-big* ]] || { wait $other; cat "$out/small.txt"; }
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
