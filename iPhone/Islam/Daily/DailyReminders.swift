#if os(iOS)
import Combine
import SwiftUI
import WidgetKit

// The Reminder of the Day: one date-stable card a day from a corpus of 180 in six kinds (a verse,
// a hadith, a Sunnah practice, a dua, a dhikr, a Name of Allah), interleaved so consecutive days
// differ in kind. The corpus decides the KIND of each day; on a verse, hadith, dua or Name day the
// card is the app's own pick of that kind (`DailyReminderResolver`), so it never disagrees with
// the Ayah, Hadith, Dua or Name of the Day shown elsewhere. It sits at the top of the Islam tab,
// and any card can be kept in Saved Reflections. The corpus is Tilawa's (Jamil Hammoudeh, with permission); this app
// renders verse cards from its own Quran text and translation, and every hadith card carries the
// citation its narration is filed under on this app's own shelf. Built by
// Scripts/build_daily_reminders.py into Resources/Data/Islam/DailyReminders.json.xz.
//
// The day turns over with every other daily feature: see DailyRollover (Fajr by default).

// MARK: - The corpus

struct DailyReminderEntry: Identifiable, Equatable {
    enum Kind: String {
        case ayah, hadith, sunnah, dua, dhikr, name

        var label: String {
            switch self {
            case .ayah: return String(localized: "Verse of the day")
            case .hadith: return String(localized: "Hadith of the day")
            case .sunnah: return String(localized: "Sunnah of the day")
            case .dua: return String(localized: "Dua of the day")
            case .dhikr: return String(localized: "Dhikr of the day")
            case .name: return String(localized: "Name of Allah")
            }
        }

        var symbol: String {
            switch self {
            case .ayah: return "book.closed.fill"
            case .hadith: return "text.book.closed.fill"
            case .sunnah: return "sparkles"
            case .dua: return "hands.sparkles.fill"
            case .dhikr: return "circles.hexagonpath.fill"
            case .name: return "signature"
            }
        }
    }

    struct HadithLink: Equatable {
        let slug: String
        let citation: String

        /// "1923" -> (1923, nil); "35a" -> (35, "a"); "1211aa" -> (1211, "aa").
        var parts: (number: Int, suffix: String?) { HadithCitation.parts(citation) }

        #if HAS_HADITH
        /// A link by row ("#7393", the shelf's own convention in `HadithQuoteReference`): what the
        /// Hadith of the Day writes, because a citation does not always name one row (Tirmidhi and
        /// Bulugh repeat some; Muslim's Introduction shares its numbers with Book 1). Reopened by
        /// citation, 120 of the 12,043 daily rows opened a different narration (found 2026-10-04).
        static func row(_ hadith: HadithBookData.Hadith, in book: HadithCatalogBook) -> HadithLink {
            HadithLink(slug: book.slug, citation: "#\(hadith.idInBook)")
        }

        /// The hadith this link names: the row itself for a "#" link, the citation's reading otherwise.
        func resolve(in data: HadithBookData) -> HadithBookData.Hadith? {
            if citation.hasPrefix("#") {
                return Int(citation.dropFirst()).flatMap { data.hadith(numbered: $0) }
            }
            let parts = self.parts
            return data.hadith(referenced: parts.number, suffix: parts.suffix)
        }

        /// The narration as a link: "Open in Hadith" lands it in its book on the Hadith tab, the way
        /// a verse's card lands its ayah in the Quran tab (`OpenInTab`).
        var appLink: AppLink {
            .hadith(slug: slug, reference: citation.hasPrefix("#") ? "id-\(citation.dropFirst())" : citation.lowercased())
        }
        #endif
    }

    let id: String
    let kind: Kind
    /// Empty for a verse: the Arabic is read from the Quran at render time. For a card whose words
    /// live on the app's shelf or in the Fortress of the Muslim, filled from there when the pack
    /// loads (`DailyReminderStore.resolveReferences`); the pack itself carries no copy.
    let arabic: String
    let transliteration: String?
    /// The memorable core (the widget's line).
    let short: String
    let english: String
    let source: String
    /// Where the card opens: "ayah:2:152", "hadith", "duas", "adhkar", "names:7".
    let target: String?
    let surah: Int?
    let ayah: Int?
    let repeatCount: Int?
    let hadith: HadithLink?
    /// The card's Arabic as a 0-based inclusive range of whitespace tokens of its narration's text
    /// (`hadith`) or its Fortress entry (`dua`): the reference the pack stores instead of the words.
    var arabicWords: ClosedRange<Int>? = nil
    /// Likewise the English, into the narration's translation.
    var englishWords: ClosedRange<Int>? = nil
    /// The Fortress of the Muslim entry this dua card is (`HisnDuasStore` id), when it is one.
    var dua: String? = nil
    /// The headline as a 0-based inclusive range of whitespace tokens of the English the card shows,
    /// for the (common) case where it is a verbatim slice of it: the pack stores the range instead of
    /// a second copy of the words. `short` and `shortWords` are never both present (pack v3). A verse
    /// card's English is read from the Quran at render time, so its headline is cut there
    /// (`DailyReminderStore.headline(for:english:)`); every other kind is cut when the pack loads.
    var shortWords: ClosedRange<Int>? = nil

    /// Whether the Arabic is Quran (rendered in the reader's face) rather than a narration or a dua.
    var isQuranArabic: Bool { kind == .ayah || (surah != nil && ayah != nil) }

    /// The same card with its referenced words filled in.
    func resolved(arabic: String, english: String) -> DailyReminderEntry {
        DailyReminderEntry(id: id, kind: kind, arabic: arabic, transliteration: transliteration, short: short,
                           english: english, source: source, target: target, surah: surah, ayah: ayah,
                           repeatCount: repeatCount, hadith: hadith, arabicWords: arabicWords,
                           englishWords: englishWords, dua: dua, shortWords: shortWords)
    }

    /// The same card with its headline filled in from `shortWords`.
    func resolved(short: String) -> DailyReminderEntry {
        DailyReminderEntry(id: id, kind: kind, arabic: arabic, transliteration: transliteration, short: short,
                           english: english, source: source, target: target, surah: surah, ayah: ayah,
                           repeatCount: repeatCount, hadith: hadith, arabicWords: arabicWords,
                           englishWords: englishWords, dua: dua, shortWords: shortWords)
    }
}

/// The screen a card opens.
enum DailyReminderTarget: Equatable {
    // The verse opens the Quran tab and the hadith door the Hadith tab, so each exists only where
    // its tab ships (`IslamOpenTarget.hadithTab` is HAS_QURAN || HAS_HADITH, like here). Elsewhere
    // those cards carry no "Open" button.
    #if HAS_QURAN
    case ayah(Int, Int)
    #endif
    #if HAS_QURAN || HAS_HADITH
    case hadithTab
    #endif
    case duas
    case adhkar
    case names(Int?)

    init?(encoded: String?) {
        guard let encoded else { return nil }
        let parts = encoded.split(separator: ":").map(String.init)
        switch parts.first {
        #if HAS_QURAN
        // The marked spelling was written for a few weeks: the cards saved then keep their door.
        case "ayah", "āyah":
            guard parts.count == 3, let s = Int(parts[1]), let a = Int(parts[2]) else { return nil }
            self = .ayah(s, a)
        #endif
        #if HAS_QURAN || HAS_HADITH
        case "hadith": self = .hadithTab
        #endif
        case "duas": self = .duas
        case "adhkar": self = .adhkar
        case "names": self = .names(parts.count > 1 ? Int(parts[1]) : nil)
        default: return nil
        }
    }

    var buttonLabel: String {
        switch self {
        #if HAS_QURAN
        case .ayah: return OpenInTab.quranTitle
        #endif
        #if HAS_QURAN || HAS_HADITH
        case .hadithTab: return String(localized: "Open Hadith")
        #endif
        case .duas: return String(localized: "Open Duas")
        case .adhkar: return String(localized: "Open Dhikr")
        case .names: return String(localized: "Open the 99 Names")
        }
    }

    /// The door's symbol: the tab's own for a verse or the Hadith tab (`OpenInTab`), an arrow for a
    /// resource of the Islam tab.
    var buttonSymbol: String {
        switch self {
        #if HAS_QURAN
        case .ayah: return OpenInTab.quranSymbol
        #endif
        #if HAS_HADITH
        case .hadithTab: return OpenInTab.hadithSymbol
        #endif
        // Al-Quran's "Open Hadith" is a page of its Islam tab, not a tab: the arrow it always had.
        default: return "arrow.up.right.square"
        }
    }

    /// Performs the navigation: the Quran tab for a verse, the Islam tab's resources otherwise.
    @MainActor
    func open() {
        switch self {
        #if HAS_QURAN
        case .ayah(let s, let a): AppNavigation.shared.openHafsAyah(s, a)
        #endif
        #if HAS_QURAN || HAS_HADITH
        case .hadithTab: AppNavigation.shared.openIslam(.hadithTab)
        #endif
        case .duas: AppNavigation.shared.openIslam(.duas)
        case .adhkar: AppNavigation.shared.openIslam(.adhkar)
        case .names(let n): AppNavigation.shared.openIslam(.names(n))
        }
    }
}

