#if os(iOS)
import SwiftUI

// Today, all of it in one place (2026-09-16): the Ayah, Hadith, Dua, Name of Allah and Word of the
// Day, and the Reminder of the Day on the days it is none of those, each with where it lives a tap
// away. Every daily card in the app carries a small door to this screen (`DailyHubDoorLabel`), and the
// Islam tab's TODAY section ends on one (`IslamTodaySection`), so a reader who likes one of them finds
// the rest without knowing which tab each hides in. The day turns over with every other daily feature
// (`DailyRollover`: Fajr by default), and the card at the top says when.
//
// Redrawn 2026-11-27 (Abu: "Make the today view prettier. Make it ayah Hadith dua name word"): the
// order is his; the day is a hero card like every resource's; each pick announces itself in its
// SECTION HEADER, the Islam tab's grammar (the card carried its own small heading before); the Name
// and the Word are set centered and large, the way the Word of the Day's own screen sets its word;
// and every door is a capsule under its card.

/// Where a Today card's capsule leads. One push destination on the List serves them all (a List row
/// may hold one link at most, and a capsule beside a shuffle or a play button is a second control).
enum DailyHubDoor {
    #if HAS_HADITH
    case hadith(HadithCatalogBook, Int)
    #endif
    case dua(DuaCollection)
    #if HAS_QURAN
    case word(WordOfDayEntry)
    case allWords
    #endif
    case reflections
}

