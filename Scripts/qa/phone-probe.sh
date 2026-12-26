#!/bin/zsh
# phone-probe.sh <label> "<launch args>" "<steps>" [shot]
# One stopwatch run on Abu's own iPhone: launches the installed DEBUG build with -transitionProbe, waits
# for its result file (tmp/transitionprobe.txt in the app's data container, ending "TRANSITIONS DONE"),
# and copies it to $QA_OUT/phone/<label>.txt. With "shot" a picture is taken the moment the run ends.
# QA_PHONE overrides the phone, QA_DIR the folder's name (a second session keeps the first one's files).
#
# Every launch pulls the app to the front of his phone, and the picture is of whatever is on his screen,
# not only of this app. Run nothing here until he has said the phone is free, and delete unopened any
# picture taken while he was using it.
# Never pass -seedBool, -seedInt or -seedString here: on a real phone they change his settings for good.
# Since 2026-12-25 the script refuses them itself, with every other argument nobody has checked (below).
#
# The screen. A phone nobody touches locks itself, and a locked phone refuses the launch. So every launch
# carries "-keepScreenOn always": the app's own Keep Screen On setting, as a launch argument, which holds
# for that launch only and is never stored (the setting is read from the defaults at each use and the
# backup reads only what is stored). When the last launch of a session is over, quit the app
# (phone-run.sh does: QA_QUIT=1 phone-probe.sh bye) and the phone locks on its own timer again.
# A locked phone is waited for, QA_UNLOCK_WAIT seconds (default 300), and a failed launch is tried
# three times. Exit 1: it never launched (locked, unplugged). Exit 2: launched and never finished.
#
# A rehearsal: QA_SIM=<simulator udid> runs the same launch on a simulator that holds a DEBUG build, with
# the results in $QA_OUT/sim. It proves the steps and the summary, not the numbers.
D=${QA_PHONE:-00008160-00054D811AF00036}; B=com.Quran.Elmallah.Islamic-Pillars
P=${QA_OUT:?set QA_OUT to a scratch folder outside the project}/${QA_DIR:-phone}; [[ -n "$QA_SIM" ]] && P=$QA_OUT/${QA_DIR:-sim}
mkdir -p $P
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
label=${1:?usage: phone-probe.sh <label> "<launch args>" "<steps>" [shot]}; largs=$2; steps=$3; out=$P/$label.txt
rm -f $out

unlocked() { xcrun devicectl device info lockState --timeout 30 --device $D 2>/dev/null | grep -q "passcodeRequired: false" }
launch() {  # the app's own arguments follow
  if [[ -n "$QA_SIM" ]]; then
    xcrun simctl terminate $QA_SIM $B >/dev/null 2>&1
    rm -f "$(xcrun simctl get_app_container $QA_SIM $B data)/tmp/transitionprobe.txt"
    xcrun simctl launch $QA_SIM $B "$@" > $P/$label.launch.txt 2>&1
  else
    xcrun devicectl device process launch --timeout 60 --device $D --terminate-existing $B -- "$@" > $P/$label.launch.txt 2>&1
  fi
}
fetch() {
  if [[ -n "$QA_SIM" ]]; then
    cp "$(xcrun simctl get_app_container $QA_SIM $B data)/tmp/transitionprobe.txt" $out 2>/dev/null
  else
    xcrun devicectl device copy from --timeout 30 --device $D --domain-type appDataContainer --domain-identifier $B \
      --source tmp/transitionprobe.txt --destination $out >/dev/null 2>&1
  fi
}