final class DailyReminderStore: ObservableObject {
    static let shared = DailyReminderStore()

    /// Looked up once, by the first reader: `prewarm()`'s `isBundled` check at app init, on the main
    /// thread. It was a computed property, so the parse looked the pack up again on its background
    /// thread at launch, and that lookup crashed once (SIGILL inside NSBundle's file-name conversion,
    /// 2026-10-27, iOS 27 simulator) while the main thread was installing the accessibility runtime.
    static let packURL: URL? =
        Bundle.main.url(forResource: "DailyReminders", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "DailyReminders", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "DailyReminders", withExtension: "json.xz")

    static let isBundled: Bool = packURL != nil

    private let lock = NSLock()
    private var cached: [DailyReminderEntry]?
    private var loadFailed = false
    /// True while one thread parses the pack; a second asker waits on `loadDone` instead of parsing
    /// a second copy (the old accessor dropped the lock during the parse and let both run).
    private var loading = false
    private let loadDone = DispatchGroup()

    /// Flips once, on the main thread, when the corpus has landed (or failed to). The Islam root's
    /// card section observes it, so a root built before the prewarm finished shows the card the
    /// moment the parse lands instead of parsing the pack itself.
    @Published private(set) var isLoaded = false

    private static let widgetsWrittenKey = "dailyWidgetsWrittenDay"

    private init() {
        ObjectPublishCounter.attach(self, label: "DailyReminderStore")
    }

    // MARK: Loading

    /// The corpus. Parses on the calling thread when nothing has parsed it yet, waits (never parses
    /// twice) when another thread is on it. For the widget writer and the reminder builder, which run
    /// long after `prewarm()`. Never from a view body: `entryIfLoaded` is the accessor there.
    var entries: [DailyReminderEntry] {
        lock.lock()
        if let cached { lock.unlock(); return cached }
        if loadFailed { lock.unlock(); return [] }
        if loading {
            lock.unlock()
            loadDone.wait()
            lock.lock(); defer { lock.unlock() }
            return cached ?? []
        }
        loading = true
        loadDone.enter()
        lock.unlock()
        let parsed = Self.load()
        finishLoad(parsed)
        return parsed ?? []
    }

    /// The corpus if it is in memory, else nil (kicking the off-main parse if none is running): the
    /// accessor for view bodies, which must never parse. `isLoaded` says when to ask again.
    var entriesIfLoaded: [DailyReminderEntry]? {
        lock.lock()
        let cached = cached
        let failed = loadFailed
        lock.unlock()
        if let cached { return cached }
        if failed { return [] }
        prewarm()
        return nil
    }

    /// Parses off-main, once. Kicked at app init, before the under-cover tab walk builds the Islam
    /// root that reads the corpus; safe to call again from anywhere.
    func prewarm() {
        guard Self.isBundled else { return }
        #if !HAS_QURAN
        // A verse card's words come from the quote pack here (`texts(for:)`): read it off-main now,
        // so it is in by the time the Islam tab draws today's card.
        Task.detached(priority: .utility) { await QuranQuoteSource.waitUntilReady() }
        #endif
        lock.lock()
        let needed = cached == nil && !loadFailed && !loading
        if needed {
            loading = true
            loadDone.enter()
        }
        lock.unlock()
        guard needed else { return }
        DispatchQueue.global(qos: .utility).async {
            let parsed = Self.load()
            self.finishLoad(parsed)
        }
    }

    /// Suspends until the corpus is in memory (or has failed), kicking the parse if nobody has.
    func waitUntilLoaded() async {
        guard Self.isBundled else { return }
        prewarm()
        for await loaded in $isLoaded.values where loaded { return }
    }

    private func finishLoad(_ parsed: [DailyReminderEntry]?) {
        lock.lock()
        if let parsed { cached = parsed } else { loadFailed = true }
        loading = false
        lock.unlock()
        loadDone.leave()
        DispatchQueue.main.async { self.isLoaded = true }
    }

    /// Today's card: the corpus walked one entry per daily-rollover day.
    func entry(for date: Date = Date()) -> DailyReminderEntry? {
        Self.card(in: entries, for: date)
    }

    /// `entry(for:)` for view bodies: nil until the parse has landed.
    func entryIfLoaded(for date: Date = Date()) -> DailyReminderEntry? {
        guard let all = entriesIfLoaded else { return nil }
        return Self.card(in: all, for: date)
    }

    func entry(id: String) -> DailyReminderEntry? {
        entries.first { $0.id == id }
    }

    private static func card(in all: [DailyReminderEntry], for date: Date) -> DailyReminderEntry? {
        guard !all.isEmpty else { return nil }
        let index = Settings.shared.dailyDayIndex(for: date)
        return all[((index % all.count) + all.count) % all.count]
    }

    /// The card's headline. Every kind but a verse has it already (cut when the pack loaded, see
    /// `resolveReferences`); a verse's English comes from the Quran at render time, so its headline
    /// is cut from `english` here (pack v3's `shortWords`).
    static func headline(for entry: DailyReminderEntry, english: String) -> String {
        guard entry.short.isEmpty, let span = entry.shortWords, !english.isEmpty else { return entry.short }
        let tokens = english.split(whereSeparator: \.isWhitespace)
        guard span.lowerBound < tokens.count else { return "" }
        return tokens[span.lowerBound...min(span.upperBound, tokens.count - 1)].joined(separator: " ")
    }

    /// The Arabic and English a card shows: a verse from the Quran itself (an O(1) lookup, in the
    /// Hafs text every face carries), everything else as written.
    /// (Without the Quran text, Al-Adhan's case, a verse is read from the sibling quote pack,
    /// `QuranQuoteSource`, which Scripts/build_sibling_quote_packs.py cuts from Al-Islam's own Quran.)
    func texts(for entry: DailyReminderEntry) -> (arabic: String, english: String) {
        #if !HAS_QURAN
        // A verse card carries only its reference (pack v3); the quote pack has the words, once read
        // (`prewarm` starts that read at app init, beside the corpus parse).
        if entry.kind == .ayah, entry.arabic.isEmpty, entry.english.isEmpty,
           let s = entry.surah, let a = entry.ayah,
           let reference = QuranQuoteReference("\(s):\(a)"),
           let quote = QuranQuoteSource.resolve(reference) {
            return (quote.arabic, quote.english)
        }
        #endif
        #if HAS_QURAN
        // A verse card, or a dua that is an ayah: the Quran itself.
        if let s = entry.surah, let a = entry.ayah, entry.kind == .ayah || entry.kind == .dua,
           let ayah = QuranData.shared.ayah(surah: s, ayah: a) {
            // A verse whose headline is cut from Saheeh International by word numbers stays in it whole; the
            // Ayah of the Day, which is the whole ayah, is in the language its reader chose.
            let meaning = entry.shortWords != nil ? ayah.textEnglishSaheeh
                : Settings.shared.otherMeaning(surah: s, ayah: a)?.text ?? ayah.textEnglishSaheeh
            return (ayah.displayArabicText(surahId: s, clean: false, qiraahOverride: ""),
                    entry.kind == .ayah ? meaning : entry.english)
        }
        #endif
        return (entry.arabic, entry.english)
    }

    // MARK: Widgets

    // The Reminder of the Day and Name of Allah widgets are in the Quran widget bundle (Widget/Quran),
    // so the blob they read is written only where that bundle ships.
    #if HAS_QURAN
    static let widgetKinds = ["DailyReminderWidget", "NameOfAllahWidget"]
    private var widgetWriteInFlight = false
    /// Asked for while a write was running (the tashkeel switched off and straight on again): one more look once it
    /// is done, which writes only if something changed.
    private var widgetWriteAskedAgain = false
    /// Every write of the daily blob goes through here, so the once-a-day rebuild and the resolved
    /// card's updates never interleave a load-modify-save.
    private static let widgetQueue = DispatchQueue(label: "com.al-islam.daily-widget-blob", qos: .utility)
    /// Which resolved card is newest: bumped (main) by every `writeResolvedWidgetCard`, and recorded
    /// (on `widgetQueue`) as each one lands. The full rebuild captures the resolved card BEFORE its
    /// background build and saved a whole snapshot after it, so a card the resolver wrote in between
    /// was overwritten by the older one, and `publish` never rewrites an unchanged card: the widget
    /// kept a stale card all day (Quality Guide A13).
    private static var resolvedGeneration = 0
    nonisolated(unsafe) private static var writtenResolvedGeneration = 0

    /// A card's Arabic with its vowel marks or without them, as the reader has the place it comes from.
    private static func shownArabic(_ text: String, isQuran: Bool) -> String {
        isQuran && Settings.shared.cleanArabicText ? text.removingArabicDiacriticsAndSigns
            : isQuran ? text : text.shownTashkeel
    }

