# Al-Islam iOS charts work: handoff

December 23, 2026

## Where things stand

The charts work for version 4.7.0 is finished and ready for review, but none of it is committed. It adds charts, diagrams and a Storage page to working screens across the iPhone app.

- **Where it is:** the working folder `~/Downloads/Islam/Al-Islam-iOS` on Abu's Mac, branch `main`, on top of commit `42d16d87`. Cloning the repo will not show it.
- **It is mixed with other work:** several Claude sessions edit this folder at once. On December 23 it held 467 modified and 171 untracked files, most of them from other work. Use the file lists below to find this work; `git diff` alone will not separate it.
- **Last results:** the final build succeeded, and the 279 related tests passed. The whole test suite was not run. Other sessions may have changed files since, so build again before relying on this.

Start with `iPhone/Helpers/UI/ShareChart.swift` and `iPhone/Settings/Pages/StorageView.swift`. The first touches almost every chart in the app, and the second deletes files.

## What was built

There are twelve visible changes. New files are marked; the others are edits to existing files.

| Feature | What it does | Main files |
| --- | --- | --- |
| Share any chart | A button on charts and article diagrams sends them as a picture | `iPhone/Helpers/UI/ShareChart.swift` (new)<br>`iPhone/Helpers/UI/DataCharts.swift`<br>`iPhone/Islam/Figures/FigureCard.swift` |
| Calculation methods | Shows the sun's angle at Fajr and Isha, and the times every method gives | `iPhone/Adhan/Prayers/CalculationPictures.swift` (new)<br>`iPhone/Settings/Pages/SettingsAdhanView.swift` |
| Weather | Charts 24 hours of temperature, rain, wind and UV with prayers marked | `iPhone/Adhan/Sky/SkyWeatherHours.swift` (new)<br>`iPhone/Adhan/Sky/WeatherDetailSheet.swift`<br>`iPhone/Adhan/Sky/SkyWeatherStore.swift` |
| Root pages | Shows where a root falls across the 114 surahs; tap to jump | `iPhone/Quran/Words/SurahSpread.swift` (new)<br>`iPhone/Quran/Words/Morphology.swift` |
| Quran themes | The same chart for a theme | `iPhone/Quran/Words/SurahSpread.swift` (new)<br>`iPhone/Quran/Themes/QuranThemes.swift` |
| Hadith topics | Counts hadith by book; tap to jump | `iPhone/Hadith/Models/HadithTopics.swift` |
| Quran Planner | Shows the road to the finish date, and pages read or revised | `iPhone/Quran/Reader/PlannerPictures.swift` (new)<br>`iPhone/Quran/Reader/QuranPlannerView.swift` |
| Traveling Mode | Shows distance from home and which prayers shorten or join | `iPhone/Adhan/Location/TravelPictures.swift` (new)<br>`iPhone/Adhan/Location/TravelingModeExplainer.swift` |
| Flight Mode | Shows the later sunset, the pace of the day, and where to pray | `iPhone/Adhan/Location/TravelPictures.swift` (new)<br>`iPhone/Adhan/Location/FlightModeView.swift` |
| Medals | Gives each badge family its own shape and color | `iPhone/Settings/Profile/BadgeMedal.swift` (new)<br>`iPhone/Settings/Profile/Achievements.swift`<br>`iPhone/Settings/Profile/ProfileView.swift` |
| Tutorials and tips | A small drawn phone shows where a feature is | `iPhone/Settings/Pages/PlacePicture.swift` (new)<br>`iPhone/Settings/Pages/TabTutorials.swift`<br>`iPhone/Settings/Pages/TipsAndTricks.swift` |
| Storage | Lists what the app takes up; removes downloads and clears streamed audio | `iPhone/Settings/Pages/StorageView.swift` (new)<br>`iPhone/Settings/SettingsView.swift`<br>`iPhone/Quran/Playback/QuranPlayer.swift` |

Two content changes went in with them:

- **Domino Dawah** (`iPhone/Islam/Library/DominoProcess.swift`) no longer uses the DNA argument. The Atheism article still does.
- **Tirmidhi 3432 and 3451** (`iPhone/Islam/Fiqh/SunnahContent.swift`) stay, each with a warning that al-Albani graded it sahih and others graded it weak. `Scripts/verify_prophecies.py` now accepts that wording.

The design rules for these charts are in `Docs/Engineering/Design Grammar.md`, section 9i.

## Build, test and review

Use the `iPhone` scheme and the existing iPhone 17 Pro simulator. Keep build output outside the project folder. The new tests are the 11 in `UnitTests/EverydayChartsTests.swift`:

```bash
cd ~/Downloads/Islam/Al-Islam-iOS
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
TEST_RUNNER_CHARTS_OUT=/tmp/charts xcodebuild test \
  -project Al-Islam.xcodeproj -scheme iPhone \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/Al-Islam-menus \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:UnitTests/EverydayChartsTests
```

`TEST_RUNNER_CHARTS_OUT` saves each drawn chart as a picture in that folder.

- **Compare the screens:** 12 before and after pairs are in `~/Downloads/claude-screenshots/Al-Islam-iOS/charts-everywhere/`. The planner pair uses a made-up plan, and the weather pair uses sample weather. These screenshots are temporary, so copy them if you need them.
- **Open Storage directly:** launch the app with `-settingsOpen storage`.
- **If the build fails:** check which file the error is in. Another session may be halfway through an edit.

## Not checked yet

These are the gaps to test first:

- [ ] All twelve features on iPad
- [ ] The weather chart with real Apple Weather data
- [ ] Storage with downloaded reciters, including removing one (the simulator had none)
- [ ] The Traveling Mode page at large text sizes
- [ ] The full test suite

Two things to know while reviewing:

- **New text is English only.** It waits for the next translation round. The Arabic pages that were tried mirror correctly.
- **`HadithTopics.swift` is on the project's list of copied files.** The By Book chart changed only its `HadithTopicView`. Check that the other copy still matches or is meant to differ.

## Rules to keep

Abu set or approved these, and changes should follow them.

### Content

- Use only sahih or hasan hadith, cited by collection and number. Al-Albani is the default grader.
- Where scholars differ, the picture says so.
- Do not draw prophets, companions, angels, animals or anything unseen. Put no picture or icon beside a Name of Allah.
- A sign of the Hour that has not come gets no picture and no date.
- Draw other religions fairly.

### Code and design

- Do not commit or push without Abu's explicit request and a yes to the exact summary. Do not credit Claude on commits.
- Make small, targeted edits, because other sessions share the folder. Never have two saves of `Localizable.xcstrings` at once.
- Do not edit `iPhone/Hadith/Models/HadithFold.swift`; it is a copied file.
- New Swift files must be added to `project.pbxproj` by hand, with four entries each.
- Cards side by side are always the same height. Simple options come first, with advanced ones a level down.
- Every visible change gets a line in `iPhone/WhatsNewNotes.swift`. This work added eight to 4.7.0.
- Do not use em dashes anywhere.

## What is left

Nothing is half-built. Two ideas were held back because other sessions were editing those areas, and Abu has not yet asked for them to start:

1. Quran and dhikr progress widgets
2. A small Stats page on Apple Watch

Before starting either, ask Abu whether the widget and watch sessions have finished. Committing this work is also Abu's decision; it will need separating from the other changes in the folder.