# What may be passed on to his phone. Many of the app's DEBUG launch arguments WRITE settings, and some
# move or erase the Quran's Last Read on the way (-quranPageMode and -quranListMode set it to 112:1,
# -quranRootList to nothing; -lastRead, -quranSortMode, every -seed..., -settingsProbe write what they
# name). So on the phone an argument is passed only if it is on the list below: each one was run on a
# simulator with the guards in and shown to store nothing (Scripts/qa/records.py, Performance Handoff, "The
# record guards"). To add one, show the same for it first. The steps are held to the ones that only
# move through the app: `tap` can land on a switch and `mode` flips his reading mode, so neither is here.
# QA_STRICT=1 applies the same rules to a simulator rehearsal (QA_SIM), so a refusal shows up there first.
allowed=(-launchTabAdhan -launchTabQuran -launchTabHadith -launchTabIslam -launchTabSettings
         -launchHadithOpen -hadithCardRows -avoidBroadPrewarm -noAutoOpenMushaf
         -probeLoad -probeHz -renderCounter -qiblaLayers -compassOff)
if [[ -z "$QA_SIM" || -n "$QA_STRICT" ]] && [[ -z "$QA_QUIT" ]]; then
  for a in ${=largs}; do
    [[ $a == -[A-Za-z]* ]] || continue
    (( ${allowed[(Ie)$a]} )) || { echo "$label: REFUSED, nothing was launched: $a is not on the list of launch arguments shown to store nothing"; exit 1; }
  done
  for s in ${(s:;:)steps}; do
    [[ $s == m:* ]] && s=${s#m:*:}
    [[ ${s%%:*} == (wait|rest|glide|tab|link|back|type) ]] || { echo "$label: REFUSED, nothing was launched: the step \"${s%%:*}\" is not one that only moves through the app"; exit 1; }
  done
fi

# QA_QUIT=1 phone-probe.sh bye: the app is started once more only to leave by itself, so nothing holds
# the screen any longer. A locked phone needs nothing.
if [[ -n "$QA_QUIT" ]]; then
  [[ -z "$QA_SIM" ]] && ! unlocked && { echo "$label: the phone is locked already"; exit 0; }
  launch -skipNotificationPrompt -transitionProbe "wait:0" -transitionProbeAfter 0 -transitionProbeExit
  echo "$label: the app was told to quit"; exit 0
fi

try=0
while true; do
  if [[ -z "$QA_SIM" ]]; then
    w=0
    until unlocked; do
      (( w >= ${QA_UNLOCK_WAIT:-300} )) && { echo "$label: LAUNCH FAILED: the phone is locked or out of reach (waited ${w}s)"; exit 1; }
      (( w == 0 )) && echo "$label: the phone is locked or out of reach, waiting"
      sleep 10; w=$((w + 10))
    done
  fi
  launch -skipNotificationPrompt -keepScreenOn always ${=largs} \
    -transitionProbe "$steps;m:mark:wait:0" -transitionProbeAfter 4 -transitionProbeLabel "$label/" && break
  try=$((try + 1))
  (( try >= 3 )) && { echo "$label: LAUNCH FAILED: $(grep -i -E 'error|locked|denied' $P/$label.launch.txt | head -2 | tr '\n' ' ')"; exit 1; }
  sleep 5
done
n=0
while (( n < 50 )); do
  sleep 3
  fetch
  if grep -q "TRANSITIONS DONE" $out 2>/dev/null && grep -q "name=$label/" $out 2>/dev/null; then break; fi
  n=$((n + 1))
done
if ! { grep -q "TRANSITIONS DONE" $out 2>/dev/null && grep -q "name=$label/" $out 2>/dev/null; }; then
  echo "$label: never finished"; exit 2
fi
if [[ "$4" == shot ]]; then
  if [[ -n "$QA_SIM" ]]; then xcrun simctl io $QA_SIM screenshot $P/$label.png >/dev/null 2>&1
  else xcrun devicectl device capture screenshot --timeout 30 --device $D --destination $P/$label.png >/dev/null 2>&1; fi
fi
echo "$label: $(grep -c '^TRANSITION ' $out) lines, ended on $(grep 'name='$label'/mark' $out | sed -E 's/.*screen=//')"
