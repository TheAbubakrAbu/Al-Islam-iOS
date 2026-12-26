#!/bin/zsh
# phone-run.sh: the whole session on Abu's own iPhone, in order, about 20 minutes. Every result lands in
# $QA_OUT/phone; read it with phone-sum.py. The phone must be unlocked when this starts and left alone
# the whole time (see phone-probe.sh, which holds its screen on for as long as the session lasts).
# No setting is seeded anywhere: his own settings are what gets measured.
#   A  a hadith chapter as one section of card rows, off against on, same build, order alternating
#   B  a link from the Adhan tab into a hadith, with the Hadith tab built ahead of time and without
#   C  pictures of four chapter states, off against on, and the heading reveal twice more
#   D  every tab switch, twice
# The second session (2026-12-24, after the first one's findings; about 15 minutes), QA_PARTS="E F G":
#   E  the Adhan tab standing still for ten seconds, three ways: the compass as it is ("on"), no compass
#      (-compassOff, "off"), and the needle turned outside SwiftUI (-qiblaLayers on, "layers"; that side
#      needs a build that holds QiblaLayerNeedle, see QA_OVERLAY in phone-build.sh). Since 2026-12-25 the
#      layers are the app's default, so "on" passes -qiblaLayers off: it is the needle the body moves,
#      as it was. A picture of the first
#      "on" and the first "layers", to see the two needles side by side
#   F  the hadith walk again, plain against -probeLoad 2: is a busy processor a fast one for the main thread
#   G  scrolling: the five tabs' own lists, a book's chapter list, the 499-hadith chapter off against on
#   H  Low Power Mode, which only he can switch on: QA_PARTS=H once it is on (a walk, the tab switches,
#      the Adhan tab at rest, the five tabs' lists)
#   Q  the Quran tab (2026-12-25, never run on a phone before): a surah opened, left and opened again, an
#      ayah by reference, plain against -probeLoad 2; a long surah scrolled; the first search. In his own
#      reading mode, list or pages: no argument sets it, because the ones that do also move his Last Read.
#      Q first ASKS the build on the phone what it guards (the result file's first line, `GUARDS ...`) and
#      opens no reader unless the answer names the Quran: a build made before phone-guards.py had those
#      guards would move his place in the Quran.
# Every line of it says how fast the processor was (clock=) and how warm the phone (thermal=, lpm=).
# Outside part Q no Quran reader is opened.
# Made to run with nobody watching: the Mac is kept awake for its length, the first launch that cannot
# happen (the phone locked or was unplugged) ends the session instead of failing twenty more times, and
# however it ends the app is quit, so the phone goes back to locking itself.
# QA_PARTS="A C" runs only those parts. QA_SIM=<simulator udid> rehearses all of it on a simulator.
# QA_DIR=phone2 puts the results in $QA_OUT/phone2 (phone-sum.py phone2), beside the first session's.
here=${0:A:h}; : ${QA_OUT:?set QA_OUT to a scratch folder outside the project}
[[ -z "$QA_AWAKE" ]] && exec env QA_AWAKE=1 caffeinate -i -s zsh $0 "$@"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
D=${QA_PHONE:-00008160-00054D811AF00036}; B=com.Quran.Elmallah.Islamic-Pillars
P=$QA_OUT/${QA_DIR:-phone}; [[ -n "$QA_SIM" ]] && P=$QA_OUT/${QA_DIR:-sim}; mkdir -p $P
parts=${QA_PARTS:-A B C D}
walk='m:book-bukhari:link:hadith=bukhari;wait:2;m:chapter-2:link:hadith=bukhari:ch-2;wait:2;m:back:back;wait:2;m:hadith-4273:link:hadith=bukhari:4273;wait:2;m:book-ahmed:link:hadith=ahmed;wait:2;m:hadith-ahmed-3479:link:hadith=ahmed:3479;wait:2;m:back-2:back'
rest='wait:3;m:rest:rest:10'
roots='m:adhan:glide:6;tab:quran;wait:1;m:quran-root:glide:6;tab:hadith;wait:1;m:hadith-root:glide:6;tab:islam;wait:1;m:islam-root:glide:6;tab:settings;wait:1;m:settings-root:glide:6'
tabs='m:adhan-quran:tab:quran;wait:1;m:quran-hadith:tab:hadith;wait:1;m:hadith-islam:tab:islam;wait:1;m:islam-settings:tab:settings;wait:1;m:settings-adhan:tab:adhan;wait:1;m:adhan-settings:tab:settings;wait:1;m:settings-islam:tab:islam;wait:1;m:islam-hadith:tab:hadith;wait:1;m:hadith-quran:tab:quran;wait:1;m:quran-settings:tab:settings;wait:1;m:settings-quran:tab:quran;wait:1;m:quran-adhan:tab:adhan'

# What is being measured, for whoever reads the numbers later.
{
  echo "started $(date '+%Y-%m-%d %H:%M:%S'), parts: $parts, commit $(cat $QA_OUT/phone/commit.txt 2>/dev/null)"
  [[ -s $QA_OUT/phone/overlay.txt ]] && echo "laid over the commit from the working tree: $(tr '\n' ' ' < $QA_OUT/phone/overlay.txt)"
  if [[ -n "$QA_SIM" ]]; then echo "a rehearsal on simulator $QA_SIM"
  else xcrun devicectl device info apps --timeout 30 --device $D --bundle-id $B 2>/dev/null | tail -1; fi
} > $P/run-info.txt
cat $P/run-info.txt

