# Sibling Sync Guide

How to port Al-Islam's shared code into Al-Quran and Al-Adhan, and get both siblings building again. Written
2026-10-13 for the Claude session that runs the next sync. Read this whole file before the first command.
CLAUDE.md stays in force: nothing is committed, no em dashes, PushNotification when the job is done.

## 1. The three apps

All three checkouts sit side by side in `~/Downloads/Islam/`, and the sync toolchain sits there with them,
one folder up from each repo.

| App | Repo | What it ships | Flags it defines |
|---|---|---|---|
| Al-Islam | `Al-Islam-iOS` | everything: Quran, Hadith, prayer times, Islam tab, iCloud Backup, sky weather, stickers | HAS_QURAN HAS_HADITH HAS_ADHAN HAS_TIPS HAS_ICLOUD_BACKUP HAS_WEATHER |
| Al-Quran | `Al-Quran-iOS` | the Quran side and the shared Islam/Settings screens | HAS_QURAN HAS_TIPS |
| Al-Adhan | `Al-Adhan-iOS` | the prayer side and the shared Islam/Settings screens | HAS_ADHAN HAS_TIPS |

- **Al-Islam is the source of truth.** Shared code is written there first and ported to the siblings by this
  sync, never the other way round. A sibling's copy of a shared file differs only where it strips a feature
  it does not have, or names itself.
- **Deployment floors differ.** Al-Islam is iOS 16.0. Both siblings are iOS 15.0, app AND widget (Al-Quran's
  widget sat at 26.5 by accident until 2026-10-13), watchOS 9.0. Shared code must keep its
  `#available(iOS 16, *)` checks even though Al-Islam no longer needs them.
- **Per-app files are never merged:** the two roots (`iPhone/Al-<App>App.swift`, `Apple Watch/Al-<App>App.swift`),
  `Resources/Entitlements*`, every `PrivacyInfo.xcprivacy`, each repo's `project.pbxproj`, and the store copy
  in the sibling's `Docs/`. The language files are not merged either: `sync_localization.py` copies the string
  catalog over whole and WRITES each app's own `InfoPlist.xcstrings` and Siri phrase files from Al-Islam's.

## 2. Ground rules

1. **`--apply` only when Abu asks for it in the message you are answering.** The dry run writes nothing in
   the siblings and is safe any time. A request in an earlier message does not carry forward.
2. Never commit, push, reset, checkout or clean in any of the three repos. Say what is ready instead.
3. Simulators: an iPhone 17 Pro (`xcrun simctl list devices available | grep "iPhone 17 Pro"`), never the one
   Abu has booted. Every `xcodebuild` and `simctl` call needs
   `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
4. Bash in the toolchain is 3.2: no associative arrays, an empty array under `set -u` is unbound.

## 3. The toolchain

| File (in `~/Downloads/Islam/`) | What it does |
|---|---|
| `sync_from_islam.sh <quran\|adhan> [--apply] [--update-base]` | the sync: 3-way merge per file (BASE = Al-Islam at `<sibling>/.sync-base`, OURS = the sibling, THEIRS = Al-Islam's **working tree**), then four checks |
| `sync-manifests/<app>.conf` | `SYNC` prefixes, `EXCLUDE` (never synced), `PER_APP` (never merged), `FLAG` / `FLAG_SKIP`, `ROOT_SKIP`, `L10N_MIRROR` / `L10N_DERIVED` (sync_localization.py's) |
| `sync-report-<app>.txt` | the report every run writes; read it, do not trust a summary of an old one |
| `sync_renames.py` | finds files Al-Islam moved since BASE, so a move ports as one file instead of NEW plus DELETE |
| `sync_build_flags.py` | the sibling's project-level compile conditions; `--apply` writes them |
| `sync_localization.py <quran\|adhan> [--apply]` | the interface languages (pass 3b, also runs alone): copies `Resources/Localizable.xcstrings`, writes the app's own `InfoPlist.xcstrings` (its name, its prompts) and `*.lproj/AppShortcuts.strings` (only the phrases it compiles, per target), sets knownRegions and the catalog build settings, and registers all of it |
| `check_feature_isolation.py` | the LEAK check (section 4) |
| `check_root_wiring.py` | compares the per-app roots' modifiers with Al-Islam's |
| `register_in_pbxproj.py <sibling> <paths...>` | registers NEW files in the sibling's project (the report prints the exact command), a `<lang>.lproj/` file as a language of a variant group; `--move` re-parents moved ones |
| `membership_diff.py <sibling>` | lists files whose target membership differs from Al-Islam's (a widget file also needs the Widget target) |

Report labels: `MOVE`, `NEW`, `UPDATE` (only Al-Islam changed it), `MERGE` (both changed, merged cleanly),
`CONFLICT` (merged with `<<<<<<<` markers left in), `BIN-CONFL` (binary changed on both sides: the sibling's
copy is kept), `DELETE`, `PER-APP`, `FLAG-ADD` / `FLAG-ERROR`, `LEAK`, `ROOT-WARN` / `ROOT-ERROR`,
`LOC-WRITE` / `LOC-PROJECT` / `LOC-REGISTER` / `LOC-DROP` / `LOC-ERROR`. The script exits 1 while any LEAK,
FLAG-ERROR, ROOT-ERROR or LOC-ERROR remains, even after a successful `--apply`.

**`--update-base` only advances `.sync-base` at the end of an `--apply` run.** Never run `--apply` twice
against the same base: the second run 3-way merges your hand-resolved conflict files again and can write
fresh conflict markers over them. Advance the base by hand once a sibling is green (section 5, step 10).

## 4. What a LEAK is

A line that is new in Al-Islam since BASE, that the sibling compiles (its `#if` evaluates true there), and
that names a symbol the sibling will not have, because the symbol lives only in a file the sibling never
receives (`EXCLUDE`, e.g. `iPhone/Adhan` for Al-Quran) or only inside a block it compiles out. Each LEAK
is a compile error waiting to happen. There are three ways to fix one, best first:

1. **Do not send the file at all.** When a NEW file is wholly another app's feature, add
   `EXCLUDE=<path>` to the sibling's manifest and re-run the dry run. One line clears every LEAK in it.
2. **Gate the line in Al-Islam** with the feature's flag (`#if HAS_ADHAN`, `#if HAS_QURAN`,
   `#if HAS_HADITH`, `#if HAS_ICLOUD_BACKUP`, `#if HAS_WEATHER`). Al-Islam defines every flag, so its
   behaviour does not change, the shared file stays identical in all three apps, and future syncs merge
   cleanly. Rebuild Al-Islam after gating.
