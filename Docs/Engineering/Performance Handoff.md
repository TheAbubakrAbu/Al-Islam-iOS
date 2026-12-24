# Al-Islam iOS performance work: handoff

December 23, 2026 (evening)

## Where things stand

The whole-app speed pass is finished and committed. One thing is still owed: seeing it on a real phone. On the evening of December 23 Abu asked for everything to be made ready so the run can happen while he sleeps. It is ready and waits for his word. Nothing has been installed or measured on his phone yet.

- **The pass itself:** section 24 of `Docs/Engineering/Performance Guide.md` ("Phase 18: the whole-app pass, by module"). It ran on December 14, on the simulator only. Its code is in commits `01900dbf` (Save 1) and `43d6c0cc` (Save 2). Every number, and every idea that was tried and dropped, is under "The 12-14 run: method, findings, ledger" in that section. Read it before proposing new speed work, so a dropped idea is not tried twice.
- **The phone run:** a signed build of Save 4 is made, the scripts can run with nobody watching, and the whole run was rehearsed on a simulator on December 23 ("The rehearsal" below). His last message on it, December 23: "get everything ready for when I sleep". That is leave to prepare, not to start. Do not install, launch or take a picture on his phone until he says it is free, in the message you are answering.
- **The folder is shared:** many Claude sessions edit `~/Downloads/Islam/Al-Islam-iOS` at once. On December 23 it held 328 changed files on top of `da27be45` (Save 4), almost none of them from this work. This work's own uncommitted files are listed at the end.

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
| Test build | `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone/Build/Products/Debug-iphoneos/iPhone.app`, built December 23 at 21:06 from Save 4 (`da27be45`): Debug compiled `-O` with the probes, signed, iCloud set to Production, 708 MB, version 4.7.0 (1). Never installed. The same folder holds the simulator build of the same copy, used for the rehearsal |
| The run's folder | `~/.claude/al-islam-phone-run` (`QA_OUT`): the frozen copy of Save 4 in `phone-src`, the build logs, and the results (`phone/` from the phone, `sim/` from the rehearsal). Outside the project and outside the scratchpad, which a restart empties |
| What is on the phone | TestFlight 4.7.0 (293), read at 21:27 on December 23. Read it again before installing |

**Rebuild only for a newer save.** The build is Save 4, the newest commit on December 23. If a Save 5 lands before the run, build that: delete `$QA_OUT/phone-src` first (the script keeps a copy it finds), then `phone-build.sh HEAD`. It took 15 minutes with other sessions building. Build a commit, never the working tree: other sessions' unfinished edits are in the tree, widget files included.

## Five ways this can hurt his phone

1. **iCloud.** The app's entitlements carry no iCloud environment key, so a development-signed build reads and writes CloudKit's Development environment, and the app's automatic iCloud backup (`iPhone/Settings/Cloud/CloudBackupManager.swift`) would run there instead of against his real backup. `phone-build.sh` writes `com.apple.developer.icloud-container-environment` = `Production` into its frozen copy and checks the signed app for it. Never add that key to the repo's own `Resources/Entitlements-Main.entitlements`.
2. **Seeds.** `-seedBool`, `-seedInt` and `-seedString` write to his real settings and stay there. Never pass them on the phone. A launch argument named like a settings key is safe: it holds for that launch only.
3. **His screen.** Every launch pulls Al-Islam to the front, and a `devicectl` screenshot is of whatever is on his screen, not only of this app. On December 22 two trial launches interrupted him while he was typing in another app, and one picture caught that app; both pictures were deleted. Delete, unopened, any picture taken while he was using the phone.
4. **Widgets.** On iOS 27 one bad widget layout takes down the widgets of every app on the phone (memory `widget-timer-width-kills-renderer`). The fix is in Save 2 and later. Never put an older commit, or the working tree's widget edits, on his phone.

5. **His reading records.** The run opens about 55 hadiths, and the app records every hadith it opens: the Last Read of its book (three books here), the hadith History (200 entries; the oldest fall off), the activity log and his stats; the next automatic iCloud backup then carries all of it. `phone-build.sh` puts two one-line guards into the frozen copy, so a launch that carries `-transitionProbe` records none of it. Checked on the simulator on December 23: an ordinary launch that opened one hadith changed History, Last Read and the activity log; a stopwatch launch that opened two changed nothing. The guards are in the copy only, and both sides of the off/on comparison have them. So start the test build on his phone only through `phone-probe.sh`: a launch without `-transitionProbe` records as the app always does.

