#!/bin/zsh
# phone-build.sh <commit> [Debug|Release]: a signed build for Abu's own iPhone, made from a frozen copy of
# <commit> ($QA_OUT/phone-src) so other sessions' edits cannot move the code under the stopwatch.
# Debug is compiled -O and keeps the DEBUG probes (-transitionProbe and the rest); Release is what ships.
# The log goes to $QA_OUT/phone/log, the app to DerivedData/Al-Islam-phone. QA_PHONE overrides the phone.
# QA_PREPARE_ONLY=1 stops after the copy and its entitlements, before the 20-minute build.
#
# BEFORE the build the copy's entitlements get com.apple.developer.icloud-container-environment =
# Production. Without that key a development-signed build talks to CloudKit's Development environment, and
# the app's automatic iCloud backup (CloudBackupManager) would read and write that one on his real phone
# instead of his real backup. The key goes into the copy only, never into the repo's own file.
#
# The copy also gets two one-line guards (quiet, below): in a launch that carries -transitionProbe the app
# records nothing about its owner. Without them the run's 55 hadith opens move his Last Read in three
# books, fill a quarter of his hadith History (200 entries, the oldest fall off) and count in his stats,
# and the next automatic iCloud backup carries all of it. QA_KEEP_RECORDS=1 leaves the app as the commit
# has it. Both sides of an off/on comparison get the same guards.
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

# quiet <file> <the line as the commit has it> <what the copy gets instead>: exactly one such line, or no build.
quiet() {
  python3 -c '
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
if new in text: sys.exit(0)
if text.count(old) != 1: sys.exit(1)
open(path, "w").write(text.replace(old, new))' "$src/$1" "$2" "$3" \
    || { echo "quiet: could not change $1, not building (QA_KEEP_RECORDS=1 skips this)"; exit 1; }
}
if [[ -z "$QA_KEEP_RECORDS" ]]; then
  quiet iPhone/Hadith/Models/HadithStore.swift \
    '    func recordLastRead(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {' \
    '    func recordLastRead(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        if ProcessInfo.processInfo.arguments.contains("-transitionProbe") { return } // phone-build.sh: a stopwatch run leaves Last Read and History alone'
  quiet iPhone/Settings/Profile/UsageLog.swift \
    '    static var isRecording: Bool { UserDefaults.standard.object(forKey: recordingKey) as? Bool ?? true }' \
    '    static let isProbeRun = ProcessInfo.processInfo.arguments.contains("-transitionProbe") // phone-build.sh
    static var isRecording: Bool { !isProbeRun && (UserDefaults.standard.object(forKey: recordingKey) as? Bool ?? true) }'
  echo "records: a -transitionProbe launch leaves Last Read, History and the stats alone in the copy"
else
  echo "records: left as the commit has them (QA_KEEP_RECORDS)"
fi
[[ -n "$QA_PREPARE_ONLY" ]] && exit 0

cd $src || exit 1
extra=(); [[ $conf == Debug ]] && extra=(SWIFT_OPTIMIZATION_LEVEL=-O)
log=$O/phone/log/build-$conf.txt
echo "start $conf $(date +%T)"
caffeinate -i xcodebuild build -project Al-Islam.xcodeproj -scheme iPhone -configuration $conf \
  -destination "id=$D" -derivedDataPath $DD \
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
