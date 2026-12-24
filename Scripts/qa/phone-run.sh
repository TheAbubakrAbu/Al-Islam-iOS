#!/bin/zsh
# phone-run.sh: the whole session on Abu's own iPhone, in order, about 20 minutes. Every result lands in
# $QA_OUT/phone; read it with phone-sum.py. The phone must be unlocked when this starts and left alone
# the whole time (see phone-probe.sh, which holds its screen on for as long as the session lasts).
# No setting is seeded anywhere: his own settings are what gets measured.
#   A  a hadith chapter as one section of card rows, off against on, same build, order alternating
#   B  a link from the Adhan tab into a hadith, with the Hadith tab built ahead of time and without
#   C  pictures of four chapter states, off against on, and the heading reveal twice more
#   D  every tab switch, twice
# Made to run with nobody watching: the Mac is kept awake for its length, the first launch that cannot
# happen (the phone locked or was unplugged) ends the session instead of failing twenty more times, and
# however it ends the app is quit, so the phone goes back to locking itself.
# QA_PARTS="A C" runs only those parts. QA_SIM=<simulator udid> rehearses all of it on a simulator.
here=${0:A:h}; : ${QA_OUT:?set QA_OUT to a scratch folder outside the project}
[[ -z "$QA_AWAKE" ]] && exec env QA_AWAKE=1 caffeinate -i -s zsh $0 "$@"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
D=${QA_PHONE:-00008160-00054D811AF00036}; B=com.Quran.Elmallah.Islamic-Pillars
P=$QA_OUT/phone; [[ -n "$QA_SIM" ]] && P=$QA_OUT/sim; mkdir -p $P
parts=${QA_PARTS:-A B C D}
walk='m:book-bukhari:link:hadith=bukhari;wait:2;m:chapter-2:link:hadith=bukhari:ch-2;wait:2;m:back:back;wait:2;m:hadith-4273:link:hadith=bukhari:4273;wait:2;m:book-ahmed:link:hadith=ahmed;wait:2;m:hadith-ahmed-3479:link:hadith=ahmed:3479;wait:2;m:back-2:back'
tabs='m:adhan-quran:tab:quran;wait:1;m:quran-hadith:tab:hadith;wait:1;m:hadith-islam:tab:islam;wait:1;m:islam-settings:tab:settings;wait:1;m:settings-adhan:tab:adhan;wait:1;m:adhan-settings:tab:settings;wait:1;m:settings-islam:tab:islam;wait:1;m:islam-hadith:tab:hadith;wait:1;m:hadith-quran:tab:quran;wait:1;m:quran-settings:tab:settings;wait:1;m:settings-quran:tab:quran;wait:1;m:quran-adhan:tab:adhan'

# What is being measured, for whoever reads the numbers later.
{
  echo "started $(date '+%Y-%m-%d %H:%M:%S'), parts: $parts, commit $(cat $QA_OUT/phone/commit.txt 2>/dev/null)"
  if [[ -n "$QA_SIM" ]]; then echo "a rehearsal on simulator $QA_SIM"
  else xcrun devicectl device info apps --timeout 30 --device $D --bundle-id $B 2>/dev/null | tail -1; fi
} > $P/run-info.txt
cat $P/run-info.txt

finish() {  # <why it ended>
  QA_QUIT=1 zsh $here/phone-probe.sh bye
  # The same build at the end as at the start, or another session put its own on the phone mid-run.
  [[ -z "$QA_SIM" ]] && xcrun devicectl device info apps --timeout 30 --device $D --bundle-id $B 2>/dev/null | tail -1 >> $P/run-info.txt
  echo "== $1 ($(date +%T))" | tee -a $P/run-info.txt
}
probe() {  # the arguments of phone-probe.sh. A launch that cannot happen ends the session.
  zsh $here/phone-probe.sh "$@"; local code=$?
  if (( code == 1 )); then finish "STOPPED at $1: the phone would not launch the app. Everything before it is kept"; exit 1; fi
  (( code == 2 )) && echo "$1: never finished" >> $P/run-info.txt
  return 0
}

if [[ $parts == *A* ]]; then
  echo "== A: one section of card rows, off against on, same build ($(date +%T))"
  for r in 1 2 3 4; do
    if (( r % 2 )); then order=(off on); else order=(on off); fi
    for side in $order; do probe ab$r-$side "-launchTabHadith -hadithCardRows $side" "$walk"; done
  done
fi
if [[ $parts == *B* ]]; then
  echo "== B: a link from the Adhan tab into a hadith ($(date +%T))"
  for r in 1 2 3; do probe link$r "-launchTabAdhan" "wait:1;m:link-4273:link:hadith=bukhari:4273;wait:3" shot; done
  for r in 1 2; do probe linkcold$r "-launchTabAdhan -avoidBroadPrewarm" "wait:1;m:link-4273:link:hadith=bukhari:4273;wait:3" shot; done
fi
if [[ $parts == *C* ]]; then
  echo "== C: chapter pictures, off against on ($(date +%T))"
  for st in "top bukhari:4273" "headings bukhari:10" "closing-note mishkat_almasabih:640" "deep ahmed:3551"; do
    name=${st%% *}; tgt=${st#* }
    for side in off on; do probe pic-$name-$side "-launchTabHadith -launchHadithOpen $tgt -hadithCardRows $side" "wait:3" shot; done
  done
  for r in 2 3; do probe pic-closing-note-on$r "-launchTabHadith -launchHadithOpen mishkat_almasabih:640 -hadithCardRows on" "wait:3" shot; done
fi
if [[ $parts == *D* ]]; then
  echo "== D: tab switches ($(date +%T))"
  for r in 1 2; do probe tabs$r "-launchTabAdhan" "$tabs"; done
fi
finish "done"
