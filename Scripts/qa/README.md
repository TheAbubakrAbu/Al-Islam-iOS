# QA scripts

The tools behind the 2026-09-28 quality audit (`Docs/Engineering/Quality Guide.md`, Appendix A), kept so any session
can rerun the baseline. Every script writes under `QA_OUT` (a scratch folder you choose) and targets the
iPhone 17 Pro simulator on the newest runtime (`device.sh`; `QA_UDID` overrides it).

    export QA_OUT=/tmp/al-islam-qa
    Scripts/qa/baseline.sh            # build, sweep, analyze, audits, idle counters, launch stopwatch

One at a time:

| Script | What it does |
| --- | --- |
| `build.sh <tag> [Debug\|Release]` | builds the iPhone scheme, lists errors and Swift warnings, installs a Debug build |
| `sweep.sh <udid> screens.txt <tag>` | one cold launch per screen: full log, screenshot, alive and crash status |
| `analyze.py <tag>` | error and fault lines per screen from a sweep, known noise filtered |
| `audits.sh <udid>` | the in-app DEBUG audits (packs, alignment, rollover, verifiers) |
| `idle.sh <udid>` | 20 s of publish and render counters per screen; the bar is zero publish lines |
| `settings_actions.sh <udid> <tag>` | one settings flip per screen (`-settingsProbe`): Settings publishes and body evaluations per label it caused |
| `settings_probeshots.sh <udid> <tag>` | screenshot pairs around one settings flip per screen; an identical pair is a stale view |
| `settings_observers.py --stale` | from the source, no simulator: a view that draws from a setting must observe the slice that owns it (STALE), or take a snapshot and be built by a view that observes it (HOST); exits 1 on either, `ALLOW` in the script holds the deliberate one-time reads |
| `launch.sh <udid> [runs]` | `-launchTiming` medians per start screen, and a `MISSED` line for any tab the walk behind the cover did not build on every launch |
| `scroll.sh <udid> [screens] [runs]` | the scroll stopwatch (`-scrollProbe`, ScrollProbe in StressWalker.swift): one six-second scroll per line of `scroll-screens.txt`, one `SCROLLPROBE` line each (frames per second, late ms per second, main-thread ms per second, the List's section and row counts, one full layout pass in ms) |
| `transitions.sh <udid> [screens] [runs]` | the transition stopwatch (`-transitionProbe`, TransitionProbe in StressWalker.swift): one launch per line of `transition-screens.txt` (`name\|launch arguments\|script`), one `TRANSITION` line per step marked `m:<name>:` (a tab switch, a surah or a hadith opening, list to pages, back): main-thread CPU the action cost, the longest gap between two frames, ms until the main thread went quiet, a spinner seen or not. A step ends after six quiet 100 ms windows (three cut a slide, a page turn or one of the app's own 0.35 s waits short at random). With `-renderCounter` each line ends in `bodies=`: which counted views' bodies ran during that step and how often, the first thing to read when a step costs more than it should. Steps beyond a tap: `turn` / `turn:back` (one mushaf page), `settings:<page>` (a Settings page pushed mid-walk), `post:<name>[:<argument>]` (posts `AlIslamDebug<name>` to a DEBUG hook on the screen in front, for a state no tap reaches: `post:HadithSelect:2`, `:bookmark`, `:clear` drive a hadith chapter's Select mode), `rest:<seconds>` (the clock runs that long and never ends early: what a screen costs standing still), `glide:<seconds>` (the scroll stopwatch's scroll of the list in front, written as a `SCROLLPROBE` line named by the step). Since 2026-12-24 each line also says how fast the processor was when the step ended: `thermal=` (0 to 3), `lpm=` (Low Power Mode) and `clock=` (the main-thread ms one fixed sum took, about 2 ms on this Mac; a session that ran at two speeds shows as two groups of it). `-probeLoad <n>` keeps n busy threads beside the walk, to see whether a busy processor is a fast one for the main thread. `-probeHz <n>` is the rate the stopwatches' own display link asks for (exactly n; an iPhone gives more than 60 only to a build with `QA_120=1`, see `phone-build.sh`). For the Adhan tab's compass, which a simulator does not have: `-fakeHeadingStream <a second>` makes up readings as a phone on a table gives them (`-fakeHeadingBase <degrees>`, `-fakeHeadingSweep <degrees a second>`), `-compassOff 1` never starts it, `-qiblaLayers on` turns the row's needle outside SwiftUI (`QiblaLayerNeedle`), and `bodies=` counts `HeadingSample`, `QiblaView` and `QiblaLayerTurn`. Never edit `transition-screens.txt` while a pass is reading it: the shell reads it line by line and runs whatever half line a changed file hands it |
| `scoreboard.sh [stages]` then `scoreboard.py [tag]` | the whole battery unattended on the simulator in `QA_UDID` (launch, transitions, idle, settings, scroll), waiting for a quiet Mac before each launch group and recording the load each number was taken at; the second prints the tables as markdown (Performance Guide, section 24, M0) |
| `perf-gate.sh <udid> ['<name regex>'] [runs]` | did a round make a screen slower: re-runs the transition walks and scroll screens whose names match, three runs each, and compares each step's median main-thread time with the stored scoreboard `perf-baseline.txt`; prints only what moved beyond the noise and exits 1 when anything got slower; `--store` accepts the run as the new baseline (Performance Guide, section 24, M9) |
| `card-rows.sh <udid> [out folder]` | does a hadith chapter drawn as card rows look like the same chapter drawn with a Section a hadith: fifteen chapter states photographed both ways in one build (`-hadithCardRows off`, then `on`, DEBUG) and the difference counted in pixels; every line should read 0. Run it on a new iOS major before widening `HadithChapterCards.verified`, and on the largest iPhone and an iPad in two columns (Performance Guide, section 24, "Card rows") |
| `profile.sh <udid> <name> '<launch arguments>' '<script>' [seconds]` then `samplesum.py <sample.txt> [--tree <percent>]` | a `sample` profile of the app's main thread around one transition, and what that thread spent its time on: self time, the app's own frames, and the call tree for time that sits in SwiftUI or UIKit under no frame of ours |
| `tripwire.sh <udid>` | lldb backtrace of the first appearance-default read |
| `tsan.sh <udid>` | the Thread Sanitizer flows (needs a TSan build in `$QA_OUT/dd-tsan`) |
| `mac-sweep.sh <tag> [screens.txt]` | the sweep on "My Mac (Designed for iPad)", one hosted `HostSmokeTests` run per screen (held at `_dyld_start` on this Mac since 2026-09-29, see stress-mac.sh) |
| `stress-sim.sh <udid> <tag> <steps> <seed> [args]` | one in-process stress walk (`-stressWalk`, StressWalker.swift) on a simulator: crash reports, HANG markers, the trail |
| `stress-mac.sh <tag> <steps\|restore> <seed> [args]` | the same walk on "My Mac (Designed for iPad)", launched by Xcode through AppleScript (`write_mac_scheme.py` + `xcode-run-mac.scpt`); `restore` puts the container back after a crashed walk |
| `launchwatch.c` (`cc -O2 -o launchwatch launchwatch.c`; `launchwatch <seconds> <out.csv> [argument token]`) | waits for the next Mac launch of the app (the installed store build or one Xcode starts; simulators ignored) and writes the main thread's CPU, every thread's CPU and the resident size every 20 ms, without attaching: the way to compare two builds' launches on the Mac (Performance Guide, section 23, "On the Mac itself") |
| `stress-mac-seeds.sh <steps> <seed...>` | consecutive Mac walks, one result line each, then the restore pass |
| `stress-screens.sh <sim\|mac> <udid\|-> <tag> <steps>` | one walk per `screens.txt` line, started with that screen's arguments ("start deep"); on the Mac the lines that write defaults are skipped |
| `phone-build.sh <commit> [Debug\|Release]` | Abu's OWN iPhone, not a simulator (2026-12-23; read `Docs/Engineering/Performance Handoff.md` first, and touch the phone only after he says it is free). A signed build from a frozen copy of `<commit>` in `$QA_OUT/phone-src`, into DerivedData/Al-Islam-phone; Debug is compiled `-O` and keeps the probes. Two things go into the copy and never into the repo. The iCloud environment key (`Production`) in its entitlements, checked again in the signed app: a development-signed build without it reads and writes CloudKit's Development environment instead of his real backup. And two one-line guards, so a launch that carries `-transitionProbe` records nothing about him: no Last Read, no hadith History, no stats (`QA_KEEP_RECORDS=1` leaves the app as the commit has it). It says `STOP` unless this build finished, so an older app left in DerivedData is never taken for it. `QA_PREPARE_ONLY=1` stops before the build; `QA_PHONE` overrides the phone. `QA_OVERLAY="path path"` copies those working-tree files over the copy (a stopwatch change that is in no commit yet; never a widget file, and only files that hold nothing else). `QA_GENERIC=1` builds for any iPhone with the phone plugged in too, which is how the folder was last built, so only what changed is compiled (three and a half minutes, not nine). `QA_120=1` puts `CADisableMinimumFrameDurationOnPhone` into the copy's Info.plist for one measuring build (with `-probeHz 120` the stopwatches' display link then runs at 120; the key is taken out again by the next build without it, and that build goes back on the phone before he gets it). The script keeps a copy it finds: delete `$QA_OUT/phone-src` before building a newer commit |
| `phone-guards.py <copy>` | the record guards, kept in one place: the lines that go into the frozen copy (never the repo) so a launch carrying `-transitionProbe` leaves its owner's Last Read (Quran and hadith), histories, counts, recent searches, stats and the review prompt's ledger alone. `phone-build.sh` runs it; a line that is not there exactly once stops the build. It also rewrites `ProbeGuards.inPlace`, so the build's own result files begin `GUARDS ...` |
| `records.py snap <sim udid> <out.json>`, `files <out.json> <file>...`, `diff <a> <b>` | everything the app has stored, by digest, and what changed between two such lists: how a guard is proven on a simulator, how a new launch argument or step is shown to store nothing BEFORE it is allowed on the phone (`phone-probe.sh` refuses any that is not on its list), and how `phone-run.sh` ends each session with a list of what changed in his records |
| `phone-install.sh [run]` | puts that build on his phone and tries it once: checks the build, waits for an unlocked phone, starts the app already there with its own Keep Screen On so the phone cannot lock during the copy, installs, says what the phone now holds, and makes one trial launch that must land in al-Bukhari. With `run` a good trial goes straight on to `phone-run.sh` (one command for a whole night); without it the app is quit afterwards. It replaces the app on his phone, and through the phone the one on his Watch |
| `phone-probe.sh <label> "<launch args>" "<steps>" [shot]` | one `-transitionProbe` run on the phone through `devicectl`: launch, wait for `tmp/transitionprobe.txt` in the app's container to end in `TRANSITIONS DONE`, copy it to `$QA_OUT/phone/<label>.txt`, with `shot` a picture at the end. A launch takes over his screen and the picture is of whatever is on it. Never pass a `-seed…` argument: on a real phone it changes his settings for good. Every launch carries `-keepScreenOn always` (his own setting as a launch argument: that launch only, never stored) so an untouched phone does not lock mid-session; a locked phone is waited for (`QA_UNLOCK_WAIT`, 300 s) and a failed launch tried three times; exit 1 is "never launched", exit 2 "never finished". `QA_QUIT=1 phone-probe.sh bye` quits the app so the phone locks itself again. `QA_SIM=<udid>` runs the same thing on a simulator, results in `$QA_OUT/sim`; `QA_DIR=<name>` names the results folder (a second session keeps the first one's files) |
| `phone-run.sh`, then `python3 phone-sum.py [sim]` | the whole phone session (about 20 minutes: the hadith walk with card rows off against on four times, a link from the Adhan tab, pictures of four chapter states, every tab switch twice) and its summary, which also compares each state's two pictures below the status bar. Made for nobody watching: it keeps the Mac awake, ends at the first launch that cannot happen, and quits the app however it ends. `QA_PARTS="A C"` runs some parts; `QA_SIM=<udid>` rehearses all of it on a simulator. The second session (2026-12-24, about 15 minutes) is `QA_PARTS="E F G" QA_DIR=phone2`, read with `phone-sum.py phone2`: E the Adhan tab at rest for ten seconds with the compass as it is, without it and with its needle turned outside SwiftUI; F the hadith walk plain against two busy threads beside it; G scrolling (the five tabs' lists, a book's chapters, the 499-hadith chapter with card rows off against on). `QA_PARTS=H` is the same kinds of step under Low Power Mode, which only he can switch on. No Quran reader is opened in any part: the build's guards keep a hadith out of his Last Read, not a surah. Part Q (2026-12-25, `QA_PARTS=Q`) is the Quran tab: a surah opened and left, an ayah by reference, Al-Baqarah scrolled, the first search, in his own reading mode; it first asks the build on the phone what it guards (`GUARDS ...`, the first line of a result file) and opens no reader unless the answer names the Quran. Every session now ends by listing what changed in his stored records between its first launch and its last (digests only, `records.py`): `currentPrayerData`, `nextPrayerData` and `hadithBookCounts` may, nothing else should |
| `ipsreport.py [report.ips ...]` | one crash report in a few lines: where it ran, the message, the crashing thread, StressWalker on a stack or not |