    /// The face of the Arabic outside the Quran, nil for the system's.
    private static var islamFace: String? {
        let settings = Settings.shared
        return settings.islamUsesCustomArabicFace ? settings.nonQuranArabicFontName : nil
    }

    /// One corpus entry (or resolved pick) as the widget draws it, in the face its page has it in. Main thread: a
    /// verse reads the Quran text.
    private func widgetCard(for entry: DailyReminderEntry, quranFace: String) -> DailyWidgetSnapshot.ReminderCard {
        let texts = texts(for: entry)
        return DailyWidgetSnapshot.ReminderCard(
            id: entry.id, kind: entry.kind.rawValue, kindLabel: entry.kind.label,
            arabic: Self.shownArabic(texts.arabic, isQuran: entry.kind == .ayah), english: texts.english,
            short: Self.headline(for: entry, english: texts.english),
            source: entry.displaySource, fontName: entry.kind == .ayah ? quranFace : Self.islamFace)
    }

    /// The widget's copy of the resolved card (`DailyReminderResolver`): today's day index and the
    /// card, so the Reminder of the Day widget shows the same Ayah / Hadith / Dua / Name the app's
    /// card shows, and walks its own corpus on any other day (one the app never opened). Nil clears
    /// it (a corpus day: the widget's own walk lands on the same card). Skipped when the blob already
    /// says the same, so a launch that resolves to yesterday's answer reloads nothing.
    func writeResolvedWidgetCard(_ entry: DailyReminderEntry?) {
        guard Self.isBundled, Settings.isAppProcess else { return }
        let settings = Settings.shared
        let dayIndex = settings.dailyDayIndex()
        let card = entry.map { widgetCard(for: $0, quranFace: settings.fontArabic) }
        Self.resolvedGeneration += 1
        let generation = Self.resolvedGeneration
        Self.widgetQueue.async {
            Self.writtenResolvedGeneration = generation
            var snapshot = DailyWidgetStore.load() ?? DailyWidgetSnapshot()
            let wantedDay: Int? = card == nil ? nil : dayIndex
            // The same ayah in another language is another card.
            guard snapshot.resolvedDayIndex != wantedDay || snapshot.resolved?.id != card?.id
                    || snapshot.resolved?.short != card?.short || snapshot.resolved?.arabic != card?.arabic
                    || snapshot.resolved?.fontName != card?.fontName else { return }
            snapshot.resolved = card
            snapshot.resolvedDayIndex = wantedDay
            DailyWidgetStore.save(snapshot)
            DispatchQueue.main.async { Settings.reloadWidgetKinds(["DailyReminderWidget"]) }
        }
    }

    /// What the detached build needs of a name, read on the main thread.
    private struct NameInput {
        let number: Int
        let arabic: String
        let transliteration: String
        let meaning: String
    }

    /// Writes the corpus, the 99 names and the Fajr table into the daily blob the Reminder of the Day
    /// and Name of Allah widgets read (`DailyWidgetSnapshot`). Once per daily-rollover day unless
    /// forced. The inputs are read on the main thread once the Quran, the names and the corpus have
    /// loaded; the 180 cards and 99 names are built and encoded off it; only the two kinds reload,
    /// and only if they are placed.
    func refreshWidgets(force: Bool = false) {
        guard Self.isBundled, Settings.isAppProcess else { return }
        #if DEBUG
        // "-dailyWidgetsForce": rewrite the blob on this launch whatever the stamp says (verification).
        let force = force || ProcessInfo.processInfo.arguments.contains("-dailyWidgetsForce")
        #endif
        Task { @MainActor in
            guard !self.widgetWriteInFlight else {
                self.widgetWriteAskedAgain = true
                return
            }
            self.widgetWriteInFlight = true
            defer {
                self.widgetWriteInFlight = false
                if self.widgetWriteAskedAgain {
                    self.widgetWriteAskedAgain = false
                    self.refreshWidgets()
                }
            }
            // The first foreground of a launch arrives before any of the three has loaded, so the
            // write waits rather than skipping the day.
            await QuranData.shared.waitUntilLoaded()
            await NamesViewModel.shared.waitUntilLoaded()
            await self.waitUntilLoaded()

            let settings = Settings.shared
            let entries = self.entries
            let today = settings.dailyDayKey()
            // The cards carry their kind label in the interface's language, so a language change rewrites them, and
            // so do the reader's tashkeel and Arabic fonts.
            let stamp = [today, String(entries.count), AppLanguage.code,
                         settings.cleanArabicText ? "bare" : "", settings.hideIslamTashkeel ? "bare" : "", "\(settings.arabicWriting.rawValue)",
                         settings.fontArabic, Self.islamFace ?? ""].joined(separator: "|")
            guard force || UserDefaults.standard.string(forKey: Self.widgetsWrittenKey) != stamp else { return }
            guard !QuranData.shared.quran.isEmpty, !entries.isEmpty else { return }

            // The verse cards' text (thirty O(1) lookups), the faces, the names and the Fajr table
            // are read here, on the main thread; everything after is a pure function of them.
            var verseTexts: [String: (arabic: String, english: String)] = [:]
            for entry in entries where entry.kind == .ayah {
                verseTexts[entry.id] = self.texts(for: entry)
            }
            let quranFace = settings.fontArabic
            let islamFace = Self.islamFace
            // Today's resolved pick rides along, so the rebuild never drops what the resolver wrote.
            let resolver = DailyReminderResolver.shared
            let resolvedCard = resolver.isAppPick ? resolver.card.map { self.widgetCard(for: $0, quranFace: quranFace) } : nil
            let capturedGeneration = Self.resolvedGeneration
            let todayIndex = settings.dailyDayIndex()
            let names = NamesViewModel.shared.namesOfAllah.map {
                NameInput(number: $0.number, arabic: $0.displayArabicName.replacingOccurrences(of: "\n", with: " ").shownTashkeel,
                          transliteration: $0.transliteration, meaning: $0.meaning)
            }
            let fajrByDay = settings.fajrTable()

            await Task.detached(priority: .utility) {
                let cards = entries.map { entry -> DailyWidgetSnapshot.ReminderCard in
                    let texts = verseTexts[entry.id] ?? (arabic: entry.arabic, english: entry.english)
                    return DailyWidgetSnapshot.ReminderCard(
                        id: entry.id, kind: entry.kind.rawValue, kindLabel: entry.kind.label,
                        arabic: DailyReminderStore.shownArabic(texts.arabic, isQuran: entry.kind == .ayah), english: texts.english,
                        short: DailyReminderStore.headline(for: entry, english: texts.english),
                        source: AppLanguage.isEnglish ? entry.displaySource : entry.source,
                        fontName: entry.kind == .ayah ? quranFace : islamFace)
                }
                // The names' depth (a 16 KB pack) parses here, off-main, if nothing has parsed it yet.
                let details = NamesDetailsStore.shared
                var nameCards = names.map { name in
                    DailyWidgetSnapshot.NameCard(
                        number: name.number, arabic: name.arabic, transliteration: name.transliteration,
                        meaning: name.meaning, living: details.detail(name.number)?.living ?? "",
                        fontName: islamFace)
                }
                if nameCards.isEmpty, let previous = DailyWidgetStore.load()?.names { nameCards = previous }
                var snapshot = DailyWidgetSnapshot(reminders: cards, names: nameCards, fajrByDay: fajrByDay, writtenDay: today)
                if let resolvedCard {
                    snapshot.resolved = resolvedCard
                    snapshot.resolvedDayIndex = todayIndex
                }
                Self.widgetQueue.sync {
                    // A resolved card written while this build ran is newer than the one captured.
                    if Self.writtenResolvedGeneration > capturedGeneration, let current = DailyWidgetStore.load() {
                        snapshot.resolved = current.resolved
                        snapshot.resolvedDayIndex = current.resolvedDayIndex
                    }
                    DailyWidgetStore.save(snapshot)
                }
            }.value

            UserDefaults.standard.set(stamp, forKey: Self.widgetsWrittenKey)
            Settings.reloadWidgetKinds(Self.widgetKinds)
        }
    }
    #endif

    // MARK: Parsing

    private static func load() -> [DailyReminderEntry]? {
        PackTrace.measure("DailyReminders") { () -> (result: [DailyReminderEntry]?, bytes: Int) in
            guard let url = packURL, let blob = try? Data(contentsOf: url),
                  let json = SolidPack.xzDecompress(blob) else { return (nil, 0) }
            return (parse(json).map(resolveReferences), json.count)
        }
    }