struct DailyHubView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    #endif
    #if HAS_HADITH
    @ObservedObject private var hadithStore = HadithStore.shared
    #endif
    @ObservedObject private var names = NamesViewModel.shared
    @ObservedObject private var reflections = SavedReflectionsStore.shared
    /// The day's picks are worked out in the body: observed, so the page turns with the day while it is
    /// open (`IslamTodaySection` and the Quran tab already did) (2026-12-25).
    @ObservedObject private var day = DailyTurn.shared

    #if HAS_QURAN
    /// Opens an ayah in the reader; nil where there is no reader in the stack, in which case the hub
    /// lands on the Quran tab through `AppNavigation`.
    var onOpenAyah: ((Int, Int) -> Void)? = nil
    #endif

    /// The Fortress of the Muslim, parsed off the main thread on appear (the Dua screen's pattern).
    @State private var hisnLibrary: HisnDuasStore.Library? = HisnDuasStore.shared.libraryIfLoaded
    #if HAS_QURAN
    /// Whether the Word of the Day corpus is in memory (see `WordOfDayStore.isLoaded`).
    @State private var wordReady = WordOfDayStore.shared.isLoaded
    #endif
    /// The living line under today's Name, from the names' depth pack (parsed off-main once).
    @State private var nameLiving: String?
    /// The Reminder card's header door, pushed from this List (G2).
    @State private var reminderDoor: ReminderOfTheDayCard.HeaderDoor?
    /// A card capsule's door (`DailyHubDoor`).
    @State private var door: DailyHubDoor?
    #if HAS_QURAN
    /// The Ayah of the Day row's sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    #endif

    private var accent: Color { settings.accentColor.color }

    var body: some View {
        List {
            Group {
                heroSection
                #if HAS_QURAN
                ayahSection
                #endif
                #if HAS_HADITH
                hadithSection
                #endif
                duaSection
                nameSection
                #if HAS_QURAN
                wordSection
                #endif
                // Only on a Sunnah or dhikr day: on the other four the reminder IS one of the picks above.
                ReminderOfTheDaySection(showsHubDoor: false, hidesAppPicks: true, openDoor: $reminderDoor)
                reflectionsSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
        .compactListSectionSpacing()
        .reminderCardDestination($reminderDoor)
        .pushDestination(isPresented: Binding(
            get: { door != nil },
            set: { if !$0 { door = nil } }
        )) {
            doorDestination
        }
        #if HAS_QURAN
        .listedAyahSheets($rowSheet)
        #endif
        .islamPageBar()
        .navigationTitle("Today")
        .onDisappear { HisnDuaPlayer.shared.stop() }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if hisnLibrary == nil, HisnDuasStore.isBundled {
                hisnLibrary = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
            }
            #if HAS_QURAN
            if !wordReady, WordOfDayStore.isBundled {
                await WordOfDayStore.shared.waitUntilLoaded()
                wordReady = true
            }
            #endif
        }
        // By the name, not once: left open across Fajr, the page moved on to the new day's name and kept
        // yesterday's name's "living by it" paragraph under it (2026-12-25).
        .task(id: todaysName?.number) {
            guard let number = todaysName?.number else { return }
            let living = await Task.detached(priority: .utility) { NamesDetailsStore.shared.detail(number)?.living ?? "" }.value
            if !Task.isCancelled { nameLiving = living }
        }
    }

    /// Opens a capsule's door, unless one (or the Reminder card's) is already on its way: two pushes
    /// asked for in one frame leave the stack blank (`QuranView.anyDoorOpen`).
    private func open(_ target: DailyHubDoor) {
        settings.hapticFeedback()
        guard door == nil, reminderDoor == nil else { return }
        door = target
    }

    @ViewBuilder
    private var doorDestination: some View {
        switch door {
        #if HAS_HADITH
        case .hadith(let book, let id):
            HadithBookView(book: book, autoOpenHadithID: id)
        #endif
        case .dua(let collection):
            DuaCollectionView(collection: collection)
        #if HAS_QURAN
        case .word(let word):
            WordOfDayDetailView(word: word) { surahID, ayahID in openAyah(surahID, ayahID) }
        case .allWords:
            WordOfDayIndexView { surahID, ayahID in openAyah(surahID, ayahID) }
        #endif
        case .reflections:
            SavedReflectionsView()
        case .none:
            EmptyView()
        }
    }

    // MARK: The day

    /// The day as a hero card, the way every resource opens: the Gregorian date as the headline, the
    /// Hijri date under it, and when all of it turns over.
    private var heroSection: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "TODAY"),
            systemImage: NewerSymbol.named("sun.horizon.fill"),
            // The GREGORIAN date, said explicitly: a device on the Islamic calendar would otherwise print
            // a Hijri date here, above the Hijri line.
            headline: Date().formatted(Date.FormatStyle(date: .complete, time: .omitted, calendar: Calendar(identifier: .gregorian))),
            source: hijriLine,
            message: rolloverLine
        ) {
            // The day the picks belong to, filled to now: how long they stay, seen instead of read.
            DataStretchBar(start: .init(title: turnsAtFajr ? String(localized: "Fajr") : String(localized: "Midnight"),
                                        systemImage: turnsAtFajr ? "sunrise.fill" : "moon.stars.fill", date: lastRollover),
                           end: .init(title: turnsAtFajr ? String(localized: "New at Fajr") : String(localized: "New at Midnight"),
                                      systemImage: "arrow.triangle.2.circlepath", date: settings.nextDailyRollover()))
                .padding(.top, 4)
        }.scene(skyScene).folding(.message))
    }

    private var turnsAtFajr: Bool {
        #if HAS_ADHAN
        return settings.dailyRolloverAtFajr && settings.dailyFajr(for: settings.nextDailyRollover()) != nil
        #else
        return false
        #endif
    }

    /// When today's picks came in: the Fajr behind us, or midnight.
    private var lastRollover: Date {
        let calendar = Calendar.current, now = Date()
        #if HAS_ADHAN
        if turnsAtFajr {
            if let fajr = settings.dailyFajr(for: now), fajr <= now { return fajr }
            if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), let fajr = settings.dailyFajr(for: yesterday) { return fajr }
        }
        #endif
        return calendar.startOfDay(for: now)
    }

    /// The painting for the hour it is: first light, day, last light, night. By the sun where the reader is, by
    /// the clock where no place is known.
    private var skyScene: String {
        let now = Date(), hour = Calendar.current.component(.hour, from: now)
        #if HAS_ADHAN
        if let place = settings.currentLocation {
            let height = Celestial.sun(at: now, latitude: place.latitude, longitude: place.longitude).altitude
            if height < -6 { return "nightSky" }
            if height > 8 { return "meadow" }
            let later = Celestial.sun(at: now.addingTimeInterval(600), latitude: place.latitude, longitude: place.longitude).altitude
            return later > height ? "dawn" : "lastLight"
        }
        #endif
        switch hour {
        case 5 ..< 8: return "dawn"
        case 8 ..< 17: return "meadow"
        case 17 ..< 20: return "lastLight"
        default: return "nightSky"
        }
    }

    /// The Arabic Hijri date in an Arabic interface, the English one otherwise; nil without prayer times.
    private var hijriLine: String? {
        #if HAS_ADHAN
        return settings.hijriDate?.interfaceLine
        #else
        return nil
        #endif
    }

    /// "Turns over at Fajr, 5:46 AM" or "at midnight", from the same boundary every daily feature uses.
    private var rolloverLine: String {
        #if HAS_ADHAN
        let next = settings.nextDailyRollover()
        if settings.dailyRolloverAtFajr, settings.dailyFajr(for: next) != nil {
            return String(localized: "Everything here turns over at Fajr, \(settings.formatDate(next)).")
        }
        #endif
        return String(localized: "Everything here turns over at midnight.")
    }

    #if HAS_QURAN
    // MARK: Ayah

    @ViewBuilder
    private var ayahSection: some View {
        if let ref = settings.ayahOfTheDayReference(),
           let surah = quranData.surah(ref.surahID),
           let ayah = quranData.ayah(surah: ref.surahID, ayah: ref.ayahID) {
            Section(header: SectionHeaderLine(String(localized: "AYAH OF THE DAY"), icon: "sparkles") {
                shuffleButton(label: String(localized: "Shuffle the Ayah of the Day")) {
                    withAnimation(.easeInOut) { settings.shuffleAyahOfTheDay() }
                }
            }) {
                VStack(alignment: .leading, spacing: 12) {
                    // The reader's own row (`ListedAyahRow`): the ⋯ and the hold carry Share, Copy,
                    // Tafsir and the rest, as everywhere else an ayah is shown. A tap opens it.
                    ListedAyahRow(surah: surah, ayah: ayah, onOpen: { openAyah($0, $1) }, sheet: $rowSheet)

                    capsuleRow {
                        doorCapsule(OpenInTab.quranTitle, symbol: OpenInTab.quranSymbol) {
                            settings.hapticFeedback()
                            openAyah(surah.id, QiraahComparison.readerNumber(forHafs: ayah.id, surahID: surah.id))
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    // MARK: Word

    /// "l-mīzāna · first in al-An'am 6:152 · 9 times": where the WORD first appears, which can come before
    /// the form the card shows (`WordOfDayEntry.firstSurah`). Opens on an argument: a right-to-left mark in an
    /// Arabic interface (`interfaceParagraph`), or its parts swap.
    private func wordCaption(_ word: WordOfDayEntry, surah: Surah) -> some View {
        Text(String(localized: "\(word.transliteration) · first in \(surah.displayName) \(word.firstSurah):\(word.firstAyah) · \(word.count) times").interfaceParagraph)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var wordSection: some View {
        if wordReady, let word = WordOfDayStore.shared.entryIfLoaded(), let surah = quranData.surah(word.firstSurah) {
            Section(header: SectionIconHeader(String(localized: "WORD OF THE DAY"), icon: "character.book.closed.fill")) {
                VStack(spacing: 6) {
                    Text(settings.cleanedQuranArabic(word.arabic))
                        .font(Font.arabic(settings.quranDisplayFontName, size: 40))
                        .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                        .foregroundColor(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.top, 4)

                    Text(word.meaning)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .leftToRightContent()

                    wordCaption(word, surah: surah)

                    capsuleRow(centered: true) {
                        doorCapsule(String(localized: "Every ayah with this word"), symbol: "text.magnifyingglass") {
                            open(.word(word))
                        }
                        doorCapsule(String(localized: "All Words"), symbol: "list.bullet") {
                            open(.allWords)
                        }
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }
    #endif

    #if HAS_HADITH
    // MARK: Hadith

    @ViewBuilder
    private var hadithSection: some View {
        if let pick = hadithStore.daily {
            Section(header: SectionHeaderLine(String(localized: "HADITH OF THE DAY"), icon: "sparkles") {
                shuffleButton(label: String(localized: "Shuffle the Hadith of the Day")) {
                    Task { await hadithStore.shuffleDailyHadith() }
                }
            }) {
                VStack(alignment: .leading, spacing: 12) {
                    // The Hadith tab's own row, the whole narration: the ⋯ and the hold carry Share,
                    // Copy, the chain, the explanation and the rest, as everywhere else a hadith is shown.
                    HadithRow(book: pick.book, hadith: pick.hadith)

                    capsuleRow {
                        doorCapsule(OpenInTab.hadithTitle, symbol: OpenInTab.hadithSymbol) {
                            open(.hadith(pick.book, pick.hadith.idInBook))
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
    #endif

    // MARK: Dua

    @ViewBuilder
    private var duaSection: some View {
        if let library = hisnLibrary, let dua = HisnDuasStore.shared.duaOfTheDay() {
            let category = library.categories.first { $0.id == dua.categoryID }
            Section(header: SectionIconHeader(String(localized: "DUA OF THE DAY"), icon: "hands.sparkles.fill")) {
                VStack(alignment: .leading, spacing: 12) {
                    if let scene = category.flatMap({ DuaScenes.chapter($0.id) }) {
                        SceneBanner(scene: scene, corner: 14)
                    }
                    if let category {
                        // The category's Arabic name in an Arabic interface.
                        referencePill(AppLanguage.isArabicScript && !category.arabic.isEmpty ? category.arabic : category.label)
                    }

                    Text.islamArabic(dua.saidArabic, highlightAllah: settings.highlightAllahNamesIslam)
                        .font(.custom(settings.nonQuranArabicFontName, size: settings.islamArabicSize(24)))
                        .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                        .multilineTextAlignment(.trailing)
                        .lineSpacing(8)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)

                    Text(dua.saidTranslation)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()

                    if !dua.sourceLine.isEmpty {
                        // Only the words said above; the citation opens the whole narration (Abu,
                        // 2026-12-01).
                        DuaSourceButton(target: .narration(dua.narration)) {
                            Text(dua.sourceLine)
                                .font(.caption2)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    DuaGradeLine(grades: dua.grades, font: .caption2)

                    capsuleRow {
                        if let category {
                            doorCapsule(String(localized: "More duas for this situation"), symbol: "arrow.forward.circle") {
                                open(.dua(HisnDuaLibraryView.collection(for: category, library: library)))
                            }
                        }
                        if let audio = dua.audio {
                            HisnDuaAudioButton(url: audio)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    // MARK: Name of Allah

    /// Today's Name: the same walk through the 99 the Name of Allah widget makes, on the app's day counter.
    private var todaysName: NameOfAllah? {
        NamesViewModel.nameOfTheDay(in: names.namesOfAllah)
    }

    @ViewBuilder
    private var nameSection: some View {
        if let name = todaysName {
            Section(header: SectionIconHeader(String(localized: "NAME OF ALLAH · \(name.number) OF 99").localizedDigits, icon: "signature")) {
                VStack(spacing: 6) {
                    Text(name.displayArabicName.replacingOccurrences(of: "\n", with: " ").shownTashkeel)
                        .font(.custom(settings.nonQuranArabicFontName, size: settings.islamArabicSize(40)))
                        .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                        .foregroundColor(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.top, 4)

                    Text(name.transliteration)
                        .font(.title3.weight(.semibold))
                        .leftToRightContent()

                    Text(name.meaning)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if let living = nameLiving, !living.isEmpty {
                        Text(living)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 4)
                            .leftToRightContent()
                    }

                    capsuleRow(centered: true) {
                        doorCapsule(String(localized: "Open in the 99 Names"), symbol: "arrow.up.forward.app") {
                            settings.hapticFeedback()
                            AppNavigation.shared.openIslam(.names(name.number))
                        }
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }

    // MARK: Saved reflections

    /// The reminders kept with Save. Their door used to ride on the Reminder of the Day's header on the
    /// Islam tab; that card lives here now, so the door does too (and in Settings, under Your Profile).
    @ViewBuilder
    private var reflectionsSection: some View {
        if !reflections.items.isEmpty {
            Section {
                Button {
                    open(.reflections)
                } label: {
                    HStack(spacing: 12) {
                        AccentIconChip(systemImage: "bookmark.fill")
                        Text("Saved Reflections")
                            .foregroundColor(.primary)
                        Spacer(minLength: 8)
                        CountPill(count: reflections.items.count)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Pieces

    /// The pick's reference ("Ar-Rahman 55:44", the book and number, the dua's situation) in an accent pill.
    private func referencePill(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundColor(accent)
            // A long situation takes a second line rather than shrinking or cutting.
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentSurface(inRow: true, chip: .footnote)
    }

    private func shuffleButton(label: String, action: @escaping () -> Void) -> some View {
        Image(systemName: "shuffle")
            .font(.caption2.weight(.semibold))
            .foregroundColor(accent)
            .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
            .contentSurface(circle: true)
            .onTapGesture {
                settings.hapticFeedback()
                action()
            }
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
    }

    /// The capsules under a card, side by side, wrapping onto a second line where they do not fit.
    /// (The companion apps' iOS 15 floor gets one plain line.)
    @ViewBuilder
    private func capsuleRow<Content: View>(centered: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        if #available(iOS 16.0, *) {
            WrappingHStack(spacing: 8, lineSpacing: 8, alignment: centered ? .center : .leading) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
        } else {
            HStack(spacing: 8) { content() }
                .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
        }
    }

    /// One door under a card: a capsule on the card's surface, accent symbol and title (the summary
    /// doors' grammar, `TabDoorCapsule`). A Button, never a link (`one-link-per-list-row`).
    private func doorCapsule(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundColor(accent)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentSurface(inRow: true)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    #if HAS_QURAN
    private func openAyah(_ surah: Int, _ ayah: Int) {
        if let onOpenAyah {
            onOpenAyah(surah, ayah)
        } else {
            AppNavigation.shared.open(.ayah(surah, ayah))
        }
    }
    #endif
}

/// A run of views laid out left to right, wrapping onto new lines where the width runs out: the Today
/// cards' capsules, which fit one line in English and need two in a longer language or a larger text size.
/// A view wider than a whole line gets the line's width and wraps inside itself, and its line grows to
/// its full height (a grammar card's long Quran block at a large Arabic size was cut off at one line).
@available(iOS 16.0, *)
struct WrappingHStack: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    var alignment: HorizontalAlignment = .leading

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(for: subviews, width: proposal.width ?? .infinity)
        let height = lines.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(lines.count - 1, 0))
        let width = lines.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(for: subviews, width: bounds.width) {
            var x: CGFloat
            switch alignment {
            case .center: x = bounds.minX + (bounds.width - line.width) / 2
            case .trailing: x = bounds.maxX - line.width
            default: x = bounds.minX
            }
            for (index, size) in zip(line.indices, line.sizes) {
                subviews[index].place(at: CGPoint(x: x, y: y + (line.height - size.height) / 2),
                                      proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var sizes: [CGSize] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    /// The view's one-line size, or, when that is wider than a line, its size wrapped to the line's width.
    private func size(of subview: LayoutSubview, width: CGFloat) -> CGSize {
        let natural = subview.sizeThatFits(.unspecified)
        guard natural.width > width, width.isFinite else { return natural }
        let wrapped = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: min(wrapped.width, width), height: wrapped.height)
    }

    private func lines(for subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var current = Line()
        for index in subviews.indices {
            let size = size(of: subviews[index], width: width)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty, needed > width {
                lines.append(current)
                current = Line()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
            current.sizes.append(size)
        }
        if !current.indices.isEmpty { lines.append(current) }
        return lines
    }
}

// MARK: - The Islam tab's TODAY section

/// Where a TODAY tile or row leads, pushed from the Islam tab's List (`islamTodayDestination`).
enum IslamTodayDoor {
    case today
    /// About Islam (TabAbout.swift), from the section's About capsule.
    case about
    /// Islam Stats (IslamStatsView.swift), from the section's Stats capsule, as on the other tabs.
    case stats
    /// Every AR view on one page (ARHubPage.swift), from the section's AR capsule.
    case ar
    case dua(DuaCollection)
    #if HAS_QURAN
    case word(WordOfDayEntry)
    #endif
}

/// The Islam tab's first section (Abu, 2026-11-27: "Islam tab should have at the top name of the day,
/// word of the day, and dua of the day. I'm thinking name and word of the day can be tiles next to each
/// other and then dua above or below. Then have the button to open today view. Then remove the bottom
/// reminder of the day."). The day's dua, the Name of Allah and the Word of the Day in one short card,
/// and the door to the Today screen in the section's header. It replaces the Reminder of the Day at
/// the tab's foot, which now lives on the Today screen.
///
/// The dua leads (his "above or below" was left open): the Quran and Hadith tabs open on the day's TEXT
/// too, readable at the top of their summaries.
///
/// Rebuilt short on 2026-11-29 (Abu: "For Islam top today too big wayyy too big gotta be more compact
/// especially height wise"). It was three List rows (the dua with three lines of each script, two
/// 158 pt tiles, a Today row) and stood 484 pt tall, more than half a screen. It is one row now: the
/// dua two lines of each script, the two tiles three lines each, and the Today row is the header's
/// Show All. Shown three shapes as real screens (the tiles, a line each, three tiles and no dua
/// text), he chose the tiles: "B is best but get rid of transliteration and make the height even
/// smaller".
///
/// Every piece renders only once its pack is in memory (the dua parses off-main on appear, the names and
/// the words are parsed at launch), so the resources below never wait on it. Buttons, never links: one
/// row holds both tiles (`one-link-per-list-row`), and the host List owns the destination.
struct IslamTodaySection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var names = NamesViewModel.shared
    @ObservedObject private var day = DailyTurn.shared
    /// The accessibility sizes give the dua a third line and stack the header's door under its title.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @Binding var openDoor: IslamTodayDoor?
    /// False while the host's stack is mid-push: a tap then does nothing (two pushes in one frame).
    var canOpen: () -> Bool = { true }

    @State private var hisnLibrary: HisnDuasStore.Library? = HisnDuasStore.shared.libraryIfLoaded
    #if HAS_QURAN
    @State private var wordReady = WordOfDayStore.shared.isLoaded
    #endif

    private var accent: Color { settings.accentColor.color }

    private var dua: (entry: HisnDuasStore.Entry, category: HisnDuasStore.Category?, library: HisnDuasStore.Library)? {
        guard let library = hisnLibrary, let entry = HisnDuasStore.shared.duaOfTheDay() else { return nil }
        return (entry, library.categories.first { $0.id == entry.categoryID }, library)
    }

    private var name: NameOfAllah? {
        NamesViewModel.nameOfTheDay(in: names.namesOfAllah)
    }

    #if HAS_QURAN
    private var word: WordOfDayEntry? {
        guard settings.showWordOfTheDay, WordOfDayStore.isBundled, wordReady else { return nil }
        return WordOfDayStore.shared.entryIfLoaded()
    }
    #endif

    private var hasTiles: Bool {
        #if HAS_QURAN
        return name != nil || word != nil
        #else
        return name != nil
        #endif
    }

    private var hasContent: Bool { dua != nil || hasTiles }

    var body: some View {
        Section(header: header) {
            // ONE List row for the whole section, with its own spacing inside: a List row is at least
            // 52 pt on iOS 26 and brings its own insets and separators, and three of them (the dua, the
            // tiles, the Today door) made the section 490 pt tall, more than half a screen (Abu,
            // 2026-11-29: "For Islam top today too big wayyy too big gotta be more compact especially
            // height wise"). In a ForEach of one or none, so a day with nothing loaded yet is no row
            // and the row is never a bare branch (`OneRow`).
            ForEach(hasContent ? ["today"] : [], id: \.self) { _ in
                content
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 6, trailing: 16))
            }

            // The tab's Tutorial and About (Abu, 2026-12-01: "Put tutorial in summary for Quran Hadith
            // and adhan and Islam"): TODAY is this tab's summary, so they close it as they close the
            // Quran and Hadith summaries.
            // The last one or two of them move up beside Show All (`capsulesRideInHeader`).
            ForEach(capsulesRideInHeader ? [] : ["doors"], id: \.self) { _ in
                TabCapsuleRow(tab: .islam, doors: [arDoor, statsDoor], underTiles: hasContent) { open(.about, haptic: false) }
            }
        }
        .task {
            if hisnLibrary == nil, HisnDuasStore.isBundled {
                hisnLibrary = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
            }
            #if HAS_QURAN
            if !wordReady, WordOfDayStore.isBundled {
                await WordOfDayStore.shared.waitUntilLoaded()
                wordReady = true
            }
            #endif
            #if DEBUG
            // `-islamOpenToday` pushes the Today screen from this section, `-openWordOfDay` today's word.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-islamOpenToday") {
                try? await Task.sleep(nanoseconds: 600_000_000)
                openDoor = .today
            }
            // `-openARHub`: the page of every AR view, through the AR capsule.
            if args.contains("-openARHub") {
                try? await Task.sleep(nanoseconds: 600_000_000)
                openDoor = .ar
            }
            // `-openIslamNumbers`: Islam Stats through the Stats capsule.
            if args.contains("-openIslamNumbers") {
                try? await Task.sleep(nanoseconds: 600_000_000)
                openDoor = .stats
            }
            #if HAS_QURAN
            if args.contains("-openWordOfDay"), let word {
                try? await Task.sleep(nanoseconds: 600_000_000)
                openDoor = .word(word)
            }
            #endif
            #endif
        }
    }

    /// Raises a door, unless one is already on its way or the host's stack is mid-push. `haptic`
    /// false where the control that called gives its own (`SectionHeaderAction`).
    private func open(_ door: IslamTodayDoor, haptic: Bool = true) {
        if haptic { settings.hapticFeedback() }
        guard openDoor == nil, canOpen() else { return }
        openDoor = door
    }

    private func openDua(_ category: HisnDuasStore.Category?, library: HisnDuasStore.Library) {
        if let category {
            open(.dua(HisnDuaLibraryView.collection(for: category, library: library)))
        } else {
            open(.today)
        }
    }

    private func openName(_ name: NameOfAllah) {
        settings.hapticFeedback()
        guard openDoor == nil, canOpen() else { return }
        AppNavigation.shared.openIslam(.names(name.number))
    }

    // MARK: Header

    /// The section's name, and the door to the Today screen at its trailing edge, where the Quran and
    /// Hadith tabs' summaries carry theirs. It was a row of its own at the section's foot, 64 pt tall.
    /// "Show All" and not those tabs' Today pill: under a header that already says TODAY the pill
    /// read "TODAY ... Today".
    private var header: some View {
        // Accent, as the Quran and Hadith tabs' YOUR SUMMARY: gray, it was the one gray header over
        // START HERE and FAVORITES, which left them in the middle (Abu, 2026-12-19).
        SectionHeaderLine(String(localized: "TODAY"), icon: NewerSymbol.named("sun.horizon.fill"), accentTitle: true,
                          forceStacked: dynamicTypeSize.isAccessibilitySize) {
            HStack(spacing: 6) {
                if capsulesRideInHeader {
                    ForEach(capsuleDoors) { door in
                        SectionHeaderPill(door.title, systemImage: door.systemImage, action: door.action)
                    }
                }
                SectionHeaderPill(String(localized: "Show All")) { open(.today, haptic: false) }
                    .accessibilityHint("Everything of the day on one screen")
            }
        }
    }

    /// The tab's Tutorial, About, Need a Hand?, AR and Stats, whichever are still offered.
    private var capsuleDoors: [TabDoorCapsule] {
        TabHelpCapsules.doors(for: .islam) { open(.about, haptic: false) } + [arDoor, statsDoor]
    }

    /// Every AR view on one page (Abu, 2026-12-26: "have all 3 be in AR mode for where about and tutorial
    /// are"): the three mosques in 3D are this tab's, and the Qiblah and the sky are listed with them.
    private var arDoor: TabDoorCapsule {
        TabDoorCapsule(ARAvailability.doorTitle, systemImage: ARAvailability.doorSymbol) { open(.ar, haptic: false) }
    }

    private var statsDoor: TabDoorCapsule {
        TabDoorCapsule(String(localized: "Stats"), systemImage: "chart.bar.xaxis") { open(.stats, haptic: false) }
    }

    /// Once the Tutorial and Need a Hand? have been opened and gone, the short doors left stand beside
    /// Show All and the section loses its last row (Abu, 2026-12-20: "if about is the only tool left lets
    /// put it next to show all"). Not where there is nothing
    /// else in the section, or an accessibility text size, where the header is stacked already.
    private var capsulesRideInHeader: Bool {
        hasContent && !dynamicTypeSize.isAccessibilitySize && capsuleDoors.count <= 2
    }

    // MARK: Layout

    /// The day's dua, a line, then the Name of Allah and the Word of the Day as two short tiles side
    /// by side (one under the other at the accessibility sizes, where half a row cannot hold a word).
    ///
    /// The line came back the day the section became one row (Abu, 2026-11-29: "Put a divider between
    /// dua and the other two"): as three rows the List drew it. It is one pixel tall, so everything
    /// above it ends on a whole point and so does the row (`WholePointHeight`): a dua whose text is a
    /// fraction of a point tall would start the line between two pixels, where it is drawn as none or
    /// as two (the summary's lines on the Quran tab, the same day).
    private var content: some View {
        VStack(spacing: 0) {
            if let dua {
                duaBlock(dua.entry, category: dua.category, library: dua.library)
                    .modifier(WholePointHeight())
                if hasTiles {
                    // 8 pt on each side of the line, as drawn: the dua's last line of text ends
                    // about that far above its own frame's foot (measured: 7 pt under a line with
                    // descenders), the tiles' rim starts 8 pt under the line.
                    Divider()
                        .padding(.bottom, 8)
                }
            }
            if hasTiles {
                tiles
            }
        }
        .padding(.vertical, 2)
        .modifier(WholePointHeight())
    }

    @ViewBuilder
    private var tiles: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) { tileViews }
        } else {
            HStack(spacing: 10) { tileViews }
                // Every tile the tallest tile's height (the two Arabic faces differ in line height).
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var tileViews: some View {
        if let name {
            DailyPickTile(
                label: String(localized: "NAME OF ALLAH"),
                systemImage: "signature",
                arabic: Text(name.displayArabicName.replacingOccurrences(of: "\n", with: " ").shownTashkeel)
                    .font(.custom(settings.nonQuranArabicFontName, size: DailyPickTile.arabicSize)),
                arabicUsesCustomFace: settings.islamUsesCustomArabicFace,
                meaning: name.meaning,
                spoken: "\(name.transliteration), \(name.meaning)"
            ) { openName(name) }
        }
        #if HAS_QURAN
        if let word {
            DailyPickTile(
                label: String(localized: "WORD OF THE DAY"),
                systemImage: "character.book.closed.fill",
                arabic: Text(settings.cleanedQuranArabic(word.arabic))
                    .font(Font.arabic(settings.quranDisplayFontName, size: DailyPickTile.arabicSize)),
                arabicUsesCustomFace: settings.quranDisplayUsesCustomArabicFace,
                meaning: word.meaning,
                spoken: "\(word.meaning), \(word.transliteration)"
            ) { open(.word(word)) }
        }
        #endif
    }

    // MARK: Dua

    /// The day's dua, short: its situation, then the Arabic and the meaning, two lines of each at
    /// most (three at the accessibility sizes), the Ayah and Hadith of the Day's measure on their
    /// tabs. The whole of it, with its source and recitation, is a tap away among the duas for that
    /// situation.
    private func duaBlock(_ entry: HisnDuasStore.Entry, category: HisnDuasStore.Category?,
                          library: HisnDuasStore.Library) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        return Button {
            openDua(category, library: library)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    // The situation trails the label while both fit whole, and takes a line of its own
                    // below when they don't, written whole: it used to be cut where the line ended
                    // ("DUA OF THE DAY  After the last t..." at the largest standard size; Abu,
                    // 2026-12-10: "it's chopped").
                    if let category {
                        BesideOrBelow(lineSpacing: 5) {
                            duaLabel(large: large)
                        } value: {
                            situation(category, lines: 3)
                        }
                    } else {
                        duaLabel(large: large)
                        Spacer(minLength: 8)
                    }
                    Image(systemName: "chevron.forward")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                Text.islamArabic(entry.saidArabic, highlightAllah: settings.highlightAllahNamesIslam)
                    .font(.custom(settings.nonQuranArabicFontName, size: 20))
                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                    .multilineTextAlignment(.trailing)
                    .lineSpacing(4)
                    .lineLimit(large ? 3 : 2)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                    .environment(\.layoutDirection, .leftToRight)

                Text(entry.saidTranslation)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(large ? 3 : 2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the duas for this situation")
    }

    /// The card's icon and name, the line the situation trails.
    private func duaLabel(large: Bool) -> some View {
        HStack(spacing: 8) {
            AccentIconChip(systemImage: "hands.sparkles.fill", size: 22)
            Text("DUA OF THE DAY")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(large ? 2 : 1)
                .layoutPriority(1)
        }
    }

    /// What the dua is for ("When waking up"), in the accent.
    private func situation(_ category: HisnDuasStore.Category, lines: Int) -> some View {
        Text(category.displayLabel)
            .font(.caption2.weight(.semibold))
            .foregroundColor(accent)
            .lineLimit(lines)
            .truncationMode(.tail)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: lines > 1)
    }
}

/// One of the TODAY section's two tiles (the Name of Allah, the Word of the Day): what it is, the
/// Arabic in the accent, and what it means, on a line each. Equal halves of one row; the row makes the
/// two the same height.
///
/// Three lines since 2026-11-29 (Abu, shown this layout beside two others: "B is best but get rid of
/// transliteration and make the height even smaller"): the tile was four, with the name's or the
/// word's transliteration on one of them, and 158 pt tall before that. The transliteration is on the
/// screen the tile opens, and VoiceOver still says it (`spoken`).
struct DailyPickTile: View {
    /// The Arabic's size in a tile.
    static let arabicSize: CGFloat = 22

    let label: String
    let systemImage: String
    let arabic: Text
    let arabicUsesCustomFace: Bool
    /// The English line under the Arabic: one line, drawn smaller on the day a meaning is long
    /// ("The Lord of Majesty and Generosity") so the tile never grows a line.
    let meaning: String
    /// What VoiceOver says after the label, in place of the Arabic: the tile's English, with the
    /// transliteration the tile no longer draws.
    let spoken: String
    let action: () -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                // Wraps rather than shrinking: shrunk one tile at a time, the two names came out at
                // two sizes side by side at the larger text sizes (Abu, 2026-12-10: "it's chopped").
                HStack(spacing: 4) {
                    Image(systemName: systemImage)
                    Text(label)
                        .multilineTextAlignment(.center)
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

                arabic
                    .arabicFontDesign(custom: arabicUsesCustomFace)
                    .foregroundColor(appearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    // Arabic is centered either way; pinned so a word never mirrors in the Arabic interface.
                    .environment(\.layoutDirection, .leftToRight)

                Text(meaning)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
            // From the top, so the two labels stand on one line whatever is under them.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .contentSurface(clear: true, rectangle: true, inRow: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken)
        .accessibilityAddTraits(.isButton)
    }
}

extension View {
    /// The ONE destination the Islam tab's TODAY section shares, on the host List.
    func islamTodayDestination(_ openDoor: Binding<IslamTodayDoor?>) -> some View {
        pushDestination(isPresented: Binding(
            get: { openDoor.wrappedValue != nil },
            set: { if !$0 { openDoor.wrappedValue = nil } }
        )) {
            IslamTodayPage(door: openDoor.wrappedValue)
        }
    }
}

/// The page behind one of the TODAY section's doors: pushed over the list on the phone, opened in the
/// wide column on iPad and Mac (`DetailColumn`).
struct IslamTodayPage: View {
    let door: IslamTodayDoor?

    var body: some View {
        switch door {
        case .today: DailyHubView()
        case .about: TabAboutView(tab: .islam)
        case .stats: LazyDestination { StatsHost(.islam) }
        case .ar: ARHubPage()
        case .dua(let collection): DuaCollectionView(collection: collection)
        #if HAS_QURAN
        case .word(let word):
            WordOfDayDetailView(word: word) { surahID, ayahID in
                AppNavigation.shared.open(.ayah(surahID, ayahID))
            }
        #endif
        case .none: EmptyView()
        }
    }
}

extension NamesViewModel {
    /// Today's Name: the same walk through the 99 the Name of Allah widget makes, on the app's day counter.
    static func nameOfTheDay(in all: [NameOfAllah]) -> NameOfAllah? {
        guard !all.isEmpty else { return nil }
        let index = Settings.shared.dailyDayIndex()
        return all[((index % all.count) + all.count) % all.count]
    }
}

extension View {
    /// Makes the view a navigation link WITHOUT the List's disclosure chevron: the link is an invisible
    /// overlay (opacity, not `hidden`, so it still takes the tap) with an empty label, the classic recipe
    /// for a row that holds more than one door, or a pill that must not drag a chevron to the row's edge.
    func chevronlessLink<Destination: View>(@ViewBuilder destination: @escaping () -> Destination) -> some View {
        overlay(
            NavigationLink(destination: LazyDestination(build: destination)) { EmptyView() }
                .opacity(0)
        )
    }
}

/// The door every daily card carries: a small "Today" pill in the card's header. On the tab roots'
/// section headers it is a plain NavigationLink; inside a card that is itself a List row it goes
/// through `chevronlessLink`, or the row grows a chevron.
struct DailyHubDoorLabel: View {
    var body: some View {
        SectionHeaderPillLabel(String(localized: "Today"), systemImage: NewerSymbol.named("sun.horizon.fill"))
        // One element named by what it says: the label used to land on the symbol AND the word, so
        // VoiceOver read "Everything of the day, Everything of the day". What it opens is the hint.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today")
        .accessibilityHint("Everything of the day on one screen")
    }
}
#endif