Checks (plain Python, no simulator; run from the repo root, EXIT 0 is the bar; `audits.sh` runs none of them):

| Script | What it checks |
| --- | --- |
| `Scripts/check_cloud_manifest.py` | every `@AppStorage` / defaults key is classified in `CloudManifest.swift` |
| `Scripts/qa/inner_capitals.py [part of a file name]` | every text the app ships, in every pack and language, for a capital or a digit inside a word ("GlorioUS", "Prohi8bition"); exits 1 on any. About a minute, no simulator. Its header says which script fixes which file |
| `Scripts/qa/quran_translations_check.py` | needs the internet: every translation in the app's language list is whole at its source (6,236 ayahs), and every voice answers for a sample of ayahs. Run it before a release: a source that drops a translation leaves new readers with an error |
| `Scripts/check_simple_trims.py` | every `SimpleTrim` case is read by a site, no raw `simpleMode` read outside the allow-list, and the Simple Mode Guide's generated table is current (`--write-guide` rewrites it, `--list` prints each trim with its readers) |

`screens.txt` lines are `name|seconds|launch arguments`; a line starting with `!` runs a shell command with
the app terminated. Set state with launch arguments (`-seedBool`, `-seedString`, `-displayQiraah ""`): on the
iOS 27 runtime `simctl spawn defaults write <bundle id>` writes a domain the app never reads.