Smaller, and still his to know: the build carries the Watch app, so installing it also replaces the Al-Islam on his Watch with the test build's (TestFlight puts both back).

His approvals of December 22 (install over the app, take the phone) are used up. Ask again.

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

3. **Ask Abu.** Say what is on the phone now and that the test build will replace it. What he does: the phone on the cable, unlocked, and he keeps it unlocked until Al-Islam opens by itself (under a minute after his word); then he leaves it alone for about 25 minutes. He does not need to change Auto-Lock. Installing a development build over a TestFlight build should keep the app's data (same app id, same team, checked in the signed app), but that has not been done on this phone yet; tell him so.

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

**What has actually been tried.** By hand on December 22, against the TestFlight build: a launch with arguments after `--`, `copy from` the app's container, a screenshot, the lock state. On December 23: the build; the whole of `phone-run.sh` and `phone-sum.py` on a simulator; the guards and the screen hold on a simulator; the stop when the phone cannot be reached, against a made-up phone id. Never run: an install on this phone, the stopwatch on a phone, `phone-install.sh` past its first two checks. Expect to fix small things on the first trial.

The Mac being busy does not change the numbers: the stopwatch runs on the phone.

## The rehearsal (December 23, a simulator)

`QA_SIM=<udid> Scripts/qa/phone-run.sh` ran the session on "iPhone 17 Pro (Claude Crystal Perf)" with the simulator build of the same frozen copy: 27 launches in 12 minutes, every step `found=1 did=1 settled=1`, results in `$QA_OUT/sim`. Its numbers mean nothing (the Mac's load was between 10 and 650 that evening). Two things it showed that the phone's pictures will show too:

- **The two layouts no longer draw the same picture at Save 4.** `Scripts/qa/card-rows.sh` on the same build: `top` 150,395 px, `headings` 215,672 px, `closing-note` 188,566 px, `deep` 0 px. On December 14 they matched. Measured on `top` (3 pixels to the point): above the chapter's first headings the old layout leaves 94 px and the card rows 82 px; below them 76 px against 82 px; so everything under the headings sits 6 px higher with card rows on. Not known yet: whether Save 3 or Save 4 moved it, or this simulator's own settings did. So a "C" line that is not 0 on the phone is not, by itself, a failed run: look at the diff picture.
- **Words in colour can differ between two launches of one layout** (10,046 px on `deep`, under a loaded Mac): a hadith's grade colour and its chain counts arrive a moment after the chapter lands, and the picture caught one launch before and one after. A difference that is only coloured words is that, not the layout.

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
- New on December 23: at Save 4 the card rows and the old layout differ by a few pixels around a chapter's headings ("The rehearsal" above). Find which save moved it, and which of the two is the intended look.

## After the run

- Write the results into section 24 of the guide: a dated entry under "The 12-14 run", one line in the Progress log, and change the section title's "a phone still owed" and the phone bullet under "What a session needs from Abu".
- Update the memories `hadith-chapter-card-rows` and `performance-optimization-plan`.
- No What's New line: nothing a person can see changes.
- Commit nothing unless Abu asks for it.

## This work's uncommitted files

- `Docs/Engineering/Performance Handoff.md` (new, this file)
- `Scripts/qa/phone-build.sh`, `Scripts/qa/phone-install.sh`, `Scripts/qa/phone-probe.sh`, `Scripts/qa/phone-run.sh`, `Scripts/qa/phone-sum.py` (new)
- `Scripts/qa/README.md` (four rows for them)
- `Docs/Engineering/Performance Guide.md` (three pointers to this file)

Left on the Mac, outside the project:

- `~/Library/Developer/Xcode/DerivedData/Al-Islam-phone`: the phone build and the simulator build. Safe to delete after the run; the next build remakes it.
- `~/.claude/al-islam-phone-run`: the frozen copy, the logs and the results. Keep it until the results are in the guide, then delete it.
- The session's transcript, with every command and its output: `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/8e8dc2e8-88e0-4ef2-bee6-67875b9c537d.jsonl`. The scratch folder it worked in was emptied by a restart on December 23, which is why the scripts now live in the repo.