    private static func parse(_ json: Data) -> [DailyReminderEntry]? {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              // A card's words are references into the shelf, the Fortress or the Quran (v2), and
              // its headline a range into the English it shows (v3, `shortWords`). Both shapes read
              // the same here: a v2 pack simply carries no `shortWords`.
              //
              // This gate is why the card vanished app-wide: the pack was rebuilt to v3 on
              // 2026-09-16 while the gate still said `== 2`, so the whole file was rejected, the
              // corpus parsed to nothing, and every surface that shows the Reminder of the Day drew
              // an empty section (Abu, 2026-09-18: "gone from Islam tab").
              let version = root["version"] as? Int, version == 2 || version == 3,
              let rows = root["entries"] as? [[String: Any]] else { return nil }
        func range(_ value: Any?) -> ClosedRange<Int>? {
            guard let pair = value as? [Int], pair.count == 2, pair[0] >= 0, pair[1] >= pair[0] else { return nil }
            return pair[0]...pair[1]
        }
        let entries = rows.compactMap { row -> DailyReminderEntry? in
            guard let id = row["id"] as? String, let rawKind = row["type"] as? String,
                  let kind = DailyReminderEntry.Kind(rawValue: rawKind) else { return nil }
            var link: DailyReminderEntry.HadithLink?
            if let raw = row["hadith"] as? String {
                let parts = raw.split(separator: ":").map(String.init)
                if parts.count == 2 { link = DailyReminderEntry.HadithLink(slug: parts[0], citation: parts[1]) }
            }
            return DailyReminderEntry(
                id: id, kind: kind,
                arabic: row["ar"] as? String ?? "",
                transliteration: row["tr"] as? String,
                short: row["short"] as? String ?? "",
                english: row["en"] as? String ?? "",
                source: row["source"] as? String ?? "",
                target: row["target"] as? String,
                surah: row["s"] as? Int, ayah: row["a"] as? Int,
                repeatCount: row["repeat"] as? Int,
                hadith: link,
                arabicWords: range(row["arWords"]), englishWords: range(row["enWords"]),
                dua: row["dua"] as? String, shortWords: range(row["shortWords"]))
        }
        return entries.isEmpty ? nil : entries
    }

    /// Fills in the words of every card the pack stores as a reference: the narration's own Arabic
    /// and translation from the bundled .hpk (the pack is mapped, and its blocks are unpacked one at a
    /// time and let go), the Fortress entry's Arabic for a dua the Fortress carries. Runs where the parse runs,
    /// off the main thread, once; after it a card's `arabic` and `english` are plain strings, so
    /// nothing downstream (the card, the widget blob, a saved reflection) knows the difference.
    /// A reference that cannot be read leaves the card's text empty rather than stale.
    private static func resolveReferences(_ entries: [DailyReminderEntry]) -> [DailyReminderEntry] {
        #if HAS_HADITH
        // Every narration first, a book at a time and each book's blocks once, so the pass ends with the
        // few words the cards show and not with the blocks they were cut from.
        var narrations: [String: (arabic: String, english: String)] = [:]
        let links = entries.filter { $0.arabicWords != nil || $0.englishWords != nil }.compactMap(\.hadith)
        for (slug, links) in Dictionary(grouping: links, by: \.slug) {
            guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else { continue }
            let data = HadithBookData(pack: pack)
            let rows = links.compactMap { link in link.resolve(in: data).map { (link, $0) } }
            let texts = HadithBookData.Hadith.textsReadOnce(rows.map(\.1))
            for (link, hadith) in rows {
                if let text = texts[hadith.row] { narrations["\(slug):\(link.citation)"] = (text.arabic, text.text) }
            }
        }
        func narration(_ link: DailyReminderEntry.HadithLink) -> (arabic: String, english: String)? {
            narrations["\(link.slug):\(link.citation)"]
        }
        #else
        // An app without the hadith shelf reads the narration from HadithQuotes.json.deflate
        // (`HadithQuoteSource`), which carries the reminder links as well as the articles'.
        func narration(_ link: DailyReminderEntry.HadithLink) -> (arabic: String, english: String)? {
            guard let reference = HadithQuoteReference("\(link.slug):\(link.citation)"),
                  let text = HadithQuoteSource.read(reference) else { return nil }
            return (text.arabic, text.text)
        }
        #endif
        var fortress: HisnDuasStore.Library?
        var fortressAsked = false
        func words(_ text: String, _ span: ClosedRange<Int>) -> String {
            let tokens = text.split(whereSeparator: \.isWhitespace)
            guard span.lowerBound < tokens.count else { return "" }
            return tokens[span.lowerBound...min(span.upperBound, tokens.count - 1)].joined(separator: " ")
        }
        return entries.map { entry in
            var arabic = entry.arabic
            var english = entry.english
            // What `shortWords` indexes: the WHOLE translation (the narration's or the Fortress entry's)
            // when the card shows a slice of it, the card's own English otherwise. That is how
            // build_daily_reminders.py `shown_english` stores it and verify_tilawa_packs.py checks it;
            // cutting it from the slice instead put a fragment, or nothing, on 34 cards (2026-10-18).
            var headlineSource: String?
            if let link = entry.hadith, entry.arabicWords != nil || entry.englishWords != nil {
                if let text = narration(link) {
                    if let span = entry.arabicWords { arabic = words(text.arabic, span) }
                    if let span = entry.englishWords {
                        english = WordRange.tidiedSentence(words(text.english, span))
                        headlineSource = text.english
                    }
                }
            }
            if let duaID = entry.dua {
                if !fortressAsked {
                    fortressAsked = true
                    fortress = HisnDuasStore.shared.loaded()
                }
                if let dua = fortress?.entryByID[duaID] {
                    arabic = entry.arabicWords.map { words(dua.arabic, $0) } ?? dua.arabic
                    if let span = entry.englishWords {
                        english = WordRange.tidiedSentence(words(dua.translation, span))
                        headlineSource = dua.translation
                    }
                }
            }
            var resolved = arabic == entry.arabic && english == entry.english
                ? entry
                : entry.resolved(arabic: arabic, english: english)
            // The headline, cut from the English the card ends up showing (pack v3). A verse card's
            // English is not known until render time, so its headline is cut there instead.
            if entry.kind != .ayah, let span = entry.shortWords {
                let source = headlineSource ?? english
                // A range cut from a whole narration can open on its quote mark or end on a comma.
                if !source.isEmpty { resolved = resolved.resolved(short: WordRange.tidiedSentence(words(source, span))) }
            }
            return resolved
        }
    }
}

#if !HAS_QURAN
// MARK: - Cross-tab navigation (an app without the Quran)

// In an app with the Quran these live in the Quran module beside the Sunnah reminders
// (SunnahReminders.swift), which also publish a Quran target. Without it, the Adhan and Islam halves
// live here.

/// Where a Control Center control lands on the Adhan tab. `tab` is the tab itself (today's prayer
/// times, which is what the tab already opens on); `qibla` raises the compass sheet.
enum AdhanOpenTarget: Equatable {
    case tab
    case qibla
    /// "Pause for Today" on a prayer notification: the tab asks which notifications to pause.
    case pauseNotifications
    /// "Notification Settings" on a prayer notification.
    case notificationSettings
}

/// Where a Reminder of the Day card opens on the Islam tab.
enum IslamOpenTarget: Equatable {
    /// The Islam tab itself, nothing pushed: where About You lands someone who is there to learn,
    /// on the Start Here guide.
    case tab
    case duas
    case adhkar
    case names(Int?)
    /// A resource by its `IslamDestination` raw value ("zakahCalculator"): a shared link's landing.
    case resource(String)
    /// One page pushed on the tab: an article, a sunnah, a prophecy (a shared link's landing).
    case page(IslamLinkedPage)
}

/// A page a shared link opens on the Islam tab (AppLink.swift). The tab builds the screen from it.
enum IslamLinkedPage: Hashable {
    /// A Pillars & Beliefs, How-To or Proving Islam article, by its catalog id ("ShahadahView").
    case article(String)
    case sunnah(String)
    case prophecy(String)
    case prophetMiracle(String)
    /// A Miracles of the Quran article, by its slug.
    case miracle(String)
    /// A page of Tajweed Foundations, by its `TajweedTopic` raw value.
    case tajweed(String)
    /// A lesson of the Tajweed Course, by its id.
    case lesson(String)
    /// A lesson of the Grammar Course, by its `ArabicGrammarTopic` raw value.
    case grammar(String)
    /// A page of Grammar Foundations, by its `GrammarFoundation` raw value.
    case foundation(String)
    /// A letter's page in the Arabic Alphabet, by `LetterData.id`.
    case letter(Int)
    /// A page of the Arabic Alphabet or Arabic Practice, by its `ArabicTopic.id`.
    case arabicTopic(String)
}

/// A narration to open in its book on the Hadith tab: a study sheet's "Open in Book".
struct HadithOpenTarget: Equatable {
    let slug: String
    let idInBook: Int
}

/// Cross-tab navigation requests. A card's "Open" or a control has no view in hand; it drops the
/// target here, the tab view switches tabs on the publish, and the tab pushes and clears it.
/// `@Published` replays its value to a late subscriber, so a cold launch from a card still lands.
@MainActor
final class AppNavigation: ObservableObject {
    static let shared = AppNavigation()
    private init() {}

    /// The Adhan tab's pending destination. Only the Control Center controls set it (2026-10-07):
    /// `MainTabView` switches to the tab on the publish, and the tab opens the matching sheet and
    /// clears it, so a control reaches the SAME sheet a tile does rather than a second copy of it.
    @Published var pendingAdhan: AdhanOpenTarget?

