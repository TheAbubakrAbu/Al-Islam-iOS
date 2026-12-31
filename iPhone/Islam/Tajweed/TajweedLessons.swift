#if os(iOS)
import SwiftUI

// One lesson of the tajweed course (TajweedCourse.swift), drawn in Tilawa's design (Abu, 2026-09-23:
// "I like his design style more"): a hero card, then one card per beat in the order a teacher gives
// them, each headed by an icon in the lesson's colour. The colour is the reader's own colour for the
// rule the lesson teaches (ikhfa green, qalqalah blue), and the app's accent where there is none.
//
//   what it is  ->  when it fires  ->  what it looks like  ->  the letters  ->  why  ->  in words  ->
//   what to remember  ->  what goes wrong  ->  drill it  ->  hear it  ->  watch it  ->  test yourself
//   ->  where it sits on the alphabet  ->  what to read next
//
// Every block is optional except the explanation, so a lesson with no rule card or no drills simply
// renders fewer cards. The Al-Islam blocks merged in from Tajweed Foundations (word lists, videos,
// diagrams, letter families, article doors, stop signs) sit among Tilawa's where they teach.
//
// Previous and Next replace the lesson in place rather than pushing (Tilawa's rule: the back button
// goes to the course, not back through every lesson stepped through), and the list scrolls to the top.

// MARK: - A lesson's drawing

/// What a lesson shows before it explains: the drawing Tajweed Foundations teaches the same rule with
/// (2026-12-30; until then one lesson of the fifty-eight had a picture).
enum TajweedLessonPicture: Equatable {
    case art(TajweedArt.Kind)
    case map(LetterMapDiagram.Kind)
    /// How ر or ل decides its weight.
    case weight(String)
    /// How full a heavy letter sounds under each mark.
    case ranks(String)
    case longVowels
    /// The head from the side with these exits marked, beside the close-up of the organ they share.
    case mouth([Int], MakhrajDetailPicture?)
    /// The four parts of the tongue, from above.
    case tongue
    /// Four endings as they are written and as they are said at a stop.
    case stopping

    /// The drawings by lesson id, only where one teaches that lesson. A lesson that is not here has none:
    /// its subject is an etiquette, a list of words, or something no drawing of ours shows yet.
    static let byLesson: [String: [TajweedLessonPicture]] = [
        "alphabet": [.art(.compare)],
        "harakat": [.art(.lips)],
        "sukoon": [.art(.sukoon)],
        "madd-letters": [.longVowels],
        "jawf-letters": [.mouth([1], .hollow)],
        "throat-letters": [.mouth([2, 3, 4], .throat(Set(MakhrajThroatBand.allCases)))],
        "tongue-regions": [.tongue],
        "lips-nasal-passage": [.mouth([15, 16, 17], .lips(.closed))],
        "sifat-overview": [.art(.compare)],
        "heavy-light-letters": [.map(.weights), .ranks("ق")],
        "ra-tafkheem-tarqeeq": [.weight("ر")],
        "lafz-al-jalalah": [.weight("ل")],
        "nun-sakin-overview": [.art(.wheel(.noon))],
        "idhhar": [.art(.arc(.noon, .clear))],
        "idgham-with-ghunnah": [.art(.arc(.noon, .mergeNasal))],
        "idgham-without-ghunnah": [.art(.arc(.noon, .merge))],
        "iqlab": [.art(.arc(.noon, .turn))],
        "ikhfa": [.art(.arc(.noon, .hide))],
        "mim-sakin-rules": [.art(.wheel(.meem))],
        "ghunnah": [.mouth([17], nil)],
        "madd-tabii": [.art(.someMadds(["natural"]))],
        "madd-muttasil": [.art(.someMadds(["natural", "muttasil"]))],
        "madd-munfasil": [.art(.someMadds(["muttasil", "munfasil"]))],
        "madd-badal": [.art(.someMadds(["natural", "badal"]))],
        "madd-arid": [.art(.someMadds(["natural", "aarid"]))],
        "madd-lazim": [.art(.laazim)],
        "mudood-chart": [.art(.madds)],
        "qalqalah": [.art(.echo)],
        "hamzat-al-wasl": [.art(.starts)],
        "lam-shamsiyyah-qamariyyah": [.art(.wheel(.laam))],
        "tanween-shapes": [.art(.tanween)],
        "waqf-types": [.art(.stops)],
        "waqf-changes": [.stopping],
        "ibtida": [.art(.starts)],
    ]
}

