#!/bin/bash
# The app doesn't stay open: asks the phone's own log, macOS's crash reports and the debugger why. Used on the test Macs.
sim="$1"; id=com.krishnasathvik.mileway
xcrun simctl launch "$sim" $id -mwReset YES; sleep 20
xcrun simctl spawn "$sim" log show --last 3m --style compact --predicate 'eventMessage CONTAINS[c] "mileway" AND (eventMessage CONTAINS[c] "exit" OR eventMessage CONTAINS[c] "terminat" OR eventMessage CONTAINS[c] "crash" OR eventMessage CONTAINS[c] "watchdog")' 2>/dev/null | grep -E 'RBSProcessExitStatus' | cut -c1-400 | tail -2 | sed 's/^/::error title=log::/'
python3 "$(dirname "$0")/crash.py" 5
ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -5
pid=$(xcrun simctl launch --wait-for-debugger "$sim" $id -mwReset YES | awk '{print $NF}')
lldb --batch -p "$pid" -o 'process handle SIGSTOP -s false -n false' -o continue -k 'thread info' -k 'bt 45' > why.log 2>&1 & d=$!
for n in $(seq 24); do sleep 5; kill -0 $d 2>/dev/null || break; done
kill $d 2>/dev/null
grep -vE '^$' why.log | tail -75 | cut -c1-420
grep -E 'stop reason|frame #|Fatal|exited' why.log | cut -c1-330 | head -44 | paste -sd'~' - | sed 's/~/ %0A /g; s/^/::error title=debugger::/'

# Which part of the map's look does it? Opens the app without some parts and sees whether it stays open.
says=""
for out in none symbol line raster fill near-hills streets signs marks own symbol,line,raster,fill,background; do
  xcrun simctl terminate "$sim" $id 2>/dev/null
  xcrun simctl launch "$sim" $id -mwReset YES -mwWithout $out > /dev/null; sleep 9
  xcrun simctl spawn "$sim" launchctl list | grep -q mileway && says="$says $out:open" || says="$says $out:closed"
done
echo "::error title=parts::$says"
