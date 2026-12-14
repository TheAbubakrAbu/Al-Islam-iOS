#!/bin/bash
# transitions.sh <udid> [screens file] [runs]: the transition stopwatch over a list of walks.
#
# One cold launch per line of the screens file (default transition-screens.txt,
# `name|launch arguments|script`), each with `-transitionProbe '<script>'`, which walks the script and
# writes one TRANSITION line for every step marked `m:<name>:<step>` (see TransitionProbe in
# iPhone/Helpers/System/StressWalker.swift for the fields and the steps). The lines go to
# $QA_OUT/transitions-<tag>.txt (QA_TAG, default "run") and to the terminal, each launch under a
# `# <name> load=<the Mac's one-minute load>` line.
#
#   QA_OUT=/tmp/al-islam-qa Scripts/qa/transitions.sh <udid>               # every walk once
#   QA_ONLY='^tabs' Scripts/qa/transitions.sh <udid> "" 3                   # matching names, 3 runs each
#
# Compare `main` (main-thread CPU ms the action cost) between two builds: it is the number a busy Mac
# moves least. `worst` (the longest gap between two frames) is the freeze a person sees, and it is
# only worth reading from a run made with the Mac quiet. The app must be an optimized build that
# still carries the DEBUG probes (README).
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
here="$(cd "$(dirname "$0")" && pwd)"
udid="${1:?usage: transitions.sh <udid> [screens file] [runs]}"
screens="${2:-$here/transition-screens.txt}"
[ -z "$screens" ] && screens="$here/transition-screens.txt"
runs="${3:-1}"
bid="${QA_BUNDLE_ID:-com.Quran.Elmallah.Islamic-Pillars}"
out="${QA_OUT:-/tmp/al-islam-qa}"
tag="${QA_TAG:-run}"
mkdir -p "$out"
report="$out/transitions-$tag.txt"
: > "$report"

container="$(xcrun simctl get_app_container "$udid" "$bid" data 2>/dev/null)"
[ -z "$container" ] && { echo "the app is not installed on $udid"; exit 1; }
result="$container/tmp/transitionprobe.txt"

while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|\#*) continue ;; esac
    name="${line%%|*}"
    rest="${line#*|}"
    args="${rest%%|*}"
    script="${rest#*|}"
    [ -n "$QA_ONLY" ] && ! echo "$name" | grep -qE "$QA_ONLY" && continue
    for run in $(seq 1 "$runs"); do
        xcrun simctl terminate "$udid" "$bid" >/dev/null 2>&1
        rm -f "$result"
        sleep 1
        load="$(sysctl -n vm.loadavg | awk '{print $2}')"
        # eval: the screens file quotes arguments that hold spaces
        eval "xcrun simctl launch \"$udid\" \"$bid\" -skipNotificationPrompt -travelingMode 0 $args $QA_EXTRA_ARGS -transitionProbe \"$script\" -transitionProbeLabel \"$name.\" -transitionProbeExit" >/dev/null 2>&1
        waited=0
        while ! grep -q "TRANSITIONS DONE" "$result" 2>/dev/null && [ "$waited" -lt "${QA_TRANSITION_TIMEOUT:-240}" ]; do sleep 1; waited=$((waited + 1)); done
        echo "# $name load=$load" | tee -a "$report"
        if [ -s "$result" ]; then
            grep "^TRANSITION " "$result" | tee -a "$report"
            grep -q "TRANSITIONS DONE" "$result" || echo "TRANSITION name=$name.TIMEOUT after ${waited}s" | tee -a "$report"
        else
            echo "TRANSITION name=$name.TIMEOUT after ${waited}s" | tee -a "$report"
        fi
    done
done < "$screens"
xcrun simctl terminate "$udid" "$bid" >/dev/null 2>&1
echo "report: $report"