struct TajweedLessonPictureView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let picture: TajweedLessonPicture

    var body: some View {
        switch picture {
        case .art(let kind): TajweedArt(kind)
        case .map(let kind): LetterMapDiagram(kind)
        case .weight(let letter): WeightRuleTree(letter: letter)
        case .ranks(let letter): TafkheemRanksDiagram(letter: letter)
        case .longVowels: LongVowelDiagram()
        case .mouth(let exits, let detail):
            MakhrajPicturesRow(exits: LetterTraits.makharij.filter { exits.contains($0.id) }, detail: detail, numbered: exits.count == 1)
        case .tongue: tongue
        case .stopping:
            // One of each kind from the Waqf page of Tajweed Foundations, in its own words.
            TajweedWordCard(String(localized: "Connected → Stopping"), words: [
                TajweedWord("ٱلۡعَٰلَمِينَ ← ٱلۡعَٰلَمِينۡ", "al-ʿālamīna → al-ʿālamīn"),
                TajweedWord("عَلِيمٍ ← عَلِيمۡ", String(localized: "Kasratayn: dropped")),
                TajweedWord("كِتَٰبًا ← كِتَٰبَا", String(localized: "Fathatayn + alif: the alif stays")),
                TajweedWord("رَحۡمَةٌ ← رَحۡمَهۡ", "raḥmah"),
            ], stacked: true, size: 23)
        }
    }

    private var tongue: some View {
        let zones: [(name: String, region: MakhrajTongueRegion)] = [
            (String(localized: "The deepest part"), .back), (String(localized: "The middle"), .middle),
            (String(localized: "The edges"), .sides), (String(localized: "The tip"), .tip),
        ]
        return SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 1 : 2, spacing: 10, columnSpacing: 10) {
            ForEach(zones.indices, id: \.self) { index in
                MakhrajPictureCard(label: zones[index].name) { MakhrajDetailView(picture: .tongue(zones[index].region)) }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lesson

struct TajweedLessonDetailView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var progress = TajweedLessonProgress.shared

    @State private var lesson: TajweedLesson
    /// The letter a tile asked to open. Tiles share List rows, so the List owns the one destination.
    @State private var door: ArabicDoor?
    @State private var showLegend = false

    /// The hero's anchor: Previous and Next scroll back to it, and the search lands on it.
    private static let topID = ArticleHeader.anchorID(TajweedLesson.anchor("hero"))

    init(lesson: TajweedLesson) {
        _lesson = State(initialValue: lesson)
    }

    private var accent: Color { lesson.accent(fallback: appearance.accent) }

    private var arabicFont: Font {
        Font.arabic(appearance.quranDisplayFace, size: CGFloat(appearance.fontArabicSize))
    }

    var body: some View {
        let _ = RenderCounter.hit("TajweedLessonDetailView")
        ScrollViewReader { proxy in
            List {
                Group {
                    if shows("hero") { heroSection }
                    // The videos come first (Abu, 2026-11-09: "YouTube video links at the top of each
                    // thing"); they used to sit after the examples.
                    if shows("videos") { videosSection }
                    if shows("rule") { ruleSection }
                    if shows("picture") { pictureSection }
                    if shows("definition") { definitionSection }
                    if shows("images") { imagesSection }
                    if shows("letters") { lettersSection }
                    if shows("explanation") { explanationSection }
                    if shows("words") { wordsSection }
                    if shows("keypoints") { keyPointsSection }
                    if shows("table") { tableSection }
                    if shows("extras") { extrasSection }
                    if shows("mistakes") { mistakesSection }
                    if shows("drills") { drillsSection }
                    if shows("examples") { examplesSection }
                    if shows("quiz") { quizSection }
                    if shows("families") { familiesSection }
                    if shows("next") { readNextSection }
                    if shows("step") { stepSection }
                }
                .themedListRowBackground()
            }
            // The lesson's search bar at the foot, and Share and the AI in its ⋯ (Abu, 2026-11-24: "add a
            // search bar to those pages with no search bar ... Tajweed course if possible"). Its words as
            // shown for the bar, in English for the AI.
            .searchablePage(id: IslamArticle.lessonPrefix + lesson.id,
                            share: PageShare(link: .lesson(lesson.id), title: lesson.titleEn.localizedDisplay, sheetTitle: String(localized: "Share Lesson"),
                                             source: String(localized: "Tajweed Course"),
                                             text: { [lesson] in lesson.searchPage(quranData: QuranData.shared).plainWords }),
                            page: { [lesson] in lesson.searchPage(quranData: QuranData.shared) },
                            ai: { [lesson] in lesson.aiArticle },
                            disableNowPlayingInset: true, steps: steps)
            .onChange(of: lesson.id) { _ in
                withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.25)) {
                    proxy.scrollTo(Self.topID, anchor: .top)
                }
            }
        }
        .arabicDoorDestination($door)
        .openScreen(.tajweedLesson, id: lesson.id)
        .navigationTitle(lesson.titleEn.localizedDisplay)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if let position = TajweedLessonsStore.shared.position(of: lesson.id) {
                    // With the AI and Previous | Next in the bar too, a narrow phone may have room for
                    // the numbers alone.
                    ViewThatFits(in: .horizontal) {
                        Text("Lesson \(position.number) of \(position.total)")
                        Text("\(position.number) of \(position.total)")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                }
            }
        }
        .sheet(isPresented: $showLegend) {
            SheetNavigationContainer {
                TajweedLegendView()
            }
            .smallMediumSheetPresentation(startLarge: true)
        }
    }

    #if DEBUG
    /// `-tajweedLessonOnly <cards>`: only those cards (comma-separated: hero, videos, rule, picture, definition,
    /// images, letters, explanation, words, keypoints, table, extras, mistakes, drills, examples, quiz,
    /// families, next, step), so a screenshot reaches the lower ones: nothing here can scroll the
    /// simulator.
    private static let debugOnly: Set<String>? = {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-tajweedLessonOnly"), args.indices.contains(idx + 1) else { return nil }
        return Set(args[idx + 1].split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) })
    }()
    #endif

    private func shows(_ card: String) -> Bool {
        #if DEBUG
        return Self.debugOnly?.contains(card) ?? true
        #else
        return true
        #endif
    }

    private func step(to other: TajweedLesson?) {
        guard let other else { return }
        lesson = other
    }

    /// Previous and Next at the ends of the bottom bar, as on a letter's page.
    private var steps: PageSteps {
        let neighbors = TajweedLessonsStore.shared.neighbors(of: lesson.id)
        return PageSteps(
            previous: .init(label: String(localized: "Previous lesson"), go: neighbors.previous.map { other in { step(to: other) } }),
            next: .init(label: String(localized: "Next lesson"), go: neighbors.next.map { other in { step(to: other) } })
        )
    }

    // MARK: Hero

    /// The lesson's `ResourceHero` (Abu, 2026-10-03: overviews "pretty like pillars and beliefs"): the
    /// chapter as the eyebrow, the title with its Arabic beside it, the transliteration under the title
    /// (the hero's small accent line), the summary, and Done and the reading time as the footer. Worn in
    /// the lesson's colour like every other card on the page.
    private var heroSection: some View {
        let tint = accent
        let done = progress.isDone(lesson.id)
        return Section {
            ResourceHero(
                eyebrow: (TajweedLessonsStore.shared.chapter(of: lesson.id)?.title.localizedDisplay ?? String(localized: "Tajweed")).localizedUppercase,
                systemImage: "graduationcap.fill",
                headline: lesson.titleEn.localizedDisplay,
                arabic: lesson.titleAr.isEmpty ? nil : lesson.titleAr,
                source: lesson.translit.isEmpty ? nil : lesson.translit,
                message: lesson.summary.localizedDisplay
            ) {
                if done || lesson.minutes > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if done {
                            Label("Done", systemImage: "checkmark.circle.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(tint)
                        }

                        Spacer(minLength: 8)

                        if lesson.minutes > 0 {
                            Text("\(lesson.minutes) min")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .transformEnvironment(\.appearance) { $0.accent = tint }
            .articleAnchor(TajweedLesson.anchor("hero"))
            .articleCardRow()
        }
    }

    // MARK: The rule

    @ViewBuilder
    private var ruleSection: some View {
        if let card = lesson.ruleCard {
            Section(header: TajweedLessonHeader(systemImage: "arrow.triangle.branch", title: String(localized: "The Rule"),
                                                subtitle: String(localized: "What sets it off, what you do, how long you hold it."),
                                                accent: accent)
                            .articleAnchor(TajweedLesson.anchor("rule"))) {
                VStack(alignment: .leading, spacing: 13) {
                    if !card.countEn.isEmpty {
                        Text(card.countEn.localizedDisplay)
                            .font(.caption.weight(.heavy))
                            .foregroundColor(accent)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(ChipShape(.caption).fill(accent.opacity(0.13)))
                    }
                    if !card.trigger.isEmpty { ruleLine(String(localized: "When"), card.trigger.localizedDisplay, systemImage: "arrow.triangle.branch") }
                    if !card.action.isEmpty { ruleLine(String(localized: "Do"), card.action.localizedDisplay, systemImage: "ear") }
                    if !card.hold.isEmpty { ruleLine(String(localized: "Hold"), card.hold.localizedDisplay, systemImage: "timer") }
                    if !card.mnemonicArabic.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            TajweedCapsLabel(String(localized: "Memorize it with"))
                            Text(card.mnemonicArabic)
                                .font(arabicFont)
                                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                .foregroundColor(accent)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                // On the right, as Arabic sits, in either interface.
                                .environment(\.layoutDirection, .leftToRight)
                            if !card.mnemonicGloss.isEmpty {
                                QuotedArabicText(card.mnemonicGloss.localizedDisplay, .caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                    }
                }
                .padding(.vertical, 6)

                if !card.fragments.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(card.fragments) { fragment in
                            HStack(alignment: .center, spacing: 12) {
                                if !fragment.caption.isEmpty {
                                    QuotedArabicText(fragment.caption.localizedDisplay, .caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                // A Quran fragment shows the ayah's words from the app's own text.
                                Text(fragment.arabic(in: quranData))
                                    .font(Font.arabic(appearance.quranDisplayFace, size: 22))
                                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                    .foregroundColor(accent)
                                    .multilineTextAlignment(.trailing)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func ruleLine(_ label: String, _ text: String, systemImage: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundColor(accent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(accent.opacity(0.12)))
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                TajweedCapsLabel(label)
                Text(text)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: The word itself

    @ViewBuilder
    private var definitionSection: some View {
        if let definition = lesson.definition {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    TajweedCapsLabel(String(localized: "The word itself"))
                    Text(definition.termAr)
                        .font(Font.arabic(appearance.quranDisplayFace, size: 32))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(accent)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .leftToRight)
                        // The mushaf faces' tall line box left the term floating under a band of air.
                        .padding(.vertical, appearance.quranUsesCustomArabicFace ? -10 : 0)
                    if !definition.literal.isEmpty {
                        labeled(String(localized: "Literally"), definition.literal.localizedDisplay)
                        Divider()
                    }
                    if !definition.technical.isEmpty {
                        labeled(String(localized: "In tajweed"), definition.technical.localizedDisplay)
                    }
                }
                .padding(.vertical, 6)
                .articleAnchor(TajweedLesson.anchor("definition"))
            }
        }
    }

    private func labeled(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            TajweedCapsLabel(label)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: The lesson's drawing

    @ViewBuilder
    private var pictureSection: some View {
        let pictures = TajweedLessonPicture.byLesson[lesson.id] ?? []
        if !pictures.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "eye", title: String(localized: "How It Looks"), accent: accent)) {
                ForEach(pictures.indices, id: \.self) { index in
                    TajweedLessonPictureView(picture: pictures[index])
                }
                // Previous and Next swap the lesson in place: its drawing starts afresh.
                .id(lesson.id)
            }
        }
    }

    // MARK: How it looks (the Foundations diagrams)

    @ViewBuilder
    private var imagesSection: some View {
        if !lesson.images.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "square.stack.3d.up", title: String(localized: "How It Looks"),
                                                subtitle: String(localized: "Tap a diagram to see it full screen."), accent: accent)
                            .articleAnchor(TajweedLesson.anchor("images"))) {
                ForEach(lesson.images) { image in
                    VStack(alignment: .leading, spacing: 8) {
                        Image(image.name)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .focusableImage(image.name, title: (image.caption.isEmpty ? lesson.titleEn : image.caption).localizedDisplay)
                        if !image.caption.isEmpty {
                            QuotedArabicText(image.caption.localizedDisplay, .caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: The letters

    @ViewBuilder
    private var lettersSection: some View {
        if !lesson.letterSets.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "character.book.closed.ar",
                                                title: lesson.letterSets.allSatisfy(\.isWords) ? String(localized: "The Words") : String(localized: "The Letters"),
                                                subtitle: lesson.letterSets.contains(where: { !$0.isWords })
                                                    ? String(localized: "Tap a letter to open its page.") : nil,
                                                accent: accent)
                            .articleAnchor(TajweedLesson.anchor("letters"))) {
                ForEach(lesson.letterSets) { set in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            QuotedArabicText(set.label.localizedDisplay, .subheadline, weight: .bold)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            CountPill(count: set.letters.count, inRow: true)
                        }
                        if !set.note.isEmpty {
                            TajweedNoteText(text: set.note)
                        }
                        TajweedLetterTiles(set: set, accent: accent) { door = .letter($0) }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: Explanation

    private var explanationSection: some View {
        Section(header: TajweedLessonHeader(systemImage: "book", title: String(localized: "Explanation"), accent: accent)
                        .articleAnchor(TajweedLesson.anchor("explanation"))) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(lesson.body.enumerated()), id: \.offset) { _, paragraph in
                    // Arabic quoted in the explanation is set in the Arabic face on even lines, the way the
                    // Foundations pages are (`ArabicInline`), so a word in Uthmani no longer stretches its line.
                    SelectableAttributedProse(attributed: AttributedString(paragraph.localizedDisplay),
                                              lineSpacing: 2, arabicInline: true)
                }
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: In words (the Foundations word lists)

    @ViewBuilder
    private var wordsSection: some View {
        if !lesson.words.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "character.textbox.ar", title: String(localized: "In Words"),
                                                subtitle: String(localized: "Read each one aloud, then check it against its reading."),
                                                accent: accent)
                            .articleAnchor(TajweedLesson.anchor("words"))) {
                ForEach(lesson.words) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        TajweedCapsLabel(group.label.localizedDisplay)
                        if !group.note.isEmpty {
                            QuotedArabicText(group.note.localizedDisplay, .caption)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { index, word in
                            if index > 0 { Divider() }
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(marked: word.translit)
                                        .font(.subheadline)
                                        .leftToRightContent()
                                        .fixedSize(horizontal: false, vertical: true)
                                    if !word.note.isEmpty {
                                        QuotedArabicText(word.note.localizedDisplay, .caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 12)
                                Text(word.arabic(in: quranData))
                                    .font(Font.arabic(appearance.quranDisplayFace, size: 23))
                                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                    .multilineTextAlignment(.trailing)
                                    .environment(\.layoutDirection, .leftToRight)
                                    .layoutPriority(1)
                                    // The mushaf faces carry a very tall line box; trim it so a list of
                                    // words reads as a list rather than a column of islands.
                                    .padding(.vertical, appearance.quranUsesCustomArabicFace ? -5 : 0)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: Worth remembering

    @ViewBuilder
    private var keyPointsSection: some View {
        if !lesson.keyPoints.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    TajweedCapsLabel(String(localized: "Worth remembering"))
                    ForEach(Array(lesson.keyPoints.enumerated()), id: \.offset) { _, point in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 6))
                                .foregroundColor(accent)
                            QuotedArabicText(point.localizedDisplay, .subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.vertical, 6)
                .articleAnchor(TajweedLesson.anchor("keypoints"))
            }
        }
    }

    // MARK: Table

    @ViewBuilder
    private var tableSection: some View {
        if let table = lesson.table {
            Section {
                TajweedLessonTableView(table: table, accent: accent)
                    .padding(.vertical, 4)
                    .articleAnchor(TajweedLesson.anchor("table"))
            }
        }
    }

    // MARK: Extras

    @ViewBuilder
    private var extrasSection: some View {
        if lesson.extras.contains(.waqfSigns) {
            Section(header: TajweedLessonHeader(systemImage: "hand.raised", title: String(localized: "Stop Signs"),
                                                subtitle: String(localized: "What each sign above the line asks of you."), accent: accent)
                            .articleAnchor(TajweedLesson.anchor("extras")),
                    footer: Text("These signs guide the meaning, not your breathing.")) {
                // A lesson already: no door out to the waqf article under its tiles.
                QuranSignsSectionContent(accentColor: accent, includeLearnMoreLink: false)
            }
        }
    }

    // MARK: Common mistakes

    @ViewBuilder
    private var mistakesSection: some View {
        if !lesson.mistakes.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "exclamationmark.circle", title: String(localized: "Common Mistakes"), accent: accent)
                            .articleAnchor(TajweedLesson.anchor("mistakes"))) {
                ForEach(lesson.mistakes) { mistake in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            TajweedPill(text: String(localized: "Instead of"), color: .red, systemImage: "xmark")
                            QuotedArabicText(mistake.wrong.localizedDisplay, .subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            TajweedPill(text: String(localized: "Do this"), color: .green, systemImage: "checkmark")
                            QuotedArabicText(mistake.right.localizedDisplay, .subheadline, weight: .semibold)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !mistake.why.isEmpty {
                            QuotedArabicText(mistake.why.localizedDisplay, .caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    // MARK: Practice patterns

    @ViewBuilder
    private var drillsSection: some View {
        if !lesson.drills.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "checklist", title: String(localized: "Practice Patterns"),
                                                subtitle: String(localized: "Build the movement before you meet it inside an ayah."),
                                                accent: accent)
                            .articleAnchor(TajweedLesson.anchor("drills"))) {
                ForEach(Array(lesson.drills.enumerated()), id: \.element.id) { index, drill in
                    VStack(alignment: .leading, spacing: 10) {
                        if !drill.caption.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                TajweedNumberBadge(number: index + 1, accent: accent)
                                QuotedArabicText(drill.caption.localizedDisplay, .caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        // A Quran drill shows the ayah's words from the app's own text (empty until the
                        // Quran loads, like the example rows).
                        let arabic = drill.arabic(in: quranData)
                        VStack(spacing: 4) {
                            if !arabic.isEmpty {
                                Text(arabic)
                                    .font(Font.arabic(appearance.quranDisplayFace, size: 26))
                                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                    .multilineTextAlignment(.center)
                            }
                            if !drill.translit.isEmpty {
                                Text(marked: drill.translit)
                                    .font(.caption)
                                    .leftToRightContent()
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: In the mushaf

    @ViewBuilder
    private var examplesSection: some View {
        if !lesson.examples.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "headphones", title: String(localized: "In the MuSHaf"),
                                                subtitle: String(localized: "Real ayahs, recited by your reciter. Tap play and listen for the words in the box."),
                                                accent: accent)
                            .articleAnchor(TajweedLesson.anchor("examples"))) {
                if let count = lesson.ruleCode.flatMap({ TajweedRuleTimes.byRule[$0] }) {
                    Label("This rule comes \(count.times.formatted()) times in the Quran, in \(count.ayahs.formatted()) āyahs.", systemImage: "text.magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                // An example whose ayah is not loaded has no card, and is left out HERE (the card
                // draws nothing without it): a row that may be nothing is one the List has to build
                // to count (see `OneRow`).
                ForEach(lesson.examples.filter { TajweedExampleCard.hasAyah($0) }) { example in
                    OneRow { TajweedExampleCard(example: example, accent: accent) }
                }
            }
        }
    }

    // MARK: Watch

    @ViewBuilder
    private var videosSection: some View {
        if !lesson.videos.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "play.rectangle", title: String(localized: "Watch"), accent: accent)
                            .articleAnchor(TajweedLesson.anchor("videos"))) {
                ForEach(lesson.videos) { video in
                    // The kit's row (ArticleDesign.swift): the same look as the Foundations pages, and
                    // a hold copies the link.
                    // In `OneRow`: the link's body is an `if let` on its address (always there, it
                    // comes from a URL), which as a bare row is a branch.
                    OneRow {
                        ArticleVideoLink(title: video.title, url: video.url.absoluteString, channel: video.channel, translated: true)
                    }
                }
            }
        }
    }

    // MARK: Check yourself

    @ViewBuilder
    private var quizSection: some View {
        let chapterTest = chapterTest
        if !lesson.quiz.isEmpty || chapterTest != nil {
            Section(header: TajweedLessonHeader(systemImage: "target", title: String(localized: "Check Yourself"),
                                                subtitle: lesson.quiz.isEmpty ? nil : String(localized: "Answer from the lesson, not from a guess."), accent: accent)) {
                if !lesson.quiz.isEmpty {
                    TajweedQuizCards(questions: lesson.quiz, accent: accent)
                        // A new lesson starts with a clean sheet.
                        .id(lesson.id)
                }

                // The chapter's scored test (TajweedTestViews.swift): ten questions built from every
                // lesson of the chapter, this one among them.
                if let chapterTest {
                    NavigationLink(destination: LazyDestination { TajweedTestTierView(tier: chapterTest.tier, tiers: chapterTest.tiers) }) {
                        SettingsRowLabel(
                            title: String(localized: "Test This Chapter"),
                            systemImage: "checkmark.seal.fill",
                            subtitle: chapterTest.tier.lessons.count == 1 ? String(localized: "A scored test on \(chapterTest.tier.title)")
                                : String(localized: "A scored test on \(chapterTest.tier.title): \(chapterTest.tier.lessons.count) lessons"),
                            tint: accent,
                            subtitleLineLimit: 2
                        )
                    }
                }
            }
        }
    }

    /// The chapter this lesson sits in, as a tier of the Tajweed Test, once the course is parsed (it is,
    /// by the time a lesson is on screen).
    private var chapterTest: (tier: TajweedTestTier, tiers: [TajweedTestTier])? {
        guard let course = TajweedLessonsStore.shared.courseIfLoaded,
              let chapter = TajweedLessonsStore.shared.chapter(of: lesson.id) else { return nil }
        let tiers = TajweedTestLadder.tiers(in: course)
        guard let tier = tiers.first(where: { $0.id == chapter.id }) else { return nil }
        return (tier, tiers)
    }

    // MARK: On the alphabet

    @ViewBuilder
    private var familiesSection: some View {
        let families = lesson.families
        if !families.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: HeaderSymbol.arabicLetters, title: String(localized: "On the Alphabet"), accent: accent),
                    footer: Text("Each family opens its letters, the phrase that gathers them, and every letter's own page.")) {
                ForEach(families) { family in
                    LetterFamilyLink(family: family) {
                        LetterTraitRow(
                            systemImage: family.systemImage,
                            tint: family.legendColor,
                            title: family.title,
                            arabic: family.arabic,
                            caption: family.summary,
                            letters: family.letters
                        )
                    }
                }
            }
        }
    }

    // MARK: Read next

    @ViewBuilder
    private var readNextSection: some View {
        let related = lesson.related.compactMap { TajweedLessonsStore.shared.lesson(id: $0) }
        if !related.isEmpty || !lesson.doors.isEmpty {
            Section(header: TajweedLessonHeader(systemImage: "arrow.turn.down.right", title: String(localized: "Read Next"), accent: accent)) {
                ForEach(related) { other in
                    Button {
                        step(to: other)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(other.titleEn.localizedDisplay)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(TajweedLessonsStore.shared.chapter(of: other.id)?.title.localizedDisplay ?? "")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            if progress.isDone(other.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundColor(accent)
                            }
                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                ForEach(lesson.doors) { door in
                    TajweedDoorRow(door: door, showLegend: $showLegend)
                }
            }
        }
    }

    // MARK: Previous, next, done

    private var stepSection: some View {
        let neighbors = TajweedLessonsStore.shared.neighbors(of: lesson.id)
        return Section {
            HStack(spacing: 10) {
                neighborButton(neighbors.previous, label: String(localized: "Previous"), systemImage: "chevron.backward", leading: true)
                neighborButton(neighbors.next, label: String(localized: "Next"), systemImage: "chevron.forward", leading: false)
            }
            // The two buttons one height, whichever title runs to two lines.
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)

            Button {
                Settings.shared.hapticFeedback()
                progress.toggle(lesson.id)
                // A lesson marked done is a small win for the review prompt (AppReview.swift), and
                // with the lesson over, a moment it may ask at.
                if progress.isDone(lesson.id) { AppReviewManager.shared.celebrate(.small) }
            } label: {
                HStack {
                    Spacer()
                    Label(progress.isDone(lesson.id) ? String(localized: "Marked as Done") : String(localized: "Mark as Done"),
                          systemImage: progress.isDone(lesson.id) ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
            }
            .foregroundColor(accent)
        }
    }

    private func neighborButton(_ other: TajweedLesson?, label: String, systemImage: String, leading: Bool) -> some View {
        Button {
            step(to: other)
        } label: {
            VStack(alignment: leading ? .leading : .trailing, spacing: 3) {
                HStack(spacing: 4) {
                    if leading { Image(systemName: systemImage) }
                    Text(label.localizedUppercase)
                        .tracking(AppLanguage.letterSpacing(0.6))
                    if !leading { Image(systemName: systemImage) }
                }
                .font(.caption2.weight(.heavy))
                .foregroundStyle(.secondary)

                Text(other?.titleEn.localizedDisplay ?? " ")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(leading ? .leading : .trailing)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity, alignment: leading ? .leading : .trailing)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(other == nil)
        .opacity(other == nil ? 0.4 : 1)
    }
}

// MARK: - Pieces

/// A section's heading in the lesson: an icon in the lesson's colour, the title, and a line under it.
/// A lesson's stage header: the study kit's `StudyStageHeader` (the Reading Test and the Tajweed
/// Test draw theirs with it) in the lesson's own colour. One header for every learning page, so a
/// lesson and the test that follows it read as one course (2026-10-26).
struct TajweedLessonHeader: View {
    let systemImage: String
    let title: String
    var subtitle: String? = nil
    let accent: Color

    var body: some View {
        StudyStageHeader(systemImage: systemImage, title: title, blurb: subtitle, tint: accent)
    }
}

/// The small tracked capitals the cards label their parts with ("WHEN", "LITERALLY").
struct TajweedCapsLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.localizedUppercase)
            .font(.caption2.weight(.heavy))
            .tracking(AppLanguage.letterSpacing(0.8))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// "INSTEAD OF" / "DO THIS".
private struct TajweedPill: View {
    let text: String
    let color: Color
    /// A mark before the words: the cross of the mistake, the check of the fix.
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 8.5, weight: .black))
                    .accessibilityHidden(true)
            }
            Text(text.localizedUppercase)
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(AppLanguage.letterSpacing(0.5))
        }
        .foregroundColor(color)
        .fixedSize()
        .frame(minWidth: 70)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.14)))
    }
}

private struct TajweedNumberBadge: View {
    let number: Int
    let accent: Color

    var body: some View {
        Text("\(number)")
            .font(.caption2.weight(.heavy))
            .monospacedDigit()
            .foregroundColor(accent)
            .frame(width: 20, height: 20)
            .background(Circle().fill(accent.opacity(0.13)))
    }
}

/// A letter set's note: Arabic ones (a mnemonic like خُصَّ ضَغۡطٍ قِظۡ) in the Quran face, English ones
/// as a caption.
private struct TajweedNoteText: View {
    @Environment(\.appearance) private var appearance
    let text: String

    private var isArabicOnly: Bool {
        text.containsArabicScript && !text.contains(where: { $0.isASCII && $0.isLetter })
    }

    var body: some View {
        if isArabicOnly {
            Text(text)
                .font(Font.arabic(appearance.quranDisplayFace, size: 20))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .leftToRight)
        } else {
            QuotedArabicText(text.localizedDisplay, .caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A letter set's tiles. Letters of the alphabet are the alphabet's own tiles, each opening its letter's
/// page (the Foundations pages' rule: Abu, 2026-09-20); marks and whole words are plain tiles.
private struct TajweedLetterTiles: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreenInstances) private var openInstances

    let set: TajweedLessonLetterSet
    let accent: Color
    let onOpen: (LetterData) -> Void

    var body: some View {
        if set.isWords {
            FlowLayoutView(spacing: 7) {
                ForEach(Array(set.letters.enumerated()), id: \.offset) { _, word in
                    Text(word)
                        .font(Font.arabic(appearance.quranDisplayFace, size: 18))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(set.emphasis ? accent : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(accent.opacity(set.emphasis ? 0.12 : 0.06)))
                }
            }
            .padding(.vertical, 2)
        } else {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on.
            SummaryTileGrid(adaptiveMinimum: 58, spacing: 8) {
                ForEach(Array(set.letters.enumerated()), id: \.offset) { _, glyph in
                    if let letter = LetterTraits.letterData(for: glyph) {
                        let open = openInstances.contains(OpenScreenInstance(screen: .arabicLetter, id: glyph))
                        Button {
                            guard !open else { return }
                            Settings.shared.hapticFeedback()
                            onOpen(letter)
                        } label: {
                            LetterGlyphTile(letter: letter, isDimmed: open, tint: set.emphasis ? accent : nil)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(open ? String(localized: "You are already on this letter's page") : String(localized: "Opens the letter"))
                    } else {
                        // A mark (a sukoon, a tanween shape) or a sign: drawn on a tatweel so a lone
                        // combining mark has a stroke to sit on.
                        Text(Self.displayable(glyph))
                            .font(Font.arabic(appearance.quranDisplayFace, size: 26))
                            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                            .foregroundColor(set.emphasis ? accent : .primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            // As tall as the letter tiles it shares its row with.
                            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(accent.opacity(set.emphasis ? 0.12 : 0.06)))
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    /// A mark on its own leans on a tatweel.
    static func displayable(_ glyph: String) -> String {
        guard let first = glyph.unicodeScalars.first,
              first.properties.generalCategory == .nonspacingMark else { return glyph }
        return "\u{0640}" + glyph
    }
}

/// A comparison table: title, column heads, rows; the first column in the lesson's colour.
private struct TajweedLessonTableView: View {
    @Environment(\.appearance) private var appearance
    let table: TajweedLessonTable
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuotedArabicText(table.title.isEmpty ? String(localized: "At a glance") : table.title.localizedDisplay, .subheadline, weight: .heavy)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)

            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(table.columns.enumerated()), id: \.offset) { _, column in
                    Text(column.localizedDisplay.localizedUppercase)
                        .font(.system(size: 9.5, weight: .heavy))
                        .tracking(AppLanguage.letterSpacing(0.6))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, 8)

            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                Divider()
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(row.enumerated()), id: \.offset) { index, cell in
                        cellView(cell, first: index == 0)
                    }
                }
                .padding(.vertical, 9)
            }
        }
    }

    @ViewBuilder
    private func cellView(_ cell: String, first: Bool) -> some View {
        let arabicOnly = cell.containsArabicScript && !cell.contains(where: { $0.isASCII && $0.isLetter })
        if arabicOnly {
            Text(TajweedLetterTiles.displayable(cell))
                .font(Font.arabic(appearance.quranDisplayFace, size: 19))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(first ? accent : .primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            QuotedArabicText(cell.localizedDisplay, .caption, weight: first ? .bold : nil)
                .foregroundColor(first ? accent : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One of the app's screens a lesson points to ("What are the 10 Qiraat?").
struct TajweedDoorRow: View {
    @Environment(\.appearance) private var appearance
    let door: TajweedLessonDoor
    @Binding var showLegend: Bool

    private var label: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: door.systemImage, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(door.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(door.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    var body: some View {
        // One view by its type: a List row wherever it is used (see `OneRow`).
        OneRow {
            switch door {
            case .tajweedLegend:
                Button {
                    Settings.shared.hapticFeedback()
                    showLegend = true
                } label: {
                    HStack {
                        label
                        Spacer(minLength: 8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            case .tajweedArticle:
                // The article links back to the Tajweed Course: the pair is a corridor.
                OpenScreenLink(screen: .tajweedArticle) {
                    TajweedView()
                } label: {
                    label
                }
            case .quranArticle:
                NavigationLink(destination: LazyDestination { QuranPillarView() }) { label }
            case .ahrufArticle:
                NavigationLink(destination: LazyDestination { AhrufView() }) { label }
            case .qiraatArticle:
                NavigationLink(destination: LazyDestination { QiraatView() }) { label }
            case .letterFamilies:
                OpenScreenLink(screen: .letterFamilies) {
                    LetterFamiliesView()
                } label: {
                    label
                }
            case .soundAlikes:
                NavigationLink(destination: LazyDestination { SoundAlikeLettersView() }) { label }
            case .makharijShelf:
                GuardedScreenLink(screen: .letterFamilies, id: "makhraj") {
                    LetterFamiliesView(title: String(localized: "Makhaarij"), axes: [.makhraj, .exit])
                        .openScreen(.letterFamilies, id: "makhraj")
                } label: {
                    label
                }
            case .sifaatShelf:
                GuardedScreenLink(screen: .letterFamilies, id: "sifaat") {
                    LetterFamiliesView(title: String(localized: "Sifaat"), axes: LetterAxis.Shelf.qualities.axes)
                        .openScreen(.letterFamilies, id: "sifaat")
                } label: {
                    label
                }
            }
        }
    }
}

// MARK: - Examples

/// One example ayah: its reference and a play button, the words to listen at lifted out of it, the
/// ayah itself in the reader's tajweed colours, its translation, what to listen for, and a way into
/// the Quran at that ayah. Also the Arabic Alphabet's Special Rules pages' (`SpecialRuleView`).
struct TajweedExampleCard: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    /// The translation choice (Saheeh or Mustafa) is read in `translation(of:)`. Observed, so switching
    /// translations in Settings redraws an open lesson's examples: the card used to read `Settings.shared`
    /// with nothing to tell it the choice had changed (2026-10-28).
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let example: TajweedLessonExample
    let accent: Color

    private var isThisAyah: Bool {
        nowPlaying.currentSurahNumber == example.surahId && nowPlaying.currentAyahNumber == example.ayahNumber
    }

    private var isPlayingThis: Bool { isThisAyah && nowPlaying.isPlaying && !nowPlaying.isPaused }

    /// Whether `body` has an ayah to draw: its own condition, for the list that leaves the rest out.
    static func hasAyah(_ example: TajweedLessonExample) -> Bool {
        QuranData.shared.surah(example.surahId)?.ayahs.contains { $0.id == example.ayahNumber } ?? false
    }

    var body: some View {
        if let surah = quranData.surah(example.surahId),
           let ayah = surah.ayahs.first(where: { $0.id == example.ayahNumber }) {
            let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
            let word = example.words(in: text)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundColor(isPlayingThis ? accent : .secondary)
                            TajweedCapsLabel(String(localized: "Example"))
                        }
                        .font(.caption2)
                        Text("\(surah.displayName) \u{00B7} \(example.surahId):\(example.ayahNumber)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button {
                        togglePlayback()
                    } label: {
                        Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                            .font(.body.weight(.bold))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(accent))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isPlayingThis ? String(localized: "Pause example") : String(localized: "Play example"))
                }

                // The words the lesson points at, lifted out of the ayah by the pack's span, so a
                // learner can find them by eye before pressing play.
                if !word.isEmpty {
                    let readAs = readAs(text, lifted: word)
                    VStack(spacing: 8) {
                        // Underlined where the reading below spells it another way or leaves it out.
                        Text(readAs?.written ?? AttributedString(word))
                            .font(Font.arabic(appearance.quranDisplayFace, size: 26))
                            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                            .foregroundColor(accent)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        if let readAs {
                            // The same words the way the tongue says them, in the word card's Simple spelling, the
                            // letters it writes differently underlined (Abu, 2026-12-25: "Would be cool to use
                            // stuff from simple in Arabic and tajweed stuff"), in both lines (2026-12-29:
                            // "underline on both before and after").
                            VStack(spacing: 2) {
                                TajweedCapsLabel(String(localized: "Read as"))
                                Text(readAs.simple)
                                    .font(Font.arabic(WordSimplifier.simpleFaceName(for: appearance.quranDisplayFace), size: 22))
                                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.12)))
                }

                // The rule's colours are the whole point here, so the example paints its tajweed
                // regardless of the reader's own toggle: off the main thread, plain for a frame.
                TajweedExampleText(surah: example.surahId, ayah: example.ayahNumber, text: text,
                                   fontName: appearance.quranDisplayFace, size: CGFloat(appearance.fontArabicSize))

                if let translation = translation(of: ayah) {
                    Text(translation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentDirection(of: translation)
                }

                if !example.focus.isEmpty {
                    Divider()
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: "ear")
                            .font(.caption.weight(.bold))
                            .foregroundColor(accent)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(accent.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 3) {
                            TajweedCapsLabel(String(localized: "Listen for"))
                            QuotedArabicText(example.focus.localizedDisplay, .caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Divider()
                // The app's one "open this in its tab" (`OpenInTab`).
                OpenInTabButton(link: .ayah(surah: example.surahId, ayah: example.ayahNumber))
            }
            .padding(.vertical, 6)
        }
    }

    /// The lifted words as they are read, when that is not how they are written: a shaddah as two letters, a
    /// tanween as its noon, a merged letter as the one it merges into, by the word card's own Simple switches.
    /// Nil when the reading adds nothing to the spelling (a madd, a heavy letter), and for a sign the spelling
    /// cannot say (`WordSimplifier.phrase`).
    ///
    /// `written` is the lifted words themselves (`word`), underlined on their side of every difference: the
    /// letters the reading changes, and the ones it leaves out, which have nothing under them in the line below.
    private func readAs(_ ayahText: String, lifted word: String) -> (written: AttributedString, simple: AttributedString)? {
        guard let span = example.wordSpan else { return nil }
        let tokens = ayahText.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let startVowel = WaslSignStore.shared.hafsStartVowel(surah: example.surahId, ayah: example.ayahNumber,
                                                             wordIndex: span.lowerBound)
        guard let phrase = WordSimplifier.phrase(tokens, span: span, options: .chosen, startVowel: startVowel),
              phrase.differs else { return nil }
        func underlined(_ string: String, _ ranges: [NSRange]) -> AttributedString {
            var text = AttributedString(string)
            for range in ranges {
                guard let place = Range(range, in: text) else { continue }
                text[place].underlineStyle = Text.LineStyle(pattern: .solid, color: accent)
            }
            return text
        }
        return (underlined(word, Self.places(of: phrase.writtenChanged, in: phrase.written, on: word)),
                underlined(phrase.text, phrase.changed))
    }

    /// `ranges` of `written` (the lifted words with their pause signs gone, and what a stop drops) as ranges of
    /// `word`, the same words whole. Empty when `written` is not `word` with characters left out.
    private static func places(of ranges: [NSRange], in written: String, on word: String) -> [NSRange] {
        let short = Array(written.utf16), whole = Array(word.utf16)
        var place = [Int](repeating: 0, count: short.count)
        var next = 0
        for (index, unit) in whole.enumerated() where next < short.count && unit == short[next] {
            place[next] = index
            next += 1
        }
        guard next == short.count else { return [] }
        return ranges.compactMap { range in
            guard range.length > 0, range.location >= 0, NSMaxRange(range) <= short.count else { return nil }
            let start = place[range.location], end = place[NSMaxRange(range) - 1] + 1
            return NSRange(location: start, length: end - start)
        }
    }

    private func togglePlayback() {
        Settings.shared.hapticFeedback()
        let player = QuranPlayer.shared
        if isPlayingThis {
            player.pause()
        } else if isThisAyah && nowPlaying.isPaused {
            player.resume()
        } else {
            player.playAyah(surahNumber: example.surahId, ayahNumber: example.ayahNumber)
        }
    }

    /// The reader's translation (Hafs text, whatever the reader shows).
    private func translation(of ayah: Ayah) -> String? {
        let text = Settings.shared.oneMeaning(of: ayah, surah: example.surahId).text
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// One example ayah, its tajweed painted on a detached task (the paint is pure and its caches are
/// `NSCache`s, the readers' `paintOffMain` rule): the row renders plain for a frame and coloured on the
/// next, instead of running the cluster analysis in its body on the main thread.
private struct TajweedExampleText: View {
    let surah: Int
    let ayah: Int
    let text: String
    let fontName: String
    let size: CGFloat

    /// The rule switches and custom colours publish here. Observed, and their signature is part of the
    /// paint's task id, so hiding a rule in the lesson's legend sheet repaints the examples instead of
    /// leaving them in the colours they had when the lesson opened.
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    @State private var styled: AttributedString?

    var body: some View {
        Group {
            if let styled {
                Text(styled)
            } else {
                Text(text)
            }
        }
        .font(.custom(fontName, size: size))
        .arabicFontDesign(custom: true)
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
        // The ayah's lines on the right, as the reader sets them, in either interface.
        .environment(\.layoutDirection, .leftToRight)
        .task(id: "\(surah):\(ayah)|\(Settings.shared.tajweedCategoryVisibilitySignature)") {
            let surah = surah, ayah = ayah, text = text
            let painted = await Task.detached(priority: .userInitiated) {
                TajweedStore.shared.attributedText(surah: surah, ayah: ayah, text: text)
            }.value
            // A paint the next toggle overtook must not land over the newer one.
            guard !Task.isCancelled else { return }
            styled = painted
        }
    }
}

// MARK: - Quiz

/// The lesson's self-check, every question at once (Tilawa's design): pick an answer and the right
/// one is shown either way, with the reason. Once every question is answered, the score and a way to
/// try again. Nothing is stored: the questions exist to tell you whether the lesson landed.
struct TajweedQuizCards: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var layoutDirection
    /// A question about a real ayah shows its words from the app's own text.
    @ObservedObject private var quranData = QuranData.shared

    let questions: [TajweedQuizQuestion]
    let accent: Color

    @State private var answers: [Int: Int] = [:]

    private var correct: Int {
        questions.indices.filter { answers[$0] == questions[$0].answer }.count
    }

    var body: some View {
        ForEach(Array(questions.enumerated()), id: \.offset) { index, question in
            questionCard(question, index: index)
        }
        if answers.count == questions.count {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(correct) of \(questions.count) right")
                    .font(.title3.weight(.heavy))
                    .foregroundColor(accent)
                Text(correct == questions.count ? String(localized: "Every one. On to the next lesson.")
                     : correct * 2 >= questions.count ? String(localized: "Most of it is there. Read the rule once more, then try again.")
                     : String(localized: "Worth another pass through the lesson before moving on."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(appearance.reduceAnimations ? nil : .easeInOut) { answers = [:] }
                } label: {
                    Label("Try Again", systemImage: "arrow.counterclockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(accent)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }

    private func questionCard(_ question: TajweedQuizQuestion, index: Int) -> some View {
        let chosen = answers[index]
        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 10) {
                TajweedNumberBadge(number: index + 1, accent: accent)
                QuotedArabicText(question.prompt.localizedDisplay, .subheadline, weight: .bold)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let arabic = question.arabic(in: quranData)
            if !arabic.isEmpty {
                Text(arabic)
                    .font(Font.arabic(appearance.quranDisplayFace, size: 25))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
            }
            VStack(spacing: 7) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { choiceIndex, choice in
                    choiceButton(choice, index: choiceIndex, question: question, questionIndex: index, chosen: chosen)
                }
            }
            .opensBelow(chosen, spacing: 11) { chosen in
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: chosen == question.answer ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .accessibilityHidden(true)
                        Text(chosen == question.answer ? String(localized: "CORRECT") : String(localized: "NOT QUITE"))
                            .tracking(AppLanguage.letterSpacing(0.7))
                    }
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(chosen == question.answer ? .green : .red)
                    QuotedArabicText(question.explain.localizedDisplay, .caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func choiceButton(_ choice: String, index: Int, question: TajweedQuizQuestion, questionIndex: Int, chosen: Int?) -> some View {
        let answered = chosen != nil
        let isAnswer = index == question.answer
        let wrongPick = answered && chosen == index && !isAnswer
        let reveal = answered && isAnswer
        let tint: Color? = reveal ? .green : (wrongPick ? .red : nil)
        // A choice that is Arabic ("Which of these has a moon lam?") is read in the mushaf face, from
        // the right, at the size the lesson's other Arabic is.
        let isArabic = choice.containsArabicScript && !choice.contains(where: { $0.isASCII && $0.isLetter })
        return Button {
            guard answers[questionIndex] == nil else { return }
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { answers[questionIndex] = index }
        } label: {
            HStack(spacing: 10) {
                if isArabic {
                    // On the right, as Arabic sits: that is the leading side in a right-to-left interface.
                    let rightToLeft = layoutDirection == .rightToLeft
                    if !rightToLeft { Spacer(minLength: 0) }
                    Text(choice)
                        .font(Font.arabic(appearance.quranDisplayFace, size: 23))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(tint ?? .primary)
                        .multilineTextAlignment(rightToLeft ? .leading : .trailing)
                        .padding(.vertical, appearance.quranUsesCustomArabicFace ? -5 : 0)
                    if rightToLeft { Spacer(minLength: 0) }
                } else {
                    QuotedArabicText(choice.localizedDisplay, .subheadline, weight: tint == nil ? .regular : .bold)
                        .foregroundColor(tint ?? .primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                if reveal {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.green)
                } else if wrongPick {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.red)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill((tint ?? accent).opacity(tint == nil ? 0.07 : 0.14)))
            .opacity(answered && !reveal && !wrongPick ? 0.55 : 1)
            // The pop and the shake; no corner badge, the row already ends in its check or cross.
            .studyAnswerFeedback(StudyChoiceState(answered: answered, isAnswer: isAnswer, picked: chosen == index), badge: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(answered)
        .accessibilityHint(answered ? (isAnswer ? String(localized: "The correct answer") : "") : String(localized: "Choose this answer"))
    }
}
// MARK: - The lesson as its search bar reads it

extension TajweedLesson {
    /// The anchor a card of the lesson page carries (`articleAnchor`), for its search to land on.
    static func anchor(_ card: String) -> String { "lesson-\(card)" }

    /// The lesson as its search bar reads it: card by card in the page's order, each under the
    /// heading the page gives it and in the language the page shows it, landing on the card.
    func searchPage(quranData: QuranData) -> IslamArticle {
        typealias Passage = IslamArticle.PagePassage
        func lines(_ parts: [String]) -> String {
            parts.filter { !$0.isEmpty }.map(\.localizedDisplay).joined(separator: "\n")
        }
        var passages: [Passage] = [
            Passage(heading: "", anchor: Self.anchor("hero"), text: [titleEn.localizedDisplay, translit, summary.localizedDisplay]
                .filter { !$0.isEmpty }.joined(separator: "\n")),
        ]
        passages.append(Passage(heading: String(localized: "Watch"), anchor: Self.anchor("videos"),
                                text: videos.map { [$0.title, $0.channel].filter { !$0.isEmpty }.joined(separator: ", ") }.joined(separator: "\n")))
        if let ruleCard {
            passages.append(Passage(heading: String(localized: "The Rule"), anchor: Self.anchor("rule"),
                                    text: lines([ruleCard.countEn, ruleCard.trigger, ruleCard.action, ruleCard.hold, ruleCard.mnemonicGloss]
                                                + ruleCard.fragments.map(\.caption))))
        }
        if let definition {
            passages.append(Passage(heading: String(localized: "The word itself"), anchor: Self.anchor("definition"),
                                    text: lines([definition.literal, definition.technical])))
        }
        passages.append(Passage(heading: String(localized: "How It Looks"), anchor: Self.anchor("images"),
                                text: lines(images.map(\.caption))))
        passages.append(Passage(heading: letterSets.allSatisfy(\.isWords) ? String(localized: "The Words") : String(localized: "The Letters"),
                                anchor: Self.anchor("letters"), text: lines(letterSets.flatMap { [$0.label, $0.note] })))
        passages.append(Passage(heading: String(localized: "Explanation"), anchor: Self.anchor("explanation"), text: lines(body)))
        passages.append(Passage(heading: String(localized: "In Words"), anchor: Self.anchor("words"),
                                text: words.map { group in
                                    ([group.label.localizedDisplay, group.note.localizedDisplay]
                                     + group.items.map { [$0.translit, $0.note.localizedDisplay].filter { !$0.isEmpty }.joined(separator: ", ") })
                                        .filter { !$0.isEmpty }.joined(separator: "\n")
                                }.joined(separator: "\n")))
        passages.append(Passage(heading: String(localized: "Worth remembering"), anchor: Self.anchor("keypoints"), text: lines(keyPoints)))
        if let table {
            passages.append(Passage(heading: table.title.isEmpty ? String(localized: "At a glance") : table.title.localizedDisplay,
                                    anchor: Self.anchor("table"),
                                    text: ([table.columns.map(\.localizedDisplay).joined(separator: ", ")]
                                           + table.rows.map { $0.map(\.localizedDisplay).joined(separator: ", ") }).joined(separator: "\n")))
        }
        passages.append(Passage(heading: String(localized: "Common Mistakes"), anchor: Self.anchor("mistakes"),
                                text: lines(mistakes.flatMap { [$0.wrong, $0.right, $0.why] })))
        passages.append(Passage(heading: String(localized: "Practice Patterns"), anchor: Self.anchor("drills"),
                                text: drills.map { [$0.caption.localizedDisplay, $0.translit].filter { !$0.isEmpty }.joined(separator: ", ") }
                                    .joined(separator: "\n")))
        passages.append(Passage(heading: String(localized: "In the MuSHaf"), anchor: Self.anchor("examples"),
                                text: examples.map { example in
                                    let name = quranData.surah(example.surahId)?.nameTransliteration ?? ""
                                    return ["\(name) \(example.surahId):\(example.ayahNumber)", example.focus.localizedDisplay]
                                        .filter { !$0.isEmpty }.joined(separator: ", ")
                                }.joined(separator: "\n")))
        return .searchable(id: IslamArticle.lessonPrefix + id, title: titleEn.localizedDisplay, passages: passages)
    }
}

// MARK: - The lesson as the AI reads it

extension TajweedLesson {
    /// The lesson for Summarize with AI and Ask AI: its words card by card, in English (the
    /// language the on-device model reads), under the headings the page gives them.
    var aiArticle: IslamArticle {
        var passages: [(heading: String, text: String)] = [("", summary)]
        if let definition {
            passages.append(("Definition", [definition.literal.isEmpty ? nil : "Literally: \(definition.literal)",
                                            definition.technical.isEmpty ? nil : "In tajwīd: \(definition.technical)"]
                .compactMap { $0 }.joined(separator: "\n")))
        }
        if let ruleCard {
            passages.append(("The Rule", [ruleCard.trigger.isEmpty ? nil : "When: \(ruleCard.trigger)",
                                          ruleCard.action.isEmpty ? nil : "What you do: \(ruleCard.action)",
                                          ruleCard.hold.isEmpty ? nil : "How long: \(ruleCard.hold)"]
                .compactMap { $0 }.joined(separator: "\n")))
        }
        passages.append(("Explanation", body.joined(separator: "\n")))
        passages.append(("What to Remember", keyPoints.map { "\u{2022} \($0)" }.joined(separator: "\n")))
        if let table, !table.rows.isEmpty {
            let rows = table.rows.map { row in
                zip(table.columns, row).map { "\($0): \($1)" }.joined(separator: "; ")
            }
            passages.append((table.title, rows.joined(separator: "\n")))
        }
        passages.append(("Common Mistakes", mistakes.map { mistake in
            ["Wrong: \(mistake.wrong)", "Right: \(mistake.right)", mistake.why.isEmpty ? nil : "Why: \(mistake.why)"]
                .compactMap { $0 }.joined(separator: ". ")
        }.joined(separator: "\n")))
        return .built(id: IslamArticle.lessonPrefix + id, title: titleEn, passages: passages)
    }
}

#endif