    /// The Hadith tab's pending narration (a study sheet's "Open in Book"): MainTabView switches tabs,
    /// HadithView opens the book at it and clears it.
    @Published var pendingHadith: HadithOpenTarget?

    func openHadith(slug: String, idInBook: Int) {
        pendingHadith = HadithOpenTarget(slug: slug, idInBook: idInBook)
    }

    /// A hadith book to open at its chapter list, by slug (a shared link to the book itself):
    /// MainTabView switches tabs, HadithView pushes the book and clears it.
    @Published var pendingHadithBook: String?

    /// A tab to switch to, by `AppTab` raw value ("settings"), with nothing pushed: a shared link
    /// to the tab itself. MainTabView selects it and clears it.
    @Published var pendingTab: String?

    func openAdhan(_ target: AdhanOpenTarget) {
        pendingAdhan = target
    }

    /// The Islam tab's pending destination: MainTabView switches tabs, IslamView pushes and clears it.
    @Published var pendingIslam: IslamOpenTarget?

    func openIslam(_ target: IslamOpenTarget) {
        pendingIslam = target
    }
}
#endif

// MARK: - Today's card, resolved against the app's own daily picks

/// The card the Islam tab and the Today screen show. The corpus still decides the KIND of each day
/// (its six-day rotation is untouched); on the days it lands on a kind the app already has a daily
/// pick for, that pick IS the card (Abu, 2026-09-16: the card read "Dua of the day" over a dua that
/// was not the Dua of the Day on the Dua screen): a verse day shows the Ayah of the Day, a hadith
/// day the Hadith of the Day, a dua day the Fortress's Dua of the Day, a Name day the Name of Allah
/// the widget and the Today screen show. Sunnah and dhikr days keep the corpus, the only place those
/// live. While a pick's source is still loading the card holds off (a corpus card that swapped for
/// the real pick a moment later read as a glitch); a source that is unavailable for good (no hadith
/// collection on the device, a pack that failed) falls back to the corpus card, so there is always
/// something to show. The card follows its pick when that changes (a shuffle, the day turning over)
/// without re-rendering on every `Settings` publish: the section observes only `card`, which
/// changes only when the resolved card does.
@MainActor
final class DailyReminderResolver: ObservableObject {
    static let shared = DailyReminderResolver()

    /// Today's card, nil until the corpus has parsed.
    @Published private(set) var card: DailyReminderEntry?
    /// Whether `card` is one of the app's own daily picks rather than the corpus card (the Today
    /// screen, which shows every pick itself, leaves the card out then).
    @Published private(set) var isAppPick = false

    private enum Pick {
        case ready(DailyReminderEntry)
        /// The source is still loading: show nothing yet rather than the corpus card for a moment.
        case pending
        /// Nothing to pick from, for good: the corpus card.
        case unavailable
    }

    private var cancellables: Set<AnyCancellable> = []
    /// The Hadith of the Day's text, read off the main actor once per pick (the pack decompresses).
    #if HAS_HADITH
    private var hadithText: (key: String, arabic: String, english: String)?
    private var hadithTextInFlight: String?
    #endif
    private enum HisnLoad { case idle, loading, loaded, failed }
    private var hisnLoad: HisnLoad = .idle
    private var rolloverTimer: Timer?

    private init() {
        ObjectPublishCounter.attach(self, label: "DailyReminderResolver")
        let onMain = DispatchQueue.main
        DailyReminderStore.shared.$isLoaded.receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
        #if HAS_HADITH
        HadithStore.shared.$daily.receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
        #endif
        NamesViewModel.shared.$namesOfAllah.receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
        NamesDetailsStore.shared.readiness.$isLoaded.receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
        #if HAS_QURAN
        QuranData.shared.$loadState.receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
        #endif
        // The ayah shuffle, the Fajr rollover setting, a location that moves Fajr: all `Settings`
        // publishes. Throttled, and a resolve that lands on the same card publishes nothing, so
        // the prayer countdown's ticks cost a handful of lookups and an equality check each.
        Settings.shared.objectWillChange
            .throttle(for: .seconds(1), scheduler: onMain, latest: true)
            .sink { [weak self] in self?.resolveSoon() }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .receive(on: onMain)
            .sink { [weak self] _ in self?.resolveSoon() }.store(in: &cancellables)
    }

    /// `resolve` after the current turn: the sinks above fire from `objectWillChange` (before the
    /// value lands) and from non-isolated closures.
    nonisolated private func resolveSoon() {
        Task { @MainActor [weak self] in self?.resolve() }
    }

    func resolve() {
        guard let base = DailyReminderStore.shared.entryIfLoaded() else {
            publish(nil, appPick: false, syncWidget: false)
            return
        }
        let pick: Pick
        switch base.kind {
        #if HAS_QURAN
        case .ayah: pick = ayahOfTheDayCard()
        #else
        // No Quran tab here, so a verse day keeps the pack's own card (its words from the quote
        // pack, `texts(for:)`) rather than the reader's Ayah of the Day.
        case .ayah: pick = .unavailable
        #endif
        #if HAS_HADITH
        case .hadith: pick = hadithOfTheDayCard()
        #else
        // No Hadith tab here, so a hadith day keeps the pack's own card rather than the reader's
        // Hadith of the Day (`.unavailable` publishes `base`).
        case .hadith: pick = .unavailable
        #endif
        case .dua: pick = duaOfTheDayCard()
        case .name: pick = nameOfTheDayCard()
        case .sunnah, .dhikr: pick = .unavailable
        }
        switch pick {
        case .ready(let entry): publish(entry, appPick: true, syncWidget: true)
        case .pending: publish(nil, appPick: false, syncWidget: false)
        case .unavailable: publish(base, appPick: false, syncWidget: true)
        }
        armRolloverTimer()
    }

    /// `syncWidget` is off while a pick is pending: clearing the widget's card and writing it back a
    /// moment later would cost two timeline reloads per launch for nothing.
    private func publish(_ entry: DailyReminderEntry?, appPick: Bool, syncWidget: Bool) {
        if isAppPick != appPick { isAppPick = appPick }
        guard card != entry else { return }
        card = entry
        #if DEBUG
        // Headless verification: which card the day resolved to, and whether it is an app pick.
        NSLog("REMINDER day=%d kind=%@ id=%@ appPick=%d source=%@",
              Settings.shared.dailyDayIndex(), entry?.kind.rawValue ?? "-", entry?.id ?? "-",
              appPick ? 1 : 0, entry?.source ?? "-")
        #endif
        #if HAS_QURAN
        guard syncWidget else { return }
        DailyReminderStore.shared.writeResolvedWidgetCard(appPick ? entry : nil)
        #endif
    }

