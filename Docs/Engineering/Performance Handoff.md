# Al-Islam iOS performance work: handoff

December 25, 2026

## Where things stand

The whole-app speed pass is finished and committed, and on December 24 it was run on his own phone (08:18 to 08:34, after his "okay its connected do wahtver u want go go go"). The results are in section 24 of the guide under "The phone run", and in short under "The run" below. **His phone and his Watch now hold the test build, 4.7.0 (1), until he installs 4.7.0 from TestFlight again.** **The second session ran on December 25** (05:54 to 06:09, after his "Okay go ahead go go go"): the guide's "The second phone session", and in short under "The second session" below. The phone and the Watch hold that session's test build now (Save 5 with two files laid over, still 4.7.0 (1)). He then looked at the new needle on his phone and said "Looks good to me", so it is on for everyone since that morning (`QiblaLayerNeedle.isOn`; the guide's "Decisions made"). What was left for a phone ran the same morning as **the third session** (08:02 to 08:21, after his "Okay connected do what u think is best [...] u got thirty minutes"): the guide's "The third phone session", and in short under "The third session" below. **His phone and his Watch now hold Save 5 with the layer needle as its default** (still 4.7.0 (1), no 120 Hz key), until he installs from TestFlight again.

- **The pass itself:** section 24 of `Docs/Engineering/Performance Guide.md` ("Phase 18: the whole-app pass, by module"). It ran on December 14, on the simulator only. Its code is in commits `01900dbf` (Save 1) and `43d6c0cc` (Save 2). Every number, and every idea that was tried and dropped, is under "The 12-14 run: method, findings, ledger" in that section. Read it before proposing new speed work, so a dropped idea is not tried twice.
- **Another phone run:** the signed build (Save 5 with the two files) and the scripts are still there. His word of December 24 covered the first run, and his two of December 25 the second session and the third (thirty minutes, used 08:02 to 08:21). Do not install, launch or take a picture on his phone until he says it is free, in the message you are answering.
- **Ready and waiting since December 25, 09:42:** a signed build of Save 5 with the two files and the twelve record guards ("The record guards" below), in `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone`. It is NOT on his phone. The phone still holds the 08:20 build, which has only the two old guards, so no Quran reader may be opened on it. Installing the new one replaces the app on his phone and needs his word like any launch.
- **The folder is shared:** many Claude sessions edit `~/Downloads/Islam/Al-Islam-iOS` at once. On December 23 it held 328 changed files on top of `da27be45` (Save 4), almost none of them from this work. This work's own files are listed at the end.

## What the pass found, in short

All figures are from the iPhone 17 Pro simulator, in a Debug build compiled with optimization.

| Change | Result | Status |
| --- | --- | --- |
| A hadith chapter is one section whose rows draw the cards (`HadithChapterCards`) | Opening a hadith by its reference: 864 to 582 ms of main-thread work, worst frame 516 to 168 ms. Pictures matched the old layout in 14 of 15 states on iOS 27 and 4 of 4 on iOS 26.5 | Kept, only on iOS 26 and 27 (`HadithChapterCards.verified` in `iPhone/Hadith/Views/HadithBookView.swift`) |
| A link waits 0.05 s instead of 0.35 s before it pushes its page (`LinkLanding.settle` in `iPhone/Settings/Model/Globals.swift`) | A hadith opened by its reference used to wait twice, 0.7 s, before its chapter slid in | Kept, only on iOS 26 and 27; older systems and the Mac keep 0.35 s |
| The chapter heading shows after a cold open by link (`revealHeadingAfterLanding`) | 11 of 11 opens | Fixed |
| Decisions 1b, 2 and 4 | In the ledger | Tried and dropped |

The regression gate is `Scripts/qa/perf-gate.sh` against `Scripts/qa/perf-baseline.txt`. The unit tests on December 14: 1,276 run, 5 skipped, 0 failures.

## What is ready for the phone run

| Thing | State on December 23 |
| --- | --- |
| The phone | "Abubakr's iPhone", an iPhone 18 Pro Max, id `00008160-00054D811AF00036`, on the cable and paired. His older 17 Pro Max shows as unavailable |
| Developer Mode | On since December 22 (Abu turned it on) |
| Xcode account | Signed in since December 22. Before that, every signed build failed with "No Accounts" |
| Apple developer account | The phone was registered on December 22, and three team profiles were remade to include it (the app, Widget, Stickers). Abu approved this |
| Scripts | `Scripts/qa/phone-build.sh`, `phone-install.sh`, `phone-probe.sh`, `phone-run.sh`, `phone-sum.py`; each has a row in `Scripts/qa/README.md` |
| Test build | `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone/Build/Products/Debug-iphoneos/iPhone.app`, built December 23 at 21:06 from Save 4 (`da27be45`): Debug compiled `-O` with the probes, signed, iCloud set to Production, 708 MB, version 4.7.0 (1). Installed on his phone on December 24 at 08:18 (17 seconds). The same folder holds the simulator build of the same copy, used for the rehearsal |
| The run's folder | `~/.claude/al-islam-phone-run` (`QA_OUT`): the frozen copy of Save 4 in `phone-src`, the build logs, and the results (`phone/` from the phone, `sim/` from the rehearsal). Outside the project and outside the scratchpad, which a restart empties |
| What is on the phone | The test build, 4.7.0 (1), since 08:18 on December 24 (TestFlight 4.7.0 (293) before it). Read it again before installing |

**Rebuild for a newer save.** The build is Save 4, the newest commit when the run started. Save 5 (`b1338db6`) landed at 08:34 on December 24, the minute the run ended, so a second run should build that: delete `$QA_OUT/phone-src` first (the script keeps a copy it finds), then `phone-build.sh HEAD`. It took 15 minutes with other sessions building. Build a commit, never the working tree: other sessions' unfinished edits are in the tree, widget files included.

## Five ways this can hurt his phone

1. **iCloud.** The app's entitlements carry no iCloud environment key, so a development-signed build reads and writes CloudKit's Development environment, and the app's automatic iCloud backup (`iPhone/Settings/Cloud/CloudBackupManager.swift`) would run there instead of against his real backup. `phone-build.sh` writes `com.apple.developer.icloud-container-environment` = `Production` into its frozen copy and checks the signed app for it. Never add that key to the repo's own `Resources/Entitlements-Main.entitlements`.
2. **Seeds.** `-seedBool`, `-seedInt` and `-seedString` write to his real settings and stay there. Never pass them on the phone. A launch argument named like a settings key is safe: it holds for that launch only.
3. **His screen.** Every launch pulls Al-Islam to the front, and a `devicectl` screenshot is of whatever is on his screen, not only of this app. On December 22 two trial launches interrupted him while he was typing in another app, and one picture caught that app; both pictures were deleted. Delete, unopened, any picture taken while he was using the phone.
4. **Widgets.** On iOS 27 one bad widget layout takes down the widgets of every app on the phone (memory `widget-timer-width-kills-renderer`). The fix is in Save 2 and later. Never put an older commit, or the working tree's widget edits, on his phone.

5. **His reading records.** The run opens about 55 hadiths, and the app records every hadith it opens: the Last Read of its book (three books here), the hadith History (200 entries; the oldest fall off), the activity log and his stats; the next automatic iCloud backup then carries all of it. `phone-build.sh` puts two one-line guards into the frozen copy, so a launch that carries `-transitionProbe` records none of it. Checked on the simulator on December 23: an ordinary launch that opened one hadith changed History, Last Read and the activity log; a stopwatch launch that opened two changed nothing. The guards are in the copy only, and both sides of the off/on comparison have them. So start the test build on his phone only through `phone-probe.sh`: a launch without `-transitionProbe` records as the app always does.

Smaller, and still his to know: the build carries the Watch app, so installing it also replaces the Al-Islam on his Watch with the test build's (TestFlight puts both back).

His approvals of December 22 and his word of December 24 are used up. Ask again.

## How to run it

1. **Build.** Done for Save 4 (above). It shows nothing on the phone, so it can always be done ahead of time.

   ```zsh
   export QA_OUT=~/.claude/al-islam-phone-run
   Scripts/qa/phone-build.sh HEAD
   ```

   It must end with `signed app: iCloud environment is Production`. If it says `STOP`, do not install.

2. **Look, without disturbing him.**

   ```zsh
   export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
   xcrun devicectl list devices
   xcrun devicectl device info apps --device 00008160-00054D811AF00036 --bundle-id com.Quran.Elmallah.Islamic-Pillars
   xcrun devicectl device info lockState --device 00008160-00054D811AF00036
   ```

3. **Ask Abu.** Say what is on the phone now and that the test build will replace it. What he does: the phone on the cable, unlocked, and he keeps it unlocked until Al-Islam opens by itself (under a minute after his word); then he leaves it alone for about 25 minutes. He does not need to change Auto-Lock. Installing a development build over a TestFlight build should keep the app's data (same app id, same team, checked in the signed app), and did on December 24: Last Read and History were as before.

4. **One command for all of it.**

   ```zsh
   Scripts/qa/phone-install.sh run
   python3 Scripts/qa/phone-sum.py
   ```

   `phone-install.sh` checks the build, waits for an unlocked phone, starts the app that is already there with its own Keep Screen On (so the phone cannot lock while 708 MB is copied), installs, prints what the phone now holds, and makes one trial launch that must land in al-Bukhari. With `run` a good trial goes straight into `phone-run.sh`. In two steps instead (the install and trial while he is awake, the run when he sleeps): `Scripts/qa/phone-install.sh`, later `Scripts/qa/phone-run.sh`.

5. **The pictures.** `phone-sum.py` compares each state's two pictures under "C", the way `Scripts/qa/card-rows.sh` does (a pixel differs when any channel is more than 12 apart), below the status bar, where the clock moves. Read "The rehearsal" before reading its numbers.

6. **Afterwards.** His phone now holds a test build, and so does his Watch. Tell him. To go back to the normal app he installs 4.7.0 again from TestFlight, which keeps the data.

**How it runs with nobody watching.**

- *The screen.* A phone nobody touches locks itself, and a locked phone refuses a launch. Every launch carries `-keepScreenOn always`: his own Keep Screen On setting as a launch argument, which holds for that launch only and is never stored (checked on the simulator: the screen is held with it and not without it, and the key is not in the stored settings afterwards). When the session ends, however it ends, the app is started once more only to quit, and the phone goes back to locking on its own timer.
- *A phone that locks anyway.* `phone-probe.sh` waits up to five minutes for it and tries a failed launch three times. If a launch still cannot happen, `phone-run.sh` stops there, keeps what it has, and says where it stopped in `$QA_OUT/phone/run-info.txt`.
- *The Mac.* `phone-run.sh` keeps it awake for its own length (`caffeinate -i -s`).
- *The idle timer on this Mac* (`~/.claude/hooks/idle-reaper.py`) shuts down a simulator ten minutes after the chat that booted it goes quiet. It did that to the rehearsal's simulator two seconds after the rehearsal ended. It does not touch a phone or a script, but run a simulator job as a foreground command, not in the background.

**What has actually been tried.** By hand on December 22, against the TestFlight build: a launch with arguments after `--`, `copy from` the app's container, a screenshot, the lock state. On December 23: the build; the whole of `phone-run.sh` and `phone-sum.py` on a simulator; the guards and the screen hold on a simulator; the stop when the phone cannot be reached, against a made-up phone id. On December 24: `phone-install.sh run` end to end on his phone, with no fix needed. The phone was locked when it started, and the run waited for it (`QA_UNLOCK_WAIT=1200`; he unlocked it in the twentieth minute).

The Mac being busy does not change the numbers: the stopwatch runs on the phone.

## The second session (prepared December 24, run December 25)

After the first run Abu asked what it meant ("Adhan needs a lot of fixing?") and then said "can't run the phone yet just go and fix whatever u can anywhere in the app". What was found and built without the phone is in section 24 of the guide, "The compass, measured and rebuilt". The phone still has to answer four things, and this session asks them in about 15 minutes.

| Part | What it does | What it answers |
| --- | --- | --- |
| E | Ten seconds of rest on the Adhan tab, three rounds, three ways: the compass as it is (`on`), never started (`-compassOff 1`, `off`), and its needle turned outside SwiftUI (`-qiblaLayers on`, `layers`). A picture of the first `on` and the first `layers` | Is the compass what keeps his Adhan tab busy (about 120 ms of main thread a second in the first run)? Does the new needle take that away on a real magnetometer, as it does on the simulator (83% of the compass's share)? |
| F | The hadith walk twice plain and twice with two busy threads beside it (`-probeLoad 2`) | The first run's two regimes: is the main thread faster while the processor is kept busy? Every line now carries `clock=` (ms for one fixed sum), `thermal=` and `lpm=` |
| G | Scrolling: the five tabs' own lists, a book's chapter list, the 499-hadith chapter with card rows off against on (`glide:6`) | The scroll figures the guide has owed since December 14. The app's own scroll runs at 60 frames a second on his phone (no `CADisableMinimumFrameDurationOnPhone` key), a finger at 120 |
| H | The walk, the tab switches, the rest and the lists again under Low Power Mode | Only if he switches Low Power Mode on himself and says so: `QA_PARTS=H` |

No Quran reader is opened in any part: the build's guards keep a hadith out of his Last Read and History, not a surah.

**The build is made.** `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone/Build/Products/Debug-iphoneos/iPhone.app`, 13:28 on December 24: Save 5 (`b1338db6`) with two working-tree files laid over it (`QA_OVERLAY`: `iPhone/Adhan/Location/QiblaView.swift` and `iPhone/Helpers/System/StressWalker.swift`, both this work's alone), Debug compiled `-O`, signed, iCloud Production, his phone in its profile, 4.7.0 (1), 720 MB. His phone was unplugged, so it was built for any iPhone (`phone-build.sh` now does that by itself). If either file changes, or a commit holds them, build again:

```zsh
export QA_OUT=~/.claude/al-islam-phone-run
rm -rf $QA_OUT/phone-src        # the script keeps a copy it finds
QA_OVERLAY="iPhone/Adhan/Location/QiblaView.swift iPhone/Helpers/System/StressWalker.swift" Scripts/qa/phone-build.sh HEAD
```

**To run it again,** once he has said in that message that the phone is free (it must be on the cable and unlocked until Al-Islam opens by itself; `QA_DIR` names the folder, so give a new run a new name or it writes over `phone2`):

```zsh
export QA_OUT=~/.claude/al-islam-phone-run
QA_UNLOCK_WAIT=1200 QA_PARTS="E F G" QA_DIR=phone2 Scripts/qa/phone-install.sh run
python3 Scripts/qa/phone-sum.py phone2
```

`phone-install.sh run` hands its environment on to `phone-run.sh`, so the parts and the folder go with it. His phone already holds a test build (4.7.0 (1), Save 4); this one replaces it, and the Watch's with it. For the compass he should leave the phone lying flat, away from the Mac's speakers and anything of metal.

**Rehearsed on December 24** on "iPhone 17 Pro (Claude Crystal Perf)" with the simulator build of the same files (`QA_SIM=<udid> QA_DIR=sim2`, parts E, F, G and H one after the other): 27 launches, every step found and done, `phone-sum.py sim2` prints every section. Its numbers mean nothing: a simulator has no compass (E reads 0 readings a second on all three sides) and the Mac was busy. The Adhan tab's own list has nothing to scroll since it was made calmer on December 22, so G's `adhan` line says so.

**What to do with the answers.** E: if `layers` is far under `on` and near `off`, and the needle looks and feels the same in his hand, the decision is his ("Decisions pending Abu" 1 in the guide); if `off` is not far under `on`, the compass is not the cost and the sky and the countdown are next. F: if the loaded walk is faster, the two regimes are the processor's speed, and a phone's milliseconds must be read beside `clock=`. G: against the bars in section 24.

**It ran on December 25, 05:54 to 06:09.** The phone was on the cable and unlocked when he said go; the install took 22 seconds over TestFlight 4.7.0 (294); 20 launches, every step found and done; the app quit itself at the end. The results, with the tables, are "The second phone session" in section 24 of the guide. In short:

- **E, the compass.** As it is: 139 ms of main thread a second on the resting Adhan tab, 50 readings a second, never quiet. Never started: 10. With the layer needle: 30. So the compass is 93% of that tab's standing work and the new needle takes 85% of its share away, as the simulator said (83%). The two pictures show the same dial.
- **F, the two regimes.** With two busy threads beside it the same hadith walk costs about half the main-thread time (a pop back 213 ms down to 44). The loaded figures are the first run's early ones. So an idle phone steps its processor down, and a millisecond from a phone is read beside its `clock=` (1.7 to 1.9 ms at full speed, 5 to 7 idle).
- **G, scrolling.** The five tabs' lists and a book's chapter list glide at 59 to 60 frames a second, the most the app's own glide can show. The 499-hadith chapter holds 54, with about three frames a second of 33 to 64 ms, the same with card rows off and on. That glide ran on a stepped-down processor with the thermal state "fair", so it does not say what a finger sees.
- **His records:** read off the phone afterwards, untouched; the copies are deleted.

**What is left for a phone:**

1. **His eyes on the needle: done on December 25.** One launch (`Scripts/qa/phone-probe.sh look-layers "-launchTabAdhan -renderCounter -qiblaLayers on" "wait:3;m:rest:rest:60"`, results in `phone3`), his answer "Looks good to me", and the needle went on for everyone the same morning. Since the third session the test build on his phone has it on by default too. Part E's `on` side passes `-qiblaLayers off`, because the layers are the default.
2. **The long chapter's glide at full speed: done on December 25, in the third session.** The long frames went.
3. **Part H,** only if he switches Low Power Mode on himself and says so.
4. **One loaded hadith walk on the build that is on the phone now** (new, from the third session): `Scripts/qa/phone-probe.sh walk-load "-launchTabHadith -probeLoad 2" "<the walk of phone-run.sh>"`, twice, then `QA_QUIT=1 Scripts/qa/phone-probe.sh bye`. It says whether a landing's worst frame is about 110 ms (as on December 25 at 06:00) or about 175 (as in the build with the 120 Hz key at 08:17).

5. **Part Q, the Quran tab (new, December 25; the first thing to run next time).** Never measured on a phone, and on the simulator the app's slowest steps are all there. One command installs the waiting build, tries it once and runs Q and then F (which is item 4):
   `QA_OUT=~/.claude/al-islam-phone-run QA_UNLOCK_WAIT=1200 QA_PARTS="F Q" QA_DIR=phone8 Scripts/qa/phone-install.sh run`, then `QA_OUT=~/.claude/al-islam-phone-run python3 Scripts/qa/phone-sum.py phone8`.
   About ten minutes: 13 launches after the trial. Q asks the build what it guards before it opens a reader, and the session ends with its own list of what changed in his stored records (it should name `currentPrayerData`, perhaps `nextPrayerData` and `hadithBookCounts`, and nothing else). It measures his own reading mode, list or pages, whichever he uses: no argument picks one safely.

## The third session (December 25, 08:02 to 08:21)

He gave thirty minutes and no list ("do what u think is best"). 32 launches in three builds, every step found and done; the results are "The third phone session" in section 24 of the guide, the files `~/.claude/al-islam-phone-run/phone4` to `phone7`, the three scripts that ran it beside them. In short:

- **Scrolling is fine at speed.** Under `-probeLoad 2` the 499-hadith chapter glides at 60.0 frames a second with nothing late, with card rows off and on, and so do the five tabs and a book's chapter list. The 54 of the second session was the idle processor.
- **120 frames a second, measured, and his answer the same morning: "120 hz not important"** (the guide's "Decisions made"; nothing is to be built for it). A build with `CADisableMinimumFrameDurationOnPhone` in the frozen copy's Info.plist (`QA_120=1 phone-build.sh`) and a new stopwatch argument, `-probeHz <n>`. The key alone changes nothing: a display link that does not ask stays at 60 and the resting Adhan tab costs the same. With the key and a link that asks, every list holds 115 to 120 for 12 to 53% more main-thread time a second. So 120 is the key plus a line at each of the app's own display links, not one line.
- **The build with the key came off again** before the phone went back to him: at 08:20 the build without it was installed (Save 5 with QiblaView.swift and StressWalker.swift laid over, the layer needle its default, checked by a rest with no needle argument). Never leave the key on his phone: he decided against 120 (2026-12-25).
- **Not explained:** in the key build's two loaded walks the worst frame of a landing is 169 to 180 ms where the second session's had 108 to 119, with the same late time. Item 4 above settles whether the key did that.
- **A build is quick now.** `QA_GENERIC=1` keeps the destination the folder was last built for, and a build after a change to two files took three and a half minutes instead of nine. An install over the same build takes 9 to 12 seconds.
- **The stopwatch asks for an exact rate now.** `-probeHz 60` asked for 40 to 60 that morning and the phone gave two lists 52; the code was changed afterwards (compiled on the simulator, the build on the phone still has the range).
- **His records:** read off the phone at 08:21, untouched; the copies are deleted.

## The record guards (December 25, after the third session)

His answer on 120 frames a second came that morning ("120 hz not important"; closed, the guide's "Decisions made"), with "so what can we do to make the app better". What the measurements said: on his phone the lists and the Adhan tab are where they should be, and the slowest steps left on the scoreboard are on the Quran tab, which no phone session had opened because nothing protected his place in the Quran. So that was built, on the simulator, with the phone unplugged. The guide's "After the third session, on the simulator" has all of it; what the next session needs:

- **Twelve guards, in the frozen copy only** (`Scripts/qa/phone-guards.py`, which `phone-build.sh` runs; each names one line as the commit has it, and a line that is not there exactly once stops the build). In a launch that carries `-transitionProbe` the app leaves alone: a hadith's Last Read and History and the stats (the two of December 23), the Quran's Last Read (surah, ayah and date, so also the Last Read widget), the reading and listening histories, the count of surah opens, the recent searches of both tabs, and the ledger behind the "rate this app" prompt.
- **How they were proven.** `Scripts/qa/records.py` lists everything the app has stored on a simulator (every preference key by a digest of its content, every file in its container and app group) and compares two such lists. With no guard a Quran walk changes his Last Read, both histories, the open counts, the widget's snapshot, the two logs and the review ledger. With the guards, six walks and a rehearsal of part Q change `currentPrayerData` and the stopwatch's own trail and nothing else (`~/.claude/al-islam-phone-run/work/prove.sh` runs the six).
- **The sessions of December 24 and 25 fed the review ledger.** It was not guarded: about 80 launches each counted as a session, with their minutes in front. Nothing else of his moved, and no prompt came of it: the ledger's bar (three minutes, two sessions) is one his own use passes in a day, and a prompt is asked for only at a tap on the tab bar or a closed sheet, which the stopwatch never makes. Told to him on December 25.
- **The build says what it holds.** The first line of every result file is `GUARDS ...`. Part Q reads it before opening a reader and does not run on a build that does not name the Quran.
- **The script refuses what nobody checked.** On the phone `phone-probe.sh` passes on only the launch arguments on its own list and only the steps `wait`, `rest`, `glide`, `tab`, `link`, `back` and `type`. This is not caution for its own sake: `-quranPageMode` and `-quranListMode` set his Last Read to 112:1, `-quranRootList` erases it, and `-lastRead`, `-quranSortMode`, every `-seed...` and `-settingsProbe` write what they name. To add an argument or a step, run it on the simulator first between two `records.py snap` and show that it stores nothing (`QA_STRICT=1` holds a simulator run to the phone's rules).
- **Every session now ends with its own proof.** `phone-run.sh` copies his preferences and two logs off before the first launch and after the last, keeps only digests (the copies are deleted at once) and prints what differs into `run-info.txt`. Rehearsed on the simulator; not yet run against the phone, which was unplugged.
- **Also that morning, in the app:** the compass's spoken sentence stays fresh for Switch Control and Speak Screen as well as VoiceOver (`QiblaCompassFeed.isReadAloud`; `-qiblaSpoken 1` stands in on a simulator), and the layer needle was checked in landscape and through a turn. Not checked: an iPad, and VoiceOver by ear on a phone.

## The rehearsal (December 23, a simulator)

`QA_SIM=<udid> Scripts/qa/phone-run.sh` ran the session on "iPhone 17 Pro (Claude Crystal Perf)" with the simulator build of the same frozen copy: 27 launches in 12 minutes, every step `found=1 did=1 settled=1`, results in `$QA_OUT/sim`. Its numbers mean nothing (the Mac's load was between 10 and 650 that evening). Two things it showed that the phone's pictures will show too:

- **The two layouts no longer draw the same picture at Save 4.** `Scripts/qa/card-rows.sh` on the same build: `top` 150,395 px, `headings` 215,672 px, `closing-note` 188,566 px, `deep` 0 px. On December 14 they matched. Measured on `top` (3 pixels to the point): above the chapter's first headings the old layout leaves 94 px and the card rows 82 px; below them 76 px against 82 px; so everything under the headings sits 6 px higher with card rows on. Not known yet: whether Save 3 or Save 4 moved it, or this simulator's own settings did. So a "C" line that is not 0 on the phone is not, by itself, a failed run: look at the diff picture.
- **Words in colour can differ between two launches of one layout** (10,046 px on `deep`, under a loaded Mac): a hadith's grade colour and its chain counts arrive a moment after the chapter lands, and the picture caught one launch before and one after. A difference that is only coloured words is that, not the layout.

## The run (December 24, his iPhone 18 Pro Max)

All of it, with the tables, is "The phone run" in section 24 of the guide. In short:

- **Card rows hold on a phone.** A hadith opened by reference in the 499-hadith chapter: 634 to 524 ms of main-thread work (-17.4%), worst frame 222 to 130 ms. In Ahmad: 567 to 496, 243 to 126. The rest of the walk is flat, and a pop back is about 20 ms heavier. Not neutral, so they stay.
- **A link from the Adhan tab** landed on the right hadith 5 of 5, quiet after 1.0 to 1.2 s, the same whether the Hadith tab had been built or not.
- **The pictures:** `deep` 0 px, the other three one shift of exactly 2 pt, as in the rehearsal. The closing-note heading showed on all three opens.
- **Tab switches:** 93 to 131 ms of main thread, worst frame 73 to 127 ms. No verdict against the bars, because of the next line.
- **Two regimes.** About 70 seconds into the run every step, on both sides, became about twice as heavy and stayed so. The likely reason is the phone's processor stepping its speed down once the app's background work ended; not proven. The off against on comparisons hold (both sides alternate inside one regime); a bare millisecond from this run does not mean much yet.
- **The Adhan tab never lets the main thread go quiet** with his settings: 14 to 18% of it for as long as the tab shows.
- **His records:** read off the phone afterwards, untouched.

## What the run should answer

- **A, card rows:** is the simulator's win (864 to 582 ms) there on a real phone? The guide's rule is that a change which measures neutral is reverted. That is Abu's call: bring him the numbers.
- **B, a link from another tab:** it lands on the right hadith (`found=1`, the `screen=` field), and how long until the main thread is quiet.
- **C, pictures:** the two layouts look the same in all four states, and the closing-note state shows its heading on each of its three opens with card rows on.
- **D, tab switches:** against the bars in section 24 ("The bars").

Not in the prepared run, and still owed by the guide:

- **Scrolling.** Section 24 calls it the first thing to measure on a phone: the pages grid drew 35 frames a second on the simulator with the main thread nearly idle, and the simulator cannot say why. `Scripts/qa/scroll.sh` is the simulator's stopwatch; the phone would need the same treatment the transition probe got (launch through `devicectl`, copy the result file out).
- **An old phone and Low Power Mode,** where the lag complaints came from. The only phone in reach is his newest, where the least shows.
- **By hand, Abu's:** in a long hadith chapter, the lift of a card under a long press, a swipe on a row, the back swipe, a drag in Select mode, VoiceOver; and a link from one tab into another.

## Still open from December 14, no phone needed

Check each against the current code first: Save 3 and Save 4 reworked the hadith views.

- `rowMargin` (the card rows' side margin) is one static value shared by every window.
- The heading reveal can bring down the wrong heading when the hadith sits in a chapter's last screenful.
- Two chapter states were never pictured.
- A link that opens a second page from the Islam tab runs into a pop (`IslamView`).
- The old layout (a section for each hadith, still used outside iOS 26 and 27) misses some landings.
- Never looked at: the Mac app, the widgets, iOS below 26.
- Explained on December 24 (the guide's phone run, "C"): the 2 pt between the card rows and the old layout around a chapter's headings is the card rows' own spacing, changed on purpose on December 15 (a heading stands 12 pt from the card on each side; the old layout keeps a List header's 16 and 10). Nothing moved in a save, and nothing is broken. Open only as a question for Abu: should the old layout, which iOS 16 to 25 and the Mac still use, get the even spacing too? What this line said before:
- New on December 23, seen on his phone on December 24: at Save 4 the card rows and the old layout sit 2 pt apart around a chapter's headings ("The rehearsal" above). Find which save moved it, and which of the two is the intended look.
- Found on December 24 and not this work's to fix (it is in another chat's uncommitted Flight Mode work): the Flight Mode countdown's bar is worked out from the PREVIOUS pair of prayers each time a prayer comes in on the plane, so it stays full. `PrayerCountdown`'s three `.onChange` over `flight` call `updateProgress()` and `startTimer()` from the closure made before the change, and the timer then keeps that old view. The smallest fix is an `.id(pair.current.time)` on the `PrayerCountdown` inside `FlightCountdown` (FlightModeView.swift), so a new pair is a new view.
- Answered on December 25 by the second session: the two regimes are the processor stepping its own speed down on an idle phone, and the Adhan tab's standing work is the location row's Qibla needle (93% of it). Still open from that line: the pop back from a chapter is about 20 ms heavier with card rows on.
- New on December 25: a scripted glide through the 499-hadith chapter drops to 54 frames a second on his phone in both layouts, on a stepped-down processor. Not known whether a finger sees it ("The second session", what is left, 2).

## After the run

- Done on December 24: the results are in section 24 of the guide ("The phone run" under "The 12-14 run", a Progress log line, the section title, the phone bullet under "What a session needs from Abu"), and the memories `hadith-chapter-card-rows`, `performance-optimization-plan` and `real-phone-run-rules` are updated.
- After a second run: the same places.
- No What's New line: nothing a person can see changes.
- Commit nothing unless Abu asks for it.

## This work's files

In Save 5 (`b1338db6`, December 24 at 08:34), as they stood before the run:

- `Docs/Engineering/Performance Handoff.md` (this file)
- `Scripts/qa/phone-build.sh`, `Scripts/qa/phone-install.sh`, `Scripts/qa/phone-probe.sh`, `Scripts/qa/phone-run.sh`, `Scripts/qa/phone-sum.py`
- `Scripts/qa/README.md` (four rows for them)
- `Docs/Engineering/Performance Guide.md` (three pointers to this file)

Uncommitted, written after the run on December 24:

- `Docs/Engineering/Performance Guide.md` (the phone run's results in section 24, "The compass, measured and rebuilt", one decision pending since his two answers of 2026-12-25, two Progress log lines)
- `Docs/Engineering/Performance Handoff.md` (this file's December 24 edits)
- `iPhone/Adhan/Location/QiblaView.swift`: the layer needle (`QiblaLayerNeedle`, off), the made-up compass for the simulator, and the GPS burst reading its new size
- `iPhone/Helpers/System/StressWalker.swift`: `rest:`, `glide:`, `-probeLoad`, and `thermal=`, `lpm=`, `clock=` on every line
- `iPhone/Helpers/ViewExtensions.swift`: one closure (`SheetBottomBarPlayer`); the rest of that file's changes are other chats'
- `iPhone/Adhan/Sky/SkyPageBackground.swift`: two closures
- `Scripts/qa/phone-build.sh`, `phone-probe.sh`, `phone-run.sh`, `phone-sum.py`, `README.md`
- `Scripts/qa/phone-guards.py` and `Scripts/qa/records.py` (new on December 25; `phone-build.sh` calls the first, so the two go into a commit together)

Left on the Mac, outside the project:

- `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone`: the phone build and the simulator build. Safe to delete after the run; the next build remakes it.
- `~/.claude/al-islam-phone-run/work`: the simulator's copy of Save 5 with this work's files laid over and, since December 25, the record guards in it (`build.sh <simulator udid>`; `prove.sh` runs the six walks that prove the guards), its results (`sim/`), the pictures at eight headings (`pics/`), the two films of the dial growing and shrinking (`grow/`) and the profiles (`samples/`). Safe to delete.
- `~/.claude/al-islam-phone-run`: the frozen copy, the logs and the results. The results are in the guide since December 24, so it can go; it also holds the run's raw lines and pictures (`phone/`), which nothing else keeps.
- The session's transcript, with every command and its output: `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/8e8dc2e8-88e0-4ef2-bee6-67875b9c537d.jsonl`. The scratch folder it worked in was emptied by a restart on December 23, which is why the scripts now live in the repo.
