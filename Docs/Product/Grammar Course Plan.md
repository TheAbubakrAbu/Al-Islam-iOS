# Grammar Course Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn Arabic Grammar (31 reference pages) into one step-by-step course of 8 chapters and 35 lessons in the Tajweed Course's shape, with word-block Quran cards and a check after each step.

**Architecture:** Lessons are data (`GrammarLesson` values built from `String(localized:)` strings, one Swift file per chapter). One phone renderer (`GrammarLessonView`) and one compact watch renderer draw every lesson; the page search and the AI read the same data. `ArabicGrammarTopic` stays the id type (links, the alphabet shelf, reminders and tests already use it); its cases become the 35 lessons plus Grammar Terms, and a lesson with no data yet falls back to its old page, so the app works after every task.

**Tech Stack:** Swift 5, SwiftUI (iOS 16 floor, watchOS), XCTest (UnitTests target, `@testable import iPhone`), Python 3 for the quote checker.

**Spec:** [Docs/Product/Grammar Course Design.md](Grammar%20Course%20Design.md). Read it first; this plan argues from it.

## Global Constraints

- No em dashes anywhere (code, comments, strings, docs). Use a colon, comma, semicolon or parentheses.
- Never commit, push, or run any history-changing git command. Each task ends with a checkpoint that lists the changed files; Abu commits.
- Every user-facing string is `String(localized:)` in English. Do **not** edit `Resources/Localizable.xcstrings` in this build (other sessions write it; two writers corrupt it). Translations come after Abu has read the lessons.
- Every Quran quote is the Hafs text at its reference, byte for byte, drawn in `Settings.hafsUthmaniFontName` with `.arabicFontDesign(custom: true)`. Run `python3 Scripts/verify_grammar_quotes.py <files> --fix` after writing Arabic (the editing tools write NFC order, the source does not).
- New Swift files are registered with `./Scripts/xcode_register.py <new> --like iPhone/Islam/Arabic/ArabicGrammarFoundations.swift` (joins both the iPhone and Watch targets). Phone-only code inside them is wrapped in `#if os(iOS)`; anything touching `QuranPlayer` or `QuranData` also in `#if HAS_QURAN`.
- New test files are registered with `./Scripts/xcode_register.py UnitTests/X.swift --like UnitTests/AyahRowIdentityTests.swift`, or `-only-testing` silently runs 0 tests.
- Build output goes to `~/Library/Developer/Xcode/DerivedData/Al-Islam-grammar`, never inside the repo. Always prefix `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Simulator: the shut-down or booted `iPhone 17 Pro (Claude Al-Islam)` (`xcrun simctl list devices | grep "Claude Al-Islam"`). Never create, clone, or shut down simulators; never touch audio routing.
- Red stays reserved for the name of Allah (Highlight Allah). A job's colour outranks it inside a block.
- Bidi: an English line that starts with Arabic gets a leading U+200E; a bare mark shown in English sits on a tatweel or ب.

## Commands used below

```bash
cd /Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
SIM=$(xcrun simctl list devices | grep "Claude Al-Islam" | grep -oE '[0-9A-F-]{36}')
DD=~/Library/Developer/Xcode/DerivedData/Al-Islam-grammar
BUILD="xcodebuild -scheme iPhone -destination id=$SIM -derivedDataPath $DD"
# build:   $BUILD build -quiet; echo "exit $?"                      → exit 0
# test:    $BUILD test -quiet -only-testing:UnitTests/<Class>       → no "error:" or "failed" lines, exit 0
# watch:   xcodebuild -scheme WatchOnly -configuration Debug -destination 'generic/platform=watchOS Simulator' -derivedDataPath $DD build -quiet; echo "exit $?"
# launch:  xcrun simctl install $SIM $DD/Build/Products/Debug-iphonesimulator/Al-Islam.app
#          xcrun simctl launch --terminate-running-process $SIM com.Quran.Elmallah.Islamic-Pillars \
#            -skipNotificationPrompt -travelingMode 0 -launchTabIslam -islamDestination arabicGrammar [-grammarTopic <id>] [-grammarLessonOnly <parts>]
# shot:    sleep 6; xcrun simctl io $SIM screenshot ~/Downloads/claude-screenshots/Al-Islam-iOS/<n>-<label>-<before|after>.png
```

`xcodebuild -quiet` prints nothing on success; trust the exit code. (Check the product name under `$DD/Build/Products/Debug-iphonesimulator/` once; use whatever `.app` is there.)

## Review Focus

1. **A part split inside a joining word** (لِ + لَّهِ): separate blocks break the letter shapes. Only split after a letter that never joins forward (ا أ إ آ ٱ ء ؤ د ذ ر ز و ة); mark an in-word ending with `ending:` instead. Pinned by `testSplitsFallBetweenLetterShapes` (Task 2).
2. **Old ids arriving from outside**: a shared `grammar=basics` link, a saved reminder or Islam favorite holding `"plurals"` or `"basics"`, a page id `Grammar-basics`. Each must open its lesson, never a blank page. Pinned by `testEveryOldIDOpensALesson` (Task 2).
3. **Highlight Allah on, with the name inside and outside a block**: inside a job block the job colour wins; in a plain part the name stays red. Pinned by `testJobColourOutranksAllahRed` (Task 1).
4. **A translator drops or breaks the `{role|words}` marks**: the translation must still read as plain text, never show braces or vanish. Pinned by `testBrokenMarkupReadsAsPlainText` (Task 1).
5. **Arabic interface (right-to-left) and the largest text size**: blocks still run right to left in reading order and wrap to new lines instead of clipping. Checked on screen in Task 3 Step 6 with `-AppleLanguages "(ar)"` and `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL`.

---

## Phase 1: the kit, the course page, Chapter 1 and The Nominal Sentence

Phase 1 ends with screenshots to Abu (Task 5, Step 7). Do not start Phase 2 until Abu has looked.

### Task 1: The lesson model, roles, markup and paint

**Files:**
- Create: `iPhone/Islam/Arabic/GrammarLessonModel.swift` (phone and watch). The spec put `GrammarRole` in GrammarCourse.swift; it lives with the model instead so this task stands alone and the model compiles before the catalog exists.
- Modify: `Scripts/verify_grammar_quotes.py`
- Test: `UnitTests/GrammarLessonModelTests.swift`

**Interfaces:**
- Produces (all in `GrammarLessonModel.swift`):
  - `enum GrammarTone { case blue, orange, purple, teal, pink, gray, indigo, brown, mint, cyan; var color: Color }` (system colours: `.blue`, `.orange`, `.purple`, `.teal`, `.pink`, `.gray`, `.indigo`, `.brown`, `.mint`, `.cyan`)
  - `enum GrammarRole: String, CaseIterable { var tone: GrammarTone; var color: Color; var english: String; var arabic: String; var reading: String }`
  - `struct GrammarPart: Equatable { let text: String; let role: GrammarRole?; let ending: String? }` with `static func job(_ text: String, _ role: GrammarRole, ending: String? = nil) -> GrammarPart` and `static func plain(_ text: String) -> GrammarPart`
  - `struct GrammarExample: Identifiable { let arabic: String; let reference: String?; let parts: [GrammarPart]; let translation: String; let reading: String; let why: String?; var surah: Int?; var ayah: Int? }` with `static func quran(arabic: String, reference: String, parts: [GrammarPart], translation: String, reading: String, why: String? = nil) -> GrammarExample` and `static func made(arabic: String, parts: [GrammarPart], translation: String, reading: String, why: String? = nil) -> GrammarExample`. The labels `arabic:` then `reference:` must stay adjacent: the quote checker's regex reads them.
  - `struct GrammarWord: Identifiable { let arabic: String; let reading: String; let english: String; var ending: String? = nil; var role: GrammarRole? = nil }` (one compact row: a pronoun, a plural, a verb form)
  - `struct GrammarCheck { let prompt: String; var arabic: String? = nil; var reference: String? = nil; let choices: [String]; let answer: Int; let explain: String }`
  - `enum GrammarStepItem { case example(GrammarExample), words([GrammarWord]), figure(GrammarFigure), text(String) }`
  - `struct GrammarStep { let title: String; let look: String; let items: [GrammarStepItem]; let check: GrammarCheck }`
  - `enum GrammarIdeaBlock { case text(String), formula([GrammarRole]), figure(GrammarFigure) }`
  - `struct GrammarTerm: Identifiable { let id: String; let arabic: String; let english: String; let gloss: String; let reading: String; var role: GrammarRole? = nil }`
  - `struct GrammarLesson { let topic: ArabicGrammarTopic; let summary: String; let buildsOn: [ArabicGrammarTopic]; let terms: [GrammarTerm]; let alsoUsed: [String]; let idea: [GrammarIdeaBlock]; let steps: [GrammarStep]; let remember: [String]; var minutes: Int; func searchPage() -> IslamArticle; var aiArticle: IslamArticle; static func anchor(_ topic: ArabicGrammarTopic, _ part: String) -> String }` (`anchor(.nominal, "step2")` → `"grammar-lesson:nominal:step2"`; the page puts the same key on that row with `.articleAnchor`)
  - `enum GrammarMarkup { struct Run: Equatable { let text: String; let role: GrammarRole? }; static func runs(_ text: String) -> [Run]; static func plain(_ text: String) -> String }`
  - `enum GrammarPaint { static func part(_ part: GrammarPart, highlightAllah: Bool) -> AttributedString; static func translation(_ text: String) -> AttributedString }`
  - `enum GrammarFigure` is declared here with one placeholder case `case none`; Task 3 replaces it with the real cases.
- Consumes: `ArabicGrammarTopic` (exists today), `IslamArticle.searchable(id:title:passages:)` and `.built(id:title:passages:)` (IslamArticles.swift:654-686), `Text.islamHighlighted(_:highlightAllah:)` (used by `GrammarTint.attributed`, ArabicGrammarViews.swift).

**Roles, exactly (case: English / Arabic / tone):**
subject: Subject / مُبۡتَدَأ / blue · predicate: Predicate / خَبَر / orange · kaanaNoun: Subject / ٱسۡمُ كَانَ / blue · kaanaPredicate: Predicate / خَبَرُ كَانَ / orange · innaNoun: Subject / ٱسۡمُ إِنَّ / blue · innaPredicate: Predicate / خَبَرُ إِنَّ / orange · verb: Verb / فِعۡل / purple · doer: Doer / فَاعِل / teal · standInDoer: Stand-in doer / نَائِبُ فَاعِل / teal · object: Object / مَفۡعُول بِهِ / pink · harf: Harf / حَرۡف / gray · majroor: After harf / مَجۡرُور / indigo · muDaaf: First noun / مُضَاف / brown · muDaafIlayhi: Second noun / مُضَاف إِلَيۡهِ / indigo · adjective: Adjective / نَعۡت / mint · haal: State / حَال / cyan · tamyeez: Specifier / تَمۡيِيز / cyan · absoluteObject: Absolute object / مَفۡعُول مُطۡلَق / cyan · reasonObject: Reason / مَفۡعُول لِأَجۡلِهِ / cyan · timePlaceObject: When or where / مَفۡعُول فِيهِ / cyan · withObject: Along with / مَفۡعُول مَعَهُ / cyan · excepted: Excepted / مُسۡتَثۡنًى / cyan · exceptedFrom: Excepted from / مُسۡتَثۡنًى مِنۡهُ / blue · condition: Condition / فِعۡلُ ٱلشَّرۡطِ / purple · answer: Answer / جَوَابُ ٱلشَّرۡطِ / orange. `reading` is the Latin (mubtada', khabar, ...). No chapter task adds a role; a missing one is raised with Abu.

**Markup:** a translation marks a job's words as `{role|words}`, role being the `GrammarRole` raw value: `"{subject|Allah} is {predicate|the Eternal Refuge}."`. An unknown role reads its words as plain; an unclosed `{` makes the whole string plain text (braces removed).

**Paint:** a job part is its role colour in full; with `ending`, only the ending is full colour and the rest `role.color.opacity(0.55)`. A plain part is primary, with the name of Allah red when `highlightAllah` (as `Text.islamHighlighted`). Inside a job part Allah takes the job colour. `ending` must be a whole-Character suffix of `text`.

**Minutes:** `minutes = max(2, Int((Double(words) / 150).rounded()))` where `words` counts the English words of summary, idea text, step titles and looks, translations, why lines, checks and remember.

- [ ] **Step 1: Write the failing tests** in `UnitTests/GrammarLessonModelTests.swift`, registered as above:

```swift
func testSpecColours() {
    XCTAssertEqual(GrammarRole.subject.tone, .blue); XCTAssertEqual(GrammarRole.predicate.tone, .orange)
    XCTAssertEqual(GrammarRole.verb.tone, .purple); XCTAssertEqual(GrammarRole.doer.tone, .teal)
    XCTAssertEqual(GrammarRole.object.tone, .pink); XCTAssertEqual(GrammarRole.harf.tone, .gray)
    XCTAssertEqual(GrammarRole.majroor.tone, .indigo); XCTAssertEqual(GrammarRole.muDaafIlayhi.tone, .indigo)
    XCTAssertEqual(GrammarRole.muDaaf.tone, .brown); XCTAssertEqual(GrammarRole.adjective.tone, .mint)
    XCTAssertEqual(GrammarRole.haal.tone, .cyan); XCTAssertEqual(GrammarRole.innaNoun.tone, .blue)
}
func testEveryRoleHasItsNames() { for r in GrammarRole.allCases { XCTAssertFalse(r.english.isEmpty || r.arabic.isEmpty || r.reading.isEmpty, "\(r)") } }
func testMarkupRuns() {
    let runs = GrammarMarkup.runs("{subject|Allah} is {predicate|the Eternal Refuge}.")
    XCTAssertEqual(runs.map(\.text), ["Allah", " is ", "the Eternal Refuge", "."])
    XCTAssertEqual(runs.map(\.role), [.subject, nil, .predicate, nil])
    XCTAssertEqual(GrammarMarkup.plain("{subject|Allah} is {predicate|the Eternal Refuge}."), "Allah is the Eternal Refuge.")
}
func testBrokenMarkupReadsAsPlainText() {
    XCTAssertEqual(GrammarMarkup.runs("{nobody|Allah} is One").map(\.text).joined(), "Allah is One")
    XCTAssertEqual(GrammarMarkup.plain("{subject|Allah is One"), "Allah is One")
    XCTAssertFalse(GrammarMarkup.plain("{subject|Allah is One").contains("{"))
}
func testJobColourOutranksAllahRed() {
    let inBlock = GrammarPaint.part(.job("ٱللَّهُ", .subject), highlightAllah: true)
    XCTAssertTrue(inBlock.runs.allSatisfy { $0.foregroundColor == GrammarRole.subject.color })
    // The plain part keeps Highlight Allah's own colour (whatever `Text.islamHighlighted` paints).
    let plain = GrammarPaint.part(.plain("وَٱللَّهُ"), highlightAllah: true)
    let expected = Text.islamHighlighted("وَٱللَّهُ", highlightAllah: true)
    XCTAssertEqual(plain.runs.map(\.foregroundColor), expected?.runs.map(\.foregroundColor))
    XCTAssertTrue(plain.runs.contains { $0.foregroundColor != nil })
}
func testEndingIsAWholeLetterSuffix() {
    let painted = GrammarPaint.part(.job("ٱلصَّمَدُ", .predicate, ending: "دُ"), highlightAllah: false)
    XCTAssertEqual(painted.runs.count, 2)
    XCTAssertEqual(painted.runs.last?.foregroundColor, GrammarRole.predicate.color)
}
func testExampleReadsItsReference() {
    let e = GrammarExample.quran(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
        parts: [.job("ٱللَّهُ", .subject), .job("ٱلصَّمَدُ", .predicate)], translation: "x", reading: "x")
    XCTAssertEqual(e.surah, 112); XCTAssertEqual(e.ayah, 2)
}
```

(The content-wide tests that walk every lesson need Task 2's catalog; they are in Task 2 Step 1.)

- [ ] **Step 2: Run to verify they fail.** `$BUILD test -quiet -only-testing:UnitTests/GrammarLessonModelTests` → compile errors naming `GrammarRole`, `GrammarMarkup`, `GrammarPaint`.

- [ ] **Step 3: Implement `GrammarLessonModel.swift`** with the interfaces above. `searchPage()` returns `IslamArticle.searchable(id: topic.pageID, title: topic.title, passages:)` with one passage per part of the page (hero, New Words, The Idea, each step, Remember), each passage's `anchor` the same key the page puts on that row (`GrammarLesson.anchor(_ part: String) -> String`, e.g. `"grammar-lesson:\(topic.rawValue):step2"`); translations go in through `GrammarMarkup.plain`. `aiArticle` is `.built(id: topic.pageID, title: topic.title, passages:)` over the same text.

- [ ] **Step 4: Extend `Scripts/verify_grammar_quotes.py`.** After each `arabic: "...", reference: "S:A"` match, if the text that follows (up to the next `.quran(`/`.made(` or end of file) has `parts: [ ... ]`, collect the `.job("…"` and `.plain("…"` strings in order and check: joined with spaces removed equals the quote with spaces removed (both NFC). With `--fix`, rewrite each part to the source's bytes: walk the fixed quote, skip spaces, and take the shortest slice whose NFC equals the part's NFC. Update the docstring's usage line to `iPhone/Islam/Arabic/Grammar*.swift`.

- [ ] **Step 5: Check the script on a scratch fixture.** Write two `.quran(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2", parts: [...])` calls to a file in the session scratchpad: one whose parts rebuild the quote, one with a missing part. Run `python3 Scripts/verify_grammar_quotes.py <fixture>` → exit 1 naming only the second. Run it on today's pages: `python3 Scripts/verify_grammar_quotes.py iPhone/Islam/Arabic/ArabicGrammar*.swift` → exit 0 (no regression).

- [ ] **Step 6: Run the tests.** Same command as Step 2 → exit 0, no failures.

- [ ] **Step 7: Checkpoint (no commit).** `git status --short` lists `GrammarLessonModel.swift`, the test file, the script, `project.pbxproj`.

### Task 2: The course catalog, progress and links

**Files:**
- Create: `iPhone/Islam/Arabic/GrammarCourse.swift` (phone and watch)
- Create: `iPhone/Islam/Arabic/GrammarCh1FirstSteps.swift`, `GrammarCh2Noun.swift`, `GrammarCh3Pronouns.swift`, `GrammarCh4LittleWords.swift`, `GrammarCh5Verb.swift`, `GrammarCh6Sentence.swift`, `GrammarCh7SayingMore.swift`, `GrammarCh8Quran.swift` (all in `iPhone/Islam/Arabic/`, phone and watch), each a stub
- Modify: `iPhone/Islam/Arabic/ArabicGrammarFoundations.swift:1-381` (the enum moves out; the index view stays for Task 4), `iPhone/Islam/Arabic/ArabicBasicsView.swift:20-31`, `iPhone/Islam/Arabic/ArabicTopics.swift:392-399,495`, `iPhone/Islam/IslamView.swift:1994-2000`, `iPhone/Helpers/System/AppLink.swift:313-316`, `iPhone/Settings/Cloud/CloudMergeRules.swift:133`, `iPhone/Settings/Model/ContentCategories.swift:119-122`, `iPhone/Settings/Model/Settings.swift:1347`, `Website/public/links.js:~45-52`
- Modify tests: `UnitTests/GrammarNumbersTests.swift:30`
- Test: `UnitTests/GrammarCourseTests.swift`

**Interfaces:**
- Consumes: Task 1's `GrammarLesson`.
- Produces (in `GrammarCourse.swift`):
  - `enum ArabicGrammarTopic: String, CaseIterable, Identifiable` with the cases below in this order, keeping `id`, `title`, `caption`, `arabic`, `specimen`, `systemImage`, `keywords`, `linkKey`, `pageID`, `topic(pageID:)`, `init?(linkKey:)`, `destination` (the old page views), and adding `var reading: String` (Latin of `arabic`), `var chapter: GrammarChapter?` (nil for `.terms`), `var number: Int?` (1-based place among the 35), `var lesson: GrammarLesson?`, `static let lessons: [ArabicGrammarTopic]` (the 35, in order), `var neighbors: (previous: ArabicGrammarTopic?, next: ArabicGrammarTopic?)`, `static func named(_ key: String) -> ArabicGrammarTopic?`, `static func continueLesson(done: Set<String>) -> ArabicGrammarTopic?`
  - `enum GrammarChapter: Int, CaseIterable, Identifiable { case firstSteps = 1, noun, pronouns, littleWords, verb, sentence, sayingMore, quran; var title: String; var topics: [ArabicGrammarTopic] }`
  - `final class GrammarLessonProgress: ObservableObject { static let shared; @Published private(set) var done: Set<String>; func isDone(_ id: String) -> Bool; func toggle(_ id: String) }`, key `"grammarLessonsDone"`, a copy of `TajweedLessonProgress` (TajweedCourse.swift:635-660) with its `StoredContentObserver`.
  - Each chapter file: `extension ArabicGrammarTopic { var chapterNLesson: GrammarLesson? { switch self { default: return nil } } }` (N = 1...8). `lesson` is `chapter1Lesson ?? chapter2Lesson ?? ... ?? chapter8Lesson`. Chapter tasks touch only their own file.
  - `pagedDestination` keeps today's behaviour in this task (Task 3 replaces it).

**The 35 lessons (case / linkKey / title / chapter):**

| Ch | Cases in order (linkKey when not the raw value) |
|---|---|
| firstSteps "First Steps" | overview, wordKinds (word-kinds), roots, endings |
| noun "The Noun" | gender, plurals, brokenPlurals (broken-plurals), definite, noun, diptotes, fiveNouns (five-nouns) |
| pronouns "Pronouns and Pointing" | pronouns, attachedPronouns (attached-pronouns), pointing |
| littleWords "Little Words" | harf, andThenNot (and-then-not) |
| verb "The Verb" | verb, present, moods, verbForms (verb-forms), weakVerbs (weak-verbs), derived |
| sentence "The Sentence" | nominal, verbal, idaafah, adjectives, kaana, inna |
| sayingMore "Saying More" | objects, haalTamyeez (haal-tamyeez), exception, negation, conditional |
| quran "Reading the Quran" | faatiha, inNumbers (in-numbers) |

Then `.terms` (Quick Reference, not a lesson). `.basics` is removed as a case. New or changed titles: overview "What Grammar Is"; endings "The Last Mark: Why Endings Change"; plurals "One, Two, Many"; brokenPlurals "Broken Plurals"; noun "The Three Cases"; pronouns "I, You, He"; attachedPronouns "My, Your, His"; harf "In, From, To"; andThenNot "And, Then, Not"; verb "The Past"; present "The Present and the Command"; verbForms "The Verb Forms". Every other title stays word for word. Until a lesson has data, `destination` for a new case is the page it comes from: endings → `ArabicBasicsView()`, brokenPlurals → `ArabicPluralsView()`, attachedPronouns → `ArabicPronounsView()`, andThenNot → `ArabicHarfView()`, present → `ArabicVerbView()`.

**`named(_:)`:** matches raw value or `linkKey` case-insensitively, and the legacy key `"basics"` → `.endings`. `init?(linkKey:)` and `topic(pageID:)` (strip `"Grammar-"`, then `named`) go through it.

- [ ] **Step 1: Write the failing tests** in `UnitTests/GrammarCourseTests.swift` (register it):

```swift
func testCourseShape() {
    XCTAssertEqual(GrammarChapter.allCases.count, 8)
    XCTAssertEqual(ArabicGrammarTopic.lessons.count, 35)
    XCTAssertEqual(GrammarChapter.allCases.map { $0.topics.count }, [4, 7, 3, 2, 6, 6, 5, 2])
    XCTAssertEqual(ArabicGrammarTopic.lessons.first, .overview); XCTAssertEqual(ArabicGrammarTopic.lessons.last, .inNumbers)
    XCTAssertNil(ArabicGrammarTopic.terms.chapter)
    XCTAssertEqual(ArabicGrammarTopic.nominal.number, 23)
}
func testEveryOldIDOpensALesson() {
    let old = ["overview","basics","wordKinds","roots","pronouns","harf","noun","gender","plurals","definite","fiveNouns",
               "diptotes","pointing","derived","verb","verbForms","weakVerbs","moods","nominal","verbal","kaana","inna",
               "idaafah","adjectives","objects","haalTamyeez","exception","negation","conditional","faatiha","inNumbers","terms"]
    for id in old { XCTAssertNotNil(ArabicGrammarTopic.named(id), id) }
    XCTAssertEqual(ArabicGrammarTopic.named("basics"), .endings)
    XCTAssertEqual(ArabicGrammarTopic(linkKey: "BASICS"), .endings)
    XCTAssertEqual(ArabicGrammarTopic.topic(pageID: "Grammar-basics"), .endings)
    XCTAssertEqual(ArabicGrammarTopic.named("verb-forms"), .verbForms)
}
func testNeighboursAndContinue() {
    XCTAssertNil(ArabicGrammarTopic.overview.neighbors.previous)
    XCTAssertEqual(ArabicGrammarTopic.endings.neighbors.next, .gender)
    XCTAssertNil(ArabicGrammarTopic.inNumbers.neighbors.next)
    XCTAssertEqual(ArabicGrammarTopic.continueLesson(done: []), .overview)
    XCTAssertEqual(ArabicGrammarTopic.continueLesson(done: ["overview", "wordKinds"]), .roots)
    XCTAssertNil(ArabicGrammarTopic.continueLesson(done: Set(ArabicGrammarTopic.lessons.map(\.rawValue))))
}
func testProgressIsSaved() {
    let p = GrammarLessonProgress.shared; let was = p.isDone("roots")
    p.toggle("roots"); XCTAssertNotEqual(p.isDone("roots"), was)
    XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "grammarLessonsDone")?.contains("roots"), !was)
    p.toggle("roots")
}
func testLessonsThatExistAreWellFormed() {
    let order = ArabicGrammarTopic.lessons
    var taught = Set<String>()
    for topic in order { guard let l = topic.lesson else { continue }
        XCTAssertEqual(l.topic, topic)
        for b in l.buildsOn { XCTAssertLessThan(order.firstIndex(of: b)!, order.firstIndex(of: topic)!, "\(topic) builds on later \(b)") }
        for t in l.alsoUsed { XCTAssertTrue(taught.contains(t), "\(topic) uses \(t) before it is taught") }
        XCTAssertFalse(l.steps.isEmpty, "\(topic)"); XCTAssertTrue((3...4).contains(l.remember.count), "\(topic)")
        for s in l.steps { XCTAssertGreaterThanOrEqual(s.check.choices.count, 2)
            XCTAssertTrue(s.check.choices.indices.contains(s.check.answer), s.title)
            XCTAssertEqual(Set(s.check.choices).count, s.check.choices.count, s.title) }
        for t in l.terms { XCTAssertTrue(taught.insert(t.id).inserted, "term \(t.id) taught twice") }
    }
}
// Every example in every lesson that has data. They pass with no lessons and then guard every chapter.
func testPartsRebuildTheQuote() {
    for e in GrammarCourseFixtures.allExamples {
        XCTAssertFalse(e.parts.contains { $0.text.isEmpty }, e.arabic)
        XCTAssertEqual(e.parts.map(\.text).joined().filter { $0 != " " }, e.arabic.filter { $0 != " " }, e.arabic)
        for p in e.parts { if let end = p.ending { XCTAssertTrue(Array(p.text).suffix(Array(end).count).elementsEqual(Array(end)), p.text) } }
    }
}
func testSplitsFallBetweenLetterShapes() {
    let nonJoining: Set<Unicode.Scalar> = ["\u{0621}","\u{0622}","\u{0623}","\u{0624}","\u{0625}","\u{0627}","\u{0629}","\u{062F}","\u{0630}","\u{0631}","\u{0632}","\u{0648}","\u{0671}"]
    let isMark: (Unicode.Scalar) -> Bool = { (0x064B...0x065F).contains($0.value) || $0.value == 0x0670 || (0x06D6...0x06ED).contains($0.value) }
    for e in GrammarCourseFixtures.allExamples {
        var rest = Substring(e.arabic)
        var previous: GrammarPart?
        for part in e.parts {
            let afterSpace = rest.first == " "
            rest = rest.drop(while: { $0 == " " })
            if let previous, !afterSpace, let last = previous.text.unicodeScalars.last(where: { !isMark($0) }) {
                XCTAssertTrue(nonJoining.contains(last), "\(e.arabic): split after \(previous.text) breaks the letter shapes")
            }
            rest = rest.dropFirst(part.text.count)
            previous = part
        }
    }
}
```

`GrammarCourseFixtures.allExamples` is a helper in the test file: every `GrammarExample` reachable from `ArabicGrammarTopic.lessons.compactMap(\.lesson)` through the steps' `.example` items.

Change `GrammarNumbersTests.swift:30` to `XCTAssertEqual(ArabicGrammarTopic.inNumbers.chapter, .quran)`.

- [ ] **Step 2: Run to verify they fail.** `$BUILD test -quiet -only-testing:UnitTests/GrammarCourseTests` → compile errors (`GrammarChapter`, `lessons`, `named`).

- [ ] **Step 3: Implement** `GrammarCourse.swift` and the eight stubs (register all nine). Move the enum out of `ArabicGrammarFoundations.swift` (delete `Group`; `GrammarTopicRow` and the index keep compiling by reading `chapter` instead of `group`). Update the call sites: `ArabicBasicsView` uses `.endings` for its pager and share ids; `ArabicTopicDestination` and `IslamView`'s `.grammar(raw)` use `ArabicGrammarTopic.named(raw)`; `ArabicTopicCatalog.grammarShelf` takes title and caption from the topic even for the five hand-made entries (keep their aliases). `AppLink.swift:480` needs no change (it goes through `init?(linkKey:)`).

- [ ] **Step 4: Register the progress key.** Beside each `"tajweedLessonsDone"`: `"grammarLessonsDone": .unionScalars(cap: nil)` in CloudMergeRules; in ContentCategories' `learning` keys, and add `snapshot.counted("grammarLessonsDone")` to `lessons` in its measure; in Settings.swift's content list. Run `python3 Scripts/check_cloud_manifest.py` → exit 0.

- [ ] **Step 5: Website keys.** In `Website/public/links.js`'s grammar map add `endings`, `"broken-plurals"`, `"attached-pronouns"`, `"and-then-not"`, `present` with their titles, update the renamed titles, and keep `basics` (links already sent) titled "The Last Mark: Why Endings Change".

- [ ] **Step 6: Run the tests.** `$BUILD test -quiet -only-testing:UnitTests/GrammarCourseTests -only-testing:UnitTests/GrammarLessonModelTests -only-testing:UnitTests/AppLinkTests -only-testing:UnitTests/ArabicTopicSearchTests -only-testing:UnitTests/GrammarNumbersTests` → exit 0. Then the watch build → exit 0.

- [ ] **Step 7: Checkpoint (no commit).** List the changed files.

### Task 3: The lesson page and its cards

**Files:**
- Create: `iPhone/Islam/Arabic/GrammarLessonKit.swift` (registered in both targets; phone views in `#if os(iOS)`, the watch view in `#if os(watchOS)`)
- Create: `iPhone/Islam/Arabic/GrammarFigures.swift` (phone and watch; the figure views move here in Task 15, for now it holds only the `GrammarFigure` switch view)
- Modify: `iPhone/Islam/Arabic/GrammarLessonModel.swift` (fill `GrammarFigure`), `iPhone/Islam/Arabic/GrammarCourse.swift` (`pagedDestination`), `iPhone/Islam/Arabic/ArabicGrammarViews.swift` and the page files (drop `private` on the figure views listed below)

**Interfaces:**
- Consumes: Tasks 1 and 2.
- Produces:
  - `enum GrammarFigure`: one case per figure view, named after the view without its suffix, its associated values the view's init parameters: `WordKindsStrip`, `EndingTrio`, `CaseGrid`, `PronounColumnsHeader` + `PronounRow` (one case, `pronounTable(attached: Bool)`, drawing the header and its rows), `PluralKindsStrip`, `PluralCountLadder`, `PluralRecipe`, `PluralCaseTable`, `BrokenPluralRow` (as `brokenPlurals`, its rows), `NegationTimeline`, `IraabGrid`, `GrammarCountChart`, `GrammarCard` strips. Any other drawing a chapter needs (a table built inline in an old page body) is moved into a named view **in its chapter file** and drawn through `.text`/`.words`, never by adding a case.
  - `struct GrammarFigureView: View { let figure: GrammarFigure }` in GrammarFigures.swift.
  - `struct GrammarLessonView: View { init(topic: ArabicGrammarTopic) }` (phone): holds `@State var topic`; if `topic.lesson` is nil its body is `topic.destination` under the same toolbar.
  - `struct GrammarQuranCard: View { let example: GrammarExample; let accent: Color }` (style A), `struct GrammarWordRows: View { let words: [GrammarWord]; let accent: Color }`, `struct GrammarTermCard: View { let term: GrammarTerm }`, `struct GrammarFormula: View { let roles: [GrammarRole] }`, `struct GrammarCheckCard: View { let check: GrammarCheck; let accent: Color }`.
  - `struct GrammarLessonWatchView: View { let topic: ArabicGrammarTopic }` (watch).
  - `ArabicGrammarTopic.pagedDestination`: `.terms` → `GrammarTermsView()`; a lesson → `GrammarLessonView(topic:)` on the phone, `GrammarLessonWatchView(topic:)` on the watch. `ArticleSequencePager` is no longer used for grammar.

**The page, top to bottom** (spec, "A lesson, top to bottom"): copy `TajweedLessonDetailView`'s frame (TajweedLessons.swift:22-160): `ScrollViewReader` + `List` + `.themedListRowBackground()`, scroll to the hero anchor on `topic` change, `.searchablePage(id: topic.pageID, share: PageShare(link: .grammar(topic.linkKey), title: topic.title), page: { lesson.searchPage() }, ai: { lesson.aiArticle }, disableNowPlayingInset: true)`, `.openScreen(.arabicGrammar, id: topic.rawValue)`, inline title, principal "Lesson N of 35" (`ViewThatFits` with "N of 35"), trailing chevrons that set `topic` to `neighbors` with a haptic.
1. Hero: `ResourceHero(eyebrow: "CHAPTER \(n) · \(chapter.title)" uppercased, systemImage: topic.systemImage, headline: topic.title, arabic: topic.arabic, source: topic.reading, message: lesson.summary)` with a footer of "Builds on:" buttons (each sets `topic`), Done mark and "\(minutes) min".
2. New Words (`TajweedLessonHeader(systemImage: "character.book.closed", title: "New Words", ...)`): `GrammarTermCard`s two across in a `LazyVGrid` under `.environment(\.layoutDirection, .rightToLeft)`; the Arabic term large in `role?.color ?? accent`, English bold, gloss caption, reading caption2. Then "Also used:" with each term's Arabic, English and "(Lesson N)".
3. The Idea (`lightbulb`): `.text` as body paragraphs, `.formula` as `GrammarFormula` (tinted boxes joined by "+", right to left, each with English over Arabic), `.figure` through `GrammarFigureView`.
4. Steps: one Section each, header a `GrammarStepBadge(number:accent:)` (a copy of the private `TajweedNumberBadge`, TajweedLessons.swift:872; leave the Tajweed file alone) with the bold title and `look` under it; rows: `.example` → `GrammarQuranCard`, `.words` → `GrammarWordRows`, `.figure` → `GrammarFigureView`, `.text` → body text; last row `GrammarCheckCard`.
5. Remember (`checkmark.circle`): bullets.
6. Mark as Done (copy TajweedLessons.swift:765-790 with `GrammarLessonProgress`), then Next Lesson as a `SettingsRowLabel` row that sets `topic` to `neighbors.next`.

**`GrammarQuranCard`** (spec, "The Quran card (style A)"; the probe's `ProbeCardA` in ArabicGrammarFoundations.swift is the reference drawing): header caps "QURAN" or "EXAMPLE", "Surah name · 112:2" (`QuranData.shared.surah(n)?.nameTransliteration` under `HAS_QURAN`, else the reference alone), a 44pt play circle: Quran → `QuranPlayer.shared.playAyah(surahNumber:ayahNumber:)` with pause/resume as `TajweedExampleCard.togglePlayback` (TajweedLessons.swift:1230); made-up → `ArabicSpeech.shared.speak(example.arabic)`. Parts in `WrappingHStack` (DailyHub.swift:518) under `.environment(\.layoutDirection, .rightToLeft)`: a job part is a `RoundedRectangle(cornerRadius: 12)` filled `role.color.opacity(0.13)` holding `Text(GrammarPaint.part(...))` over the English job (caption.bold, role colour) over the Arabic term (caption2, secondary); a plain part is the text alone, bottom-aligned with the blocks' Arabic. Arabic: Quran in `Font.arabic(Settings.hafsUthmaniFontName, size: CGFloat(appearance.fontArabicSize), relativeTo: .title)` with `.arabicFontDesign(custom: true)`; made-up in `appearance.islamArabicFont(base: CGFloat(appearance.fontArabicSize), relativeTo: .title)`. Then `Text(GrammarPaint.translation(example.translation))` (subheadline), the reading (caption, secondary), and the Why line with `lightbulb.fill` when present.

**`GrammarCheckCard`**: `TajweedQuizCards.questionCard` and `choiceButton` (TajweedLessons.swift:1300-1420) for one question: prompt, optional Arabic (Hafs face when `reference` is set), choices, CORRECT / NOT QUITE and `explain` after a tap, Try Again.

**Watch** (`GrammarLessonWatchView`): a `List`: title and summary; idea text; each step: title, each example as Arabic (plain `Text`) + `GrammarMarkup.plain(translation)`, words as Arabic + English rows, the check's prompt and its answer in a `DisclosureGroup("Answer")`; Remember. No figures, no cards.

**Debug:** `-grammarLessonOnly hero,words,idea,step1,step2,...,remember,next` shows only those parts (the `shows(_:)` pattern, TajweedLessons.swift:132-150), so screenshots reach lower parts.

- [ ] **Step 1: Before shot.** Clear `~/Downloads/claude-screenshots/Al-Islam-iOS/*.png` with `find ... -maxdepth 1 -name '*.png' -delete` and anything there older than 7 days. Build and launch today's app with `-islamDestination arabicAlphabet -arabicTopic nominal` → save `1-nominal-before.png`.
- [ ] **Step 2: Implement** the files above. Make `GrammarLessonView` draw a hard-coded `#if DEBUG` lesson when launched with `-grammarKitDemo` (the probe's three examples from `GrammarProbe` rewritten as `GrammarExample`s) so this task can be seen before any chapter exists.
- [ ] **Step 3: Build.** `$BUILD build -quiet` → exit 0; watch build → exit 0.
- [ ] **Step 4: Tests still pass.** `-only-testing:UnitTests/GrammarCourseTests -only-testing:UnitTests/GrammarLessonModelTests` → exit 0.
- [ ] **Step 5: Look at it.** Launch with `-islamDestination arabicGrammar -grammarTopic overview -grammarKitDemo` and each `-grammarLessonOnly` part; compare with `/private/tmp/claude-501/s/851823085192/scratchpad/probe/` (the approved style A shots, if still there) and fix spacing until it matches.
- [ ] **Step 6: Review Focus 5.** Relaunch with `-AppleLanguages "(ar)"` and again with `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL`: blocks run right to left in reading order and wrap; nothing clips. Light and dark (`xcrun simctl ui $SIM appearance dark`, then back to light): every role colour is readable on its tint.
- [ ] **Step 7: Checkpoint (no commit).**

### Task 4: The course page

**Files:**
- Modify: `iPhone/Islam/Arabic/ArabicGrammarFoundations.swift` (`ArabicGrammarView` and its helpers; delete `GrammarTopicRow` and `GrammarFoundationsHero` once unused)

**Interfaces:**
- Consumes: `ArabicGrammarTopic.lessons`, `GrammarChapter`, `GrammarLessonProgress`, `ArabicGrammarTopic.continueLesson(done:)`, `pagedDestination`.
- Produces: `ArabicGrammarView` (same name, same callers in IslamView.swift).

Copy `TajweedCourseView`'s structure (TajweedView.swift:18-545):
1. `ResourceHeroSection(ResourceHero(...))` with stats "35 lessons", "8 chapters", total minutes ("in all"), and a chapter strip (eight numbered capsules; tapping one scrolls to its section).
2. "CONTINUE": the `continueLesson` row (hidden when every lesson is done; when none is done it says "Start with Lesson 1").
3. One section per chapter, header "CHAPTER N · TITLE" with "k of n done", rows numbered 1...35 (a checkmark replaces the number when done): title, Arabic name, caption, minutes.
4. "QUICK REFERENCE": Grammar Terms (`.terms`), Quran Words, Default Tashkeel, Hamzatul WaSl (the existing destinations the old index linked).
5. "LEARN MORE": the existing `GrammarRelatedSection`.
6. Search: filters lessons by title, Arabic, reading, caption, keywords, and (when the lesson has data) its terms' English and Arabic; results as one "LESSONS" section.

Rows open `pagedDestination`. Make `-grammarTopic <id>` (read at ArabicGrammarFoundations.swift:429) push that lesson, using `named(_:)`.

- [ ] **Step 1: Before shot** `2-course-before.png` (`-islamDestination arabicGrammar`, today's build from Task 3 Step 1 if still installed, else take it before editing this file).
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Build** → exit 0; watch build → exit 0 (the watch index stays a plain list of chapters and lessons).
- [ ] **Step 4: Look at it.** Launch `-islamDestination arabicGrammar` → `2-course-after.png`; with `-grammarTopic roots` → lands on the lesson (old page body, new toolbar). Mark a lesson done and back out: its row shows the check and Continue moves on.
- [ ] **Step 5: Checkpoint (no commit).**

### Task 5: Chapter 1 and The Nominal Sentence

**Files:**
- Modify: `iPhone/Islam/Arabic/GrammarCh1FirstSteps.swift`, `iPhone/Islam/Arabic/GrammarCh6Sentence.swift` (nominal only)
- Read (content source): `ArabicGrammarWordPages.swift` (`GrammarOverviewView`, `GrammarWordKindsView`, `GrammarRootsView`), `ArabicBasicsView.swift` (`ArabicBasicsView`), `ArabicGrammarViews.swift` (`ArabicNounView`), `ArabicGrammarSentencePages.swift` (`GrammarNominalSentenceView`)

**Interfaces:**
- Consumes: Task 1 types, Task 3 figures.
- Produces: `chapter1Lesson` for overview, wordKinds, roots, endings; `chapter6Lesson` for nominal.

**How to convert a page into a lesson** (every chapter task follows this):
- Read the whole old page. Every example, Quran quote, table and diagram lands in the lesson (or, for the split pages, in the sibling lesson the spec assigns it). Nothing is dropped.
- The footer that explained a section becomes plain-English text **before** its examples: either in The Idea or as the step's `look` line plus a `.text` item. Rewrite it longer and clearer; say the English name first with the Arabic term beside it ("the subject (مُبۡتَدَأ)"), the Latin only where it helps reading.
- Each old section becomes a step (merge tiny ones, split big ones; aim for 3 to 5 steps). Each step gets one check: a question answered by what the step just showed, three or four choices, an `explain` that teaches why.
- Quran rows become `.example(.quran(...))` with parts and jobs; a phrase whose point is a single word or ending keeps the rest of the words as `.plain` parts. Made-up phrases become `.made(...)`. Lists of single words (pronoun lists, plurals, verb tables) become `.words([...])`.
- New Words: the terms this lesson is the first to teach (each term is taught once in the whole course; `testLessonsThatExistAreWellFormed` enforces it). Also used: earlier terms it leans on.
- Remember: three or four lines.
- Then: `python3 Scripts/verify_grammar_quotes.py <your chapter file> --fix`, then again without `--fix` → exit 0.

**Lesson 4, The Last Mark: Why Endings Change** is new: it takes the "why the last vowel moves" teaching from `ArabicNounView`'s opening sections and `ArabicBasicsView`'s case-ending sections (the full six-endings grid stays for lesson 9, The Three Cases); it introduces raf' (مَرۡفُوع), naSb (مَنۡصُوب), jarr (مَجۡرُور) and the word i'raab (إِعۡرَاب) at the level "the last mark tells you the word's job".

- [ ] **Step 1: Write the five lessons** (steps above).
- [ ] **Step 2: Quotes.** Verifier with `--fix`, then without → exit 0.
- [ ] **Step 3: Tests.** `-only-testing:UnitTests/GrammarCourseTests -only-testing:UnitTests/GrammarLessonModelTests` → exit 0 (parts rebuild their quotes, splits fall between letter shapes, terms taught once).
- [ ] **Step 4: Build** → exit 0; watch build → exit 0.
- [ ] **Step 5: Content check against the old pages.** For each converted page, list every Arabic string in the old view body (`grep -o '"[^"]*[؀-ۿ][^"]*"'`, or a short script) and confirm each appears in the new chapter file or in the sibling lesson the spec assigns it. Paste the count ("old 64, carried 64") into the checkpoint.
- [ ] **Step 6: After shots.** `1-nominal-after.png` (`-grammarTopic nominal`, hero + New Words), `3-nominal-step1.png` (`-grammarLessonOnly step1`), `4-nominal-check.png` (a step's check), `5-endings-idea.png` (`-grammarTopic endings -grammarLessonOnly idea`), all with the course page shot from Task 4.
- [ ] **Step 7: Phase 1 gate.** Send the shots to Abu (SendUserFile) with a short note: what is real, what is still the old page behind the new toolbar. Stop until Abu replies. Fold any change Abu asks for into Tasks 1 to 5 before Phase 2.

---

## Phase 2: the other chapters

Tasks 6 to 12 touch only their own chapter file (plus moving a private drawing they need into that file), so they can run in parallel. Each follows Task 5's "How to convert a page into a lesson" and its Steps 2 to 5 (verifier, tests, build, content check), then a checkpoint listing the file and the "old N, carried N" counts. Each lesson's sources:

### Task 6: Chapter 2, The Noun (`GrammarCh2Noun.swift`)
gender ← `GrammarGenderView`; plurals ← `ArabicPluralsView` (sound plurals, dual, the count ladder); brokenPlurals ← `ArabicPluralsView` (broken plurals, `BrokenPluralRow`, the recipe); definite ← `GrammarDefiniteView`; noun ("The Three Cases") ← `ArabicNounView` (six endings, `CaseGrid`, `EndingTrio`, mabni) minus what lesson 4 took, plus the rest of `ArabicBasicsView` (spec: Basic Grammar folds into lessons 4 and 9; its gender, dual and plural examples go to gender and plurals where those lessons lack them); diptotes ← `GrammarDiptotesView`; fiveNouns ← `GrammarFiveNounsView`.

### Task 7: Chapter 3, Pronouns and Pointing (`GrammarCh3Pronouns.swift`)
pronouns ← `ArabicPronounsView`'s detached pronouns (`pronounTable(attached: false)`); attachedPronouns ← its attached endings on nouns, verbs and harfs (`pronounTable(attached: true)`); pointing ← `GrammarPointingView`.

### Task 8: Chapter 4, Little Words (`GrammarCh4LittleWords.swift`)
harf ("In, From, To") ← `ArabicHarfView`'s harf of jarr sections (role `majroor` after each); andThenNot ← its remaining sections (joining waaw, fa, thumma, negation harfs, others).

### Task 9: Chapter 5, The Verb (`GrammarCh5Verb.swift`)
verb ("The Past") ← `ArabicVerbView`'s past tense sections; present ← its present, command and passive sections; moods ← `GrammarMoodsView`; verbForms ← `GrammarVerbFormsView` (all ten sections: Form I's six patterns, Forms II to X, four-letter forms, Form XI); weakVerbs ← `GrammarWeakVerbsView`; derived ← `GrammarDerivedNounsView`.

### Task 10: Chapter 6, The Sentence, the rest (`GrammarCh6Sentence.swift`)
verbal ← `GrammarVerbalSentenceView`; idaafah ← `GrammarIdaafahView`; adjectives ← `GrammarAdjectivesView`; kaana ← `GrammarKaanaView` (roles `kaanaNoun`, `kaanaPredicate`); inna ← `GrammarInnaView` (`innaNoun`, `innaPredicate`). Leave `nominal` as Task 5 wrote it.

### Task 11: Chapter 7, Saying More (`GrammarCh7SayingMore.swift`)
objects ← `GrammarObjectsView`; haalTamyeez ← `GrammarHaalTamyeezView`; exception ← `GrammarExceptionView`; negation ← `GrammarNegationView` (`negationTimeline`); conditional ← `GrammarConditionalView` (in ArabicGrammarVerbPages.swift; roles `condition`, `answer`).

### Task 12: Chapter 8, Reading the Quran (`GrammarCh8Quran.swift`)
faatiha ← `GrammarFaatihaView`: one step per ayah, every word a job part, the `iraab(...)` grid kept; inNumbers ← `GrammarNumbersView` (`countChart(...)` figures; the counts stay as they are, `UnitTests/GrammarNumbersTests` must still pass).

### Task 13: Grammar Terms from the lessons

**Files:** Modify `iPhone/Islam/Arabic/ArabicGrammarWordPages.swift` (`GrammarTermsView`); test in `UnitTests/GrammarCourseTests.swift`.

**Interfaces:** Produces `static var allTerms: [(term: GrammarTerm, topic: ArabicGrammarTopic)]` on `ArabicGrammarTopic` (every lesson's terms in course order).

- [ ] **Step 1: Failing test** `testEveryGlossaryTermIsTaught`: every term the old `GrammarTermsView` lists (copy its Arabic strings into the test as a fixed array before editing the view) appears in `allTerms` by Arabic.
- [ ] **Step 2: Run** → fails, naming the terms no lesson teaches.
- [ ] **Step 3: Teach the missing ones** in the lesson that covers each (a New Word there), then rebuild `GrammarTermsView` from `allTerms`: grouped by chapter, each row the Arabic, the English, the gloss, and "Lesson N" opening that lesson.
- [ ] **Step 4: Run** the test → passes; build → exit 0.
- [ ] **Step 5: Checkpoint (no commit).**

### Task 14: Consistency review

One reviewer reads all eight chapter files together (not the diff alone) against the spec and checks: the same English name and Arabic spelling for each term everywhere; roles used per the role table (no subject painted as `doer`); every check answerable from its own step; no Latin-only term; no em dashes (`grep -n "$(printf '\xe2\x80\x94')" iPhone/Islam/Arabic/Grammar*.swift` → nothing); voice and length even across chapters. Fixes go into the chapter files; then rerun the verifier on all of them and the two test classes.

---

## Phase 3: finish

### Task 15: Delete the old pages and the probe

**Files:**
- Move to `iPhone/Islam/Arabic/GrammarFigures.swift`: `WordKindsStrip`, `GrammarCard`, `EndingTrio`, `CaseGrid`, `PronounColumnsHeader`, `PronounRow`, `PronounEntry`, `PronounColumns`, `PluralKindsStrip`, `PluralCountLadder`, `PluralRecipe`, `PluralCaseTable`, `BrokenPluralRow`, `NegationTimeline`, `IraabGrid`, `GrammarCountChart`, `GrammarTint` (`UnitTests/GrammarTintTests` reads it), `RootTint`, `GrammarTermsView`
- Move to `iPhone/Islam/Arabic/GrammarCh8Quran.swift`: `QuranGrammarCounts` (ArabicGrammarMorePages.swift:846; `UnitTests/GrammarNumbersTests` reads it), and change the file named in `Scripts/count_quran_grammar.py`'s docstring (line 2)
- Delete: every page view (`Grammar*View` in the page files, `ArabicPronounsView`, `ArabicNounView`, `ArabicVerbView`, `ArabicHarfView`, `ArabicPluralsView`, `ArabicBasicsView` only, not the rest of ArabicBasicsView.swift), `GrammarPage`, `GrammarExampleRow`, `GrammarDebugRowID`, `GrammarDebugScroll`, the `GrammarProbe` / `GrammarCourseProbe` / `Probe*` block at the end of ArabicGrammarFoundations.swift; then the emptied files (`ArabicGrammarNounPages.swift`, `ArabicGrammarVerbPages.swift`, `ArabicGrammarSentencePages.swift`, `ArabicGrammarMorePages.swift`, `ArabicGrammarViews.swift`, `ArabicGrammarWordPages.swift`) from disk and from the project (remove their PBXBuildFile, PBXFileReference, group and both Sources-phase lines)
- Modify: `IslamView.swift` `case .arabicGrammar:` back to plain `ArabicGrammarView()` (remove the `GrammarProbe` branch); `ArabicGrammarTopic.destination` and the nil-lesson fallback in `GrammarLessonView` removed; `ArabicTopicDestination`'s `"basics"` opens `.endings`
- Test: add to `GrammarCourseTests`

- [ ] **Step 1: Failing test** `testEveryLessonHasData`: `XCTAssertTrue(ArabicGrammarTopic.lessons.allSatisfy { $0.lesson != nil })`. Run → passes already if Phase 2 is complete; if not, stop and finish Phase 2.
- [ ] **Step 2: Move, delete, unregister.** `./Scripts/xcode_register.py --check iPhone/Islam/Arabic/Grammar*.swift` → exit 0; `grep -n "ArabicGrammarNounPages\|ArabicGrammarVerbPages\|ArabicGrammarSentencePages\|ArabicGrammarMorePages\|ArabicGrammarViews\|ArabicGrammarWordPages" Al-Islam.xcodeproj/project.pbxproj` → nothing; `grep -rn "GrammarProbe\|GrammarExampleRow\|GrammarPage<" iPhone` → nothing.
- [ ] **Step 3: Build** → exit 0; watch build → exit 0.
- [ ] **Step 4: All tests.** `$BUILD test -quiet -only-testing:UnitTests` → exit 0 (note any failure that also fails on a clean checkout of HEAD as pre-existing, with its name).
- [ ] **Step 5: Checkpoint (no commit).**

### Task 16: Verify, What's New, screenshots, memory

**Files:** Modify `iPhone/WhatsNewNotes.swift` (release "4.6.9", after the last item); create `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/memory/grammar-course-2026-12-12.md` and add its line to `MEMORY.md`; update the "What was built" note at the end of this plan.

- [ ] **Step 1: Quotes.** Get the old count first: copy each old page file out of HEAD (`git show HEAD:iPhone/Islam/Arabic/<file> > <scratchpad>/<file>`) and run the verifier on those copies. Then `python3 Scripts/verify_grammar_quotes.py iPhone/Islam/Arabic/Grammar*.swift` → exit 0, with a quote count at least the old one.
- [ ] **Step 2: What's New** item:

```swift
WhatsNewItem(
    id: "4.6.9-grammar-course",
    symbol: "graduationcap",
    tint: SettingsTint.islam,
    title: String(localized: "Arabic Grammar, Step by Step", comment: "What's New"),
    detail: String(localized: "Arabic Grammar is now a course of 35 short lessons in 8 chapters, in the order you need them. Each lesson explains the idea first, names every term in English and Arabic, shows each part of a Quran ayah in its own color with its job under it, and asks one question after each step. Your progress is saved, and Continue takes you to your next lesson.", comment: "What's New")
),
```

Run `-only-testing:UnitTests/WhatsNewTests` → exit 0.
- [ ] **Step 3: Screenshots.** Fresh set (delete the folder's PNGs first): `1-course-before/after`, `2-nominal-before/after`, `3-faatiha-before/after` (`-grammarTopic faatiha`, step 1), `4-verb-forms-before/after`, plus `5-watch-lesson.png` if the watch simulator is already booted (never boot a second one just for this). Before shots come from the masters saved in Tasks 3 and 4 (keep copies in the session scratchpad; other chats wipe the Downloads folder).
- [ ] **Step 4: Memory.** One file: what was built, the decisions Abu made (the spec's table), where lessons live, the `{role|words}` markup, the joining-letter split rule, translations owed (every new string is English only), and that the old `-arabicTopic` debug ids still work through `named`.
- [ ] **Step 5: Final report to Abu.** Changed and deleted files, the What's New line, the screenshot links in before/after pairs, that nothing is committed, and that the new strings need the translation round.

---

## What was built

Built 2026-12-12 to 12-13, uncommitted on `main`. The full record, with every ruling, is the ledger in `.superpowers/sdd/Grammar Course Plan/progress.md` (git-ignored).

- **The kit:** `GrammarLessonModel.swift` (lesson, term, step, example, part, check, figure), `GrammarLessonKit.swift` (the lesson page, the Quran word-block card, the per-step check, the watch page), `GrammarCourse.swift` (chapters, order, progress, Continue), `GrammarFigures.swift` (the figures and tables carried from the old pages, plus Grammar Terms rebuilt from the lessons).
- **The lessons:** `GrammarCh1FirstSteps.swift` to `GrammarCh8Quran.swift`, 35 lessons in 8 chapters. 545 Quran quotes, every one matching the Hafs text (`Scripts/verify_grammar_quotes.py`), 432 of them split into word blocks. The old pages had 444.
- **Deleted:** the six old page files (`ArabicGrammarNounPages`, `VerbPages`, `SentencePages`, `MorePages`, `Views`, `WordPages`), `ArabicBasicsView`, the probe, `GrammarRelatedSection`, `ArabicGrammarTopic.destination`. Old `-arabicTopic` ids still open their lesson through `ArabicGrammarTopic.named`; "basics" (Basic Grammar) opens The Last Mark: Why Endings Change.
- **Course page:** same toolbar as the Tajweed Course (the Islam Settings gear); no course-wide Ask AI.
- **Names:** the cases are the u-case, a-case and i-case (مَرۡفُوع, مَنۡصُوب, مَجۡرُور), jazm is the stop (مَجۡزُوم); particles are harfs from Chapter 4 on.
- **Tests:** `GrammarCourseTests` (course shape, old ids, progress, well-formed lessons, every lesson has data, every old glossary term taught, parts rebuild the quote, splits fall between letter shapes), `GrammarLessonModelTests`, `GrammarNumbersTests`, `GrammarTintTests`.
- **Owed:** every new string is English only until the next translation round.