    /// One shot at the day's turn (plus a little), so a card left on screen overnight changes with
    /// the rest of the daily features. Re-armed after every resolve; a no-op when the date holds.
    private func armRolloverTimer() {
        let next = Settings.shared.nextDailyRollover().addingTimeInterval(2)
        if let rolloverTimer, abs(rolloverTimer.fireDate.timeIntervalSince(next)) < 1 { return }
        rolloverTimer?.invalidate()
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in self?.resolveSoon() }
        timer.tolerance = 30
        RunLoop.main.add(timer, forMode: .common)
        rolloverTimer = timer
    }

    // MARK: The four picks

    #if HAS_QURAN
    /// The Quran tab's Ayah of the Day (shuffle included); the text is read at render time.
    private func ayahOfTheDayCard() -> Pick {
        let quran = QuranData.shared
        guard let ref = Settings.shared.ayahOfTheDayReference(data: quran),
              let surah = quran.surah(ref.surahID),
              let ayah = quran.ayah(surah: ref.surahID, ayah: ref.ayahID) else {
            return quran.loadState == .failed ? .unavailable : .pending
        }
        return .ready(DailyReminderEntry(
            id: "ayah-of-the-day-\(ref.surahID)-\(ref.ayahID)", kind: .ayah,
            arabic: "", transliteration: nil,
            short: Settings.shared.otherMeaning(surah: ref.surahID, ayah: ref.ayahID)?.text ?? ayah.textEnglishSaheeh, english: "",
            source: "Quran \(ref.surahID):\(ref.ayahID) · \(surah.nameTransliteration)",
            target: "ayah:\(ref.surahID):\(ref.ayahID)", surah: ref.surahID, ayah: ref.ayahID,
            repeatCount: nil, hadith: nil))
    }
    #endif

    #if HAS_HADITH
    /// The Hadith tab's Hadith of the Day (shuffle included), once its text has been read off-main.
    private func hadithOfTheDayCard() -> Pick {
        let store = HadithStore.shared
        // A pick resolved for an earlier day is not today's: with the app left open across the
        // rollover the store still held yesterday's hadith, and the card showed it as today's until
        // the Hadith tab was next opened. Ask for today's and wait (the store's publish re-resolves).
        guard store.isDailyResolved else {
            store.prepareDailyHadith()
            return .pending
        }
        guard let pick = store.daily else { return .unavailable }
        let key = "\(pick.book.slug)|\(pick.hadith.idInBook)"
        guard let text = hadithText, text.key == key else {
            fetchHadithText(pick, key: key)
            return .pending
        }
        return .ready(DailyReminderEntry(
            id: "hadith-of-the-day-\(pick.book.slug)-\(pick.hadith.idInBook)", kind: .hadith,
            arabic: text.arabic, transliteration: nil,
            short: text.english, english: text.english,
            source: "\(pick.book.englishTitle) \(pick.hadith.displayNumber)", target: "hadith",
            surah: nil, ayah: nil, repeatCount: nil,
            hadith: DailyReminderEntry.HadithLink.row(pick.hadith, in: pick.book)))
    }

    private func fetchHadithText(_ pick: HadithStore.DailyPick, key: String) {
        guard hadithTextInFlight != key else { return }
        hadithTextInFlight = key
        let hadith = pick.hadith
        Task { [weak self] in
            // The pack decompresses to read a narration: never on the main actor (the store's rule).
            let strings = await Task.detached(priority: .userInitiated) { hadith.allText }.value
            guard let self else { return }
            self.hadithTextInFlight = nil
            self.hadithText = (key, strings.arabic, strings.text)
            self.resolve()
        }
    }
    #endif

    /// The Dua screen's Dua of the Day, from the Fortress of the Muslim.
    private func duaOfTheDayCard() -> Pick {
        let store = HisnDuasStore.shared
        guard let library = store.libraryIfLoaded else {
            kickHisnLoad()
            return hisnLoad == .failed ? .unavailable : .pending
        }
        guard let dua = store.duaOfTheDay() else { return .unavailable }
        let category = library.categories.first { $0.id == dua.categoryID }?.label
        let source = [category, dua.reference.isEmpty ? nil : dua.reference].compactMap { $0 }.joined(separator: " · ")
        return .ready(DailyReminderEntry(
            id: "dua-of-the-day-\(dua.id)", kind: .dua,
            // The words said, where the book gives the dua inside its narration (2026-12-01).
            arabic: dua.saidArabic,
            transliteration: dua.saidTransliteration.isEmpty ? nil : dua.saidTransliteration,
            short: dua.saidTranslation, english: dua.saidTranslation,
            source: source.isEmpty ? dua.title : source, target: "duas",
            surah: nil, ayah: nil,
            repeatCount: dua.repeatCount > 1 ? dua.repeatCount : nil, hadith: nil))
    }

    private func kickHisnLoad() {
        guard hisnLoad == .idle else { return }
        guard HisnDuasStore.isBundled else {
            hisnLoad = .failed
            return
        }
        hisnLoad = .loading
        Task { [weak self] in
            let loaded = await Task.detached(priority: .utility) { HisnDuasStore.shared.loaded() != nil }.value
            guard let self else { return }
            self.hisnLoad = loaded ? .loaded : .failed
            self.resolve()
        }
    }

    /// The Name of Allah the Name widget and the Today screen show: the same walk through the 99
    /// on the shared day counter, with the depth pack's living line under it once that has parsed.
    private func nameOfTheDayCard() -> Pick {
        let names = NamesViewModel.shared
        let all = names.namesOfAllah
        guard !all.isEmpty else { return names.loadState == .failed ? .unavailable : .pending }
        let index = Settings.shared.dailyDayIndex()
        let name = all[((index % all.count) + all.count) % all.count]
        let details = NamesDetailsStore.shared
        var living = ""
        var theme: String?
        if details.readiness.isLoaded, let depth = details.detail(name.number) {
            living = depth.living
            theme = details.themeLabel(depth.theme)
        } else {
            details.prewarm()
        }
        let source = ["Name \(name.number) of 99", theme].compactMap { $0 }.joined(separator: " · ")
        return .ready(DailyReminderEntry(
            id: "name-of-the-day-\(name.number)", kind: .name,
            arabic: name.displayArabicName.replacingOccurrences(of: "\n", with: " "),
            transliteration: "\(name.transliteration) · \(name.meaning)",
            short: "\(name.transliteration): \(name.meaning)",
            english: living.isEmpty ? name.meaning : living,
            source: source, target: "names:\(name.number)",
            surah: nil, ayah: nil, repeatCount: nil, hadith: nil))
    }
}

// MARK: - Saved reflections

/// A daily card the reader chose to keep: the text as it read that day, with where it came from.
struct SavedReflection: Codable, Identifiable, Equatable {
    let id: String
    /// "<kind>:<source id>", so a card is kept at most once.
    let key: String
    let kind: String
    let arabic: String
    let english: String
    var transliteration: String? = nil
    let source: String
    var target: String? = nil
    var surah: Int? = nil
    var ayah: Int? = nil
    /// The narration a hadith card cites (its book slug and citation), so the kept copy still opens
    /// it. Absent on rows kept before 2026-09-07, which decode without it.
    var hadithSlug: String? = nil
    var hadithCitation: String? = nil
    let savedAt: Date

    static func key(kind: String, sourceID: String) -> String { "\(kind):\(sourceID)" }

    var hadithLink: DailyReminderEntry.HadithLink? {
        guard let hadithSlug, let hadithCitation else { return nil }
        return DailyReminderEntry.HadithLink(slug: hadithSlug, citation: hadithCitation)
    }

    var kindLabel: String {
        DailyReminderEntry.Kind(rawValue: kind)?.label ?? kind.capitalized
    }

    /// `source` as the reader sees it (`ReminderSource.display`). DISPLAY only.
    var displaySource: String {
        ReminderSource.display(source, kind: kind, surah: surah, ayah: ayah, hadithSlug: hadithSlug, target: target)
    }
}

/// A card's `source` is English data, written the way it always was ("Qur'an 2:255 · Al-Baqarah",
/// "Sahih al-Bukhari 1", "Name 7 of 99 · Mercy"): a kept card saves it to reflections.json, which the
/// iCloud backup merges and the Saved Reflections search reads. This is the line the reader sees,
/// rebuilt in the interface's language from what the card knows: the surah by its number, the book
/// by its slug, the Name by its target, the Fortress chapter by its English label.
enum ReminderSource {
    static func display(_ stored: String, kind: String, surah: Int?, ayah: Int?, hadithSlug: String?, target: String?) -> String {
        switch DailyReminderEntry.Kind(rawValue: kind) {
        case .ayah:
            #if HAS_QURAN
            if let surah, let ayah {
                let prefix = "Quran \(surah):\(ayah) · "
                if stored.hasPrefix(prefix) {
                    let name = Surah.displayName(id: surah, stored: String(stored.dropFirst(prefix.count)))
                    return String(localized: "Quran \(surah):\(ayah) · \(name)")
                }
            }
            #endif
            break
        case .hadith:
            #if HAS_HADITH
            if let hadithSlug { return HadithCatalogBook.displayReference(stored: stored, slug: hadithSlug) }
            #endif
            break
        case .name:
            if let target, target.hasPrefix("names:"), let number = Int(target.dropFirst("names:".count)) {
                let prefix = "Name \(number) of 99"
                if stored.hasPrefix(prefix) {
                    let rest = stored.dropFirst(prefix.count).components(separatedBy: " · ").filter { !$0.isEmpty }
                    return ([String(localized: "Name \(number) of 99")] + rest.map(\.localizedDisplay)).joined(separator: " · ")
                }
            }
        case .dua:
            // The Fortress chapter by its English label, once the pack is in memory; any other part
            // (the reference, a title) through the catalog, itself when the catalog has no entry.
            let chapters = HisnDuasStore.shared.libraryIfLoaded?.categories ?? []
            return stored.components(separatedBy: " · ").map { part in
                chapters.first { $0.label == part }?.displayLabel ?? part.localizedDisplay
            }.joined(separator: " · ")
        default:
            break
        }
        return stored.localizedDisplay
    }
}

final class SavedReflectionsStore: ObservableObject {
    static let shared = SavedReflectionsStore()

    @Published private(set) var items: [SavedReflection] = []
    private var keys: Set<String> = []
    private static let fileName = "reflections.json"
    private var storageObserver: StoredContentObserver?

    /// The file's writes, in order (see `ActivityLog.ioQueue`): a restore waits here for a save
    /// already on its way, so it can never land on top of the restored file.
    private static let ioQueue = DispatchQueue(label: "SavedReflectionsStore.io", qos: .utility)

    private init() {
        ObjectPublishCounter.attach(self, label: "SavedReflectionsStore")
        storageObserver = StoredContentObserver(
            flush: { SavedReflectionsStore.ioQueue.sync {} },
            reload: { SavedReflectionsStore.shared.reloadFromStorage() }
        )
        // Never overwritten on a failed decode: an unreadable entry is dropped with the file copied
        // aside, an unreadable file is moved aside (`UserDataRescue`).
        guard let url = Self.fileURL, let decoded = UserDataRescue.loadList(SavedReflection.self, file: url) else { return }
        items = decoded
        keys = Set(decoded.map(\.key))
    }

