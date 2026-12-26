#!/bin/zsh
# phone-install.sh [run]: puts the test build phone-build.sh made on Abu's own iPhone and tries it once.
# With "run" a good trial goes straight on to phone-run.sh, so one command covers a whole night;
# without it the app is quit after the trial and the phone goes back to locking itself.
#
# This replaces the Al-Islam on his phone (and, through the phone, the one on his Watch) with the test
# build, and it takes over his screen. Run it only after he has said, in the message being answered,
# that the phone is free. Read Docs/Engineering/Performance Handoff.md first.
#
# In order, stopping at the first thing that is not right:
#   1  the build finished, and its signed app says iCloud Production
#   2  the phone is in reach and unlocked (waited for, QA_UNLOCK_WAIT seconds, default 300)
#   3  the app already on the phone is started with its own Keep Screen On, so the phone cannot lock
#      while the new one is copied over (a launch argument: it holds for that launch and is not stored)
#   4  the install, then what the phone says is installed
#   5  one trial launch with the stopwatch: it must land in al-Bukhari and say so
here=${0:A:h}; : ${QA_OUT:?set QA_OUT to the folder phone-build.sh used}
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
D=${QA_PHONE:-00008160-00054D811AF00036}; B=com.Quran.Elmallah.Islamic-Pillars
P=$QA_OUT/phone; conf=${QA_CONF:-Debug}
# The build's own files stay in $QA_OUT/phone. What a launch leaves goes where phone-probe.sh puts it,
# which QA_DIR names (a second session keeps the first one's files): the trial is read from there.
R=$QA_OUT/${QA_DIR:-phone}
app=$HOME/Library/Developer/Xcode/DerivedData/Al-Islam-phone/Build/Products/$conf-iphoneos/iPhone.app
key=com.apple.developer.icloud-container-environment
installed() { xcrun devicectl device info apps --timeout 30 --device $D --bundle-id $B 2>/dev/null | tail -1 | sed -E 's/  +/ | /g' }

grep -q "BUILD SUCCEEDED" $P/log/build-$conf.txt 2>/dev/null || { echo "STOP: no finished build (run phone-build.sh)"; exit 1; }
codesign -d --entitlements - $app 2>/dev/null | grep -A2 "$key" | grep -q Production || { echo "STOP: the signed app does not say iCloud Production"; exit 1; }
echo "1 build: $(cat $P/commit.txt), $conf, iCloud Production, $(du -sh $app | cut -f1)"

w=0
until xcrun devicectl device info lockState --timeout 30 --device $D 2>/dev/null | grep -q "passcodeRequired: false"; do
  (( w >= ${QA_UNLOCK_WAIT:-300} )) && { echo "STOP: the phone is locked or out of reach (waited ${w}s). Nothing was installed."; exit 1; }
  (( w == 0 )) && echo "  the phone is locked or out of reach, waiting"
  sleep 10; w=$((w + 10))
done
before=$(installed); echo "2 phone: unlocked, holds: $before"; echo "before: $before" > $P/install-info.txt

xcrun devicectl device process launch --timeout 60 --device $D --terminate-existing $B -- -keepScreenOn always > $P/hold.launch.txt 2>&1 \
  && echo "3 screen: held on by the app that is there" || echo "3 screen: could not start the app that is there (going on; the install is short)"

echo "4 install: start $(date +%T)"
if ! xcrun devicectl device install app --timeout 1200 --device $D $app > $P/log/install.txt 2>&1; then
  echo "STOP: the install failed. The app that was there is untouched."; grep -i -E "error|fail|reason" $P/log/install.txt | head -5; exit 1
fi
after=$(installed); echo "4 install: done $(date +%T), the phone now holds: $after"; echo "after: $after" >> $P/install-info.txt

zsh $here/phone-probe.sh trial "-launchTabHadith" "m:book-bukhari:link:hadith=bukhari;wait:2" shot
code=$?
line=$(grep "name=trial/book-bukhari" $R/trial.txt 2>/dev/null)
if (( code != 0 )) || [[ -z "$line" || "$line" == *found=0* ]]; then
  echo "STOP: the trial did not land (exit $code). ${line:-no line for it in $R/trial.txt}"
  QA_QUIT=1 zsh $here/phone-probe.sh bye; exit 1
fi
echo "5 trial: $line"
# What the build that is now on the phone keeps out of his records, in its own words (phone-guards.py).
echo "5 guards: $(head -1 $R/trial.txt | grep '^GUARDS ' || echo 'the build does not say (made before 2026-12-25): no Quran reader on it')"
if [[ "$1" == run ]]; then exec zsh $here/phone-run.sh; fi
QA_QUIT=1 zsh $here/phone-probe.sh bye
