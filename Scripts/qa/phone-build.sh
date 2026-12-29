#!/bin/zsh
# phone-build.sh <commit> [Debug|Release]: a signed build for Abu's own iPhone, made from a frozen copy of
# <commit> ($QA_OUT/phone-src) so other sessions' edits cannot move the code under the stopwatch.
# Debug is compiled -O and keeps the DEBUG probes (-transitionProbe and the rest); Release is what ships.
# The log goes to $QA_OUT/phone/log, the app to DerivedData/Al-Islam-phone. QA_PHONE overrides the phone.
# QA_QUICK=1 leaves the Watch app uncompiled and puts the last one in (below): about half the work.
# QA_PREPARE_ONLY=1 stops after the copy and its entitlements, before the 20-minute build.
# A newer commit needs a new copy: delete $QA_OUT/phone-src first.
#
# BEFORE the build the copy's entitlements get com.apple.developer.icloud-container-environment =
# Production. Without that key a development-signed build talks to CloudKit's Development environment, and
# the app's automatic iCloud backup (CloudBackupManager) would read and write that one on his real phone
# instead of his real backup. The key goes into the copy only, never into the repo's own file.
#
# The copy also gets the record guards (phone-guards.py, below): in a launch that carries -transitionProbe
# the app records nothing about its owner. Without them the run's 55 hadith opens move his Last Read in
# three books, fill a quarter of his hadith History (200 entries, the oldest fall off) and count in his
# stats, a Quran reader moves his place in the Quran, every launch counts toward the "rate this app"
# prompt, and the next automatic iCloud backup carries all of it. QA_KEEP_RECORDS=1 leaves the app as the
# commit has it. Both sides of an off/on comparison get the same guards.
#
# The two -allowProvisioning flags let Xcode change his Apple developer account (register a phone, make
# profiles). He approved that for this phone on 2026-12-22 and it is registered; a new phone is a new ask.
# Read Docs/Engineering/Performance Handoff.md before installing what this builds.
O=${QA_OUT:?set QA_OUT to a scratch folder outside the project}
commit=${1:?usage: phone-build.sh <commit> [Debug|Release]}; conf=${2:-Debug}
D=${QA_PHONE:-00008160-00054D811AF00036}
DD=$HOME/Library/Developer/Xcode/DerivedData/Al-Islam-phone
repo=${0:A:h:h:h}; src=$O/phone-src
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
mkdir -p $O/phone/log
if [[ ! -d $src ]]; then
  mkdir -p $src && git -C $repo archive $commit | tar -x -C $src || { echo "could not copy $commit"; exit 1; }
  git -C $repo rev-parse --short $commit > $O/phone/commit.txt
fi
echo "frozen copy: $(cat $O/phone/commit.txt 2>/dev/null) in $src"

ent=$src/Resources/Entitlements-Main.entitlements; key=com.apple.developer.icloud-container-environment
[[ -f $ent ]] || { echo "no entitlements file at $ent, not building"; exit 1; }
/usr/libexec/PlistBuddy -c "Print :$key" $ent >/dev/null 2>&1 || /usr/libexec/PlistBuddy -c "Add :$key string Production" $ent
if [[ "$(/usr/libexec/PlistBuddy -c "Print :$key" $ent 2>/dev/null)" != Production ]] || ! plutil -lint $ent >/dev/null; then
  echo "entitlements: the Production key is missing or the file is broken, not building"; exit 1
fi
echo "entitlements: iCloud environment is Production in the copy"

# QA_QUICK=1: the Watch app is not compiled again (it and its complication are compiled twice each, about
# half of a full build). The one the last full build left in DerivedData goes into the app as it is, so the
# Watch keeps an Al-Islam, only not this commit's. For looking at a change on the iPhone; a change to the
# Watch needs a build without it. In the frozen copy only: the project and the scheme are put back first.
proj=$src/Al-Islam.xcodeproj; pb=project.pbxproj; sch=xcshareddata/xcschemes/iPhone.xcscheme
for f in $pb $sch; do
  git -C $repo show "$(cat $O/phone/commit.txt):Al-Islam.xcodeproj/$f" > $O/phone/was.tmp || exit 1
  cmp -s $O/phone/was.tmp $proj/$f || cp $O/phone/was.tmp $proj/$f
done; rm -f $O/phone/was.tmp
if [[ -n "$QA_QUICK" ]]; then
  w=$DD/Build/Products/$conf-watchos/Watch.app
  has=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" $w/Info.plist 2>/dev/null)
  codesign --verify --deep $w 2>/dev/null && grep -q "MARKETING_VERSION = $has;" $proj/$pb \
    || { echo "quick: no finished Watch app of this version in DerivedData, build once without QA_QUICK"; exit 1; }
  python3 - $proj/$pb $proj/$sch <<'PY' || { echo "quick: the project is not as expected, not building"; exit 1; }