    /// The file changed underneath this object (a restore): read it again, the key index with it.
    private func reloadFromStorage() {
        Self.ioQueue.sync {}
        let decoded = Self.fileURL.flatMap { UserDataRescue.loadList(SavedReflection.self, file: $0) } ?? []
        items = decoded
        keys = Set(decoded.map(\.key))
    }

    func has(_ key: String) -> Bool { keys.contains(key) }

    /// Keeps the draft, or drops the kept copy when it is already there. Returns whether it is now kept.
    @discardableResult
    func toggle(_ draft: SavedReflection) -> Bool {
        if keys.contains(draft.key) {
            items.removeAll { $0.key == draft.key }
            keys.remove(draft.key)
            save()
            return false
        }
        items.insert(draft, at: 0)
        keys.insert(draft.key)
        save()
        return true
    }

    func remove(id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        keys.remove(items[index].key)
        items.remove(at: index)
        save()
    }

    #if os(iOS)
    /// `remove`, with the card offered back for a few seconds.
    @MainActor
    func removeWithUndo(id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items[index]
        remove(id: id)
        AppNotice.shared.removed(String(localized: "Reflection removed")) { [weak self] in
            self?.restore(item, at: index)
        }
    }
    #endif

    /// A removed card back where it was. Nothing, when it has been kept again since.
    func restore(_ item: SavedReflection, at index: Int) {
        guard !keys.contains(item.key) else { return }
        items.insert(item, at: min(index, items.count))
        keys.insert(item.key)
        save()
    }

    private static var fileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(fileName, isDirectory: false)
    }

    private func save() {
        guard let url = Self.fileURL else { return }
        let snapshot = items
        Self.ioQueue.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}

extension DailyReminderEntry {
    var reflectionKey: String { SavedReflection.key(kind: kind.rawValue, sourceID: id) }

    /// `source` as the reader sees it (`ReminderSource.display`). DISPLAY only: the kept copy and
    /// the logs keep `source`.
    var displaySource: String {
        ReminderSource.display(source, kind: kind.rawValue, surah: surah, ayah: ayah, hadithSlug: hadith?.slug, target: target)
    }

    func reflectionDraft(arabic: String, english: String) -> SavedReflection {
        SavedReflection(id: UUID().uuidString, key: reflectionKey, kind: kind.rawValue,
                        arabic: arabic, english: english, transliteration: transliteration,
                        source: source, target: target, surah: surah, ayah: ayah,
                        hadithSlug: hadith?.slug, hadithCitation: hadith?.citation, savedAt: Date())
    }
}

// MARK: - The card

/// The Reminder of the Day card at the top of the Islam tab: the kind as an eyebrow, the text, the
/// source, and the two things to do with it (open where it lives, keep it). It is mounted in the
/// Islam root from launch, so it reads its accent and faces from the appearance snapshot and
/// observes only the reflections store (a publish per Save): observing `Settings` re-rendered it on
/// every publish (a location tick, a countdown), and observing `QuranData` on every load step.
/// A card, never a sheet: the once-a-day sheet clipped the card and covered the landing tab, so it
/// was removed (Abu, 2026-09-12).
struct ReminderOfTheDayCard: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var reflections = SavedReflectionsStore.shared

    let entry: DailyReminderEntry
    /// The Today pill in the header; off inside the Today screen itself, which hosts this card.
    var showsHubDoor: Bool = true
    /// Which header pill was tapped, owned by the HOST List, which carries the one destination
    /// (`reminderCardDestination`). The destination used to sit on this card, a row inside a lazy
    /// List: SwiftUI faulted "Do not put a navigation destination modifier inside a lazy container",
    /// and a resolver publish that re-keyed the card (the daily rollover) popped the pushed Saved
    /// Reflections or Today screen by itself (Quality Guide G2).
    @Binding var openDoor: HeaderDoor?

    /// Which header pill was tapped. One piece of state driving ONE destination - see the note in
    /// the header above.
    enum HeaderDoor: String, Identifiable, Hashable {
        case reflections, hub
        var id: String { rawValue }
    }

    private var accent: Color { appearance.accent }

    #if !HAS_QURAN
    /// Flips once the quote pack has been read, so a verse card drawn before it redraws with its
    /// words (`DailyReminderStore.texts(for:)` reads the pack in an app without the Quran).
    @State private var quotesRead = false
    #endif

    var body: some View {
        let _ = RenderCounter.hit("ReminderOfTheDayCard")
        #if !HAS_QURAN
        let _ = quotesRead
        #endif
        let texts = DailyReminderStore.shared.texts(for: entry)
        let target = DailyReminderTarget(encoded: entry.target)
        let kept = reflections.has(entry.reflectionKey)

        VStack(alignment: .leading, spacing: 10) {
            // "REMINDER OF THE DAY" and the two pills are the SECTION HEADER now
            // (`ReminderOfTheDayHeader`); what stays here is which KIND of reminder today's is,
            // which the header does not say.
            HStack(spacing: 8) {
                AccentIconChip(systemImage: entry.kind.symbol, size: 26)
                Text(entry.kind.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(accent)
                Spacer(minLength: 8)
            }

            // A step smaller all round (Abu, 2026-09-16: the Arabic "a little smaller", the English
            // "too big"): 21 pt Arabic, footnote English, caption transliteration.
            if !texts.arabic.isEmpty {
                DailyReminderArabicText(text: texts.arabic, isQuran: entry.isQuranArabic, size: 21)
            }

            if let transliteration = entry.transliteration, !transliteration.isEmpty {
                Text(transliteration)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }

            if !texts.english.isEmpty {
                Text(texts.english)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: texts.english)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let repeatCount = entry.repeatCount, repeatCount > 1 {
                    Text("\(repeatCount)×")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(accent.opacity(0.12)))
                }
                // Never clipped: the Fortress's references run to a paragraph, and the grading at
                // the end of it is the part worth reading (Abu, 2026-09-16: "the grading is cut off").
                Text(entry.displaySource.articleDisplayDigits)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 16) {
                #if HAS_HADITH
                if let link = entry.hadith {
                    // In its book on the Hadith tab, as a verse's card opens its ayah in the Quran
                    // tab (Abu, 2026-11-24: "consistency for what opening an ayah or Hadith looks
                    // like"); it used to open in a sheet over the card.
                    Button {
                        Settings.shared.hapticFeedback()
                        AppLinkRouter.open(link.appLink)
                    } label: {
                        Label(OpenInTab.hadithTitle, systemImage: OpenInTab.hadithSymbol)
                    }
                    .buttonStyle(.plain)
                } else if let target {
                    Button {
                        Settings.shared.hapticFeedback()
                        target.open()
                    } label: {
                        Label(target.buttonLabel, systemImage: target.buttonSymbol)
                    }
                    .buttonStyle(.plain)
                }
                #else
                if let target {
                    Button {
                        Settings.shared.hapticFeedback()
                        target.open()
                    } label: {
                        Label(target.buttonLabel, systemImage: target.buttonSymbol)
                    }
                    .buttonStyle(.plain)
                }
                #endif

                Button {
                    Settings.shared.hapticFeedback()
                    if reflections.toggle(entry.reflectionDraft(arabic: texts.arabic, english: texts.english)) {
                        SaveMoment.note(.reflection(entry.reflectionKey))
                    }
                } label: {
                    Label {
                        Text(kept ? String(localized: "Saved") : String(localized: "Save"))
                    } icon: {
                        Image(systemName: kept ? "bookmark.fill" : "bookmark")
                            .confirmPulse(.reflection(entry.reflectionKey), isOn: kept, color: accent)
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(accent)
            .padding(.top, 2)
        }
        .padding(.vertical, 6)
        #if !HAS_QURAN
        .task {
            guard entry.kind == .ayah, !quotesRead else { return }
            await QuranQuoteSource.waitUntilReady()
            quotesRead = true
        }
        #endif
    }
}

extension View {
    /// The ONE destination the Reminder of the Day card's two header pills share, on the host List.
    func reminderCardDestination(_ openDoor: Binding<ReminderOfTheDayCard.HeaderDoor?>) -> some View {
        pushDestination(isPresented: Binding(
            get: { openDoor.wrappedValue != nil },
            set: { if !$0 { openDoor.wrappedValue = nil } }
        )) {
            switch openDoor.wrappedValue {
            case .reflections: SavedReflectionsView()
            case .hub:         DailyHubView()
            case .none:        EmptyView()
            }
        }
    }
}

extension DailyReminderEntry.HadithLink: Identifiable {
    var id: String { "\(slug):\(citation)" }
}

/// Arabic in the face the text deserves: the reader's Quran face for a verse, the Islam tab's face
/// for a narration or a dua, both from the appearance snapshot (`Font.arabic` maps the system face
/// name to the rounded system font, as the old `useFontArabic` branch did).
struct DailyReminderArabicText: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let isQuran: Bool
    var size: CGFloat = 24

    var body: some View {
        Group {
            if isQuran {
                Text(appearance.cleanArabicText ? text.removingArabicDiacriticsAndSigns : text)
                    .font(Font.arabic(appearance.quranArabicFontName, size: size))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
            } else {
                Text.islamArabic(text, highlightAllah: appearance.highlightAllahIslam)
                    .font(Font.arabic(appearance.islamArabicFontName, size: size))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            }
        }
        .multilineTextAlignment(.trailing)
        .lineSpacing(6)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .fixedSize(horizontal: false, vertical: true)
        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The Islam tab's top section: today's card once the corpus has parsed and the day's pick has
/// resolved (`DailyReminderResolver`; the parse is kicked at app init), nothing at all until then
/// and nothing when the pack is missing.
struct ReminderOfTheDaySection: View {
    @ObservedObject private var resolver = DailyReminderResolver.shared
    /// See `ReminderOfTheDayCard.showsHubDoor`.
    var showsHubDoor: Bool = true
    /// The Today screen shows every daily pick itself, so a card that IS one of them stays off it.
    var hidesAppPicks: Bool = false
    /// The card's header door, owned by the host List (`reminderCardDestination`).
    @Binding var openDoor: ReminderOfTheDayCard.HeaderDoor?

    var body: some View {
        if let entry = resolver.card, !(hidesAppPicks && resolver.isAppPick) {
            // The title and its pills are the SECTION HEADER, not a row inside the card (Abu,
            // 2026-10-04): every other section on the Islam tab announces itself that way, and the
            // card carried its own heading only because it was dropped into a headerless Section.
            // `AdaptiveSectionHeader` rather than `SectionPillHeader` for the Hadith tab's reason:
            // the pills are stateful buttons, which the pill header has no slot for.
            Section(header:
                ReminderOfTheDayHeader(entry: entry, showsHubDoor: showsHubDoor, openDoor: $openDoor)
            ) {
                ReminderOfTheDayCard(entry: entry, showsHubDoor: showsHubDoor, openDoor: $openDoor)
            }
        }
    }
}

/// "REMINDER OF THE DAY" and its two pills, as the host Section's header. Lifted out of
/// `ReminderOfTheDayCard` so the card is only the reminder itself; the pills still write the host
/// List's `openDoor` (see the note on `ReminderOfTheDayCard.openDoor` for why the destination
/// cannot live down here).
private struct ReminderOfTheDayHeader: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var reflections = SavedReflectionsStore.shared

    let entry: DailyReminderEntry
    let showsHubDoor: Bool
    @Binding var openDoor: ReminderOfTheDayCard.HeaderDoor?

    var body: some View {
        AdaptiveSectionHeader {
            HStack(spacing: 8) {
                // The header's gray, like its title: the day's pick, not one of yours
                // (`SectionIconHeader.accentTitle`'s rule).
                Image(systemName: entry.kind.symbol)
                    .accessibilityHidden(true)

                Text("REMINDER OF THE DAY")
                    .accessibilityAddTraits(.isHeader)
            }
        } controls: {
            if !reflections.items.isEmpty {
                Button {
                    Settings.shared.hapticFeedback()
                    openDoor = .reflections
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "bookmark.fill")
                        Text("\(reflections.items.count)")
                            .monospacedDigit()
                            .hiddenInSimple(.sectionCounts)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(appearance.accent.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            if showsHubDoor {
                Button {
                    Settings.shared.hapticFeedback()
                    openDoor = .hub
                } label: {
                    DailyHubDoorLabel()
                }
                .buttonStyle(.plain)
                .hiddenInSimple(.cardTodayPills)
            }
        }
    }
}

// MARK: - Saved reflections screen

struct SavedReflectionsView: View {
    @ObservedObject private var reflections = SavedReflectionsStore.shared
    @State private var searchText = ""
    @State private var barsCollapsed = false

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every term has to hit the kept card's Latin text (translation, transliteration, source, kind;
    /// folded, so "dua" finds "du'a"), or the whole query its Arabic, by the letters
    /// (`RemembranceSearch`). The list is user-grown and short, so the keys are folded per search rather
    /// than indexed.
    private var results: [SavedReflection] {
        let terms = LatinSpelling.terms(of: query)
        guard !terms.isEmpty else { return [] }
        let spellings = RemembranceSearch.spellings(of: query)
        let matched = reflections.items.filter { item in
            if !item.arabic.isEmpty, RemembranceSearch.blob(item.arabic).containsAny(of: spellings) { return true }
            let key = [item.english, item.transliteration ?? "", item.source, item.kindLabel]
                .joined(separator: " ").foldedForLatinSearch
            return terms.allSatisfy { key.containsAny(of: $0) }
        }
        return SearchRank.sorted(matched, by: query) { [$0.english, $0.transliteration ?? "", $0.source] }
    }

    var body: some View {
        let _ = RenderCounter.hit("SavedReflectionsView")
        List {
            if reflections.items.isEmpty {
                Section {
                    EmptyStateView(message: Text("Tap Save on a Reminder of the Day to keep it here, with its source."),
                                   symbol: "bookmark", title: Text("Nothing kept yet"), size: .page)
                }
                .themedListRowBackground()
            } else if query.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "SAVED REFLECTIONS"), count: reflections.items.count, accentTitle: true)) {
                    ForEach(reflections.items) { item in
                        keptRow(item)
                    }
                }
                .themedListRowBackground()
            } else {
                // The same rows, swipe to remove and all: a result is still the kept card.
                let matches = results
                if matches.isEmpty {
                    Section {
                        EmptyStateView("No reflections match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                    }
                    .themedListRowBackground()
                } else {
                    Section(header: SectionPillHeader(title: String(localized: "REFLECTIONS"), count: matches.count)) {
                        ForEach(matches) { item in
                            keptRow(item)
                        }
                    }
                    .themedListRowBackground()
                }
            }
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Saved Reflections")
        .navigationBarTitleDisplayMode(.inline)
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            // No bar over "Nothing kept yet": there is nothing to search.
            if !reflections.items.isEmpty {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                          placeholder: String(localized: "Search reflections"))
                    .minimizedBarStyle(barsCollapsed)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
        }
    }

    /// A kept card's row with its swipe to remove, shared by the full list and the search results.
    private func keptRow(_ item: SavedReflection) -> some View {
        savedRow(item)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    reflections.removeWithUndo(id: item.id)
                } label: {
                    Label("Remove", systemImage: "trash")
                }
            }
    }

    private func savedRow(_ item: SavedReflection) -> SavedReflectionRow {
        #if HAS_HADITH
        SavedReflectionRow(item: item) { link in AppLinkRouter.open(link.appLink) }
        #else
        SavedReflectionRow(item: item)
        #endif
    }
}