`sweep.sh` options: `QA_EXTRA_ARGS` is appended to every launch, and `QA_START_AT=<name>` resumes a list. It
boots the device again and retries a screen once when the simulator went down under it (another session on
this Mac shuts every simulator down now and then). On a fresh simulator seed the first launch off once
(`-seedBool THEfirstLaunch=0`) and grant location, or every screen lands on the splash.

The scroll stopwatch (2026-11-13) needs an OPTIMIZED build that still carries the DEBUG probes, or the
numbers are the unoptimized compiler's: `xcodebuild build -scheme iPhone -configuration Debug
-derivedDataPath ~/Library/Developer/Xcode/DerivedData/Al-Islam-perf SWIFT_OPTIMIZATION_LEVEL=-O` and install that
(build output never goes inside the project folder; when other sessions are editing the tree, build a
frozen copy instead, `cp -Rc <repo> <scratch>/src`, so the code under the stopwatch cannot move). Compare two builds by
`main` (main-thread ms per second scrolled), three runs each, with the Mac quiet (a build beside the run
doubles every number; `idleAt` far from 6 or `openMain` far from 4.5 marks a disturbed run). `QA_ONLY`
filters the screens by name and `QA_SCROLL_SECONDS` lengthens the scroll. To see what a screen spends its
time on, `sample <pid> 8 1 -file out.txt` while a long probe runs and read the main thread's call tree.

The test targets (Quality Guide T7): `xcodebuild test -scheme iPhone -destination <sim> -only-testing:UnitTests`
for the 81 unit tests; `-only-testing:UITests` for the XCUITest sweep and the seeded monkey, with
`TEST_RUNNER_QA_SCREENS="$(cat Scripts/qa/screens.txt)"`, `TEST_RUNNER_QA_ORIENTATION=landscape` (the app's
own `-landscape` no longer rotates on iPadOS 27) and `TEST_RUNNER_QA_MONKEY_STEPS=150` on the command line.

What the player does over a whole surah, a range or an ayah joined to its translation (2026-12-16): `-playbackProbe` logs one
`PLAYBACKPROBE` line each half second (ayah, position, the item's length and how many files it is joined from), and
`-playbackSkipSound` beside it turns the sound off as each item starts, so the order can be read with no audio device. When the
Mac's own sound is stuck (`afplay` fails), single items still end but 15 s late, and with the sound on they never end: the
Mac, not the app.

The stress walk (2026-10-12): `-stressWalk <steps> -stressSeed <n>` makes the app drive itself (accessibility
activations, double taps, pops, tabs, scrolls, Mac window resizes, settings storms, deep links, playback,
hostile text, second windows), logging `STRESS <step> <action> | <screen>`; it snapshots and restores the
container around the walk, so a Mac run leaves the installed app's data as it found it. Add the two arguments
to the Run scheme to watch a walk in Xcode. On this Mac only Xcode's launcher gets a development build past
`_dyld_start`; `stress-mac.sh` strips WeatherKit from the entitlements for the build and restores the file.
The step-by-step procedure for a Mac sweep (checks, batches, how to judge a crash or a HANG, the traps) is
`Docs/Engineering/Mac Crash Sweep Guide.md`.