import re,sys
pb,sch=sys.argv[1:]; s=open(pb).read()
dep=re.findall(r'(\w{24}) /\* PBXTargetDependency \*/ = \{\s*isa = PBXTargetDependency;\s*target = \w{24} /\* Watch \*/;',s)
app=re.search(r'/\* iPhone \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?\n\t\t\};',s,re.S)
line=[f'\t\t\t\t{d} /* PBXTargetDependency */,\n' for d in dep if f'{d} /* PBXTargetDependency */,' in app.group(0)]
x=open(sch).read(); yes='buildImplicitDependencies = "YES"'
assert len(line)==1 and x.count(yes)==1
open(pb,'w').write(s[:app.start()]+app.group(0).replace(line[0],'')+s[app.end():])
open(sch,'w').write(x.replace(yes,'buildImplicitDependencies = "NO"'))
PY
  echo "quick: the Watch app of $(stat -f '%Sm' -t '%m-%d %H:%M' $w) goes in as it is"
fi

# A Debug phone build leaves out "Emitting module for iPhone": one compiler thread that reads all 550 files
# again whenever one of them changes (154 of the 240 seconds of a quick build on 2026-12-26), for a file only
# the unit tests import. Xcode still copies that file, so the one an earlier build left has to be there.
# Xcode adds the opposite flag after ours and the last one wins, so the iPhone target calls the compiler
# through a pass-through that drops it.
# In the frozen copy only, and in every Debug build: turning it on or off compiles the whole app once more.
if [[ $conf == Debug && -d $DD/Build/Products/Debug-iphoneos/iPhone.swiftmodule ]]; then
  mkdir -p $O/phone/bin; cat > $O/phone/bin/swiftc <<'SW'
#!/bin/zsh -f
args=(); for a in "$@"; do [[ $a == -experimental-emit-module-separately ]] || args+=("$a"); done
exec /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc "${args[@]}"
SW
  chmod +x $O/phone/bin/swiftc
  python3 - $proj/$pb $O/phone/bin/swiftc <<'PY' || { echo "the iPhone target's Debug settings are not as expected, not building"; exit 1; }
import re,sys
p=sys.argv[1]; s=open(p).read()
l=re.search(r'/\* Build configuration list for PBXNativeTarget "iPhone" \*/ = \{.*?buildConfigurations = \((.*?)\);',s,re.S).group(1)
i=re.search(r'(\w{24}) /\* Debug \*/',l).group(1); h=re.search(i+r' /\* Debug \*/ = \{\n.*?buildSettings = \{\n',s,re.S)
assert 'OTHER_SWIFT_FLAGS' not in s[h.start():s.index('\n\t\t};',h.end())]
open(p,'w').write(s[:h.end()]+'\t\t\t\tOTHER_SWIFT_FLAGS = "$(inherited) -no-emit-module-separately";\n\t\t\t\tSWIFT_EXEC = "'+sys.argv[2]+'";\n\t\t\t\tSWIFT_USE_INTEGRATED_DRIVER = NO;\n'+s[h.end():])
PY
  echo "fast: the module step is left out"
fi