3. **Strip it in the sibling** only when 1 and 2 do not fit; every later sync then has to merge around it.

Since 2026-10-13 the check also counts what the sibling STRIPPED: a declaration on a line Al-Islam has had
since BASE is available only if the sibling's own copy still declares it, so a new line that uses a property
the sibling deleted from its `Settings.swift` (`notificationFajr` in Al-Quran, `showTransliteration` in
Al-Adhan) is a LEAK "declared in ..., which Al-Quran-iOS stripped from its copy". Before, those passed the
check and failed the build. The same day it stopped flagging `private`/`fileprivate` declarations, locals,
nested types and argument labels (the old `.sheet(` false positive was WidgetGalleryView's
`private static var sheet`).

**Gating idioms that worked** (all no-ops in Al-Islam, which defines every flag):
- An enum whose cases are per domain (`SettingsSearchEntry.Destination`, `HelpDoorArea`, the search scopes):
  `#if` around the cases AND around every `case` arm that names them.
- An array literal cannot hold `#if`: split it (`shared + prayerList`, with `#else let prayerList: [T] = []`)
  or build it in a closure (`{ var x: [T] = []; #if HAS_X; x += [...]; #endif; return x }()`).
- A switch that must stay exhaustive without a `default` that warns in Al-Islam: add
  `#if !HAS_X  case .x: return .general  #endif` arms.
- Copy that names another app's feature ("hadith", "Quran Settings", "Al-Islam's own article"): a small
  `#if`/`#elseif` string enum (`AskAICopy`, `IslamSettingsCopy`), or `AppIdentifiers.appName`.

## 5. The procedure

0. **Before anything, ask Abu two things** (his call, not yours):
   - Commit Al-Islam first? THEIRS is Al-Islam's working tree, so uncommitted Al-Islam work ports too, but
     `.sync-base` records only a commit. A clean Al-Islam makes the recorded base honest.
   - Commit each sibling first? Both carry uncommitted work from 2026-10-13 (privacy manifests, store copy,
     project edits) and Abu's own root edits. A clean start makes the sync one reviewable diff.
1. **Fresh dry run of both:** `cd ~/Downloads/Islam && ./sync_from_islam.sh quran; ./sync_from_islam.sh adhan`.
   Compare against section 6; Al-Islam keeps moving, so the numbers will have drifted.
2. **Shrink the LEAK list before applying.** Read every LEAK cluster (section 6). For each NEW file that
   belongs to another app, add an `EXCLUDE`; for shared lines, gate them in Al-Islam. Re-run the dry run until
   what remains is small and understood. This is cheap and reversible: nothing in a sibling has changed yet.
3. **Apply one sibling at a time**, only with Abu's go-ahead: `./sync_from_islam.sh quran --apply` (no
   `--update-base`). Write down Al-Islam's `git rev-parse HEAD` at that moment; step 10 needs it. Moves and
   their project references are applied by the script.