private struct SavedReflectionRow: View {
    @Environment(\.appearance) private var appearance
    let item: SavedReflection
    #if HAS_HADITH
    /// Opens the narration a kept hadith card cites, in its book on the Hadith tab.
    let onOpenHadith: (DailyReminderEntry.HadithLink) -> Void
    #endif

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    var body: some View {
        let target = DailyReminderTarget(encoded: item.target)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.kindLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                Spacer()
                Text(Self.dateFormatter.string(from: item.savedAt))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            if !item.arabic.isEmpty {
                DailyReminderArabicText(text: item.arabic, isQuran: item.kind == "ayah", size: 22)
            }
            if let transliteration = item.transliteration, !transliteration.isEmpty {
                Text(transliteration)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
            if !item.english.isEmpty {
                // The meaning is in whichever language it was saved in: an Urdu one runs right to left, as
                // on the card it was saved from (2026-12-25).
                Text(item.english)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: item.english)
            }
            Text(item.displaySource.articleDisplayDigits)
                .font(.caption2)
                .foregroundStyle(.secondary)
            #if HAS_HADITH
            if let link = item.hadithLink {
                Button {
                    Settings.shared.hapticFeedback()
                    onOpenHadith(link)
                } label: {
                    Label(OpenInTab.hadithTitle, systemImage: OpenInTab.hadithSymbol)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                }
                .buttonStyle(.plain)
            } else if let target, item.kind != "hadith" {
                Button {
                    Settings.shared.hapticFeedback()
                    target.open()
                } label: {
                    Label(target.buttonLabel, systemImage: target.buttonSymbol)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                }
                .buttonStyle(.plain)
            }
            #else
            if let target, item.kind != "hadith" {
                Button {
                    Settings.shared.hapticFeedback()
                    target.open()
                } label: {
                    Label(target.buttonLabel, systemImage: target.buttonSymbol)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                }
                .buttonStyle(.plain)
            }
            #endif
        }
        .padding(.vertical, 4)
    }
}

#endif

extension Settings {
    /// What follows the "Turn Over at Fajr" switch, from whichever screen flipped it: the Ayah of
    /// the Day card and the daily widgets' blob are both stamped with the day they were built for,
    /// and the day just changed its boundary. (Only the Quran settings page did this; flipped from
    /// the Islam settings or a help door, the widgets kept the old boundary until the next day.)
    func dailyRolloverSwitchChanged() {
        #if HAS_QURAN
        refreshQuranWidgets(.ayahOfTheDay)
        DailyReminderStore.shared.refreshWidgets(force: true)
        #endif
    }
}
