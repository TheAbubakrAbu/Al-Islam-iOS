#!/bin/zsh
# card-rows.sh <udid> [out folder] ['<name regex>']: does a hadith chapter drawn as card rows look like the same
# chapter drawn with a Section a hadith? (Performance Guide, section 24, "Card rows".)
#
# The card rows (HadithChapterCards, HadithBookView.swift) are only in use on the iOS majors they
# were compared on. This is the comparison: the same chapter states photographed both ways in ONE
# build (`-hadithCardRows off`, then `on`, a DEBUG argument) and the difference counted in pixels.
# Every line should read 0 px. Run it on a new iOS before widening `HadithChapterCards.verified`,
# and again on the largest iPhone and on an iPad in two columns (their side margin is 20, not 16).
#
#   Scripts/qa/card-rows.sh <udid>                 # pictures in /tmp/al-islam-qa/card-rows
#   Scripts/qa/card-rows.sh <udid> '' '^closing'   # only the states whose name matches
#
# The app on the simulator must be a DEBUG build (the optimized one that keeps the probes will do).
# The clock is pinned to 9:41 for the run and let go after it. The run leaves the chapter's Compact
# switch off and the appearance on System. A line that is not 0: look at <name>-diff.png (the
# pixels that differ, in red). Two kinds of difference are not the layout, so run a line again
# before believing it: in light mode, 19 to 37 pixels on the top rim of the title capsule at its
# two ends (the glass settling after an appearance change: two runs of one build with the same
# arguments differ by the same pixels), and a whole screen that differs, which is a landing or the
# reveal of its heading missed that run (it is timing-sensitive both ways).
# Never `simctl openurl` a link to get to a chapter: the system puts "Open in Al-Islam?" over it.
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
U=${1:?usage: card-rows.sh <udid> [out folder] ['<name regex>']}
D=${2:-/tmp/al-islam-qa/card-rows}; mkdir -p $D
only=${3:-.}
B=com.Quran.Elmallah.Islamic-Pillars
result="$(xcrun simctl get_app_container $U $B data)/tmp/transitionprobe.txt"
xcrun simctl status_bar $U override --time "9:41" >/dev/null 2>&1

# name|launch arguments|steps run after the chapter has landed (may be empty)
cases=(
  "top|-launchHadithOpen bukhari:4273 -seedBool hadithChapterSearchCompact=0|"
  "headings|-launchHadithOpen bukhari:10 -seedBool hadithChapterSearchCompact=0|"
  "closing-note|-launchHadithOpen mishkat_almasabih:640 -seedBool hadithChapterSearchCompact=0|"
  "deep|-launchHadithOpen ahmed:3551 -seedBool hadithChapterSearchCompact=0|"
  "foot|-launchHadithOpen bukhari:7 -seedBool hadithChapterSearchCompact=0|"
  "end|-launchHadithOpen nasai:3948 -seedBool hadithChapterSearchCompact=0|scroll:+600;wait:1;scroll:+600;wait:1;scroll:+600;wait:1;scroll:+600"
  "scrolled|-launchHadithOpen bukhari:10 -seedBool hadithChapterSearchCompact=0|scroll:+900"
  "select-light|-launchHadithOpen bukhari:4273 -seedBool hadithChapterSearchCompact=0|post:HadithSelect:2;appearance:light"
  "light-note|-launchHadithOpen mishkat_almasabih:640 -seedBool hadithChapterSearchCompact=0|appearance:light"
  "dark-note|-launchHadithOpen mishkat_almasabih:640 -seedBool hadithChapterSearchCompact=0|appearance:dark"
  "show-more|-launchHadithOpen bukhari:4273 -seedBool hadithChapterSearchCompact=0|tap:Show_More"
  "search|-launchHadithOpen bukhari:10 -hadithChapterSearch prayer -seedBool hadithChapterSearchCompact=0|"
  "compact-headings|-launchHadithOpen bukhari:10 -seedBool hadithChapterSearchCompact=1|"
  "compact-note|-launchHadithOpen mishkat_almasabih:640 -seedBool hadithChapterSearchCompact=1|"
  "compact-top|-launchHadithOpen bukhari:4273 -seedBool hadithChapterSearchCompact=1|"
)

shot() { # <name> <off|on> <args> <steps>
  xcrun simctl terminate $U $B >/dev/null 2>&1; rm -f $result; sleep 1
  # The steps (even an empty wait) are how the run knows the chapter has landed and is still:
  # the app writes TRANSITIONS DONE when the last one is over.
  xcrun simctl launch $U $B -skipNotificationPrompt -travelingMode 0 -launchTabHadith ${=3} -hadithCardRows $2 \
    -transitionProbe "${4:+$4;}wait:3" -transitionProbeAfter 4 >/dev/null 2>&1
  local n=0
  while ! grep -q "TRANSITIONS DONE" $result 2>/dev/null && (( n < 120 )); do sleep 0.5; n=$((n + 1)); done
  grep -q "TRANSITIONS DONE" $result 2>/dev/null || echo "  $1 ($2): the steps never finished"
  xcrun simctl io $U screenshot $D/$1-$2.png >/dev/null 2>&1
}

bad=0; ran=0
for c in $cases; do
  name=${c%%|*}; rest=${c#*|}; args=${rest%%|*}; steps=${rest#*|}
  [[ $name =~ $only ]] || continue
  ran=$((ran + 1))
  shot $name off "$args" "$steps"
  shot $name on "$args" "$steps"
  line=$(python3 - $D/$name-off.png $D/$name-on.png $D/$name-diff.png <<'PY'
import sys
from PIL import Image, ImageChops
a = Image.open(sys.argv[1]).convert("RGB"); b = Image.open(sys.argv[2]).convert("RGB")
if a.size != b.size:
    print(f"sizes differ {a.size} {b.size}"); sys.exit(0)
d = ImageChops.difference(a, b).convert("L").point(lambda v: 255 if v > 12 else 0)
n = sum(d.histogram()[255:]); box = d.getbbox()
if box: Image.composite(Image.new("RGB", a.size, (255, 0, 0)), b, d).save(sys.argv[3])
print(f"{n} px differ" + (f", inside {box}" if box else ""))
PY
)
  echo "$name: $line"
  [[ $line == "0 px differ" ]] || bad=$((bad + 1))
done

# Leave the simulator as a person would expect to find it.
xcrun simctl terminate $U $B >/dev/null 2>&1
xcrun simctl launch $U $B -skipNotificationPrompt -seedBool hadithChapterSearchCompact=0 -seedString colorSchemeString=system >/dev/null 2>&1
sleep 4; xcrun simctl terminate $U $B >/dev/null 2>&1
xcrun simctl status_bar $U clear >/dev/null 2>&1
echo "$bad of $ran differ; pictures in $D"
exit $(( bad > 0 ))
