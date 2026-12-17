#!/bin/zsh
# perf-gate.sh <udid> ['<name regex>'] [runs]: did a round make a screen slower? (Performance Guide,
# section 24, M9.)
#
# Re-runs the transition walks and the scroll screens whose names match the regex (every one when it
# is left out), three runs each, and compares each step's median main-thread time with the stored
# scoreboard, Scripts/qa/perf-baseline.txt. Prints only what moved beyond the run-to-run noise and
# exits 1 when anything got slower.
#
#   Scripts/qa/perf-gate.sh <udid> '^(quran-open|quran-page)'      # the walks and screens a round touched
#   Scripts/qa/perf-gate.sh <udid>                                 # everything, about 100 minutes
#   Scripts/qa/perf-gate.sh --store <udid> ['<regex>']             # accept this run as the new baseline
#
# The rule it serves: a round that changes a screen re-runs that screen's lines before it closes.
# The app on the simulator must be the OPTIMIZED build that keeps the DEBUG probes (README), on the
# iPhone 17 Pro simulator, with the Mac quiet: a build beside a run doubles every number, and the
# baseline was taken on a quiet Mac. Lines land in $QA_OUT (default /tmp/al-islam-qa) as
# transitions-gate.txt and scroll-gate.txt. QA_SKIP_SCROLL=1 or QA_SKIP_TRANSITIONS=1 leaves a half out.
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
HERE=${0:A:h}
mode=check
if [[ $1 == --store ]]; then mode=store; shift; fi
udid=${1:?usage: perf-gate.sh [--store] <udid> ['<name regex>'] [runs]}
only=${2:-.}
runs=${3:-3}
export QA_OUT=${QA_OUT:-/tmp/al-islam-qa}
mkdir -p $QA_OUT

quiet() { # wait for the one-minute load to fall under QA_QUIET (default 8), three minutes at most
  local n=0
  while (( $(sysctl -n vm.loadavg | awk -v q=${QA_QUIET:-8} '{print ($2 > q)}') )) && (( n < 36 )); do sleep 5; n=$((n + 1)); done
}

transitions=""; scroll=""
if [[ -z $QA_SKIP_TRANSITIONS ]]; then
  quiet
  QA_ONLY="$only" QA_TAG=gate $HERE/transitions.sh $udid "" $runs > /dev/null 2>&1
  transitions=$QA_OUT/transitions-gate.txt
fi
if [[ -z $QA_SKIP_SCROLL ]]; then
  quiet
  QA_ONLY="$only" QA_TAG=gate $HERE/scroll.sh $udid "" $runs > /dev/null 2>&1
  scroll=$QA_OUT/scroll-gate.txt
fi
[[ -z $transitions ]] && transitions=/dev/null
python3 $HERE/perf-gate.py $mode $transitions $scroll