# His records, before the first launch and after the last. Everything his stored settings hold and his two
# logs are copied off, turned into digests (records.py: one a key, no value is kept) and the copies deleted
# at once; the difference goes into run-info.txt. That is the session's own proof that it moved nothing of
# his. What may differ: currentPrayerData and nextPrayerData (the day's prayer state) and hadithBookCounts
# (a book's size, kept once the book was read). Anything else is a record a guard missed: stop and read it.
records() {  # <before|after>
  local tmp=$P/records-$1.tmp f; rm -rf $tmp; mkdir -p $tmp
  for f in Library/Preferences/$B.plist Documents/usage-log.json Documents/activity-log.json; do
    if [[ -n "$QA_SIM" ]]; then cp "$(xcrun simctl get_app_container $QA_SIM $B data)/$f" $tmp/${f:t} 2>/dev/null
    else xcrun devicectl device copy from --timeout 30 --device $D --domain-type appDataContainer --domain-identifier $B \
      --source $f --destination $tmp/${f:t} >/dev/null 2>&1; fi
  done
  if [[ -n "$(echo $tmp/*(N))" ]]; then python3 $here/records.py files $P/records-$1.json $tmp/*(N) >/dev/null; fi
  rm -rf $tmp
}
records before

finish() {  # <why it ended>
  QA_QUIT=1 zsh $here/phone-probe.sh bye
  sleep 6; records after
  if [[ -f $P/records-before.json && -f $P/records-after.json ]]; then
    { echo "his stored records, before against after (digests only):"; python3 $here/records.py diff $P/records-before.json $P/records-after.json; } | tee -a $P/run-info.txt
  else
    echo "his stored records could not be read before and after: check them by hand (Performance Handoff)" | tee -a $P/run-info.txt
  fi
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
if [[ $parts == *E* ]]; then
  echo "== E: the Adhan tab at rest: the compass on, off, and its needle turned outside SwiftUI ($(date +%T))"
  for r in 1 2 3; do
    case $r in 1) order=(on off layers);; 2) order=(layers on off);; *) order=(off layers on);; esac
    for side in $order; do
      a="-launchTabAdhan -renderCounter"; shot=
      [[ $side == on ]] && a="$a -qiblaLayers off"
      [[ $side == off ]] && a="$a -compassOff 1"
      [[ $side == layers ]] && a="$a -qiblaLayers on"
      [[ $r == 1 && $side != off ]] && shot=shot
      probe rest$r-$side "$a" "$rest" $shot
    done
  done
fi
if [[ $parts == *F* ]]; then
  echo "== F: the hadith walk, plain against two busy threads beside it ($(date +%T))"
  for r in 1 2; do
    if (( r % 2 )); then order=(plain load); else order=(load plain); fi
    for side in $order; do
      a="-launchTabHadith"; [[ $side == load ]] && a="$a -probeLoad 2"
      probe speed$r-$side "$a" "$walk"
    done
  done
fi
if [[ $parts == *G* ]]; then
  echo "== G: scrolling ($(date +%T))"
  for r in 1 2; do probe scroll$r-roots "-launchTabAdhan" "$roots"; done
  probe scroll-chapters "-launchTabHadith" "link:hadith=bukhari;wait:2;m:bukhari-chapters:glide:6"
  for r in 1 2; do
    if (( r % 2 )); then order=(off on); else order=(on off); fi
    for side in $order; do
      probe scroll$r-chapter-$side "-launchTabHadith -hadithCardRows $side" "link:hadith=bukhari:4273;wait:3;m:chapter-499:glide:6"
    done
  done
fi
if [[ $parts == *H* ]]; then
  echo "== H: Low Power Mode ($(date +%T))"
  probe lpm-walk "-launchTabHadith" "$walk"
  grep -q "lpm=1" $P/lpm-walk.txt 2>/dev/null || echo "H: the phone says Low Power Mode is OFF; these lines are an ordinary run" | tee -a $P/run-info.txt
  probe lpm-tabs "-launchTabAdhan" "$tabs"
  probe lpm-rest "-launchTabAdhan -renderCounter" "$rest"
  probe lpm-roots "-launchTabAdhan" "$roots"
fi
if [[ $parts == *Q* ]]; then
  echo "== Q: the Quran tab: a surah opened and left, an ayah by reference, a long surah scrolled, the first search ($(date +%T))"
  probe q-ask "-launchTabAdhan" "wait:0"
  if ! head -1 $P/q-ask.txt 2>/dev/null | grep -q "^GUARDS .*quran"; then
    echo "Q: NOT RUN, no reader was opened. The build on the phone does not say that it guards the Quran's Last Read (its first line: '$(head -1 $P/q-ask.txt 2>/dev/null | cut -c1-60)'). Build and install again (phone-build.sh, phone-install.sh), then QA_PARTS=Q" | tee -a $P/run-info.txt
  else
    qwalk='m:open-kahf:link:surah=18;wait:2;m:back:back;wait:2;m:open-baqarah:link:surah=2;wait:2;m:back-2:back;wait:2;m:open-kahf-again:link:surah=18;wait:2;m:back-3:back;wait:2;m:ayah-2-255:link:ayah=2:255;wait:2;m:back-4:back'
    for r in 1 2; do
      if (( r % 2 )); then order=(plain load); else order=(load plain); fi
      for side in $order; do
        a="-launchTabQuran -noAutoOpenMushaf"; [[ $side == load ]] && a="$a -probeLoad 2"
        probe quran$r-$side "$a" "$qwalk"
      done
    done
    # Each of these ends back on the tab's own page, so the app is never quit with a reader open.
    for r in 1 2; do probe quranscroll$r "-launchTabQuran -noAutoOpenMushaf -probeLoad 2" "link:surah=2;wait:3;m:baqarah:glide:6;wait:1;back;wait:1"; done
    for r in 1 2; do probe quransearch$r "-launchTabQuran -noAutoOpenMushaf -probeLoad 2" "wait:1;m:type-mercy:type:mercy;wait:3"; done
  fi
fi
finish "done"