4. **Resolve every conflict:** `grep -rln '^<<<<<<<' Al-Quran-iOS --include='*.swift' --include='*.plist' --include='*.json'`.
   Take Al-Islam's logic; keep the sibling's own name, strings and stripped features; never bring back a
   feature the sibling withholds. When Al-Islam's side of a hunk is already gated so it compiles right in the
   sibling, take Al-Islam's side: the sibling converges and the next sync merges clean.
   `BIN-CONFL HadithQuotes.json.deflate` (and Al-Adhan's `QuranQuotes.json.deflate`): never copy Al-Islam's;
   run `Al-Islam-iOS/Scripts/build_sibling_quote_packs.py` once the conflicts are resolved (it writes BOTH
   siblings, then `--check` must pass). It cuts every ayah and narration the sibling's Islam tab quotes,
   plus the Reminder of the Day's links and verses.
5. **Register the NEW files** with the `register_in_pbxproj.py` command printed under "next steps" in the
   report, then `./membership_diff.py Al-Quran-iOS`. Widget files need the Widget target;
   `Widget/Quran/ResumeListeningIntent.swift` needs the app AND the widget; Control Center control stubs must
   live in a widget-only file.
6. **Fix the remaining LEAKs** (section 4), plus any FLAG-ERROR. `FLAG-ADD` lines are applied by `--apply`
   (Al-Quran has never defined HAS_QURAN until this lands).
6b. **Languages.** `--apply` ran `sync_localization.py`; fix each LOC-ERROR it printed, then run it again
   alone (`./sync_localization.py quran --apply`) until it prints none. The first port after 2026-10-25
   reports "phrases written in Arabic in the code" while `AppIntents.swift` still holds the sibling's old
   Arabic lines (Al-Islam deleted its own): take Al-Islam's side of that conflict, they are one more ENGLISH
   phrase to Siri. Once the sibling builds (step 9), `Al-Islam-iOS/Scripts/localize_catalog.py sibling
   <its -derivedDataPath>` lists keys only its code has; `--add`, translate and merge them in Al-Islam, then
   run `sync_localization.py` again. Check it in Arabic: launch with `-AppleLanguages "(ar)" -AppleLocale ar_SA`
   and look at the home-screen name (الأذان / القرآن); then in Urdu, `-AppleLanguages "(ur)" -AppleLocale ur_PK`
   (الاذان / القرآن).
7. **Roots by hand.** The per-app roots are never merged, so anything Al-Islam wired into ITS roots since
   BASE has to be ported: `git -C Al-Islam-iOS diff <base> HEAD -- iPhone/Al-IslamApp.swift "Apple Watch/Al-IslamApp.swift"`.
   On 2026-10-13 that was the About You root stage, the warm walk, the deep-link receivers, the post-reveal
   schedule (`ReminderScheduler.rearmAfterLaunch()` lives there, not in AppDelegate), the adhan catch-up at
   launch, and the watch's `quranData.ensureLoading()`. `check_root_wiring.py` only compares modifiers.
   ROOT-WARN `.adhanBannerHost(...)`: Al-Adhan needs it (the adhan banner); Al-Quran records
   `ROOT_SKIP=adhanBannerHost` (its achievement banners go through `.achievementTracking()`).
8. **DELETE and PER-APP:** the `Palestine Poster` deletes are inside an `.xcassets`, so there is no project
   reference to remove. PER-APP entitlements stay as they are (the siblings have no iCloud or WeatherKit
   keys). Since 2026-12-31 Al-Quran's app has CarPlay's key, in a file of its own (`Entitlements-Main.entitlements`): its
   widget and Watch keep `Entitlements.entitlements`, because their App IDs do not carry CarPlay. Al-Adhan has no CarPlay. The siblings got their own privacy manifests by hand on 2026-10-13; touch them only if
   the sync brings in a new required-reason API (UserDefaults, file timestamps, system boot time, disk
   space, active keyboards).
9. **Build until green**, from the sibling's folder:
   ```
   export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
   xcodebuild -project Al-Quran.xcodeproj -scheme iPhone -configuration Release \
     -destination 'generic/platform=iOS' -derivedDataPath <scratchpad>/dd-quran CODE_SIGNING_ALLOWED=NO build
   xcodebuild -project Al-Quran.xcodeproj -scheme iPhone -configuration Debug \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratchpad>/dd-quran-sim build
   ```
   (`Al-Adhan.xcodeproj` for Al-Adhan; `xcodebuild -list` shows its schemes, and the Watch scheme builds the
   watch app.) Then install on the iPhone 17 Pro simulator, launch, and screenshot every tab. Watch for
   features that compiled but are not wired: a root missing `.appearanceEnvironment()` shows a stale accent.
10. **Advance the base by hand** once the sibling is green and Abu has looked:
    `echo <the Al-Islam HEAD from step 3> > Al-Quran-iOS/.sync-base`. Then repeat steps 3 to 10 for Al-Adhan.
11. **Check the store copy.** The siblings' `Docs/App Store/Whats New.md`, `Docs/App Store/Promotional Text.md` and
    `Docs/App Store/App Store Description.md` (rewritten 2026-10-13) describe features that only arrive with this sync.
    (Simple Mode left Al-Islam on 2026-12-30: its line in both listings goes with the next sync.)
    Al-Quran claims Test Mode, the Revision plan, Word Study, Simple Mode and recitation that plays to the
    end of the juz or the Quran; Al-Adhan claims the 3D moon, the skyline, "Did you pray?" from a prayer
    notification, Simple Mode and the accuracy work. Confirm each one landed and works, or tell Abu which
    line to cut.

## 6. The 2026-10-13 port (base `60cd3c0` -> Al-Islam `522c2f3` plus that session's uncommitted gates)

Before the apply, Al-Islam was gated by flag until both dry runs showed 0 LEAKs (Al-Quran 87 -> 0,
Al-Adhan 112 -> 0 on the stricter count of section 4). Fully gated, so a sibling can take Al-Islam's file
as is: `AppDelegate`, `AppLifecycle`, `AboutYouView`, `HelpDoors`, `SettingsSearch`, `SettingsView`,
`Widget/Widgets.swift`, `ControlWidgets`/`ControlSupport`/`ControlIntents`, `AppIntents`. Partly gated:
`Settings.swift` (its app-group preference list is `shared + prayer`), `DailyReminders` (the hadith shelf
path has a `#else` that reads `HadithQuoteSource`; without the Quran it declares its own
`IslamOpenTarget`/`AppNavigation`), `DateView`, `IslamView`, `BeliefsViews`, `TajweedCourse`,
`TajweedFoundations`, `SettingsIslamView`, `SettingsQuranView`, `SettingsAdhanView`, `TipsAndTricks`,
`ViewExtensions`, `RemovalConfirmation`, the Ask AI files, `SplashScreen`, `LaunchScreen`,
`ProfileDashboard`. Moved so every app has them: `AudioSessionLane` (into `ArabicSpeech.swift`),
`dayKey(_:)` (into `Settings.swift`), and `ActionMode`, `ShareAyahRender`, `ShareAllahInk` and
`Color.uiColor` (into the new `iPhone/Helpers/UI/ShareSupport.swift`). Al-Adhan's 99 Names share sheet needs
these.

**2026-11-30: the share sheets share more.** Al-Adhan's 99 Names share sheet (`ShareName.swift`) now also needs
`iPhone/Helpers/UI/ShareCard.swift` (NEW: the card composer every share card uses), `ShareSupport.swift`'s new
views (`ShareStyleRow`, `ShareIncludeChip`, `ShareCardPreview`, `ShareTextPreview`, `ShareSheetActions`,
`ShareCopyMenu`), `CenteredChipFlow` (`Helpers/UI/FocusOverlay.swift`) and `ShareBackdrop`/`ShareInk`
(`iPhone/Quran/Sharing/ShareBackdrop.swift`: UIKit only, nothing of the Quran reader's). If Al-Adhan withholds
`iPhone/Quran/Sharing/`, carry `ShareBackdrop.swift` alone (or move it under `Helpers/UI`) on the next port.
Share Hadith moved out of `HadithComponents.swift` into `iPhone/Hadith/Views/ShareHadith.swift` and
`ShareHadithChain.swift` (both NEW, iPhone target only).

Manifest changes: both exclude `StressWalker.swift` (Al-Islam's root alone runs it); Al-Quran excludes
`NaggingModeView.swift` and `Resources/Data/Moon`; Al-Adhan excludes `iPhone/Islam/Tajweed/TajweedView.swift`
(the Tajweed COURSE screen: its lessons need the Quran text; Foundations ships, and the course's model
ships with its pack left out, so no course door is drawn), `iPhone/CarPlay` and the two weather-only Sky files.

Then both siblings were applied on top of their uncommitted 2026-10-13 work (Abu's choice). All conflicts
were resolved, the new files registered, the roots ported, and both build green (Release device and Debug
simulator, iPhone + Watch + Widget, and Al-Adhan's Complication). Each was run on its own iPhone 17 Pro
simulator ("Claude Sync Quran", "Claude Sync Adhan"). Every shared fix found while building was mirrored
back into Al-Islam, which builds green with all of it.

**Step 10 was done on 2026-10-29** (section 9): both `.sync-base` files now say `9858a35`, the first commit after
the port, which holds the gates.

Store copy the port did NOT make true (step 11, Abu to decide): both siblings' Whats New say "150 Tips &
Tricks" (Al-Quran shows 78, Al-Adhan 83); Al-Adhan's "a Free Palestine poster with the Dome of the Rock" is
not new (the poster was deleted by this sync, the wallpaper is 2.6.4's); Al-Quran's "Tajweed Foundations is
now a 58-lesson course" (the course is a separate Tajweed Course tile); Al-Quran's App Store Description says
Ask AI cites "only the ayahs it shows" (it now cites tafsir, articles and duas too).

## 6b. Arabic for the siblings (staged 2026-10-25, not applied)

Abu: "write the code for al adhan and al quran WITHOUT updating them now". Nothing in either sibling changed.
What is ready: `sync_localization.py` (new), the L10N lines in both manifests, variant groups in
`register_in_pbxproj.py`, pass 3b in `sync_from_islam.sh`, and `localize_catalog.py sibling` in Al-Islam.
Their dry runs: Al-Adhan gets the catalog, an InfoPlist.xcstrings of 5 keys (الأذان, the three location
prompts, the photo prompt) and 25 Siri phrases on each target; Al-Quran gets the catalog, 2 keys (القرآن, the
photo prompt; it declares no location prompt) and 64 phrases on the iPhone, 44 on the Watch (no Open Surah
there). Both also get `ar` in knownRegions and catalog symbols off. Their Arabic store listings are staged
in `~/Downloads/Islam/sibling-staging/<App>-iOS/Docs/Arabic Listing.md`, to copy into each sibling's `Docs/`.
Verified on APFS clones in a scratchpad (`cp -cR`, toolchain copied, Al-Islam symlinked), never the siblings:
`--apply` wrote and registered everything and a second run changed nothing; both clones built (Al-Adhan's only
warnings are its old `lock()`/`unlock()` calls, Al-Quran had none, and no "phrase is not used" warning); the
bundles carry الأذان / القرآن and their phrase files on the iPhone and the Watch; Al-Adhan launched right to
left in Arabic. On the clones the siblings' old `AppIntents.swift` still had their 20 Arabic-in-code phrases:
the pass names them as a LOC-ERROR until the merge (or a hand edit) removes them.

**Urdu (2026-10-26), staged the same way.** The pass needed one change: `APP_WORD` became a pattern per
language (`"تطبيق %s"`, `"%s ایپ"`), since Urdu names the app before its word. Dry runs: both siblings get
`ar, ur` in knownRegions and 0 LOC-ERRORs. On fresh APFS clones (`sibtest3` in that session's scratchpad)
`--apply` wrote Al-Adhan's Urdu prompts as «الاذان ایپ … استعمال کرتی ہے» and its home-screen name الاذان,
Al-Quran's القرآن and photo prompt; a second run changed nothing. Its only errors were the 10 Arabic-in-code
phrases above, which the real merge removes. No Urdu AppShortcuts.strings: Siri has no Urdu. Urdu store
listings are staged beside the Arabic ones (`Urdu Listing.md`).

The whole sync's dry run that day: Al-Adhan 131 LEAKs and 107 conflicts, Al-Quran 87 and 130 (superseded by section 9). Every LEAK
sits on a line changed since HEAD; most are Arabic rewrites (`return "Khatm"` became `String(localized:)`) of
lines a sibling had stripped, in `Achievements.swift` (101 / 56) and `ProfileView.swift` (18 / 7): resolve
by keeping the sibling's deletion and taking Al-Islam's wording for the lines it kept, or gate the badges
by domain in Al-Islam first (section 4). The rest is the stale base: `.sync-base` is still `60cd3c0` (step 10
of the 10-13 port never ran), so the real port also needs everything else since then (section 5).

## 7. Traps from earlier syncs

- **MOVE-EXCL leaves the old file behind.** Excluding a moved file's NEW path keeps the sibling's copy at the
  OLD path, which then duplicates declarations that moved into other new files (Al-Adhan's
  `iPhone/Islam/TajweedView.swift` vs `Tajweed/TajweedFoundations.swift`). Delete it and its project
  reference by hand.
- **A flag the sibling never had.** Al-Adhan defined no `HAS_ADHAN` before 2026-10-13, so every
  `#if HAS_ADHAN` block in its own files compiled in for the first time with that apply.
- **`add_membership.py`** took the FIRST target's build phases for any target name until 2026-10-13 (a
  Watch resource landed in the Widget target); it now reads one target block at a time.
- **Widget-only intent stubs** must sit in a file the sibling receives: the Qibla and Prayer Times halves are
  in `Widget/Adhan/FastingLiveActivity.swift`, the recitation toggle's in `Widget/Quran/LastListenedSurahWidget.swift`.

- **Moves.** Al-Islam's 2026-10-07 subfolder move would have made ~150 files NEW beside the siblings' old
  copies; the sync has been move-aware since 2026-10-11. If a moved file shows up as NEW plus DELETE, the
  rename was not detected: fix `sync_renames.py`, do not copy by hand.
- **Shared files compile in several targets.** In Al-Islam, `Settings.swift`, `SettingsQuran.swift` and
  `QuranData.swift` compile in four targets (app, watch, widget, complication). A symbol they use must exist in
  every target that compiles them, in each sibling too.
- **iOS 15.** Anything Al-Islam calls without an availability check because its floor is 16 fails to build in
  a sibling. Add the `#available` check in Al-Islam, not a sibling-only patch.
- **iCloud Backup, Hadith and weather are Al-Islam only.** Their files are excluded and their flags are
  `FLAG_SKIP`; a LEAK naming `CloudBackupManager`, a hadith model or `SkyWeather` means a missing gate.
- **Al-Quran's Clear Quran text was patched by hand on 2026-12-25** (the 49 ayahs of an older online wording, with
  Abu's go-ahead): `quran.qpk`, `manifest.json`, `quran-search.qsp`, `CrossLanguageLexicon.bin` and
  `quran-en.svec`. At the next port take Al-Islam's own copies of all five together; they
  carry the same words, and the footnotes too once their code is ported. Al-Adhan never had the old wording.
  On 2026-12-26 three small things followed by hand, all of which Al-Islam already has: `QuranSemanticCorpus` counts
  Hafs's 6,236 ayahs only and `quran-en.svec` holds those (it held 6,286, so every phone showing Hafs alone refused it and
  built its own); the hizb, ruku and manzil search skips ayahs the shown reading does not have ("hizb 60" ended on a
  blank 114:7); and `-exportSemanticPacks` / `-auditSemanticPacks` are connected in `Al-QuranApp.swift`.
- **Exit 1 is normal** until the last LEAK is gone; read the report, not the exit code.

## 8. Done means

Both siblings build for device (Release) and simulator with 0 errors, launch on the iPhone 17 Pro simulator
with every tab working, `sync-report-<app>.txt` shows 0 LEAKs, 0 FLAG-ERRORs and 0 ROOT-ERRORs, `.sync-base`
is advanced, and the store copy matches what shipped. Then tell Abu what changed in each repo, uncommitted.
# Target-specific navigation chrome

Al-Quran and Al-Adhan use ordinary Settings tabs. Do not assign the Settings tab a
`.prominent` or `.search` `TabRole` in either companion app. Al-Islam may keep its
own role behavior when that behavior is intentionally different.

Since 2026-12-01 the Islamic Journal is in Worship & Remembrance in every app
(`IslamDestination.group`). The same day the section became two rows of three in every app: Dua,
Dhikr and Tasbih, then the 99 Names, the journal and the phone's Rakah Counter
(`RakahCounterPhoneView`, iPhone/Islam/Dua/RakahCounterPhoneView.swift, and since 2026-12-22 its counting
in RakahFloorCounter.swift beside it; the companion apps need both in their targets, and
RakahTrackerLink.swift in the iPhone and Watch targets: the counter's question for the Prayer Tracker,
all of it inside `#if HAS_ADHAN`, so it is in Al-Adhan and compiles to nothing in Al-Quran). The Names and the journal were full rows until then; `fullRowResources` now
holds only the Qiraat Explorer. Arabic Practice joined Arabic & Tajweed
the same day, after Arabic Alphabet (the alphabet's practice shelf, moved out as Arabic Grammar was).
Al-Islam's section is then two rows of three: Arabic Alphabet, Arabic Practice, Arabic Grammar, then
Quran Words, Tajweed Foundations, Tajweed Course. Al-Adhan's (Learn until 2026-11-25) is a row of
three, Arabic Alphabet, Arabic Practice and Arabic Grammar, then Tajweed Foundations as a full row
(Al-Adhan ships neither the Tajweed Course nor Quran Words). Since 2026-12-24 the section is three rows
of three, one a subject: Arabic Alphabet, Quran Words, Arabic Practice; Grammar Foundations, Grammar
Course (`arabicGrammar`, renamed), Grammar Practice; Tajweed Foundations, Tajweed Course, Tajweed
Practice. Tajweed Practice needs the lesson pack, so it is listed only where the Tajweed Course is.
New files: GrammarFoundations, GrammarFoundationPages (phone and watch), GrammarFoundationFigures,
GrammarTest, GrammarTestViews, GrammarPracticeView, TajweedPracticeView and LessonSlides (phone). Since 2027-01-01 also
GrammarEndingDrills (phone): Guess the Ending reads `WordEndingStore`, so a sibling that takes it also needs
WordEndings.swift, WordEndingMore.swift, WordSmallLetters.swift and `WordEndings.json.xz`. Until 2026-12-01 the journal was Quran &
Arabic's full row in Al-Islam and its third tile in Al-Adhan. Keep this
synchronized if the companion Islam resource catalog is copied or regenerated. A count that is
not a multiple of three closes its grid with a row of two, or one full row (`resourceRows`);
Faith & Knowledge draws its last four as two rows of two (`IslamDestination.pairedResources`).
The Qiraat Explorer is Arabic & Tajweed's last full row while Show Riwayah / Qiraah is on
(`IslamDestination.showsQiraatExplorer`, since 2026-11-30), only where the Quran ships: it is
never listed in Al-Adhan.

## 9. The 2026-10-29 prep: what the next port starts from

Abu (2026-10-29, 4.6.6 Save 10 committed, clean tree): "make sure everything is good in Al Islam ... then double
check all syncing files and get to work"; the port itself goes to another session. Everything below is
UNCOMMITTED in Al-Islam (and the two `.sync-base` files in the siblings) until Abu commits.

**Al-Islam verified green that day:** Debug build of every target for the simulator, Release build for
`generic/platform=iOS` (0 errors; the 4 warnings are old: two unused `withAnimation` results, two
`joined` actor-isolation notes), UnitTests 507 passed, 5 skipped by design, 0 failures; `localize_catalog.py
check` 0 problems in Arabic and Urdu and `todo` 0 keys in both (the 115 riwayah profile texts from
QiraatProfiles.swift were translated that day); `verify_islam_corpus.py` OK; `check_cloud_manifest.py` every
key classified; `build_sibling_quote_packs.py --check` OK for both siblings' current packs (rebuild them after
the apply all the same, their Islam sources change).

**The base.** `.sync-base` was still `60cd3c0` (09-16) in both siblings, so a dry run re-reported the whole
10-13 port. Evidence for the new base: of Al-Adhan's 280 shared files, 246 are byte-identical to Al-Islam at
`9858a35` ("Version 4.6.5", 10-14) against 216 at `522c2f3`; Al-Quran 203 against 171; the one file identical
to the older commit only is `Resources/Data/Hadith/manifest.json`, which the siblings keep their own copy of
anyway. Both files now hold the full hash of `9858a35`.

**The dry runs after the prep (from `~/Downloads/Islam`, `./sync_from_islam.sh quran; ./sync_from_islam.sh adhan`):**

| | Al-Quran | Al-Adhan |
|---|---|---|
| LEAK | 0 (was 87) | 0 (was 131) |
| NEW | 23 | 21 |
| UPDATE / MERGE / CONFLICT | 159 / 6 / 12 | 135 / 4 / 10 |
| DELETE | 2 | 1 |
| FLAG-ERROR / ROOT-ERROR / LOC-ERROR | 0 / 0 / 0 | 0 / 0 / 0 |
| ROOT-WARN | `.appUpdatePrompt(...)` | `.appUpdatePrompt(...)` |

Both exit 0. Read `sync-report-<app>.txt` again before applying; Al-Islam may have moved.

**How the LEAKs went to 0 (all in Al-Islam, no-ops there since it defines every flag):**
- `Achievements.swift`: the badge families are gated, cases and every switch arm (`#if HAS_ADHAN` prayer,
  `#if HAS_QURAN` Quran + listening + library, `#if HAS_HADITH` hadith; dhikr everywhere), the `Family` enum
  too, `AchievementsStore.performRefresh` and `AchievementWatcher`. A sibling takes this file AS IS.
- `ProfileView.swift`: `ProfileStats` fields, computed fractions and `==` gated by family;
  `ProfileStats.current(settings:quranData:)` exists under `HAS_QURAN` and `current(settings:)` without it
  (SettingsView already called both); `compute(settings:)` holds the prayer, hadith and dhikr numbers and
  `compute(settings:quranData:)` adds the Quran's on top. The row caption and the hero rings carry the
  siblings' variants (`#elseif`: the plan streak and "prayers marked", the Coverage ring). Take Al-Islam's side.
- `DailyHub.swift` and `JournalView.swift`: the Quran and hadith stores, sections, margin notes and the attach
  sheet gated; `JournalMarginNote.Source` keeps both cases everywhere, the title switch has `#else` arms.
- `IslamView.swift`: the two locators (`masjidLocator`, `halalFoodLocator`) gated `#if HAS_ADHAN` at the cases
  and all 10 arms (they ride with the prayer side's location; Al-Quran had stripped them).
- `Settings.swift`: `homeLocation`, `favoriteLocations`, `datePrayers`, `dateFullPrayers`,
  `adhanNotificationSound`, `alertToneSound` under `#if HAS_ADHAN`; `notificationsEnabledDidChange()` and its
  notification name MOVED here from SettingsAdhan.swift (Al-Quran has the switch, not that file), the two
  prayer-scheduler calls inside gated (`nextNotificationPassGeneration` is internal now, not private).
- `Scripts/gen_settings_slices.py` carries a field's `#if` onto its forwarder; `SettingsSlices.swift`
  regenerated (46 lines of `#if HAS_ADHAN`). Rerun the generator after any Settings.swift field change.
- `SimpleTrims.swift`: `markedRecently` (takes `PrayerMark`) under `#if HAS_ADHAN`.
- `JoinSeparator` moved from AdhanStructs.swift to `iPhone/Helpers/System/Localization.swift` (every target;
  CustomRangeSheet uses it). `QiraatProfiles.swift`: `RiwayahDifferencesSection` under `#if HAS_QURAN`.
- Manifests: both EXCLUDE the four hadith study packs (`HadithChains.qpk`, `HadithNarrators.qpk`,
  `HadithIsnadTrees.qpk`, `SimilarHadiths.qpk`); no reader for them outside the Hadith tab.
- Deleted two dead files no target compiled (`iPhone/Quran/TajweedColors.swift`,
  `iPhone/Helpers/WatchSearchField.swift`, 4.3.1 leftovers); the siblings hold the same unregistered copies,
  the sync reports them as DELETE.

**Still by hand during the port (section 5 as written, plus):**
- Roots (step 7): `git -C Al-Islam-iOS diff 9858a35 HEAD -- iPhone/Al-IslamApp.swift` is 25 lines:
  `.appUpdatePrompt()` above `.appReviewPrompt()` (the ROOT-WARN; `AppUpdateCheck.swift` is NEW for both and
  looks the app up by bundle id, so both roots take it), three `@ObservedObject` slices on `MainTabView`
  (`AdhanSettings`, `QuranDisplay`, `SystemSettings`), the `AppNavigation.shared.$pendingHadith` receiver
  (Al-Islam only), `QuranPlannerReminder.dropIfSwitchedOff()` after `rearmAfterLaunch()` and the
  `notificationsEnabledDidChangeNotification` receiver that re-arms (Al-Quran needs both; Al-Adhan the
  re-arm without the planner line), and the DEBUG `-launchTabAdhan` argument. The watch root is unchanged.
- Conflicts: the 12 / 10 files are the gated ones above plus `SplashScreen`, `CreditsView`, `Globals`,
  `RemovalConfirmation`, `SunnahReminders`, `MushafReader` (Al-Quran) and `NamesDepth`, `QiraatProfiles`
  (Al-Adhan). Where Al-Islam's side is gated, take it whole: that is the point of the gates.
- Strings only a sibling compiles, for `localize_catalog.py sibling <dd> --add` after its first green build:
  "Your reading and badges" (Al-Quran), "Your prayers and badges" and "%lld prayers marked" (Al-Adhan), and
  whatever else that build lists. Translate in Al-Islam, then `../sync_localization.py <app> --apply`.
- The hadith quote packs (step 4), the NEW-file registration command in each report (step 5), the privacy
  manifests only if a new required-reason API arrived (none did since the base), and the store copy (step 11
  and 6b's Arabic and Urdu listings).
- Step 10 afterwards: the base for both siblings is Al-Islam's HEAD at the moment of the apply.


## 10. The 2026-10-29 port (base `9858a35` -> Al-Islam `228c2f4` plus that day's uncommitted gates)

Abu: "okay lets go port al islam to al adhan al quran". Applied, resolved, built and launched; nothing committed
in any of the three repos. Rollback clones of both siblings as they were before the apply: the session
scratchpad's `pre-port/` (APFS `cp -cR`, with the two manifests).

**Step 10 is still open.** The base must name a commit that holds the gates below, and they are uncommitted.
Once Abu commits Al-Islam, write that commit's full hash into `Al-Quran-iOS/.sync-base` and
`Al-Adhan-iOS/.sync-base` (both still say `9858a35`). Until then a dry run re-reports the intentional
differences: Al-Quran 4 CONFLICT / 4 MERGE (Globals, Settings, CreditsView, SunnahReminders), Al-Adhan
2 CONFLICT / 3 MERGE (Globals, CreditsView), both with 0 NEW, 0 UPDATE, 0 LEAK, 0 ROOT and 0 LOC lines.

**Gated in Al-Islam during the port (no-ops there; every Al-Islam target defines every flag):**
- `Settings.swift`: the whole prayer section, from `prayersData` through the optional prayer times, is one
  `#if HAS_ADHAN` block, and `dailyRolloverAtFajr` with its two memos is another. The Allow Notifications
  switch (`notificationsEnabled`, its notification name, `notificationsEnabledDidChange()`) moved above the
  block, since every app has it. `SettingsSlices.swift` regenerated (`gen_settings_slices.py`).
- `TabSections.swift`: the file compiles under `os(iOS) && (HAS_ADHAN || HAS_HADITH)`. In Al-Quran every case
  compiled out and the empty enum raised 16 "will never be executed" warnings.
- `WelcomePages.swift`: the Simple or Full question on the Discover page is `#if HAS_ICLOUD_BACKUP`, the flag
  Abu's own 2026-10-14 sibling gate used (both siblings skipped the question at first launch).
- `IslamView.swift`: `bannerResources` and `closingRowResources` followed `TajweedLessonsStore.isBundled`
  until 2026-11-25; both are gone. `IslamDestination.group` follows it now: without the course (Al-Adhan)
  the journal is a Arabic & Tajweed tile, per "Target-specific navigation chrome" above.
- `NamesDepth.swift`: the verse list is `#if HAS_QURAN`, with Al-Adhan's by-reference rows as the `#else`.
- `StudyKit.swift`: the unused `withAnimation` result (an old warning in all three apps).

**Resolved by hand:**
- Taken whole from Al-Islam (their stripped lines are behind the new gates): Achievements, ProfileView,
  DailyHub, JournalView, IslamView, SplashScreen in both; QiraatProfiles and NamesDepth in Al-Adhan;
  RemovalConfirmation and MushafReader in Al-Quran (Al-Quran's own 10-14 `reportAnchor` save is redundant
  with Al-Islam's same-page save in `reseedToStartingPage` and was dropped).
- Kept the sibling's: app names in `Globals.swift` (plus the new `displayName`), the creator line and story in
  `CreditsView.swift` (now `String(localized:)`), Al-Quran's prayer-free `Settings.swift` (`SettingsHost`,
  `@Setting`, the Hafs PDF argument and the master switch added) and its own `SunnahReminders.swift`.
- Roots: `.appUpdatePrompt()` in both; Al-Quran also observes `QuranDisplay` and `SystemSettings`, drops a
  switched-off planner reminder after `rearmAfterLaunch()`, and re-arms on Allow Notifications; Al-Adhan
  observes `SystemSettings` (it has no reminder scheduler to re-arm).
- Al-Adhan's `iPhone/Islam/QiraatIsnad.swift` (a hand-kept copy of Al-Islam's Quran-side file) refreshed: the
  diagram types now live in the shared `Islam/Content/IsnadDiagram.swift` and duplicated. The other hand-kept
  copies, `RiwayahIdentity.swift` and `ProfanityFilter.swift`, needed nothing this time; check all three on
  every port (`find` the sibling's Swift files that have no Al-Islam path).
- Al-Adhan's Watch target gained `CreditsView.swift` and `SplashScreen.swift` (`membership_diff.py`).
- Quote packs rebuilt (`build_sibling_quote_packs.py`, `--check` OK). The staged Arabic and Urdu App Store
  listings copied into both siblings' `Docs/`.
- 53 strings only a sibling's code has (27 Al-Adhan, 25 Al-Quran, 1 revived) added with `sibling --add`,
  translated into Arabic and Urdu in Al-Islam's catalog (validate and check: 0 problems), then
  `sync_localization.py <app> --apply` for both.

**Trap found: the slices hide LEAKs.** `check_feature_isolation.py` reported 0 LEAKs while Al-Quran failed to
build with 174 errors in `SettingsSlices.swift`: every forwarder declares a property of the same name as the
`Settings` field it forwards, so the checker found a declaration the sibling compiles. A field the sibling
stripped from `Settings.swift` must sit under a `#if` there, so the generator gates its forwarder too. Until
the checker learns to skip the slices file as a declaration site, build each sibling before believing a 0.

**Verified:** both siblings build for the simulator and for `generic/platform=iOS` (Release, widget and watch
embedded): Al-Quran 0 warnings, Al-Adhan only its old `lock()`/`unlock()` in QuranQuoteSource.swift. Root
wiring 0 errors, 0 warnings. Al-Islam's build and unit tests after the gates are in the port's report.

**Store copy (step 11):** both siblings are still at 2.6.5 and their What's New describes the 10-13 port, all of
which is still there. This port brings 4.6.6's features (Arabic and Urdu, the Sunnah library, the grammar and
letter pages, the welcome pages, Al-Quran's Tajweed Test and custom range sheet, Al-Adhan's clock change notice
and Islamic date banner); the version bump and a 2.6.6 What's New are Abu's call.

## 11. Shared links: what is ready for the siblings (2026-11-16, the feature is not ported)

Abu asked for "the foundations for Al Adhan and Al Quran" and then said not to merge anything into the other
apps: foundations only. Later the same day he asked for the wrong App Store numbers to be fixed and left the
link name to me, so each sibling now has its own identity (the last part of this section). The feature itself
is not in either sibling. This is what waits for the next port.

**Already in place (Al-Islam's repository and the links site):**
- The site (`Website/public`, published as the `theabubakrabu.github.io` repository) has a folder per app,
  `/alislam/`, `/alquran/`, `/aladhan/`, each with its own page, icon and App Store id, and ONE association
  file that gives each app's id its own folder. `UnitTests/AppLinkTests.swift` pins the three entries. Nothing
  on the site has to change when a sibling gains the feature. See `Website/README.md`.
- `AppIdentifiers.linkScheme` is derived from `appName` ("alquran", "aladhan") and `linkPath` from the scheme,
  so the merge of Globals.swift cannot hand a sibling Al-Islam's address. `QuranDeepLink.scheme` (the ayah
  widgets' taps) reads the same constant, so after a port Al-Quran's widgets and its link reader agree.
- The 2026-11-16 dry runs: `iPhone/Helpers/System/AppLink.swift` arrives as NEW in both, and no LEAK names a
  shared-link line (Al-Quran 0 leaks in all; Al-Adhan's 19 are RiwayatColorCode, SettingsControls and
  JumpIndexRail). The router already falls back by flag (`#if HAS_QURAN`, `#if HAS_HADITH`: the Islam tab).
  A zero from the checker is not a build: build each sibling before believing it (section 10's trap).
- Since 2026-11-23 the grammar has `tajweed=<TajweedTopic.linkKey>` (a Tajweed Foundations page, e.g.
  `tajweed=hamzatul-wasl`), with `IslamLinkedPage.tajweed` in both copies of the enum and a `tajweed` kind in
  `Website/public/links.js`. Tajweed Foundations is in all three apps, so this arm needs no flag.
- Since 2026-11-24 it also has `lesson=<id>` (a Tajweed Course lesson, `IslamLinkedPage.lesson` in both
  enum copies), `tafsir=`, `translations=` and `qiraah=` (`s:a`, an ayah's sheet over the reader, `#if
  HAS_QURAN`), and `explanation=` (`slug:reference` for a shelf hadith's explanation, or a bare Hadith
  Encyclopedia id; `#if HAS_HADITH`). The sheets are presented by `MainTabView` from `AppLinkSheets`
  (AppLink.swift), so the port adds its `linkSheet` state, `.onReceive` and `.sheet` there. AppLink.swift
  also carries `ScriptureCitations` (the article and tafsir citations that open their ayah or hadith),
  `PageShare`, `ShareCircleButton` and `SearchBarWithShare` (the share button beside a search bar).
- Since 2026-12-07 it also has `grammar=<ArabicGrammarTopic.linkKey>` (an Arabic Grammar page, e.g.
  `grammar=verb-forms`), with `IslamLinkedPage.grammar` in both enum copies and a `grammar` kind in
  `Website/public/links.js`. The siblings still have the older grammar (no `ArabicGrammarTopic.linkKey`), so
  the arm needs ArabicGrammarFoundations.swift ported with it. Each page shares from the navigation bar
  (`articleShareButton`), since a grammar page has no search bar.
- Later on 2026-11-24: `OpenInTabButton` (AppLink.swift) draws the one "Open in Quran" / "Open in Hadith"
  door, whose words and tab symbols are `OpenInTab` in `iPhone/Islam/Beliefs/PillarsView.swift` (iPhone and
  Watch). `OpenInTab.quranTitle` is read by DailyReminders, DailyHub, SunnahReminders and the Qiraat Explorer,
  so a sibling that ports any of those needs PillarsView.swift's `OpenInTab` too. A page's own search grew
  `searchablePage(...)` (ViewExtensions.swift), `articleAnchor(_:)` and `ArticleSearchKind` (IslamSearch.swift)
  and `IslamArticle.Section.anchor` (IslamArticles.swift): they travel together.
- Still 2026-11-24 (Abu: "Al Quran doesn't support Hadith and Al adhan doesn't support either ... if it
  doesn't exist it's similar to what it was before"): `AppLink.opensInThisApp` is false for a Quran link
  without `HAS_QURAN` and a hadith link without `HAS_HADITH`. `OpenInTabButton` draws nothing for such a
  link, a quote card's footer is plain words again (`ScriptureQuoteBody.openLink`), and `ScriptureCitations`
  links "(Quran 2:185)" only under `HAS_QURAN` (hadith citations were already `HAS_HADITH`). The reminder's
  "Open in Hadith" was already inside `#if HAS_HADITH`; `.hadithTab` keeps its arrow symbol without it.
  Miracles' page search and AI text read `QuranData`, so they are `#if HAS_QURAN` with the plain
  `.selectableArticleList()` in Al-Adhan. `QuranSurahNames` (QuranQuote.swift) names a cited surah from
  `QuranData` and is nil without `HAS_QURAN`, so Al-Adhan's quote cards keep "Quran 5:3"; its hand-kept
  `QuranQuoteSource` compiles unchanged (the transliteration line was taken back out the same day: quote
  cards are Arabic and English only).
- Later still on 2026-11-24 (Ask AI's filters and the locators): `AskAIScope.available` offers Quran only
  under `HAS_QURAN`, Hadith only under `HAS_HADITH` and Prayer Times only under `HAS_ADHAN`, so Al-Quran
  shows Everything, Quran, Articles and Duas, and Al-Adhan Everything, Articles, Duas and Prayer Times; a
  saved choice the app does not offer reads as Everything. `AskAIPrayerRequest` (a named place or another
  day, computed like City Prayer Times) and its use in AskAIRetrieval.swift are `#if HAS_ADHAN`, and so is
  the `.cityPrayer` source's door to `PrayerTimesMapView` (AskAIChat.swift); the enum case itself is
  unconditional, so saved transcripts decode in every app. The redesigned locators (MasjidView.swift) are
  listed only under `HAS_ADHAN`, as before.

**By hand at the port, per sibling (none of it merges by itself):**
1. `AppNavigation` (`pendingTab`, `pendingHadithBook`, `IslamOpenTarget.resource/.page`, `IslamLinkedPage`)
   lives in `iPhone/Islam/Daily/DailyReminders.swift` and, for apps with the Quran, in
   `iPhone/Quran/Models/SunnahReminders.swift`. Both report CONFLICT in the dry runs: keep the link additions.
2. `Resources/Info-Main.plist`: register the app's own scheme under `CFBundleURLSchemes`. Al-Quran
   registers `alquran` since 2026-11-16 (done). Al-Adhan registers none: add `aladhan`.
3. Entitlements (PER_APP): add `com.apple.developer.associated-domains` with
   `applinks:theabubakrabu.github.io` to the main app's file (`Resources/Entitlements.entitlements` in
   Al-Quran, `Resources/Entitlements-Main.entitlements` in Al-Adhan), and turn on Associated Domains for that
   App ID before an Xcode Cloud build (the cloud cannot create what the portal lacks).
4. The iPhone root (`iPhone/Al-<App>App.swift`, never merged): `.onOpenURL { AppLinkRouter.open($0) }`,
   `.onContinueUserActivity(NSUserActivityTypeBrowsingWeb)`, the `$pendingTab` receiver and `land(on:)`
   (Al-Islam's root, the block under "A shared link"). Al-Quran's current `.onOpenURL`
   (`QuranDeepLink.parseAyah`) is replaced by the router, which reads the widget form too.
5. Prove it: install on a simulator, wait about twenty seconds for the association file, then
   `xcrun simctl openurl <udid> "https://theabubakrabu.github.io/alquran/?quran=2:255"`. An open that lands in
   Safari on the first try and in the app on the second was the fetch still running.

**Each sibling's own identity (fixed 2026-11-16, in the siblings too, uncommitted there):**
- The App Store number. Both siblings carried Al-Islam's `6449729655`, so "Leave a Review" (Settings and
  About), the copied review link and "Share <app>" opened Al-Islam. Two causes, both from merged files:
  Globals.swift held one written-out `appStoreID`, and SettingsView.swift wrote the number into two review
  links. Now `AppIdentifiers.appStoreIDs` lists the three numbers by bundle id (Al-Quran `6474894373`,
  Al-Adhan `6475015493`), `appStoreID` picks the app's own, and every review link reads it. The lines are the
  SAME text in the three apps on purpose: whichever copy a merge keeps is right.
  `AppLinkTests.testTheStoreNumberIsThisAppsOwn` refuses a review link with a written-out number, and
  `testEachAppOwnsItsFolderOfTheSite` holds each web page to the same three numbers. The update check was
  never affected (it looks the listing up by bundle id).
- The link name. Al-Quran registered `alislam` (it rode in with a merge), so with both apps on one phone
  iOS could hand an `alislam://` link to either. It registers `alquran` now, its Globals.swift has the same
  `linkScheme` / `linkHost` / `linkPath` lines as Al-Islam, and its `Widget/Quran/QuranWidgetSnapshot.swift`
  is Al-Islam's byte for byte, so its ayah widgets tap through `alquran://ayah/2/255`. Al-Adhan was not
  touched here: it registers no scheme and has no ayah widgets.
- At the next port, the merge of Globals.swift REPEATS these identity lines (the number block in both
  siblings, the link block too in Al-Quran): the sync base predates them, so git sees two separate
  insertions and keeps both, and the build stops on a redeclaration. Delete the second copy; the two are
  identical. The review links in SettingsView.swift and Al-Quran's plist and widget file come through as
  they are (checked with `git merge-file` against the base on 2026-11-16).