# QA_OVERLAY="path path": those files are copied from the working tree over the copy, for a change to the
# stopwatch that is in no commit yet. A build from a commit that already holds the change is the better
# one. Name only files that hold nothing but that change (each line below says how far the file is from
# the commit); the rest of the working tree stays out, and a widget file is refused (the handoff has why).
# A Swift file the commit does not have yet (iPhone/ only) is also entered in the copy's project, beside a
# file of its own folder: the project lists every file by name.
: > $O/phone/overlay.txt
for f in ${=QA_OVERLAY}; do
  [[ -f $repo/$f ]] || { echo "overlay: there is no $f, not building"; exit 1; }
  [[ $f == Widget/* || $f == Complication/* ]] && { echo "overlay: never a widget file ($f), not building"; exit 1; }
  if git -C $repo cat-file -e "$(cat $O/phone/commit.txt):$f" 2>/dev/null; then
    said=$(git -C $repo diff --shortstat $(cat $O/phone/commit.txt) -- $f | sed 's/^ *//')
  else
    [[ $f == iPhone/*.swift ]] || { echo "overlay: $f is not in the commit, not building"; exit 1; }
    beside=$(git -C $repo ls-tree --name-only $(cat $O/phone/commit.txt) ${f:h}/ | grep '\.swift$' | head -1)
    [[ -n $beside ]] && python3 $repo/../add_file_to_islam_pbxproj.py $proj/$pb $f --sibling ${beside:t} --targets iPhone >/dev/null \
      && grep -q "/\* ${f:t} in Sources \*/" $proj/$pb || { echo "overlay: $f could not be entered in the project, not building"; exit 1; }
    said="a new file, entered in the project"
  fi
  mkdir -p $src/${f:h} && cp $repo/$f $src/$f || exit 1
  echo "overlay: $f ($said)"
  echo $f >> $O/phone/overlay.txt
done

# The guards (phone-guards.py has the list and what each one protects): each names one line as the commit
# has it, and a line that is not there exactly once stops the build.
if [[ -z "$QA_KEEP_RECORDS" ]]; then
  python3 ${0:A:h}/phone-guards.py $src || { echo "(QA_KEEP_RECORDS=1 builds without the guards: never for his phone)"; exit 1; }
else
  echo "records: left as the commit has them (QA_KEEP_RECORDS)"
fi
# QA_120=1: the copy's Info.plist gets CADisableMinimumFrameDurationOnPhone, the key that lets an iPhone
# app's own display links run above 60 frames a second (a decision that is Abu's; the repo has no such
# key). For measuring with -probeHz only: install the build without it again before the phone goes back
# to him. Without QA_120 the key is taken out of the copy, unless the commit itself has it.
plist=$src/Resources/Info-Main.plist; k120=CADisableMinimumFrameDurationOnPhone
if [[ -n "$QA_120" ]]; then
  /usr/libexec/PlistBuddy -c "Print :$k120" $plist >/dev/null 2>&1 || /usr/libexec/PlistBuddy -c "Add :$k120 bool true" $plist
  echo "120 Hz: the key is in the copy's Info.plist (QA_120, this build only)"
elif ! git -C $repo show "$(cat $O/phone/commit.txt):Resources/Info-Main.plist" 2>/dev/null | grep -q $k120; then
  /usr/libexec/PlistBuddy -c "Delete :$k120" $plist >/dev/null 2>&1 && echo "120 Hz: the key an earlier build left in the copy is taken out"
fi
plutil -lint $plist >/dev/null || { echo "Info-Main.plist is broken in the copy, not building"; exit 1; }
[[ -n "$QA_PREPARE_ONLY" ]] && exit 0

cd $src || exit 1
# The scheme's automatic test plan puts coverage counters into every Debug build. A phone build has no use
# for them, and they cost the app time: numbers from before 2026-12-26 were measured with them in.
extra=(); [[ $conf == Debug ]] && extra=(SWIFT_OPTIMIZATION_LEVEL=-O CLANG_COVERAGE_MAPPING=NO)
log=$O/phone/log/build-$conf.txt
# With the phone unplugged xcodebuild knows no such destination and stops at once (2026-12-24). The build
# is then made for any iPhone: the same app, signed with the same team profile, which holds his phone.
dest="id=$D"
# QA_GENERIC=1 asks for that build with the phone plugged in too: the folder's last build was made that
# way, and a build for another destination starts much of it again (nine minutes against two).
if [[ -n "$QA_GENERIC" ]] || ! xcrun devicectl list devices 2>/dev/null | grep "$D" | grep -qv unavailable; then
  dest="generic/platform=iOS"; echo "building for any iPhone ($dest)"
fi
echo "start $conf $(date +%T)"
BUILD_GATE_FIRST=1 caffeinate -i xcodebuild build -project Al-Islam.xcodeproj -scheme iPhone -configuration $conf \
  -destination "$dest" -derivedDataPath $DD \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration $extra > $log 2>&1
echo "build exit $? $(date +%T)"
grep -E "error:|BUILD (SUCCEEDED|FAILED)" $log | sort | uniq -c | head -20
app=$DD/Build/Products/$conf-iphoneos/iPhone.app
ls -ld $app 2>&1
# The app an older build left there would pass the check below (a build stopped by hand on 2026-12-23
# did), so this build has to have succeeded first.
if ! grep -q "BUILD SUCCEEDED" $log; then
  echo "STOP: this build did not finish (see $log). The app in DerivedData is an older one. Do not install it."; exit 1
fi
if codesign -d --entitlements - $app 2>/dev/null | grep -A2 "$key" | grep -q Production; then
  echo "signed app: iCloud environment is Production"
else
  echo "STOP: the signed app does not say Production. Do not install it."; exit 1
fi
