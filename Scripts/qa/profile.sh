#!/bin/bash
# profile.sh <udid> <name> '<launch arguments>' '<transition script>' [seconds] [top]
#
# What the main thread spends its time on during one walk (Performance Guide, section 24, step 3 of the
# loop: the cause comes from a profile). Launches the app with the transition stopwatch holding at its
# first step (`-transitionProbeHold`), starts `sample` at the moment the stopwatch says it is ready, so
# the launch and the warm-ups are not in the profile, and prints the summary (`samplesum.py`).
#
#   QA_OUT=/tmp/al-islam-qa Scripts/qa/profile.sh <udid> switch '-launchTabQuran -quranListMode -lastRead 18:1' \
#       'wait:1;m:a:mode;wait:2;m:b:mode;wait:2;m:c:mode;wait:2;m:d:mode' 12
#
# The sample is kept as $QA_OUT/samples/<name>.txt (the whole call tree; `samplesum.py <file> 40
# --from <symbol part>` reads one subtree of it) and the stopwatch's own lines are printed under the
# summary. Sampling costs the app some speed: read the shares, not the milliseconds.
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
here="$(cd "$(dirname "$0")" && pwd)"
udid="${1:?usage: profile.sh <udid> <name> '<launch arguments>' '<script>' [seconds] [top]}"
name="${2:?name}"
args="$3"
script="${4:?script}"
seconds="${5:-10}"
top="${6:-25}"
bid="${QA_BUNDLE_ID:-com.Quran.Elmallah.Islamic-Pillars}"
out="${QA_OUT:-/tmp/al-islam-qa}"
mkdir -p "$out/samples"
container="$(xcrun simctl get_app_container "$udid" "$bid" data 2>/dev/null)"
[ -z "$container" ] && { echo "the app is not installed on $udid"; exit 1; }
result="$container/tmp/transitionprobe.txt"

xcrun simctl terminate "$udid" "$bid" >/dev/null 2>&1
rm -f "$result"
sleep 1
launched="$(eval "xcrun simctl launch \"$udid\" \"$bid\" -skipNotificationPrompt -travelingMode 0 $args $QA_EXTRA_ARGS -transitionProbe \"$script\" -transitionProbeHold 2 -transitionProbeLabel \"$name.\" -transitionProbeExit" 2>&1)"
pid="${launched##*: }"
case "$pid" in ''|*[!0-9]*) echo "launch failed: $launched"; exit 1 ;; esac
waited=0
while ! grep -q "TRANSITIONS READY" "$result" 2>/dev/null && [ "$waited" -lt 600 ]; do sleep 0.1; waited=$((waited + 1)); done
grep -q "TRANSITIONS READY" "$result" 2>/dev/null || { echo "the stopwatch never said READY"; exit 1; }
sample "$pid" "$seconds" 1 -file "$out/samples/$name.txt" >/dev/null 2>&1
python3 "$here/samplesum.py" "$out/samples/$name.txt" "$top"
echo
grep "^TRANSITION " "$result" 2>/dev/null
xcrun simctl terminate "$udid" "$bid" >/dev/null 2>&1
echo "sample: $out/samples/$name.txt"
