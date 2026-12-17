#!/bin/zsh
# scoreboard.sh [stages]: the whole-app performance battery on one simulator, unattended (Performance
# Guide, section 24, M0). Runs launch.sh, transitions.sh, idle.sh, settings_actions.sh and scroll.sh in
# turn and leaves everything under $QA_OUT; `scoreboard.py <tag>` turns that into the tables.
#
#   export QA_OUT=<scratch folder> QA_UDID=<the simulator this run owns>
#   Scripts/qa/scoreboard.sh                           # every stage, about 90 minutes on a quiet Mac
#   Scripts/qa/scoreboard.sh "transitions scroll"      # only these
#   python3 Scripts/qa/scoreboard.py base              # the tables, markdown
#
# Give it a simulator no other session is using (set QA_UDID; device.sh would pick any booted iPhone
# 17 Pro) and an OPTIMIZED build that still carries the DEBUG probes, installed there (README).
#
# A busy Mac ruins the numbers, so before every launch group the script waits for the one-minute load
# to fall under QA_QUIET (default 8), up to QA_MAXWAIT seconds in all (default 2700). After that it
# runs anyway, and the load each number was taken at is on its line. `touch $QA_OUT/PAUSE` holds it
# before the next launch group until the file is removed. Other knobs: QA_TAG (default
# "base"), QA_LAUNCH_RUNS (5), QA_TRANSITION_RUNS (2).
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
HERE=${0:A:h}
: "${QA_OUT:?set QA_OUT to a scratch folder}"
UDID=${QA_UDID:-$($HERE/device.sh)}
TAG=${QA_TAG:-base}
STAGES=(${=1:-launch transitions idle settings scroll})
WAITED=0; MAXWAIT=${QA_MAXWAIT:-2700}; QUIET=${QA_QUIET:-8}
mkdir -p $QA_OUT
LOG=$QA_OUT/scoreboard-$TAG.log
load() { sysctl -n vm.loadavg | awk '{print $2}' }
gate() {
  # A PAUSE file in $QA_OUT holds the run between two launch groups (to build beside it, say).
  while [[ -f $QA_OUT/PAUSE ]]; do sleep 5; done
  local l=$(load)
  while (( WAITED < MAXWAIT )) && (( $(echo "$l >= $QUIET" | bc) )); do
    sleep 15; WAITED=$((WAITED + 15)); l=$(load)
  done
  echo "$(date +%H:%M:%S) $1 load=$l waited=$WAITED" >> $LOG
}
for stage in $STAGES; do
  echo "== $(date +%H:%M:%S) stage $stage" | tee -a $LOG
  case $stage in
    launch)
      gate launch
      $HERE/launch.sh $UDID ${QA_LAUNCH_RUNS:-5} > $QA_OUT/launch-$TAG.txt 2>&1
      echo "load after: $(load)" >> $QA_OUT/launch-$TAG.txt ;;
    transitions)
      : > $QA_OUT/transitions-$TAG-all.txt
      grep -v '^#' $HERE/transition-screens.txt | grep -v '^$' | cut -d'|' -f1 | while read -r name; do
        gate "transitions $name"
        for run in $(seq 1 ${QA_TRANSITION_RUNS:-2}); do
          QA_TAG=one QA_ONLY="^$name\$" $HERE/transitions.sh $UDID "" 1 < /dev/null > /dev/null 2>&1
          cat $QA_OUT/transitions-one.txt >> $QA_OUT/transitions-$TAG-all.txt
        done
      done ;;
    idle)
      gate idle
      $HERE/idle.sh $UDID > $QA_OUT/idle-$TAG.txt 2>&1
      echo "load after: $(load)" >> $QA_OUT/idle-$TAG.txt ;;
    settings)
      gate settings
      $HERE/settings_actions.sh $UDID $TAG > $QA_OUT/settings-actions-$TAG.txt 2>&1
      echo "load after: $(load)" >> $QA_OUT/settings-actions-$TAG.txt ;;
    scroll)
      : > $QA_OUT/scroll-$TAG-all.txt
      grep -v '^#' $HERE/scroll-screens.txt | grep -v '^$' | cut -d'|' -f1 | while read -r name; do
        gate "scroll $name"
        QA_TAG=one QA_ONLY="^$name\$" $HERE/scroll.sh $UDID "" 1 < /dev/null > /dev/null 2>&1
        sed "s/\$/ load=$(load)/" $QA_OUT/scroll-one.txt >> $QA_OUT/scroll-$TAG-all.txt
      done ;;
  esac
done
echo "== $(date +%H:%M:%S) SCOREBOARD DONE" | tee -a $LOG
