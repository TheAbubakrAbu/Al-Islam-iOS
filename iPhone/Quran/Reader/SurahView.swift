import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit

/// A slim capsule progress bar. Shared so the mushaf page footer and the list-mode floating header draw the
/// same indicator: both are answering "how far through this are you", and they should look identical.
struct TrackedBar: View {
    let fraction: CGFloat
    let height: CGFloat
    let color: Color
    /// Which edge the fill grows FROM. Opt-in (default leading, i.e. left-to-right) because every list-mode
    /// and Hadith caller reads left-to-right; only the mushaf footer flips it, where the whole page - and so
    /// the whole sense of "forward" - runs right-to-left.
    var rightToLeft: Bool = false

    /// `.leading` / `.trailing` follow the interface: in the Arabic interface `.trailing` is the LEFT
    /// edge, which grew the mushaf's bars from the wrong side. `rightToLeft` means the physical right.
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        let fillEdge: Alignment = rightToLeft
            ? (layoutDirection == .rightToLeft ? .leading : .trailing)
            : .leading
        return GeometryReader { geo in
            Capsule()
                .fill(color.opacity(0.20))
                .overlay(alignment: fillEdge) {
                    Capsule()
                        .fill(color)
                        .frame(width: max(geo.size.width * clamped, clamped > 0 ? height : 0))
                }
        }
        .frame(height: height)
        .allowsHitTesting(false)
    }
}
#endif

/// An ayah singled out for attention across both reading modes (list and mushaf page). Distinct from the
/// player's own reciting tint - this is the "you opened / tapped / landed on this ayah" mark.
/// Hashable as well as Equatable: multi-select stores these in a `Set`, because a page-mode selection has to
/// survive page turns and can straddle two surahs (a page routinely holds the end of one and the start of
/// the next), so an ayah id on its own can't identify what was picked.
/// The in-surah "Search In" lane's folded text per ayah: the English pair or the transliteration
/// pair, the same strings on every pass (they depend on no setting). The filter folded both texts of
/// every ayah on every body pass, about five times per ayah advance during playback (Quality Guide
/// F10). Main-thread only, like the filter. Bounded by the Quran itself (6,236 ayahs, two lanes).
enum SurahLaneBlobs {
    private static var blobs: [Int: String] = [:]
    /// The translation in another language the blobs were made with (`quranTranslationStamp`).
    private static var stamp = ""

    static func blob(surahID: Int, ayah: Ayah, translation: Bool) -> String {
        let settings = Settings.shared
        let made = settings.quranTranslationStamp + "|" + (settings.displayQiraahForArabic ?? "")
        if stamp != made {
            stamp = made
            blobs = [:]
        }
        let key = (surahID * 1000 + ayah.id) * 2 + (translation ? 1 : 0)
        if let hit = blobs[key] { return hit }
        // The Hafs ayahs this one holds: their meaning and transliteration are its own.
        let blob = QuranData.latinAyahs(for: ayah, surahID: surahID, displayQiraah: settings.displayQiraahForArabic).map { ayah in
            let other = translation ? settings.otherMeaning(surah: surahID, ayah: ayah.id) : nil
            return translation
                ? settings.cleanSearch(ayah.textEnglishSaheeh) + " " + settings.cleanSearch(ayah.textEnglishMustafa)
                    + (other.map { " " + settings.cleanSearch(QuranTranslationText.withoutNoteMarks($0.text)) } ?? "")
                : settings.transliterationSearchLanes(ayah.textTransliteration)
        }.joined(separator: " ")
        blobs[key] = blob
        return blob
    }
}

struct HighlightedAyahRef: Equatable, Hashable {
    let surahID: Int
    let ayahID: Int
}

/// One ayah's own display choices, on top of the app's Quran settings (Abu, 2026-09-05: "change just one
/// ayah ... beginner mode, tajweed on or off, remove tashkeel, remove dots ... many can be selected at the
/// same time"). Every field is three-state: nil follows the app setting, true / false pins THIS ayah
/// whatever the setting says - so one ayah can drop its tajweed colors while the rest keep them, or
/// gain beginner spacing while the global switch stays off.
struct AyahDisplayOverride: Equatable, Hashable, Sendable {
    var beginner: Bool? = nil
    var tajweed: Bool? = nil
    var hideTashkeel: Bool? = nil
    var hideDots: Bool? = nil
    var highlightAllah: Bool? = nil
    /// The inline study layout (meaning under every word). List mode only: a composed mushaf page has
    /// no room for glosses, so the page reader ignores it.
    var wordByWord: Bool? = nil

    static let none = AyahDisplayOverride()

    var isEmpty: Bool { self == .none }

    subscript(option: AyahDisplayOption) -> Bool? {
        get {
            switch option {
            case .beginner:       return beginner
            case .tajweed:        return tajweed
            case .hideTashkeel:   return hideTashkeel
            case .hideDots:       return hideDots
            case .highlightAllah: return highlightAllah
            case .wordByWord:     return wordByWord
            }
        }
        set {
            switch option {
            case .beginner:       beginner = newValue
            case .tajweed:        tajweed = newValue
            case .hideTashkeel:   hideTashkeel = newValue
            case .hideDots:       hideDots = newValue
            case .highlightAllah: highlightAllah = newValue
            case .wordByWord:     wordByWord = newValue
            }
        }
    }

    /// One character per option, in `AyahDisplayOption.allCases` order: "-" follows the app, "1" / "0"
    /// pinned. Cache keys fold this in.
    var code: String {
        String(AyahDisplayOption.allCases.map { option -> Character in
            switch self[option] {
            case nil:    return "-"
            case true?:  return "1"
            case false?: return "0"
            }
        })
    }

    /// The same digest over the options that MOVE glyphs (beginner spacing, tashkeel, dots) - the
    /// mushaf fit key wants only those; colors repaint without relayout.
    var layoutCode: String {
        String(AyahDisplayOption.allCases.map { option -> Character in
            guard option.movesGlyphs else { return "-" }
            switch self[option] {
            case nil:    return "-"
            case true?:  return "1"
            case false?: return "0"
            }
        })
    }

    /// The choices this ayah actually renders with: every pin applied over the app settings. Dots
    /// and tashkeel are independent, as on the settings screen since 2026-09-11 ("dots hidden,
    /// tashkeel shown" is the early-manuscript reading the option exists for).
    @MainActor
    func resolved(_ settings: Settings) -> AyahDisplayChoices {
        AyahDisplayChoices(
            beginner: beginner ?? settings.beginnerMode,
            tajweed: tajweed ?? settings.showTajweedColors,
            hideTashkeel: hideTashkeel ?? settings.cleanArabicText,
            hideDots: hideDots ?? settings.removeArabicDots,
            highlightAllah: highlightAllah ?? settings.highlightAllahNames,
            wordByWord: wordByWord ?? settings.wordByWordInline
        )
    }
}

/// An ayah's effective display choices (see `AyahDisplayOverride.resolved`).
struct AyahDisplayChoices: Equatable, Sendable {
    var beginner: Bool
    var tajweed: Bool
    var hideTashkeel: Bool
    var hideDots: Bool
    var highlightAllah: Bool
    var wordByWord: Bool

    subscript(option: AyahDisplayOption) -> Bool {
        switch option {
        case .beginner:       return beginner
        case .tajweed:        return tajweed
        case .hideTashkeel:   return hideTashkeel
        case .hideDots:       return hideDots
        case .highlightAllah: return highlightAllah
        case .wordByWord:     return wordByWord
        }
    }
}

/// The settings an ayah can pin for itself, in the order the "Apply Settings" menu lists them.
enum AyahDisplayOption: CaseIterable, Hashable, Sendable {
    case beginner, tajweed, hideTashkeel, hideDots, highlightAllah, wordByWord

    var title: String {
        switch self {
        case .beginner:       return String(localized: "Beginner Mode")
        case .tajweed:        return String(localized: "Tajweed Colors")
        case .hideTashkeel:   return String(localized: "Hide Tashkeel")
        case .hideDots:       return String(localized: "Hide Dots")
        case .highlightAllah: return String(localized: "Highlight Allah")
        case .wordByWord:     return String(localized: "Word by Word")
        }
    }

    var systemImage: String {
        switch self {
        case .beginner:       return "textformat.size.ar"
        case .tajweed:        return "paintpalette"
        case .hideTashkeel:   return "character.textbox.ar"
        case .hideDots:       return "circle.dotted"
        case .highlightAllah: return "paintbrush.pointed"
        case .wordByWord:     return "text.word.spacing"
        }
    }

    /// Whether the option changes the SHAPE of the text (and so the mushaf page's fit), not just its colors.
    var movesGlyphs: Bool {
        switch self {
        case .beginner, .hideTashkeel, .hideDots: return true
        case .tajweed, .highlightAllah, .wordByWord: return false
        }
    }

    /// The letter the DEBUG "-ayahDisplay" seed spells this option with.
    var seedLetter: Character {
        switch self {
        case .beginner:       return "b"
        case .tajweed:        return "t"
        case .hideTashkeel:   return "c"
        case .hideDots:       return "d"
        case .highlightAllah: return "h"
        case .wordByWord:     return "w"
        }
    }

    /// What the app setting says for this option.
    @MainActor
    func appValue(_ settings: Settings) -> Bool {
        switch self {
        case .beginner:       return settings.beginnerMode
        case .tajweed:        return settings.showTajweedColors
        case .hideTashkeel:   return settings.cleanArabicText
        case .hideDots:       return settings.removeArabicDots
        case .highlightAllah: return settings.highlightAllahNames
        case .wordByWord:     return settings.wordByWordInline
        }
    }
}

/// Which individual ayahs pin their own display choices (see `AyahDisplayOverride`), regardless of the
/// app's Quran settings. Grew out of the per-ayah "Beginner Mode" toggle, which it replaces (Abu,
/// 2026-09-05: an "Apply Settings" menu with beginner, tajweed, tashkeel, dots and more, several at once,
/// plus a reset when an ayah differs from the app).
///
/// One shared, session-scoped store rather than per-view state, for two reasons:
///
/// 1. **It has to survive view recycling.** The per-ayah toggle used to live in `AyahRow`'s own `@State`. A
///    row in a lazy list is torn down and rebuilt as it scrolls out of view and back, and `.equatable()` rows
///    are rebuilt from their inputs - neither of which carries private state - so the letter spacing silently
///    dropped off. That is the "beginner mode option per ayah sometimes doesn't work" report: the toggle
///    worked, its state just didn't outlive the row.
///
/// 2. **Every reader needs the same answer.** The list rows, the mushaf page composer, the ayah preview
///    cards (page actions sheet, tafsir sheet) and the multi-select bulk menu all ask the same question,
///    so they all read it here.
///
/// Deliberately NOT persisted: like the global toggles it shadows, it is a reading aid for the session
/// you are in.
@MainActor
final class AyahDisplayOverrides: ObservableObject {
    static let shared = AyahDisplayOverrides()

    private init() {
        ObjectPublishCounter.attach(self, label: "AyahDisplayOverrides")
        #if DEBUG
        seedFromLaunchArguments()
        #endif
    }

    @Published private(set) var overrides: [HighlightedAyahRef: AyahDisplayOverride] = [:]

    func override(surah: Int, ayah: Int) -> AyahDisplayOverride {
        overrides[HighlightedAyahRef(surahID: surah, ayahID: ayah)] ?? .none
    }

    func override(for ref: HighlightedAyahRef) -> AyahDisplayOverride {
        overrides[ref] ?? .none
    }

    /// The choices one ayah renders with today: its pins over the app settings.
    func choices(surah: Int, ayah: Int, settings: Settings) -> AyahDisplayChoices {
        override(surah: surah, ayah: ayah).resolved(settings)
    }

    /// Whether any of these ayahs pins anything - the "Reset to App Settings" item shows exactly then.
    func hasOverride(_ refs: Set<HighlightedAyahRef>) -> Bool {
        refs.contains { !(overrides[$0]?.isEmpty ?? true) }
    }

    /// Whether every one of these ayahs renders `option` on.
    func allOn(_ option: AyahDisplayOption, for refs: Set<HighlightedAyahRef>, settings: Settings) -> Bool {
        !refs.isEmpty && refs.allSatisfy { override(for: $0).resolved(settings)[option] }
    }

    /// Flip `option` for every ref, on the EFFECTIVE state: all on turns it off, otherwise it turns on.
    /// A pin that lands back on the app setting is dropped, so an ayah with nothing different has
    /// nothing to reset. The tashkeel / dots coupling follows the settings screen: hiding the dots
    /// hides the tashkeel with them, and showing the tashkeel shows the dots again.
    func toggle(_ option: AyahDisplayOption, for refs: Set<HighlightedAyahRef>, settings: Settings) {
        let turnOn = !allOn(option, for: refs, settings: settings)
        set(option, to: turnOn, for: refs, settings: settings)
    }

    /// Pin `option` to `value` for every ref (dropping pins that equal the app setting).
    func set(_ option: AyahDisplayOption, to value: Bool, for refs: Set<HighlightedAyahRef>, settings: Settings) {
        var next = overrides
        for ref in refs {
            var entry = next[ref] ?? .none
            Self.pin(option, to: value, in: &entry, settings: settings)
            if option == .hideDots, value {
                Self.pin(.hideTashkeel, to: true, in: &entry, settings: settings)
            }
            if option == .hideTashkeel, !value {
                Self.pin(.hideDots, to: false, in: &entry, settings: settings)
            }
            next[ref] = entry.isEmpty ? nil : entry
        }
        if next != overrides { overrides = next }
    }

    /// Back to the app settings for every ref.
    func reset(_ refs: Set<HighlightedAyahRef>) {
        var next = overrides
        for ref in refs { next[ref] = nil }
        if next != overrides { overrides = next }
    }

    private static func pin(_ option: AyahDisplayOption, to value: Bool,
                            in entry: inout AyahDisplayOverride, settings: Settings) {
        entry[option] = value == option.appValue(settings) ? nil : value
    }

    /// A stable digest of the pins that fall on ONE mushaf page. The page render cache and the persisted
    /// fit metrics key on it - per page, not globally, so pinning one ayah invalidates the page it sits on
    /// rather than every composed page in the cache and every fit ever measured. `layoutOnly` keeps just
    /// the glyph-moving pins (the fit key); the render key wants them all.
    /// `present` is an autoclosure so the common case - no pins anywhere - costs nothing: this runs on
    /// every cache-key and fit-key build, including inside the prewarm ring's per-page loop.
    nonisolated static func signature(_ overrides: [HighlightedAyahRef: AyahDisplayOverride],
                                      limitedTo present: @autoclosure () -> [HighlightedAyahRef],
                                      layoutOnly: Bool = false) -> String {
        guard !overrides.isEmpty else { return "-" }
        let onPage = present()
            .compactMap { ref -> (ref: HighlightedAyahRef, code: String)? in
                guard let entry = overrides[ref] else { return nil }
                let code = layoutOnly ? entry.layoutCode : entry.code
                return code.allSatisfy({ $0 == "-" }) ? nil : (ref, code)
            }
            .sorted { ($0.ref.surahID, $0.ref.ayahID) < ($1.ref.surahID, $1.ref.ayahID) }
        guard !onPage.isEmpty else { return "-" }
        return onPage.map { "\($0.ref.surahID).\($0.ref.ayahID)=\($0.code)" }.joined(separator: ",")
    }

    #if DEBUG
    /// "-ayahDisplay 2:3=b1t0,2:5=c1d1" seeds pins at launch for headless verification: per ayah, one
    /// letter per option (`AyahDisplayOption.seedLetter`) followed by 1 or 0.
    private func seedFromLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ayahDisplay"), i + 1 < args.count else { return }
        var seeded: [HighlightedAyahRef: AyahDisplayOverride] = [:]
        for spec in args[i + 1].split(separator: ",") {
            let parts = spec.split(separator: "=")
            guard parts.count == 2 else { continue }
            let ref = parts[0].split(separator: ":")
            guard ref.count == 2, let surah = Int(ref[0]), let ayah = Int(ref[1]) else { continue }
            var entry = AyahDisplayOverride.none
            let letters = Array(parts[1])
            var k = 0
            while k + 1 < letters.count {
                if let option = AyahDisplayOption.allCases.first(where: { $0.seedLetter == letters[k] }) {
                    entry[option] = letters[k + 1] == "1"
                }
                k += 2
            }
            seeded[HighlightedAyahRef(surahID: surah, ayahID: ayah)] = entry
        }
        overrides = seeded
    }
    #endif
}

/// Carries the search TERM along an "open this ayah" navigation, so the destination reader renders the
/// matched snippet in accent - the same coloring the search results list shows - until the reader
/// touches it. Set right before pushing a text-search hit; consumed once by the arriving reader.
@MainActor
final class AyahArrivalTerm {
    static let shared = AyahArrivalTerm()
    private var term: String?
    private var words: [Int] = []
    private var surahID: Int?
    private var ayahID: Int?

    private init() {}

    /// `words`: where the answering words stand in the ayah's Hafs text, when the search knows them
    /// by place (a Match: Root row, `QuranRankedSearch.Outcome.rowWords`). The reader then lights
    /// those very words, as the row did: a root's words are not one spelling to look for, and the
    /// text with its marks hidden spells some of them another way than the term does.
    func set(term: String, surahID: Int, ayahID: Int, words: [Int] = []) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        // Reference queries ("5:3", "page 22") carry no text to highlight - only real text terms travel.
        guard !trimmed.isEmpty, trimmed.rangeOfCharacter(from: .decimalDigits) == nil else { return }
        self.term = trimmed
        self.words = words
        self.surahID = surahID
        self.ayahID = ayahID
    }

    /// The pending term (and its words by place, if it has them) if it targets exactly this ayah -
    /// cleared on read so it can't fire twice.
    func consume(surahID: Int, ayahID: Int) -> (term: String, words: [Int])? {
        guard self.surahID == surahID, self.ayahID == ayahID, let term else { return nil }
        let arrival = (term, words)
        self.term = nil
        self.words = []
        self.surahID = nil
        self.ayahID = nil
        return arrival
    }
}

/// A shared link's run of ayahs (`AppLink.ayahRange`, "quran=2:255&to=257") waiting for the reader
/// it opens: the reader that lands on the run's first ayah takes the whole run as its Select Ayahs
/// selection, so whoever opens the link sees exactly which ayahs were sent, with Copy, Share,
/// Bookmark and Note for them at hand. One-shot like `AyahArrivalTerm`, and stale after half a
/// minute, so a run the reader could not take (the printed mushaf) never lands on a later visit.
final class AyahArrivalRange {
    static let shared = AyahArrivalRange()
    private var pending: (surahID: Int, from: Int, to: Int, at: CFAbsoluteTime)?

    private init() {}

    func set(surahID: Int, from: Int, to: Int) {
        pending = (surahID, from, to, CFAbsoluteTimeGetCurrent())
    }

    /// The run if it starts at exactly this ayah, cleared on read so it can't fire twice.
    func consume(surahID: Int, ayahID: Int) -> ClosedRange<Int>? {
        guard let pending, pending.surahID == surahID, pending.from == ayahID, pending.to > pending.from else { return nil }
        self.pending = nil
        guard CFAbsoluteTimeGetCurrent() - pending.at < 30 else { return nil }
        return pending.from...pending.to
    }
}

/// Which ayahs (and boundary dividers) are on screen, held OUTSIDE SurahView's own state - the same
/// isolation HadithChapterView carries, applied to its original home. Rows report in on every
/// viewport crossing while scrolling; as `@State` sets on SurahView, each crossing re-ran the whole
/// ~3,300-line reader body just to feed a 3pt progress bar and the pinned page/juz line. The raw
/// sets are deliberately NOT published - only the derived anchor and end-of-surah flags publish,
/// and only when they actually change - and `ReaderPinnedHeader` is their only observer.
@MainActor
final class AyahVisibilityModel: ObservableObject {
    init() { ObjectPublishCounter.attach(self, label: "AyahVisibilityModel") }
    var visibleAyahIDs = Set<Int>() { didSet { syncDerived() } }
    var visibleBoundaryAyahIDs = Set<Int>() { didSet { syncDerived() } }
    /// The active qiraah's last ayah id (set by the cache rebuild), so `isLastAyahVisible` derives here.
    var lastAyahID: Int? { didSet { syncDerived() } }

    /// The top-visible ayah. The original anchor rule, verbatim: it follows the SMALLEST visible id
    /// and never clears when the sets momentarily empty mid-scroll.
    @Published private(set) var firstVisibleAyahID: Int? = nil {
        didSet {
            guard firstVisibleAyahID != oldValue else { return }
            let now = CFAbsoluteTimeGetCurrent()
            if let oldValue {
                if anchorTrail.count > 31 { anchorTrail.removeFirst(16) }
                anchorTrail.append((oldValue, now))
            }
            #if os(iOS)
            if now - anchorMovedAt > Self.settleTime { settledAyahID = oldValue }
            anchorMovedAt = now
            #endif
        }
    }
    @Published private(set) var isLastAyahVisible = false
    /// True while the "Go to Next Surah" footer is on screen - the ONLY thing that marks the ayah
    /// progress bar 100%. Seeing the last ayah isn't finishing; reaching the footer is.
    @Published var nextSurahButtonVisible = false
    /// The list's REAL scroll progress (0...1), when the OS can report it (iOS 18+) and the content
    /// actually scrolls; nil otherwise. Preferred over the ayah-anchor fill: the anchor only moves
    /// when the top-visible ayah changes, so on a surah of a page or two the bar sat at ~25% and
    /// then snapped to 100% at the footer. Quantized to 0.5% steps so a 120Hz scroll publishes at
    /// most ~200 times across a full surah instead of every frame.
    @Published private(set) var scrollFraction: Double? = nil

    func setScrollFraction(_ fraction: Double?) {
        let quantized = fraction.map { (($0 * 200).rounded()) / 200 }
        if quantized != scrollFraction { scrollFraction = quantized }
    }

    /// The anchors passed lately, each with the moment it stopped being the topmost.
    private var anchorTrail: [(ayahID: Int, until: CFAbsoluteTime)] = []

    /// The topmost ayah a quarter of a second ago, when it has moved since. A reader taken down reports
    /// its rows gone one at a time, so the topmost walked down the screen and the last one to go was
    /// saved as the last read (2:257 for a page resting on 2:255).
    var anchorBeforeLeaving: Int? {
        let moment = CFAbsoluteTimeGetCurrent() - 0.25
        return anchorTrail.first { $0.until > moment }?.ayahID
    }

    private func syncDerived() {
        if let next = visibleAyahIDs.union(visibleBoundaryAyahIDs).min(), next != firstVisibleAyahID {
            firstVisibleAyahID = next
        }
        let lastVisible = lastAyahID.map(visibleAyahIDs.contains) ?? false
        if lastVisible != isLastAyahVisible { isLastAyahVisible = lastVisible }
    }

    /// Direct anchor writes - open-at-ayah targets and qiraah-rebuild fallbacks.
    func setAnchor(_ id: Int?) {
        if firstVisibleAyahID != id { firstVisibleAyahID = id }
    }

    #if os(iOS)
    /// The Quran tab's open list reader, so the tab can ask where it stands. The reader saves its place
    /// as it leaves, a moment after the tab must hand it to the other layout (an iPad or Mac window made
    /// wider or narrower), and the surah it turned to by itself is in no route at all.
    private(set) static weak var tabReader: AyahVisibilityModel?
    private var readingSurahID: Int?

    /// `surahID` nil while a search is typed: the rows are its hits then, not the reading place.
    func noteTabReader(surahID: Int?) {
        readingSurahID = surahID
        Self.tabReader = self
    }

    /// Where the anchor stood before the run of moves it is in, when it is in one: a window being
    /// resized lays the list out again at every width on the way, and by the time the layout changes the
    /// topmost row is another ayah (3:5 had become 3:13).
    private var settledAyahID: Int?
    private var anchorMovedAt: CFAbsoluteTime = 0
    private static let settleTime: CFAbsoluteTime = 2

    var readingPlace: (surahID: Int, ayahID: Int)? {
        let isMoving = CFAbsoluteTimeGetCurrent() - anchorMovedAt < Self.settleTime
        guard let surahID = readingSurahID,
              let ayahID = landingAyahID ?? untouchedLandingAyahID ?? (isMoving ? settledAyahID : nil) ?? firstVisibleAyahID else { return nil }
        return (surahID, ayahID)
    }
    #endif

    /// The ayah a scroll is landing on, for the two seconds a landing may take (`scrollToAyah`). A
    /// reader covered or closed before its list had moved reported the top of the surah, and that
    /// became the last read.
    private var landing: (ayahID: Int, at: CFAbsoluteTime, touches: Int)?
    private var touch: TouchFlag?

    func noteLanding(_ ayahID: Int, touch: TouchFlag) {
        self.touch = touch
        landing = (ayahID, CFAbsoluteTimeGetCurrent(), touch.touches)
    }

    /// The ayah the list was landed on, while nobody has scrolled it since. The row before it still shows
    /// under the bar and counted as the topmost, so every visit left the last read one ayah further back.
    var untouchedLandingAyahID: Int? {
        guard let landing, landing.touches == touch?.touches,
              let top = anchorBeforeLeaving ?? firstVisibleAyahID,
              (landing.ayahID - 1...landing.ayahID).contains(top) else { return nil }
        return landing.ayahID
    }

    /// The ayah to call the reader's place while `top` is the topmost row: the one being landed on, from the
    /// moment the landing starts, or the topmost. Not `untouchedLandingAyahID`: that looks at the row that was
    /// topmost a quarter second ago, for a reader being closed, and what is drawn is drawn once, as the list
    /// lands. Back from a search at 2:30, it named the page of 2:29 until the next scroll (2026-12-23).
    func placeAyahID(top: Int?) -> Int? {
        guard let landing, landing.touches == touch?.touches else { return top }
        let isLanding = CFAbsoluteTimeGetCurrent() - landing.at < 2
        return isLanding || top.map { (landing.ayahID - 1...landing.ayahID).contains($0) } == true ? landing.ayahID : top
    }

    var landingAyahID: Int? {
        guard let landing, CFAbsoluteTimeGetCurrent() - landing.at < 2 else { return nil }
        // Landed: the topmost row is the ayah, or the one before it under the bar.
        if let first = firstVisibleAyahID, (landing.ayahID - 1...landing.ayahID).contains(first) { return nil }
        return landing.ayahID
    }

    func resetScrollTracking() {
        landing = nil
        anchorTrail.removeAll()
        visibleAyahIDs.removeAll()
        visibleBoundaryAyahIDs.removeAll()
        // A stale fraction from the previous surah must not paint the next one's bar for the beat
        // until its first scroll-geometry report lands.
        scrollFraction = nil
    }
}

#if os(iOS)
/// One round control of a reader's bottom row: a symbol alone, as large as the play triangle across from it.
/// It had its word under it for a day (Abu, 2026-12-23: "Tajweed and legend and search buttons look so
/// chopped no horizontal padding"): a circle is at its narrowest where a word under the symbol would sit.
struct ReaderBarCell<Glyph: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ViewBuilder let glyph: () -> Glyph

    var body: some View {
        glyph()
            .foregroundStyle(Settings.shared.adhanInk(.words))
            .frame(width: 50, height: 50)
            .contentShape(Rectangle())
            .conditionalGlassEffect(rectangle: true)
    }
}

/// Where a reader stands: the page and how far it is into the surah, the juz and how far the page is into it.
struct ReaderPlace: Equatable {
    var page: Int
    /// The second page of an open spread.
    var lastPage: Int? = nil
    var pageInSurah: Int
    var surahPages: Int
    var juz: Int
    var pageInJuz: Int
    var juzPages: Int
    /// How far down the surah the list is scrolled, where the system says: on a surah of one page the pages never move.
    var surahFraction: Double? = nil
}

/// What the place bar's card jumps to.
enum ReaderJumpTarget { case page, juz }

/// The title menu's way back and on: a surah, a juz and, in the list, a page at a time (Abu, 2026-12-29: "have a button
/// two one left one right left and right Surah left and right juz and only on list left and right page"). Each side says
/// where it leads, a surah by its number too, so the menu shows the reader's place as well, and it stays open: three juz
/// on is three taps. All three pairs are the menu's ordinary row ("make juz and Surah look similar").
///
/// The arrows point the way the text moves. A mushaf turns to the right, so in Pages what is next stands on the left
/// (Abu, 2026-12-30: "for page mode at least we should switch left and right cause if I go left it pushes my page right
/// but then what do we do for list?"). The list has no left and right, so there the arrows are up and down, the one
/// before first, as in the pair at the list's own ends. A side with nowhere to go stays, dimmed.
private struct ReaderStepRows: View, Equatable {
    enum Unit { case surah, juz, page }

    struct Pair: Equatable {
        let unit: Unit
        /// The names of what is before and after; nil at that end of the mushaf.
        let previous: String?
        let next: String?
    }

    let pairs: [Pair]
    /// Pages and the print; the list otherwise.
    let turnsPages: Bool
    /// True at the accessibility text sizes. Asked of the system by the caller: the title pill caps its own text, and the
    /// environment in the menu under it has that cap, while the menu is drawn at the reader's real size.
    let stacked: Bool
    let go: (Unit, _ forward: Bool) -> Void

    /// The list tells its place at every row that passes; the menu is made again only when a name in it changes.
    nonisolated static func == (one: ReaderStepRows, other: ReaderStepRows) -> Bool {
        one.pairs == other.pairs && one.turnsPages == other.turnsPages && one.stacked == other.stacked
    }

    var body: some View {
        if #available(iOS 16.4, *) {
            rows.menuActionDismissBehavior(.disabled)
        } else {
            rows
        }
    }

    private var rows: some View {
        ForEach(pairs, id: \.unit) { pair in
            MenuRow {
                if nextIsFirst {
                    side(pair.unit, pair.next, forward: true)
                    side(pair.unit, pair.previous, forward: false)
                } else {
                    side(pair.unit, pair.previous, forward: false)
                    side(pair.unit, pair.next, forward: true)
                }
            }
        }
    }

    /// The left side of the screen is the row's first, but not in a language written from the right. One over the other
    /// there is no left, and what is before comes first.
    private var nextIsFirst: Bool { turnsPages && !stacked && !AppLanguage.isRightToLeft }

    private func side(_ unit: Unit, _ target: String?, forward: Bool) -> some View {
        let name = target ?? Self.end(unit, last: forward)
        return Button { go(unit, forward) } label: {
            if stacked {
                // The system draws no symbol at these sizes.
                Text(verbatim: (turnsPages ? (forward ? "\u{2190}" : "\u{2192}") : (forward ? "\u{2193}" : "\u{2191}")) + "  " + name)
            } else {
                // `left` and `right`, never `backward` and `forward`: a page turns the same way in every language.
                Label(MenuRowTitle.fitted(name, columns: 2),
                      systemImage: turnsPages ? (forward ? "chevron.left" : "chevron.right") : (forward ? "chevron.down" : "chevron.up"))
            }
        }
        .disabled(target == nil)
    }

    private static func end(_ unit: Unit, last: Bool) -> String {
        switch unit {
        case .surah: return last ? String(localized: "Last Surah") : String(localized: "First Surah")
        case .juz: return last ? String(localized: "Last Juz") : String(localized: "First Juz")
        case .page: return last ? String(localized: "Last Page") : String(localized: "First Page")
        }
    }
}

/// The page and how much of the surah is read, the juz and how much of it is, and the qiraah as a third part
/// when another one is being read or comparison is on. Both readers have it in the same place, so their bars are
/// alike (Abu, 2026-12-23: "it would be nice if list and page finally have the same look"). Each part opens
/// something, so each wears the accent ("Should we not use color for the top for page juz and qiraah?").
struct ReaderPlaceBar<Qiraah: View>: View {
    let place: ReaderPlace
    let showsQiraah: Bool
    /// The part whose wheel is up.
    let open: ReaderJumpTarget?
    /// What VoiceOver says of the page, in full.
    let spokenPage: String
    let onTap: (ReaderJumpTarget) -> Void
    let onHold: () -> Void
    @ViewBuilder let qiraah: () -> Qiraah

    private let settings = Settings.shared

    private enum Captions { case full, short, none }

    var body: some View {
        // "5 of 48 in surah", or "5 of 48" in every part when one of them has no room for the longer one.
        ViewThatFits(in: .horizontal) {
            parts(.full)
            parts(.short)
            // A long name ("Ibn Jammaz") makes all three words a little smaller before it takes the second line away.
            parts(.short, squeeze: 0.8)
            parts(.none)
        }
        .frame(height: 50)
        .frame(maxWidth: .infinity)
        .conditionalGlassEffect(rectangle: true)
        // Bar chrome, as the title pill is.
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
    }

    private func parts(_ captions: Captions, squeeze: CGFloat = 1) -> some View {
        // Three parts in the pill are as wide as their words need: a riwayah's name can be twice a juz.
        PlaceParts(even: !showsQiraah, squeeze: squeeze) {
            part(.page,
                 title: place.lastPage.map { String(localized: "Pages \(place.page)–\($0)") } ?? String(localized: "Page \(place.page)"),
                 caption: captions == .none ? nil
                    : captions == .short ? String(localized: "\(place.pageInSurah) of \(place.surahPages)")
                    : String(localized: "\(place.pageInSurah) of \(place.surahPages) in sūrah"),
                 ring: place.surahFraction.map { CGFloat($0) } ?? Self.fraction(place.pageInSurah, of: place.surahPages),
                 spoken: spokenPage + ". " + String(localized: "Surah page \(place.pageInSurah) of \(place.surahPages)"))
            part(.juz,
                 title: String(localized: "Juz \(place.juz)"),
                 caption: captions == .none ? nil
                    : captions == .short ? String(localized: "\(place.pageInJuz) of \(place.juzPages)")
                    : String(localized: "\(place.pageInJuz) of \(place.juzPages) in juzʾ"),
                 ring: Self.fraction(place.pageInJuz, of: place.juzPages),
                 spoken: String(localized: "Juz \(place.juz)/30") + ". " + String(localized: "Juz page \(place.pageInJuz) of \(place.juzPages)"))
                .overlay(alignment: .leading) { divider }
            if showsQiraah {
                qiraah()
                    .overlay(alignment: .leading) { divider }
            }
        }
    }

    private static func fraction(_ position: Int, of total: Int) -> CGFloat {
        total > 0 ? CGFloat(position) / CGFloat(total) : 0
    }

    private var divider: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.25))
            .frame(width: 1, height: 26)
    }

    private func part(_ target: ReaderJumpTarget, title: String, caption: String?,
                      ring: CGFloat, spoken: String) -> some View {
        Button {
            settings.hapticFeedback()
            onTap(target)
        } label: {
            ReaderPlaceLabel(title: title, caption: caption, ring: ring, opens: !showsQiraah)
            .background(open == target ? Color.secondary.opacity(0.18) : .clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        // Holding it opens Choose Surah, as the title does. Ahead of the button, not beside it: beside it, lifting
        // the finger was a tap as well, and the wheel opened behind the sheet.
        .highPriorityGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in
            settings.hapticFeedback()
            onHold()
        })
        .accessibilityLabel("\(spoken). Jump to")
        .accessibilityAction(named: "Choose Surah") { onHold() }
    }
}

/// One part of a reader's place: a name over a quieter line, with a small ring for how far it has got (Abu,
/// 2026-12-23: "tiny progress views for surha and juz").
struct ReaderPlaceLabel: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let title: String
    var caption: String?
    var ring: CGFloat?
    /// Two small chevrons after the name: it opens a wheel or a menu.
    var opens = true

    private var tint: Color { Settings.shared.accentColor.color }

    var body: some View {
        VStack(spacing: 2) {
            name(.system(size: 15, weight: .semibold), chevron: 8)
                .frame(height: 19)
            if let caption {
                HStack(spacing: 4) {
                    meter(10)
                    Text(verbatim: caption.localizedDigits)
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private func name(_ font: Font, chevron: CGFloat) -> some View {
        HStack(spacing: 3) {
            Text(verbatim: title.localizedDigits)
                .font(font)
            if opens {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: chevron, weight: .bold))
                    .opacity(0.7)
            }
        }
        .foregroundStyle(tint)
    }

    @ViewBuilder
    private func meter(_ size: CGFloat) -> some View {
        if let ring {
            MushafMeterRing(fraction: ring, color: tint, size: size, lineWidth: 2)
        }
    }
}

/// Children across one row: at one width (`even`), or each at its own with the spare room shared out. It asks for
/// what it needs at its own size, so `ViewThatFits` judges an even row by the part that needs the most.
private struct PlaceParts: Layout {
    let even: Bool
    /// How much smaller than its words it says it can be: they shrink to fit (`ReaderPlaceLabel`).
    var squeeze: CGFloat = 1

    private func ideals(_ subviews: Subviews, height: CGFloat?) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: height)).width }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = ideals(subviews, height: proposal.height)
        let ideal = (even ? (widths.max() ?? 0) * CGFloat(subviews.count) : widths.reduce(0, +)) * squeeze
        let height = proposal.height
            ?? subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: nil)).height }.max() ?? 0
        guard let width = proposal.width, width.isFinite else { return CGSize(width: ideal, height: height) }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let widths = ideals(subviews, height: bounds.height)
        let total = widths.reduce(0, +), spare = max(bounds.width - total, 0) / CGFloat(subviews.count)
        let shrink = total > bounds.width ? bounds.width / total : 1
        var x = bounds.minX
        for (index, part) in subviews.enumerated() {
            let width = even ? bounds.width / CGFloat(subviews.count) : widths[index] * shrink + spare
            part.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }
}

/// Where a page or juz divider stands, and what is new there.
struct BoundaryDividerFacts: Identifiable {
    let id = UUID()
    let place: ReaderPlace
    /// The place of the ayah before it; nil at the start of the Quran.
    let before: ReaderPlace?

    /// What the divider's colors say here, in one plain line; the card's last two lines say it of every divider.
    var title: String {
        let newPage = before?.page != place.page, newJuz = before?.juz != place.juz
        if newPage, newJuz { return String(localized: "A New Page and Juz") }
        if newPage { return String(localized: "A New Page") }
        if newJuz { return String(localized: "A New Juz") }
        return String(localized: "Same Page and Juz")
    }
}

#endif

/// Where a page or a juz begins among the ayahs: one round label on a line across the reader, in the look of a surah's
/// header on the page (`SurahHeadingPlate`). Each half says one thing with the small ring of the bar at the bottom
/// (`ReaderPlaceLabel`), on one line: the page and how far it is into the surah, the juz and how far the page is into it.
/// The one that is new here is filled, so it is told by its shape as well as its color. Abu picked the one line over the
/// bar's own two ("Use look 1"); two are what larger text and longer words fall back on.
///
/// Abu, 2027-01-01: "could also make page/juz dividers better looking", "and clearer", then "look a little prettier",
/// "maybe mention how far we are for juz too?" It was small words between two lines, in a card as tall as a short ayah's.
struct PageJuzDivider: View {
    struct Part: Equatable {
        var name: String
        var place: String?
        /// How far into the surah or the juz, 0 to 1.
        var progress: CGFloat?
        var isNew = false

        /// The place in the bar's own words ("21 of 48"), and its ring.
        mutating func say(_ position: Int, of total: Int) {
            place = String(localized: "\(position) of \(total)")
            progress = CGFloat(position) / CGFloat(max(total, 1))
        }
    }

    let page: Part
    let juz: Part?
    let accent: Color

    /// The box around the words and the fill of what is new, as strong as the surah header's.
    static let edge = 0.45
    static let newFill = 0.16

    private var hasNew: Bool { page.isNew || juz?.isNew == true }
    private var ink: Color { hasNew ? accent : .secondary }

    var body: some View {
        Group {
            #if os(iOS)
            onLine
            #else
            label(inLine: true).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
            #endif
        }
        .accessibilityElement(children: .combine)
    }

    #if os(iOS)
    private var onLine: some View {
        HStack(spacing: 7) {
            line(fadesTo: .leading)
            ViewThatFits(in: .horizontal) {
                label(inLine: true).lineLimit(1).fixedSize()
                label(inLine: false).lineLimit(1).fixedSize()
                stacked(inLine: true).lineLimit(1)
                stacked(inLine: false)
            }
            .layoutPriority(1)
            line(fadesTo: .trailing)
        }
    }

    /// The line, fading to the reader's edge, and the small diamond it ends in beside the label.
    private func line(fadesTo edge: UnitPoint) -> some View {
        HStack(spacing: 4) {
            if edge == .trailing { diamond }
            LinearGradient(colors: [ink.opacity(0), ink.opacity(Self.edge)], startPoint: edge, endPoint: edge == .leading ? .trailing : .leading)
                .frame(height: 1)
                .frame(minWidth: 8)
            if edge == .leading { diamond }
        }
    }

    private var diamond: some View {
        Rectangle()
            .fill(ink.opacity(0.7))
            .frame(width: 5, height: 5)
            .rotationEffect(.degrees(45))
    }

    /// Larger text, or longer words: one over the other, each on one line while it fits on one.
    private func stacked(inLine: Bool) -> some View {
        VStack(spacing: 0) {
            half(page, fills: true, inLine: inLine)
            if let juz {
                ink.opacity(Self.edge).frame(height: 1)
                half(juz, fills: true, inLine: inLine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(ink.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ink.opacity(Self.edge), lineWidth: 1))
    }
    #endif

    private func label(inLine: Bool) -> some View {
        HStack(spacing: 0) {
            half(page, inLine: inLine)
            if let juz {
                ink.opacity(Self.edge).frame(width: 1)
                half(juz, inLine: inLine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(ink.opacity(0.06))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(ink.opacity(Self.edge), lineWidth: 1))
    }

    private func half(_ part: Part, fills: Bool = false, inLine: Bool = false) -> some View {
        words(part, inLine: inLine)
        .monospacedDigit()
        // A hair too long for the line it was given, it shrinks: cut, the number that says how far would be what goes.
        .minimumScaleFactor(inLine ? 0.7 : 1)
        .padding(.horizontal, inLine ? Self.lineInset : Self.inset)
        .padding(.vertical, Self.air)
        .frame(maxWidth: fills ? .infinity : nil, maxHeight: .infinity)
        .background(accent.opacity(part.isNew ? Self.newFill : 0))
    }

    #if os(watchOS)
    private func words(_ part: Part, inLine: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            name(part, .footnote)
            if let place = part.place {
                Text(verbatim: place)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
    private static let inset: CGFloat = 8, lineInset: CGFloat = 8
    private static let air: CGFloat = 4
    #else
    private func words(_ part: Part, inLine: Bool) -> some View {
        let layout = inLine ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 2))
        return layout {
            name(part, .subheadline)
            if let place = part.place {
                HStack(spacing: 4) {
                    if let progress = part.progress {
                        Ring(progress: progress, color: part.isNew ? accent : .secondary)
                    }
                    Text(verbatim: place)
                        .font(inLine ? .footnote : .caption.weight(.medium))
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    /// The bottom bar's ring, growing with the words beside it, which the bar's do not.
    private struct Ring: View {
        let progress: CGFloat
        let color: Color
        @ScaledMetric(relativeTo: .caption) var size: CGFloat = 10

        var body: some View {
            MushafMeterRing(fraction: progress, color: color, size: size, lineWidth: size / 5)
        }
    }
    private static let inset: CGFloat = 20, lineInset: CGFloat = 12
    private static let air: CGFloat = 7
    #endif

    private func name(_ part: Part, _ style: Font) -> some View {
        Text(verbatim: part.name)
            .font(style.weight(.semibold))
            .foregroundStyle(part.isNew ? Color.primary : Color.secondary)
    }
}

#if os(iOS)
/// A page or juz divider in the list, and its card. The card's state is the row's own, so opening one never
/// draws the reader around it again.
struct BoundaryDividerRow<Label: View>: View {
    /// false while searching: a tap goes to the ayah, and a hold opens the card.
    let opensOnTap: Bool
    let card: () -> BoundaryDividerFacts?
    let goToPage: (Int) -> Void
    let onTap: () -> Void
    @ViewBuilder let label: () -> Label
    /// The open card. One state, not a flag beside its facts: the flag opened the card before the facts reached
    /// it, and an empty card is a blank sheet over the whole screen.
    @State private var facts: BoundaryDividerFacts?

    var body: some View {
        label()
            .contentShape(Rectangle())
            .onTapGesture { if opensOnTap { show() } else { onTap() } }
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in if !opensOnTap { show() } })
            .cardPopover(item: $facts) { shown in
                BoundaryDividerCard(facts: shown) { page in
                    facts = nil
                    // The card first: the row it points at may be about to leave the screen.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { goToPage(page) }
                }
                .compactPopover()
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text("Shows where you are in the surah and juz"))
    }

    private func show() {
        guard facts == nil else { return facts = nil }
        guard let found = card() else { return }
        Settings.shared.hapticFeedback()
        facts = found
    }
}

/// The divider's card (Abu, 2026-12-24: "have a better popup for when I touch it"): what is new here, how far
/// the page is into the surah and into the juz, the pages either side, and what the divider's two colors mean
/// (Abu, 2026-12-29: "For page and juz dividers explain what gray versus accent color means").
struct BoundaryDividerCard: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let facts: BoundaryDividerFacts
    let goToPage: (Int) -> Void

    private var tint: Color { Settings.shared.accentColor.color }
    private let lastPage = QuranData.shared.surah(114)?.pageEnd ?? 604

    var body: some View {
        let place = facts.place
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: facts.title)
                .font(.headline)

            fact(String(localized: "Page \(place.page)"),
                 String(localized: "\(place.pageInSurah) of \(place.surahPages) in sūrah"),
                 position: place.pageInSurah, of: place.surahPages)
            fact(String(localized: "Juz \(place.juz)"),
                 String(localized: "\(place.pageInJuz) of \(place.juzPages) in juzʾ"),
                 position: place.pageInJuz, of: place.juzPages)

            HStack(spacing: 10) {
                step(to: place.page - 1, back: true)
                step(to: place.page + 1, back: false)
            }
            .fixedSize(horizontal: false, vertical: true)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                meaning(tint, String(localized: "In color: a new one starts here", comment: "What a divider's page or juz means when it is drawn in the accent color."))
                meaning(.secondary, String(localized: "In gray: the same one goes on", comment: "What a divider's page or juz means when it is drawn in gray."))
            }
        }
        .padding(16)
        .popoverCardWidth(280)
    }

    /// A piece of the divider in one of its colors, and what that color says.
    private func meaning(_ color: Color, _ words: String) -> some View {
        HStack(spacing: 12) {
            Capsule()
                .fill(color.opacity(color == .secondary ? 0 : PageJuzDivider.newFill))
                .overlay(Capsule().strokeBorder(color.opacity(PageJuzDivider.edge), lineWidth: 1))
                .frame(width: 30, height: 15)
                .accessibilityHidden(true)
            Text(verbatim: words)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fact(_ title: String, _ detail: String, position: Int, of total: Int) -> some View {
        HStack(spacing: 12) {
            MushafMeterRing(fraction: total > 0 ? CGFloat(position) / CGFloat(total) : 0, color: tint, size: 30, lineWidth: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title.localizedDigits)
                    .font(.body.weight(.semibold))
                Text(verbatim: detail.localizedDigits)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func step(to page: Int, back: Bool) -> some View {
        let exists = (1...lastPage).contains(page)
        return Button {
            Settings.shared.hapticFeedback()
            goToPage(page)
        } label: {
            HStack(spacing: 5) {
                if back { Image(systemName: "chevron.backward").font(.footnote.weight(.bold)) }
                Text(verbatim: (exists ? String(localized: "Page \(page)") : back ? String(localized: "First Page") : String(localized: "Last Page")).localizedDigits)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !back { Image(systemName: "chevron.forward").font(.footnote.weight(.bold)) }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 11)
            .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(exists ? 1 : 0.35)
        .disabled(!exists)
        .accessibilityIdentifier(back ? "dividerPreviousPage" : "dividerNextPage")
    }
}

/// The card both readers open from their place (`ReaderPlaceBar`): a page or a juz to go to, and what stands there
/// (Abu, 2026-12-30: "make page and juz picker better it's fine but can be better"). It was a wheel of bare numbers in
/// a strip, one for pages and one for juz, with three small symbols over it.
/// - The surah, ayah and juz a page opens on are written over the wheel, and follow it.
/// - The wheel is for the last few pages; the slider under it crosses all 604.
/// - The thirty juz are all on the card. A tap goes to one, and a finger that slides over them shows where each begins
///   and goes to the one it is lifted from.
/// - Page and Juz change places on the card itself.
struct ReaderJumpCard: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let target: ReaderJumpTarget
    let pageRows: Int
    /// The page a row of the wheel stands for.
    let pageNumber: (Int) -> Int
    let juzList: [Int]
    @Binding var pageSelection: Int
    @Binding var juzSelection: Int
    @Binding var typedText: String
    @Binding var showsTyped: Bool
    let change: (ReaderJumpTarget) -> Void
    let cancel: () -> Void
    let go: () -> Void
    let goTyped: () -> Void

    @State private var places = SlidePlaces<Int>()
    /// The juz under the finger.
    @State private var lit: Int?
    /// The wheel's row and the slider's. The card's own, told to the reader once the wheel rests: the reader's page is
    /// behind the card, and every row the wheel passed had it made again (Abu, 2027-01-01: "the scroll wheel is so
    /// chopped").
    @State private var row: Int?
    private var page: Int { row ?? pageSelection }

    /// Out of the bar under it, as a card comes out of its control. On whatever a reader puts in its tree, which is more
    /// than the card.
    static var arrival: AnyTransition {
        UIAccessibility.isReduceMotionEnabled ? .opacity : .scale(scale: 0.8, anchor: .bottom).combined(with: .opacity)
    }

    private let settings = Settings.shared
    private static let space = "readerJumpCard"
    private var accent: Color { settings.accentColor.color }
    /// A phone on its side.
    private var isLow: Bool { verticalSizeClass == .compact }

    var body: some View {
        VStack(spacing: isLow ? 4 : 12) {
            // On a phone on its side all of it is one row, or the card runs under the title.
            HStack(spacing: 8) {
                closeButton
                targetPicker
                if isLow { destination.padding(.leading, 6) }
                typeButton
                if isLow, target == .page { goButton }
            }
            .padding(.leading, -6)
            .padding(.trailing, isLow && target == .page ? 0 : -6)
            if !isLow {
                HStack(spacing: 12) {
                    destination
                    if target == .page { goButton }
                }
                .frame(minHeight: 44)
            }
            switch target {
            case .page: pages
            case .juz: juzGrid
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, isLow ? 6 : 10)
        .padding(.bottom, isLow ? 8 : 14)
        .coordinateSpace(name: Self.space)
        .cardGround()
        // Chrome over the page, as the bar under it is.
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, cancel)
        .onChange(of: pageSelection) { chosen in row = chosen }
        .task(id: row) {
            guard let row, row != pageSelection else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !Task.isCancelled { pageSelection = row }
        }
    }

    private func goToPage() {
        settings.hapticFeedback()
        if let row { pageSelection = row }
        go()
    }

    // MARK: The top

    private var closeButton: some View {
        Button {
            settings.hapticFeedback()
            cancel()
        } label: {
            symbol("xmark")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cancel")
        .accessibilityIdentifier("jumpWheelCancel")
    }

    private var targetPicker: some View {
        Picker("Go To", selection: Binding(get: { target }, set: { chosen in
            settings.hapticFeedback()
            change(chosen)
        })) {
            Text("Page").tag(ReaderJumpTarget.page)
            Text("Juz").tag(ReaderJumpTarget.juz)
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(maxWidth: isLow ? 160 : 220)
        .frame(maxWidth: isLow ? nil : .infinity)
    }

    private var typeButton: some View {
        Button {
            settings.hapticFeedback()
            typedText = ""
            showsTyped.toggle()
        } label: {
            symbol("keyboard")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(target == .page ? "Type a page number" : "Type a juz number")
        // The typed number, in a popover that points at this button (`TypedJumpCard`).
        .cardPopover(isPresented: $showsTyped, switches: false) {
            TypedJumpCard(title: target == .page ? "Go to Page" : "Go to Juz",
                          range: (target == .page ? "1 – \(pageNumber(max(pageRows - 1, 0)))" : "1 – 30").localizedDigits,
                          text: $typedText, tint: settings.accentColor.accent2) {
                showsTyped = false
                goTyped()
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(width: 44, height: 36)
            .contentShape(Rectangle())
    }

    // MARK: Where it leads

    private var landing: (surah: Surah, ayahID: Int)? {
        let quran = QuranData.shared.quran, qiraah = settings.displayQiraahForArabic
        switch target {
        case .page: return MushafPagination.firstAyah(onPage: pageNumber(page), quran: quran, qiraah: qiraah)
        case .juz: return MushafPagination.firstAyah(ofJuz: lit ?? juzSelection, quran: quran, qiraah: qiraah)
        }
    }

    private var destination: some View {
        let landing = landing
        let place = landing.flatMap { found in
            found.surah.ayahs.first { $0.id == found.ayahID }.flatMap {
                MushafPagination.place(of: $0, in: found.surah, quran: QuranData.shared.quran, qiraah: settings.displayQiraahForArabic)
            }
        }
        let title: String, detail: [String?]
        switch target {
        case .page:
            title = landing?.surah.displayName ?? String(localized: "Page \(pageNumber(page))")
            detail = [landing.map { String(localized: "Ayah \($0.ayahID)") }, place.map { String(localized: "Juz \($0.juz)") }]
        case .juz:
            title = String(localized: "Juz \(lit ?? juzSelection)")
            detail = [landing.map { $0.surah.displayName + " " + String($0.ayahID) }, place.map { String(localized: "Page \($0.page)") }]
        }
        return VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: title.localizedDigits)
                .font(.headline)
            Text(verbatim: detail.compactMap { $0 }.joined(separator: JoinSeparator.dot).localizedDigits)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("jumpDestination")
    }

    // MARK: A page

    private var goButton: some View {
        Button(action: goToPage) {
            Text("Go")
                .font(.body.weight(.semibold))
                // The accent is legible on the page, so the page's own ground is legible on it, light and dark.
                .foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, 24)
                .frame(minHeight: 44)
                .background(Capsule().fill(accent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("jumpWheelGo")
    }

    private var pages: some View {
        VStack(spacing: isLow ? 2 : 8) {
            // Five rows and the two that turn away above and below them: at three, the wheel looked cut off.
            PageWheel(rows: pageRows, title: { String(localized: "Page \(pageNumber($0))") }, selection: Binding(get: { page }, set: { row = $0 }))
                .frame(height: isLow ? 92 : 172)
                .accessibilityLabel("Page")

            Slider(value: Binding(get: { Double(page) }, set: { value in
                let chosen = min(max(Int(value.rounded()), 0), max(pageRows - 1, 0))
                if chosen != page { row = chosen }
            }), in: 0...Double(max(pageRows - 1, 1))) {
                Text("Page")
            } minimumValueLabel: {
                Text(verbatim: "1".localizedDigits)
            } maximumValueLabel: {
                Text(verbatim: String(pageNumber(max(pageRows - 1, 0))).localizedDigits)
            }
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .tint(accent)
            .accessibilityValue(Text("Page \(pageNumber(page))"))
        }
    }

    // MARK: A juz

    private var juzGrid: some View {
        let columns = isLow ? 10 : 6
        return Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(Array(stride(from: 0, to: juzList.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(juzList[start..<min(start + columns, juzList.count)], id: \.self, content: tile)
                }
            }
        }
        .slideToChoose(juzList, places: places, space: Self.space, lit: $lit, choose: goToJuz)
    }

    private func tile(_ juz: Int) -> some View {
        let isHere = juz == juzSelection, isLit = juz == lit
        return Text(verbatim: String(juz).localizedDigits)
            .font(.body.weight(isHere || isLit ? .bold : .medium))
            .monospacedDigit()
            .foregroundStyle(isHere ? Color(.systemBackground) : .primary)
            .frame(maxWidth: .infinity, minHeight: isLow ? 36 : 44)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isHere ? accent : isLit ? accent.opacity(0.4) : Color.primary.opacity(0.08)))
            .scaleEffect(isLit && !reduceMotion ? 1.1 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isLit)
            .slideChoice(juz, places: places, space: Self.space, choose: goToJuz)
            .accessibilityLabel(Text("Juz \(juz)"))
            .accessibilityAddTraits(isHere ? .isSelected : [])
    }

    private func goToJuz(_ juz: Int) {
        settings.hapticFeedback()
        juzSelection = juz
        go()
    }
}

/// The wheel of pages. UIKit's own, not SwiftUI's: that one is told all its rows again at every change of the card it is
/// in, 604 of them, in the middle of a spin.
private struct PageWheel: UIViewRepresentable {
    let rows: Int
    let title: (Int) -> String
    @Binding var selection: Int

    func makeUIView(context: Context) -> UIPickerView {
        let wheel = UIPickerView()
        wheel.dataSource = context.coordinator
        wheel.delegate = context.coordinator
        wheel.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        wheel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return wheel
    }

    func updateUIView(_ wheel: UIPickerView, context: Context) {
        let told = context.coordinator
        told.parent = self
        if told.rows != rows {
            told.rows = rows
            wheel.reloadAllComponents()
            told.shown = nil
        }
        // Only a row that came from somewhere else (the slider, another page opened): a wheel that is spinning is never
        // set back to the row it last stood on.
        guard told.shown != selection, (0..<rows).contains(selection) else { return }
        told.shown = selection
        wheel.selectRow(selection, inComponent: 0, animated: false)
    }

    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIPickerView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 280, height: proposal.height ?? 172)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var parent: PageWheel
        var rows = 0
        /// The row the wheel was last put on or came to rest on.
        var shown: Int?
        private let font = UIFont.roundedSystemFont(ofSize: 22)

        init(_ parent: PageWheel) { self.parent = parent }

        func numberOfComponents(in wheel: UIPickerView) -> Int { 1 }
        func pickerView(_ wheel: UIPickerView, numberOfRowsInComponent component: Int) -> Int { rows }
        func pickerView(_ wheel: UIPickerView, rowHeightForComponent component: Int) -> CGFloat { 34 }

        func pickerView(_ wheel: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
            let label = view as? UILabel ?? UILabel()
            label.font = font
            label.textColor = .label
            label.textAlignment = .center
            label.text = parent.title(row)
            return label
        }

        func pickerView(_ wheel: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            shown = row
            if parent.selection != row { parent.selection = row }
        }
    }
}

/// The list reader's card: its own choices, seeded from where the list stands, so turning the wheel re-renders
/// nothing but itself.
private struct ReaderListJump: View {
    let target: ReaderJumpTarget
    let change: (ReaderJumpTarget) -> Void
    let close: () -> Void
    let goToPage: (Int) -> Void
    let goToJuz: (Int) -> Void
    @State private var pageSelection: Int
    @State private var juzSelection: Int
    @State private var typedText = ""
    @State private var showsTyped = false

    init(target: ReaderJumpTarget, place: ReaderPlace?, change: @escaping (ReaderJumpTarget) -> Void, close: @escaping () -> Void,
         goToPage: @escaping (Int) -> Void, goToJuz: @escaping (Int) -> Void) {
        self.target = target
        self.change = change
        self.close = close
        self.goToPage = goToPage
        self.goToJuz = goToJuz
        _pageSelection = State(initialValue: (place?.page ?? 1) - 1)
        _juzSelection = State(initialValue: place?.juz ?? 1)
    }

    var body: some View {
        ReaderJumpCard(target: target, pageRows: MushafPagination.madinahPages, pageNumber: { $0 + 1 },
                       juzList: Array(1...30), pageSelection: $pageSelection, juzSelection: $juzSelection,
                       typedText: $typedText, showsTyped: $showsTyped, change: change, cancel: close) {
            target == .page ? goToPage(pageSelection + 1) : goToJuz(juzSelection)
        } goTyped: {
            guard let n = Int(typedText.normalizingArabicIndicDigitsToWestern.trimmingCharacters(in: .whitespaces)) else { return }
            target == .page ? goToPage(min(max(n, 1), MushafPagination.madinahPages)) : goToJuz(min(max(n, 1), 30))
        }
    }
}
#endif

/// The pinned reader header strip - the ONLY observer of `AyahVisibilityModel`, so a scroll tick
/// re-renders this small strip instead of the whole reader. The drawing itself is handed back to
/// SurahView through `content`, called with the freshly-derived anchor state.
private struct ReaderPinnedHeader<Content: View>: View {
    @ObservedObject var visibility: AyahVisibilityModel
    @ViewBuilder let content: (_ anchorAyahID: Int?, _ isLastAyahVisible: Bool, _ nextSurahButtonVisible: Bool, _ scrollFraction: Double?) -> Content

    var body: some View {
        content(visibility.firstVisibleAyahID, visibility.isLastAyahVisible, visibility.nextSurahButtonVisible, visibility.scrollFraction)
    }
}

/// An ayah a link opens while the Quran tab already has a reader open (Abu, 2026-11-28: "If I am in
/// page mode and I open an ayah from an article or somewhere else instead of exiting page mode and
/// reopening can u just change the page?"). The tab used to pop its reader and push a new one 0.35 s
/// later, so the surah list slid past on the way; now it sends the ayah here and the open reader turns
/// to it with `goTo`, the landing a Choose Surah pick uses (the page in page mode, a scroll in list
/// mode). A subject, not a published value, so a reader mounted later never replays an old link; the
/// tab checks `wasTaken` and falls back to the old pop and push when no reader took it.
@MainActor
final class ReaderLinkLanding {
    static let shared = ReaderLinkLanding()
    private init() {}

    struct Request: Equatable {
        let token: Int
        /// The Quran tab that sent it (a Mac can have two windows, each with a reader open).
        let scope: UUID
        let surahID: Int
        let ayahID: Int
    }

    let requests = PassthroughSubject<Request, Never>()
    private var nextToken = 0
    private var lastTaken = 0

    /// Sends the landing; the token says whether a reader took it.
    func send(scope: UUID, surahID: Int, ayahID: Int) -> Int {
        nextToken += 1
        requests.send(Request(token: nextToken, scope: scope, surahID: surahID, ayahID: ayahID))
        return nextToken
    }

    func taken(_ request: Request) {
        lastTaken = max(lastTaken, request.token)
    }

    func wasTaken(_ token: Int) -> Bool {
        lastTaken >= token
    }
}

#if os(iOS)
/// The three ways to read a surah, one choice under the same three names wherever it is made: the reader's
/// menu under the surah's name and the Quran tab's ⋯ menu (Abu, 2026-12-21: "Printed Mushaf/Read as Text need to be
/// consistent"). Printed is `mushafPageLanguage` underneath, a page that draws the print, but to a reader it
/// is a way of reading, so the language menu does not list it.
enum ReadingLayout: CaseIterable, Identifiable {
    case list, pages, printed
    var id: Self { self }

    var title: String {
        switch self {
        case .list: return String(localized: "List")
        case .pages: return String(localized: "Pages")
        // Abu, 2026-12-21: "call it printed pdf maybe? If not just pdf".
        case .printed: return String(localized: "Printed PDF", comment: "The reader's layout: the printed mushaf, beside List and Pages. Two short words at most.")
        }
    }

    var systemImage: String {
        switch self {
        case .list: return "list.bullet.rectangle"
        case .pages: return "book"
        case .printed: return "doc.richtext"
        }
    }

    var choice: MenuChoice<ReadingLayout> { MenuChoice(self, title, systemImage: systemImage) }

    static func current(_ settings: Settings) -> ReadingLayout {
        guard settings.quranPageMode else { return .list }
        return settings.resolvedMushafPageLanguage.isPDF ? .printed : .pages
    }

    /// Printed is offered only where the riwayah's print is in the build.
    static func offered(_ settings: Settings) -> [ReadingLayout] {
        let tag = settings.displayQiraahForArabic ?? Settings.Riwayah.hafsTag
        return allCases.filter { $0 != .printed || MushafPDFLibrary.isAvailable(for: tag) }
    }

    /// Sets what the page draws. A page already set in a translation stays in it; only the print gives way
    /// to the Arabic.
    func setPageText(_ settings: Settings) {
        guard self != .list, settings.resolvedMushafPageLanguage.isPDF != (self == .printed) else { return }
        settings.mushafPageLanguage = self == .printed
            ? MushafPageLanguage.pdf.rawValue
            : MushafPageLanguage.arabic.rawValue
    }
}
#endif

struct SurahView: View {
    /// For the title pill's Dynamic Type ceiling (see `NavigationTitlePill`).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    /// Compact height (a phone in landscape): the title pill drops to one line (`surahTitlePill`).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// Compact width (an upright phone): the title pill shares the bar with two buttons (`titleRoom`).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// The highlighter's and the themes' wash strengths differ by scheme (`ayahWash`).
    @Environment(\.colorScheme) private var colorScheme
    #endif

    /// A phone in landscape, as one Bool the watch build can read too (`verticalSizeClass` is iOS
    /// only). The reading list uses it to take the sensor housing's width back - see
    /// `readerLandscapeWidth`.
    private var isCompactHeight: Bool {
        #if os(iOS)
        return verticalSizeClass == .compact
        #else
        return false
        #endif
    }
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    /// Playback STATE from the coalesced `NowPlayingState`; actions on the un-observed player
    /// (Phase 10.4: the raw player published 5-6 times per ayah advance, each a full reader pass).
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    private var quranPlayer: QuranPlayer { .shared }
    #if os(iOS)
    /// Play Word by Word's run (WordClipPlayer; publishes on start and stop only): its ayah is the
    /// playing row while the clips sound, washed like a recited one.
    @ObservedObject private var wordClips = WordClipPlayer.shared
    #endif
    /// The failure dialog publishes on `alerts`, not the player (see `PlaybackAlerts`).
    @ObservedObject private var playbackAlerts = QuranPlayer.shared.alerts

    @Environment(\.scenePhase) private var scenePhase

    @State private var searchText = ""
    /// The search bar's filter buttons (Match, Words, Without, Search In). This search only, never saved.
    @State private var searchFilters = QuranSearchFilters.readerSession()
    #if os(iOS)
    /// The Compact switch beside the search's count pill (`CompactResultsToggle`): every match as the
    /// tab-wide search draws it, one translation and only the lines that match, all in one card
    /// (`compactResults`), instead of the full reading row. Kept, so a reader who prefers it finds it on
    /// in the next surah.
    /// Since 2026-11-29 the same switch makes the reading list compact too (`AyahRow.compact`, also in
    /// the title menu; Abu: "a button for list and Quran view and Hadith to make everything compact"):
    /// one switch, so compact is compact everywhere in the reader.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false
    #endif
    @State private var showSearchFilterSheet = false
    /// Scroll-visibility tracking, deliberately NOT observed by this view - see `AyahVisibilityModel`.
    @State private var visibility = AyahVisibilityModel()
    /// The ayah the app is drawing attention to, shared by BOTH readers so a highlight survives a switch
    /// between list and page mode. Set when opening to an ayah (last-read / search hit), when switching
    /// reading modes, and when tapping an ayah; cleared by tapping it again or highlighting another.
    @State private var highlightedAyah: HighlightedAyahRef? = nil
    /// Whether the in-page find bar (page mode only) is open. Owned here because the search button lives in
    /// this view's bottom bar; the search itself runs inside `SurahPageReader`, which owns the pages.
    @State private var pageSearchActive = false
    #if os(iOS)
    @State private var searchCommandID = UUID()
    /// The list's page or juz wheel, when it is up (`listJumpOverlay`).
    @State private var listJump: ReaderJumpTarget?
    /// The search button's field is up in the list's bottom row, and each ask for its keyboard (`openReaderSearch`).
    @State private var listSearchOpen = false
    @State private var listSearchFocus = 0
    /// The search is on its way out: the bar and the matches are leaving, the typed text not gone yet (`closeListSearch`).
    @State private var searchLeaves = false
    #endif
    /// Apple Music-style bar minimization for the LIST reader: true while scrolling down. Page mode is
    /// deliberately exempt - its bottom inset height feeds the page-fit geometry, and a shrinking bar there
    /// would re-fit every cached page mid-scroll.
    @State private var barsCollapsed = false
    /// True while the reader's finger is on the list (or a flick is still coasting) - see
    /// `trackUserScrollTouch`. Playback's follow-scroll defers to it: holding an ayah to read it must
    /// not be yanked away when the reciter moves on.
    /// Whether the reader is under the user's finger (the follow-the-recitation scroll yields to it).
    /// A reference box, not @State: nothing in the view tree renders from it, yet as @State each flip
    /// (two per flick) re-ran the whole reader and re-inited every row (Phase 10.4).
    @State private var userTouching = TouchFlag()
    /// The list owes the reciter one move: an ayah began while the app was off the screen (see the
    /// `nowPlaying.currentAyahNumber` handler). A box, so writing it redraws nothing.
    @State private var followDebt = ReaderFollowDebt()
    /// The landing `scrollToAyah` is checking; a newer one retires it.
    @State private var listLanding = ListLandingGeneration()

    // Multi-select mode (list reader): pick several ayahs, then act on all of them at once.
    @State private var isSelectingAyahs = false
    /// Keyed by (surah, ayah), NOT by ayah id: in page mode the reader pages freely while select mode is on,
    /// and a page can carry the tail of one surah and the head of the next - so the selection has to name the
    /// surah of every ayah in it (user rule: "allow me to select across multiple pages").
    @State private var selectedAyahs: Set<HighlightedAyahRef> = []
    /// The ayah checked last by hand, which a hold on another ayah selects the run FROM
    /// (`extendSelection`). Only trusted while it is still in the selection, so the places that
    /// empty the selection need not clear it.
    @State private var selectionAnchor: HighlightedAyahRef?
    /// The ayahs the LIST is showing while a search narrows it (its results and its AI matches), nil
    /// with no query: what select mode's Select All covers then, not the whole surah behind them. A reference
    /// box the list writes as it is built (`ayahListScreen`), like `userTouching`: unobserved, since
    /// it only changes when the list itself is rebuilt, and the bar that reads it is rebuilt with it.
    @State private var listedSearchResults = ListedAyahs()
    /// The ayahs of the mushaf page on screen: page mode's Select All covers these, not the surah.
    @State private var pageOnScreen = OnScreenAyahRefs()
    /// Ayahs pinning their own display choices (beginner spacing, tajweed, tashkeel, dots, ...) - the bulk
    /// "Settings" menu and the per-ayah menu write the same shared store, so the list rows, the ayah
    /// preview cards and the mushaf page composer all agree, and the choice survives a row being recycled.
    @ObservedObject private var displayOverrides = AyahDisplayOverrides.shared
    #if os(iOS)
    /// The lit themes' washes on the rows (see `ThemeHighlights`).
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    /// Test Mode (see `QuranTestMode`): which ayahs hide, handed to each row as its `testVeil`. It
    /// publishes only on a tap or a recitation advance, both of which re-run this view already.
    @ObservedObject private var testMode = QuranTestMode.shared
    /// This reader's hold on Test Mode, for "Turn Off When Leaving the Reader" (`QuranTestReaderLease`).
    @StateObject private var testModeLease = QuranTestReaderLease()
    #endif
    @State private var showBulkNoteSheet = false
    /// The share editor for the whole selection (`ShareAyahSheet(refs:)`), from the bar's Share.
    @State private var showBulkShareSheet = false
    @State private var bulkNoteDraft = ""
    @State private var confirmBulkUnbookmark = false
    /// This reader's hold on the surah's prepared ayahs (see `listAyahs`). A plain reference, not
    /// view state: the copies are the same values the first render already read from the shared
    /// prepared cache, so filling them when the reader appears must not ask for a second render of
    /// every row (measured 2026-12-14).
    @State private var copies = QiraahCopies()
    @State private var cachedSearchBlobByAyahID: [Int: String] = [:]
    @State private var searchBlobPrewarmKey: String? = nil
    @State private var scrollDown: Int? = nil
    @State private var pendingScrollAfterSearchClear: Int? = nil
    /// The ayah at the top of the list when a search was started, to go back to when it is cancelled: the
    /// matches took the list to their own top, and cancelling left the reader at the start of the surah.
    @State private var placeBeforeSearch: Int?

    #if os(iOS)
    // In-surah AI search: the same "quran-en" corpus the Quran tab uses (one vector cache), with
    // hits filtered to THIS surah - "patience" finds the sabr ayahs of the surah being read even
    // when the exact word never appears in the translation.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @Environment(\.appearance) private var appearance
    #if os(iOS)
    /// The ONE sheet host for every ayah row (Phase 5 step 6); see `AyahRowSheetKind`.
    @State private var rowSheet: AyahRowSheetRequest?
    #endif
    @State private var surahAIHits: [(ayah: Int, score: Float)] = []
    @State private var surahAISearchTask: Task<Void, Never>?
    #if os(iOS)
    /// What the corpus knows of the typed Arabic words' roots (`ReaderQuranSearch.typedRoots`): the
    /// Word | Root switch is offered on them, and its caption names them.
    @State private var searchRoots: QuranRankedSearch.Outcome?
    /// How far the search reaches (`ReaderFindScope`), one search at a time: the next opens on the surah again.
    @State private var findScope: ReaderFindScope = .surah
    /// The match the search bar's arrows stand on, lit in the results; nil until the first step.
    @State private var steppedMatch: HighlightedAyahRef?
    /// What the whole-Quran engines last answered (`landWideFind`): the Page and Quran scopes' matches, and under
    /// Root this surah's too (Abu, 2026-12-21: Word or Root at the top of every Quran search).
    @State private var wideFind = ReaderWideFind()
    /// The page the search was started on, which its Page scope looks in: once letters are typed the rows on screen
    /// are the matches.
    @State private var searchPage: Int?
    @State private var findRowsMemo = FindRowsMemo()

    private var wideAsk: ReaderWideAsk {
        ReaderWideAsk(text: searchText, filters: searchFilters, riwayah: settings.displayQiraahForArabic, scans: true)
    }

    /// Lands the engines' answer to what was typed. Debounced like the tab's own search; a newer ask cancels this
    /// one (`.task(id:)`).
    @MainActor
    private func landWideFind(_ ask: ReaderWideAsk) async {
        guard !ask.isEmpty else {
            if searchRoots != nil { searchRoots = nil }
            if !wideFind.ask.isEmpty || !wideFind.refs.isEmpty { wideFind = ReaderWideFind(stamp: wideFind.stamp + 1) }
            return
        }
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard !Task.isCancelled, let answered = await ReaderWideFind.answer(to: ask, filters: searchFilters),
              !Task.isCancelled, ask == wideAsk else { return }
        var find = answered.find
        find.stamp = wideFind.stamp + 1
        searchRoots = answered.roots
        wideFind = find
    }

    /// A match of the Page or the Quran scope, which can be another surah's.
    fileprivate struct FindRow {
        let key: String
        let surah: Surah
        let ayah: Ayah
    }

    /// Each scope's rows for the answer in hand: a common word is thousands of ayahs, and the list asks on every pass.
    fileprivate final class FindRowsMemo {
        var kept: [ReaderFindScope: (key: String, rows: [FindRow])] = [:]
    }

    private func findRows(_ scope: ReaderFindScope) -> [FindRow] {
        guard !wideFind.refs.isEmpty else { return [] }
        let qiraah = settings.displayQiraahForArabic
        let page = searchPage ?? surah.pageStart ?? 1
        let key = "\(wideFind.stamp)|\(scope == .page ? page : 0)|\(qiraah ?? "")"
        if let kept = findRowsMemo.kept[scope], kept.key == key { return kept.rows }
        let onPage = scope == .page ? MushafPagination.ayahKeys(onPage: page, quran: quranData.quran, qiraah: qiraah) : nil
        let rows = wideFind.refs.compactMap { ref -> FindRow? in
            if let onPage, !onPage.contains(QuranSearchScope.key(surah: ref.surahID, ayah: ref.ayahID)) { return nil }
            guard let surah = quranData.surah(ref.surahID), let ayah = quranData.ayah(surah: ref.surahID, ayah: ref.ayahID) else { return nil }
            return FindRow(key: surah.ayahKey(ayah.id), surah: surah, ayah: ayah)
        }
        findRowsMemo.kept[scope] = (key, rows)
        return rows
    }

    /// The counts on the switch. This surah's are the rows the list has just made; the others wait on the engines.
    private var findCounts: ReaderFindCounts? {
        guard let inSurah = listedSearchResults.inSurah else { return nil }
        let ask = wideAsk
        let answered = !ask.isEmpty && wideFind.ask == ask
        // Under Root this surah's rows wait on the engines too (`rootAyahs`).
        let waits = !ask.isEmpty && !answered
        return ReaderFindCounts(page: answered ? findRows(.page).count : nil,
                                surah: waits && ask.byRoot ? nil : inSurah,
                                quran: answered ? findRows(.quran).count : nil,
                                counting: !waits ? [] : ask.byRoot ? [.page, .surah, .quran] : [.page, .quran])
    }

    /// The scope in force waits on the engines for the text now in the field.
    private var findIsCounting: Bool { findCounts?.counting.contains(findScope) ?? false }

    private var findScopes: [ReaderFindScope] {
        [.page, .surah, .quran]
    }

    private func chooseFindScope(_ scope: ReaderFindScope) {
        guard scope != findScope else { return }
        settings.hapticFeedback()
        findScope = scope
        steppedMatch = nil
    }

    /// The previous or next match, as on the page: lit and brought to the middle, round from the last to the first.
    /// The rows here are the matches themselves, so the reader stays among them; a tap opens the one in hand.
    private func stepMatch(_ by: Int, proxy: ScrollViewProxy) {
        guard let matches = listedSearchResults.matches, !matches.isEmpty else { return }
        settings.hapticFeedback()
        endEditing()
        let at = steppedMatch.flatMap { matches.firstIndex(of: $0) }
        let next = matches[at.map { ($0 + by + matches.count) % matches.count } ?? (by > 0 ? 0 : matches.count - 1)]
        withAnimation(.easeInOut(duration: 0.15)) { steppedMatch = next }
        guard let key = quranData.surah(next.surahID)?.ayahKey(next.ayahID) else { return }
        // After the update that lights it: a List scrolled in the update that changes its rows can crash.
        DispatchQueue.main.async {
            withAnimation {
                proxy.scrollTo(key, anchor: .center)
                if next.surahID == surah.id { proxy.scrollTo(next.ayahID, anchor: .center) }
            }
        }
    }

    /// The arrows, once words are typed. Not for "page" and "juz" alone, which list the dividers.
    @ViewBuilder
    private func matchStepper(proxy: ScrollViewProxy) -> some View {
        if let matches = listedSearchResults.matches {
            ReaderFindStepper(current: steppedMatch.flatMap { matches.firstIndex(of: $0) }.map { $0 + 1 } ?? 0,
                              count: matches.count, counting: findIsCounting) { stepMatch($0, proxy: proxy) }
        }
    }

    /// The roots of the text now in the field, or nil while the answer in hand is for another text.
    private var knownSearchRoots: QuranRankedSearch.Outcome? {
        guard let known = searchRoots, known.asked == wideAsk.words else { return nil }
        return known
    }

    /// Under Root, this surah's ayahs holding a word of the typed word's root. Nil until the first answer lands, and
    /// whenever the search is by the word.
    private var rootAyahs: Set<Int>? {
        guard wideFind.ask.byRoot else { return nil }
        return Set(wideFind.refs.lazy.filter { $0.surahID == surah.id }.map(\.ayahID))
    }

    /// The words a Root row lights, by place; none for a search by the word.
    private func rootWords(for ayahID: Int, in surahID: Int? = nil) -> [Int] {
        guard searchFilters.byRoot, !searchText.isEmpty else { return [] }
        return wideFind.words[QuranSearchScope.key(surah: surahID ?? surah.id, ayah: ayahID)] ?? []
    }
    /// The ASK AI row's chat: a surah's search asks as the Quran tab's and a hadith book's do (Abu,
    /// 2026-12-13: consistency between the Quran and the Hadith).
    @State private var showAskAI = false
    #endif

    /// English text queries only - references ("5:3"), page/juz lookups, Arabic, and the boolean
    /// grammar (`=`, `#`) all belong to the keyword pipeline.
    private var surahAIQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicLetters
            && trimmed.rangeOfCharacter(from: .decimalDigits) == nil
            && !trimmed.contains("=") && !trimmed.contains("#")
    }

    private func runSurahAISearch(query: String) {
        surahAISearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard surahAIQueryEligible else {
            if !surahAIHits.isEmpty { surahAIHits = [] }
            return
        }
        QuranSemanticCorpus.prepare(quranData: quranData, engine: semanticEngine)

        surahAISearchTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            // Over-fetch from the whole-Quran corpus, then keep this surah's rows: filtering after
            // ranking beats a per-surah corpus (114 vector caches for the same text).
            let results = await semanticEngine.search(corpusID: QuranSemanticCorpus.id, query: trimmed, limit: 64)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                surahAIHits = results.compactMap { result in
                    guard QuranSemanticCorpus.ayahMap.indices.contains(result.index) else { return nil }
                    let ref = QuranSemanticCorpus.ayahMap[result.index]
                    guard ref.surah == surah.id else { return nil }
                    // The corpus numbers by Hafs, the row by the displayed riwayah.
                    return (ayah: QiraahComparison.readerNumber(forHafs: ref.ayah, surahID: ref.surah), score: result.score)
                }
                .prefix(8).map { $0 }
            }
        }
    }
    #endif
    @State private var didScrollDown = false
    /// The search term that travelled with this navigation (a tapped text-search hit): the target ayah
    /// renders its matched snippet in ACCENT - no background tint - until the reader touches it.
    @State private var arrivalTerm: String? = nil
    /// The arrival's words by place (`AyahArrivalTerm.set(words:)`); read only beside `arrivalTerm`.
    @State private var arrivalWords: [Int] = []
    @State private var arrivalAyahID: Int? = nil
    @State private var showingSettingsSheet = false
    /// The settings page of the text on screen, from the book's menu: the Arabic's, the English's or other languages'.
    @State private var textSettingsPage: SettingsQuranPage?
    /// The app's own Appearance page, from the book's Background (`ReaderBackgroundRow`).
    @State private var showingAppearanceSheet = false
    #if DEBUG
    /// `-launchReaderSettings` presents the sheet once per process (see onAppear).
    private static var didAutoPresentReaderSettings = false
    #endif
    @State private var showAlert = false
    @State private var showCustomRangeSheet = false
    /// In page mode the reader crosses surah boundaries, so the toolbar must follow the page rather than the
    /// surah this view was opened with. `nil` in list mode, where `surah` never changes.
    @State private var pageSurah: Surah?
    private var displayedSurah: Surah { pageSurah ?? surah }
    /// Bumped on every in-place surah navigation so the page reader re-seeds even when the target
    /// EQUALS the `surah` prop (whose `.onChange` then never fires) - the page-mode "Choose Surah" fix.
    @State private var pageJumpToken = 0
    /// Whether the CURRENT `pageJumpToken` was bumped by playback ("go to what's playing" / starting a
    /// recitation whose ayah is on another page). The page reader turns the page for those and lands
    /// instantly for a deliberate surah/search navigation. Every writer of `pageJumpToken` sets this.

    @State private var showSurahInfoSheet = false
    @State private var showReciterPickerSheet = false
    @State private var showSurahPickerSheet = false
    /// The surah Choose Surah picked, navigated to from the picker sheet's `onDismiss` rather than from
    /// the pick itself.
    ///
    /// The pick used to navigate 0.15 s after closing the sheet - inside its own dismissal animation.
    /// Swapping the surah there re-published this whole reader (and wrote `recordSurahOpened`, an
    /// @AppStorage write, which republishes from the root) while UIKit was still tearing the sheet's
    /// controller down, and the presentation stack never recovered: the picker closed, the surah
    /// changed, and from then on NOTHING would present - not a row's actions sheet, not Surah Info,
    /// not Revelation Info (user report). `onDismiss` runs after the animation has finished and the
    /// controller is gone, which is the only safe moment to touch the host.
    ///
    /// An ayah rides along since 2026-09-21: the sheet is the Quran tab's whole list now
    /// (`QuranView.picker`), so a pick can be a search hit, a juz row or a page row, not only a surah.
    @State private var pendingPicked: (surah: Surah, ayah: Int?)?
    @State private var confirmConvertQiraahToHafs = false
    /// Consent dialog for switching a beta riwayah's page text from the (exact) facsimile
    /// to its beta transcription.
    @State private var confirmBetaTextSwitch = false
    @State private var isAyahSearchFocused = false
    /// Drives the title-tap chooser (Choose Surah / Surah Info / Select Ayahs).
    @State private var showTitleMenu = false
    /// Counts one "surah opened" per view instance (re-appearing after a pushed sub-view doesn't re-count).
    @State private var didRecordOpen = false
    /// The route (the surah and ayah this view was opened with) whose arrival highlight `onAppear` has
    /// already applied; an ayah of 0 stands for "no ayah named". See the note in `onAppear`.
    @State private var arrivalHighlightRoute: HighlightedAyahRef?
    @State private var khatmOverviewPercent: Int = 0
    @State private var khatmOverviewLastSignature: Int = 0
    /// The surah this view was opened with. `surah` below may differ once the user moves to another surah.
    let initialSurah: Surah
    let initialAyah: Int?
    var onSelectSurah: ((Int) -> Void)? = nil
    /// Column navigation's ayah-aware twin of `onSelectSurah`: re-points the parent's detail route at a
    /// surah AND an ayah within it. Used by "go to what's playing", which has to land on an ayah of a
    /// surah the reader isn't currently showing. Nil in stack navigation, where the surah is swapped in
    /// place instead.
    var onSelectAyah: ((Int, Int?) -> Void)? = nil
    /// Set on the reader the Quran tab's stack holds, to that tab's id: a link to an ayah turns THIS
    /// reader to it (`ReaderLinkLanding`). Nil in column navigation, where the link re-points the route.
    var linkScope: UUID? = nil

    /// Set when the user goes to the previous/next surah or picks one - the view swaps the surah **in place**
    /// instead of pushing another `SurahView` onto the stack. `onChange(of: surah.id)` already rebuilds the
    /// caches and resets the scroll, so everything downstream refreshes for free.
    /// (Only ever used in stack navigation; the column-navigation path goes through `onSelectSurah`, which
    /// lets the parent swap the detail, so the two never fight.)
    @State private var swappedSurah: Surah?

    /// Where to land after flipping between list and page mode: the ayah that was at the top of the screen
    /// (list → page) or the first ayah of the page you were on (page → list). Set by `toggleReadingMode()` and
    /// consumed by whichever reader mounts next, so the switch keeps your place instead of jumping to the top
    /// of the surah. Cleared on a surah swap, which has its own target.
    @State private var modeSwitchAyah: Int?

    /// The page reader's reading position: the surah + ayah a navigation landed on, else the first row of
    /// the mushaf page on screen (`MushafPagination.readingPosition`). This is where leaving page mode lands
    /// when nothing is marked - and after Choose Surah picked a surah that opens partway down its page, that
    /// is the picked surah, not the one the page begins with.
    @State private var pageAnchor: (surahID: Int, ayahID: Int)?

    #if os(iOS)
    /// The skeleton this reader opens on, and goes behind while the list changes for the mushaf or for
    /// another surah's (`PageOpening.cover`). Not where a wide screen's column turns the mushaf to another
    /// surah, which makes a new reader: a page turned to is never a placeholder.
    @State private var opening: PageOpening
    #endif

    var surah: Surah { swappedSurah ?? initialSurah }
    /// The requested ayah only applies to the surah we were opened with - after a swap we open at the top - 
    /// unless a mode switch just named an ayah to land on, which wins over both.
    var ayah: Int? { modeSwitchAyah ?? (swappedSurah == nil ? initialAyah : nil) }

    init(
        surah: Surah,
        ayah: Int? = nil,
        onSelectSurah: ((Int) -> Void)? = nil,
        onSelectAyah: ((Int, Int?) -> Void)? = nil,
        linkScope: UUID? = nil
    ) {
        self.initialSurah = surah
        self.initialAyah = ayah
        self.onSelectSurah = onSelectSurah
        self.onSelectAyah = onSelectAyah
        self.linkScope = linkScope
        #if os(iOS)
        _opening = State(initialValue: PageOpening(shown: onSelectSurah != nil && Settings.shared.quranPageMode))
        #endif
        // A reader opened AT an ayah starts with that ayah marked. `onAppear` sets the same mark
        // (see "Opening to a specific ayah SELECTS it" there); set only there, the mark arrived
        // after the first render and every row was built a second time for it.
        if let ayah {
            _highlightedAyah = State(initialValue: HighlightedAyahRef(surahID: surah.id, ayahID: ayah))
        }
    }

    /// See `copies`.
    private final class QiraahCopies {
        var ayahs: [Ayah] = []
        var ayahByID: [Int: Ayah] = [:]
        var key = ""
        var surahID: Int?
    }

    private final class PreparedSurahCache {
        let ayahs: [Ayah]
        let ayahByID: [Int: Ayah]

        init(
            ayahs: [Ayah],
            ayahByID: [Int: Ayah]
        ) {
            self.ayahs = ayahs
            self.ayahByID = ayahByID
        }
    }

    private final class PreparedSurahSearchCache {
        let searchBlobByAyahID: [Int: String]

        init(searchBlobByAyahID: [Int: String]) {
            self.searchBlobByAyahID = searchBlobByAyahID
        }
    }

    nonisolated(unsafe) private static let preparedSurahCache: NSCache<NSString, PreparedSurahCache> = {
        let cache = NSCache<NSString, PreparedSurahCache>()
        cache.countLimit = AppPerformance.preparedSurahCacheLimit
        return cache
    }()

    private static let preparedSurahSearchCache: NSCache<NSString, PreparedSurahSearchCache> = {
        let cache = NSCache<NSString, PreparedSurahSearchCache>()
        cache.countLimit = AppPerformance.preparedSurahCacheLimit
        return cache
    }()

    @MainActor private static var visibleAyahMemoryByRoute: [String: Int] = [:]

    private static let arFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "ar")
        return f
    }()

    private func arabicToEnglishNumber(_ arabicNumber: String) -> Int? {
        SurahView.arFormatter.number(from: arabicNumber)?.intValue
    }

    #if os(iOS)
    /// The Quran tab's `askAISection` rule for a surah's search: Apple Intelligence on, the AI lane
    /// not filtered out, three letters or more, and not a bare number or reference ("255", "2:255").
    private var surahAskAIApplies: Bool {
        let words = QuranSearchFilters.plainWords(searchText)
        let bareReference = words.allSatisfy { $0.isNumber || $0.isWhitespace || ":.,-\u{060C}".contains($0) }
        return OnDeviceAsk.isAvailable && searchFilters.shows(.ai) && words.count >= 3 && !bareReference
    }

    /// The Quran tab's `askPromptRow`, word for word.
    private var surahAskPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(QuranSearchFilters.plainWords(searchText))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    #endif

    private var isSearchingAyahs: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The row's render signature, which `AyahRow`'s `==` folds (see Equatable render signatures:
    /// `==` must fold every field a row's body reads).
    ///
    /// The INTERFACE WIDTH is part of it (Abu, 2026-10-07: "going from horizontal to vertical or vice
    /// versa ruins list"). `AyahRow` is `Equatable` and its `==` compared 14 fields, none of which a
    /// rotation changes - so after a rotation SwiftUI considered every surviving row equal to its old
    /// value and never re-ran its body. Traced: `WordByWordTextView.updateUIView` fired 16 times and
    /// its LAST call was `width=794` in landscape; nothing arrived when the interface came back to
    /// 402pt. The row therefore kept 794pt of TextKit layout inside a ~338pt card, and because nothing
    /// above that view clips (a view's own drawing fills its bounds whatever `clipsToBounds` says) the
    /// overflow PAINTED outside the row: Arabic and English ran off both sides and the List scrolled sideways.
    ///
    /// Folding the width in means a rotation changes the signature, `==` returns false, and the rows
    /// re-render against the new geometry. It is the width and not the size class because an iPad
    /// split-view resize changes the former without changing the latter.
    private var ayahRowRenderSettingsSignature: String {
        #if os(iOS)
        return "\(settings.ayahRenderSettingsSignature)|w\(Int(interfaceWidthForRender))"
        #else
        return settings.ayahRenderSettingsSignature
        #endif
    }

    #if os(iOS)
    /// The width the rows are laid out against, rounded to a point so a sub-pixel jitter cannot churn
    /// the signature.
    private var interfaceWidthForRender: CGFloat {
        // The WINDOW's width, not `screen.bounds.width`: the screen's bounds are the physical panel and
        // stay 402pt through a rotation on this device, so keying the signature to them changed nothing
        // and the rows never re-rendered. The window follows the interface.
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .bounds.width ?? 0
    }
    #endif

    #if os(iOS)
    /// Presents one of a row's sheets. A request while another sheet is up (the actions sheet asking
    /// for tafsir) closes that one first: UIKit can't present a second sheet while the first is
    /// still animating away.
    private func presentRowSheet(_ kind: AyahRowSheetKind, surah: Surah, ayah: Ayah) {
        let request = AyahRowSheetRequest(surah: surah, ayah: ayah, kind: kind)
        guard rowSheet != nil else {
            rowSheet = request
            return
        }
        // "Keep Sheet Open": present the second sheet ON TOP of the actions sheet instead of
        // swapping it out, so dismissing it lands back on the actions (Abu, 2026-09-19). The
        // actions sheet hosts the stacked one itself - `AyahActionsSheet.stackedSheet` - because a
        // sheet presented from THIS host while its own sheet is up is simply dropped by SwiftUI.
        if settings.keepAyahSheetOpen, case .secondary(let secondary) = kind,
           let current = rowSheet, case .actions = current.kind,
           current.surah.id == surah.id, current.ayah.id == ayah.id {
            AyahSheetStack.shared.present(secondary)
            return
        }
        rowSheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            rowSheet = request
        }
    }

    /// The kind of the sheet currently up for this ayah, or nil (the row's `openSheet` input).
    private func openRowSheet(surahID: Int, ayahID: Int) -> AyahRowSheetKind? {
        guard let rowSheet, rowSheet.surah.id == surahID, rowSheet.ayah.id == ayahID else { return nil }
        return rowSheet.kind
    }

    /// The ayah whose ACTIONS sheet is up, for the page reader's long-press tint - the page-mode twin of
    /// `openRowSheet`. Only the actions sheet: with "Keep Sheet Open" off, the secondary it asks for
    /// replaces it, and the tint goes with it, exactly as it did when the page owned the sheet.
    private var pageActionsSheetAyah: HighlightedAyahRef? {
        guard let rowSheet, case .actions = rowSheet.kind else { return nil }
        return HighlightedAyahRef(surahID: rowSheet.surah.id, ayahID: rowSheet.ayah.id)
    }
    #endif

    private func markKhatmViewedIfNeeded(_ ayahID: Int) {
        guard !isSearchingAyahs else { return }
        // A surah opened at an ayah lays its first rows out at the top before the list lands: passed over, not
        // read. Opening 18:50 from a bookmark marked 18:1 to 18:5 in the khatm and the revision plan. A row
        // above the landing counts only if it is still on screen once the landing is over (2026-12-26).
        if let target = visibility.landingAyahID ?? (copies.surahID == surah.id ? nil : ayah), ayahID < target {
            let surahID = surah.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.1) {
                guard surah.id == surahID, !isSearchingAyahs, visibility.visibleAyahIDs.contains(ayahID) else { return }
                markRead(surah: surahID, ayah: ayahID)
            }
            return
        }
        markRead(surah: surah.id, ayah: ayahID)
    }

    private func markRead(surah: Int, ayah: Int) {
        #if os(iOS)
        // The Revision plan counts an ayah of its set as revised when it is read, in EVERY sort mode
        // (a reader revising is rarely in Khatm mode) and whatever the Automatic Khatm Completion
        // switch says: that switch is the khatm's, and the planner's footer promises the count for
        // any reading in the app. A no-op without a plan. iOS only: the plan lives in
        // QuranRevisionPlan.swift, which the watch does not compile.
        settings.noteRevisionAyahRead(surah: surah, ayah: ayah)
        // A khatm plan counts what is read in every order too, as its page says: read in Surah order, the
        // default, its day stayed at zero (2026-12-25).
        let countsForKhatm = settings.quranSortMode == .khatm || settings.quranPlan != nil
        #else
        let countsForKhatm = settings.quranSortMode == .khatm
        #endif
        guard settings.automaticKhatmCompletion, countsForKhatm else { return }
        #if os(iOS)
        settings.noteKhatmAyahRead(surah: surah, ayah: ayah)
        #endif
        settings.markKhatmAyahComplete(surah: surah, ayah: ayah)
    }

    private var shouldShowKhatmProgress: Bool {
        settings.quranSortMode == .khatm && !isSearchingAyahs
    }

    private var khatmCompletedAyahCount: Int {
        settings.khatmCompletedCount(for: surah)
    }

    private var khatmCompletionPercent: Int {
        guard surah.numberOfAyahs > 0 else { return 0 }
        return QuranData.wholePercent(khatmCompletedAyahCount, of: surah.numberOfAyahs)
    }

    private struct PageJuzQuery {
        let page: Int?
        let juz: Int?
    }

    private enum DividerKeywordMode {
        case page
        case juz
    }

    private func boundaryDividerStyleEquals(_ lhs: BoundaryDividerStyle, _ rhs: BoundaryDividerStyle) -> Bool {
        switch (lhs, rhs) {
        case (.allGreen, .allGreen),
             (.allSecondary, .allSecondary),
             (.pageAccentJuzSecondary, .pageAccentJuzSecondary),
             (.allAccent, .allAccent):
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private func listBoundaryDivider(model: BoundaryDividerModel, nextAyahID: Int? = nil, showAyahPreview: Bool = false, showAyahLabel: Bool = true) -> some View {
        #if os(iOS)
        let standsBare = searchText.isEmpty
        #else
        let standsBare = false
        #endif
        if standsBare {
            // On the reader's own ground, between the ayahs' cards: in a card of its own it read as one more ayah.
            boundaryDivider(model: model, nextAyahID: nextAyahID)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                .listRowBackground(Color.clear)
                #if os(iOS)
                .listRowSeparator(.hidden)
                #endif
        } else if settings.defaultView {
            boundaryDivider(model: model, nextAyahID: nextAyahID, showAyahPreview: showAyahPreview, showAyahLabel: showAyahLabel)
        } else {
            VStack {
                boundaryDivider(model: model, nextAyahID: nextAyahID, showAyahPreview: showAyahPreview, showAyahLabel: showAyahLabel)

                Divider()
                    .padding(.top, 7)
            }
            #if os(iOS)
            .listRowSeparator(.hidden)
            #endif
        }
    }
    private func boundaryDividerEquals(_ lhs: BoundaryDividerModel?, _ rhs: BoundaryDividerModel?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            return true
        case let (l?, r?):
            return l.text == r.text &&
                l.pageSegment == r.pageSegment &&
                l.juzSegment == r.juzSegment &&
                boundaryDividerStyleEquals(l.style, r.style)
        default:
            return false
        }
    }

    private func boundaryDividerID(_ model: BoundaryDividerModel) -> String {
        let juz = model.juzSegment ?? ""
        let style: String
        switch model.style {
        case .allGreen: style = "allGreen"
        case .allSecondary: style = "allSecondary"
        case .pageAccentJuzSecondary: style = "pageAccentJuzSecondary"
        case .allAccent: style = "allAccent"
        }
        return "\(model.text)|\(model.pageSegment)|\(juz)|\(style)"
    }

    /// Ayah row id to scroll to after clearing search (first ayah following this boundary).
    private func scrollTargetAyahID(
        forDivider model: BoundaryDividerModel,
        boundaryModel: SurahBoundaryModel,
        ayahsForQiraah: [Ayah]
    ) -> Int? {
        if let start = boundaryModel.startDivider, boundaryDividerEquals(start, model) {
            return ayahsForQiraah.first?.id
        }
        for ayah in ayahsForQiraah {
            if let d = boundaryModel.dividerBeforeAyah[ayah.id], boundaryDividerEquals(d, model) {
                return ayah.id
            }
        }
        if let end = boundaryModel.endOfSurahDivider, boundaryDividerEquals(end, model) {
            return ayahsForQiraah.last?.id
        }
        if let end = boundaryModel.endDivider, boundaryDividerEquals(end, model) {
            return ayahsForQiraah.last?.id
        }
        return nil
    }

    private func boundaryText(for ayah: Ayah) -> String? {
        if let page = ayah.page, let juz = ayah.juz {
            return "\(mushafPageLabel(forAbsolutePage: page, in: surah)) • Juzʾ \(juz)"
        }
        if let page = ayah.page {
            return mushafPageLabel(forAbsolutePage: page, in: surah)
        }
        if let juz = ayah.juz {
            return "Juzʾ \(juz)"
        }
        return nil
    }

    private func parsePageJuzQuery(from raw: String) -> PageJuzQuery {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return PageJuzQuery(page: nil, juz: nil) }

        let lowered = trimmed.lowercased()

        if lowered.hasPrefix("page ") {
            let valueText = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
            let n = Int(valueText) ?? arabicToEnglishNumber(valueText)
            // Derived from the data like QuranView's `totalMushafPages`, not the old hardcoded 630:
            // "page 620" silently matched nothing, and a hardcoded bound drifts if the mushaf changes.
            let lastPage = quranData.surah(114)?.pageEnd ?? 604
            if let n, (1...lastPage).contains(n) { return PageJuzQuery(page: n, juz: nil) }
            return PageJuzQuery(page: nil, juz: nil)
        }

        if lowered.hasPrefix("juz ") {
            let valueText = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
            // Accept a juz name (Arabic or transliteration) as well as a number, matching QuranView.
            let n = quranData.resolveJuzIdentifier(valueText) ?? Int(valueText) ?? arabicToEnglishNumber(valueText)
            if let n, (1...30).contains(n) { return PageJuzQuery(page: nil, juz: n) }
            return PageJuzQuery(page: nil, juz: nil)
        }

        return PageJuzQuery(page: nil, juz: nil)
    }

    private func parseAyahNumberQuery(from raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lowered = trimmed.lowercased()
        let prefixes = ["ayah ", "ayahs ", "aayah ", "aayahs ", "verse ", "verses "]
        for prefix in prefixes where lowered.hasPrefix(prefix) {
            let valueText = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if let n = Int(valueText) ?? arabicToEnglishNumber(valueText), n >= 1 {
                return n
            }
        }

        // "5:5" typed inside surah 5 is this surah's ayah 5 - the reference form the Quran tab's
        // search takes, so the same query answers the same way in both places. Read as text, its
        // digits ("55") matched ayah 55's number in the search blob instead (Abu, 2026-09-05).
        let referenceParts = QuranData.referenceText(trimmed).split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }
        if referenceParts.count == 2,
           let surahPart = Int(referenceParts[0]) ?? arabicToEnglishNumber(referenceParts[0]),
           let ayahPart = Int(referenceParts[1]) ?? arabicToEnglishNumber(referenceParts[1]) {
            // Another surah's ayah is not in this one: 0 is no ayah's number. Read as text it listed every
            // ayah with those digits in its own ("3:5" gave 35, 135 and 235 of al-Baqarah).
            return surahPart == surah.id ? max(ayahPart, 0) : 0
        }

        return nil
    }

    /// The Latin texts of the Hafs ayahs `ayah` holds (itself, under Hafs).
    private func latinTexts(of ayah: Ayah) -> (transliteration: String, saheeh: String, mustafa: String) {
        let latin = QuranData.latinAyahs(for: ayah, surahID: surah.id, displayQiraah: settings.displayQiraahForArabic)
        return (latin.map(\.textTransliteration).joined(separator: " "), latin.map(\.textEnglishSaheeh).joined(separator: " "),
                latin.map(\.textEnglishMustafa).joined(separator: " "))
    }

    /// The operator grammar lives in `QuranBooleanQuery` (one parser for the whole-Quran scan, this
    /// search and page mode's find bar); this only hands it the ayah's letter-for-letter sources.
    /// The surah's ayahs holding the typed words spelled another way (`SpelledOtherwise`), else as they are heard
    /// (`HeardSearch`), for a search whose letters are nowhere in it. Kept with the parsed query: the list asks on every pass.
    private func heardAyahs(_ ayahs: [Ayah], parsed: ParsedSurahQuery, blobs: [Int: String]) -> [Ayah] {
        guard parsed.letters == nil, parsed.booleanQuery?.mayBeHeard ?? (parsed.heard != nil || parsed.spelled != nil) else { return [] }
        let key = "\(parsedQueryMemo.key ?? "")|\(surah.id)|\(settings.displayQiraahForArabic ?? "")|\(ayahs.count)"
        if let kept = parsedQueryMemo.heard, kept.key == key { return kept.ayahs }
        func own(_ ayah: Ayah) -> String { ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id) }
        let found: [Ayah]
        if let booleanQuery = parsed.booleanQuery {
            found = ayahs.filter {
                matchesBooleanAyahSearch(ayah: $0, haystack: blobs[$0.id] ?? "", query: booleanQuery, heard: HeardSearch.Line(own($0)))
            }
        } else {
            let spelled = parsed.spelled.map { word in ayahs.filter { word.isIn(own($0)) } } ?? []
            found = !spelled.isEmpty ? spelled : parsed.heard.map { word in ayahs.filter { word.isIn(own($0)) } } ?? []
        }
        parsedQueryMemo.heard = (key, found)
        return found
    }

    private func matchesBooleanAyahSearch(ayah: Ayah, haystack: String, query: QuranBooleanQuery,
                                          heard: HeardSearch.Line? = nil) -> Bool {
        query.matches(
            haystack: haystack,
            tokens: QuranBooleanQuery.tokens(of: haystack),
            // The reader's blob carries the silent-letter folds itself (`preparedSearchCache`).
            silent: haystack,
            heard: heard,
            hamzaLanes: {
                Settings.HamzaPrecisionFilter.corpusLanes(
                    for: [ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)])
            },
            tashkeel: { QuranBooleanQuery.tashkeelBlob(ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)) },
            exactEnglish: {
                let latin = latinTexts(of: ayah)
                return QuranBooleanQuery.exactPhraseBlob([latin.transliteration, LatinSpelling.recited(latin.transliteration), latin.saheeh, latin.mustafa].joined(separator: " "))
            }
        )
    }

    static func prewarm(surah: Surah, settings: Settings, includeSearchBlobs: Bool = false) {
        // A beta riwayah whose text is not accepted yet reads as its printed mushaf: the list these
        // caches serve is never drawn, and warming them only filed the Hafs fallback under the
        // riwayah's name (see `RiwayahTextCacheMark`).
        guard !settings.displayBetaTextConsentNeeded else { return }
        _ = preparedCache(for: surah, settings: settings)
        AyahRow.prewarmArabicDisplay(
            surah: surah,
            settings: settings,
            limit: AppPerformance.prewarmArabicAyahLimit
        )
        prewarmTajweed(surah: surah, settings: settings, limit: 40)

        // Priority surahs also warm their SEARCH blobs: the first search keystroke in a surah otherwise
        // pays the whole per-ayah normalization synchronously in body - the one-time build that made the
        // first keystroke stutter in long surahs. Off-main, into the same static cache body reads.
        if includeSearchBlobs {
            let qiraah = settings.displayQiraahForArabic
            let cacheKey = searchBlobKey(for: surah, settings: settings) as NSString
            if preparedSurahSearchCache.object(forKey: cacheKey) == nil {
                let ayahs = preparedCache(for: surah, settings: settings).ayahs
                let surahID = surah.id
                Task.detached(priority: .utility) {
                    let map = buildSearchBlobMap(ayahs: ayahs, displayQiraah: qiraah, surahID: surahID)
                    await MainActor.run {
                        preparedSurahSearchCache.setObject(PreparedSurahSearchCache(searchBlobByAyahID: map), forKey: cacheKey)
                    }
                }
            }
        }
    }

    /// The broad post-reveal sweep: `preparedCache` and the Arabic display cache for many surahs on a
    /// utility queue. Both caches are NSCaches (safe from any thread) and every input is a UserDefaults
    /// read, so the sweep costs the main thread nothing; a row that renders the same surah meanwhile
    /// simply builds its own copy and the cache keeps one. Tajweed is deliberately NOT here (the store
    /// is main-confined; `prewarm` warms an opened surah's first screenful on main).
    static func prewarmOffMain(surahs: [Surah], settings: Settings) async {
        // Not for a beta riwayah still read as its print (see `prewarm`).
        guard !settings.displayBetaTextConsentNeeded else { return }
        let tajweed = !AppPerformance.shouldAvoidBroadPrewarm
        await Task.detached(priority: .utility) {
            for surah in surahs {
                if Task.isCancelled { return }
                _ = preparedCache(for: surah, settings: settings)
                AyahRow.prewarmArabicDisplay(
                    surah: surah,
                    settings: settings,
                    limit: AppPerformance.prewarmArabicAyahLimit
                )
                // The tajweed paint joins the sweep now that the store is safe off-main (full tier).
                if tajweed { prewarmTajweed(surah: surah, settings: settings, limit: 40) }
                await Task.yield()
            }
        }.value
    }

    /// Tajweed attributed text was the one thing the list prewarm never warmed: with tajweed colors on, each
    /// row's FIRST render paid the full per-ayah cluster analysis synchronously on the main thread, mid-
    /// scroll - the first-scroll hitch for tajweed users. Warm the first few screenfuls here instead, on a
    /// utility queue: `TajweedStore.attributedText` is pure given its inputs and its caches are `NSCache`s
    /// (Phase 5 step 1), so the paint no longer has to take main-thread slices at all. A row that scrolls
    /// in ahead of the warm paints its own entry, as before.
    nonisolated static func prewarmTajweed(surah: Surah, settings: Settings, limit: Int) {
        guard settings.showTajweedColors, settings.showArabicText, settings.isHafsDisplay else { return }
        let ayahs = Array(surah.ayahs.prefix(limit))
        guard !ayahs.isEmpty else { return }
        let surahID = surah.id
        let clean = settings.cleanArabicText
        let beginner = settings.beginnerMode

        Task.detached(priority: .utility) {
            for ayah in ayahs {
                if Task.isCancelled { return }
                // Mirror exactly what AyahRow will ask for, so these warms fill the same cache entries.
                let raw = ayah.displayArabicText(surahId: surahID, clean: false)
                let displayBase = clean ? ayah.displayArabicText(surahId: surahID, clean: true) : raw
                let display = beginner ? displayBase.beginnerSpaced : displayBase
                _ = TajweedStore.shared.attributedText(
                    surah: surahID,
                    ayah: ayah.id,
                    text: raw,
                    displayText: display,
                    cleanDisplayText: clean,
                    beginnerSpacing: beginner
                )
            }
        }
    }

    /// The riwayah part of every list-cache key here: the displayed tag (empty for Hafs) plus, for a
    /// beta riwayah, whether its text is unlocked (`RiwayahTextCacheMark`). The row set, the search
    /// blobs and this view's own copies of both are different things in the two states.
    nonisolated private static func qiraahCacheKey(_ settings: Settings) -> String {
        let qiraah = settings.displayQiraahForArabic
        return (qiraah ?? "") + RiwayahTextCacheMark.mark(for: qiraah)
    }

    nonisolated private static func preparedCache(for surah: Surah, settings: Settings) -> PreparedSurahCache {
        let qiraahKey = qiraahCacheKey(settings)
        let cacheKey = "\(surah.id)|\(qiraahKey)" as NSString
        if let cached = preparedSurahCache.object(forKey: cacheKey) {
            return cached
        }

        let ayahs = surah.ayahs.filter { $0.existsInQiraah(settings.displayQiraahForArabic, surahID: surah.id) }
        let ayahByID = Dictionary(uniqueKeysWithValues: ayahs.map { ($0.id, $0) })
        let prepared = PreparedSurahCache(
            ayahs: ayahs,
            ayahByID: ayahByID
        )
        preparedSurahCache.setObject(prepared, forKey: cacheKey)
        return prepared
    }

    private static func preparedSearchCache(
        for surah: Surah,
        settings: Settings,
        ayahs: [Ayah]
    ) -> PreparedSurahSearchCache {
        let cacheKey = searchBlobKey(for: surah, settings: settings) as NSString
        if let cached = preparedSurahSearchCache.object(forKey: cacheKey) {
            return cached
        }

        let searchBlobMap = buildSearchBlobMap(ayahs: ayahs, displayQiraah: settings.displayQiraahForArabic, surahID: surah.id)
        let prepared = PreparedSurahSearchCache(searchBlobByAyahID: searchBlobMap)
        preparedSurahSearchCache.setObject(prepared, forKey: cacheKey)
        return prepared
    }


    /// The ayahs of the surah on screen in the displayed riwayah, with their lookup and page/juz divider
    /// maps. Every read of this view's copies of them goes through here: the copies count only when they
    /// were built for THIS surah and riwayah, and the shared prepared cache stands in otherwise.
    ///
    /// The copies lag a surah swap by one render. Previous / Next and Choose Surah change `surah` at
    /// once, but the copies are refilled from `onChange(of: surah.id)`, which runs after SwiftUI has
    /// drawn the new surah once. That render paired the NEW surah with the OLD surah's ayahs, so each
    /// row on screen was `AyahRow(surah: new, ayah: old)`, and `AyahRow.arabicDisplayText` filed the
    /// old ayah's Arabic under the new surah's "surah:ayah" key. When the copies caught up, the rows
    /// came back with the right number and translation (read from the ayah) over the wrong Arabic (read
    /// from that key), and kept it as long as the entry lived. Reported 2026-10-05 (An-Nas 114:5 over
    /// Al-Falaq 113:5's text); reproduced 2026-10-09 by tapping Next at the end of Al-Falaq, which left
    /// 114:1 to 114:5 on Al-Falaq's words. Tajweed colours hid it after a moment (their paint is built
    /// from the ayah's own text); with them off, in another riwayah or word by word, it stayed. Keying
    /// the rows by surah:ayah could not catch it: those keys came from the same new surah.
    private var listAyahs: (ayahs: [Ayah], ayahByID: [Int: Ayah]) {
        if copies.surahID == surah.id, copies.key == Self.qiraahCacheKey(settings), !copies.ayahs.isEmpty {
            return (copies.ayahs, copies.ayahByID)
        }
        let prepared = Self.preparedCache(for: surah, settings: settings)
        return (prepared.ayahs, prepared.ayahByID)
    }

    /// The surah, the riwayah and the translation the search blobs belong to (see `listAyahs`: the same lag applies).
    private var searchBlobKey: String { Self.searchBlobKey(for: surah, settings: settings) }

    private static func searchBlobKey(for surah: Surah, settings: Settings) -> String {
        "\(surah.id)|\(qiraahCacheKey(settings))|s1|\(settings.quranTranslationStamp)"
    }

    private func rebuildQiraahCaches() {
        let key = Self.qiraahCacheKey(settings)
        if copies.surahID == surah.id, key == copies.key, !copies.ayahs.isEmpty {
            return
        }

        let prepared = Self.preparedCache(for: surah, settings: settings)
        let ayahs = prepared.ayahs

        copies.ayahs = ayahs
        copies.ayahByID = prepared.ayahByID
        cachedSearchBlobByAyahID = [:]
        searchBlobPrewarmKey = nil
        copies.key = key
        copies.surahID = surah.id

        let fallbackID = ayahs.first?.id
        visibility.lastAyahID = ayahs.last?.id
        if let anchor = visibility.firstVisibleAyahID {
            if prepared.ayahByID[anchor] == nil {
                visibility.setAnchor(fallbackID)
            }
        } else {
            visibility.setAnchor(fallbackID)
        }

        prewarmSearchBlobs()
    }

    /// Builds the per-ayah search blobs for the active surah/qiraah on a background queue and
    /// publishes them to `cachedSearchBlobByAyahID`. This moves the expensive normalization work
    /// (thousands of `cleanSearch` calls) off the main thread so the first ayah-search keystroke
    /// never has to build the blob map synchronously while the user is typing.
    private func prewarmSearchBlobs() {
        let key = searchBlobKey
        if searchBlobPrewarmKey == key, !cachedSearchBlobByAyahID.isEmpty { return }

        let surah = self.surah
        let settings = self.settings
        let displayQiraah = settings.displayQiraahForArabic
        let ayahs = listAyahs.ayahs

        Task.detached(priority: .utility) {
            let blobMap = Self.buildSearchBlobMap(ayahs: ayahs, displayQiraah: displayQiraah, surahID: surah.id)
            await MainActor.run {
                // Discard if the user moved to another surah/qiraah mid-build.
                guard self.searchBlobKey == key else { return }
                self.cachedSearchBlobByAyahID = blobMap
                self.searchBlobPrewarmKey = key
            }
        }
    }

    /// Pure, actor-agnostic builder for the per-ayah search-blob map. Marked `nonisolated` so it can run
    /// on a background task without hopping back to the main actor (SurahView, being a `View`, is otherwise
    /// `@MainActor`-isolated). It only touches `Settings.shared` config and immutable ayah text.
    nonisolated private static func buildSearchBlobMap(ayahs: [Ayah], displayQiraah: String?, surahID: Int) -> [Int: String] {
        let settings = Settings.shared
        var searchBlobMap: [Int: String] = [:]
        searchBlobMap.reserveCapacity(ayahs.count)
        for ayah in ayahs {
            // `surahID:` is REQUIRED for the beta riwayat: without it both Arabic reads silently
            // fall back to Hafs (BetaQiraatStore needs the surah), and the in-surah search index
            // desyncs from what the rows display - matches on invisible text, misses on visible.
            let rawArabic = ayah.textArabic(for: displayQiraah, surahID: surahID)
            // The meaning and the transliteration are of the Hafs ayahs this one holds.
            let latin = QuranData.latinAyahs(for: ayah, surahID: surahID, displayQiraah: displayQiraah)
            var parts = [
                rawArabic,
                ayah.textCleanArabic(for: displayQiraah, surahID: surahID),
                settings.transliterationSearchLanes(latin.map(\.textTransliteration).joined(separator: " ")),
                latin.map(\.textEnglishSaheeh).joined(separator: " "),
                latin.map(\.textEnglishMustafa).joined(separator: " "),
                String(ayah.id),
                ayah.idArabic
            ]
            .map { settings.cleanSearch($0) }

            // The dagger-DROPPED lane ("ينسا", "ابرهيم"): the raw fold above turns a superscript alef
            // into a full ا, this one removes it, so typed spellings without the alif match too. Skipped
            // when it folds to the same bytes as the raw lane (an ayah with no dagger alif).
            let daggerlessFold = settings.cleanSearch(rawArabic.removingDaggerAlifForSearch)
            if daggerlessFold != parts[0] { parts.append(daggerlessFold) }

            // The translation in another language, on Hafs as everywhere (it follows its numbering).
            if displayQiraah == nil, let other = settings.otherMeaning(surah: surahID, ayah: ayah.id) {
                parts.append(settings.cleanSearch(QuranTranslationText.withoutNoteMarks(other.text)))
            }

            // Mirror QuranView's silent-letter search: also index the silent-letter-stripped Arabic so a
            // query that omits silent letters still matches. Always on - the fold is strictly additive
            // (the "s1" in the cache keys is the fossil of the old toggle).
            parts.append(settings.cleanSearchIgnoringSilentArabicLetters(ayah.textArabic(for: displayQiraah, surahID: surahID)))
            parts.append(settings.cleanSearchIgnoringSilentArabicLetters(ayah.textCleanArabic(for: displayQiraah, surahID: surahID)))

            searchBlobMap[ayah.id] = parts.joined(separator: " ")
        }
        return searchBlobMap
    }

    private var visibleAyahMemoryRouteKey: String {
        "\(surah.id)|\(ayah ?? 0)|\(settings.displayQiraahForArabic ?? "")"
    }

    @MainActor
    private func rememberVisibleAyahID(_ ayahID: Int) {
        Self.visibleAyahMemoryByRoute[visibleAyahMemoryRouteKey] = ayahID
    }

    /// Clamps a requested ayah to the nearest verse that actually exists in the active qiraah. Bookmarks /
    /// deep links are stored in Hafs numbering, but qiraat merge/omit some ayahs (e.g. Baqarah ends at 285
    /// in Warsh, 286 in Hafs), so a target may not exist - land on the closest one instead of the top.
    private func nearestExistingAyahID(_ requested: Int, in ids: [Int]) -> Int? {
        // A deep link can carry any Int ("alislam://ayah/2/-9223372036854775808"): `id - Int.min`
        // overflows and traps. No ayah id is negative, so a floor of 0 picks the same nearest id.
        let requested = max(requested, 0)
        return ids.min(by: { abs($0 - requested) < abs($1 - requested) })
    }

    /// Stable ids for the rows ABOVE the first ayah, so a Previous/Next swap can land at the list's
    /// literal top instead of at ayah 1 with everything above it (nav buttons, bismillah, khatm bar)
    /// already scrolled out of view.
    static let khatmTopAnchorID = "surah-list-khatm-top"
    static let qiraahTopAnchorID = "surah-list-qiraah-top"
    static let navTopAnchorID = "surah-list-nav-top"
    static let headerRowAnchorID = "surah-list-header-row"

    /// The topmost row the list is currently rendering - the conditions mirror, in order, the sections
    /// laid out at the top of `ayahListScreen`.
    private var surahListTopTargetID: String {
        if shouldShowKhatmProgress { return Self.khatmTopAnchorID }
        if !settings.isHafsDisplay { return Self.qiraahTopAnchorID }
        #if !os(watchOS)
        if neighboringSurah(before: surah.id) != nil || neighboringSurah(after: surah.id) != nil {
            return Self.navTopAnchorID
        }
        #endif
        return Self.headerRowAnchorID
    }

    #if os(iOS)
    /// One AI hit: the ayah's reference pill and a two-line translation snippet. Tapping lands on
    /// the ayah exactly like a keyword result: highlight it, clear the search, scroll to it.
    private func surahAIHitRow(_ ayah: Ayah) -> some View {
        let picked = isSelectingAyahs && isSelectedAyah(ayah.id)
        return Button {
            settings.hapticFeedback()
            // Select mode: a hit is an ayah on screen like any other, so the tap picks it (the accent
            // wash below says so). The jump it makes otherwise ends the search, which swapped the
            // results being picked from for the whole surah mid-selection (2026-11-19).
            if isSelectingAyahs {
                withAnimation(.easeInOut(duration: 0.1)) {
                    toggleSelection(surahID: surah.id, ayahID: ayah.id)
                }
                return
            }
            highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: ayah.id)
            leaveSearch(landingOn: ayah.id)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("\(surah.id):\(ayah.id)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(settings.accentColor.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .contentSurface(inRow: true)

                // The translation numbers by Hafs, the row by the displayed riwayah.
                let hafs = QuranData.latinAyahs(for: ayah, surahID: surah.id, displayQiraah: settings.displayQiraahForArabic).first ?? ayah
                let meaning = settings.oneMeaning(of: hafs, surah: surah.id).text
                Text(meaning)
                    .font(.footnote)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: meaning)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .rowWash(picked ? ReaderRowTint.accent(settings.accentColor.color, defaultView: settings.defaultView) : nil)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
    #endif

    #if os(iOS)
    /// The ayah rail's stops (1, 10, 20 ... 280, 286 for al-Baqarah), for a surah of 20 ayahs or more:
    /// below that the list is a few screens and the rail would be clutter.
    static func ayahRailItems(_ ayahs: [Ayah]) -> [JumpIndexItem] {
        guard ayahs.count >= 20 else { return [] }
        // The stops made last (2026-12-26): every pass of the reader asks, and they change with the
        // surah's numbers alone (and the digits they are written in).
        let ids = ayahs.map(\.id)
        let look = Locale.current.identifier + "0123456789".localizedDigits
        if let memo = railMemo, memo.look == look, memo.ids == ids { return memo.items }
        let items = JumpIndexItem.numberedStops(ids) { String(localized: "Ayah \(ids[$0])") }
        railMemo = (look, ids, items)
        return items
    }

    private static var railMemo: (look: String, ids: [Int], items: [JumpIndexItem])?
    #endif

    /// Scrolls the reading list to its very top (same retry discipline as `scrollToAyah`).
    private func scrollToListTop(proxy: ScrollViewProxy) {
        let targetID = surahListTopTargetID
        func attempt(_ remaining: Int) {
            proxy.scrollTo(targetID, anchor: .top)
            guard remaining > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                attempt(remaining - 1)
            }
        }
        DispatchQueue.main.async { attempt(2) }
    }

    #if os(iOS)
    /// Ends the search on the ayah that was tapped: the whole surah comes back and the list lands on it
    /// (`onChange(of: searchText)` does the landing, once the rows are back).
    ///
    /// The change and the scroll are not animated, on purpose. Clearing the text swaps a handful of matches for the whole
    /// surah, and with that swap in an animation, and an animated scroll on top of it, the list slid
    /// through hundreds of ayahs it had not measured yet: the page went black for half a second and
    /// stopped wherever its guess ran out (2:218 opened at 2:249, 2:266 and 2:270 on four tries; Abu,
    /// 2026-12-21: "it turns black for a second then sometimes scrolls, sometimes doesn't").
    private func leaveSearch(landingOn ayahID: Int) {
        CompactSwitch.hold {
            pendingScrollAfterSearchClear = ayahID
            searchText = ""
            endEditing()
        }
    }
    #endif

    /// The search field's text. The reading place is taken here, as the first letter goes in: a moment later
    /// the rows on screen are the matches, and the topmost of those was what cancelling went back to.
    private var typedSearch: Binding<String> {
        Binding(get: { searchText }, set: { typed in
            if searchText.isEmpty, !typed.isEmpty {
                placeBeforeSearch = currentReadingAyahID()
                #if os(iOS)
                searchPage = listPlace(anchorID: visibility.firstVisibleAyahID, rows: listAyahs)?.page
                #endif
            }
            searchText = typed
        })
    }

    /// Moves the list to an ayah the way the distance allows: a slide when it is a few ayahs from what
    /// is on screen (the reciter's next ayah), and a straight landing when it is not. A slide across rows
    /// the list has not measured shows empty screens on the way and stops short (see `leaveSearch`).
    private func glide(to ayahID: Int, proxy: ScrollViewProxy) {
        let shown = visibility.visibleAyahIDs
        guard let first = shown.min(), let last = shown.max(),
              (first - 3...last + 3).contains(ayahID) else {
            scrollToAyah(ayahID, proxy: proxy)
            return
        }
        DispatchQueue.main.async {
            withAnimation { proxy.scrollTo(ayahID, anchor: .top) }
        }
    }

    private func scrollToAyah(_ ayahID: Int, proxy: ScrollViewProxy, animated: Bool = false) {
        // Lazy list cells for the target may not exist on the first pass (especially right after the view
        // appears or is reconfigured), so a single scrollTo can silently miss and leave the old position.
        // Retry across a few runloop ticks so the target reliably lands.
        visibility.noteLanding(ayahID, touch: userTouching)
        func attempt(_ remaining: Int) {
            if animated {
                withAnimation { proxy.scrollTo(ayahID, anchor: .top) }
            } else {
                proxy.scrollTo(ayahID, anchor: .top)
            }
            guard remaining > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                attempt(remaining - 1)
            }
        }
        DispatchQueue.main.async { attempt(2) }

        // Then make sure it landed. The tries above all fall inside the first 100 ms, and a phone
        // opening a shared ayah cold can still be laying out the list's first rows by then: every
        // scrollTo missed and the reader sat at the top of the surah (Abu, 2026-12-05: "when sharing
        // an ayah it only Opens Surah"). So the landing checks itself a few more times over the next
        // two seconds and scrolls again while its ayah is not on screen. It stops once the ayah shows,
        // when another landing starts, and the moment the reader touches the list.
        listLanding.value += 1
        let generation = listLanding.value
        let touches = userTouching.touches
        let surahID = surah.id
        func confirm(_ delays: ArraySlice<Double>) {
            guard let delay = delays.first else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard listLanding.value == generation, surah.id == surahID,
                      userTouching.touches == touches, !userTouching.value,
                      !visibility.visibleAyahIDs.contains(ayahID) else { return }
                proxy.scrollTo(ayahID, anchor: .top)
                confirm(delays.dropFirst())
            }
        }
        confirm([0.25, 0.35, 0.5, 0.7][...])
    }

    /// True when the shared attention-highlight lands on this surah's given ayah.

    /// An ayah paired with a SURAH-QUALIFIED identity for the reading list's `ForEach`.
    ///
    /// `Ayah.id` is the ayah's number within its own surah, so every surah supplies the identities
    /// 1...n, and this reader swaps the surah IN PLACE (`swappedSurah`), so one `ForEach` outlives the
    /// swap. Folding the surah into the key makes a swap a full replacement instead of a reuse of rows
    /// across surahs. It was written for the 2026-10-05 report (An-Nas 114:5 over Al-Falaq 113:5's
    /// Arabic) and did not fix it: a reused row re-renders anyway, because `AyahRow.==` compares the
    /// whole ayah. The wrong words came from `AyahRow`'s display cache, filled during the one render
    /// after a swap that paired the new surah with the old ayahs (see `listAyahs`).
    private struct SurahScopedAyah {
        let key: String
        let ayah: Ayah
    }

    /// An AI match under a name of its own: the matching ayahs right below go by their numbers, and a scroll to one
    /// stopped at its twin up here.
    private struct AIMatchRow: Identifiable {
        let ayah: Ayah
        var id: String { "ai_\(ayah.id)" }
    }

    private func surahScopedAyahs(_ ayahs: [Ayah]) -> [SurahScopedAyah] {
        let surah = self.surah
        return ayahs.map { SurahScopedAyah(key: surah.ayahKey($0.id), ayah: $0) }
    }

    #if os(iOS)
    /// The head of a search's matches, right over them: what they are, Compact and how many. Until
    /// 2026-12-14 the switch and the count stood at the top of the list, with the basmalah, Ask AI and the
    /// AI matches between them and the rows they speak for.
    private func matchesHeader(count: Int) -> some View {
        let nothing: LocalizedStringKey = findScope == .page ? "No matches on this page."
            : findScope == .quran ? "No matches in the Quran."
            : surahAIHits.isEmpty ? "No ayahs match your search." : "No keyword matches. See the AI results above."
        let alone = findScope != .surah || surahAIHits.isEmpty
        // The page's and the Quran's are always the compact rows.
        return Section(header: SectionPillHeader(title: String(localized: "MATCHING AYAHS"), count: count,
                                                 countText: SearchResultCount.text(count, .ayah),
                                                 compactToggle: count == 0 || findScope != .surah ? nil : $compactRows)) {
            if count == 0 {
                EmptyStateView(nothing, symbol: "text.magnifyingglass", size: alone ? .page : .row)
                ExactLettersOffRow(isOn: $searchFilters.exactLetters, searchesQuran: true)
            }
        }
        .padding(.bottom, count == 0 ? 0 : -12)
    }

    /// The matches with Compact on: the Quran tab's own search rows, in one card (Abu, 2026-12-14: "theres
    /// so many i can just make it compact and it would be like im searching in quran view cause thats
    /// better"). From 2026-11-30 until then they were the reading rows, shrunk, a card each.
    private func compactResults(_ rows: [FindRow]) -> some View {
        let favorites = Set(settings.favoriteSurahs)
        let bookmarks = settings.bookmarkedAyahIDs
        return Section {
            ForEach(rows, id: \.key) { row in
                compactResultRow(row, favorites: favorites, bookmarks: bookmarks)
            }
        }
    }

    /// The page's or the whole Quran's matches. Their outline until the first answer is in, never "No matches".
    @ViewBuilder
    private func wideResults(_ rows: [FindRow]) -> some View {
        if !rows.isEmpty || wideFind.ask == wideAsk {
            matchesHeader(count: rows.count)
        } else {
            Section {
                LoadingRows(spoken: "Searching", symbol: "text.magnifyingglass", count: 4, ayahs: true)
            }
        }
        if !rows.isEmpty {
            compactResults(rows)
        }
    }

    /// A tap on a match: down the list when it is this surah's, else to its surah, lit the same way.
    private func openMatch(_ row: FindRow) {
        guard row.surah.id != surah.id else {
            withAnimation { scrollDown = row.ayah.id }
            return
        }
        let arrival = AyahArrivalTerm.shared
        arrival.set(term: searchText, surahID: row.surah.id, ayahID: row.ayah.id, words: rootWords(for: row.ayah.id, in: row.surah.id))
        goTo(surah: row.surah, ayah: row.ayah.id)
        // Swapped in place, this reader is the one that lands; in columns the next one takes it.
        if onSelectAyah == nil, let landed = arrival.consume(surahID: row.surah.id, ayahID: row.ayah.id) {
            arrivalTerm = landed.term
            arrivalWords = landed.words
            arrivalAyahID = row.ayah.id
        }
    }

    /// One of them, with the reading row's behaviour: a tap ends the search on that ayah, and in select
    /// mode picks it, where a hold selects the run up to it.
    private func compactResultRow(_ row: FindRow, favorites: Set<Int>, bookmarks: Set<String>) -> some View {
        let surah = row.surah, ayah = row.ayah
        let here = surah.id == self.surah.id
        let picked = isSelectingAyahs && selectedAyahs.contains(HighlightedAyahRef(surahID: surah.id, ayahID: ayah.id))
        let lit = rootWords(for: ayah.id, in: surah.id)
        return AyahSearchRow(
            surahName: surah.nameTransliteration,
            surah: surah.id,
            ayah: ayah.id,
            query: searchText,
            arabic: ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText),
            transliteration: ayah.textTransliteration,
            englishSaheeh: ayah.textEnglishSaheeh,
            englishMustafa: ayah.textEnglishMustafa,
            page: ayah.page,
            juz: ayah.juz,
            favoriteSurahs: favorites,
            bookmarkedAyahs: bookmarks,
            searchText: $searchText,
            scrollToSurahID: .constant(surah.id),
            qiraahRefreshKey: settings.displayQiraah,
            compact: true,
            disableTajweedColors: true,
            reader: .init(
                selection: isSelectingAyahs ? picked : nil,
                scrollDown: { openMatch(row) },
                share: { presentRowSheet(.secondary(.share), surah: surah, ayah: ayah) },
                toggleSelection: { toggleSelection(surahID: surah.id, ayahID: ayah.id) }
            ),
            // A Root row lights its own words by place, as the tab's does.
            litWords: lit.isEmpty ? nil : lit
        )
        .equatable()
        .onTapGesture {
            settings.hapticFeedback()
            if isSelectingAyahs {
                withAnimation(.easeInOut(duration: 0.1)) { toggleSelection(surahID: surah.id, ayahID: ayah.id) }
            } else {
                openMatch(row)
            }
        }
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.1)) { extendSelection(surahID: surah.id, ayahID: ayah.id) }
            },
            including: isSelectingAyahs ? .all : .subviews
        )
        .rowWash(here ? ayahWash(ayah.id) : picked || steppedMatch == HighlightedAyahRef(surahID: surah.id, ayahID: ayah.id) ? ReaderRowTint.accent(settings.accentColor.color, defaultView: settings.defaultView) : nil)
    }
    #endif

    /// The row itself, built in its own function: inside the List's expression the twenty-argument
    /// `AyahRow` init tipped the type-checker over its budget ("unable to type-check this expression
    /// in reasonable time"), and every added input made it worse.
    @ViewBuilder
    private func ayahRowGroup(_ ayah: Ayah, lastListened: Int?, signature: String) -> some View {
                        let _ = RenderCounter.hit("built.ayahRow")
                        #if os(iOS)
                        Section {
                            AyahRow(
                                surah: surah,
                                ayah: ayah,
                                renderSettingsSignature: signature,
                                compact: compactRows,
                                scrollDown: $scrollDown,
                                searchText: $searchText,
                                arrivalTerm: arrivalTerm(for: ayah.id),
                                arrivalWords: arrivalWords(for: ayah.id),
                                searchWords: rootWords(for: ayah.id),
                                isHighlighted: isAyahHighlighted(ayah.id),
                                onToggleHighlight: { toggleListHighlight(ayah.id) },
                                isSelecting: isSelectingAyahs,
                                isSelected: isSelectedAyah(ayah.id),
                                onToggleSelection: {
                                    toggleSelection(surahID: surah.id, ayahID: ayah.id)
                                },
                                onExtendSelection: extendSelectionHandler(ayah.id),
                                onAyahTextAppear: {
                                    visibility.visibleAyahIDs.insert(ayah.id)
                                    markKhatmViewedIfNeeded(ayah.id)
                                },
                                onAyahTextDisappear: {
                                    visibility.visibleAyahIDs.remove(ayah.id)
                                },
                                isPlayingThis: isPlayingAyah(ayah.id),
                                isLastListened: lastListened == ayah.id,
                                themeWash: themeWash(for: ayah.id),
                                testVeil: testMode.veil(surah: surah.id, ayah: ayah.id),
                                onRequestSheet: { kind in presentRowSheet(kind, surah: surah, ayah: ayah) },
                                openSheet: openRowSheet(surahID: surah.id, ayahID: ayah.id)
                            )
                            .equatable()
                            // The marked ayah's wash over its whole cell, the select-mode checkmark's
                            // column included. Here, outside `.equatable()`: set inside the row's body,
                            // the cell background never reached the List.
                            .rowWash(ayahWash(ayah.id))
                        }
                        .readerSectionSpacing(compact: compactRows)
                        #else
                        AyahRow(
                            surah: surah,
                            ayah: ayah,
                            renderSettingsSignature: signature,
                            scrollDown: $scrollDown,
                            searchText: $searchText,
                            isHighlighted: isAyahHighlighted(ayah.id),
                            onToggleHighlight: { toggleListHighlight(ayah.id) },
                            onAyahTextAppear: {
                                visibility.visibleAyahIDs.insert(ayah.id)
                                markKhatmViewedIfNeeded(ayah.id)
                            },
                            onAyahTextDisappear: {
                                visibility.visibleAyahIDs.remove(ayah.id)
                            },
                            isPlayingThis: isPlayingAyah(ayah.id),
                            isLastListened: isLastListenedAyah(ayah.id)
                        )
                        .equatable()
                        #endif
    }

    private func isAyahHighlighted(_ ayahID: Int) -> Bool {
        let ref = HighlightedAyahRef(surahID: surah.id, ayahID: ayahID)
        #if os(iOS)
        return highlightedAyah == ref || steppedMatch == ref
        #else
        return highlightedAyah == ref
        #endif
    }

    // Three of the row's inputs as plain calls: inline, the twenty-argument `AyahRow` init tipped
    // the type-checker over its budget ("unable to type-check this expression in reasonable time").
    private func isPlayingAyah(_ ayahID: Int) -> Bool {
        if nowPlaying.currentSurahNumber == surah.id && nowPlaying.readerAyahNumber == ayahID { return true }
        #if os(iOS)
        return wordClips.isPlaying(surah: surah.id, ayah: ayahID)
        #else
        return false
        #endif
    }

    private func arrivalTerm(for ayahID: Int) -> String {
        arrivalAyahID == ayahID ? (arrivalTerm ?? "") : ""
    }

    private func arrivalWords(for ayahID: Int) -> [Int] {
        arrivalAyahID == ayahID && arrivalTerm != nil ? arrivalWords : []
    }

    private func isSelectedAyah(_ ayahID: Int) -> Bool {
        selectedAyahs.contains(HighlightedAyahRef(surahID: surah.id, ayahID: ayahID))
    }

    private func isLastListenedAyah(_ ayahID: Int) -> Bool {
        lastListenedRow == ayahID
    }

    /// The row last heard, as this reader numbers it, or nil when it is in another surah. The player
    /// counts by Hafs and the rows by the reader's riwayah: compared as they were, the mark sat on the
    /// wrong ayah wherever the two count differently (2026-12-25).
    private var lastListenedRow: Int? {
        guard let place = settings.lastListenedAyah, place.surahNumber == surah.id else { return nil }
        return QiraahComparison.readerNumber(forHafs: place.ayahNumber, surahID: surah.id)
    }

    #if os(iOS)
    private func themeWash(for ayahID: Int) -> ThemeWashColor? {
        guard !themeHighlights.isEmpty else { return nil }
        // The themes number by Hafs.
        return themeHighlights.wash(surah: surah.id, ayah: QiraahComparison.hafsSpan(forReader: ayahID, surahID: surah.id).lowerBound)
    }

    /// The row's wash from the same inputs the row is handed (see `AyahRow.wash`).
    private func ayahWash(_ ayahID: Int) -> Color? {
        AyahRow.wash(
            isPlaying: isPlayingAyah(ayahID),
            isSelecting: isSelectingAyahs,
            isSelected: isSelectedAyah(ayahID),
            isMarked: isAyahHighlighted(ayahID) || openRowSheet(surahID: surah.id, ayahID: ayahID) != nil,
            highlight: settings.bookmarkHighlight(surah: surah.id, ayah: ayahID),
            themeWash: themeWash(for: ayahID),
            // Read here, above the reader's own ground (`onQuranGround`).
            colorScheme: QuranGround.current.colorScheme ?? colorScheme,
            accent: settings.accentColor.color,
            defaultView: settings.defaultView,
            themeGround: appearance.on(.current).themeRowBackground
        )
    }
    #endif

    /// Tap an ayah in the list to mark it (task: highlight it); tap the marked ayah again to clear it. Writes
    /// the shared highlight so the mark carries over to the page reader.
    private func toggleListHighlight(_ ayahID: Int) {
        #if os(iOS)
        // Test Mode: the tap that marks an ayah is the one that shows it (`QuranTestMode.select`).
        testMode.select(surah: surah.id, ayah: ayahID)
        #endif
        // ONE touch on a row still showing its search-arrival state clears BOTH the accent snippet
        // and the selection together.
        if arrivalTerm != nil, arrivalAyahID == ayahID {
            withAnimation(.easeInOut(duration: 0.15)) {
                arrivalTerm = nil
                arrivalAyahID = nil
                highlightedAyah = nil
            }
            return
        }
        let tapped = HighlightedAyahRef(surahID: surah.id, ayahID: ayahID)
        withAnimation(.easeInOut(duration: 0.15)) {
            highlightedAyah = highlightedAyah == tapped ? nil : tapped
        }
    }

    /// One half of a divider in the reader's language. The divider models keep their English labels ("Page 102
    /// (3/6)", "Juz 5"): the keyword search matches them and the page segment is parsed, so the words are
    /// rebuilt from its numbers only where they are shown. A shape it does not know shows as it is.
    private func dividerPart(_ label: String) -> PageJuzDivider.Part {
        // Made once for each label (2026-12-26): every pass of the reader builds every page's divider
        // (about 48 in al-Baqarah), and each was split, parsed and looked up in the catalog again.
        let locale = Locale.current.identifier
        if Self.dividerLabels.locale != locale { Self.dividerLabels = (locale, [:], [:]) }
        if let made = Self.dividerLabels.made[label] { return made }
        let words = label.split(separator: " ")
        var shown = PageJuzDivider.Part(name: label)
        if words.count >= 2, let number = Int(words[1]) {
            // The models spell it with its mark, the catalog's key without it.
            if words[0].hasPrefix("Juz"), words.count == 2 { shown.name = String(localized: "Juz \(number)") }
            if words[0] == "Page", words.count <= 3 {
                let place = words.count == 3 ? words[2].dropFirst().dropLast().split(separator: "/").compactMap { Int($0) } : []
                if words.count == 2 || place.count == 2 { shown.name = String(localized: "Page \(number)") }
                // The bar's own words for the same two numbers ("21 of 48").
                if place.count == 2 { shown.say(place[0], of: place[1]) }
                if place.count == 1 { shown.name = String(localized: "Page \(number) (\(place[0]))") }
            }
        }
        Self.dividerLabels.made[label] = shown
        return shown
    }

    /// Both halves of a divider. The models' labels say how far the page is into the surah and no more ("Page 22 (21/48)",
    /// "Juz 2"), so how far it is into the juz is added here, and at a surah's end, where the page is the next surah's, its
    /// place in that one, as the divider's card says it.
    private func dividerParts(of model: BoundaryDividerModel) -> (page: PageJuzDivider.Part, juz: PageJuzDivider.Part?) {
        var page = dividerPart(model.pageSegment), juz = model.juzSegment.map(dividerPart)
        #if os(iOS)
        // Made once, like the labels, which start over when the locale changes.
        let key = "\(surah.id)|\(model.pageSegment)|\(model.juzSegment ?? "")"
        if let made = Self.dividerLabels.placed[key] { return made }
        func number(_ label: String) -> Int? { label.split(separator: " ").dropFirst().first.flatMap { Int($0) } }
        if let pageNumber = number(model.pageSegment) {
            if let juzNumber = model.juzSegment.flatMap(number),
               let place = MushafPagination.place(ofPage: pageNumber, inJuz: juzNumber, quran: quranData.quran) {
                juz?.say(place.position, of: place.pages)
            }
            if page.place == nil, juz != nil, let next = boundaryDividerFacts(nextAyahID: nil)?.place, next.page == pageNumber {
                page.say(next.pageInSurah, of: next.surahPages)
            }
        }
        Self.dividerLabels.placed[key] = (page, juz)
        #endif
        return (page, juz)
    }

    /// `dividerPart`'s and `dividerParts`' answers, for the locale they were made in (its digits are in them): at
    /// most a few for each page of the mushafs.
    private static var dividerLabels: (locale: String, made: [String: PageJuzDivider.Part],
                                       placed: [String: (page: PageJuzDivider.Part, juz: PageJuzDivider.Part?)]) = ("", [:], [:])

    private func boundaryDivider(model: BoundaryDividerModel, nextAyahID: Int? = nil, showAyahPreview: Bool = false, showAyahLabel: Bool = true) -> some View {
        // In color: a new one starts here. In gray: the same one goes on.
        var (page, juz) = dividerParts(of: model)
        page.isNew = model.style != .allSecondary
        juz?.isNew = model.style == .allGreen || model.style == .allAccent
        let dividerContent = PageJuzDivider(page: page, juz: juz, accent: settings.accentColor.color)

        #if os(iOS)
        // While searching, a divider that has an ayah is a jump target: a tap goes to it, and a hold opens the
        // card. Reading in order there is nothing to jump to, so a plain tap opens the card.
        let jumpsOnTap = !searchText.isEmpty && nextAyahID != nil
        return AnyView(
            BoundaryDividerRow(opensOnTap: searchText.isEmpty, card: { boundaryDividerFacts(nextAyahID: nextAyahID) }) { page in
                jumpList(to: MushafPagination.firstAyah(onPage: page, quran: quranData.quran, qiraah: settings.displayQiraahForArabic))
            } onTap: {
                guard jumpsOnTap, let ayahID = nextAyahID else { return }
                settings.hapticFeedback()
                scrollDown = ayahID
            } label: {
                VStack(spacing: 2) {
                    dividerContent
                    if jumpsOnTap, let ayahID = nextAyahID {
                        if showAyahLabel {
                            Text("Ayah \(ayahID)")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.secondary)
                        }

                        // For a bare "page"/"juz" keyword search we only list dividers (no ayah rows), so show a
                        // small Arabic preview of the start of the divider's first ayah. Rendered with the same
                        // pipeline as a real ayah row (font, tajweed, beginner mode, Allah highlight), just smaller
                        // and single-line so only the beginning of the ayah shows.
                        if showAyahPreview, settings.showArabicText,
                           let previewAyah = surah.ayahs.first(where: { $0.id == ayahID }) {
                            AyahArabicSnippet(surah: surah, ayah: previewAyah, scale: 0.7, lineLimit: 1)
                                .equatable()
                        }
                    }
                }
            }
        )
        #else
        return AnyView(dividerContent)
        #endif
    }

    #if os(iOS)
    /// What a divider's card says: the place of the ayah under it, and whether the page and the juz are new
    /// there. A divider with no ayah under it in this surah closes it, and speaks of the next surah's first.
    private func boundaryDividerFacts(nextAyahID: Int?) -> BoundaryDividerFacts? {
        let qiraah = settings.displayQiraahForArabic
        func ayahs(_ surah: Surah) -> [Ayah] { surah.ayahs.filter { $0.existsInQiraah(qiraah, surahID: surah.id) } }
        func place(_ ayah: Ayah?, _ surah: Surah) -> ReaderPlace? {
            ayah.flatMap { MushafPagination.place(of: $0, in: surah, quran: quranData.quran, qiraah: qiraah) }
        }
        let own = ayahs(surah)
        if let nextAyahID, let index = own.firstIndex(where: { $0.id == nextAyahID }) {
            guard let here = place(own[index], surah) else { return nil }
            let before = index > 0 ? place(own[index - 1], surah)
                : quranData.surah(surah.id - 1).flatMap { place(ayahs($0).last, $0) }
            return BoundaryDividerFacts(place: here, before: before)
        }
        guard let next = quranData.surah(surah.id + 1) else {
            return place(own.last, surah).map { BoundaryDividerFacts(place: $0, before: $0) }
        }
        return place(ayahs(next).first, next).map { BoundaryDividerFacts(place: $0, before: place(own.last, surah)) }
    }
    #endif

    // Extracted from `body` so the large modifier chain stays under the Swift type-checker limit.
    private var surahCoreBody: some View {
        ScrollViewReader { proxy in
            ayahListScreen(proxy: proxy)
        }
        #if os(iOS)
        .overlay(alignment: .bottom) { listJumpOverlay }
        #endif
        .environmentObject(quranPlayer)
        #if os(iOS)
        .onAppear { noteTabReader(isSearchingAyahs ? nil : surah.id) }
        .onChange(of: isSearchingAyahs ? nil : surah.id) { noteTabReader($0) }
        #endif
        .onDisappear {
            saveLastRead(leaving: true)
            // Landed for good: a second jump to an ayah of the same number as the last leaves the flag down
            // (`goTo` lowers it, and only a CHANGED ayah raises it), and the list went back to that ayah on the
            // way in from another tab (2026-12-26).
            if !didScrollDown { didScrollDown = true }
        }
        #if os(iOS)
        .onDisappear { pageOnScreen.leave() }
        #endif
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .inactive:
                // Pulling Control Center / Notification Center down briefly flips the scene to `.inactive`.
                // Only remember the current spot in memory here - writing `settings.lastRead*` (@AppStorage)
                // republishes the view tree and can reconstruct this screen mid-scroll, jumping the user
                // away from where they were. The in-memory anchor is enough to restore on re-appear.
                rememberCurrentVisibleAyah()
            case .background:
                saveLastRead()
            default:
                break
            }
        }
    }

    #if os(iOS)
    /// Only the reader the Quran tab itself opened (`AyahVisibilityModel.tabReader`).
    private func noteTabReader(_ surahID: Int?) {
        guard onSelectSurah != nil || linkScope != nil else { return }
        visibility.noteTabReader(surahID: surahID)
    }
    #endif

    /// Page mode swaps the ayah list for the swipeable mushaf pages; everything wrapped around it (toolbar,
    /// sheets, dialogs) is shared by both.
    @ViewBuilder
    private var surahReadingBody: some View {
        #if os(iOS)
        if settings.quranPageMode {
            // The reader owns the bottom stack: these controls sit ABOVE its page-navigation footer, which
            // stays pinned at the very bottom. The printed-mushaf facsimile is NOT a separate reader - it
            // swaps only the page body inside this one (see `SurahPageReader.facsimileDocument`), so the
            // header, pickers, meters and play control are shared with the composed pages.
            SurahPageReader(
                surah: surah,
                initialAyah: ayah,
                jumpToken: pageJumpToken,
                // The reader now only calls this when the page's TOP surah has actually changed (see
                // `SurahPageReader.reportSurah`) - a swipe between two pages of the same surah reports
                // nothing at all, so this never runs and `pageSurah` never moves. The id check below is
                // kept as a cheap backstop, not as the mechanism.
                onSurahChange: { reportedSurah in
                    guard displayedSurah.id != reportedSurah.id else { return }
                    pageSurah = reportedSurah
                },
                // Guarded: `pageAnchor` is a tuple, so SwiftUI can't dedupe it and every write invalidates
                // the WHOLE of SurahView - toolbar principal item included. Re-installing the title view on
                // each swipe is the other half of "the header re-sets when it shouldn't", and it fired even
                // when the anchor was unchanged.
                onPageAnchor: { surahID, ayahID in
                    guard pageAnchor?.surahID != surahID || pageAnchor?.ayahID != ayahID else { return }
                    pageAnchor = (surahID, ayahID)
                },
                highlightedAyah: $highlightedAyah,
                searchActive: $pageSearchActive,
                arrivalHighlight: {
                    guard let term = arrivalTerm, let target = arrivalAyahID else { return nil }
                    return (ref: HighlightedAyahRef(surahID: surah.id, ayahID: target), term: term, words: arrivalWords)
                }(),
                onClearArrival: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        arrivalTerm = nil
                        arrivalAyahID = nil
                    }
                },
                isSelecting: isSelectingAyahs,
                selectedAyahs: selectedAyahs,
                onToggleSelection: { surahID, ayahID in
                    withAnimation(.easeInOut(duration: 0.1)) {
                        toggleSelection(surahID: surahID, ayahID: ayahID)
                    }
                },
                onExtendSelection: { surahID, ayahID in
                    withAnimation(.easeInOut(duration: 0.1)) {
                        extendSelection(surahID: surahID, ayahID: ayahID)
                    }
                },
                // Same rule: only write what actually needs clearing. An ordinary swipe through a surah
                // has nothing selected and no arrival snippet, and blindly re-assigning empty over empty
                // re-ran this whole view (and its toolbar) once per page.
                //
                // The SELECTION deliberately survives a page turn now: it is keyed by (surah, ayah), so
                // picking ayahs on one page and swiping on to pick more is exactly what select mode is for
                // (user report: "select ayahs doesn't work if I change pages"). Only the search-arrival
                // snippet, which belongs to the page it landed on, is cleared here.
                onPageTurned: {
                    if arrivalTerm != nil { arrivalTerm = nil }
                    if arrivalAyahID != nil { arrivalAyahID = nil }
                },
                onScreenAyahs: { refs in
                    pageOnScreen.refs = refs
                    // A page counts as read, for the khatm and for a revision, once the reader has rested on
                    // it: pages flicked past do not. No page ever counted until 2026-12-25.
                    restOnPage()
                },
                // EVERY page-mode sheet is presented by THIS view, the same host the list rows use: a
                // mushaf page is unmounted whenever it leaves the pager's window, and a view that owns a
                // live `.sheet` takes that sheet down with it when it goes. The page reports which sheet
                // it wants and for which ayah; `presentRowSheet` does the rest, "Keep Sheet Open" included.
                // (Docs/Quran/Page Mode Sheet Ownership.md)
                onRequestSheet: { kind, surah, ayah in
                    presentRowSheet(kind, surah: surah, ayah: ayah)
                },
                actionsSheetAyah: pageActionsSheetAyah,
                onChooseReciter: {
                    showReciterPickerSheet = true
                },
                // A tap on the footer's Surah/Juz pill (outside its page/juz jump buttons) opens the
                // same Choose Surah sheet the title menu offers.
                onChooseSurah: {
                    showSurahPickerSheet = true
                },
                // The page reader's play menu is the list reader's exactly (`SurahPlaybackMenuItems`), and
                // the custom-range sheet it offers is this view's.
                onPlayCustomRange: {
                    showCustomRangeSheet = true
                },
                showsRiwayahPicker: pageBarFlanks.comparison
            ) { part in
                pageReaderControls(part)
            }
            // The list reader gets the top accent glow through `applyConditionalListStyle`; the pager
            // is not a list, so it draws the same wash itself - the mushaf shouldn't be the one
            // screen without it. On the facsimile the wash stops at the surah-info bar: the page
            // begins right under it, and a glow reaching down the page's flanks made the night-mode
            // page read as a separate black slab on a tinted field (user feedback). 150, not the
            // original 190: the compacted surah-info bar sits higher now, and the wash was seen
            // bleeding past it onto the page's top edge (user feedback again).
            .background(AccentGlowOverlay(verticalReach: settings.resolvedMushafPageLanguage.isPDF ? 150 : 380))
            // Behind the glow: the reading theme's base color (Sepia/Gray/Custom), which the pager -
            // not being a List - never got from `applyConditionalListStyle`.
            .themedReaderBackground()
            // Inline here too: on iPad/Mac the page reader is the detail column's root (see the list
            // branch below for the large-title band this removes).
            .navigationBarTitleDisplayMode(.inline)
            // The rest belongs to a page that is on screen (2026-12-25). Only the list's branch stopped it, so
            // a page glanced at for two seconds and left was counted as read two seconds later; and a page
            // returned to (another tab and back) was never counted, since the reader reports a page only as
            // it turns.
            .onDisappear { pageOnScreen.leave() }
            .onAppear { restOnPage() }
            // No `.id(surah.id)` here, deliberately: identity-swapping the reader tore down and rebuilt the
            // ~604-page UIPageViewController - the single heaviest view realization in the app (~900ms) -
            // on EVERY surah jump. The reader now re-seeds its own page index when `surah.id` changes
            // (see its `.onChange`), keeping the pager alive.
        } else if settings.displayBetaTextConsentNeeded {
            // The Beta Riwayat switch is off, so the beta text is never even mentioned: a beta riwayah
            // simply reads as its printed mushaf. Landing here in list mode (a riwayah switch)
            // flips straight to page mode, where the facsimile takes over (user rule: "even when
            // switching, don't mention beta text - just PDFs").
            Color.clear
                .background(AccentGlowOverlay())
                .themedReaderBackground()
                .onAppear {
                    pageReaderLeft()
                    withAnimation(.easeInOut) { settings.quranPageMode = true }
                }
        } else {
            surahCoreBody
                // Inline on every idiom. On the iPad (and a Mac window) this reader is the detail column's
                // root, where the automatic mode reserved a large-title band under the title pill that
                // nothing ever filled: ~52 pt of the page's height (Abu, 2026-09-06: "more vertical
                // wasted space on iPad/Mac"). iPhone pushes the reader, which was already inline.
                .navigationBarTitleDisplayMode(.inline)
                // Back in list mode the title is fixed to this view's own surah again.
                .onAppear { pageReaderLeft() }
        }
        #else
        surahCoreBody
        #endif
    }

    var body: some View {
        #if os(iOS)
        // Whole, bars and all: the reader finds its ayah as it appears, so it must appear with its rows.
        OpensBehindSkeleton(title: surah.numberedName, name: Self.pace(surah, inPages: settings.quranPageMode),
                            shape: settings.quranPageMode ? MushafOutline.opening(surah: surah.id, ayah: ayah) : .ayahs, opening: opening) { reader }
            #if DEBUG
            // The transition stopwatch's `mode` step (StressWalker).
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("AlIslamDebugReadingMode"))) { _ in toggleReadingMode() }
            #endif
        #else
        reader
        #endif
    }

    @ViewBuilder
    private var reader: some View {
        let _ = RenderCounter.hit("SurahView")
        let _ = ChangePrinter.hit(Self.self)
        #if os(iOS)
        // The centered title is a Menu that holds everything about the surah and how it is read, so the toolbar
        // only carries it and the settings gear.
        // Inside the sheets below, on purpose: the settings sheet keeps its row animations, the
        // reader behind it takes a settings write plainly (see `ignoresSettingsPageAnimation`).
        applySurahToolbar(to: surahReadingBody.ignoresSettingsPageAnimation())
            // The keyboard's and the menu bar's Find (`AppCommandCenter.focusSearchField`).
            .onAppear {
                AppCommandCenter.readerSearch = (searchCommandID, {
                    // The list's field is always up; a page's is not until it is asked for.
                    guard settings.quranPageMode, !pageSearchActive else { return false }
                    // Its bar would stand in the row of the one the ayahs are picked with.
                    guard !isSelectingAyahs else { return true }
                    withAnimation(.easeInOut) { pageSearchActive = true }
                    return true
                })
            }
            .onDisappear {
                if AppCommandCenter.readerSearch?.id == searchCommandID { AppCommandCenter.readerSearch = nil }
            }
        // The reader holds the display while Keep Screen On is "In the Quran" (Appearance > Look and
        // Feel). See `ScreenWakeLock`.
        .holdsScreenInQuran()
        .sheet(item: $rowSheet) { request in
            AyahRowSheetContent(
                request: request,
                onRequestSecondary: { kind in
                    presentRowSheet(.secondary(kind), surah: request.surah, ayah: request.ayah)
                },
                onDismiss: { rowSheet = nil },
                onSelectAyahs: sheetSelectAyahsAction(request)
            )
        }
        // The follow-the-recitation scroll holds still while a row's sheet is up (`AyahSheetPresence`);
        // the host reports for every row now.
        .onChange(of: rowSheet == nil) { closed in
            if closed {
                AyahSheetPresence.shared.sheetClosed()
            } else {
                AyahSheetPresence.shared.sheetOpened()
            }
        }
        .onDisappear {
            if rowSheet != nil { AyahSheetPresence.shared.sheetClosed() }
        }
        .modifier(ReadingTimeRecord(surah: displayedSurah.id, asPages: settings.quranPageMode, riwayah: settings.displayQiraahForArabic))
        // The mark and the selection follow their words to another riwayah's count (2026-12-26).
        .onReceive(NotificationCenter.default.publisher(for: Settings.numberingChangedNotification)) { note in
            if let riwayah = note.object as? String { carryMarks(from: riwayah) }
        }
        // A link opened an ayah while this reader was the one on the Quran tab's stack: turn to it
        // here, like a Choose Surah pick, instead of being popped and pushed again (`ReaderLinkLanding`).
        .onReceive(ReaderLinkLanding.shared.requests) { request in
            guard request.scope == linkScope, let target = quranData.surah(request.surahID) else { return }
            ReaderLinkLanding.shared.taken(request)
            goTo(surah: target, ayah: min(max(request.ayahID, 1), max(1, target.numberOfAyahs(for: settings.displayQiraahForArabic))))
            if let run = AyahArrivalRange.shared.consume(surahID: target.id, ayahID: request.ayahID) {
                selectArrivalRun(run, surahID: target.id)
            }
        }
        .onAppear {
            quranPlayer.recordReadingHistory(surahNumber: surah.id, surahName: surah.nameTransliteration, ayahNumber: ayah ?? 1)
            if !didRecordOpen {
                didRecordOpen = true
                settings.recordSurahOpened(surah.id)
            }
            // A text-search hit travels with its query: the target ayah shows the matched snippet in
            // accent (list and page alike) until the reader touches it.
            if let target = ayah, let arrival = AyahArrivalTerm.shared.consume(surahID: surah.id, ayahID: target) {
                arrivalTerm = arrival.term
                arrivalWords = arrival.words
                arrivalAyahID = target
            }
            // Opening to a specific ayah SELECTS it, in page AND list mode alike - a bookmark, a
            // "5:6"-style search, or a widget can land mid-surah, and the selection is what shows you
            // where you landed. It stays until tapped.
            //
            // ONCE per route, not on every appear (2026-10-04). This runs again whenever the reader
            // comes back on screen (a tab switch, a pushed view popping), and it put the mark back on
            // the ayah the reader was OPENED at: a mark the reader had moved or cleared came back, and
            // in page mode, where a page turn clears it, the next "Read as List" landed on that old
            // ayah instead of the page on screen (the mode switch follows the mark). Every later move
            // inside this view (`goTo`, the mode switch, a search hit) sets its own mark.
            let arrivalRoute = HighlightedAyahRef(surahID: initialSurah.id, ayahID: initialAyah ?? 0)
            if arrivalHighlightRoute != arrivalRoute {
                arrivalHighlightRoute = arrivalRoute
                if let target = ayah {
                    highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: target)
                }
            }
            // A shared run of ayahs opened this reader: the run as the selection.
            if let target = ayah, let run = AyahArrivalRange.shared.consume(surahID: surah.id, ayahID: target) {
                selectArrivalRun(run, surahID: surah.id)
            }
            #if DEBUG
            // Headless verification: `-showCustomRangeSheet` opens the custom-range sheet a beat
            // after the reader appears - the sheet is otherwise only reachable through the play
            // menu, which `simctl` can't tap.
            if ProcessInfo.processInfo.arguments.contains("-showCustomRangeSheet") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    showCustomRangeSheet = true
                }
            }
            // "-openRowSheet actions|tafsir" opens that sheet for the "-lastRead" ayah of this surah
            // in LIST mode (the page reader has "-openPageSheet"), since neither a long press nor the
            // ellipsis menu can be driven headlessly.
            let launchArgs = ProcessInfo.processInfo.arguments
            // "-selectAyahsAt s1[,s2...]": toggles select mode at each listed second after this view
            // appears, exactly as the title menu's "Select Ayahs" and the bar's Done do, so the page
            // reader's bar swap can be recorded headlessly (2026-10-11).
            if let flag = launchArgs.firstIndex(of: "-selectAyahsAt"), launchArgs.indices.contains(flag + 1) {
                for field in launchArgs[flag + 1].split(separator: ",") {
                    guard let delay = Double(field) else { continue }
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        NSLog("SCRIPT select at %.3f", CACurrentMediaTime())
                        withAnimation(.easeInOut) {
                            if isSelectingAyahs {
                                isSelectingAyahs = false
                                selectedAyahs = []
                            } else {
                                beginSelectingAyahs()
                            }
                        }
                    }
                }
            }
            // "-launchReaderSettings" presents the READER's own copy of the Quran settings sheet (the
            // gear), as opposed to "-launchQuranSettings", which presents the surah list's. On iPad the
            // two live in different columns, so what the sheet does when a setting inside it changes the
            // reader (2026-09-15: "Show Arabic Quran Text" collapsed it) has to be watched from here.
            NSLog("SHEETTRACE reader onAppear surah=%d ayah=%d", surah.id, ayah ?? 0)
            if launchArgs.contains("-launchReaderSettings"), !Self.didAutoPresentReaderSettings {
                // Once per process: a reader that is torn down and re-created (the iPad detail column
                // re-identifying itself) must not quietly re-present the sheet, or the collapse being
                // looked for is hidden by its own repro harness.
                Self.didAutoPresentReaderSettings = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { showingSettingsSheet = true }
            }
            if let i = launchArgs.firstIndex(of: "-openRowSheet"), i + 1 < launchArgs.count,
               let target = ayah, let targetAyah = surah.ayahs.first(where: { $0.id == target }) {
                // "word" opens the word card for the "-wordIndex <n>" token (0-based) of the ayah.
                let wordIndex = launchArgs.firstIndex(of: "-wordIndex").flatMap { launchArgs.indices.contains($0 + 1) ? Int(launchArgs[$0 + 1]) : nil } ?? 0
                let wordKind: AyahRowSheetKind? = {
                    let raw = targetAyah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                    let tokens = WordTokens.tokens(in: raw)
                    guard tokens.indices.contains(wordIndex) else { return nil }
                    let glosses = WordByWordStore.shared.glosses(surah: surah.id, ayah: targetAyah.id) ?? []
                    return .word(TappedWord(index: wordIndex, word: tokens[wordIndex],
                                            meaning: glosses.indices.contains(wordIndex) ? glosses[wordIndex] : "",
                                            total: tokens.count))
                }()
                let kind: AyahRowSheetKind? = launchArgs[i + 1] == "tafsir" ? .secondary(.tafsir)
                    : launchArgs[i + 1] == "customRange" ? .secondary(.customRange)
                    : launchArgs[i + 1] == "similar" ? .secondary(.similarAyahs)
                    : launchArgs[i + 1] == "mutashabihat" ? .secondary(.mutashabihat)
                    : launchArgs[i + 1] == "word" ? wordKind
                    : launchArgs[i + 1] == "qiraah" ? .secondary(.qiraah)
                    : launchArgs[i + 1] == "share" ? .secondary(.share)
                    : launchArgs[i + 1] == "actions" ? .actions : nil
                if let kind {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        presentRowSheet(kind, surah: surah, ayah: targetAyah)
                    }
                }
            }
            // "-openSurahInfo" opens the About this Surah sheet the header's info button opens.
            if launchArgs.contains("-openSurahInfo") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showSurahInfoSheet = true }
            }
            // "-openSurahPicker" opens the Choose Surah sheet the title menu offers.
            if launchArgs.contains("-openSurahPicker") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showSurahPickerSheet = true }
            }
            // "-pickSurah <n>": the Choose Surah sheet opens, then picks surah n and closes, exactly as
            // a tap on its row does (the pick is recorded, the sheet dismisses, `onDismiss` performs
            // it), so a landing can be checked headlessly: `-windowTrace` logs the page and position.
            if let i = launchArgs.firstIndex(of: "-pickSurah"), i + 1 < launchArgs.count,
               let id = Int(launchArgs[i + 1]) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { showSurahPickerSheet = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                    if let surah = quranData.surah(id), surah.id != displayedSurah.id {
                        pendingPicked = (surah, nil)
                    }
                    showSurahPickerSheet = false
                }
            }
            // "-jumpSurah <n>": the same navigation with no sheet at all (what the Previous/Next pair
            // and a search hit do), to tell a page-turn fault from a sheet-dismissal one.
            if let i = launchArgs.firstIndex(of: "-jumpSurah"), i + 1 < launchArgs.count,
               let id = Int(launchArgs[i + 1]) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                    if let surah = quranData.surah(id) { navigateToSurah(surah) }
                }
            }
            // "-surahSearch <text>" types into the reader's OWN search field a beat after it appears,
            // so the rows' search state (filtered list, term highlight) can be screenshotted headlessly.
            if let i = launchArgs.firstIndex(of: "-surahSearch"), i + 1 < launchArgs.count {
                let term = launchArgs[i + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    searchText = term
                }
            }
            #endif
        }
        .sheet(isPresented: $showingSettingsSheet) {
            settingsSheet
                .smallMediumSheetPresentation()
        }
        #if os(iOS)
        .sheet(item: $textSettingsPage) { page in
            SettingsSheetStack { SettingsQuranView(presentedAsSheet: true, standalonePage: page) }
                .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showingAppearanceSheet) {
            SettingsSheetStack { AppearanceSettingsScreen().sheetDismissToolbar() }
                .smallMediumSheetPresentation()
                // On the app's ground, not the Quran's: it is the app's theme being chosen.
                .appearanceEnvironment()
        }
        #endif
        #if os(iOS)
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                // The words alone, as the Quran tab sends them: the operator symbols mean nothing to the chat.
                AskAIChatSheet(initialQuestion: QuranSearchFilters.plainWords(searchText))
            }
        }
        #endif
        .sheet(isPresented: $showSurahInfoSheet) {
            SurahInfoSheet(surahName: displayedSurah.nameTransliteration, surahNumber: displayedSurah.id)
                .environmentObject(settings)
                .environmentObject(quranData)
        }
        .sheet(isPresented: $showBulkShareSheet) {
            // The share editor with the whole selection on one card, in reading order (Abu,
            // 2026-11-08). The selection stays as it was, like after the bar's other actions. A
            // card of more than a few ayahs is tall and its preview scrolls, so that one opens tall.
            if !selectedAyahs.isEmpty {
                ShareAyahSheet(refs: selectedAyahs.sorted { ($0.surahID, $0.ayahID) < ($1.surahID, $1.ayahID) })
                    .smallMediumSheetPresentation(startLarge: ShareAyahSheet.opensLarge(ayahCount: selectedAyahs.count))
            }
        }
        .sheet(isPresented: $showBulkNoteSheet) {
            // One note, applied to every selected ayah (each becomes a bookmarked ayah carrying it).
            // One picked is named, as its own Add Note names it: never "1 Ayahs".
            let one = selectedAyahs.count == 1 ? selectedAyahs.first : nil
            NoteEditorSheet(
                title: one.flatMap { ref in quranData.surah(ref.surahID).map { String(localized: "Note for \($0.displayName) \(ref.surahID):\(ref.ayahID)") } }
                    ?? String(localized: "Note for \(selectedAyahs.count) Ayahs"),
                text: $bulkNoteDraft,
                replacing: selectedAyahs.filter { !settings.bookmarkNoteText(surah: $0.surahID, ayah: $0.ayahID).isEmpty }.count,
                onAttemptSave: { text in
                    if textContainsProfanity(text) {
                        return false
                    }
                    withAnimation(.easeInOut) {
                        for ref in selectedAyahs {
                            settings.setBookmarkNote(surah: ref.surahID, ayah: ref.ayahID, note: text)
                        }
                    }
                    return true
                },
                onCancel: {},
                onSave: {}
            )
            .smallMediumSheetPresentation()
        }
        // The pick is only RECORDED here; `onDismiss` performs it once the sheet is fully gone. See
        // `pendingPicked`. The picker closes itself (`QuranView.selectQuranRoute` calls `dismiss()`), so this
        // callback must not also write the binding: two dismissals of one presentation is the other
        // half of the same hazard.
        .sheet(isPresented: $showSurahPickerSheet, onDismiss: navigateToPickedSurah) {
            // `displayedSurah`, not `surah`: in page mode the reader roams freely, so the surah on
            // SCREEN (pageSurah) is the one the picker must treat as current - comparing against the
            // surah the reader was merely opened from made "Choose Surah" a silent no-op whenever the
            // pick matched it (most commonly: paging away and picking the starting surah to go back).
            //
            // The sheet is the Quran tab's own list in its Choose Surah mode, so search, sorting, the
            // grid, context menus and swipe actions are the tab's, by construction.
            QuranView(picker: QuranView.PickerMode(currentSurahID: displayedSurah.id) { picked, ayah in
                // The surah already on screen with no ayah named is not a move.
                pendingPicked = (ayah == nil && picked.id == displayedSurah.id) ? nil : (picked, ayah)
            })
            .environmentObject(settings)
            .environmentObject(quranData)
            .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showCustomRangeSheet) {
            // `displayedSurah`, not `surah`: opened from the page reader's play menu, the range belongs to
            // the surah the reader has paged to (in list mode the two are the same thing).
            let rangeSurah = displayedSurah
            PlayCustomRangeSheet(
                surah: rangeSurah,
                initialStartAyah: 1,
                initialEndAyah: PlayCustomRangeSheet.defaultEndAyah(
                    startAyah: 1,
                    surah: rangeSurah,
                    displayQiraah: settings.displayQiraahForArabic
                ),
                onPlay: { selection in
                    quranPlayer.playCustomRange(selection)
                },
                onCancel: { showCustomRangeSheet = false }
            )
            .environmentObject(settings)
            // Detents: the sheet's own (it opens at full height).
        }
        .sheet(isPresented: $showReciterPickerSheet) {
            SheetNavigationContainer {
                ReciterListView(dismissAfterSelectingReciter: true)
                    .environmentObject(settings)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                settings.hapticFeedback()
                                showReciterPickerSheet = false
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.body.weight(.semibold))
                            }
                            .tint(settings.accentColor.color)
                        }
                    }
            }
            // Full height, where the current reciter's name stands under the title and the list has the
            // room to show it checked (Abu, 2026-12-13: "for choose reciter tell me who the current reciter
            // is so maybe make it full screen").
            .smallMediumSheetPresentation(startLarge: true)
        }
        .onChange(of: playbackAlerts.showInternetAlert) { if $0 { showAlert = true; playbackAlerts.showInternetAlert = false } }
        .questionDialog(playbackAlerts.playbackAlertTitle, isPresented: $showAlert, titleVisibility: .visible) {
            if let offer = playbackAlerts.offlineReciterSwitch {
                Button("Play \(offer.suggested.displayName)") { quranPlayer.acceptOfflineReciterSwitch() }
            }
            Button("OK") { playbackAlerts.offlineReciterSwitch = nil }
        } message: {
            Text(playbackAlerts.playbackAlertMessage)
        }
        // Outside everything above, the sheets too: what is opened over the Quran is on its ground.
        .onQuranGround()
        #else
        surahCoreBody
            .navigationTitle(surah.numberedName)
        #endif
    }

    /// Everything `ayahListScreen` derives from the query text alone.
    /// The text an ayah is asked for the typed letters in (Exact Letters): its Arabic for an Arabic
    /// query, else its Latin texts, or the one Search In names.
    private func ownText(of ayah: Ayah, for letters: SearchLetters, lane: QuranSearchFilters.Lane?) -> String {
        if letters.isArabic { return ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id) }
        let other = settings.otherTranslation?.text.text(surah: surah.id, ayah: ayah.id).map { [$0] } ?? []
        let latin = latinTexts(of: ayah)
        let translations = [latin.saheeh, latin.mustafa] + other
        switch lane {
        case .translation: return translations.joined(separator: " ")
        case .transliteration: return latin.transliteration
        default: return (translations + [latin.transliteration]).joined(separator: " ")
        }
    }

    private struct ParsedSurahQuery {
        let cleanQuery: String
        let silentQuery: String?
        /// The words as they may have been typed from the ear, for a search that finds nothing.
        let heard: HeardSearch?
        /// The words with a hamza on any seat, for the same search (`SpelledOtherwise`).
        let spelled: SpelledOtherwise?
        let joinedQuery: String?
        let joinedSilentQuery: String?
        /// The query as the mushaf spells its waw nouns (`SearchFoldTables.mushafReading`), or nil.
        let mushafQuery: String?
        let hamzaFilter: Settings.HamzaPrecisionFilter?
        /// Exact Letters: what an ayah's own text has to hold as typed, or nil.
        let letters: SearchLetters?
        let booleanQuery: QuranBooleanQuery?
        /// Search In: a Latin query reads this lane alone (nil = every text).
        let lane: QuranSearchFilters.Lane?
        /// Root (the Word | Root switch) over Arabic words: the words, which the root engine then
        /// answers in place of the letter tests (`rootAyahs`). Nil for a search by the word.
        let rootWords: String?
        let pageJuzQuery: PageJuzQuery
        let ayahNumberQuery: Int?
        let dividerKeywordMode: DividerKeywordMode?
    }

    /// One-slot memo, a class so filling it never publishes.
    private final class ParsedQueryMemo {
        var key: String?
        var value: ParsedSurahQuery?
        /// What `heardAyahs` found for `key`.
        var heard: (key: String, ayahs: [Ayah])?
    }

    @State private var parsedQueryMemo = ParsedQueryMemo()

    private func parsedQuery() -> ParsedSurahQuery {
        // The filter buttons compile into the query (Whole Word, All Words, Without...), and typed
        // operator symbols are dropped on the way: `typed` is the words alone.
        let compiled = searchFilters.compile(searchText)
        let memoKey = searchText + "\u{1F}" + compiled.exact + "\u{1F}" + searchFilters.lane.rawValue
            + (searchFilters.exactLetters ? "\u{1F}letters" + searchFilters.excluded : "")
            + (compiled.root != nil ? "\u{1F}root" : "")
        if parsedQueryMemo.key == memoKey, let value = parsedQueryMemo.value { return value }
        let typed = compiled.navigation
        let cleanQuery = settings.cleanSearch(typed, whitespace: true)
        // Mirror QuranView: an Arabic query also matches the silent-letter stripped form (the matching
        // silent forms are folded into the search blob above). Always on - the fold is strictly additive.
        let silentQuery: String? = typed.containsArabicLetters
            ? settings.cleanSearchIgnoringSilentArabicLetters(typed, whitespace: true)
            : nil
        // Vocative-joined twin ("يا نساء" → "يانساء") as an ADDITIONAL lane - the mushaf glues يا to the
        // word it calls, so the spaced typing can never substring-match without it. Nil when joining
        // changes nothing.
        let joinedQuery: String? = {
            guard typed.containsArabicLetters else { return nil }
            let joined = cleanQuery.joiningVocativeYaForSearch
            return joined == cleanQuery ? nil : joined
        }()
        let joinedSilentQuery: String? = silentQuery.flatMap {
            let joined = $0.joiningVocativeYaForSearch
            return joined == $0 ? nil : joined
        }
        let trimmedLowerSearch = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let dividerKeywordMode: DividerKeywordMode? = {
            if trimmedLowerSearch == "page" || trimmedLowerSearch == "pages" { return .page }
            if trimmedLowerSearch == "juz" { return .juz }
            return nil
        }()
        let value = ParsedSurahQuery(
            cleanQuery: cleanQuery,
            silentQuery: silentQuery,
            heard: HeardSearch(typed),
            spelled: SpelledOtherwise(typed),
            joinedQuery: joinedQuery,
            joinedSilentQuery: joinedSilentQuery,
            mushafQuery: typed.containsArabicLetters ? SearchFoldTables.mushafReading(ofFolded: cleanQuery) : nil,
            // A typed hamza means it: the main fold drops ء, so نساء and نسى collapse together and
            // searching يانساء pulled in يَنسَىٰ. Only ever removes results, and only when a bare ء was typed.
            hamzaFilter: Settings.HamzaPrecisionFilter(query: typed),
            letters: searchFilters.letters(for: searchText),
            booleanQuery: QuranBooleanQuery(compiled.exact),
            lane: searchFilters.lane == .all || typed.containsArabicLetters ? nil : searchFilters.lane,
            rootWords: compiled.root,
            pageJuzQuery: parsePageJuzQuery(from: typed),
            ayahNumberQuery: parseAyahNumberQuery(from: typed),
            dividerKeywordMode: dividerKeywordMode
        )
        parsedQueryMemo.key = memoKey
        parsedQueryMemo.value = value
        return value
    }

    private func ayahListScreen(proxy: ScrollViewProxy) -> some View {
        let _ = RenderCounter.hit("SurahView.ayahListScreen")
        // Read once per pass, handed to the rows as a Bool (Phase 5 step 3).
        // The parsed query is memoized per text (Phase 5 step 10): the body ran the folds and the
        // parsers on every pass, including the playback-driven ones while the query never changed.
        let parsed = parsedQuery()
        let cleanQuery = parsed.cleanQuery
        let silentQuery = parsed.silentQuery
        let joinedQuery = parsed.joinedQuery
        let joinedSilentQuery = parsed.joinedSilentQuery
        let mushafQuery = parsed.mushafQuery
        let hamzaFilter = parsed.hamzaFilter
        let letters = parsed.letters
        let booleanQuery = parsed.booleanQuery
        let lane = parsed.lane
        let pageJuzQuery = parsed.pageJuzQuery
        let ayahNumberQuery = parsed.ayahNumberQuery
        let dividerKeywordMode = parsed.dividerKeywordMode
        let isDividerKeywordSearch = dividerKeywordMode != nil
        let isPageOrJuzSearch = pageJuzQuery.page != nil || pageJuzQuery.juz != nil
        // During a page/juz search the divider IS the context (it tells you which page/juz you're looking
        // at), so always show it then - regardless of the user's normal show-page/juz-dividers preference,
        // which only governs reading (searchText empty).
        let showBoundaryDividers = isPageOrJuzSearch || isDividerKeywordSearch || (settings.showPageJuzDividers && searchText.isEmpty)
        // Once per pass (Phase 10.8): each row asked `settings.lastListenedAyah` itself, a defaults read
        // and a `Data` compare per row on every reader body.
        let lastListened = lastListenedRow
        // The same for the rows' settings signature (2026-12-26): each of up to 286 rows walked the app's
        // scenes and windows for the width and built the long string again, on every pass.
        let rowSignature = ayahRowRenderSettingsSignature
        // Never this view's copies directly: right after a surah swap they still hold the previous
        // surah's ayahs (see `listAyahs`).
        let listRows = listAyahs
        let ayahsForQiraah = listRows.ayahs
        let ayahByID = listRows.ayahByID
        #if os(iOS)
        // The ayah numbers down the edge (the Quran tab's juz rail, for one surah). Not while a
        // search filters the list, and not on a phone in landscape: there the rows take the
        // safe-area gutter back for the text, so the rail would sit on the Arabic.
        let railItems = searchText.isEmpty && !isCompactHeight ? Self.ayahRailItems(ayahsForQiraah) : []
        #endif
        let shouldUseTextSearchBlobs = !cleanQuery.isEmpty
            && !isDividerKeywordSearch
            && !isPageOrJuzSearch
            && ayahNumberQuery == nil
        let searchBlobByAyahID = shouldUseTextSearchBlobs
            ? (searchBlobPrewarmKey == searchBlobKey && !cachedSearchBlobByAyahID.isEmpty
                ? cachedSearchBlobByAyahID
                : Self.preparedSearchCache(for: surah, settings: settings, ayahs: ayahsForQiraah).searchBlobByAyahID)
            : [:]
        #if os(iOS)
        // Root: the surah's ayahs holding a word of the typed word's root, as the root engine names
        // them. Until its first answer lands the letter tests below stand in.
        let rootRows = parsed.rootWords != nil ? rootAyahs : nil
        #else
        let rootRows: Set<Int>? = nil
        #endif
        // The marks typed, where the Quran has the words with them (`TashkeelRank.verdict`), as in the page's find.
        let marks = letters == nil && !cleanQuery.isEmpty ? quranData.verseSearchSnapshot()?.decidingMarks(searchText) : nil
        let matchedAyahs: [Ayah] = {
            guard !cleanQuery.isEmpty else { return ayahsForQiraah }
            if isDividerKeywordSearch { return [] }
            if let rootRows { return ayahsForQiraah.filter { rootRows.contains($0.id) } }

            let asTyped = ayahsForQiraah.filter { a in
                if isPageOrJuzSearch {
                    let pageMatch = pageJuzQuery.page != nil && a.page == pageJuzQuery.page
                    let juzMatch = pageJuzQuery.juz != nil && a.juz == pageJuzQuery.juz
                    return pageMatch || juzMatch
                }

                if let ayahNumberQuery {
                    return a.id == ayahNumberQuery
                }

                // A hamza the reader actually typed has to be in the ayah, not folded away. Checked
                // before the blob tests because it can only ever reject - never rescue - a candidate.
                if let hamzaFilter,
                   !hamzaFilter.matches(anyOf: [a.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)]) {
                    return false
                }

                // Exact Letters rejects too, and only that: the folded tests below still have to pass.
                if let letters, !letters.hold(in: ownText(of: a, for: letters, lane: lane)) { return false }

                // Search In: one Latin lane, folded once per ayah and lane (`SurahLaneBlobs`).
                if let lane {
                    let laneBlob = SurahLaneBlobs.blob(surahID: surah.id, ayah: a, translation: lane == .translation)
                    if let booleanQuery {
                        return matchesBooleanAyahSearch(ayah: a, haystack: laneBlob, query: booleanQuery)
                    }
                    return laneBlob.contains(cleanQuery)
                }

                if let blob = searchBlobByAyahID[a.id] {
                    if let booleanQuery {
                        return matchesBooleanAyahSearch(ayah: a, haystack: blob, query: booleanQuery)
                    }
                    if blob.contains(cleanQuery) { return true }
                    if let joinedQuery, blob.contains(joinedQuery) { return true }
                    if let mushafQuery, blob.contains(mushafQuery) { return true }
                    if silentQuery.map({ !$0.isEmpty && blob.contains($0) }) ?? false { return true }
                    return joinedSilentQuery.map { blob.contains($0) } ?? false
                }

                // Explicit surahID reads (not the bare `textArabic` conveniences): the beta riwayat
                // silently serve Hafs without it, desyncing this fallback blob from the rows.
                let fallbackArabic = a.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)
                let fallbackCleanArabic = a.textCleanArabic(for: settings.displayQiraahForArabic, surahID: surah.id)
                let latin = latinTexts(of: a)
                var fallbackParts = [
                    settings.cleanSearch(fallbackArabic),
                    settings.cleanSearch(fallbackCleanArabic),
                    settings.cleanSearch(fallbackArabic.removingDaggerAlifForSearch),
                    settings.transliterationSearchLanes(latin.transliteration),
                    settings.cleanSearch(latin.saheeh),
                    settings.cleanSearch(latin.mustafa),
                    settings.cleanSearch(String(a.id)),
                    settings.cleanSearch(a.idArabic)
                ]
                if silentQuery != nil {
                    fallbackParts.append(settings.cleanSearchIgnoringSilentArabicLetters(fallbackArabic))
                    fallbackParts.append(settings.cleanSearchIgnoringSilentArabicLetters(fallbackCleanArabic))
                }
                let fallbackBlob = fallbackParts.joined(separator: " ")

                if let booleanQuery {
                    return matchesBooleanAyahSearch(ayah: a, haystack: fallbackBlob, query: booleanQuery)
                }

                if fallbackBlob.contains(cleanQuery) { return true }
                if let joinedQuery, fallbackBlob.contains(joinedQuery) { return true }
                if let mushafQuery, fallbackBlob.contains(mushafQuery) { return true }
                if silentQuery.map({ !$0.isEmpty && fallbackBlob.contains($0) }) ?? false { return true }
                return joinedSilentQuery.map { fallbackBlob.contains($0) } ?? false
            }
            if let marks {
                return asTyped.filter {
                    TashkeelRank.verdict(marks, text: $0.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)) != .differs
                }
            }
            return asTyped.isEmpty && shouldUseTextSearchBlobs
                ? heardAyahs(ayahsForQiraah, parsed: parsed, blobs: searchBlobByAyahID) : asTyped
        }()
        // Typed with tashkeel that no ayah has in full: the ayahs carrying most of it first, each group in ayah order.
        let filteredAyahs = marks != nil ? matchedAyahs : TashkeelRank.sorted(matchedAyahs, by: searchText) {
            [$0.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)]
        }
        #if os(iOS)
        // The Page and the Quran scopes list the engines' matches in place of this surah's.
        let listsWide = findScope != .surah && (!cleanQuery.isEmpty || isDividerKeywordSearch)
        let wideRows = listsWide ? findRows(findScope) : []
        #endif
        // What select mode's Select All covers while this query narrows the list (see the box): the
        // results, and the AI MATCHES listed over them, which select on a tap as the rows do.
        if cleanQuery.isEmpty {
            listedSearchResults.refs = nil
            listedSearchResults.matches = nil
        } else {
            var listed = filteredAyahs.map { HighlightedAyahRef(surahID: surah.id, ayahID: $0.id) }
            #if os(iOS)
            if listsWide {
                listed = wideRows.map { HighlightedAyahRef(surahID: $0.surah.id, ayahID: $0.ayah.id) }
            }
            // What the search bar's arrows step through: the words' own matches, without the AI's.
            listedSearchResults.matches = isDividerKeywordSearch && !listsWide ? nil : listed
            if listsWide {
                // Nothing more to list.
            } else if !isDividerKeywordSearch {
                var seen = Set(listed)
                for hit in surahAIHits where ayahByID[hit.ayah] != nil {
                    let ref = HighlightedAyahRef(surahID: surah.id, ayahID: hit.ayah)
                    if seen.insert(ref).inserted { listed.append(ref) }
                }
            }
            #endif
            listedSearchResults.refs = listed
        }
        let boundaryModel = showBoundaryDividers ? quranData.boundaryModel(forSurah: surah.id) : nil
        let trailingSearchBoundaryDivider: BoundaryDividerModel? = {
            guard showBoundaryDividers, isPageOrJuzSearch, !isDividerKeywordSearch else { return nil }
            guard let boundaryModel else { return nil }
            guard let lastFilteredAyahID = filteredAyahs.last?.id else { return nil }

            if let idx = ayahsForQiraah.firstIndex(where: { $0.id == lastFilteredAyahID }) {
                let nextIndex = ayahsForQiraah.index(after: idx)
                if nextIndex < ayahsForQiraah.endIndex {
                    let nextAyah = ayahsForQiraah[nextIndex]
                    return boundaryModel.dividerBeforeAyah[nextAyah.id]
                }
            }

            return boundaryModel.endDivider
        }()
        let trailingSearchBoundaryScrollTarget: Int? = {
            guard showBoundaryDividers, isPageOrJuzSearch, !isDividerKeywordSearch else { return nil }
            guard let boundaryModel else { return nil }
            guard let lastFilteredAyahID = filteredAyahs.last?.id else { return nil }

            if let idx = ayahsForQiraah.firstIndex(where: { $0.id == lastFilteredAyahID }) {
                let nextIndex = ayahsForQiraah.index(after: idx)
                if nextIndex < ayahsForQiraah.endIndex {
                    let nextAyah = ayahsForQiraah[nextIndex]
                    if boundaryModel.dividerBeforeAyah[nextAyah.id] != nil {
                        return nextAyah.id
                    }
                }
            }
            if boundaryModel.endDivider != nil {
                return ayahsForQiraah.last?.id
            }
            return nil
        }()
        let startOfSurahDivider: BoundaryDividerModel? = {
            guard showBoundaryDividers else { return nil }
            if searchText.isEmpty { return boundaryModel?.startDivider }
            // Page/juz search: the surah's first ayah has no `dividerBeforeAyah` entry, so when the searched
            // page/juz is the one the surah begins on (first ayah is in the results), surface the start
            // divider too - otherwise the "Page X • Juz Y" header is missing for that first page.
            if isPageOrJuzSearch,
               let firstID = ayahsForQiraah.first?.id,
               filteredAyahs.contains(where: { $0.id == firstID }) {
                return boundaryModel?.startDivider
            }
            return nil
        }()
        let endOfSurahDivider: BoundaryDividerModel? = {
            guard showBoundaryDividers, searchText.isEmpty else { return nil }
            return boundaryModel?.endOfSurahDivider
        }()
        let previousSurah = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? neighboringSurah(before: surah.id) : nil
        let nextSurah = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? neighboringSurah(after: surah.id) : nil
        // The floating page/juz overlay is always shown when boundary dividers exist; there is no
        // separate opt-in setting for it anymore.
        let shouldUpdateFloatingPageJuzOverlay = showBoundaryDividers && searchText.isEmpty && surah.pageOrJuzChangesWithinSurah
        // (The floating page/juz model and the ayah progress fraction are derived INSIDE the pinned
        // header's `ReaderPinnedHeader` closure now - they read the scroll anchor, and deriving them
        // here would re-run this whole body on every scroll tick.)
        let keywordDividerModels: [BoundaryDividerModel] = {
            guard let mode = dividerKeywordMode else { return [] }
            guard let boundaryModel else { return [] }

            var allDividerModels: [BoundaryDividerModel] = []

            if let start = boundaryModel.startDivider {
                allDividerModels.append(start)
            }

            for ayah in ayahsForQiraah {
                if let model = boundaryModel.dividerBeforeAyah[ayah.id] {
                    allDividerModels.append(model)
                }
            }

            if let end = boundaryModel.endDivider {
                allDividerModels.append(end)
            }

            var seen = Set<String>()
            return allDividerModels.filter { model in
                let matches: Bool
                let dedupeKey: String
                switch mode {
                case .page:
                    matches = model.text.localizedCaseInsensitiveContains("Page")
                    dedupeKey = model.text
                case .juz:
                    matches = model.text.localizedCaseInsensitiveContains("Juz")
                    dedupeKey = model.juzSegment
                        ?? (model.pageSegment.localizedCaseInsensitiveContains("Juz") ? model.pageSegment : model.text)
                }
                guard matches else { return false }
                return seen.insert(dedupeKey).inserted
            }
        }()
        let searchCount = isDividerKeywordSearch ? keywordDividerModels.count : filteredAyahs.count
        listedSearchResults.inSurah = cleanQuery.isEmpty && !isDividerKeywordSearch ? nil : searchCount
        #if os(iOS)
        // The list holds a search's answers: the previous and next surah and the basmalah stand down, as
        // a searched hadith chapter's pair does, and the matches carry their own header.
        let listsResults = !cleanQuery.isEmpty || isDividerKeywordSearch
        let countsOnTop = isDividerKeywordSearch && !listsWide
        // Page and juz searches keep the reading rows: the page dividers between them are the answer.
        let showsCompactResults = compactRows && !cleanQuery.isEmpty && !isPageOrJuzSearch
        #else
        let listsResults = false
        let countsOnTop = !searchText.isEmpty
        let showsCompactResults = false
        #endif
        // (Anchor syncing lives in AyahVisibilityModel.syncDerived now - a set mutation derives and
        // publishes it there, without touching this view's state.)

        return
            List {
                Group {
                khatmProgressSection()
                qiraahNoticeSection()

                Section {
                } header: {
                    // The surah header now lives in the always-pinned top safeAreaInset, so this section
                    // header only carries the search results-count pill (trailing, visible while searching):
                    // on the watch, and for a page or juz keyword, which lists dividers. An iPhone search's
                    // ayahs have theirs right over them (`matchesHeader`).
                    // watchOS has no safeAreaInset header, so it keeps the header here - its removal in
                    // 4.5.0 (when the header moved into the iOS-only inset) was a regression.
                    #if os(watchOS)
                    if searchText.isEmpty {
                        SurahSectionHeader(surah: surah)
                    }
                    #endif
                    if countsOnTop {
                        HStack(spacing: 8) {
                            Spacer()

                            Text(SearchResultCount.text(searchCount, dividerKeywordMode == .page ? .page : (dividerKeywordMode == .juz ? .juz : .ayah)).localizedDigits)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .contentSurface(chip: .caption)
                        }
                        .animation(.easeInOut, value: searchText)
                        .transition(.opacity)
                        .padding(.vertical, -12)
                    }
                }

                #if !os(watchOS)
                // The pair above the surah as well as under it (Abu, 2026-12-24, the day it was gone: "Bring
                // back ... the previous/next"). `surahListTopTargetID` mirrors this condition, so a swap
                // never scrolls to a row that is not there.
                if !listsResults, previousSurah != nil || nextSurah != nil {
                    Section {
                        surahNavigationButtonPair(previous: previousSurah, next: nextSurah)
                    }
                    .id(Self.navTopAnchorID)
                }
                #endif

                if !listsResults {
                Section {
                    VStack {
                        // Riwayah-aware read (the bare `textCleanArabic` var silently serves Hafs
                        // for beta riwayat): whether al-Fatihah's first NUMBERED ayah is the
                        // bismillah differs by counting tradition, and this check decides which
                        // header to show above it.
                        // `removeDots: false`, always (2026-10-04): left to the setting, Hide Arabic
                        // Dots turned the ب into its dotless form, "بسم" never matched, and
                        // al-Fatihah got the basmala header above an ayah 1 that IS the basmala.
                        // The page composer makes the same test on the dotted text.
                        let firstAyahClean = ayahsForQiraah.first
                            .map { $0.textCleanArabic(for: settings.displayQiraahForArabic, surahID: surah.id, removeDots: false).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
                        let showTaawwudh = (surah.id == 9) || (surah.id == 1 && firstAyahClean.hasPrefix("بسم"))
                        if showTaawwudh {
                            HeaderRow(
                                arabicText: "أَعُوذُ بِٱللَّهِ مِنَ ٱلشَّيۡطَٰنِ ٱلرَّجِيمِ",
                                englishTransliteration: "Aʿūdhu bi-llāhi mina sh-shayṭāni r-rajīm",
                                englishTranslation: "I seek refuge in Allah from the accursed Satan."
                            )
                        } else {
                            HeaderRow(
                                // Read from the Quran the app ships rather than from a copy here (the
                                // copy this replaced had drifted to a doubled kasra).
                                arabicText: Ayah.openingBasmalah,
                                englishTransliteration: "Bismi llāhi r-raḥmāni r-raḥīm",
                                englishTranslation: "In the name of Allah, the Compassionate, the Merciful.",
                                // The basmalah is al-Fatihah 1, so the reader's own translation has it.
                                other: settings.otherMeaning(surah: 1, ayah: 1),
                                isBasmalah: true
                            )
                        }
                    }
                }
                .id(Self.headerRowAnchorID)
                .watchBareRow(vertical: 2)
                }

                #if os(iOS)
                // ASK AI first, the tabs' rule (2026-12-13): from three letters, never for a bare
                // number or reference, which names a place and asks nothing.
                if !searchText.isEmpty, !isDividerKeywordSearch, !listsWide, surahAskAIApplies {
                    Section(header: SectionIconHeader(String(localized: "ASK AI"), icon: "sparkles")) {
                        surahAskPromptRow
                    }
                }

                if !searchText.isEmpty, !isDividerKeywordSearch, !listsWide, !surahAIHits.isEmpty {
                    Section {
                        // Each hit's ayah is found before the ForEach, so a row is never an
                        // `if let` (see `OneRow`).
                        ForEach(surahAIHits.compactMap { hit in ayahsForQiraah.first { $0.id == hit.ayah }.map(AIMatchRow.init) }) { row in
                            surahAIHitRow(row.ayah)
                        }
                    } header: {
                        SectionPillHeader(title: String(localized: "AI MATCHES"), count: surahAIHits.count, icon: "sparkles")
                    }
                }
                if listsWide { wideResults(wideRows) }
                let listsSurah = !listsWide
                #else
                let listsSurah = true
                #endif

                if !listsSurah {
                    EmptyView()
                } else if isDividerKeywordSearch {
                    ForEach(Array(keywordDividerModels.enumerated()), id: \.offset) { _, dividerModel in
                        Section {
                            if let bm = boundaryModel {
                                listBoundaryDivider(
                                    model: dividerModel,
                                    nextAyahID: scrollTargetAyahID(
                                        forDivider: dividerModel,
                                        boundaryModel: bm,
                                        ayahsForQiraah: ayahsForQiraah
                                    ),
                                    showAyahPreview: true
                                )
                            } else {
                                listBoundaryDivider(model: dividerModel, nextAyahID: nil)
                            }
                        }
                    }
                } else {
                    if let startOfSurahDivider {
                        Section {
                            listBoundaryDivider(model: startOfSurahDivider, nextAyahID: ayahsForQiraah.first?.id, showAyahLabel: false)
                                .watchBareRow()
                        }
                        .onAppear {
                            if shouldUpdateFloatingPageJuzOverlay, let nextID = filteredAyahs.first?.id {
                                visibility.visibleBoundaryAyahIDs.insert(nextID)
                            }
                        }
                        .onDisappear {
                            if shouldUpdateFloatingPageJuzOverlay, let nextID = filteredAyahs.first?.id {
                                visibility.visibleBoundaryAyahIDs.remove(nextID)
                            }
                        }
                    }

                    #if os(iOS)
                    if listsResults {
                        matchesHeader(count: filteredAyahs.count)
                    }
                    if showsCompactResults, !filteredAyahs.isEmpty {
                        compactResults(filteredAyahs.map { FindRow(key: surah.ayahKey($0.id), surah: surah, ayah: $0) })
                    }
                    #endif

                    // Keyed by SURAH:AYAH, never by `ayah.id` alone, so a surah swap replaces
                    // every row instead of reusing them across surahs (see `SurahScopedAyah`).
                    ForEach(showsCompactResults ? [] : surahScopedAyahs(filteredAyahs), id: \.key) { entry in
                        let ayah = entry.ayah
                        let dividerBefore = showBoundaryDividers ? boundaryModel?.dividerBeforeAyah[ayah.id] : nil

                        if let dividerBefore {
                            Section {
                                listBoundaryDivider(model: dividerBefore, nextAyahID: ayah.id, showAyahLabel: false)
                                    .watchBareRow()
                            }
                            .onAppear {
                                if shouldUpdateFloatingPageJuzOverlay {
                                    visibility.visibleBoundaryAyahIDs.insert(ayah.id)
                                }
                            }
                            .onDisappear {
                                if shouldUpdateFloatingPageJuzOverlay {
                                    visibility.visibleBoundaryAyahIDs.remove(ayah.id)
                                }
                            }
                        }

                        ayahRowGroup(ayah, lastListened: lastListened, signature: rowSignature)
                        .id(ayah.id)
                        .watchRowInsets(EdgeInsets(top: 6, leading: 10, bottom: 7, trailing: 10))
                    }

                    if let endOfSurahDivider {
                        Section {
                            listBoundaryDivider(model: endOfSurahDivider, nextAyahID: nil)
                                .watchBareRow()
                        }
                    }

                    #if os(iOS)
                    // The translation's name, once: it was under every ayah until 2026-12-23.
                    if !listsResults, settings.isHafsDisplay,
                       settings.showEnglishSaheeh, !settings.showEnglishMustafa {
                        Text(verbatim: "Saheeh International")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    }
                    #endif

                    #if !os(watchOS)
                    if !listsResults, previousSurah != nil || nextSurah != nil {
                        Section {
                            surahNavigationButtonPair(previous: previousSurah, next: nextSurah)
                                // Only the BOTTOM pair marks "reached the end" - it sits below the last
                                // ayah, so its appearance is what fills the progress bar.
                                .onAppear { visibility.nextSurahButtonVisible = true }
                                .onDisappear { if visibility.nextSurahButtonVisible { visibility.nextSurahButtonVisible = false } }
                        }
                    }
                    #endif

                    if let trailingSearchBoundaryDivider {
                        Section {
                            listBoundaryDivider(
                                model: trailingSearchBoundaryDivider,
                                nextAyahID: trailingSearchBoundaryScrollTarget,
                                showAyahLabel: false
                            )
                        }
                    }
                }
                }
                .themedListRowBackground()
            }
            #if os(iOS)
            .jumpIndexRailRoom(railItems)
            #endif
            .watchShortRows()
            #if os(watchOS)
            .watchTightSections(3)
            #endif
            .applyConditionalListStyle(disableNowPlayingInset: true, topContentMargin: 11, readingWidth: true)
            #if os(iOS)
            .opacity(searchLeaves ? 0 : 1)
            #endif
            // A phone in landscape: the sensor housing's safe area insets the list 62 pt on EACH side
            // (measured, 874 pt band -> 750 pt of list), which is 14% of the screen spent on nothing
            // while the ayah text wraps harder for it. The scroll view takes the full width back and
            // the ROWS carry the housing's clearance themselves (`landscapeReadingGutter`), so text
            // still never runs under the notch - but only on the side the notch is actually on, and
            // the other side reads edge to edge.
            .readerLandscapeWidth(isCompactHeight)
            #if os(iOS)
            .jumpIndexRail(railItems, accessibilityName: String(localized: "Ayah index"), proxy: proxy, showsProgress: false,
                           tint: settings.readerControlInk) { item in
                ayahsForQiraah.indices.contains(item.id) ? ayahsForQiraah[item.id].id : nil
            }
            #endif
            // Apple Music-style: the bottom bars minimize while scrolling down, restore on scroll-up.
            .collapseBarsOnScroll($barsCollapsed)
            .trackUserScrollTouch(userTouching.binding)
            #if os(iOS)
            .handsOverListBeforeScrollPhases { userTouching.list = $0 }
            #endif
            // Feeds the progress bar and the place its true scroll position. `visibility` is
            // deliberately unobserved by this view, so these writes re-render only those two.
            .trackScrollFraction { visibility.setScrollFraction($0) }
            #if os(iOS)
            // The ayah numbers down the right edge say where the list is; the bar is for a list without them (Abu,
            // 2027-01-01: "Don't put a top progress view unless there is no progress view scroller on the right").
            .overlay(alignment: .top) { WithoutJumpRail(items: railItems) { listProgressBar } }
            #endif
            .compactListSectionSpacing()
            #if DEBUG && os(iOS)
            .debugCompactPress($compactRows)
            #endif
            #if os(iOS)
            .onChange(of: scrollDown) { value in
                guard let target = value else { return }
                // A tap on a matched row (from search): keep the row easy to spot once the search clears.
                // A TEXT query keeps its accent-colored snippet on the row (until touched); a reference
                // query ("5:3", "page 12") has nothing to color, so it gets the grey tint as before.
                let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                let isTextQuery = !trimmedQuery.isEmpty && trimmedQuery.rangeOfCharacter(from: .decimalDigits) == nil
                if isTextQuery {
                    arrivalTerm = trimmedQuery
                    // A Root row's words go with it by place, as they do from the tab's search.
                    arrivalWords = rootWords(for: target)
                    arrivalAyahID = target
                }
                // Reference queries ("5:3") get the selection tint too - the landing alone is easy to
                // lose once the list settles, so mark it like any other search arrival.
                highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: target)
                if !searchText.isEmpty {
                    settings.hapticFeedback()
                    leaveSearch(landingOn: target)
                } else {
                    glide(to: target, proxy: proxy)
                }
                scrollDown = nil
            }
            .onChange(of: searchText) { newValue in
                guard newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                // Out of the search: on the match that was tapped, or back where the reader was. The next one
                // looks in the surah again, unless this is only the text being typed anew.
                if !isAyahSearchFocused { findScope = .surah }
                let place = placeBeforeSearch
                placeBeforeSearch = nil
                if let target = pendingScrollAfterSearchClear {
                    pendingScrollAfterSearchClear = nil
                    scrollToAyah(target, proxy: proxy)
                } else if let place {
                    if place == listAyahs.ayahs.first?.id {
                        scrollToListTop(proxy: proxy)
                    } else {
                        scrollToAyah(place, proxy: proxy)
                    }
                }
            }
            .onChange(of: searchText) { newValue in
                steppedMatch = nil
                runSurahAISearch(query: newValue)
            }
            .task(id: wideAsk) { await landWideFind(wideAsk) }
            .onChange(of: semanticEngine.readyCorpora) { ready in
                guard ready.contains(QuranSemanticCorpus.id), !searchText.isEmpty else { return }
                runSurahAISearch(query: searchText)
            }
            #endif
            .onAppear {
                rebuildQiraahCaches()
                // Always open at the requested ayah (or the top for a whole-surah open). Navigating to a
                // surah/ayah should refresh to that target rather than restoring wherever the user last
                // scrolled on a previous visit.
                let target = ayah.flatMap { nearestExistingAyahID($0, in: ayahsForQiraah.map { $0.id }) }
                if let target {
                    visibility.setAnchor(target)
                    if !didScrollDown {
                        didScrollDown = true
                        scrollToAyah(target, proxy: proxy)
                        // Any targeted arrival selects its ayah - for a text search the accent snippet
                        // shows the match and the selection shows the landing; a "5:6" reference has only
                        // the selection. One tap clears it.
                        highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: target)
                    }
                } else if visibility.firstVisibleAyahID == nil {
                    visibility.setAnchor(ayahsForQiraah.first?.id)
                }
            }
            // The screen stays up while the highlight is moving down the list: the reader is following
            // along with it and never touches the glass, so the idle timer would otherwise sleep the
            // display mid-ayah (Abu, 2026-10-07). Keyed to a TRACKED, PLAYING ayah in THIS surah, so
            // pausing, finishing, or listening with the app in the background all let it sleep again.
            // See `ScreenWakeLock`.
            .keepScreenAwake(while: nowPlaying.isPlaying
                             && nowPlaying.currentSurahNumber == surah.id
                             && nowPlaying.currentAyahNumber != nil)
            .onChange(of: nowPlaying.currentAyahNumber) { newVal in
                // Follow the reciter - unless the reader's finger is on the list (holding an ayah to
                // read along, or mid-scroll). Their touch wins; following resumes on the next ayah
                // after they let go.
                //
                // Also hold still while any per-ayah sheet (tafsir, share, note...) is open: the sheet
                // is presented FROM its List row, and scrolling that row out of the visible window
                // tears the row down - which dismissed the open sheet (and could take the presentation
                // stack down with it) on every ayah advance. See `AyahSheetPresence`.
                //
                // And while ayahs are being selected: the list scrolling itself to the reciter between
                // two taps took the ayahs being picked off the screen (2026-11-19). Following resumes
                // on the next ayah after Done.
                if let id = newVal, surah.id == nowPlaying.currentSurahNumber, !userTouching.value,
                   !AyahSheetPresence.shared.anySheetOpen, !isSelectingAyahs {
                    #if os(iOS)
                    // With the app off the screen (the phone locked, another app in front) nobody sees the list
                    // move, and moving it builds and lays out every row it passes: measured, a recitation
                    // heard with the reader hidden cost 2,090 ms of processor time in 30 s against 1,280 with
                    // no reader open (2026-12-26). The list goes to the reciter once, as the app comes back.
                    if UIApplication.shared.applicationState == .background {
                        followDebt.owed = true
                        return
                    }
                    #endif
                    // The row to follow is the reader's number for the player's (Hafs) ayah.
                    glide(to: QiraahComparison.readerNumber(forHafs: id, surahID: surah.id), proxy: proxy)
                }
            }
            #if os(iOS)
            // Back on screen: the one move the list skipped while hidden, to wherever the reciter is now.
            .onChange(of: scenePhase) { phase in
                guard phase == .active, followDebt.owed else { return }
                followDebt.owed = false
                if let id = nowPlaying.currentAyahNumber, surah.id == nowPlaying.currentSurahNumber, !userTouching.value,
                   !AyahSheetPresence.shared.anySheetOpen, !isSelectingAyahs {
                    glide(to: QiraahComparison.readerNumber(forHafs: id, surahID: surah.id), proxy: proxy)
                }
            }
            #endif
            .onChange(of: settings.displayQiraah) { _ in
                copies.key = ""
                copies.surahID = nil
                rebuildQiraahCaches()
                // The rows both counts have stay on screen and never report in again, so they are kept: emptied,
                // the next row to come in at the bottom counted as the topmost, and the place pill and Last
                // Read ran a screenful ahead (2026-12-26).
                let rows = visibility.visibleAyahIDs, boundaries = visibility.visibleBoundaryAyahIDs
                visibility.resetScrollTracking()
                visibility.visibleAyahIDs = rows.filter { copies.ayahByID[$0] != nil }
                visibility.visibleBoundaryAyahIDs = boundaries.filter { copies.ayahByID[$0] != nil }
            }
            // A translation that arrived or went while the surah was open: its words are ready before a search.
            .onChange(of: settings.quranTranslationStamp) { _ in prewarmSearchBlobs() }
            .onChange(of: surah.id) { _ in
                rebuildQiraahCaches()
                visibility.resetScrollTracking()
                didScrollDown = false
                // `nextSurahButtonVisible` is left to the footer pair's own onAppear / onDisappear. That
                // Section is not keyed by surah, so it survives the swap: forcing false here while it
                // stayed on screen (Quraysh -> Next -> Al-Ma'un, both one screen long) left the bar at
                // the empty anchor fill, since its onAppear never fires again to set it back.
                let prepared = Self.preparedCache(for: surah, settings: settings)
                if let sel = ayah, let target = nearestExistingAyahID(sel, in: prepared.ayahs.map { $0.id }) {
                    visibility.setAnchor(target)
                    scrollToAyah(target, proxy: proxy)
                } else if let top = prepared.ayahs.first?.id {
                    visibility.setAnchor(top)
                    // Previous/Next lands at the LITERAL top - nav buttons and surah header included -
                    // not at ayah 1 with everything above it hidden.
                    scrollToListTop(proxy: proxy)
                }
            }
            .onChange(of: ayah) { newValue in
                guard let newValue,
                      let target = nearestExistingAyahID(newValue, in: listAyahs.ayahs.map { $0.id }) else { return }
                visibility.setAnchor(target)
                didScrollDown = true
                scrollToAyah(target, proxy: proxy)
                if let arrival = AyahArrivalTerm.shared.consume(surahID: surah.id, ayahID: newValue) {
                    arrivalTerm = arrival.term
                    arrivalWords = arrival.words
                    arrivalAyahID = target
                }
                // A route re-target (another search hit while this surah is open) selects its ayah; a
                // list ↔ page mode switch does not - that would mark an ayah the user never chose.
                if modeSwitchAyah == nil {
                    highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: target)
                }
            }
            #if os(iOS)
            // `adaptiveSafeArea`, NOT a raw `safeAreaInset` (Abu, 2026-10-07: "going from horizontal to
            // vertical or vice versa ruins list"). This screen stacks TWO bottom insets, and on iOS 26+
            // the outer one below is a `safeAreaBar` while this one was a plain `safeAreaInset`. The two
            // reserve room differently: the bar floats its content over the scroll area, so with the
            // mismatched pair the list only ever reserved room for ONE of them. The ayah card's last
            // lines ran under the legend row and the search field and the rows showed through behind the
            // tab bar - on iOS 27, in PLAIN PORTRAIT on launch, not only after a rotation (verified
            // against clean main, so this is a long-standing defect the rotation merely made obvious).
            // Matching the mechanism makes the two stack as a single reserved band in both orientations.
            .adaptiveSafeArea(edge: .bottom, spacing: 0) {
                let active = nowPlaying.isPlaying || nowPlaying.isPaused
                // Insert/remove the bar on isPlaying||isPaused with `.animation` so SwiftUI animates BOTH the
                // fade (the bar's `.transition`) and the height collapse natively. The bar keeps its content
                // while fading out via `retainedContext`, and "Stop Playing" defers `stop()`, so closing works.
                VStack(spacing: 0) {
                    // Now Playing rides on TOP of the whole bottom stack, matching the Quran tab, so the bar
                    // sits in the same place no matter which screen is playing.
                    if active {
                        nowPlayingInset(proxy: proxy)
                            .padding(.horizontal, 24)
                            .transition(.opacity)
                            // The mini player minimizes with the rest of the bars.
                            .minimizedBarStyle(barsCollapsed && !isAyahSearchFocused)
                    }

                }
                .padding(.bottom, active ? BottomBarCushion.standard : 0)
                .background(Color.white.opacity(0.00001))
                .animation(.easeInOut, value: active)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            }
            // `spacing: 0`: the legend row above already carries the 8pt cushion; pre-26
            // `safeAreaInset`'s default 8pt on top of it made the gap 16pt where iOS 26 draws 8.
            .adaptiveSafeArea(edge: .bottom, spacing: 0) {
                bottomInsetContent(proxy: proxy)
                    // Apple Music-style: the search/play row shrinks toward the bottom edge while scrolling
                    // down; typing in it always restores full size.
                    .minimizedBarStyle(barsCollapsed && !isAyahSearchFocused)
            }
            // The rows paint by the Match button's rule, not only filter by it.
            .environment(\.searchWordRule, searchFilters.highlightWordRule(for: searchText))
            #endif
    }

    @ViewBuilder
    private func khatmProgressSection() -> some View {
        if shouldShowKhatmProgress {
            Section {
                if settings.isHafsDisplay {
                    #if os(iOS)
                    // The khatm's card in small: the ring is this surah, the line under it the whole Quran.
                    HStack(spacing: 14) {
                        KhatmRing(fraction: Double(khatmCompletedAyahCount) / Double(max(surah.numberOfAyahs, 1)),
                                  color: settings.accentColor.color, size: 52, lineWidth: 5) {
                            if khatmCompletedAyahCount >= surah.numberOfAyahs {
                                Image(systemName: "checkmark")
                                    .font(.headline.weight(.bold))
                            } else {
                                Text(verbatim: DataChartFormat.percent(Double(khatmCompletionPercent), digits: 0))
                                    .font(.footnote.weight(.bold))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                        }
                        .foregroundStyle(settings.accentColor.color)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(khatmCompletedAyahCount) of \(surah.numberOfAyahs) ayahs read")
                                .font(.headline)
                            Text("\(khatmOverviewPercent)% of the Quran")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                    .onAppear { computeKhatmOverviewIfNeeded(force: false) }
                    #else
                    VStack(alignment: .leading, spacing: 10) {
                        Color.clear.frame(height: 0).onAppear { computeKhatmOverviewIfNeeded(force: false) }

                        HStack(alignment: .firstTextBaseline) {
                            Label("\(khatmCompletedAyahCount)/\(surah.numberOfAyahs) ayahs", systemImage: khatmCompletedAyahCount >= surah.numberOfAyahs ? "checkmark.circle.fill" : "circle.dashed")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color.opacity(khatmCompletedAyahCount > 0 ? 1 : 0.65))

                            Spacer()

                            Text("\(khatmCompletionPercent)%")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.secondary)
                        }

                        ProgressView(value: Double(khatmCompletedAyahCount), total: Double(max(surah.numberOfAyahs, 1)))
                            .tint(settings.accentColor.color)

                        Text("Overall: \(khatmOverviewPercent)% completed")
                            .font(.subheadline)
                            .foregroundStyle(settings.accentColor.color)
                    }
                    .padding(.vertical, 4)
                    #endif
                } else {
                    // Khatm tracking is Hafs-only (see `markKhatmAyahComplete` / `isKhatmAyahComplete`, both
                    // guarded by `isHafsDisplay`). On any other riwayah the bar would just sit at 0, so say
                    // why instead of showing a dead progress bar. The riwayah notice below has the switch button.
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(settings.accentColor.color)

                        Text("Khatm progress is only tracked on Hafs an Asim. Switch back to the default riwayah below to track this reading.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                SectionIconHeader(String(localized: "KHATM"), icon: "flag.checkered", accentTitle: true)
            }
            .onReceive(settings.objectWillChange) { _ in computeKhatmOverviewIfNeeded(force: false) }
            .id(Self.khatmTopAnchorID)
        }
    }

    @ViewBuilder
    private func qiraahNoticeSection() -> some View {
        if !settings.isHafsDisplay {
            let option = Settings.Riwayah.option(for: settings.displayQiraah)
            Section {
                #if os(watchOS)
                watchQiraahNotice(option)
                #else
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: "character.book.closed.fill.ar")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(settings.accentColor.color)
                            .frame(width: 34, height: 34)
                            .background(settings.accentColor.color.opacity(0.12), in: Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Current Riwayah")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            // The Arabic interface names the riwayah once, in Arabic (`displayLabel`).
                            HStack {
                                Text(option.displayLabel())
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)

                                if !AppLanguage.isArabicScript {
                                    // Wraps as far as it needs, never shrunk (Abu, 2026-12-10: "it's chopped").
                                    Text(Surah.arabicLabel(option.arabic))
                                        .arabicName(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }

                    // The beta-TEXT warning stays on screen while beta text is actually
                    // rendering - the one-time consent is easy to forget three surahs
                    // later. Reading the facsimile (or pre-consent) shows no warning:
                    // the print is exact.
                    if option.beta, settings.betaQiraatEnabled {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)

                            Text("Beta text: digitized by machine and not yet verified word by word. Do not rely on it for memorization.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    Button {
                        settings.hapticFeedback()
                        confirmConvertQiraahToHafs = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.uturn.backward")
                            Text("Use Default Hafs an Asim")
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(settings.accentColor.color.opacity(0.11), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    // On the button that asks, so the dialog comes out of it (Abu, 2026-12-12).
                    .modifier(ConvertToHafsDialog(isPresented: $confirmConvertQiraahToHafs))
                }
                .padding(.vertical, 6)
                #endif
            }
            .id(Self.qiraahTopAnchorID)
        }
    }

    #if os(watchOS)
    /// The riwayah being read, as one row whose tap offers Hafs again. The phone's card (badge, label,
    /// name, button) filled the whole watch face and still cut the name off (2026-12-15).
    private func watchQiraahNotice(_ option: Settings.Riwayah.Option) -> some View {
        Button {
            settings.hapticFeedback()
            confirmConvertQiraahToHafs = true
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(option.displayLabel())
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)

                    if !AppLanguage.isArabicScript {
                        Text(Surah.arabicLabel(option.arabic))
                            .arabicName(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Image(systemName: "arrow.uturn.backward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHint(Text("Use Default Hafs an Asim"))
        .modifier(ConvertToHafsDialog(isPresented: $confirmConvertQiraahToHafs))
    }
    #endif

    private func computeKhatmOverviewIfNeeded(force: Bool = false) {
        let totalCompleted = settings.khatmTotalCompleted(in: quranData.quran)
        guard force || totalCompleted != khatmOverviewLastSignature else { return }
        khatmOverviewLastSignature = totalCompleted

        let totalAyahs = quranData.quran.reduce(0) { $0 + $1.numberOfAyahs }
        khatmOverviewPercent = QuranData.wholePercent(totalCompleted, of: totalAyahs)
    }


    #if os(iOS)
    private func bottomInsetContent(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
            if isSelectingAyahs {
                selectionActionBar()
            } else {
                playbackAndSearchControls(proxy: proxy)
            }
        }
    }

    // MARK: - Multi-select bulk actions

    /// Turns select mode on with nothing in it: no checked ayah, and no ayah left lit from before. The
    /// reading mark (a tapped ayah, or the one a bookmark or search opened at) is a tint, and inside select
    /// mode a tint reads as "selected" although the bar's actions never touch it (Abu, 2026-11-16: "if an
    /// ayah was selected before unselect all ayahs so its not confusing"). A search arrival's accent
    /// snippet goes with it. Callers wrap this in their own animation.
    ///
    /// `first` is the ayah the mode was started FROM (its ⋯ menu or its actions sheet), checked from
    /// the start; the title menu passes nothing.
    private func beginSelectingAyahs(with first: HighlightedAyahRef? = nil) {
        rebuildQiraahCaches()
        // A search still being typed keeps its results under select mode, but not its keyboard: the
        // bar it is typed in gives way to the action bar. The focus flag is cleared by hand because
        // a field that leaves the screen focused never reports losing it, and left on it would bring
        // the bar back after Done in its typing layout, without the play button.
        endEditing()
        if isAyahSearchFocused { isAyahSearchFocused = false }
        highlightedAyah = nil
        arrivalTerm = nil
        arrivalAyahID = nil
        selectedAyahs = first.map { [$0] } ?? []
        selectionAnchor = first
        isSelectingAyahs = true
    }

    /// A shared run of ayahs (`AyahArrivalRange`) as the selection: select mode on with the run
    /// checked, the way a hold extends one. The printed mushaf selects nothing (the title menu's
    /// rule), so there the run's first ayah keeps the plain arrival mark.
    private func selectArrivalRun(_ run: ClosedRange<Int>, surahID: Int) {
        guard !(settings.quranPageMode && settings.resolvedMushafPageLanguage.isPDF),
              let target = quranData.surah(surahID) else { return }
        let last = min(run.upperBound, target.numberOfAyahs(for: settings.displayQiraahForArabic))
        guard last > run.lowerBound else { return }
        withAnimation(.easeInOut) {
            beginSelectingAyahs(with: HighlightedAyahRef(surahID: surahID, ayahID: run.lowerBound))
            selectedAyahs = Set((run.lowerBound...last).map { HighlightedAyahRef(surahID: surahID, ayahID: $0) })
        }
    }

    /// The actions sheet's "Select Ayahs" tile: closes the sheet and starts select mode with its ayah
    /// checked, in either reader (the page reader's long press opens this same sheet). Nil, so no
    /// tile, while select mode is already on, and on the printed mushaf, where nothing can be selected
    /// (the title menu's own rule).
    private func sheetSelectAyahsAction(_ request: AyahRowSheetRequest) -> (() -> Void)? {
        guard !isSelectingAyahs,
              !(settings.quranPageMode && settings.resolvedMushafPageLanguage.isPDF) else { return nil }
        let ref = HighlightedAyahRef(surahID: request.surah.id, ayahID: request.ayah.id)
        return {
            rowSheet = nil
            withAnimation(.easeInOut) {
                beginSelectingAyahs(with: ref)
            }
        }
    }

    /// Toggle one ayah's membership in the selection. The single funnel for both readers, so a page-mode tap
    /// and a list-mode tap build exactly the same set. The ayah checked last is where a hold runs
    /// from (`extendSelection`); unchecking that ayah leaves nothing to run from.
    private func toggleSelection(surahID: Int, ayahID: Int) {
        let ref = HighlightedAyahRef(surahID: surahID, ayahID: ayahID)
        if selectedAyahs.contains(ref) {
            selectedAyahs.remove(ref)
            if selectionAnchor == ref { selectionAnchor = nil }
        } else {
            selectedAyahs.insert(ref)
            selectionAnchor = ref
        }
    }

    /// A hold in select mode, both readers: every ayah from the one checked last through the held
    /// one joins the selection (2:30 checked, hold 2:40: eleven ayahs), and the held ayah is where
    /// the next hold runs from. With nothing to run from (nothing checked yet, the last one
    /// unchecked again, or the hold is on that very ayah) it is a slow tap and toggles the ayah, as
    /// it did before there were runs. A run only ever adds: it never unchecks an ayah.
    private func extendSelection(surahID: Int, ayahID: Int) {
        let held = HighlightedAyahRef(surahID: surahID, ayahID: ayahID)
        guard let anchor = selectionAnchor, anchor != held, selectedAyahs.contains(anchor) else {
            toggleSelection(surahID: surahID, ayahID: ayahID)
            return
        }
        let run = ayahRun(from: anchor, through: held)
        guard !run.isEmpty else {
            toggleSelection(surahID: surahID, ayahID: ayahID)
            return
        }
        selectedAyahs.formUnion(run)
        selectedAyahs.insert(held)
        selectionAnchor = held
    }

    /// The marked ayah and the picked ones under the count on screen now: kept by number alone, a riwayah
    /// switch put them on other words (2:255 marked, Warsh chosen, and the mark sat on a later verse)
    /// (2026-12-26). `riwayah` is the one before.
    private func carryMarks(from riwayah: String) {
        let from = Settings.numberingTag(for: riwayah), to = settings.numberingTag
        func carried(_ ref: HighlightedAyahRef) -> HighlightedAyahRef {
            HighlightedAyahRef(surahID: ref.surahID,
                               ayahID: QiraahComparison.number(ref.ayahID, surahID: ref.surahID, from: from, to: to))
        }
        if let mark = highlightedAyah { highlightedAyah = carried(mark) }
        if !selectedAyahs.isEmpty { selectedAyahs = Set(selectedAyahs.map(carried)) }
        if let anchor = selectionAnchor { selectionAnchor = carried(anchor) }
        // The page's place, which Read as List lands on, and the one a search was begun from.
        if let anchor = pageAnchor {
            let moved = carried(HighlightedAyahRef(surahID: anchor.surahID, ayahID: anchor.ayahID))
            pageAnchor = (moved.surahID, moved.ayahID)
        }
        if let place = placeBeforeSearch {
            placeBeforeSearch = QiraahComparison.number(place, surahID: surah.id, from: from, to: to)
        }
    }

    /// The ayahs between two refs in reading order, both ends included, whichever comes first. The
    /// list under a search runs over what the search lists (its results and AI matches, by ayah
    /// number), never the ayahs hidden between them: Select All's rule. The page reader can hold on
    /// another page or in another surah, so the run crosses surahs, each filtered to the ayahs the
    /// displayed qiraah has.
    private func ayahRun(from a: HighlightedAyahRef, through b: HighlightedAyahRef) -> [HighlightedAyahRef] {
        let ascending = (a.surahID, a.ayahID) <= (b.surahID, b.ayahID)
        let low = ascending ? a : b
        let high = ascending ? b : a

        if let listed = listedSearchResultRefs {
            return listed.filter {
                let place = ($0.surahID, $0.ayahID)
                return place >= (low.surahID, low.ayahID) && place <= (high.surahID, high.ayahID)
            }
        }

        let qiraah = settings.displayQiraahForArabic
        var run: [HighlightedAyahRef] = []
        for surahID in low.surahID...high.surahID {
            let ayahIDs: [Int]
            if surahID == surah.id {
                ayahIDs = listAyahs.ayahs.map(\.id)
            } else if let other = quranData.surah(surahID) {
                ayahIDs = other.ayahs.filter { $0.existsInQiraah(qiraah, surahID: surahID) }.map(\.id)
            } else {
                continue
            }
            for id in ayahIDs {
                if surahID == low.surahID, id < low.ayahID { continue }
                if surahID == high.surahID, id > high.ayahID { continue }
                run.append(HighlightedAyahRef(surahID: surahID, ayahID: id))
            }
        }
        return run
    }

    /// A row's hold in select mode, as a function for the `AyahRow` init's type-checking budget
    /// (see `ayahRowGroup`).
    private func extendSelectionHandler(_ ayahID: Int) -> () -> Void {
        let surahID = surah.id
        return {
            extendSelection(surahID: surahID, ayahID: ayahID)
        }
    }

    /// The list's search results while a query narrows it, else nil (the whole surah is listed). The
    /// page reader has a find of its own and never filters by it.
    private var listedSearchResultRefs: [HighlightedAyahRef]? {
        settings.quranPageMode ? nil : listedSearchResults.refs
    }

    /// The page reader's on-screen ayahs in page mode, nil in the list (or before the first report,
    /// when the surah stands in as before).
    private var pageSelectAllTargets: [HighlightedAyahRef]? {
        guard settings.quranPageMode, !pageOnScreen.refs.isEmpty else { return nil }
        return pageOnScreen.refs
    }

    /// The ayahs "Select All" acts on: every ayah of the surah currently ON SCREEN (which in page mode is
    /// wherever the reader has paged to), filtered to the ones the displayed qiraah actually has. While
    /// a search narrows the list it is the RESULTS, the rows on screen: it used to check the whole
    /// surah behind them, so Select All over five hits read "286 Selected" and Copy took all 286
    /// (2026-11-19).
    ///
    /// Page mode: the PAGE on screen (both pages of a spread), whatever surahs it holds (Abu,
    /// 2026-11-29: "Select all in page mode should only select the whole page"). It took the whole
    /// surah, "286 Selected" from one page of al-Baqarah.
    private var selectAllTargets: [HighlightedAyahRef] {
        if let page = pageSelectAllTargets { return page }
        if let listed = listedSearchResultRefs { return listed }
        let target = displayedSurah
        let ayahs = target.id == surah.id
            ? listAyahs.ayahs
            : target.ayahs.filter { $0.existsInQiraah(settings.displayQiraahForArabic, surahID: target.id) }
        return ayahs.map { HighlightedAyahRef(surahID: target.id, ayahID: $0.id) }
    }

    /// How many ayahs "Select All" would cover, counted without building the list of them: the bar
    /// renders on every selection change and only needs the number (see `selectionActionBar`).
    private var selectAllTargetCount: Int {
        if let page = pageSelectAllTargets { return page.count }
        if let listed = listedSearchResultRefs { return listed.count }
        let target = displayedSurah
        if target.id == surah.id { return listAyahs.ayahs.count }
        let qiraah = settings.displayQiraahForArabic
        return target.ayahs.reduce(into: 0) { total, ayah in
            if ayah.existsInQiraah(qiraah, surahID: target.id) { total += 1 }
        }
    }

    /// How many of the selection sit in the surah on screen: the counterpart of `selectAllTargetCount`,
    /// so "is everything here selected" is two integers rather than a scan of a freshly built array.
    /// A selection that crossed a page boundary into another surah is deliberately not counted.
    private var selectedInDisplayedSurah: Int {
        // The page: how many of ITS ayahs are checked.
        if let page = pageSelectAllTargets {
            return page.reduce(into: 0) { total, ref in
                if selectedAyahs.contains(ref) { total += 1 }
            }
        }
        // Search results: how many of the RESULTS are checked, not how many of the surah.
        if let listed = listedSearchResultRefs {
            return listed.reduce(into: 0) { total, ref in
                if selectedAyahs.contains(ref) { total += 1 }
            }
        }
        let targetID = displayedSurah.id
        return selectedAyahs.reduce(into: 0) { total, ref in
            if ref.surahID == targetID { total += 1 }
        }
    }

    private var allSelectedBookmarked: Bool {
        !selectedAyahs.isEmpty && selectedAyahs.allSatisfy { settings.isBookmarked(surah: $0.surahID, ayah: $0.ayahID) }
    }

    /// The bulk actions, one glass row of symbols like the Hadith reader's selection bar and the
    /// system's edit-mode toolbars: Copy, Share, Bookmark, Highlight, Note, Settings. The count, Select
    /// All and Done moved up to the navigation bar (`applySurahToolbar`), where Mail and Photos keep
    /// theirs - the old bar stacked all three over labelled actions in one slab and read as clutter
    /// (Abu, 2026-11-08: "the tool bar at the bottom looks hideous").
    ///
    /// `inControlsRow`: the page reader's bar, drawn OVER its controls row at that row's own size
    /// (`pageReaderControls`), so it brings no height and no air of its own: the slots fill whatever
    /// height the row has. The list reader's bar stands in the search row's place at its own size.
    private func selectionActionBar(inControlsRow: Bool = false, besideFind: Bool = false) -> some View {
        HStack(spacing: 0) {
            // What Share would make, without its sheet: one card or the text, by the share sheet's
            // remembered choice (`ShareAyahSheet.copyAyahsToPasteboard`), as Copy Ayah does for one.
            bulkActionButton(String(localized: "Copy"), systemImage: "doc.on.doc", fillsRow: inControlsRow) {
                ShareAyahSheet.copyAyahsToPasteboard(refs: Array(selectedAyahs), settings: settings, quranData: quranData)
            }
            // The share editor with every selected ayah on one card (was the system sheet with the
            // plain text; Abu, 2026-11-08: "support sharing multiple ayahs in one screen").
            bulkActionButton(String(localized: "Share"), systemImage: "square.and.arrow.up", fillsRow: inControlsRow) {
                showBulkShareSheet = true
            }
            bulkActionButton(allSelectedBookmarked ? String(localized: "Unbookmark") : String(localized: "Bookmark"),
                             systemImage: allSelectedBookmarked ? "bookmark.fill" : "bookmark", fillsRow: inControlsRow) {
                bulkToggleBookmarks()
            }
            // On the button, not the screen: iOS 26 draws the dialog as a popover out of whatever
            // it is attached to, and from the reader's root it opened at the top of the screen, the
            // far end from the button that asked (2026-11-19).
            .confirmationDialog(
                bulkUnbookmarkWords.title, isPresented: $confirmBulkUnbookmark, titleVisibility: .visible
            ) {
                Button(bulkUnbookmarkWords.confirm, role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        for ref in selectedAyahs where settings.isBookmarked(surah: ref.surahID, ayah: ref.ayahID) {
                            settings.toggleBookmark(surah: ref.surahID, ayah: ref.ayahID)
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(bulkUnbookmarkWords.message)
            }
            bulkHighlightMenu(fillsRow: inControlsRow)
            bulkActionButton(String(localized: "Note"), systemImage: "note.text", fillsRow: inControlsRow) {
                bulkNoteDraft = ""
                showBulkNoteSheet = true
            }
            // Was a "Beginner" toggle: now the whole "Apply Settings" menu (beginner spacing, tajweed,
            // tashkeel, dots, Highlight Allah, word by word) applied to every selected ayah at once,
            // with a reset when any of them differs from the app settings.
            Menu {
                // The inline study layout only draws in the list reader; the composed page has no
                // room for glosses, so page mode's bulk menu leaves "Word by Word" out.
                ayahDisplayMenuItems(refs: selectedAyahs, settings: settings,
                                     offersWordByWord: !settings.quranPageMode)
            } label: {
                bulkActionLabel(String(localized: "Settings"), systemImage: "slider.horizontal.3",
                                tint: displayOverrides.hasOverride(selectedAyahs) ? settings.accentColor.accent1 : nil,
                                fillsRow: inControlsRow)
            }
            .buttonStyle(.plain)
        }
        .disabled(selectedAyahs.isEmpty)
        .opacity(selectedAyahs.isEmpty ? 0.45 : 1)
        .padding(.horizontal, 8)
        .padding(.vertical, inControlsRow ? 0 : 4)
        .frame(maxHeight: inControlsRow ? .infinity : nil)
        .conditionalGlassEffect()
        .padding(.leading, 24)
        .padding(.trailing, besideFind ? 0 : 24)
        .padding(.bottom, inControlsRow ? 0 : 8)
    }

    /// Select mode's navigation bar, in place of the title pill, the gear and the back button: the
    /// count as the title, Select All leading, Done trailing (the system's edit-mode arrangement).
    private var selectionTitle: some View {
        Text("\(selectedAyahs.count) Selected")
            .font(.headline)
            .monospacedDigit()
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }

    /// "Select All" covers the surah on screen, or the list's search results while a query narrows
    /// it (`selectAllTargets`); anything picked OUTSIDE that (a page-mode selection that crossed a
    /// surah boundary) is kept, so the toggle never silently discards it.
    ///
    /// Only the COUNT is computed while rendering: building the target list here allocated an array
    /// of every ayah in the surah (286 in al-Baqarah, each filtered through `existsInQiraah`) and
    /// then walked it again with `allSatisfy` - on every single tap, because this re-renders
    /// whenever the selection changes. That was the "selecting and unselecting is slow" report (Abu,
    /// 2026-09-16), and it scaled with the surah's length. The list itself is built only when the
    /// button is actually pressed.
    private var selectAllButton: some View {
        let selectableCount = selectAllTargetCount
        let allSelected = selectableCount > 0 && selectedInDisplayedSurah >= selectableCount

        return Button {
            settings.hapticFeedback()
            let allTargets = selectAllTargets
            withAnimation(.easeInOut) {
                if allSelected {
                    selectedAyahs.subtract(allTargets)
                } else {
                    selectedAyahs.formUnion(allTargets)
                }
            }
        } label: {
            Text(allSelected ? "Deselect All" : "Select All")
                .lineLimit(1)
        }
        .tint(settings.accentColor.color)
    }

    private var selectionDoneButton: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                isSelectingAyahs = false
                selectedAyahs = []
            }
        } label: {
            // The check, not the word (Abu, 2026-11-29: "DONT SAY DONE ... have check and x mark"):
            // the sheet toolbar's confirming glyph, in its weight.
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
        }
        .tint(settings.accentColor.color)
        .accessibilityLabel("Done")
    }

    /// The one selected color when every selected ayah wears the same one - the bar can then show which
    /// color the selection is in. A mixed selection has no single answer, so it shows none.
    private var uniformSelectionHighlight: AyahHighlightColor? {
        guard let first = selectedAyahs.first,
              let color = settings.bookmarkHighlight(surah: first.surahID, ayah: first.ayahID) else { return nil }
        let uniform = selectedAyahs.allSatisfy {
            settings.bookmarkHighlight(surah: $0.surahID, ayah: $0.ayahID) == color
        }
        return uniform ? color : nil
    }

    /// Highlighting in bulk: one color applied to the whole selection (bookmarking whatever wasn't saved,
    /// same as the per-ayah rule). Deliberately NOT a toggle - with a mixed selection there is no sensible
    /// "off", so clearing is its own row and only appears when something in the selection is highlighted.
    private func bulkHighlightMenu(fillsRow: Bool) -> some View {
        let selected = uniformSelectionHighlight
        let anyHighlighted = selectedAyahs.contains { settings.isAyahHighlighted(surah: $0.surahID, ayah: $0.ayahID) }

        return Menu {
            highlightPaletteMenuItems(
                current: selected,
                offersRemove: anyHighlighted,
                settings: settings,
                toggle: { color in
                    for ref in selectedAyahs {
                        settings.setBookmarkHighlight(surah: ref.surahID, ayah: ref.ayahID, color: color)
                    }
                },
                remove: {
                    for ref in selectedAyahs {
                        settings.setBookmarkHighlight(surah: ref.surahID, ayah: ref.ayahID, color: nil)
                    }
                }
            )
        } label: {
            bulkActionLabel(String(localized: "Highlight"), systemImage: "highlighter", tint: selected?.color,
                            fillsRow: fillsRow)
        }
        .buttonStyle(.plain)
    }

    private func bulkActionButton(_ title: String, systemImage: String, fillsRow: Bool = false,
                                  action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            bulkActionLabel(title, systemImage: systemImage, fillsRow: fillsRow)
        }
        .buttonStyle(.plain)
    }

    /// Shared by the bar's buttons and its two menus, so a menu slot is the same size and weight as a
    /// button slot instead of quietly rendering as a differently-metricked label. A bare symbol, as
    /// the Hadith reader's bar and the system's toolbars draw theirs; the title is what VoiceOver
    /// reads. `fillsRow`: the slot is as tall as the row it is drawn over (see `selectionActionBar`),
    /// where the bar otherwise gives each slot 36 pt of its own.
    private func bulkActionLabel(_ title: String, systemImage: String, tint: Color? = nil,
                                 fillsRow: Bool = false) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundColor(tint ?? settings.accentColor.color)
            .frame(maxWidth: .infinity, minHeight: fillsRow ? nil : 36, maxHeight: fillsRow ? .infinity : nil)
            // The whole equal-width slot is tappable, not just the glyph's own ink.
            .contentShape(Rectangle())
            .accessibilityLabel(title)
    }

    /// Whether removing the selected bookmarks would delete a note with one of them.
    private var bulkUnbookmarkLosesNotes: Bool {
        selectedAyahs.contains { settings.bookmarkHasNote(surah: $0.surahID, ayah: $0.ayahID) }
    }

    /// The unbookmark dialog's words. ONE selected ayah gets the single ayah's own dialog, word for
    /// word (`Settings.toggleBookmarkOrConfirm`): it names the ayah. It used to ask "Remove bookmark?"
    /// and then answer in the plural ("The selected ayahs ...", "Remove Bookmarks").
    private var bulkUnbookmarkWords: (title: String, message: String, confirm: String) {
        let losesNotes = bulkUnbookmarkLosesNotes
        if selectedAyahs.count == 1, let only = selectedAyahs.first {
            let name = quranData.surah(only.surahID)?.displayName ?? String(localized: "Surah \(only.surahID)")
            return (
                losesNotes ? String(localized: "Remove bookmark and delete note?") : String(localized: "Remove bookmark?"),
                losesNotes
                    ? String(localized: "\(name) \(only.surahID):\(only.ayahID) will be removed from your bookmarks, and its note will be deleted.")
                    : String(localized: "\(name) \(only.surahID):\(only.ayahID) will be removed from your bookmarks."),
                String(localized: "Remove Bookmark")
            )
        }
        return (
            String(localized: "Remove \(selectedAyahs.count) bookmarks?"),
            losesNotes
                ? String(localized: "Some of the selected ayahs have notes attached to their bookmarks; removing the bookmarks deletes those notes.")
                : String(localized: "The selected ayahs will be removed from your bookmarks."),
            losesNotes ? String(localized: "Remove (notes will be deleted)") : String(localized: "Remove Bookmarks")
        )
    }

    /// Bookmark semantics for a mixed selection: anything unbookmarked -> bookmark everything; all already
    /// bookmarked -> remove them, always behind a confirmation (every removal asks first; the dialog
    /// names the notes when any would go with their bookmarks).
    private func bulkToggleBookmarks() {
        if allSelectedBookmarked {
            confirmBulkUnbookmark = true
        } else {
            withAnimation(.easeInOut) {
                for ref in selectedAyahs { settings.ensureBookmarkExists(surah: ref.surahID, ayah: ref.ayahID) }
            }
        }
    }

    /// The page reader's bottom bar: whole-Quran search always dead center, the tajweed legend and riwayah
    /// picker flanking it when they apply. English page text renders neither tajweed nor qiraat, so those
    /// two hide - the ZStack keeps the search centered whatever survives around it.
    /// The riwayah whose facsimile the PDF reader shows - the same one the Arabic text follows.
    private var pdfRiwayahTag: String {
        settings.displayQiraahForArabic ?? Settings.Riwayah.hafsTag
    }

    /// The controls that sit under the pages - shared verbatim by the text reader and the PDF facsimile, so
    /// search and the riwayah picker land in the same place in both.
    /// The page reader's controls, by the part it asks for (`PageReaderControlsPart`): the mini player,
    /// the search button, or the qiraah in the place bar. The READER decides when each is on screen and fades them itself: it
    /// mounts the player only while it has made room for it (`SurahPageReader.playerRoom`) and swaps in
    /// the selection bar only once it has made room for that (`selectRoom`), each in one step so the page
    /// never rides an animated inset. So nothing here reads the live player or `isSelectingAyahs`, and
    /// nothing here animates: an `.animation(value:)` or an insertion transition on this view would
    /// sweep the band under the page again (until 2026-10-11 the player was inserted here with one, and
    /// its band was never learned, so every start of playback shrank the page for a beat).
    @ViewBuilder
    private func pageReaderControls(_ part: PageReaderControlsPart) -> some View {
        switch part {
        case .nowPlaying(let singleRow, let expanded):
            // Now Playing rides on TOP of the bar stack (same as the list reader and the Quran tab).
            // Tapping it jumps to what's playing - here that means the PAGE holding the recited ayah
            // (or the playing surah's first page). Across a wide reader it is one row. `expanded` is
            // the size the reader has room for; the card follows it instead of the setting directly.
            NowPlayingView(quranView: false, singleRow: singleRow, expanded: expanded,
                           onOpenPlayback: { _ in goToNowPlaying() })
                .padding(.horizontal, 24)
                // The same breathing room the list reader gives its bar. The row below brings its own
                // top padding, which is what separates the two.
                .padding(.top, SafeAreaInsetVStackSpacing.standard)
                .background(Color.white.opacity(0.00001))
        case .search:
            readerSearchButton
        case .qiraah:
            qiraahPart
        case .selection(let besideFind):
            selectionActionBar(inControlsRow: true, besideFind: besideFind)
        }
    }

    /// Which of the page bar's flanking controls apply to the page on screen: the tajweed/theme
    /// legend, and the riwayah picker.
    private var pageBarFlanks: (legend: Bool, comparison: Bool, tajweedApplies: Bool, themesApply: Bool, tajweedPossible: Bool) {
        let language = settings.resolvedMushafPageLanguage
        let arabicPage = !language.isEnglish
        let tajweedCanRenderNow = arabicPage
            && !language.isPDF
            && settings.showTajweedColors
            && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
        // On the facsimile the legend ALWAYS shows (user rule): the print's own colour code is on screen
        // and can't be turned off, and the legend sheet explains exactly that - the riwayah's print
        // legend when one is bundled, the Hafs tajweed legend otherwise.
        let tajweedLegendApplies = tajweedCanRenderNow || (arabicPage && language.isPDF)
        // Theme washes are a second thing on the page that needs explaining, so either one keeps the
        // Legend button up (the sheet's picker switches between the two, and each side carries its own
        // switch, so whichever is off can be turned on from there). The facsimile is an image of the
        // print: nothing washes it.
        let themesApply = !language.isPDF && !themeHighlights.isEmpty
        // Whether this page could carry tajweed if it were turned on: where the sheet opens when
        // nothing is colored.
        let tajweedPossible = arabicPage && (language.isPDF
            || settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
        let comparisonVisible = arabicPage && showsQiraahInBar
        return (true, comparisonVisible, tajweedLegendApplies, themesApply, tajweedPossible)
    }

    private var isSearchingList: Bool { !searchLeaves && (isAyahSearchFocused || !searchText.isEmpty) }

    /// The ayah the list stands on: the one it was opened at until it is scrolled, since the row before that
    /// still shows under the bar, then the topmost.
    private func listPlace(anchorID: Int?, rows: (ayahs: [Ayah], ayahByID: [Int: Ayah]), scrolled: Double? = nil) -> ReaderPlace? {
        let id = visibility.placeAyahID(top: anchorID)
        guard let ayah = id.flatMap({ rows.ayahByID[$0] }) ?? rows.ayahs.first else { return nil }
        var place = MushafPagination.place(of: ayah, in: surah, quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
        place?.surahFraction = scrolled
        return place
    }

    /// The qiraah is on the bar, and changes from it, whenever the riwayat are shown at all, Hafs included
    /// (Abu, 2026-12-28: "regardless of when I'm in another qiraah or not if show qiraah is on allow me to
    /// change qiraah"). Another riwayah keeps it whatever the switch says: it is the way back.
    private var showsQiraahInBar: Bool { settings.showQiraahDetails || !settings.isHafsDisplay }

    private var qiraahPart: some View {
        ArabicTextRiwayahPicker(selection: $quranDisplay.displayQiraah, omitsDefaultSuffix: true, aboutCard: true, inPlaceBar: true)
    }

    /// The list's search field has the row: only once its button asked for it.
    private var showsListSearch: Bool { listSearchOpen || isSearchingList }

    /// The page reader's place, in the list.
    private func listPlaceBar(_ place: ReaderPlace) -> some View {
        let open = listJump
        return ReaderPlaceBar(place: place, showsQiraah: showsQiraahInBar, open: open,
                              spokenPage: String(localized: "Page \(place.page)")) { target in
            withAnimation(open == target ? .easeOut(duration: 0.16) : .cardOpens) { listJump = open == target ? nil : target }
        } onHold: {
            showSurahPickerSheet = true
        } qiraah: {
            qiraahPart
        }
    }

    /// How far down the surah the list is, as a 3 pt bar under the title: gone with the banner on 2026-12-26 and
    /// missed at once (Abu, 2026-12-29: "Yooo what happened to progressview showing how far I was"). Over the list's
    /// own top margin, so no row moves for it. Only while no numbers run down the right edge. A search shows ayahs from all over the surah, so there it steps aside.
    @ViewBuilder
    private var listProgressBar: some View {
        if searchText.isEmpty {
            let first = listAyahs.ayahs.first?.id, last = listAyahs.ayahs.last?.id
            ReaderPinnedHeader(visibility: visibility) { anchorID, lastAyahVisible, footerVisible, scrollFraction in
                if let first, let last, last > first {
                    // The real scroll position from iOS 18 on. Before it, the ayah at the top, which is full only at
                    // the surah's own end: the button to the next one, or its last ayah where there is no next.
                    let ended = footerVisible || (surah.id == 114 && lastAyahVisible)
                    let byAyah = ended ? 1 : min(CGFloat((anchorID ?? first) - first) / CGFloat(last - first), 0.97)
                    TrackedBar(fraction: scrollFraction.map { CGFloat($0) } ?? byAyah, height: 3, color: settings.accentColor.color)
                        .accessibilityHidden(true)
                }
            }
            .transition(.opacity)
        }
    }

    /// It observes the scroll model itself, through `ReaderPinnedHeader`: a scroll tick re-renders it alone and
    /// never the reader body around it.
    private var listPlacePill: some View {
        let rows = listAyahs
        return ReaderPinnedHeader(visibility: visibility) { anchorID, _, _, scrollFraction in
            if let place = listPlace(anchorID: anchorID, rows: rows, scrolled: scrollFraction) {
                listPlaceBar(place)
            }
        }
    }

    /// The page and juz card over the list, above the row that opened it, and a tap anywhere else to close it.
    @ViewBuilder
    private var listJumpOverlay: some View {
        if let target = listJump {
            let close = { withAnimation(.easeOut(duration: 0.16)) { listJump = nil } }
            ZStack(alignment: .bottom) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
                ReaderListJump(target: target,
                               place: listPlace(anchorID: visibility.firstVisibleAyahID, rows: listAyahs),
                               change: { chosen in withAnimation(.cardOpens) { listJump = chosen } },
                               close: close) { page in
                    close()
                    jumpList(to: MushafPagination.firstAyah(onPage: page, quran: quranData.quran, qiraah: settings.displayQiraahForArabic))
                } goToJuz: { juz in
                    close()
                    jumpList(to: MushafPagination.firstAyah(ofJuz: juz, quran: quranData.quran, qiraah: settings.displayQiraahForArabic))
                }
                .frame(maxWidth: Self.widestBar - 48)
                .padding(.horizontal, 24)
            }
            // The row and its ground, and a gap.
            .padding(.bottom, 50 + BottomBarCushion.standard + 8)
            .transition(ReaderJumpCard.arrival)
        }
    }

    private func jumpList(to landing: (surah: Surah, ayahID: Int)?) {
        guard let landing else { return }
        goTo(surah: landing.surah, ayah: landing.ayahID)
    }

    /// The search button: the list's field over the keyboard, or the page's find bar.
    private func openReaderSearch() {
        settings.hapticFeedback()
        if settings.quranPageMode {
            withAnimation(.easeInOut) { pageSearchActive = true }
        } else {
            withAnimation(.easeInOut) {
                listJump = nil
                listSearchOpen = true
            }
            listSearchFocus += 1
        }
    }

    /// The bottom row on an iPad or a Mac: as long as the screen, its parts would stand too far
    /// apart to read as one.
    static let widestBar: CGFloat = 540

    /// The Legend of whichever reader is up, and whether the bar has one.
    private var barLegend: (applies: Bool, tajweed: Bool, themes: Bool, possible: Bool) {
        if settings.quranPageMode {
            let flanks = pageBarFlanks
            return (flanks.legend, flanks.tajweedApplies, flanks.themesApply, flanks.tajweedPossible)
        }
        let possible = settings.showArabicText && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
        let tajweed = settings.showTajweedColors && possible
        return (true, tajweed, !themeHighlights.isEmpty, possible)
    }

    private var legendButton: some View {
        let legend = barLegend
        return ReaderLegendMenu(tajweedApplies: legend.tajweed, themesApply: legend.themes,
                                tajweedPossible: legend.possible, surahID: displayedSurah.id, onOpenAyah: openFromLegend)
    }

    /// The reader's search, at the start of the bottom row across from play, under the thumb (Abu, 2026-12-24:
    /// "Could we find a way to put the search button at the bottom like qiraah"). The Legend, which is opened
    /// far less, took its place in the bar at the top.
    private var readerSearchButton: some View {
        Button(action: openReaderSearch) {
            ReaderBarCell {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .semibold))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(settings.quranPageMode ? "Search this page" : "Search this surah")
        .accessibilityIdentifier("readerSearch")
    }

    /// The search's ✕. The bar and the keyboard leave at once and the matches fade with them; the text goes after,
    /// and the surah comes back already on the reader's place. Emptying the text first made the ✕ wait for the whole
    /// surah to be built, showed it at its top, and only then closed (Abu, 2026-12-29: "weird glitch and delay").
    private func closeListSearch() {
        guard !searchText.isEmpty else {
            endEditing()
            withAnimation(.easeInOut) { listSearchOpen = false }
            return
        }
        withAnimation(.easeInOut(duration: 0.3)) {
            searchLeaves = true
            listSearchOpen = false
        }
        endEditing()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
            guard searchLeaves else { return }
            searchText = ""
            // The list stands on its place a moment after its rows are back (`scrollToAyah`).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                withAnimation(.easeOut(duration: 0.2)) { searchLeaves = false }
            }
        }
    }

    private func playbackAndSearchControls(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
            // The page find's card, over the field while a search is in hand: how far it reaches, with how many
            // matches each holds, and the filters. A phone held sideways has them in one chip in the field's row.
            if isSearchingList, verticalSizeClass != .compact {
                VStack(spacing: 5) {
                    ForEach(ReaderReference.places(in: searchText, reading: surah, qiraah: settings.displayQiraahForArabic,
                                                   quranData: quranData)) { place in
                        ReaderFindLink(title: place.title, systemImage: "arrow.turn.down.right") {
                            goTo(surah: place.surah, ayah: place.ayahID)
                        }
                    }
                    ReaderFindCard(filters: $searchFilters, text: searchText, roots: knownSearchRoots,
                                   scopes: findScopes, scope: findScope, counts: findCounts,
                                   openFilters: { showSearchFilterSheet = true }, choose: chooseFindScope)
                }
                .padding(.horizontal, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // The compact SwiftUI bar has no internal insets, so the old negative-padding compensation
            // is gone - an ordinary 8pt gap separates the field from the play button.
            HStack(spacing: 8) {
                // A field the search button opened has the row to itself until its ✕ closes it.
                if !showsListSearch {
                    readerSearchButton
                        .transition(.move(edge: .leading).combined(with: .opacity))

                    listPlacePill
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
                } else {
                    SearchBar(
                        text: typedSearch,
                        focusRequestID: listSearchFocus,
                        placeholder: findScope.placeholder,
                        keepsCancel: true,
                        accessory: isSearchingList && (verticalSizeClass == .compact || !searchText.isEmpty) ? AnyView(
                            HStack(spacing: 8) {
                                if verticalSizeClass == .compact {
                                    ReaderFindMenu(filters: $searchFilters, text: searchText, scopes: findScopes, scope: findScope,
                                                   counts: { findCounts }, openFilters: { showSearchFilterSheet = true },
                                                   choose: chooseFindScope)
                                }
                                matchStepper(proxy: proxy)
                            }
                        ) : nil,
                        clearsOnCancel: false,
                        onCancel: closeListSearch,
                        onFocusChanged: { focused in
                            withAnimation {
                                isAyahSearchFocused = focused
                                if focused {
                                    listJump = nil
                                } else if searchText.isEmpty {
                                    listSearchOpen = false
                                    findScope = .surah
                                }
                            }
                        }
                    )
                    .transition(.opacity)
                }

                // While the search field is focused, the play menu slides away so the field takes the whole
                // width - you're searching, not reaching for playback.
                if !showsListSearch {
                    playButton(proxy: proxy)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 24)
        }
        .padding(.bottom, BottomBarCushion.standard)
        .background(Color.white.opacity(0.00001))
        .sheet(isPresented: $showSearchFilterSheet) {
            QuranSearchFilterSheet(filters: $searchFilters, surahs: [], inReader: true)
                .smallMediumSheetPresentation(startLarge: false)
        }
        .animation(.easeInOut, value: nowPlaying.isPlaying)
        // Also animate the swap INTO the loading spinner: tapping play flips isLoading before isPlaying, so
        // without this the play icon jumped to the spinner with no transition.
        .animation(.easeInOut, value: nowPlaying.isLoading)
    }
    #endif

    @ViewBuilder
    private func nowPlayingInset(proxy: ScrollViewProxy) -> some View {
        // Tapping the bar goes to what's playing. This used to be a tap gesture that could only scroll
        // within the surah already on screen (and did nothing at all while a whole surah played, which has
        // no per-ayah position); `goToNowPlaying` is the shared route - it swaps the surah when the
        // recitation is somewhere else, and lands on the ayah in list mode / on its page in page mode.
        NowPlayingView(quranView: false, onOpenPlayback: { _ in goToNowPlaying() })
    }

    #if os(iOS)
    @ViewBuilder
    private func playButton(proxy: ScrollViewProxy) -> some View {
        let playerIdle = !nowPlaying.isLoading && !nowPlaying.isPlaying && !nowPlaying.isPaused

        if playerIdle {
            // A tap opens the menu AT ONCE and a hold is the one shortcut. No double tap since 2026-11-01
            // (Abu: "lag for when I touch play menu surah"): a double-tap shortcut made every plain tap
            // wait out UIKit's double-tap interval before the menu opened (`ShortcutMenu`). Play Surah is
            // the menu's bottom row, nearest the thumb.
            ShortcutMenu(
                hold: MenuShortcut(settings.isHafsDisplay ? String(localized: "Play Custom Range") : String(localized: "Choose Reciter")) {
                    settings.hapticFeedback()
                    if settings.isHafsDisplay { showCustomRangeSheet = true }
                    else { showReciterPickerSheet = true }
                }
            ) {
                // The one surah play menu (`SurahPlaybackMenuItems`), shared with the page reader and
                // the About this Surah sheet so the rows can never drift apart.
                SurahPlaybackMenuItems(
                    surah: surah,
                    onChooseReciter: { showReciterPickerSheet = true },
                    onPlayCustomRange: { showCustomRangeSheet = true }
                )
            } label: {
                playbackMenuControlLabel {
                    playIcon()
                }
            }
            // Without this, a menu popping UPWARD from this bottom-anchored button renders reversed,
            // dumping Choose Reciter (declared first, wanted on top) to the bottom.
            .fixedMenuOrder()
        } else {
            Button {
                settings.hapticFeedback()
                // A tap while loading OR playing fully stops playback. Previously a loading tap only paused
                // the in-flight load, which could resume once the item became ready (so it "did nothing").
                quranPlayer.stop()
            } label: {
                playbackMenuControlLabel {
                    playIcon()
                }
            }
            // A bare picture: VoiceOver read the symbol's name (2026-12-26), as it did on the Quran tab.
            .accessibilityLabel(Text("Stop Playing"))
        }
    }

    private func playbackMenuControlLabel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(width: 26, height: 26)
            .frame(width: 50, height: 50)
            .contentShape(Rectangle())
            .conditionalGlassEffect()
    }

    @ViewBuilder
    private func playIcon() -> some View {
        if nowPlaying.isLoading {
            RotatingGearView().transition(.opacity)
        } else if nowPlaying.isPlaying || nowPlaying.isPaused {
            Image(systemName: "xmark.circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundColor(settings.accentColor.color)
                .transition(.opacity)
        } else {
            Image(systemName: "play.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundColor(settings.accentColor.color)
                .transition(.opacity)
        }
    }

    private var readingLayout: ReadingLayout { .current(settings) }
    private var readingLayouts: [ReadingLayout] { ReadingLayout.offered(settings) }

    private func setReadingLayout(_ layout: ReadingLayout) {
        guard layout != readingLayout else { return }
        switch layout {
        case .list:
            toggleReadingMode()
        case .pages, .printed:
            // Switching a beta riwayah TO text is the consent moment: the print is exact, the
            // selectable text is the beta thing, so it is confirmed here.
            let isPrinted = settings.resolvedMushafPageLanguage.isPDF
            if layout == .pages, isPrinted, settings.displayBetaTextConsentNeeded {
                confirmBetaTextSwitch = true
                return
            }
            withAnimation(.easeInOut) { layout.setPageText(settings) }
            if !settings.quranPageMode { toggleReadingMode() }
        }
    }

    /// List, Pages and Printed PDF in one row at the top of the menu, each with what goes with it under it.
    private var readingLayoutRow: some View {
        MenuChoiceRows(String(localized: "Layout"), showsTitle: false,
                       choices: readingLayouts.map(\.choice), selection: readingLayout, choose: setReadingLayout)
    }

    /// What a page can be set in, the ones people read most first. A translation in another language joins them
    /// once its text is on the phone.
    private var pageLanguages: [MushafPageLanguage] {
        [MushafPageLanguage.arabic, .saheeh, .clearQuran, .transliteration, .translation].filter {
            ($0 != .translation || settings.otherTranslation != nil)
                && ($0 != .arabic || !settings.displayBetaTextConsentNeeded)
        }
    }

    /// What belongs to the layout on screen: the list's text sizes and Compact, a page's language, the
    /// print's lighting and edition.
    @ViewBuilder
    private var readingLayoutOptions: some View {
        switch readingLayout {
        case .list:
            // A page is set to fit the screen, so the sizes are the list's alone. A script that is off has
            // no buttons (the English Text page's own rule for its size: `englishSizeApplies`).
            MenuTextSizeRow(
                arabic: settings.showArabicText
                    ? .init($quranDisplay.fontArabicSize, in: 15...75, step: 2) : nil,
                english: settings.isHafsDisplay && (quranDisplay.showsAnyEnglish || !quranDisplay.quranTranslationID.isEmpty)
                    ? .init($quranDisplay.englishFontSize, in: Settings.quranEnglishSizeRange, step: 1) : nil
            )

            if settings.isHafsDisplay {
                ReaderListLinesRows { textSettingsPage = .otherLanguages }
            }
            // One row, so the background under it stays on the screen of a phone.
            let columns = 1 + (settings.isHafsDisplay ? 1 : 0) + (settings.showArabicText ? 1 : 0)
            MenuRow {
                if settings.isHafsDisplay {
                    MenuRowButton(String(localized: "Customize", comment: "Opens the settings of the translations and the transliteration, from the reader's options"),
                                  systemImage: "slider.horizontal.3", columns: columns) { textSettingsPage = .englishText }
                }
                if settings.showArabicText { ReaderArabicFontMenu(columns: columns) { textSettingsPage = .arabicText } }
                // The list's Compact switch, the search's own (`compactRows`): a page has no rows to shrink.
                MenuRowToggle(String(localized: "Compact"), systemImage: "rectangle.compress.vertical", isOn: compactRows, columns: columns) {
                    CompactSwitch.set($compactRows, to: !compactRows)
                }
            }
        case .pages:
            // What the page's BODY text is. Arabic is the mushaf itself; the others replace the page wholesale
            // (same page boundaries, same fit-to-page). Headings follow the page's language. Buttons, not a
            // submenu (Abu, 2026-12-22: "for pages maybe make the language not be a menu").
            let languages = pageLanguages
            let others = MenuMoreChoices(title: String(localized: "Other Languages…"), systemImage: "globe") {
                textSettingsPage = .otherLanguages
            }
            // With a translation of the reader's own in the rows, the door has a line to itself: beside it,
            // three to a row, "Transliteration" broke in two.
            let doorHasALine = languages.contains(.translation)
            MenuChoiceRows(
                String(localized: "Language"),
                choices: languages.map { MenuChoice($0.rawValue, $0.shortName, systemImage: $0.systemImage) },
                selection: settings.resolvedMushafPageLanguage.rawValue,
                more: doorHasALine ? nil : others
            ) { settings.mushafPageLanguage = $0 }
            if doorHasALine {
                MenuRowButton(others.title, systemImage: others.systemImage, columns: 1, action: others.action)
            }
            if settings.resolvedMushafPageLanguage == .arabic { ReaderArabicFontMenu { textSettingsPage = .arabicText } }
        case .printed:
            // Automatic follows the app's light/dark appearance; Light/Dark pin the print either way.
            MenuChoiceRows(
                String(localized: "Appearance"),
                choices: MushafPDFAppearance.allCases.map {
                    MenuChoice($0.rawValue, $0.displayName, systemImage: $0.systemImage)
                },
                selection: (MushafPDFAppearance(rawValue: quranDisplay.mushafPDFAppearance) ?? .auto).rawValue
            ) { quranDisplay.mushafPDFAppearance = $0 }

            // Hafs alone has more than one edition bundled; the row lists the ones this build carries and
            // stays away when that is just the default.
            if Settings.Riwayah.canonicalTag(pdfRiwayahTag) == Settings.Riwayah.hafsTag,
               MushafPDFLibrary.bundledHafsEditions.count > 1 {
                MenuChoiceRows(
                    String(localized: "Edition"),
                    choices: MushafPDFLibrary.bundledHafsEditions.map {
                        MenuChoice($0.rawValue, $0.displayName, systemImage: $0.systemImage)
                    },
                    selection: quranDisplay.mushafHafsPDFEdition
                ) { quranDisplay.mushafHafsPDFEdition = $0 }
            }
        }
    }

    /// The title is a `Menu`. Note that a Menu sizes its label to the label's *intrinsic* width, so
    /// `surahTitleLabel` must stay intrinsically sized - an expanding `Spacer()` in there collapses to nothing
    /// and squeezes the whole title into a pill.
    private var surahTitlePickerButton: some View {
        Menu {
            // In groups (Abu, 2026-12-29: "select surahs select ayahs in one, then favorite surah and surah info in
            // the other, then test mode alone"): what to pick, about this surah, on to the next, and the switch. Two to a row, so each
            // keeps its whole name on one line. How it is laid out has its own button (`readingOptionsButton`).
            MenuRow {
                MenuRowButton(String(localized: "Choose Surah"), systemImage: "list.bullet", columns: 2) {
                    showSurahPickerSheet = true
                }

                // Multi-select: pick several ayahs, then share/copy/bookmark/annotate them all at once.
                // Works in both readers - on the page, taps toggle ayahs of this surah while the mode is on.
                MenuRowButton(String(localized: "Select Ayahs"), systemImage: "checkmark.circle", columns: 2) {
                    withAnimation(.easeInOut) { beginSelectingAyahs() }
                }
                // The printed mushaf is an image of the print: nothing on it can be selected (Abu, 2026-10-20).
                .disabled(settings.quranPageMode && settings.resolvedMushafPageLanguage.isPDF)
            }

            // The surah's star, beside the name of a favorite too, and what there is to know about it.
            let isFavorite = settings.isSurahFavorite(surah: displayedSurah.id)
            MenuRow {
                MenuRowToggle(String(localized: "Favorite Surah"), systemImage: isFavorite ? "star.fill" : "star",
                              isOn: isFavorite, columns: 2) {
                    settings.toggleSurahFavoriteOrConfirm(surah: displayedSurah.id)
                }

                MenuRowButton(String(localized: "Surah Info"), systemImage: "info.circle", columns: 2) {
                    showSurahInfoSheet = true
                }
            }

            // Under everything but Test Mode (Abu, 2026-12-30: "put that at the bottom other than test mode").
            ReaderPinnedHeader(visibility: visibility) { anchorID, _, _, _ in
                ReaderStepRows(pairs: stepPairs(top: anchorID), turnsPages: settings.quranPageMode,
                               stacked: UIApplication.shared.preferredContentSizeCategory.isAccessibilityCategory, go: step).equatable()
            }

            // Last (Abu, 2026-12-25: "Put test mode at the bottom underneath favorite Surah"). The
            // printed facsimile is a picture of the page and cannot hide one ayah, so there the row stays off.
            QuranTestModeMenuSection(settings: settings, available: readingLayout != .printed)
        } label: {
            TitlePillRoom(width: titleRoom, leading: titleLeads) {
                surahTitleLabel
                    // While Test Mode hides the text, the menu that turns it off says so.
                    .overlay(alignment: .topTrailing) {
                        QuranTestModeBadgeSlot(accent: settings.accentColor.color)
                    }
            }
        }
        .frame(maxWidth: .infinity)
        // A stable handle for the UI tests (ChooseSurahModeSwitchTests), as the tab's More menu has.
        .accessibilityIdentifier("readerTitleMenu")
        // HOLD the title to go straight to Choose Surah, in both readers (Abu, 2026-09-19). A tap still
        // opens the menu, where Choose Surah is the first item; holding is the
        // shortcut for the one thing people come to this title for. `simultaneousGesture`, not
        // `onLongPressGesture`: a Menu consumes the long press itself (that is how it shows its own
        // preview), so a plain gesture modifier here would lose the race and never fire.
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                settings.hapticFeedback()
                showSurahPickerSheet = true
            }
        )
        .confirmationDialog(
            "Use the beta text?",
            isPresented: $confirmBetaTextSwitch,
            titleVisibility: .visible
        ) {
            Button("Use Beta Text") {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.betaQiraatEnabled = true
                    settings.acceptedBetaQiraatNotice = true
                    settings.mushafPageLanguage = MushafPageLanguage.arabic.rawValue
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The printed mushaf is this riwayah's exact published print. Its selectable text is beta:\n\n\(Settings.betaQiraatNotice)")
        }
    }

    /// The ayah the reader stands on: the page's, or the list's own (a search's rows are its matches, so there the place
    /// it was begun from).
    private func standingAyah(top: Int?) -> (surah: Surah, ayah: Ayah)? {
        if settings.quranPageMode {
            guard let anchor = pageAnchor, let surah = quranData.surah(anchor.surahID),
                  let ayah = surah.ayahs.first(where: { $0.id == anchor.ayahID }) else { return nil }
            return (surah, ayah)
        }
        let rows = listAyahs, id = isSearchingAyahs ? placeBeforeSearch : visibility.placeAyahID(top: top)
        return (id.flatMap { rows.ayahByID[$0] } ?? rows.ayahs.first).map { (surah, $0) }
    }

    /// Pages turn by a swipe, so a page has no pair of its own there.
    private func stepPairs(top: Int?) -> [ReaderStepRows.Pair] {
        func name(_ surah: Surah?) -> String? { surah.map { "\($0.id) \($0.displayName)".localizedDigits } }
        var pairs = [ReaderStepRows.Pair(unit: .surah, previous: name(neighboringSurah(before: displayedSurah.id)),
                                         next: name(neighboringSurah(after: displayedSurah.id)))]
        guard let place = standingAyah(top: top) else { return pairs }
        func number(_ unit: ReaderJumpTarget, _ forward: Bool) -> Int? {
            MushafPagination.neighbor(unit, forward: forward, of: place.ayah, in: place.surah, quran: quranData.quran,
                                      qiraah: settings.displayQiraahForArabic)?.number
        }
        pairs.append(.init(unit: .juz, previous: number(.juz, false).map { String(localized: "Juz \($0)") },
                           next: number(.juz, true).map { String(localized: "Juz \($0)") }))
        if !settings.quranPageMode {
            pairs.append(.init(unit: .page, previous: number(.page, false).map { String(localized: "Page \($0)") },
                               next: number(.page, true).map { String(localized: "Page \($0)") }))
        }
        return pairs
    }

    private func step(_ unit: ReaderStepRows.Unit, forward: Bool) {
        if unit == .surah {
            let id = displayedSurah.id
            if let surah = forward ? neighboringSurah(after: id) : neighboringSurah(before: id) { navigateToSurah(surah) }
        } else if let place = standingAyah(top: visibility.firstVisibleAyahID) {
            jumpList(to: MushafPagination.neighbor(unit == .juz ? .juz : .page, forward: forward, of: place.ayah, in: place.surah,
                                                   quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
                .map { ($0.surah, $0.ayahID) })
        }
    }

    /// An upright phone's bar holds the back button and Settings beside the title.
    private var titleSharesNarrowBar: Bool {
        horizontalSizeClass == .compact && verticalSizeClass != .compact
    }

    /// With two or three buttons across from it, an upright phone's title stands beside the back button, its lines
    /// starting together.
    private var titleLeads: Bool { titleSharesNarrowBar && !isSelectingAyahs }

    /// The width the title pill may take: the window less the back button, the buttons at the other end, and the air
    /// around them. No limit where the bar has room to spare.
    private var titleRoom: CGFloat {
        guard titleSharesNarrowBar, let window = mushafKeyWindow()?.bounds.width else { return .infinity }
        return max(120, window - (barLegend.applies ? 232 : 190))
    }

    /// How the title makes room on a narrow bar. It never leaves anything out (Abu, 2026-12-24: "it must always have
    /// English transliteration Arabic revelation and #ayahs"): the letters under the name draw closer first, then
    /// both lines come down together. Until then a long name lost its meaning, and the longest its Arabic.
    private struct TitleFit: Hashable {
        var scale: CGFloat = 1
        var tightMeaning = false
        var tightName = false
        /// The revelation number, the one thing that waits for spare room.
        var number = false
    }

    /// The pill as large as its room takes it.
    private var surahTitleLabel: some View {
        TitlePillText { typeSize in
            ViewThatFits(in: .horizontal) {
                if quranDisplay.showRevelationNumber {
                    surahTitlePill(TitleFit(number: true), typeSize)
                    surahTitlePill(TitleFit(tightMeaning: true, number: true), typeSize)
                }
                surahTitlePill(TitleFit(), typeSize)
                surahTitlePill(TitleFit(tightMeaning: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.94, tightMeaning: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.94, tightMeaning: true, tightName: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.88, tightMeaning: true, tightName: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.82, tightMeaning: true, tightName: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.76, tightMeaning: true, tightName: true), typeSize)
                surahTitlePill(TitleFit(scale: 0.7, tightMeaning: true, tightName: true), typeSize)
            }
        }
        // Bar chrome: the pill stops scaling at the extra-large text size (see `NavigationTitlePill`).
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
        // A page turned into the next surah used to swap the name between two frames (Abu, 2027-01-01: "when switching
        // page and then Surah the top Surah title doesn't change with animation"). The glass draws in or out with it.
        .animation(.spring(response: 0.34, dampingFraction: 0.9), value: displayedSurah.id)
    }

    /// The next surah's title comes up from below as this one leaves above, a few points of each: the pill is small.
    private var titleTurn: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 9)),
                                              removal: .opacity.combined(with: .offset(y: -9)))
    }

    /// The names over the facts, or before them on a phone held sideways: the bar is the page's dearest chrome there, and
    /// has the width.
    private func surahTitlePill(_ fit: TitleFit, _ typeSize: DynamicTypeSize) -> some View {
        let oneLine = verticalSizeClass == .compact
        return ZStack {
            Group {
            if oneLine {
                HStack(spacing: 14) {
                    surahTitleNames(fit, typeSize)
                    surahTitleFacts(fit, typeSize)
                }
            } else {
                VStack(alignment: titleLeads ? .leading : .center, spacing: 0) {
                    surahTitleNames(fit, typeSize)
                    surahTitleFacts(fit, typeSize)
                        // The Arabic face stands in a tall line of its own. Pulled further, its tails touched the line
                        // under them.
                        .padding(.top, -5.5 * fit.scale)
                }
            }
            }
            // Another surah's title is another view: it comes in as the last one leaves (`titleTurn`).
            .id(displayedSurah.id)
            .transition(titleTurn)
        }
        .lineLimit(1)
        // The smallest try on the narrowest window, never cut.
        .minimumScaleFactor(0.6)
        .foregroundColor(.primary)
        .contentShape(Rectangle())
        .padding(.horizontal, titleSharesNarrowBar ? 12 : 16)
        .padding(.bottom, oneLine ? 0 : 5)
        .barTitleGlass()
    }

    /// The number, the transliteration and the Arabic name, at one gap: NOT a `Spacer()`, since the Menu wrapping this
    /// label sizes it to its intrinsic width and an expanding Spacer collapses to zero there. The Arabic interface names
    /// the surah once: the Arabic name and number.
    private func surahTitleNames(_ fit: TitleFit, _ typeSize: DynamicTypeSize) -> some View {
        let surah = displayedSurah
        let latin = Font.system(size: NavigationTitlePill.pointSize(.subheadline, at: typeSize) * fit.scale, weight: .bold)
            .width(fit.tightName ? .condensed : .standard)
        return HStack(spacing: 10 * fit.scale) {
            if !AppLanguage.isArabicScript {
                HStack(spacing: 5 * fit.scale) {
                    Text(verbatim: "\(surah.id).".localizedDigits)
                        .foregroundColor(settings.accentColor.color)

                    Text(surah.nameTransliteration)

                    if settings.isSurahFavorite(surah: surah.id) {
                        Image(systemName: "star.fill")
                            .font(.system(size: NavigationTitlePill.pointSize(.caption2, at: typeSize) * fit.scale))
                            .foregroundColor(settings.accentColor.color)
                            .accessibilityLabel("Favorite")
                    }
                }
                .font(latin)
            }

            HStack(spacing: 6) {
                Text(settings.cleanedQuranArabic(surah.nameArabic))
                    .font(Font.arabic(settings.quranDisplayFontName, size: (NavigationTitlePill.pointSize(.headline, at: typeSize) + 1) * fit.scale))
                    .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)

                // The number a second time, in Arabic: left out of an upright phone's bar, where the name shares the
                // width with two buttons (`titleSharesNarrowBar`).
                if !titleSharesNarrowBar || AppLanguage.isArabicScript {
                    Text(surah.idArabic)
                        .font(.custom(Settings.hafsUthmaniFontName, size: (NavigationTitlePill.pointSize(.headline, at: typeSize) + 3) * fit.scale))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(settings.accentColor.color)
                }
            }
        }
    }

    /// What the name means, how long the surah is and where it came down. The Arabic interface has no meaning: the
    /// English one under an Arabic title read as untranslated.
    private func surahTitleFacts(_ fit: TitleFit, _ typeSize: DynamicTypeSize) -> some View {
        let surah = displayedSurah
        let length = surah.ayahCountLabel(for: settings.displayQiraahForArabic)
        let meaning = AppLanguage.isArabicScript ? "" : surah.localizedMeaning
        let size = NavigationTitlePill.pointSize(.caption2, at: typeSize) * fit.scale
        let number = fit.number ? surah.revelationNumber : nil
        return HStack(spacing: 4) {
            Text(verbatim: meaning.isEmpty ? length : meaning + JoinSeparator.dot + length)
            // The sign as a menu's picture: in a menu's label the symbol itself draws nothing, and set
            // in the text it drew a blank document. After the length (Abu, 2026-12-23: "Put Mecca/medina
            // to the right next to the ayahs and make sure its centered vertically properly").
            SacredCitySign(surah.type == "makkan" ? .makkah : .madinah).picture(QuranGround.current.colorScheme ?? colorScheme)
                .resizable()
                .scaledToFit()
                .frame(height: size + 1)
            if let number { Text(verbatim: number) }
        }
        .font(.system(size: size).width(fit.tightMeaning ? .condensed : .standard))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(surah.type == "makkan" ? "Makkan" : "Madinan")
            + Text(verbatim: ". " + (meaning.isEmpty ? "" : meaning + ". ") + length + (number.map { ". " + $0 } ?? "")))
    }

    /// The Legend, the list and pages button and Settings, in one glass (Abu, 2026-12-26: "put all three together").
    /// One item, so they stand as close as three taps allow: iOS puts so much air between items of its own that the
    /// shared glass took more from the surah's name than three separate ones did.
    private var readerBarButtons: some View {
        HStack(spacing: 0) {
            if barLegend.applies { legendButton }
            readingOptionsButton
            navBarTitle
        }
        .buttonStyle(ReaderBarButtonStyle())
    }

    private var navBarTitle: some View {
        Button {
            settings.hapticFeedback()
            showingSettingsSheet = true
        } label: {
            Image(systemName: "gear")
        }
        .tint(settings.adhanInk(.words))
        .accessibilityLabel("Settings")
    }

    /// How the Quran looks, in one menu: the layout, what goes with it (text sizes and Compact, the page's language, the
    /// print's lighting and edition) and the ground it is read on (Abu, 2026-12-29: "I don't mean a button to switch
    /// between the two but rather a button edit what Quran should look like with reading options there as well as
    /// maybe background color"). It wears the open book in both readers, as this menu did when it was new (Abu, the same day:
    /// "Instead of aa top right make it back into the book", "use the original book"), and never the symbol of a layout.
    /// The options left the title's menu for it, and a hold still turns the list into the pages and back.
    private var readingOptionsButton: some View {
        let other = settings.quranPageMode ? ReadingLayout.list : .pages
        return ShortcutMenu(hold: MenuShortcut(String(localized: "Switch to \(other.title)", comment: "Read by VoiceOver after \"Hold to\": switch the reader to List or Pages."),
                                               action: toggleReadingMode)) {
            readingLayoutRow
            readingLayoutOptions
            // The print has its own lighting, just above.
            if readingLayout != .printed { ReaderBackgroundRow { showingAppearanceSheet = true } }
        } label: {
            Image(systemName: "book")
                .imageScale(.large)
                .frame(width: ReaderBarButtonStyle.width, height: 44)
                .contentShape(Rectangle())
        }
        .tint(settings.adhanInk(.words))
        .accessibilityLabel("Reading Options")
        .accessibilityIdentifier("readerModeButton")
    }

    /// Hands the search off to the Quran tab, which owns the whole-Quran search (see `QuranSearchHandoff`).
    ///
    /// This is the mushaf's ONLY search - it has no search bar of its own and there is nowhere sensible to put
    /// one on a fixed-size page. In the list reader it sits alongside the in-surah search bar and answers the
    /// other question: "not in this surah - find it anywhere." Either way the hit rows navigate straight back
    /// into the reading mode the user is already in.
    @ViewBuilder
    private func applySurahToolbar(to base: some View) -> some View {
        base
            // Select mode takes the bar over the way the system's edit modes do: the count where the
            // title was, Select All in the back button's place, Done trailing. The bottom bar then
            // holds only the actions (`selectionActionBar`).
            .navigationBarBackButtonHidden(isSelectingAyahs)
            .toolbar {
                if isSelectingAyahs {
                    ToolbarItem(placement: .navigationBarLeading) {
                        selectAllButton
                    }

                    ToolbarItem(placement: .principal) {
                        selectionTitle
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        selectionDoneButton
                    }
                } else {
                    ToolbarItem(placement: .principal) {
                        surahTitlePickerButton
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        readerBarButtons
                    }
                }
            }
    }

    private var settingsSheet: some View {
        // A `NavigationStack` from iOS 16, so the page's `navigationDestination` pushes land in the
        // sheet; see `SettingsSheetStack`.
        SettingsSheetStack { SettingsQuranView(presentedAsSheet: true) }
            #if DEBUG
            .onAppear { NSLog("SHEETTRACE reader settings sheet appeared") }
            .onDisappear { NSLog("SHEETTRACE reader settings sheet disappeared") }
            #endif
    }
    #endif

    #if os(iOS)
    /// Starts the page's rest over: the ayahs on screen count as read once they have stayed for
    /// `OnScreenAyahRefs.rest`. Nothing to do before the reader has reported a page.
    private func restOnPage() {
        pageOnScreen.whenRested { rested in
            for ref in rested { markRead(surah: ref.surahID, ayah: ref.ayahID) }
        }
    }
    #endif

    /// The ayah currently anchored at the top of the screen (falling back through the last known anchor).
    private func currentReadingAyahID() -> Int? {
        visibility.landingAyahID
            ?? visibility.untouchedLandingAyahID
            ?? visibility.visibleAyahIDs.min()
            ?? visibility.firstVisibleAyahID
            ?? ayah
            ?? listAyahs.ayahs.first?.id
    }

    /// Cheap, in-memory only: records where the user is so a re-appear (e.g. after Control Center) can
    /// restore the spot without the expensive `settings` write that `saveLastRead()` performs.
    private func rememberCurrentVisibleAyah() {
        // Search results are not the reading position (see `saveLastRead`): the place the search was begun
        // from is.
        guard let targetAyah = isSearchingAyahs ? placeBeforeSearch : currentReadingAyahID() else { return }
        rememberVisibleAyahID(targetAyah)
    }

    private func saveLastRead(leaving: Bool = false) {
        // While a search is typed the visible rows are its HITS, and the topmost hit was being saved
        // as the last-read ayah (2026-10-04: reading 2:200, search, background the app, and Last Read
        // said 2:45). The hits are never recorded, the rule `markKhatmViewedIfNeeded` already follows.
        //
        // The place the search was begun from is recorded instead (2026-12-25). Returning here saved
        // nothing at all, and the list saves only as it is left: reading from 2:100 to 2:200, typing a
        // word and going back left Last Read on the visit before.
        let targetAyah: Int
        if isSearchingAyahs {
            guard let place = placeBeforeSearch else { return }
            targetAyah = place
        } else {
            let landed = visibility.landingAyahID ?? visibility.untouchedLandingAyahID
            guard let place = landed ?? (leaving ? visibility.anchorBeforeLeaving : nil) ?? currentReadingAyahID()
            else { return }
            targetAyah = place
        }
        rememberVisibleAyahID(targetAyah)

        guard settings.saveLastReadAyah else { return }

        if settings.lastReadSurah == surah.id, settings.lastReadAyah == targetAyah {
            return
        }

        settings.recordLastRead(surah: surah.id, ayah: targetAyah)
        settings.refreshQuranWidgets(.lastRead)
    }

    private func neighboringSurah(before currentSurahID: Int) -> Surah? {
        guard let index = quranData.quran.firstIndex(where: { $0.id == currentSurahID }), index > 0 else { return nil }
        return quranData.quran[index - 1]
    }

    private func neighboringSurah(after currentSurahID: Int) -> Surah? {
        guard let index = quranData.quran.firstIndex(where: { $0.id == currentSurahID }), index + 1 < quranData.quran.count else { return nil }
        return quranData.quran[index + 1]
    }

    /// Whatever stands in the page reader's place has appeared (the list, or a beta riwayah's consent
    /// card): the title is this view's own surah again, and the page find is closed.
    ///
    /// The find flag has to go with the reader (2026-10-04). It is this view's state, the bar is the
    /// reader's, and the reader only opens its bar when the flag CHANGES: leaving page mode with the
    /// find open left the flag true, the next page reader mounted with no bar, and the Search button
    /// (true written over true) did nothing until the whole view was rebuilt. Here rather than in the
    /// reader's own `onDisappear`, which also runs on a tab switch and would close a find the reader
    /// comes back to.
    private func pageReaderLeft() {
        pageSurah = nil
        if pageSearchActive { pageSearchActive = false }
    }

    /// Whether leaving page mode has to re-seat `swappedSurah` for the list to open on the right surah.
    ///
    /// Kept pure and static so it can be tested without a live view (see `ReadingModeLandingTests`). Two
    /// reasons to swap, and missing either one reopens the wrong surah:
    ///
    /// * the landing surah is not the one on SCREEN (`displayed`) - the ordinary "paged into another surah"
    ///   case. This must NOT be judged against the surah the view was opened with: in page mode the reader
    ///   roams and `surah` stays put.
    /// * the landing surah IS on screen but no swap is seated for it (`swapped`). `SurahView.surah` reads
    ///   `swappedSurah ?? initialSurah`, so paging away from the opened surah and back to it leaves
    ///   `swappedSurah` nil or stale; without a write, `ayah` falls back to `initialAyah` and the list
    ///   opens at the route's original ayah instead of the page being read.
    static func leavingPageModeNeedsSurahSwap(landing: Int, displayed: Int, swapped: Int?) -> Bool {
        landing != displayed || swapped != landing
    }

    /// The ayah the LIST hands the page reader when leaving list mode: the marked ayah when it belongs to
    /// this surah, else the ayah at the top of the screen.
    ///
    /// The mirror of `leavingPageModeNeedsSurahSwap`, and deliberately WITHOUT a surah term: in list mode
    /// every row belongs to `surah`, so the destination surah cannot move and there is no `pageSurah` to
    /// disagree with. That asymmetry is the whole reason only the page -> list direction could land on the
    /// wrong surah. A mark left over from another surah (set while paging, then carried into the list) must
    /// still be ignored, or the reader would open a page of a surah the list was never showing.
    ///
    /// Pure and static so it is testable without a live view (see `ReadingModeLandingTests`).
    static func leavingListModeLandingAyah(marked: (surahID: Int, ayahID: Int)?,
                                           surahID: Int,
                                           topVisible: Int?) -> Int? {
        if let marked, marked.surahID == surahID { return marked.ayahID }
        return topVisible
    }

    /// Flips between the ayah list and the mushaf, landing on the same place in the text rather than at the
    /// top of the surah:
    ///
    /// * list → page: opens the page that holds the SELECTED ayah, else the ayah currently at the top of the
    ///   screen. Reading ayah 40 of a surah that starts on page 95 opens page 100, not 95.
    /// * page → list: opens at the SELECTED ayah, else the first ayah of the page you were on - swapping the
    ///   surah in place when that ayah belongs to a different one (mushaf pages run across surah boundaries).
    ///
    /// Both directions derive the destination from ONE `(surah, ayah)` landing pair, and the destination surah
    /// comes from that pair - never from the page's top surah. A page can hold the tail of one surah and the
    /// whole of the next; marking an ayah in the SECOND surah used to be discarded (the old rule only honoured
    /// a mark whose surah matched the page anchor's), so the list opened the TOP surah at the page's first
    /// ayah instead of the ayah the reader actually chose.
    private func toggleReadingMode() {
        #if os(iOS)
        let pages = !settings.quranPageMode
        let landing = highlightedAyah ?? HighlightedAyahRef(surahID: surah.id, ayahID: (pages ? currentReadingAyahID() : nil) ?? 1)
        opening.cover(pages ? MushafOutline.opening(surah: landing.surahID, ayah: landing.ayahID) : .ayahs,
                      as: Self.pace(surah, inPages: pages)) { switchReadingMode() }
        #else
        switchReadingMode()
        #endif
    }

    private func switchReadingMode() {
        settings.hapticFeedback()

        // Multi-select is a list-mode feature; leaving the list ends it.
        isSelectingAyahs = false
        selectedAyahs = []
        // The find belongs to the page reader that is about to go (see `pageReaderLeft`).
        if pageSearchActive { pageSearchActive = false }

        if settings.quranPageMode {
            // The ayah the reader MARKED wins outright - whichever of the page's surahs it belongs to.
            // Only with nothing marked does the page's top ayah stand in.
            let landing: (surahID: Int, ayahID: Int)? = {
                if let selected = highlightedAyah, quranData.surah(selected.surahID) != nil {
                    return (selected.surahID, selected.ayahID)
                }
                return pageAnchor.map { ($0.surahID, $0.ayahID) }
            }()

            if let landing {
                // `displayedSurah`, not `surah`: the page reader roams across surah boundaries and the
                // surah it is ON lives in `pageSurah`, while `surah` stays whatever this view was OPENED
                // with. The swap also has to be written when the landing surah is already the one on
                // screen but no swap is SEATED for it, because `surah` resolves through `swappedSurah`.
                // Both gaps had the same symptom: open al-Ma'idah, page to al-Ikhlas, switch to list view,
                // and the list came back on al-Ma'idah (reported 2026-10-05, "went to Ikhlas then list
                // mode and it didn't change").
                // Same rule, same reason as the "Choose Surah" sheet above.
                let swapsSurah = Self.leavingPageModeNeedsSurahSwap(
                    landing: landing.surahID,
                    displayed: displayedSurah.id,
                    swapped: swappedSurah?.id
                )
                if swapsSurah, let landingSurah = quranData.surah(landing.surahID) {
                    searchText = ""
                    pendingScrollAfterSearchClear = nil
                    placeBeforeSearch = nil
                    scrollDown = nil
                    visibility.resetScrollTracking()
                    settings.recordSurahOpened(landingSurah.id)
                    // Written even when it EQUALS `initialSurah`: `surah` is `swappedSurah ?? initialSurah`,
                    // so paging away from the opened surah and coming back to it still has to re-seat the
                    // swap, or `ayah` falls back to `initialAyah` and the list opens at the original route's
                    // ayah instead of the page you were reading.
                    swappedSurah = landingSurah
                }
                visibility.setAnchor(landing.ayahID)
                modeSwitchAyah = landing.ayahID
                // The list reader only performs its opening scroll once per surah; this is a fresh open.
                didScrollDown = false
                // Carry the highlight onto the ayah the list lands on.
                highlightedAyah = HighlightedAyahRef(surahID: landing.surahID, ayahID: landing.ayahID)
            }
            pageSurah = nil
        } else {
            // The mirror rule: a marked ayah decides the page to land on, and only when nothing is marked
            // does the ayah at the top of the screen. (In the list every row belongs to `surah`, so the
            // destination surah never moves here - but the ayah must still be the marked one, or page mode
            // opened the page under the scroll position instead of the page holding the selection.)
            let top = Self.leavingListModeLandingAyah(
                marked: highlightedAyah.map { ($0.surahID, $0.ayahID) },
                surahID: surah.id,
                // Under a search the rows are its matches: the place it was begun from, or the first match's
                // page opened and was saved as Last Read (2026-12-26).
                topVisible: (isSearchingAyahs ? placeBeforeSearch : nil) ?? currentReadingAyahID()
            )
            modeSwitchAyah = top
            // Highlight the ayah that decided the landing page so it's easy to find once you're there.
            if let top {
                highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: top)
            }
        }

        #if os(iOS)
        settings.quranPageMode.toggle()
        #else
        withAnimation { settings.quranPageMode.toggle() }
        #endif
    }

    /// Surahs of about a length take about as long (`PagePace`).
    private static func pace(_ surah: Surah, inPages: Bool) -> String { inPages ? "mushaf" : "ayahs \(surah.numberOfAyahs / 40)" }

    /// Lays out another surah in this reader's place: the list behind its skeleton, as a surah opens from
    /// the tab. The mushaf TURNS to it, on the page's own animation: a page turned to is never a placeholder.
    private func changeSurah(to surah: Surah, covered: Bool, _ change: @escaping @MainActor () -> Void) {
        #if os(iOS)
        if covered {
            opening.cover(.ayahs, as: Self.pace(surah, inPages: false)) {
                // The rows leaving reported themselves for a frame or two more.
                visibility.resetScrollTracking()
                change()
            }
            return
        }
        #endif
        withAnimation(.easeInOut) { change() }
    }

    /// What the Now Playing bar's tap should open: the ayah being recited, or - when a WHOLE surah is
    /// playing (one audio file, no per-ayah position) - that surah from its start.
    private var nowPlayingTarget: (surah: Surah, ayah: Int?)? {
        guard let surahID = nowPlaying.currentSurahNumber,
              let target = quranData.surah(surahID),
              nowPlaying.isPlaying || nowPlaying.isPaused else { return nil }
        let ayahID = nowPlaying.isPlayingSurah ? nil : nowPlaying.readerAyahNumber
        return (target, ayahID)
    }

    /// Go to what's playing, in whichever reading mode is on. One landing pair - `(surah, ayah)` - fed to
    /// the navigation the reader already uses for "go to ayah/surah":
    ///
    /// * page mode: `ayah` becomes the reader's `initialAyah` and `pageJumpToken` forces a re-seed, so the
    ///   pager lands on the PAGE holding that ayah (its own page-index lookup does the work).
    /// * list mode: the same `ayah` drives `onChange(of: ayah)`, which scrolls the surah to it.
    ///
    /// A surah other than the one on screen is swapped in first (or handed to the parent in column
    /// navigation), so the jump works while the reader is sitting on a completely different surah.
    private func goToNowPlaying() {
        guard let target = nowPlayingTarget else { return }
        goTo(surah: target.surah, ayah: target.ayah)
    }

    /// The landing itself, shared with a Choose Surah pick that names an ayah (a search hit, a juz
    /// or page row).
    private func goTo(surah targetSurah: Surah, ayah targetAyah: Int?) {
        let target = (surah: targetSurah, ayah: targetAyah)
        settings.hapticFeedback()

        // The list saves its place only as it is left, and a surah swapped in place never leaves it: reading
        // al-Kahf to 18:60 and tapping Next stored 18:60 nowhere (2026-12-26). Not from behind another tab:
        // that already saved, and its rows may have reported themselves gone.
        if targetSurah.id != surah.id, !settings.quranPageMode, !visibility.visibleAyahIDs.isEmpty { saveLastRead() }

        // Leaving for another position ends multi-select and clears a live query, exactly like a surah jump.
        // The words a search arrival lit go too (2026-12-25): they are keyed by the ayah's number alone, so
        // Next from 2:157 lit 3:157 for a search that never matched it. A caller landing on a new match sets
        // its own arrival after this.
        arrivalTerm = nil
        arrivalAyahID = nil
        isSelectingAyahs = false
        selectedAyahs = []
        searchText = ""
        pendingScrollAfterSearchClear = nil
        placeBeforeSearch = nil
        scrollDown = nil
        self.endEditing()

        let swapsSurah = target.surah.id != surah.id
        if swapsSurah {
            if let onSelectAyah {
                // Column navigation: the parent owns the detail, so let it re-point the route.
                onSelectAyah(target.surah.id, target.ayah)
                return
            }
            visibility.resetScrollTracking()
            pageSurah = nil
            settings.recordSurahOpened(target.surah.id)
        }

        visibility.setAnchor(target.ayah)
        didScrollDown = false
        // The surah, the landing ayah and the token move in ONE transaction. The swap used to sit in
        // its own `withAnimation` with the other two written bare after it, and SwiftUI delivered the
        // two transactions as two passes: the page reader saw (new surah, no ayah) first and turned to
        // the surah's FIRST page, then saw the ayah and turned again (logged 2026-09-21, a Choose
        // Surah pick of 2:255 from al-Kahf: target 1, then target 41).
        changeSurah(to: target.surah, covered: swapsSurah && !settings.quranPageMode) {
            if swapsSurah {
                visibility.setAnchor(target.ayah)
                swappedSurah = target.surah
            }
            // `modeSwitchAyah` IS the reader's landing-ayah override (it wins over `initialAyah` in
            // `ayah`); nil means "this surah from the top", which is what whole-surah playback wants.
            modeSwitchAyah = target.ayah
            // The token re-seeds the page reader even when neither `surah.id` nor the ayah changed
            // value - tapping the bar twice, or tapping it after paging away from the ayah, must still
            // jump back. The reader TURNS the page (like a swipe) for every jump.
            pageJumpToken += 1
        }

        if let ayahID = target.ayah {
            highlightedAyah = HighlightedAyahRef(surahID: target.surah.id, ayahID: ayahID)
            // Staying in the SAME surah in list mode: `ayah` may not have changed value (tapping the bar
            // again after scrolling away from the reciter), so nothing would re-scroll. `scrollDown` is the
            // list's own "go to this ayah" channel - the one a search hit uses - and it always scrolls.
            // A surah swap doesn't need it: the new surah's own open scrolls to `ayah`.
            if !swapsSurah && !settings.quranPageMode {
                scrollDown = ayahID
            }
        } else if let mark = highlightedAyah, mark.surahID != target.surah.id {
            // A whole-surah target names no ayah; a mark left in another surah must not steer the next
            // mode switch there (see `navigateToSurah`).
            highlightedAyah = nil
        }
    }

    /// An ayah the Legend sheet's Themes page asked to read, once that sheet has gone
    /// (`ReaderLegendMenu.pendingAyah`): the same in-place landing as a Choose Surah pick that names
    /// an ayah, in this surah or another, clamped into the surah as a link's ayah is.
    private func openFromLegend(surahID: Int, ayahID: Int) {
        guard let target = quranData.surah(surahID) else { return }
        goTo(surah: target, ayah: min(max(ayahID, 1), max(1, target.numberOfAyahs(for: settings.displayQiraahForArabic))))
    }

    /// Runs when the Choose Surah sheet has finished dismissing: the surah swap and everything it
    /// republishes happens with no presentation in flight. Nothing picked (the sheet was swiped away,
    /// or the pick was the surah already on screen) means nothing to do.
    private func navigateToPickedSurah() {
        guard let picked = pendingPicked else { return }
        pendingPicked = nil
        if let ayah = picked.ayah {
            // An ayah pick lands on the ayah (its page, in page mode), in this surah or another.
            goTo(surah: picked.surah, ayah: ayah)
        } else {
            navigateToSurah(picked.surah)
        }
    }

    private func navigateToSurah(_ targetSurah: Surah) {
        // Compare against what's on SCREEN (in page mode the reader may be pages away from `surah`),
        // not the surah this view was opened from - see the picker-sheet note.
        guard targetSurah.id != displayedSurah.id else { return }
        settings.hapticFeedback()

        // The list saves its place only as it is left, and a surah swapped in place never leaves it (2026-12-26).
        if targetSurah.id != surah.id, !settings.quranPageMode, !visibility.visibleAyahIDs.isEmpty { saveLastRead() }

        // Reset the per-surah reading state either way (a search arrival's lit words included: see `goTo`).
        arrivalTerm = nil
        arrivalAyahID = nil
        isSelectingAyahs = false
        selectedAyahs = []
        searchText = ""
        pendingScrollAfterSearchClear = nil
        placeBeforeSearch = nil
        scrollDown = nil
        visibility.resetScrollTracking()
        visibility.setAnchor(nil)
        // Nor a stale MARK. The tap-mark survives a programmatic page turn (a search hit keeps its own),
        // and a mode switch lands on the marked ayah before anything else - so a mark left in the surah
        // being left sent Read as List back to THAT surah after a pick (2026-10-20). A picked surah opens
        // from its top with nothing marked.
        if highlightedAyah != nil { highlightedAyah = nil }

        if let onSelectSurah {
            // Column navigation: the parent owns the detail, so let it swap the surah.
            modeSwitchAyah = nil
            onSelectSurah(targetSurah.id)
        } else {
            // Stack navigation: swap the surah in place rather than pushing a whole new SurahView.
            pageSurah = nil
            settings.recordSurahOpened(targetSurah.id)
            // The page reader re-seeds on `surah.id` changes - but after paging away, the picked surah
            // can EQUAL the prop (picking the surah the reader was opened from), so the id never
            // changes and no re-seed fires. The token forces one on every navigation, and the reader
            // turns to it like a swipe (user rule: every jump slides, back or forward). In the SAME
            // transaction as the swap, as `goTo` writes its three: written bare after the animated
            // swap, SwiftUI delivered the two as two passes and the reader re-seeded twice.
            changeSurah(to: targetSurah, covered: !settings.quranPageMode) {
                visibility.setAnchor(nil)
                swappedSurah = targetSurah
                // The surah opens at its own top, so a landing made in the one being left must not win. In this
                // transaction too (2026-12-29): cleared before it, the reader was for one pass back at the ayah it was
                // first opened at, went there, and took that number along (2:142, on to juz 3, Next: 3:142).
                modeSwitchAyah = nil
                pageJumpToken += 1
            }
        }
    }

    /// Previous | Next surah, side by side - shown at both the top and the bottom of the reader. Each
    /// swaps the surah in place (`navigateToSurah`) rather than pushing a new view. BOTH slots always
    /// render: at the book's ends the dead direction stays visible but dimmed, with "First Surah" /
    /// "Last Surah" where a name would be - so it reads as "there is nothing before al-Fatihah", not
    /// as a mysteriously missing button (user rule: make it clear you can't go back/forward there).
    @ViewBuilder
    private func surahNavigationButtonPair(previous: Surah?, next: Surah?) -> some View {
        HStack(spacing: 10) {
            surahNavigationButton(title: String(localized: "Previous"), surah: previous, endNote: String(localized: "First Surah"),
                                  systemImage: "chevron.backward", trailing: false)
            surahNavigationButton(title: String(localized: "Next"), surah: next, endNote: String(localized: "Last Surah"),
                                  systemImage: "chevron.forward", trailing: true)
        }
    }

    private func surahNavigationButton(title: String, surah targetSurah: Surah?, endNote: String,
                                       systemImage: String, trailing: Bool) -> some View {
        Button {
            if let targetSurah { navigateToSurah(targetSurah) }
        } label: {
            HStack(spacing: 10) {
                if !trailing {
                    surahNavigationChevron(systemImage, enabled: targetSurah != nil)
                }

                VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(targetSurah != nil ? .primary : .secondary)
                        // One word on one line: at the largest text sizes it broke as "Previ-ous" (2026-12-25).
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    // The pair are equals: a long name takes a second line rather than coming out
                    // smaller than the one across from it (Abu, 2026-12-10: "it's chopped").
                    Text(verbatim: targetSurah?.numberedName ?? endNote)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(trailing ? .trailing : .leading)
                }
                .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)

                if trailing {
                    surahNavigationChevron(systemImage, enabled: targetSurah != nil)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(targetSurah == nil)
        .opacity(targetSurah == nil ? 0.55 : 1)
    }

    /// The chevron in a soft accent disc - the same weight on Liquid Glass and the classic look, so the
    /// pair reads as tappable on both. The dead direction's disc goes gray with the rest of its slot.
    private func surahNavigationChevron(_ systemImage: String, enabled: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.footnote.weight(.bold))
            .foregroundColor(enabled ? settings.accentColor.color : .secondary)
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill((enabled ? settings.accentColor.color : Color.secondary).opacity(0.16))
            )
    }
}

struct RotatingGearView: View {
    @State private var rotation: Double = 0

    var body: some View {
        Image(systemName: "gear")
            #if os(iOS)
            .font(.title3)
            #else
            .font(.subheadline)
            #endif
            .foregroundColor(.secondary)
            .rotationEffect(.degrees(rotation))
            .onAppear {
                // Decorative spinner: skipped in Low Power Mode (renders as a static glyph).
                guard !AppPerformance.shouldReduceAnimations else { return }
                withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }
    }
}

/// Picks the Arabic riwayah, organized the way the science is: the ten readers, each with his two
/// narrators, on one card at the control (`QiraahPickerCard`).
///
/// Selecting any riwayah applies immediately. The 12 whose TEXT is beta are on the card once its own switch,
/// Beta Riwayat, is on.
struct ArabicTextRiwayahPicker: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Binding var selection: String
    /// Renders as a labeled row (title leading, current riwayah trailing) for Forms and sheets,
    /// raising the same card (`QiraahPickerCard`) as every other form. `false` = the bare glass chip for
    /// toolbars and bars.
    var useMenuRow: Bool = false
    /// The row's leading title (`useMenuRow`).
    var title: String = String(localized: "Arabic Riwayah")
    /// Whether Hafs is offered. Off for a picker that chooses what to compare AGAINST Hafs.
    var includeHafs: Bool = true
    /// A compact side card ("A" / "B") for head-to-head pickers: the side letter over the current
    /// riwayah, its reader's color at the left as the picker has it. The same card opens from it (user rule: every riwayah
    /// picker in the app is this one).
    var sideLabel: String? = nil
    /// The side card as one short line ("Warsh", "Hafs") in a capsule: the Qiraat Explorer's band,
    /// where the full "Hafs an Asim (default)" truncated and the side letter said nothing.
    var compactLabel: Bool = false

    /// Drops the " (default)" suffix of the Hafs label: the page reader's bar sets it, where the
    /// suffix cost the search pill its word beside the legend on a 700 pt Mac window and an iPad
    /// mini (the toolbar title already says which riwayah is open).
    var omitsDefaultSuffix: Bool = false

    /// The reader's own bar: the picker's (i) raises the riwayah's qiraah card at the chip
    /// (`riwayahCard`): its imam, his city, birth, death and age, and its two narrators.
    var aboutCard: Bool = false
    #if os(iOS)
    /// The readers' place holds it as its third part (`ReaderPlaceBar`): the short name, over "Qiraah" in the pill.
    var inPlaceBar = false
    @State private var showsPicker = false
    @State private var showsAbout = false
    #endif

    private var currentLabel: String {
        Settings.Riwayah.option(for: selection).displayLabel(omitsDefaultSuffix: omitsDefaultSuffix)
    }

    private func choose(_ option: Settings.Riwayah.Option) {
        settings.hapticFeedback()
        withAnimation { selection = option.tag }
    }

    var body: some View {
        #if os(iOS)
        Button {
            settings.hapticFeedback()
            showsPicker.toggle()
        } label: {
            label
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("qiraahPicker")
        .accessibilityHint("Opens the ten readers and their narrators")
        .qiraahPicker(isPresented: $showsPicker, current: selection, includeHafs: includeHafs,
                      about: aboutCard ? { showsAbout = true } : nil, choose: choose)
        .riwayahCard(isPresented: $showsAbout, tag: selection, accent: settings.accentColor.color)
        #else
        content
        #endif
    }

    #if os(iOS)
    /// The side's reader, in his city's color.
    private var sideBar: some View {
        Capsule()
            .fill(QiraatRoster.color(ofReader: Settings.Riwayah.option(for: selection).teacher))
            .frame(width: 4)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var label: some View {
        if let sideLabel, compactLabel {
            HStack(spacing: 5) {
                sideBar
                Spacer(minLength: 0)
                Text(QiraatProfiles.shortName(of: selection).localizedDisplay)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(Capsule().fill(Color.primary.opacity(0.08)))
            .contentShape(Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Side \(sideLabel): \(currentLabel)")
        } else if let sideLabel {
            VStack(spacing: 2) {
                Text(sideLabel)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 4) {
                    // The A and B cards are equals: a long riwayah takes a second line rather than
                    // shrinking beside a short one (Abu, 2026-12-10: "it's chopped").
                    Text(currentLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(settings.accentColor.color.opacity(0.08)))
            .contentShape(Rectangle())
        } else if useMenuRow {
            // Title leading, the current riwayah trailing, the whole row the tap target.
            HStack {
                Text(title)
                    .foregroundColor(.primary)

                Spacer()

                HStack(spacing: 4) {
                    Text(currentLabel)
                        .font(.caption)
                        .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .opacity(0.9)
                }
                .foregroundColor(settings.accentColor.color)
            }
            .contentShape(Rectangle())
        } else if inPlaceBar {
            ReaderPlaceLabel(title: QiraatProfiles.shortName(of: selection).localizedDisplay,
                             caption: String(localized: "Qiraah"), opens: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Qiraah") + Text(verbatim: ". " + currentLabel))
        } else {
            HStack(spacing: 4) {
                // Full riwayah name, but NO `.fixedSize()`: at fixed size the longest labels
                // (Ibn Dhakwan an Ibn Amir) clipped their leading letters and squeezed the
                // search pill - now they shrink a touch, then tail-truncate gracefully.
                Text(currentLabel)
                    .font(.caption)
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(settings.accentColor.color.opacity(0.9))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 0)
            // The button plays the press itself: interactive glass under it takes the touch first.
            .conditionalGlassEffect(interactive: false)
        }
    }
    #else
    private var content: some View {
        Picker("Arabic Riwayah", selection: $selection) {
            ForEach(Settings.Riwayah.textGroups) { group in
                Section {
                    ForEach(group.options, id: \.tag) { option in
                        Text(option.beta ? String(localized: "\(option.displayLabel()) (Beta)") : option.displayLabel()).tag(option.tag)
                    }
                } header: {
                    Text(AppLanguage.isArabicScript ? group.teacherArabic : "\(group.teacher.markedName) - \(group.teacherArabic)")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onChange(of: selection) { _ in settings.hapticFeedback() }
    }
    #endif
}

#if os(iOS)
/// The legend sheet's pages, in the picker's order: what is on the letters, what is printed over the
/// words, then the washes behind the ayahs, from the smallest thing on the page to the largest (Abu,
/// 2026-12-21: "should it be tajeeed signs themes?").
enum ReaderLegendPage: String, CaseIterable {
    case tajweed
    /// The mushaf's stop and pause signs (Abu, 2026-11-01: "a third tajweed legend, stopping signs").
    case signs
    case themes
}

/// What stands on each ayah of the list, a switch for each: the same names in the same places as the Language of a page,
/// but any of them together (Abu, 2026-12-30: "for list mode turn off and customize clear Quran saheeh transmit etc").
/// The menu stays open, so the text is seen to change behind it; the last one on cannot be turned off. What each of them
/// can be set to is on the page that Customize, under them, opens.
private struct ReaderListLinesRows: View {
    let openLanguages: () -> Void
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        if #available(iOS 16.4, *) {
            lines.menuActionDismissBehavior(.disabled)
        } else {
            lines
        }
    }

    @ViewBuilder
    private var lines: some View {
        MenuRow {
            line(.arabic, $quranDisplay.showArabicText)
            line(.saheeh, $quranDisplay.showEnglishSaheeh)
            line(.clearQuran, $quranDisplay.showEnglishMustafa)
        }
        MenuRow {
            line(.transliteration, $quranDisplay.showTransliteration, columns: 2)
            MenuRowButton(QuranTranslation.find(quranDisplay.quranTranslationID).map { ($0.isEnglish ? $0.translator : $0.languageInfo.displayName) + "…" }
                              ?? String(localized: "Other Languages…"),
                          systemImage: "globe", columns: 2, action: openLanguages)
        }
    }

    private func line(_ text: MushafPageLanguage, _ isOn: Binding<Bool>, columns: Int = 3) -> some View {
        MenuRowToggle(text.shortName, systemImage: text.systemImage, isOn: isOn.wrappedValue, columns: columns) {
            CompactSwitch.keepingPlace { isOn.wrappedValue.toggle() }
        }
        .disabled(isOn.wrappedValue && linesOn == 1)
    }

    private var linesOn: Int {
        [quranDisplay.showArabicText, quranDisplay.showEnglishSaheeh, quranDisplay.showEnglishMustafa, quranDisplay.showTransliteration,
         !quranDisplay.quranTranslationID.isEmpty].filter { $0 }.count
    }
}

/// The Arabic's face, each shown as its own letter, and the way to the rest of its settings (Abu, 2026-12-30: "For the
/// book top right allow me to also change Arabic font"). A menu of its own: the five in the open would push the ground off
/// the screen of a phone.
private struct ReaderArabicFontMenu: View {
    var columns = 1
    let more: () -> Void
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        let chosen = Settings.pickerFaceName(for: quranDisplay.fontArabic)
        let faces: [(value: String, title: String, fontName: String)] = [
            (Settings.hafsUthmaniFontName, String(localized: "Uthmani"), Settings.hafsUthmaniFontName),
            (Settings.indopakFontName, String(localized: "Indopak"), Settings.indopakFontName),
            (Settings.hijaziFontName, String(localized: "Hijazi"), Settings.currentHijaziFontName),
            (Settings.kufiFontName, String(localized: "Kufi"), Settings.kufiFontName),
            (Settings.systemArabicFontName, String(localized: "Basic"), Settings.systemArabicFontName),
        ]
        Menu {
            ArabicFaceMenuRows(faces: faces, selection: chosen, isTitled: false) { face in
                CompactSwitch.keepingPlace { quranDisplay.fontArabic = face }
            }
            MenuRowButton(String(localized: "More Options…"), systemImage: "slider.horizontal.3", columns: 1, action: more)
        } label: {
            Label(MenuRowTitle.fitted(String(localized: "Arabic Font"), columns: columns), systemImage: "character.ar")
        }
    }
}

/// The ground the Quran is read on, in the reading options: the app's own first, then the four reading themes as dots in
/// their own colors, on one line under the name of the one in use, as the highlighter's are. It changes the Quran alone,
/// and the row under it says where the whole app's is and opens it (Abu, 2026-12-29: "who wants sepia everywhere but if
/// they do maybe just tell them ... if u want to change everywhere check appearance settings").
private struct ReaderBackgroundRow: View {
    let openAppearance: () -> Void
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        let chosen = QuranGround(rawValue: quranDisplay.quranBackground) ?? .app
        if #available(iOS 17.0, *) {
            ControlGroup {
                ForEach(QuranGround.allCases) { ground in
                    Button {
                        choose(ground)
                    } label: {
                        Label { Text(verbatim: ground.name) } icon: { Self.dot(ground, chosen: ground == chosen) }
                    }
                    .accessibilityAddTraits(ground == chosen ? .isSelected : [])
                }
            } label: {
                Text("Background: \(chosen.name)")
            }
            .controlGroupStyle(.palette)
            // A palette stays open under a tap, still showing the one from before it (`HighlightMenuRow`).
            .menuActionDismissBehavior(.enabled)
        } else {
            Picker("Background", selection: Binding(get: { chosen }, set: choose)) {
                ForEach(QuranGround.allCases) { Text(verbatim: $0.name).tag($0) }
            }
            .pickerStyle(.menu)
        }
        Button {
            Settings.shared.hapticFeedback()
            openAppearance()
        } label: {
            AyahMenuCaptionedLabel(title: String(localized: "Only for the Quran"),
                                   subtitle: String(localized: "Whole app: Appearance", comment: "Under Only for the Quran: the background of the whole app is set on the Appearance page"),
                                   systemImage: "paintpalette")
        }
    }

    private func choose(_ ground: QuranGround) {
        Settings.shared.hapticFeedback()
        withAnimation(.easeInOut) { quranDisplay.quranBackground = ground.rawValue }
    }

    /// The theme's own ground in a ringed dot; the app's is half light and half dark. Drawn as a picture, the one thing a
    /// menu shows in its own colors.
    private static func dot(_ theme: QuranGround, chosen: Bool) -> Image {
        let size = CGSize(width: 24, height: 24), circle = CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5)
        let ground: UIColor = switch theme {
        case .light, .app: .white
        case .dark: .black
        // Its cards' gray: the ground's own reads as a second black at this size.
        case .gray: UIColor(Settings.readingThemeColors(theme.rawValue)?.row ?? .gray)
        case .sepia: UIColor(Settings.readingThemeColors(theme.rawValue)?.ground ?? .clear)
        }
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let path = UIBezierPath(ovalIn: circle)
            ground.setFill()
            path.fill()
            if theme == .app {
                context.cgContext.saveGState()
                path.addClip()
                UIColor.black.setFill()
                context.fill(CGRect(x: size.width / 2, y: 0, width: size.width / 2, height: size.height))
                context.cgContext.restoreGState()
            }
            (chosen ? UIColor(Settings.shared.accentColor.color) : UIColor.gray).setStroke()
            path.lineWidth = chosen ? 3 : 1
            path.stroke()
        }
        return Image(uiImage: image.withRenderingMode(.alwaysOriginal))
    }
}

/// A button of the reader's top bar (`readerBarButtons`).
private struct ReaderBarButtonStyle: ButtonStyle {
    /// The narrowest a tap target may be, side by side (HIG: 44 pt tall).
    static let width: CGFloat = 42

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.tint)
            .imageScale(.large)
            .frame(width: Self.width, height: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.45 : 1)
    }
}

/// The reader's Legend button. It explains BOTH color codes a page can wear, the tajweed rules on the
/// letters and the theme washes behind the ayahs (Abu, 2026-09-20), and since 2026-11-01 the stop signs
/// printed over the words (`QuranStopSignsLegendView`). The sheet's picker switches between the three,
/// and each color side leads with its own switch.
///
/// Always up since 2026-10-10 (Abu agreed). It used to show only while a color code was on, so turning
/// tajweed off from its own switch made the button vanish, and the sheet had to send people to
/// Settings to undo it: the door closed behind them, and the bar re-laid itself out around the gap.
/// With nothing colored the dots go grey, so the button reads "colors are off" instead of pretending
/// to explain the page, and the sheet opens on the switch that can color it.
private struct ReaderLegendMenu: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Tajweed colors are on the page (or it is the facsimile, whose print colors cannot be turned off).
    let tajweedApplies: Bool
    /// At least one theme or passage is lit.
    let themesApply: Bool
    /// The page could show tajweed if it were on: it carries Arabic the tajweed painter can color.
    var tajweedPossible: Bool = true
    /// The surah on screen, whose passages the Themes page opens on.
    let surahID: Int
    /// Turns the reader this button belongs to, to an ayah the Themes page asked to read (surah,
    /// ayah). Called once the sheet has gone; see `pendingAyah`.
    var onOpenAyah: (Int, Int) -> Void = { _, _ in }

    /// Neither color code is on the page.
    private var colorsOff: Bool { !tajweedApplies && !themesApply }

    @State private var showingSheet = false
    /// The ayah the Themes page asked to read (a passage's "Read from Ayah", an ayah under Browse by
    /// Theme), opened from the sheet's `onDismiss` and not from the tap: the rule the Choose Surah
    /// sheet follows (`SurahView.pendingPicked`).
    ///
    /// The tap used to close the sheet and hand the ayah to `AppNavigation` in the same instant.
    /// That route pops this reader and pushes another 0.35 s later, so the sheet's dismissal, the
    /// pop and the push all ran at once, and the new reader came up blank under an empty title pill
    /// (iOS 27 simulator, every time). The reader is right under the sheet: it turns to the ayah in
    /// place once the sheet has gone, with no pop and no push.
    @State private var pendingAyah: (surahID: Int, ayahID: Int)?
    /// The long-press quick peek: the first few legend entries in a small popover, so a color can be
    /// checked without opening (and then dismissing) the full legend sheet.
    @State private var showingQuickPeek = false
    /// The side last looked at, which decides where the sheet opens when both color codes are on.
    @AppStorage("readerLegendPage") private var lastPage = ReaderLegendPage.tajweed.rawValue

    /// Where the sheet (and the peek) opens: the only color code on the page when there is just one,
    /// the side last looked at when both are on, and with neither, the side whose switch can color
    /// this page (tajweed wherever the page has Arabic it can paint, the themes otherwise).
    private var openingPage: ReaderLegendPage {
        let remembered = ReaderLegendPage(rawValue: lastPage)
        // The Signs page is never on or off (the signs are printed in every text), so it comes back
        // only as the side last looked at.
        if remembered == .signs { return .signs }
        if tajweedApplies && themesApply { return remembered ?? .tajweed }
        if themesApply { return .themes }
        if tajweedApplies { return .tajweed }
        return tajweedPossible ? .tajweed : .themes
    }

    /// The first few rows of whichever legend applies right now: the seven theme meanings, the
    /// displayed riwayah's own printed color code when one is bundled, or the Hafs tajweed rules.
    /// (color, name, subtitle).
    private var quickPeekEntries: [(color: Color, title: String, subtitle: String)] {
        if openingPage == .themes {
            return ThemeWashColor.allCases.map { ($0.color, $0.meaning, $0.name.capitalized) }
        }
        if let tag = settings.riwayahTajweedPackTag {
            return QiraahTajweedStore.shared.legend(for: tag).prefix(6).map {
                ($0.color, $0.english.localizedDisplay, $0.arabic)
            }
        }
        // The Legend's own first tiles, by the names they have there.
        return (LegendKeySection.hafs.first?.keys ?? []).prefix(6).map { ($0.color.color, $0.name, $0.brief) }
    }

    @ViewBuilder
    private var quickPeekCard: some View {
        if openingPage == .signs {
            signsPeekCard
        } else if colorsOff {
            // Nothing on the page to peek at: say so, and where the switches are.
            VStack(alignment: .leading, spacing: 6) {
                Text("Colors are off")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("Tap Legend to turn on tajweed colors or theme highlights")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 260, alignment: .leading)
            .padding(14)
        } else {
            quickPeekEntriesCard
        }
    }

    /// The first few stop signs, glyph and name, when the Signs page is the one that would open.
    private var signsPeekCard: some View {
        let quranFace = settings.quranDisplayUsesCustomArabicFace
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(StopSignInfo.all.prefix(6)) { sign in
                HStack(spacing: 10) {
                    Text(sign.symbol)
                        .font(quranFace ? Font.arabic(settings.quranDisplayFontName, size: 15) : .caption.weight(.semibold))
                        .arabicFontDesign(custom: quranFace)
                        .foregroundStyle(settings.accentColor.color)
                        .lineLimit(1)
                        .frame(width: 34)

                    Text(sign.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                }
            }

            Text("Tap Legend for the full guide")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(14)
    }

    private var quickPeekEntriesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(quickPeekEntries.enumerated()), id: \.offset) { _, entry in
                HStack(spacing: 10) {
                    Circle()
                        .fill(entry.color)
                        .frame(width: 10, height: 10)

                    Text(entry.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text(entry.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Text("Tap Legend for the full guide")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(14)
    }

    /// The five colors in a ring, grey with the colors off: the same dots, saying there is nothing to read.
    private var face: some View {
        ZStack {
            ForEach(Array([Color.red, .orange, .yellow, .green, .blue].enumerated()), id: \.offset) { index, item in
                let angle = Double(index) / 5 * 2 * .pi - .pi / 2
                Circle()
                    .fill(colorsOff ? Color.secondary.opacity(0.55) : item)
                    .frame(width: 7, height: 7)
                    .offset(x: cos(angle) * 7.5, y: sin(angle) * 7.5)
            }
        }
        .frame(width: 24, height: 24)
        .animation(.easeInOut(duration: 0.2), value: colorsOff)
        .contentShape(Rectangle())
    }

    var body: some View {
        Button {
            settings.hapticFeedback()
            showingSheet = true
        } label: {
            face
        }
        // The hold ahead of the button, not beside it: beside it, lifting the finger was a tap as well, and the
        // full sheet opened over the peek.
        .highPriorityGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in
            settings.hapticFeedback()
            showingQuickPeek = true
        })
        // The dots' state in words, for VoiceOver: grey alone must not carry it.
        .accessibilityLabel(colorsOff ? "Legend, colors off" : "Legend")
        .accessibilityHint(colorsOff ? "Turns on tajweed colors or theme highlights" : "Explains the colors on the page")
        .accessibilityIdentifier("readerLegend")
        .popover(isPresented: $showingQuickPeek) {
            if #available(iOS 16.4, *) {
                quickPeekCard
                    .presentationCompactAdaptation(.popover)
            } else {
                // Pre-16.4 a popover adapts to a sheet on iPhone anyway - give it a sensible height.
                quickPeekCard
                    .smallMediumSheetPresentation()
            }
        }
        #if DEBUG
        // "-openReaderLegend": the legend sheet a beat after the reader appears, so the compact
        // tajweed page can be screenshotted headlessly (taps are not scriptable on the simulator).
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-openReaderLegend") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showingSheet = true }
        }
        #endif
        .sheet(isPresented: $showingSheet, onDismiss: openPendingAyah) {
            // The tajweed and Signs pages are one screen of tiles each (2026-11-17): the sheet opens
            // at full height so the whole grid is up at once, where the medium detent would cut it in
            // half. On every page since 2026-11-18: opened on Themes it stood at half height, and the
            // picker then led to the two tile pages squeezed into that half.
            ReaderLegendSheet(initialPage: openingPage, surahID: surahID) { surahID, ayahID in
                pendingAyah = (surahID, ayahID)
            }
            .smallMediumSheetPresentation(startLarge: true)
        }
    }

    /// Runs when the sheet has finished dismissing: nothing asked for (the sheet was closed or
    /// swiped away) means nothing to do.
    private func openPendingAyah() {
        guard let target = pendingAyah else { return }
        pendingAyah = nil
        onOpenAyah(target.surahID, target.ayahID)
    }
}

/// The legend sheet: the tajweed legend, the theme legend and the stop signs behind one segmented
/// picker in the bar.
///
/// The bar is the SHEET's, and the same on all three pages (2026-11-18): close, the picker, and the
/// Compact / Detailed switch. Each page used to bring its own trailing button, and Themes has none,
/// so picking Themes took the button away and the bar laid the picker out again 16 points to the
/// right, under the finger that had just tapped it; picking another page slid it back (Abu: "when I
/// switch between tajweed, themes and signs it has a weird glitch"). All three have the switch since
/// 2026-12-21 (Abu: "Consistency between all 3"), and take it from here.
private struct ReaderLegendSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    @State private var page: ReaderLegendPage
    @AppStorage("readerLegendPage") private var lastPage = ReaderLegendPage.tajweed.rawValue
    /// Each page's Compact / Detailed switch. Kept here, so a page comes back the way it was
    /// left when the picker returns to it; every open of the sheet starts all three on their tiles.
    @State private var tajweedDetailed = false
    @State private var signsDetailed = false
    @State private var themesDetailed = false
    private let surahID: Int
    /// Records an ayah the Themes page asked to read (surah, ayah). The presenter opens it once this
    /// sheet has gone (`ReaderLegendMenu.pendingAyah`).
    private let onOpenAyah: (Int, Int) -> Void

    /// The pages built so far: the one the sheet opened on, then the other two a beat after it is up.
    /// They are kept, not rebuilt. A switch used to build the new page under the finger, so the
    /// picker's pill had slid across and sat there ~130 ms before the page cut over in one frame, the
    /// trailing button and its glass with it (frame capture, Abu 2026-11-30: "still glitched and is
    /// chopped"). Now every page waits behind the shown one and a switch is a short fade.
    @State private var mounted: Set<ReaderLegendPage>

    init(initialPage: ReaderLegendPage, surahID: Int, onOpenAyah: @escaping (Int, Int) -> Void) {
        self.surahID = surahID
        _page = State(initialValue: initialPage)
        _mounted = State(initialValue: [initialPage])
        self.onOpenAyah = onOpenAyah
    }

    /// The switch of the page on screen.
    private var pageDetailed: Binding<Bool> {
        switch page {
        case .tajweed: return $tajweedDetailed
        case .signs: return $signsDetailed
        case .themes: return $themesDetailed
        }
    }

    var body: some View {
        SheetNavigationContainer {
            ZStack {
                ForEach(ReaderLegendPage.allCases, id: \.self) { candidate in
                    if mounted.contains(candidate) {
                        let shown = candidate == page
                        pageView(candidate)
                            .opacity(shown ? 1 : 0)
                            .allowsHitTesting(shown)
                            .environment(\.cardControlsReachable, shown)
                            .accessibilityHidden(!shown)
                            .zIndex(shown ? 1 : 0)
                    }
                }
            }
            // The fade is the pages' alone: the picker's binding stays plain, or its segmented
            // indicator bounces (memory "picker-no-animated-binding").
            .animation(.easeInOut(duration: 0.2), value: page)
            .task {
                // Once the sheet has finished rising, so building them never slows the open.
                try? await Task.sleep(nanoseconds: 450_000_000)
                mounted = Set(ReaderLegendPage.allCases)
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    // Never an animated binding: the segmented indicator bounces under one.
                    Picker("Legend", selection: $page) {
                        Text("Tajweed").tag(ReaderLegendPage.tajweed)
                        Text("Signs").tag(ReaderLegendPage.signs)
                        Text("Themes").tag(ReaderLegendPage.themes)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 280)
                }
            }
            // One button for the three pages, so the bar's layout never changes between them.
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LegendModeButton(showsDetailed: pageDetailed.wrappedValue, toggle: pageDetailed)
                }
            }
            .sheetDismissToolbar()
        }
        .onChange(of: page) { newPage in
            settings.hapticFeedback()
            lastPage = newPage.rawValue
        }
    }

    @ViewBuilder
    private func pageView(_ page: ReaderLegendPage) -> some View {
        switch page {
        case .tajweed:
            TajweedLegendView(showsDismissButton: false, detailed: $tajweedDetailed)
        case .themes:
            ThemeHighlightsView(legendSurahID: surahID, detailed: $themesDetailed) { surahID, ayahID in
                // The reader is under this sheet: the ayah is recorded, the sheet closes, and
                // the reader turns to it once the sheet has gone.
                onOpenAyah(surahID, ayahID)
                presentationMode.wrappedValue.dismiss()
            }
        case .signs:
            QuranStopSignsLegendView(detailed: $signsDetailed)
        }
    }
}

// MARK: - Page mode

/// A mushaf page: every ayah printed on absolute page `page`, grouped into runs by surah so a page that
/// straddles a surah boundary can draw a divider where the surah changes.
#endif

#Preview("Surah - list reader (Al-Fatihah)") {
    AlIslamPreviewContainer {
        SurahView(surah: AlIslamPreviewData.surah)
    }
}

#if DEBUG
/// A long surah rather than Al-Fatihah's seven ayahs: Al-Kahf (18) has 110, so the preview exercises
/// the row recycling, the juz change mid-surah and the ayah numbering at three digits - none of which
/// a seven-ayah surah shows. Real data from `QuranData.shared`, not a stub.
#Preview("Surah - long surah (Al-Kahf, 110 ayahs)") {
    AlIslamPreviewContainer {
        SurahView(surah: AlIslamPreviewData.quranData.quran.first(where: { $0.id == 18 })
                  ?? AlIslamPreviewData.surah)
    }
}

/// PAGE MODE.
#Preview("Surah - page mode") {
    AlIslamPreviewData.seedPersisted("quranPageMode", true)
    return AlIslamPreviewContainer {
        SurahView(surah: AlIslamPreviewData.quranData.quran.first(where: { $0.id == 18 })
                  ?? AlIslamPreviewData.surah)
            .onDisappear { AlIslamPreviewData.restoreSeededDefaults() }
    }
}

/// The reader with playback live, so the Now Playing bar is mounted in its bottom inset above the
/// reader's own controls - the stacking the inset-order fix is about, in the view that gets it right.
#Preview("Surah - with the player mounted") {
    AlIslamPreviewData.seedPersisted("quranPageMode", false)
    let surah = AlIslamPreviewData.quranData.quran.first(where: { $0.id == 36 })
        ?? AlIslamPreviewData.surah
    QuranPlayer.shared.nowPlaying.previewSeed { snapshot in
        snapshot.isPlaying = true
        snapshot.currentSurahNumber = surah.id
        snapshot.currentAyahNumber = 3
        snapshot.isPlayingSurah = true
        snapshot.nowPlayingTitle = "\(surah.nameTransliteration) \(surah.id):3"
        snapshot.nowPlayingReciter = "Mishary Rashid Alafasy"
    }
    PlaybackVisibility.shared.update(live: true)
    return AlIslamPreviewContainer {
        SurahView(surah: surah)
            .onDisappear { AlIslamPreviewData.restoreSeededDefaults() }
    }
}
#endif

/// The ayahs the reading list shows under a search, nil while nothing narrows it, and how many matches this surah
/// holds, for the scope switch. A reference the list writes while it is built, without invalidating the view (see
/// `SurahView.listedSearchResults`).
final class ListedAyahs {
    var refs: [HighlightedAyahRef]?
    /// The words' own matches in the order they are listed, for the search bar's arrows.
    var matches: [HighlightedAyahRef]?
    var inSurah: Int?
}

/// The ayahs on the mushaf page (or spread) on screen, which the page reader reports as it turns
/// (`SurahPageReader.onScreenAyahs`): a reference, so a turn writes it without invalidating the view
/// (the anchor's write right after it re-renders the host anyway).
final class OnScreenAyahRefs {
    var refs: [HighlightedAyahRef] = []

    /// How long a page stays before it counts as read.
    static let rest: TimeInterval = 4
    private var resting: DispatchWorkItem?

    /// Hands `read` the ayahs on screen once they have been there for `rest`; another page, or leaving, starts over.
    func whenRested(_ read: @escaping ([HighlightedAyahRef]) -> Void) {
        resting?.cancel()
        guard !refs.isEmpty else { return }
        let page = refs
        let work = DispatchWorkItem { read(page) }
        resting = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.rest, execute: work)
    }

    func leave() {
        resting?.cancel()
        resting = nil
    }
}

/// A Bool the view can write from a scroll callback without invalidating itself (see `SurahView`).
/// See `SurahView.followDebt`.
final class ReaderFollowDebt {
    var owed = false
}

final class TouchFlag {
    var value: Bool {
        get { reported || listIsHeld }
        set {
            if newValue && !reported { touches += 1 }
            reported = newValue
        }
    }
    private var reported = false
    #if os(iOS)
    /// iOS 16 and 17 report no scroll phase (`trackUserScrollTouch`), so the list itself is asked (2026-12-26):
    /// a recitation pulled the page to its next ayah under a finger that was reading another.
    weak var list: UIScrollView?
    private var listIsHeld: Bool { list.map { $0.isTracking || $0.isDragging || $0.isDecelerating } ?? false }
    #else
    private var listIsHeld: Bool { false }
    #endif
    /// How many times the finger has come down on the list. A landing still checking itself
    /// (`scrollToAyah`) stops the moment this moves: the reader's own scroll always wins.
    private(set) var touches = 0
    var binding: Binding<Bool> { Binding(get: { self.value }, set: { self.value = $0 }) }
}

/// Which landing the list reader is on, so a landing still checking itself (`scrollToAyah`) stands
/// down when a newer one starts. A reference box like `TouchFlag`: nothing renders from it.
final class ListLandingGeneration {
    var value = 0
}

/// `.titleAndIcon` or `.iconOnly`, chosen per layout pass by the page bar's `ViewThatFits`.
/// The question before the reader goes back to Hafs: the phone's card and the watch's row ask the same one.
private struct ConvertToHafsDialog: ViewModifier {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.confirmationDialog("Convert Qiraah to Hafs an Asim?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Convert to Hafs") {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut) {
                    Settings.shared.displayQiraah = Settings.Riwayah.hafsTag
                }
            }

            Button("Cancel", role: .cancel) {}
        }
    }
}
