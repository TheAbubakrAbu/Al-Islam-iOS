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
        if stamp != settings.quranTranslationStamp {
            stamp = settings.quranTranslationStamp
            blobs = [:]
        }
        let key = (surahID * 1000 + ayah.id) * 2 + (translation ? 1 : 0)
        if let hit = blobs[key] { return hit }
        let other = translation ? settings.otherMeaning(surah: surahID, ayah: ayah.id) : nil
        let blob = translation
            ? settings.cleanSearch(ayah.textEnglishSaheeh) + " " + settings.cleanSearch(ayah.textEnglishMustafa)
                + (other.map { " " + settings.cleanSearch(QuranTranslationText.withoutNoteMarks($0.text)) } ?? "")
            : settings.transliterationSearchLanes(ayah.textTransliteration)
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

/// What the place bar's wheel jumps to.
enum ReaderJumpTarget { case page, juz }

/// Where a reader's place stands: a pill in the bottom row, or a strip under the title when the search field has the
/// row (`Settings.readerSearchOnTop`). A phone held sideways has the pill either way: its page has no height to give.
enum ReaderPlaceStyle { case strip, pill }

/// The page and how much of the surah is read, the juz and how much of it is, and the qiraah as a third part
/// when another one is being read or comparison is on. Both readers have it in the same place, so their bars are
/// alike (Abu, 2026-12-23: "it would be nice if list and page finally have the same look"). Each part opens
/// something, so each wears the accent ("Should we not use color for the top for page juz and qiraah?").
struct ReaderPlaceBar<Qiraah: View>: View {
    let style: ReaderPlaceStyle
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

    /// The strip's height: slim enough for the page under it. Its parts take a touch 7 pt past it either way.
    static var stripHeight: CGFloat { 30 }

    private enum Captions { case full, short, none }

    var body: some View {
        // "5 of 48 in surah", or "5 of 48" in every part when one of them has no room for the longer one.
        ViewThatFits(in: .horizontal) {
            parts(.full)
            parts(.short)
            parts(.none)
        }
        .frame(height: style == .strip ? Self.stripHeight : 50)
        .frame(maxWidth: .infinity)
        .conditionalGlassEffect(rectangle: style == .pill)
        // Bar chrome, as the title pill is.
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
    }

    private func parts(_ captions: Captions) -> some View {
        // Three parts in the pill are as wide as their words need: a riwayah's name can be twice a juz.
        PlaceParts(even: style == .pill && !showsQiraah) {
            part(.page, alignment: .leading,
                 title: place.lastPage.map { String(localized: "Pages \(place.page)–\($0)") } ?? String(localized: "Page \(place.page)"),
                 caption: captions == .none ? nil
                    : captions == .short ? String(localized: "\(place.pageInSurah) of \(place.surahPages)")
                    : String(localized: "\(place.pageInSurah) of \(place.surahPages) in sūrah"),
                 ring: place.surahFraction.map { CGFloat($0) } ?? Self.fraction(place.pageInSurah, of: place.surahPages),
                 spoken: spokenPage + ". " + String(localized: "Surah page \(place.pageInSurah) of \(place.surahPages)"))
            part(.juz, alignment: showsQiraah ? .center : .trailing,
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
        .padding(.horizontal, style == .strip ? 6 : 0)
    }

    private static func fraction(_ position: Int, of total: Int) -> CGFloat {
        total > 0 ? CGFloat(position) / CGFloat(total) : 0
    }

    /// Between the pill's equal parts. The strip's stand apart by the air between them.
    @ViewBuilder
    private var divider: some View {
        if style == .pill {
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 1, height: 26)
        }
    }

    private func part(_ target: ReaderJumpTarget, alignment: Alignment, title: String, caption: String?,
                      ring: CGFloat, spoken: String) -> some View {
        Button {
            settings.hapticFeedback()
            onTap(target)
        } label: {
            ReaderPlaceLabel(style: style, alignment: alignment, title: title, caption: caption, ring: ring,
                             opens: style == .strip || !showsQiraah)
            .background(open == target ? Color.secondary.opacity(0.18) : .clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .modifier(PlaceTouch(style: style))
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

/// One part of a reader's place: a name beside a quieter line in the strip, over it in the pill, with a small ring
/// for how far it has got (Abu, 2026-12-23: "tiny progress views for surha and juz").
struct ReaderPlaceLabel: View {
    let style: ReaderPlaceStyle
    var alignment: Alignment = .center
    let title: String
    var caption: String?
    var ring: CGFloat?
    /// Two small chevrons after the name: it opens a wheel or a menu.
    var opens = true

    private var tint: Color { Settings.shared.accentColor.color }

    var body: some View {
        Group {
            switch style {
            case .strip:
                HStack(spacing: 5) {
                    name(.footnote.weight(.semibold), chevron: 8)
                    if let caption {
                        HStack(spacing: 4) {
                            meter(9)
                            Text(verbatim: caption.localizedDigits)
                                .font(.footnote)
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            case .pill:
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
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: style == .strip ? alignment : .center)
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

/// The strip is 30 pt tall and its touch 44: the label reaches past it, and the reach is taken back out of the row.
struct PlaceTouch: ViewModifier {
    let style: ReaderPlaceStyle

    func body(content: Content) -> some View {
        let reach: CGFloat = style == .strip ? 7 : 0
        content
            .padding(.vertical, reach)
            .contentShape(Rectangle())
            .padding(.vertical, -reach)
    }
}

/// Children across one row: at one width (`even`), or each at its own with the spare room shared out. It asks for
/// what it needs at its own size, so `ViewThatFits` judges an even row by the part that needs the most.
private struct PlaceParts: Layout {
    let even: Bool

    private func ideals(_ subviews: Subviews, height: CGFloat?) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: height)).width }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = ideals(subviews, height: proposal.height)
        let ideal = even ? (widths.max() ?? 0) * CGFloat(subviews.count) : widths.reduce(0, +)
        let height = proposal.height
            ?? subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: nil)).height }.max() ?? 0
        guard let width = proposal.width, width.isFinite else { return CGSize(width: ideal, height: height) }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let widths = ideals(subviews, height: bounds.height)
        let spare = (bounds.width - widths.reduce(0, +)) / CGFloat(subviews.count)
        var x = bounds.minX
        for (index, part) in subviews.enumerated() {
            let width = even ? bounds.width / CGFloat(subviews.count) : max(widths[index] + spare, 0)
            part.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }
}

/// The page and juz wheel both readers open from their place (`ReaderPlaceBar`), with a keyboard button for typing the number.
struct ReaderJumpWheel: View {
    let target: ReaderJumpTarget
    let pageRows: Int
    /// The page a row of the wheel stands for.
    let pageNumber: (Int) -> Int
    let juzList: [Int]
    @Binding var pageSelection: Int
    @Binding var juzSelection: Int
    @Binding var typedText: String
    @Binding var showsTyped: Bool
    /// Where it grows out of: the row it stands over, or the strip it hangs under.
    var from: UnitPoint = .bottom
    let cancel: () -> Void
    let go: () -> Void
    let goTyped: () -> Void

    private let settings = Settings.shared

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    settings.hapticFeedback()
                    cancel()
                } label: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Cancel")
                .accessibilityIdentifier("jumpWheelCancel")

                Spacer()

                Text(target == .page ? "Go to Page" : "Go to Juz")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    settings.hapticFeedback()
                    typedText = ""
                    showsTyped = true
                } label: {
                    Image(systemName: "keyboard")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(settings.accentColor.accent2)
                }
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
                .padding(.trailing, 14)

                Button {
                    settings.hapticFeedback()
                    go()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(settings.accentColor.accent2)
                }
                .accessibilityLabel("Go")
                .accessibilityIdentifier("jumpWheelGo")
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            Group {
                switch target {
                case .page:
                    Picker("Page", selection: $pageSelection) {
                        // A plain range, not `Array(...)`: materializing a 604-element array on every
                        // picker render was pure allocation waste.
                        ForEach(0..<pageRows, id: \.self) { i in
                            Text("Page \(pageNumber(i))").tag(i)
                        }
                    }
                case .juz:
                    Picker("Juz", selection: $juzSelection) {
                        ForEach(juzList, id: \.self) { juz in
                            Text("Juz \(juz)").tag(juz)
                        }
                    }
                }
            }
            .labelsHidden()
            .pickerStyle(.wheel)
            .frame(height: 110)
            .clipped()
        }
        .frame(maxWidth: .infinity)
        .conditionalGlassEffect(rectangle: true)
        .transition(.scale(scale: 0.92, anchor: from).combined(with: .opacity))
    }
}

/// The list reader's wheel: its own choices, seeded from where the list stands, so turning it re-renders
/// nothing but itself.
private struct ReaderListJump: View {
    let target: ReaderJumpTarget
    let from: UnitPoint
    let close: () -> Void
    let goToPage: (Int) -> Void
    let goToJuz: (Int) -> Void
    @State private var pageSelection: Int
    @State private var juzSelection: Int
    @State private var typedText = ""
    @State private var showsTyped = false

    init(target: ReaderJumpTarget, from: UnitPoint, place: ReaderPlace?, close: @escaping () -> Void,
         goToPage: @escaping (Int) -> Void, goToJuz: @escaping (Int) -> Void) {
        self.target = target
        self.from = from
        self.close = close
        self.goToPage = goToPage
        self.goToJuz = goToJuz
        _pageSelection = State(initialValue: (place?.page ?? 1) - 1)
        _juzSelection = State(initialValue: place?.juz ?? 1)
    }

    var body: some View {
        ReaderJumpWheel(target: target, pageRows: MushafPagination.madinahPages, pageNumber: { $0 + 1 },
                        juzList: Array(1...30), pageSelection: $pageSelection, juzSelection: $juzSelection,
                        typedText: $typedText, showsTyped: $showsTyped, from: from, cancel: close) {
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

#if os(iOS)
private extension View {
    /// The list's bar under the title, with a ground of its own that blends with the title's. As a plain inset the
    /// strip stood on the rows, and a page's divider, which rests right there whenever a page opens, showed cut in
    /// half over the strip and through it (2026-12-23).
    /// Not iOS 26's `safeAreaBar`: this strip's plain buttons went dead under it, and only a tap showed it
    /// (2026-12-23, `testListReaderPlaceAndSearch`). The search tabs' glass filter buttons do work in one.
    func readerTopBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            bar().background(.ultraThinMaterial, ignoresSafeAreaEdges: [])
        }
    }
}
#endif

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
    /// Compact height (a phone in landscape): the title pill drops to one line (`surahTitleLabel`).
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
    #endif
    /// True while the page reader is folded (its chevron). The reader owns the fold; this view owns the
    /// navigation bar, so the reader mirrors its intent out here and the top bar goes with the rest of the
    /// chrome (Abu, 2026-10-05: "it gets rid of the top bar and the liquid glass tab bar"). Page mode only.
    @State private var pageChromeCollapsed = false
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
    @State private var listedSearchResults = ListedAyahIDs()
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
    @State private var showBulkRespectAlert = false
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
    /// Root, in this surah (Abu, 2026-12-21: Word or Root at the top of every Quran search): the
    /// ayahs holding a word of the typed word's root, each with the words that answered by their
    /// place in the ayah (`Outcome.rowWords`), so a row lights them where they stand. Nil until
    /// the first answer lands, and whenever the search is by the word.
    @State private var rootRowWords: [Int: [Int]]?

    /// What this search asks the root engine, as one value for `.task(id:)`.
    private struct SurahRootAsk: Equatable {
        let surah: Int
        /// The typed Arabic words; empty when there is nothing to ask.
        let words: String
        let byRoot: Bool
        let anyWord: Bool
        let without: String
        let riwayah: String
    }

    private var surahRootAsk: SurahRootAsk {
        let compiled = searchFilters.compile(searchText)
        let words = compiled.root ?? (compiled.semantic.containsArabicLetters ? compiled.semantic : "")
        return SurahRootAsk(surah: surah.id, words: words, byRoot: compiled.root != nil,
                            anyWord: searchFilters.combine == .anyWord, without: searchFilters.excluded,
                            riwayah: settings.displayQiraahForArabic ?? "")
    }

    /// Lands the roots of what was typed, and under Root this surah's rows of them. Debounced like
    /// the tab's own search; a newer ask cancels this one (`.task(id:)`).
    @MainActor
    private func landSurahRoots(_ ask: SurahRootAsk) async {
        guard !ask.words.isEmpty else {
            if searchRoots != nil { searchRoots = nil }
            if rootRowWords != nil { rootRowWords = nil }
            return
        }
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard !Task.isCancelled else { return }
        if ask.byRoot {
            let answer = await ReaderQuranSearch.roots(ask.words, filters: searchFilters, surah: ask.surah)
            guard !Task.isCancelled, let answer, ask == surahRootAsk else { return }
            var rows: [Int: [Int]] = [:]
            for hit in answer.hits where hit.surah == ask.surah { rows[hit.ayah] = answer.rowWords[hit.id] ?? [] }
            searchRoots = answer
            rootRowWords = rows
        } else {
            let known = await ReaderQuranSearch.typedRoots(ask.words)
            guard !Task.isCancelled, ask == surahRootAsk else { return }
            searchRoots = known
            rootRowWords = nil
        }
    }

    /// The roots of the text now in the field, or nil while the answer in hand is for another text.
    private var knownSearchRoots: QuranRankedSearch.Outcome? {
        guard let known = searchRoots, known.asked == surahRootAsk.words else { return nil }
        return known
    }

    /// The words a Root row lights, by place; none for a search by the word.
    private func rootWords(for ayahID: Int) -> [Int] {
        guard searchFilters.byRoot, !searchText.isEmpty else { return [] }
        return rootRowWords?[ayahID] ?? []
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
                    return (ayah: ref.ayah, score: result.score)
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
    @State private var showingLanguagesSheet = false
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
    /// to its beta transcription - the reader-menu twin of `BetaTextConsentCard`.
    @State private var confirmBetaTextSwitch = false
    @State private var isAyahSearchFocused = false
    @State private var dividerInfo: DividerInfo? = nil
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

    private struct DividerInfo: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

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
        #if os(iOS)
        // The Revision plan counts an ayah of its set as revised when it is read, in EVERY sort mode
        // (a reader revising is rarely in Khatm mode) and whatever the Automatic Khatm Completion
        // switch says: that switch is the khatm's, and the planner's footer promises the count for
        // any reading in the app. A no-op without a plan. iOS only: the plan lives in
        // QuranRevisionPlan.swift, which the watch does not compile.
        settings.noteRevisionAyahRead(surah: surah.id, ayah: ayahID)
        #endif
        guard settings.automaticKhatmCompletion, settings.quranSortMode == .khatm else { return }
        settings.markKhatmAyahComplete(surah: surah.id, ayah: ayahID)
    }

    private var shouldShowKhatmProgress: Bool {
        settings.quranSortMode == .khatm && !isSearchingAyahs
    }

    private var khatmCompletedAyahCount: Int {
        settings.khatmCompletedCount(for: surah)
    }

    private var khatmCompletionPercent: Int {
        guard surah.numberOfAyahs > 0 else { return 0 }
        return Int((Double(khatmCompletedAyahCount) / Double(surah.numberOfAyahs) * 100).rounded())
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
        if settings.defaultView {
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

    private func boundaryDividerInfo(for model: BoundaryDividerModel) -> DividerInfo {
        let title: String
        var message: String

        switch model.style {
        case .allGreen:
            title = String(localized: "Highlighted divider")
            message = String(localized: "\(localizedDividerLabel(model.text))\n\nThis divider is highlighted because it marks a surah start or end. It is mostly a visual marker, not a page or juz change.")
        case .allSecondary:
            title = String(localized: "Surah boundary")
            message = String(localized: "\(localizedDividerLabel(model.text))\n\nGray means the page and juz do not change here. It is mainly showing a surah start or end.")
        case .pageAccentJuzSecondary:
            title = String(localized: "Page boundary")
            message = String(localized: "\(localizedDividerLabel(model.text))\n\nThe color change means the page changes here. The juz stays the same.")
        case .allAccent:
            title = String(localized: "Page and juz boundary")
            message = String(localized: "\(localizedDividerLabel(model.text))\n\nThe color change means both the page and the juz change here.")
        }

        // Same-surah page dividers annotate the absolute page with its position within this surah,
        // e.g. "Page 102 (3)". Translate the bare "(N)" into its plain meaning: the Nth page of this surah.
        if let relative = pageWithinSurah(fromSegment: model.pageSegment) {
            message += String(localized: "\n\n(\(relative)) means you're on the \(ordinal(relative)) page of this surah.")
        }

        return DividerInfo(title: title, message: message)
    }

    /// Pull the "(N)" position-within-surah value out of a page segment like "Page 102 (3)".
    private func pageWithinSurah(fromSegment segment: String) -> Int? {
        guard let open = segment.firstIndex(of: "("),
              let close = segment.firstIndex(of: ")"),
              open < close else { return nil }
        let inner = segment[segment.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
        return Int(inner)
    }

    /// "1st", "2nd", "3rd", "5th"… for short, human divider text.
    private func ordinal(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: n)) ?? String(localized: "\(n)th")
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
        let referenceParts = trimmed.split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }
        if referenceParts.count == 2,
           let surahPart = Int(referenceParts[0]) ?? arabicToEnglishNumber(referenceParts[0]),
           let ayahPart = Int(referenceParts[1]) ?? arabicToEnglishNumber(referenceParts[1]),
           surahPart == surah.id, ayahPart >= 1 {
            return ayahPart
        }

        return nil
    }

    /// The operator grammar lives in `QuranBooleanQuery` (one parser for the whole-Quran scan, this
    /// search and page mode's find bar); this only hands it the ayah's letter-for-letter sources.
    private func matchesBooleanAyahSearch(ayah: Ayah, haystack: String, query: QuranBooleanQuery) -> Bool {
        query.matches(
            haystack: haystack,
            tokens: QuranBooleanQuery.tokens(of: haystack),
            // The reader's blob carries the silent-letter folds itself (`preparedSearchCache`).
            silent: haystack,
            hamzaLanes: {
                Settings.HamzaPrecisionFilter.corpusLanes(
                    for: [ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)])
            },
            tashkeel: { QuranBooleanQuery.tashkeelBlob(ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)) },
            exactEnglish: {
                QuranBooleanQuery.exactPhraseBlob([ayah.textTransliteration, LatinSpelling.recited(ayah.textTransliteration), ayah.textEnglishSaheeh, ayah.textEnglishMustafa].joined(separator: " "))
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
            var parts = [
                rawArabic,
                ayah.textCleanArabic(for: displayQiraah, surahID: surahID),
                settings.transliterationSearchLanes(ayah.textTransliteration),
                ayah.textEnglishSaheeh,
                ayah.textEnglishMustafa,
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
    static let headerRowAnchorID = "surah-list-header-row"

    /// The topmost row the list is currently rendering - the conditions mirror, in order, the sections
    /// laid out at the top of `ayahListScreen`.
    private var surahListTopTargetID: String {
        if shouldShowKhatmProgress { return Self.khatmTopAnchorID }
        if !settings.isHafsDisplay { return Self.qiraahTopAnchorID }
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

                let meaning = settings.oneMeaning(of: ayah, surah: surah.id).text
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
        return JumpIndexItem.numberedStops(ayahs.map(\.id)) { String(localized: "Ayah \(ayahs[$0].id)") }
    }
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
            if searchText.isEmpty, !typed.isEmpty { placeBeforeSearch = currentReadingAyahID() }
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

    private func surahScopedAyahs(_ ayahs: [Ayah]) -> [SurahScopedAyah] {
        let surah = self.surah
        return ayahs.map { SurahScopedAyah(key: surah.ayahKey($0.id), ayah: $0) }
    }

    #if os(iOS)
    /// The head of a search's matches, right over them: what they are, Compact and how many. Until
    /// 2026-12-14 the switch and the count stood at the top of the list, with the basmalah, Ask AI and the
    /// AI matches between them and the rows they speak for.
    private func matchesHeader(count: Int) -> some View {
        Section(header: SectionPillHeader(title: String(localized: "MATCHING AYAHS"), count: count,
                                          countText: SearchResultCount.text(count, .ayah),
                                          compactToggle: count == 0 ? nil : $compactRows)) {
            if count == 0 {
                EmptyStateView(surahAIHits.isEmpty ? "No ayahs match your search." : "No keyword matches. See the AI results above.",
                               symbol: "text.magnifyingglass", size: surahAIHits.isEmpty ? .page : .row)
                ExactLettersOffRow(isOn: $searchFilters.exactLetters, searchesQuran: true)
            }
        }
        .padding(.bottom, count == 0 ? 0 : -12)
    }

    /// The matches with Compact on: the Quran tab's own search rows, in one card (Abu, 2026-12-14: "theres
    /// so many i can just make it compact and it would be like im searching in quran view cause thats
    /// better"). From 2026-11-30 until then they were the reading rows, shrunk, a card each.
    private func compactResults(_ ayahs: [Ayah]) -> some View {
        let favorites = Set(settings.favoriteSurahs)
        let bookmarks = Set(settings.bookmarkedAyahs.map(\.id))
        return Section {
            ForEach(surahScopedAyahs(ayahs), id: \.key) { entry in
                compactResultRow(entry.ayah, favorites: favorites, bookmarks: bookmarks)
            }
        }
    }

    /// One of them, with the reading row's behaviour: a tap ends the search on that ayah, and in select
    /// mode picks it, where a hold selects the run up to it.
    private func compactResultRow(_ ayah: Ayah, favorites: Set<Int>, bookmarks: Set<String>) -> some View {
        AyahSearchRow(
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
                selection: isSelectingAyahs ? isSelectedAyah(ayah.id) : nil,
                scrollDown: { withAnimation { scrollDown = ayah.id } },
                share: { presentRowSheet(.secondary(.share), surah: surah, ayah: ayah) },
                toggleSelection: { toggleSelection(surahID: surah.id, ayahID: ayah.id) }
            ),
            // A Root row lights its own words by place, as the tab's does.
            litWords: rootWords(for: ayah.id).isEmpty ? nil : rootWords(for: ayah.id)
        )
        .equatable()
        .onTapGesture {
            settings.hapticFeedback()
            if isSelectingAyahs {
                withAnimation(.easeInOut(duration: 0.1)) { toggleSelection(surahID: surah.id, ayahID: ayah.id) }
            } else {
                withAnimation { scrollDown = ayah.id }
            }
        }
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.1)) { extendSelection(surahID: surah.id, ayahID: ayah.id) }
            },
            including: isSelectingAyahs ? .all : .subviews
        )
        .rowWash(ayahWash(ayah.id))
    }
    #endif

    /// The row itself, built in its own function: inside the List's expression the twenty-argument
    /// `AyahRow` init tipped the type-checker over its budget ("unable to type-check this expression
    /// in reasonable time"), and every added input made it worse.
    @ViewBuilder
    private func ayahRowGroup(_ ayah: Ayah, lastListened: LastListenedAyah?) -> some View {
                        let _ = RenderCounter.hit("built.ayahRow")
                        #if os(iOS)
                        Section {
                            AyahRow(
                                surah: surah,
                                ayah: ayah,
                                renderSettingsSignature: ayahRowRenderSettingsSignature,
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
                                isLastListened: lastListened?.surahNumber == surah.id && lastListened?.ayahNumber == ayah.id,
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
                            renderSettingsSignature: ayahRowRenderSettingsSignature,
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
        highlightedAyah?.surahID == surah.id && highlightedAyah?.ayahID == ayahID
    }

    // Three of the row's inputs as plain calls: inline, the twenty-argument `AyahRow` init tipped
    // the type-checker over its budget ("unable to type-check this expression in reasonable time").
    private func isPlayingAyah(_ ayahID: Int) -> Bool {
        if nowPlaying.currentSurahNumber == surah.id && nowPlaying.currentAyahNumber == ayahID { return true }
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
        let lastListened = settings.lastListenedAyah
        return lastListened?.surahNumber == surah.id && lastListened?.ayahNumber == ayahID
    }

    #if os(iOS)
    private func themeWash(for ayahID: Int) -> ThemeWashColor? {
        themeHighlights.wash(surah: surah.id, ayah: ayahID)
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
            colorScheme: colorScheme,
            accent: settings.accentColor.color,
            defaultView: settings.defaultView,
            themeGround: appearance.themeRowBackground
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

    /// The page label as shown on a divider. The persistent floating OVERLAY keeps the full "(relative/total)"
    /// - it's the reader's "where am I in this surah." The quieter in-list dividers show just the relative
    /// page number, "Page 102 (3)", since the total is redundant once the overlay carries it.
    private func displayPageSegment(_ segment: String, isOverlay: Bool) -> String {
        guard !isOverlay,
              let open = segment.lastIndex(of: "("),
              let slash = segment[open...].firstIndex(of: "/"),
              let close = segment[slash...].firstIndex(of: ")") else { return segment }
        return String(segment[..<slash]) + ")" + String(segment[segment.index(after: close)...])
    }

    /// A divider label in the reader's language. The divider models keep their English labels ("Page 102
    /// (3/6) • Juz 5"): the keyword search matches them and the page segment is parsed, so the label is
    /// rebuilt from its numbers only where it is shown. A shape it does not know shows as it is.
    private func localizedDividerLabel(_ label: String) -> String {
        label.components(separatedBy: " • ").map { segment -> String in
            let words = segment.split(separator: " ")
            guard words.count >= 2, let number = Int(words[1]) else { return segment }
            switch (words[0], words.count) {
            // The models spell it with its mark, the catalog's key without it.
            case ("Juzʾ", 2), ("Juz", 2):
                return String(localized: "Juz \(number)")
            case ("Page", 2):
                return String(localized: "Page \(number)")
            case ("Page", 3):
                let position = words[2]
                guard position.hasPrefix("("), position.hasSuffix(")") else { return segment }
                let parts = position.dropFirst().dropLast().split(separator: "/", omittingEmptySubsequences: false)
                let numbers = parts.compactMap { Int($0) }
                guard numbers.count == parts.count else { return segment }
                if numbers.count == 2 {
                    return String(localized: "Page \(number) (\(numbers[0])/\(numbers[1]))")
                }
                if numbers.count == 1 {
                    return String(localized: "Page \(number) (\(numbers[0]))")
                }
                return segment
            default:
                return segment
            }
        }
        .joined(separator: " • ")
    }

    /// The in-list dividers' size: a page's number between two ayahs, small on the wrist too, where
    /// `.caption` is larger than `.footnote`.
    private static var inlineDividerFont: Font {
        #if os(watchOS)
        return .footnote
        #else
        return .caption
        #endif
    }

    private func boundaryDivider(model: BoundaryDividerModel, isOverlay: Bool = false, nextAyahID: Int? = nil, showAyahPreview: Bool = false, showAyahLabel: Bool = true) -> some View {
        let accent = settings.accentColor.color

        let dividerColor: Color = {
            if isOverlay { return settings.accentColor.color }
            switch model.style {
            case .allGreen: return settings.accentColor.color
            case .allSecondary: return .secondary
            case .pageAccentJuzSecondary, .allAccent: return accent
            }
        }()
        let pageColor: Color = {
            if isOverlay { return accent }
            switch model.style {
            case .allGreen: return settings.accentColor.color
            case .allSecondary: return .secondary
            case .pageAccentJuzSecondary, .allAccent: return accent
            }
        }()
        let juzColor: Color = {
            if isOverlay { return settings.accentColor.color }
            switch model.style {
            case .allGreen: return settings.accentColor.color
            case .allSecondary: return .secondary
            case .pageAccentJuzSecondary: return .secondary
            case .allAccent: return accent
            }
        }()
        let separatorColor: Color = {
            if isOverlay { return settings.accentColor.color }
            switch model.style {
            case .allGreen: return settings.accentColor.color
            case .allSecondary: return .secondary
            case .pageAccentJuzSecondary, .allAccent: return accent
            }
        }()

        let dividerContent = HStack(spacing: isOverlay ? 8 : 10) {
            #if os(iOS)
            Group {
                if isOverlay {
                    Rectangle()
                        .fill(dividerColor.opacity(0.55))
                        .frame(maxHeight: 1)
                } else {
                    Rectangle()
                        .fill(dividerColor.opacity(0.45))
                        .frame(maxHeight: 1)
                }
            }
            #else
            Spacer()
            #endif

            (
                Text(localizedDividerLabel(displayPageSegment(model.pageSegment, isOverlay: isOverlay)))
                    .foregroundColor(pageColor)
                +
                (model.juzSegment.map {
                    Text(" • ").foregroundColor(separatorColor)
                    + Text(localizedDividerLabel($0)).foregroundColor(juzColor)
                } ?? Text(""))
            )
            // The overlay is the reader's one persistent "where am I" - it earns a real footnote size; the
            // in-list dividers stay quieter so they don't compete with the ayahs around them.
            .font((isOverlay ? Font.footnote : Self.inlineDividerFont).weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(isOverlay ? 0.5 : 0.6)
            .allowsTightening(!isOverlay)
            .layoutPriority(2)
            .fixedSize(horizontal: isOverlay, vertical: true)

            #if os(iOS)
            Group {
                if isOverlay {
                    Rectangle()
                        .fill(dividerColor.opacity(0.55))
                        .frame(maxHeight: 1)
                } else {
                    Rectangle()
                        .fill(dividerColor.opacity(0.45))
                        .frame(maxHeight: 1)
                }
            }
            #else
            Spacer()
            #endif
        }
        #if os(iOS)
        .padding(.vertical, isOverlay ? 4 : 6)
        #endif
        .frame(maxWidth: isOverlay ? .infinity : nil)
        .contentShape(Rectangle())

        #if os(iOS)
        // While searching, dividers double as jump targets: a tap navigates to the ayah and the info
        // dialog is reserved for a long-press. When not searching there is nothing to jump to, so a plain
        // tap opens the info dialog and there is no long-press.
        if !searchText.isEmpty {
            if let ayahID = nextAyahID {
                let labeledContent = VStack(spacing: 2) {
                    dividerContent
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
                return AnyView(
                    labeledContent
                        .contentShape(Rectangle())
                        .onTapGesture {
                            settings.hapticFeedback()
                            scrollDown = ayahID
                        }
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.45)
                                .onEnded { _ in
                                    settings.hapticFeedback()
                                    dividerInfo = boundaryDividerInfo(for: model)
                                }
                        )
                )
            }

            return AnyView(
                dividerContent
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45)
                            .onEnded { _ in
                                settings.hapticFeedback()
                                dividerInfo = boundaryDividerInfo(for: model)
                            }
                    )
            )
        }

        return AnyView(
            dividerContent
                .onTapGesture {
                    settings.hapticFeedback()
                    dividerInfo = boundaryDividerInfo(for: model)
                }
        )
        #else
        return AnyView(
            dividerContent
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45)
                        .onEnded { _ in
                            settings.hapticFeedback()
                            dividerInfo = boundaryDividerInfo(for: model)
                        }
                )
        )
        #endif
    }

    // Extracted from `body` so the large modifier chain stays under the Swift type-checker limit.
    private var surahCoreBody: some View {
        ScrollViewReader { proxy in
            ayahListScreen(proxy: proxy)
        }
        #if os(iOS)
        .overlay(alignment: placeInRow ? .bottom : .top) { listJumpOverlay }
        #endif
        .environmentObject(quranPlayer)
        #if os(iOS)
        .onAppear { noteTabReader(isSearchingAyahs ? nil : surah.id) }
        .onChange(of: isSearchingAyahs ? nil : surah.id) { noteTabReader($0) }
        #endif
        .onDisappear { saveLastRead(leaving: true) }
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
                chromeCollapsed: $pageChromeCollapsed,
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
            // No `.id(surah.id)` here, deliberately: identity-swapping the reader tore down and rebuilt the
            // ~604-page UIPageViewController - the single heaviest view realization in the app (~900ms) -
            // on EVERY surah jump. The reader now re-seeds its own page index when `surah.id` changes
            // (see its `.onChange`), keeping the pager alive.
        } else if settings.displayBetaTextConsentNeeded, settings.qiraatComparisonMode {
            // List mode NEEDS the text, and this riwayah's text hasn't been opted
            // into yet - so the list's place holds the choice itself: read the
            // exact print (flips to page mode, which resolves to the facsimile)
            // or accept the beta text (list renders immediately).
            // Comparison users only: everyone else never sees the beta pitch (branch below).
            BetaTextConsentCard(
                riwayahLabel: Settings.Riwayah.option(for: settings.displayQiraah).displayLabel(),
                onReadPrint: {
                    withAnimation(.easeInOut) { settings.quranPageMode = true }
                }
            )
            .background(AccentGlowOverlay())
            .themedReaderBackground()
            .onAppear { pageReaderLeft() }
        } else if settings.displayBetaTextConsentNeeded {
            // Comparison mode is off, so the beta text is never even mentioned: a beta riwayah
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
                    withAnimation(.easeInOut) { pageSearchActive = true }
                    return true
                })
            }
            .onDisappear {
                if AppCommandCenter.readerSearch?.id == searchCommandID { AppCommandCenter.readerSearch = nil }
            }
            // A FOLDED page keeps nothing but the page, its surah/juz pill and the chevron: the top bar
            // goes with the bottom chrome (Abu, 2026-10-05). Page mode only - the list reader's bar never
            // folds, and `pageChromeCollapsed` can only be true while the page reader is mounted.
            //
            // `.navigationBarHidden` and not `.toolbar(.hidden, for: .navigationBar)`: this stack's OWN bar
            // is what folds, and unlike the shared tab bar (see `MushafRootTabBarHidden`) it cannot strand
            // anyone - the chevron is always on screen to bring it back, and a swipe-back still works with
            // the bar hidden.
            .navigationBarHidden(pageChromeCollapsed)
            // Leaving the reader gives the chrome back FIRST (Abu, 2026-10-05: "when it comes back in
            // quranview make it come back with animation and faster cause its chopped"). The nav bar and
            // the shared tab bar are the ENCLOSING containers' - they outlive this view - so if the fold
            // is still on when the pop starts, both reappear during the pop's own slide and the list
            // arrives with its bars snapping in on top of it. Clearing it here means they are already
            // back, and animated, before QuranView is on screen.
            //
            // `pageChromeCollapsed` only: the reader's OWN fold preference is untouched, so coming back to
            // a page still opens it folded the way it was left.
            //
            // Cleared WITHOUT animation when the reader is merely hidden rather than popped - a tab
            // switch leaves this view mounted, so `onDisappear` runs while the stack is still alive and
            // an animated write there lands on a view nobody is looking at. Coming back to the Quran tab
            // the bar was hidden with no chevron beside it to bring it back, and the first touch animated
            // the stale fold out from under the list (Abu, 2026-10-07: "if i go back to quran it is
            // collapsed and then it gliches out"). A disappear for ANY reason now ends the fold.
            .onDisappear {
                if pageChromeCollapsed { pageChromeCollapsed = false }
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
        // A link opened an ayah while this reader was the one on the Quran tab's stack: turn to it
        // here, like a Choose Surah pick, instead of being popped and pushed again (`ReaderLinkLanding`).
        .onReceive(ReaderLinkLanding.shared.requests) { request in
            guard request.scope == linkScope, let target = quranData.surah(request.surahID) else { return }
            ReaderLinkLanding.shared.taken(request)
            goTo(surah: target, ayah: min(max(request.ayahID, 1), max(1, target.numberOfAyahs)))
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
        .sheet(isPresented: $showingLanguagesSheet) {
            SettingsSheetStack { SettingsQuranView(presentedAsSheet: true, standalonePage: .otherLanguages) }
                .smallMediumSheetPresentation()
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
            NoteEditorSheet(
                title: String(localized: "Note for \(selectedAyahs.count) Ayahs"),
                text: $bulkNoteDraft,
                onAttemptSave: { text in
                    if textContainsProfanity(text) {
                        showBulkRespectAlert = true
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
        .confirmationDialog("Note not saved", isPresented: $showBulkRespectAlert, titleVisibility: .visible) {
            Button("OK") {}
        } message: {
            Text("Please keep notes Islamic and respectful.")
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
        .confirmationDialog(
            dividerInfo?.title ?? String(localized: "Boundary"),
            isPresented: Binding(
                get: { dividerInfo != nil },
                set: { if !$0 { dividerInfo = nil } }
            ),
            presenting: dividerInfo
        ) { _ in
            Button("OK") {
                dividerInfo = nil
            }
        } message: { info in
            Text(info.message)
        }
        .onChange(of: playbackAlerts.showInternetAlert) { if $0 { showAlert = true; playbackAlerts.showInternetAlert = false } }
        .confirmationDialog(playbackAlerts.playbackAlertTitle, isPresented: $showAlert, titleVisibility: .visible) {
            if let offer = playbackAlerts.offlineReciterSwitch {
                Button("Play \(offer.suggested.displayName)") { quranPlayer.acceptOfflineReciterSwitch() }
            }
            Button("OK") { playbackAlerts.offlineReciterSwitch = nil }
        } message: {
            Text(playbackAlerts.playbackAlertMessage)
        }
        #else
        surahCoreBody
            .navigationTitle("\(surah.id) - \(surah.displayName)")
        #endif
    }

    /// Everything `ayahListScreen` derives from the query text alone.
    /// The text an ayah is asked for the typed letters in (Exact Letters): its Arabic for an Arabic
    /// query, else its Latin texts, or the one Search In names.
    private func ownText(of ayah: Ayah, for letters: SearchLetters, lane: QuranSearchFilters.Lane?) -> String {
        if letters.isArabic { return ayah.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id) }
        let other = settings.otherTranslation?.text.text(surah: surah.id, ayah: ayah.id).map { [$0] } ?? []
        let translations = [ayah.textEnglishSaheeh, ayah.textEnglishMustafa] + other
        switch lane {
        case .translation: return translations.joined(separator: " ")
        case .transliteration: return ayah.textTransliteration
        default: return (translations + [ayah.textTransliteration]).joined(separator: " ")
        }
    }

    private struct ParsedSurahQuery {
        let cleanQuery: String
        let silentQuery: String?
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
        /// answers in place of the letter tests (`rootRowWords`). Nil for a search by the word.
        let rootWords: String?
        let pageJuzQuery: PageJuzQuery
        let ayahNumberQuery: Int?
        let dividerKeywordMode: DividerKeywordMode?
    }

    /// One-slot memo, a class so filling it never publishes.
    private final class ParsedQueryMemo {
        var key: String?
        var value: ParsedSurahQuery?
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
        let lastListened = settings.lastListenedAyah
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
        let rootRows = parsed.rootWords != nil ? rootRowWords : nil
        #else
        let rootRows: [Int: [Int]]? = nil
        #endif
        let matchedAyahs: [Ayah] = {
            guard !cleanQuery.isEmpty else { return ayahsForQiraah }
            if isDividerKeywordSearch { return [] }
            if let rootRows { return ayahsForQiraah.filter { rootRows[$0.id] != nil } }

            return ayahsForQiraah.filter { a in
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
                var fallbackParts = [
                    settings.cleanSearch(fallbackArabic),
                    settings.cleanSearch(fallbackCleanArabic),
                    settings.cleanSearch(fallbackArabic.removingDaggerAlifForSearch),
                    settings.transliterationSearchLanes(a.textTransliteration),
                    settings.cleanSearch(a.textEnglishSaheeh),
                    settings.cleanSearch(a.textEnglishMustafa),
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
        }()
        // Typed with tashkeel: the ayahs carrying the typed marks first, most marks first, each group in
        // ayah order (`TashkeelRank`). This list has no order to choose, so the marks choose.
        let filteredAyahs = TashkeelRank.sorted(matchedAyahs, by: searchText) {
            [$0.textArabic(for: settings.displayQiraahForArabic, surahID: surah.id)]
        }
        // What select mode's Select All covers while this query narrows the list (see the box): the
        // results, and the AI MATCHES listed over them, which select on a tap as the rows do.
        if cleanQuery.isEmpty {
            listedSearchResults.ids = nil
        } else {
            var listed = filteredAyahs.map { $0.id }
            #if os(iOS)
            if !isDividerKeywordSearch {
                var seen = Set(listed)
                for hit in surahAIHits where ayahByID[hit.ayah] != nil && seen.insert(hit.ayah).inserted {
                    listed.append(hit.ayah)
                }
            }
            #endif
            listedSearchResults.ids = listed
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
            // Reading in order, the title already says the page the surah opens on.
            #if os(watchOS)
            if searchText.isEmpty { return boundaryModel?.startDivider }
            #else
            if searchText.isEmpty { return nil }
            #endif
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
        #if os(iOS)
        // The list holds a search's answers: the previous and next surah and the basmalah stand down, as
        // a searched hadith chapter's pair does, and the matches carry their own header.
        let listsResults = !cleanQuery.isEmpty || isDividerKeywordSearch
        let countsOnTop = isDividerKeywordSearch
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
                                arabicText: "أَعُوذُ بِٱللَّهِ مِنَ ٱلشَّيۡطَانِ ٱلرَّجِيمِ",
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
                                other: settings.otherMeaning(surah: 1, ayah: 1)
                            )
                        }
                    }
                }
                .id(Self.headerRowAnchorID)
                .watchBareRow(vertical: 2)
                }

                #if os(iOS)
                // Word or Root, first, as on the Quran tab's results (`QuranWordRootSwitch`): offered
                // as soon as Arabic is typed (never waiting on the roots: a first row that arrives
                // late moves every row under it), and whenever Root is the side in force.
                if listsResults, !isDividerKeywordSearch, parsed.rootWords != nil || QuranWordRootSwitch.offered(for: searchText) {
                    let typedWords = QuranWordRootSwitch.wordCount(searchText)
                    Section {
                        QuranWordRootSwitch(filters: $searchFilters, known: knownSearchRoots, typedWords: typedWords)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    } footer: {
                        QuranWordRootCaption(byRoot: parsed.rootWords != nil, known: knownSearchRoots, typedWords: typedWords)
                    }
                }

                // ASK AI first, the tabs' rule (2026-12-13): from three letters, never for a bare
                // number or reference, which names a place and asks nothing.
                if !searchText.isEmpty, !isDividerKeywordSearch, surahAskAIApplies {
                    Section(header: SectionIconHeader(String(localized: "ASK AI"), icon: "sparkles")) {
                        surahAskPromptRow
                    }
                }

                if !searchText.isEmpty, !isDividerKeywordSearch, !surahAIHits.isEmpty {
                    Section {
                        // Each hit's ayah is found before the ForEach, so a row is never an
                        // `if let` (see `OneRow`).
                        ForEach(surahAIHits.paired { hit in ayahsForQiraah.first(where: { $0.id == hit.ayah }) }, id: \.item.ayah) { pair in
                            surahAIHitRow(pair.found)
                        }
                    } header: {
                        SectionPillHeader(title: String(localized: "AI MATCHES"), count: surahAIHits.count, icon: "sparkles")
                    }
                }
                #endif

                if isDividerKeywordSearch {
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
                        compactResults(filteredAyahs)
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

                        ayahRowGroup(ayah, lastListened: lastListened)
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
            // Feeds the pinned header's progress bar its true scroll position. `visibility` is
            // deliberately unobserved by this view, so these writes re-render only the header strip.
            .trackScrollFraction { visibility.setScrollFraction($0) }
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
                // Out of the search: on the match that was tapped, or back where the reader was.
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
                runSurahAISearch(query: newValue)
            }
            .task(id: surahRootAsk) { await landSurahRoots(surahRootAsk) }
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
                    glide(to: id, proxy: proxy)
                }
            }
            .onChange(of: settings.displayQiraah) { _ in
                copies.key = ""
                copies.surahID = nil
                rebuildQiraahCaches()
                visibility.resetScrollTracking()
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
            // Always-pinned header (a bar with its own room, not an overlay): it reserves space so list content -
            // and the search results-count pill - sits below it rather than being hidden behind it.
            .readerTopBar {
                // The ONLY observer of the scroll-visibility model: a viewport crossing re-renders
                // this strip, never the reader body. The captured locals (ayah caches, divider maps,
                // neighbors) refresh whenever the reader body legitimately re-runs.
                ReaderPinnedHeader(visibility: visibility) { anchorID, lastAyahVisible, footerVisible, scrollFraction in
                    VStack(spacing: 0) {
                        // The ayah progress bar is attached full-width directly beneath the toolbar - not
                        // part of the floating pill - so it reads as the screen's own progress indicator.
                        // It fills by the REAL scroll position when the OS reports one (iOS 18+): the old
                        // ayah-anchor fill only moved when the TOP-visible ayah changed, so on a surah of
                        // a page or two it sat at ~25% and snapped to 100% at the footer (user report).
                        // The anchor fill remains as the pre-18 fallback. Full ONLY once the "Go to Next
                        // Surah" footer scrolls into view - the last ayah merely being visible isn't the
                        // end of the surah, the footer is. Surah 114 has no next-surah button, so there
                        // the last ayah on screen is the finish line.
                        let barFraction: CGFloat? = {
                            guard searchText.isEmpty,
                                  let firstID = ayahsForQiraah.first?.id,
                                  let lastID = ayahsForQiraah.last?.id,
                                  lastID > firstID else { return nil }
                            // The real scroll position, all the way to 1.0 at the very bottom: it
                            // used to be capped at 97% with the footer's appearance forcing 100%,
                            // which made the bar leap the moment the footer's top edge scrolled in
                            // and drop back when it left ("it just jumps at the end", Abu,
                            // 2026-09-04). The footer rule stays only for the pre-18 anchor fill.
                            if let scrollFraction {
                                return CGFloat(scrollFraction)
                            }
                            if footerVisible { return 1 }
                            if nextSurah == nil, lastAyahVisible { return 1 }
                            let currentID = anchorID.flatMap { ayahByID[$0] }?.id ?? firstID
                            return min(CGFloat(currentID - firstID) / CGFloat(lastID - firstID), 0.97)
                        }()
                        if !searchOnTop, let barFraction {
                            TrackedBar(
                                fraction: barFraction,
                                height: 3,
                                color: settings.accentColor.color
                            )
                            // Air between the bar and the pill under it (`TopProgressBar`). Not on a
                            // phone in landscape, where no pill follows and the rows start 11 pt down.
                            .padding(.bottom, isCompactHeight ? 0 : TopProgressBar.readerExtra)
                            .transition(.opacity)
                        }

                        // The place, where the page reader has it. A search shows ayahs from all over the surah,
                        // so there the strip steps aside, as the bar does.
                        if !placeInRow, searchText.isEmpty,
                           let place = listPlace(anchorID: anchorID, rows: listAyahs, scrolled: scrollFraction) {
                            listPlaceBar(place, style: .strip)
                                .frame(maxWidth: Self.widestBar)
                                .padding(.horizontal, settings.defaultView ? 20 : 16)
                                .padding(.top, Self.stripAir)
                                .padding(.bottom, 2)
                                .transition(.opacity)
                        }
                    }
                }
            }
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
                // Scroll-collapse is OFF: the legend/global/riwayah row stays put while scrolling.
                // (Was: `!barsCollapsed || isAyahSearchFocused` - restore to fold it away again.)
                // A compact height (a phone in landscape) folds this row away and the same controls
                // ride in the search row instead (`playbackAndSearchControls`): stacked, the two rows
                // and the tab bar covered most of a 402 pt screen (2026-09-27).
                // This row is there only to send a search to the whole Quran: everything else is in the one
                // under it.
                let rowHolds = isSearchingList
                let controlsVisible = verticalSizeClass != .compact && rowHolds
                VStack(spacing: 0) {
                    // Now Playing rides on TOP of the whole bottom stack - above the legend/search/riwayah
                    // row, matching the Quran tab, so the bar sits in the same place no matter which screen
                    // is playing.
                    if active {
                        nowPlayingInset(proxy: proxy)
                            .padding(.horizontal, 24)
                            .transition(.opacity)
                            // The mini player minimizes with the rest of the bars.
                            .minimizedBarStyle(barsCollapsed && !isAyahSearchFocused)
                    }

                    // Apple Music-style: the secondary legend/global/riwayah row folds away while scrolling
                    // down. The row STAYS MOUNTED and collapses via height+opacity - an `if` removal
                    // snapshots the glass background as a hard black box on the way out (the same artifact
                    // the now-playing bar once had), because Liquid Glass can't participate in a removal
                    // transition.
                    wholeQuranSearchButton(inline: false)
                        .frame(height: controlsVisible ? nil : 0)
                        .clipped()
                        .opacity(controlsVisible ? 1 : 0)
                        .allowsHitTesting(controlsVisible)
                        // NO animation on `controlsVisible` (Abu, 2026-10-07: "going from horizontal to
                        // vertical or vice versa ruins list"). This row's height IS the list's bottom
                        // safe-area inset, and `controlsVisible` changes on a ROTATION. Springing
                        // it meant that during the rotation SwiftUI re-measured the inset against a height
                        // that was still in flight, so the list kept the old orientation's content inset and
                        // the bars painted over the rows instead of insetting them. A rotation is a one-step
                        // size change: the row takes its new height in the same transaction as the bounds
                        // change, and the inset lands correct on the first frame. (The scroll-fold spring
                        // below, on `barsCollapsed`, is a real gesture and keeps its animation.)
                        .animation(nil, value: controlsVisible)
                        .padding(.top, active && rowHolds ? SafeAreaInsetVStackSpacing.standard : 0)
                }
                .padding(.bottom, rowHolds || active ? BottomBarCushion.standard : 0)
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

                        HStack {
                            Text("Overall: \(khatmOverviewPercent)% completed")
                                .font(.subheadline)
                                .foregroundStyle(settings.accentColor.color)
                            Spacer()
                        }
                    }
                    .padding(.vertical, 4)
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
                SectionIconHeader(String(localized: "KHATM PROGRESS"), icon: "flag.checkered", accentTitle: true)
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
                                    Text(option.arabic)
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
                        Text(option.arabic)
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
        khatmOverviewPercent = totalAyahs > 0 ? Int((Double(totalCompleted) / Double(totalAyahs) * 100).rounded()) : 0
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
        let last = min(run.upperBound, target.numberOfAyahs)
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

    /// The ayahs between two refs in reading order, both ends included, whichever comes first. The
    /// list under a search runs over what the search lists (its results and AI matches, by ayah
    /// number), never the ayahs hidden between them: Select All's rule. The page reader can hold on
    /// another page or in another surah, so the run crosses surahs, each filtered to the ayahs the
    /// displayed qiraah has.
    private func ayahRun(from a: HighlightedAyahRef, through b: HighlightedAyahRef) -> [HighlightedAyahRef] {
        let ascending = (a.surahID, a.ayahID) <= (b.surahID, b.ayahID)
        let low = ascending ? a : b
        let high = ascending ? b : a

        if let listed = listedSearchResultIDs {
            guard low.surahID == surah.id, high.surahID == surah.id else { return [] }
            return listed
                .filter { $0 >= low.ayahID && $0 <= high.ayahID }
                .map { HighlightedAyahRef(surahID: surah.id, ayahID: $0) }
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
    private var listedSearchResultIDs: [Int]? {
        settings.quranPageMode ? nil : listedSearchResults.ids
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
        if let listed = listedSearchResultIDs {
            return listed.map { HighlightedAyahRef(surahID: surah.id, ayahID: $0) }
        }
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
        if let listed = listedSearchResultIDs { return listed.count }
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
        if let listed = listedSearchResultIDs {
            let surahID = surah.id
            return listed.reduce(into: 0) { total, ayahID in
                if selectedAyahs.contains(HighlightedAyahRef(surahID: surahID, ayahID: ayahID)) { total += 1 }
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
    private func selectionActionBar(inControlsRow: Bool = false) -> some View {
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
        .padding(.horizontal, 24)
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
    /// the legend, or the qiraah in the place bar. The READER decides when each is on screen and fades them itself: it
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
        case .legend:
            let flanks = pageBarFlanks
            if flanks.legend {
                ReaderLegendMenu(tajweedApplies: flanks.tajweedApplies, themesApply: flanks.themesApply,
                                 tajweedPossible: flanks.tajweedPossible, surahID: displayedSurah.id,
                                 onOpenAyah: openFromLegend)
            }
        case .qiraah(let style):
            qiraahPart(style)
        case .selection:
            selectionActionBar(inControlsRow: true)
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
            && settings.showArabicText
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
            || (settings.showArabicText && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)))
        // The picker ALWAYS shows when the reader is on a non-Hafs riwayah: being in another qiraah
        // is itself the comparison context, and it's also the way back. The toggle only decides
        // whether Hafs - the default everyone starts on - carries the extra control.
        let comparisonVisible = arabicPage && (settings.qiraatComparisonMode || !settings.isHafsDisplay)
        return (ReaderLegendMenu.isVisible(tajweedApplies: tajweedLegendApplies, themesApply: themesApply),
                comparisonVisible, tajweedLegendApplies, themesApply, tajweedPossible)
    }

    /// While searching, a button over the field takes what was typed to the whole Quran. `inline`: beside the
    /// field in a compact height, instead of in a row of its own.
    @ViewBuilder
    private func wholeQuranSearchButton(inline: Bool) -> some View {
        // Simple Mode leaves the whole-Quran search to the Quran tab's own search bar.
        if !settings.hides(.globalSearch), isSearchingList {
            Button {
                settings.hapticFeedback()
                QuranSearchHandoff.shared.request(searchText)
            } label: {
                Label("Search the whole Quran", systemImage: "magnifyingglass")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.accent1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity)
                    .conditionalGlassEffect()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search the whole Quran for what is typed in the search bar")
            .frame(maxWidth: inline ? 340 : .infinity, alignment: .center)
            .padding(.horizontal, inline ? 0 : 24)
        }
    }

    private var isSearchingList: Bool { isAyahSearchFocused || !searchText.isEmpty }

    /// The ayah the list stands on: the one it was opened at until it is scrolled, since the row before that
    /// still shows under the bar, then the topmost.
    private func listPlace(anchorID: Int?, rows: (ayahs: [Ayah], ayahByID: [Int: Ayah]), scrolled: Double? = nil) -> ReaderPlace? {
        let id = visibility.placeAyahID(top: anchorID)
        guard let ayah = id.flatMap({ rows.ayahByID[$0] }) ?? rows.ayahs.first else { return nil }
        var place = MushafPagination.place(of: ayah, in: surah, quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
        place?.surahFraction = scrolled
        return place
    }

    private var showsQiraahInBar: Bool { settings.qiraatComparisonMode || !settings.isHafsDisplay }

    private func qiraahPart(_ style: ReaderPlaceStyle) -> some View {
        ArabicTextRiwayahPicker(selection: $quranDisplay.displayQiraah, omitsDefaultSuffix: true, aboutCard: true, placeStyle: style)
    }

    /// Where the search is, the reader's own choice (`Settings.readerSearchOnTop`).
    private var searchOnTop: Bool { quranDisplay.readerSearchOnTop }

    /// The place stands in the bottom row: where the search is a button at the top and leaves the row to it, and on a
    /// phone held sideways, whose row has the width and whose page keeps its height.
    private var placeInRow: Bool { searchOnTop || verticalSizeClass == .compact }

    /// The list's search field is in the row: always at the bottom, and only once asked for at the top.
    private var showsListSearch: Bool { !searchOnTop || listSearchOpen || isSearchingList }

    /// The air over the strip, under the progress bar.
    static let stripAir: CGFloat = 4

    /// The page reader's place, in the list.
    private func listPlaceBar(_ place: ReaderPlace, style: ReaderPlaceStyle) -> some View {
        let open = listJump
        return ReaderPlaceBar(style: style, place: place, showsQiraah: showsQiraahInBar, open: open,
                              spokenPage: String(localized: "Page \(place.page)")) { target in
            withAnimation(.easeInOut) { listJump = open == target ? nil : target }
        } onHold: {
            showSurahPickerSheet = true
        } qiraah: {
            qiraahPart(style)
        }
    }

    /// In the bottom row it observes the scroll model itself, through `ReaderPinnedHeader`, as the strip does: a
    /// scroll tick re-renders it alone and never the reader body around it.
    private var listPlacePill: some View {
        let rows = listAyahs
        return ReaderPinnedHeader(visibility: visibility) { anchorID, _, _, scrollFraction in
            if let place = listPlace(anchorID: anchorID, rows: rows, scrolled: scrollFraction) {
                listPlaceBar(place, style: .pill)
            }
        }
    }

    /// The wheel over the list, under the strip that opened it (over the row, on a phone held sideways), and a tap
    /// anywhere else to close it.
    @ViewBuilder
    private var listJumpOverlay: some View {
        if let target = listJump {
            let close = { withAnimation(.easeInOut) { listJump = nil } }
            // The bar (3), its air, the strip and a gap; or the row and its ground.
            let strip = 3 + TopProgressBar.readerExtra + Self.stripAir + ReaderPlaceBar<EmptyView>.stripHeight + 8
            ZStack(alignment: placeInRow ? .bottom : .top) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
                ReaderListJump(target: target, from: placeInRow ? .bottom : .top,
                               place: listPlace(anchorID: visibility.firstVisibleAyahID, rows: listAyahs),
                               close: close) { page in
                    close()
                    jumpList(to: MushafPagination.firstAyah(onPage: page, quran: quranData.quran, qiraah: settings.displayQiraahForArabic))
                } goToJuz: { juz in
                    close()
                    jumpList(to: MushafPagination.firstAyah(ofJuz: juz, quran: quranData.quran, qiraah: settings.displayQiraahForArabic))
                }
                .id(target)
                .frame(maxWidth: Self.widestBar - 48)
                .padding(.horizontal, 24)
            }
            .padding(placeInRow ? .bottom : .top, placeInRow ? 50 + BottomBarCushion.standard + 8 : strip)
        }
    }

    private func jumpList(to landing: (surah: Surah, ayahID: Int)?) {
        guard let landing else { return }
        goTo(surah: landing.surah, ayah: landing.ayahID)
    }

    /// The search button at the top: the list's field over the keyboard, or the page's find bar.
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

    /// The strip and the bottom row on an iPad or a Mac: as long as the screen, their parts would stand too far
    /// apart to read as one.
    static let widestBar: CGFloat = 540

    /// The Legend: the play button's size, at the other end of the search field.
    private var listLegendApplies: Bool {
        ReaderLegendMenu.isVisible(
            tajweedApplies: settings.showTajweedColors && settings.showArabicText
                && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil),
            themesApply: !themeHighlights.isEmpty)
    }

    private var listLegendCell: some View {
        let possible = settings.showArabicText && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
        return ReaderLegendMenu(tajweedApplies: settings.showTajweedColors && possible, themesApply: !themeHighlights.isEmpty,
                                tajweedPossible: possible, surahID: displayedSurah.id, onOpenAyah: openFromLegend)
    }

    private func playbackAndSearchControls(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
            // The filter buttons ride right over the field while a search is in hand (the typed
            // operator symbols they replace are gone), and stay while any of them is on.
            if isAyahSearchFocused || !searchText.isEmpty || searchFilters.hasSessionFilters {
                QuranSearchFilterBar(filters: $searchFilters, surahs: [], inReader: true,
                                     rootInForce: searchFilters.compile(searchText).root != nil) {
                    showSearchFilterSheet = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // The compact SwiftUI bar has no internal insets, so the old negative-padding compensation
            // is gone - an ordinary 8pt gap separates the field from the play button.
            HStack(spacing: 8) {
                // A compact height: the way to the whole Quran sits here, ahead of the field, instead of in its
                // own row above (see the bottom inset).
                if verticalSizeClass == .compact {
                    wholeQuranSearchButton(inline: true)
                }

                // A field the search button opened has the row to itself until its ✕ closes it.
                let fieldHasRow = isAyahSearchFocused || (searchOnTop && showsListSearch)
                if !fieldHasRow, listLegendApplies {
                    listLegendCell
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }

                if placeInRow, !isSearchingList, !fieldHasRow {
                    listPlacePill
                        .frame(maxWidth: searchOnTop ? .infinity : 320)
                        .transition(.opacity)
                }

                if showsListSearch {
                    SearchBar(
                        text: typedSearch,
                        focusRequestID: listSearchFocus,
                        placeholder: String(localized: "Search this surah"),
                        keepsCancel: searchOnTop,
                        onCancel: { withAnimation(.easeInOut) { listSearchOpen = false } },
                        onFocusChanged: { focused in
                            withAnimation {
                                isAyahSearchFocused = focused
                                if focused { listJump = nil } else if searchText.isEmpty { listSearchOpen = false }
                            }
                        }
                    )
                    .transition(.opacity)
                }

                // While the search field is focused, the play menu slides away so the field takes the whole
                // width - you're searching, not reaching for playback.
                if !fieldHasRow {
                    playButton(proxy: proxy)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(maxWidth: placeInRow || isSearchingList ? .infinity : Self.widestBar - 48)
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

            // The list's Compact switch, the search's own (`compactRows`): a page has no rows to shrink.
            Toggle(isOn: Binding(get: { compactRows }, set: { CompactSwitch.set($compactRows, to: $0) })) {
                Label("Compact", systemImage: "rectangle.compress.vertical")
            }
            .toggleStyle(.automatic)
        case .pages:
            // What the page's BODY text is. Arabic is the mushaf itself; the others replace the page wholesale
            // (same page boundaries, same fit-to-page). Headings follow the page's language. Buttons, not a
            // submenu (Abu, 2026-12-22: "for pages maybe make the language not be a menu").
            let languages = pageLanguages
            let others = MenuMoreChoices(title: String(localized: "Other Languages…"), systemImage: "globe") {
                showingLanguagesSheet = true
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

            // Only comparison users are ever offered the beta text; for everyone else this
            // riwayah's Arabic is its printed mushaf, full stop (user rule: "don't mention
            // beta text, just PDFs").
            if settings.displayBetaTextConsentNeeded, settings.qiraatComparisonMode {
                Button {
                    confirmBetaTextSwitch = true
                } label: {
                    Label("Arabic - Beta Text…", systemImage: NewerSymbol.named("flask"))
                }
            }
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

    /// The two places the reader's search can have, by name, while both are being tried (Abu, 2026-12-23: "Maybe
    /// would be nice to have a button to switch between the two and I'll test").
    private var searchPlaceRow: some View {
        MenuChoiceRows(
            String(localized: "Search Button", comment: "The heading over two choices of where the Quran reader's search is: At the Top, At the Bottom."),
            choices: [
                MenuChoice(true, String(localized: "At the Top", comment: "Where the Quran reader's search is. One line under a symbol, so as short as it goes."),
                           systemImage: "rectangle.topthird.inset.filled"),
                MenuChoice(false, String(localized: "At the Bottom", comment: "Where the Quran reader's search is. One line under a symbol, so as short as it goes."),
                           systemImage: "rectangle.bottomthird.inset.filled"),
            ],
            selection: searchOnTop
        ) { onTop in
            listJump = nil
            listSearchOpen = false
            settings.readerSearchOnTop = onTop
        }
    }

    private var readerSearchButton: some View {
        Button(action: openReaderSearch) {
            Image(systemName: "magnifyingglass")
        }
        .tint(settings.adhanInk(.words))
        .accessibilityLabel(settings.quranPageMode ? "Search this page" : "Search this surah")
        .accessibilityIdentifier("readerSearch")
    }

    /// What goes with the layout in use, one level down in the title's menu. Test Mode
    /// is not in here: it has a line of its own on the menu (Abu, 2026-12-23: "Test mode shouldn't be hidden").
    private var readingOptionsMenu: some View {
        Menu {
            readingLayoutOptions
            searchPlaceRow
        } label: {
            Label("Reading Options", systemImage: "textformat.size")
        }
    }

    /// The title is a `Menu`. Note that a Menu sizes its label to the label's *intrinsic* width, so
    /// `surahTitleLabel` must stay intrinsically sized - an expanding `Spacer()` in there collapses to nothing
    /// and squeezes the whole title into a pill.
    private var surahTitlePickerButton: some View {
        Menu {
            // The three things about the surah, side by side, then how it is laid out.
            MenuRow {
                // Names that keep to one line each (Abu, 2026-12-23: "'choose Surah' looks out of wack cause it's 2
                // lines but everything else is 1").
                MenuRowButton(String(localized: "All Surahs"), systemImage: "list.bullet") {
                    showSurahPickerSheet = true
                }

                MenuRowButton(String(localized: "Surah Info"), systemImage: "info.circle") {
                    showSurahInfoSheet = true
                }

                // Multi-select: pick several ayahs, then share/copy/bookmark/annotate them all at once.
                // Works in both readers - on the page, taps toggle ayahs of this surah while the mode is on.
                MenuRowButton(String(localized: "Select", comment: "A button that starts choosing several ayahs. One short word."),
                              systemImage: "checkmark.circle") {
                    withAnimation(.easeInOut) { beginSelectingAyahs() }
                }
                // The printed mushaf is an image of the print: nothing on it can be selected (Abu, 2026-10-20).
                .disabled(settings.quranPageMode && settings.resolvedMushafPageLanguage.isPDF)
            }

            readingLayoutRow
            readingOptionsMenu

            // The printed facsimile is a picture of the page and cannot hide one ayah, so there the row stays off.
            QuranTestModeMenuSection(settings: settings, available: readingLayout != .printed)

            // The surah's star: here, and beside the name of a favorite.
            let isFavorite = settings.isSurahFavorite(surah: displayedSurah.id)
            Button {
                settings.hapticFeedback()
                settings.toggleSurahFavoriteOrConfirm(surah: displayedSurah.id)
            } label: {
                Label(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.slash" : "star")
            }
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

    /// An upright phone's bar holds the back button and Settings beside the title.
    private var titleSharesNarrowBar: Bool {
        horizontalSizeClass == .compact && verticalSizeClass != .compact
    }

    /// With two buttons across from it, an upright phone's title stands beside the back button, its lines
    /// starting together.
    private var titleLeads: Bool { titleSharesNarrowBar && searchOnTop && !isSelectingAyahs }

    /// The width the title pill may take: the window less the back button, the buttons at the other end, and the air
    /// around them. No limit where the bar has room to spare.
    private var titleRoom: CGFloat {
        guard titleSharesNarrowBar, let window = mushafKeyWindow()?.bounds.width else { return .infinity }
        return max(120, window - (searchOnTop ? 192 : 140))
    }

    /// The pill at the reader's text size, or a size or two smaller, all of it together, until it fits its
    /// room. Past that it gives up the length after a long meaning, then the Arabic name.
    private var surahTitleLabel: some View {
        ShrinkTogether {
            surahTitlePill(arabicName: true)
        } fallback: {
            ShrinkTogether {
                surahTitlePill(arabicName: true, wholeLine: false)
            } fallback: {
                surahTitlePill(arabicName: AppLanguage.isArabicScript, wholeLine: false)
            }
        }
        // Bar chrome: the pill stops scaling at the extra-large text size (see `NavigationTitlePill`).
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
    }

    private func surahTitlePill(arabicName: Bool, wholeLine: Bool = true) -> some View {
        SurahTitlePillText(content: { typeSize in
            surahTitlePillText(arabicName: arabicName, wholeLine: wholeLine, typeSize: typeSize)
        })
    }

    /// `wholeLine`: the pill grows to hold the second line whole; else the name sets its width, and the line
    /// says as much as fits under it.
    private func surahTitlePillText(arabicName: Bool, wholeLine: Bool, typeSize dynamicTypeSize: DynamicTypeSize) -> some View {
        let surah = displayedSurah
        return HStack(spacing: 7) {
            VStack(alignment: titleLeads ? .leading : .center, spacing: 0) {
                // A fixed gap, NOT a `Spacer()`: the Menu wrapping this label sizes it to its intrinsic width,
                // and an expanding Spacer collapses to zero there - which is what shrank the title to a pill.
                HStack(spacing: 10) {
                    // The Arabic interface names the surah once: the Arabic name and number beside it.
                    if !AppLanguage.isArabicScript {
                        HStack {
                            // The Latin side never shrinks - a scaled-down transliteration next to full-size
                            // Arabic reads as a mistake. It truncates instead.
                            Text("\(surah.id)")
                                .font(.subheadline.bold())
                                .foregroundColor(settings.accentColor.color)
                                .lineLimit(1)

                            Text(surah.nameTransliteration)
                                .font(.subheadline.bold())
                                .lineLimit(1)

                            if settings.isSurahFavorite(surah: surah.id) {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundColor(settings.accentColor.color)
                                    .accessibilityLabel("Favorite")
                            }
                        }
                    }

                    if arabicName {
                        HStack(spacing: 6) {
                            Text(settings.cleanedQuranArabic(surah.nameArabic))
                                .font(Font.arabic(settings.quranDisplayFontName, size: NavigationTitlePill.pointSize(.headline, at: dynamicTypeSize) + 1))
                                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                                .lineLimit(1)

                            // The number a second time, in Arabic: left out of an upright phone's bar, where the
                            // name shares the width with two buttons (`titleSharesNarrowBar`).
                            if !titleSharesNarrowBar || AppLanguage.isArabicScript {
                                Text(surah.idArabic)
                                    .font(.custom(Settings.hafsUthmaniFontName, size: NavigationTitlePill.pointSize(.headline, at: dynamicTypeSize) + 3))
                                    .arabicFontDesign(custom: true)
                                    .foregroundColor(settings.accentColor.color)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                // Where it came down, what its name means and how long it is. Not in a compact height (a phone in
                // landscape): the bar is the page's dearest chrome there, and the two-line pill held it some 20 pt
                // taller than the one-line one does. The Arabic interface has no meaning: the English one under
                // an Arabic title read as untranslated.
                if verticalSizeClass != .compact {
                    let length = surah.ayahCountLabel(for: settings.displayQiraahForArabic)
                    let meaning = surah.localizedMeaning
                    HStack(spacing: 4) {
                        ViewThatFits(in: .horizontal) {
                            if !AppLanguage.isArabicScript {
                                HairlineSlack { Text(verbatim: meaning + " • " + length) }
                            }
                            // Too long a line gives up the meaning: the sign belongs to the length beside it.
                            Text(verbatim: length)
                        }
                        // The sign as a menu's picture: in a menu's label the symbol itself draws nothing, and set
                        // in the text it drew a blank document. After the length (Abu, 2026-12-23: "Put Mecca/medina
                        // to the right next to the ayahs and make sure its centered vertically properly").
                        SacredCitySign(surah.type == "makkan" ? .makkah : .madinah).picture(colorScheme)
                            .resizable()
                            .scaledToFit()
                            .frame(height: NavigationTitlePill.pointSize(.caption2, at: dynamicTypeSize) + 1)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(surah.type == "makkan" ? "Makkan" : "Madinan")
                        + Text(verbatim: ". " + (AppLanguage.isArabicScript ? "" : meaning + ". ") + length))
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(idealWidth: wholeLine ? nil : 0)
                    // The Arabic face stands in a tall line of its own; without it the two lines need no pull. Pulled
                    // further, its tails touched the line under them.
                    .padding(.top, arabicName ? -5.5 : 1)
                }
            }

            // The pill opens a menu (Abu, 2026-12-23: "Make it clear I can click on the top surha").
            Image(systemName: "chevron.down")
                .font(.system(size: NavigationTitlePill.pointSize(.caption2, at: dynamicTypeSize) - 1, weight: .bold))
                .foregroundColor(settings.accentColor.color)
                .accessibilityHidden(true)
        }
        .foregroundColor(.primary)
        .contentShape(Rectangle())
        .padding(.horizontal, titleSharesNarrowBar ? 12 : 16)
        .padding(.top, arabicName ? 0 : 5)
        .padding(.bottom, 5)
        .conditionalGlassEffect()
    }

    private var navBarTitle: some View {
        Button {
            settings.hapticFeedback()
            showingSettingsSheet = true
        } label: {
            Image(systemName: "gear")
        }
        .tint(settings.adhanInk(.words))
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
            // holds only the actions (`selectionActionBar`). The page reader's navigation bar never
            // folds (see `SurahPageReader.chromeCollapsed`), so Done is always within reach.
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

                    // Two buttons, each in glass of its own (Abu, 2026-12-23: "no book and make the buttons separate
                    // instead of one").
                    if searchOnTop {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            readerSearchButton
                        }

                        if #available(iOS 26.0, *) {
                            ToolbarSpacer(.fixed, placement: .navigationBarTrailing)
                        }
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        navBarTitle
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
        // Search results are not the reading position (see `saveLastRead`).
        guard !isSearchingAyahs else { return }
        guard let targetAyah = currentReadingAyahID() else { return }
        rememberVisibleAyahID(targetAyah)
    }

    private func saveLastRead(leaving: Bool = false) {
        // While a search is typed the visible rows are its HITS, and the topmost hit was being saved
        // as the last-read ayah (2026-10-04: reading 2:200, search, background the app, and Last Read
        // said 2:45). Nothing is recorded until the search clears, the rule
        // `markKhatmViewedIfNeeded` already follows.
        guard !isSearchingAyahs else { return }
        let landed = visibility.landingAyahID ?? visibility.untouchedLandingAyahID
        guard let targetAyah = landed ?? (leaving ? visibility.anchorBeforeLeaving : nil) ?? currentReadingAyahID()
        else { return }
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
                topVisible: currentReadingAyahID()
            )
            modeSwitchAyah = top
            // Highlight the ayah that decided the landing page so it's easy to find once you're there.
            if let top {
                highlightedAyah = HighlightedAyahRef(surahID: surah.id, ayahID: top)
            }
        }

        withAnimation { settings.quranPageMode.toggle() }
    }

    /// What the Now Playing bar's tap should open: the ayah being recited, or - when a WHOLE surah is
    /// playing (one audio file, no per-ayah position) - that surah from its start.
    private var nowPlayingTarget: (surah: Surah, ayah: Int?)? {
        guard let surahID = nowPlaying.currentSurahNumber,
              let target = quranData.surah(surahID),
              nowPlaying.isPlaying || nowPlaying.isPaused else { return nil }
        let ayahID = nowPlaying.isPlayingSurah ? nil : nowPlaying.currentAyahNumber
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

        // Leaving for another position ends multi-select and clears a live query, exactly like a surah jump.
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
        withAnimation(.easeInOut) {
            if swapsSurah { swappedSurah = target.surah }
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
        goTo(surah: target, ayah: min(max(ayahID, 1), max(1, target.numberOfAyahs)))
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

        // Reset the per-surah reading state either way.
        isSelectingAyahs = false
        selectedAyahs = []
        searchText = ""
        pendingScrollAfterSearchClear = nil
        placeBeforeSearch = nil
        scrollDown = nil
        visibility.resetScrollTracking()
        visibility.setAnchor(nil)
        // A surah swap opens at its own target (the top), so a stale mode-switch anchor must not win.
        modeSwitchAyah = nil
        // Nor a stale MARK. The tap-mark survives a programmatic page turn (a search hit keeps its own),
        // and a mode switch lands on the marked ayah before anything else - so a mark left in the surah
        // being left sent Read as List back to THAT surah after a pick (2026-10-20). A picked surah opens
        // from its top with nothing marked.
        if highlightedAyah != nil { highlightedAyah = nil }

        if let onSelectSurah {
            // Column navigation: the parent owns the detail, so let it swap the surah.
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
            withAnimation(.easeInOut) {
                swappedSurah = targetSurah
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

                    // The pair are equals: a long name takes a second line rather than coming out
                    // smaller than the one across from it (Abu, 2026-12-10: "it's chopped").
                    Text(targetSurah.map { "\($0.id) - \($0.displayName)".localizedDigits } ?? endNote)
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

/// Picks the Arabic riwayah, organized the way the science is: one entry per QIRAAH
/// (the reader - Nafi, Ibn Kathir, ...), opening to that reader's two riwayat. Hafs
/// appears twice on purpose: inside Asim with Shu'bah, and as its own top-level entry,
/// because it is the default text virtually every user reads.
///
/// Selecting any riwayah applies immediately - including the 12 whose TEXT is beta.
/// The riwayah itself is never "beta" (its printed mushaf is exact and always
/// available); the beta-text consent happens where text would actually render
/// (`BetaTextConsentCard`), not here at selection time.
struct ArabicTextRiwayahPicker: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Binding var selection: String
    /// Renders as a labeled row (title leading, current riwayah trailing) for Forms and sheets,
    /// opening the SAME nested qiraah menu the comparison bar chip uses - one picker grammar
    /// everywhere. `false` = the bare glass chip for toolbars/bars.
    var useMenuRow: Bool = false
    /// The row's leading title (`useMenuRow`).
    var title: String = String(localized: "Arabic Riwayah")
    /// Whether Hafs is offered. Off for a picker that chooses what to compare AGAINST Hafs.
    var includeHafs: Bool = true
    /// A compact side card ("A" / "B") for head-to-head pickers: the side letter over the current
    /// riwayah, on a soft accent tile. The same nested menu opens from it (user rule: every
    /// riwayah picker in the app is this one).
    var sideLabel: String? = nil
    /// The side card as one short line ("Warsh", "Hafs") in a capsule: the Qiraat Explorer's band,
    /// where the full "Hafs an Asim (default)" truncated and the side letter said nothing.
    var compactLabel: Bool = false

    /// Drops the " (default)" suffix of the Hafs label: the page reader's bar sets it, where the
    /// suffix cost the search pill its word beside the legend on a 700 pt Mac window and an iPad
    /// mini (the toolbar title already says which riwayah is open).
    var omitsDefaultSuffix: Bool = false

    /// The reader's own bar: the menu opens on an "About" row that raises the riwayah's qiraah card
    /// at the chip (`riwayahCard`): its imam, his city, birth, death and age, and its two narrators.
    var aboutCard: Bool = false
    #if os(iOS)
    /// The readers' place holds it as its third part (`ReaderPlaceBar`): the short name, over "Qiraah" in the pill.
    var placeStyle: ReaderPlaceStyle? = nil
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
        content
    }

    @ViewBuilder
    private var content: some View {
        #if os(iOS)
        if let sideLabel, compactLabel {
            Menu {
                qiraahMenuContent
            } label: {
                HStack(spacing: 5) {
                    Text(QiraatProfiles.shortName(of: selection).localizedDisplay)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .padding(.horizontal, 10)
                .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Side \(sideLabel): \(currentLabel)")
        } else if let sideLabel {
            Menu {
                qiraahMenuContent
            } label: {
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
            }
            .buttonStyle(.plain)
        } else if useMenuRow {
            // The comparison bar's nested-menu picker (Hafs up top, then one submenu per qiraah), in
            // row form for Forms and sheets: title leading, the current riwayah trailing, the whole
            // row the tap target. This replaced a flat grouped `Picker` that lost the per-qiraah
            // structure - the nested menu is THE riwayah picker everywhere it appears.
            Menu {
                qiraahMenuContent
            } label: {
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
            }
        } else {
            Menu {
                if aboutCard {
                    // Nearest the chip: the menu opens upward from the reader's bar.
                    Section {
                        Button {
                            settings.hapticFeedback()
                            showsAbout = true
                        } label: {
                            Label(String(localized: "About \(Settings.Riwayah.option(for: selection).displayLabel(omitsDefaultSuffix: true))"),
                                  systemImage: "info.circle")
                        }
                    }
                }
                qiraahMenuContent
            } label: {
                if let placeStyle {
                    ReaderPlaceLabel(style: placeStyle, alignment: .trailing,
                                     title: QiraatProfiles.shortName(of: selection).localizedDisplay,
                                     caption: placeStyle == .pill ? String(localized: "Qiraah") : nil,
                                     opens: placeStyle == .strip)
                    .modifier(PlaceTouch(style: placeStyle))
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
                    // `interactive: false` matters on a MENU label. Interactive Liquid Glass plays its own
                    // press response, and to do that it wants the touch - which leaves the chip looking like a
                    // button that highlights and does nothing while the menu never opens. The Menu supplies the
                    // press feedback itself, so the glass has nothing to add here anyway.
                    .conditionalGlassEffect(interactive: false)
                }
            }
            .riwayahCard(isPresented: $showsAbout, tag: selection, accent: settings.accentColor.color)
        }
        #else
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
        #endif
    }

    /// Hafs standalone, then the riwayat in the remembered sort (`Settings.Riwayah.PickerSort`): one
    /// submenu per qiraah, or one flat list, with Sort By at the foot of the menu. iOS-only: watchOS
    /// has no `Menu`, and its picker (above) is a flat grouped list already.
    #if os(iOS)
    /// The sort every copy of this picker shares (Abu, 2026-11-01: "sort by default, alphabetical,
    /// most common, date, and 7 + 3").
    @AppStorage("riwayahPickerSort") private var sortRaw = Settings.Riwayah.PickerSort.classical.rawValue

    private var sort: Settings.Riwayah.PickerSort {
        Settings.Riwayah.PickerSort(rawValue: sortRaw) ?? .classical
    }

    private var sortBinding: Binding<Settings.Riwayah.PickerSort> {
        Binding(
            get: { sort },
            set: { newValue in
                guard newValue != sort else { return }
                settings.hapticFeedback()
                sortRaw = newValue.rawValue
            }
        )
    }

    @ViewBuilder
    private var qiraahMenuContent: some View {
        let current = Settings.Riwayah.canonicalTag(selection)
        // The standalone Hafs entry keeps its full "(default)" label but drops the death-year
        // subtitle - that detail belongs on the copy INSIDE the Asim submenu, where Hafs sits next
        // to Shubah and the dates mean something (user rule). It leads in every sort: it is the
        // default, and the one riwayah nearly everyone wants in one tap.
        if includeHafs {
            qiraahButton(
                Settings.Riwayah.option(for: Settings.Riwayah.hafsTag),
                current: current,
                hideDetail: true
            )
        }

        let options = Settings.Riwayah.textOptions
        if sort.isFlat {
            // Alphabetical and Most Common: every verified riwayah in one list (Hafs is the standalone
            // row above, not repeated), the beta ones behind their door in the same order.
            let flat = Settings.Riwayah.sortedOptions(options, by: sort)
                .filter { $0.tag != Settings.Riwayah.hafsTag }
            ForEach(flat.filter { !$0.beta }, id: \.tag) { option in
                qiraahButton(option, current: current)
            }

            let beta = flat.filter(\.beta)
            if !beta.isEmpty {
                Menu {
                    ForEach(beta, id: \.tag) { option in
                        qiraahButton(option, current: current)
                    }
                } label: {
                    Label("Beta Riwayat", systemImage: "testtube.2")
                }
            }
        } else {
            // The four verified qiraat on the menu itself; the six beta ones behind one Beta Riwayat
            // door once beta text is unlocked (2026-10-21): eleven rows were the picker's longest menu.
            let groups = Settings.Riwayah.groups(options, sortedBy: sort)
            ForEach(groups.filter { !$0.isBeta }) { group in
                teacherMenu(group, current: current)
            }

            let beta = groups.filter(\.isBeta)
            if !beta.isEmpty {
                Menu {
                    ForEach(beta) { group in
                        teacherMenu(group, current: current)
                    }
                } label: {
                    Label("Beta Riwayat", systemImage: "testtube.2")
                }
            }
        }

        Divider()

        // The order of the riwayat above. A submenu rather than inline rows: the picker's job is
        // choosing a riwayah, and five sort rows under the riwayat would double the menu.
        Menu {
            Picker("Sort By", selection: sortBinding) {
                ForEach(Settings.Riwayah.PickerSort.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
        } label: {
            Label("Sort By", systemImage: "arrow.up.arrow.down")
            Text(sort.title)
        }
    }

    /// One qiraah's submenu: its riwayat, the teacher's name and dates on the door.
    @ViewBuilder
    private func teacherMenu(_ group: Settings.Riwayah.Group, current: String) -> some View {
        Menu {
            ForEach(group.options.filter { includeHafs || !$0.tag.isEmpty }, id: \.tag) { option in
                qiraahButton(option, current: current)
            }
        } label: {
            // The Arabic interface names the imam once, in Arabic; English keeps both names.
            Label(
                AppLanguage.isArabicScript ? group.teacherArabic : "\(group.teacher.markedName) - \(group.teacherArabic)",
                systemImage: group.options.contains(where: { $0.tag == current }) ? "checkmark" : "book.closed"
            )

            // The menu subtitle line: where the imam taught, and when he died.
            if let detail = Settings.Riwayah.teacherDetail(group.teacher) {
                Text(detail)
            }
        }
    }
    #endif

    @ViewBuilder
    private func qiraahButton(_ option: Settings.Riwayah.Option, current: String, hideDetail: Bool = false) -> some View {
        Button {
            choose(option)
        } label: {
            HStack {
                if option.tag == current {
                    Image(systemName: "checkmark")
                }

                // Beta riwayat only appear here at all once beta text is unlocked, and then
                // they carry the marker so the unverified text is never picked unknowingly.
                Text(option.beta ? String(localized: "\(option.displayLabel()) (Beta)") : option.displayLabel())
            }
            .font(.caption)

            // The menu subtitle: the riwayah's Arabic name, then the rawi's own death year
            // (the standalone Hafs entry omits it). The Arabic interface already titles the row
            // with the Arabic name, so its subtitle is the year alone.
            if !hideDetail, let detail = option.narratorDetail {
                Text(AppLanguage.isArabicScript ? detail : "\(option.arabic) · \(detail)")
            }
        }
    }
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

/// The reader's Legend button. It explains BOTH color codes a page can wear, the tajweed rules on the
/// letters and the theme washes behind the ayahs (Abu, 2026-09-20), and since 2026-11-01 the stop signs
/// printed over the words (`QuranStopSignsLegendView`). The sheet's picker switches between the three,
/// and each color side leads with its own switch.
///
/// Always up since 2026-10-10 (Abu agreed). It used to show only while a color code was on, so turning
/// tajweed off from its own switch made the button vanish, and the sheet had to send people to
/// Settings to undo it: the door closed behind them, and the bar re-laid itself out around the gap.
/// With nothing colored the dots go grey, so the button reads "colors are off" instead of pretending
/// to explain the page, and the sheet opens on the switch that can color it. Simple Mode is the one
/// exception: it folds the button away while nothing is colored (Quran Settings still holds both
/// switches, so it is not the only way back).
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

    /// Whether the reader shows the button: always, but under Simple Mode only while it has a color
    /// code to explain.
    static func isVisible(tajweedApplies: Bool, themesApply: Bool) -> Bool {
        !Settings.shared.hides(.legendPill, unless: tajweedApplies || themesApply)
    }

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
        ReaderBarCell {
            ZStack {
                ForEach(Array([Color.red, .orange, .yellow, .green, .blue].enumerated()), id: \.offset) { index, item in
                    let angle = Double(index) / 5 * 2 * .pi - .pi / 2
                    Circle()
                        .fill(colorsOff ? Color.secondary.opacity(0.55) : item)
                        .frame(width: 8.5, height: 8.5)
                        .offset(x: cos(angle) * 9, y: sin(angle) * 9)
                }
            }
            .frame(width: 27, height: 27)
            .animation(.easeInOut(duration: 0.2), value: colorsOff)
        }
    }

    var body: some View {
        face
        // The dots' state in words, for VoiceOver: grey alone must not carry it.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(colorsOff ? "Legend, colors off" : "Legend")
        .accessibilityHint(colorsOff ? "Turns on tajweed colors or theme highlights" : "Explains the colors on the page")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            settings.hapticFeedback()
            showingSheet = true
        }
        // Plain gestures, not a Button: a Button's tap would ALSO fire on release after the long press,
        // opening the peek and the full sheet together. Exclusive gestures give the hold to the peek
        // and the tap to the sheet, cleanly.
        .onTapGesture {
            settings.hapticFeedback()
            showingSheet = true
        }
        .onLongPressGesture(minimumDuration: 0.35) {
            settings.hapticFeedback()
            showingQuickPeek = true
        }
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

/// PAGE MODE, which is the half of this view the 2026-10-07 fold fix touched. `SurahView` owns the
/// navigation bar and mirrors the reader's fold out through `pageChromeCollapsed`; the bug was that
/// leaving the tab left that flag set, so the Quran tab came back with its bar hidden and glitched on
/// the first touch. Switch away from this preview and back to confirm the bar always returns.
#Preview("Surah - page mode (fold mirrors to the nav bar)") {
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
    PlaybackVisibility.shared.update(showsBar: true)
    return AlIslamPreviewContainer {
        SurahView(surah: surah)
            .onDisappear { AlIslamPreviewData.restoreSeededDefaults() }
    }
}
#endif

/// The ayah ids the reading list shows under a search, nil while nothing narrows it. A reference the
/// list writes while it is built, without invalidating the view (see `SurahView.listedSearchResults`).
final class ListedAyahIDs {
    var ids: [Int]?
}

/// The ayahs on the mushaf page (or spread) on screen, which the page reader reports as it turns
/// (`SurahPageReader.onScreenAyahs`): a reference, so a turn writes it without invalidating the view
/// (the anchor's write right after it re-renders the host anyway).
final class OnScreenAyahRefs {
    var refs: [HighlightedAyahRef] = []
}

/// A Bool the view can write from a scroll callback without invalidating itself (see `SurahView`).
final class TouchFlag {
    var value = false { didSet { if value && !oldValue { touches += 1 } } }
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
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.confirmationDialog("Convert Qiraah to Hafs an Asim?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Yes") {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut) {
                    Settings.shared.displayQiraah = Settings.Riwayah.hafsTag
                }
            }

            Button("No") {
                Settings.shared.hapticFeedback()
            }
        } message: {
            Text("Are you sure? This will convert the qiraah back to Hafs an Asim.")
        }
    }
}

#if os(iOS)
/// Hands the title pill the text size it is being laid out at. `ShrinkTogether` tries smaller sizes through
/// the environment, and the pill's Arabic is sized by number (`NavigationTitlePill.pointSize`), which only
/// follows if it reads the size from inside the try.
private struct SurahTitlePillText<Content: View>: View {
    @ViewBuilder let content: (DynamicTypeSize) -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View { content(typeSize) }
}

/// A choice for `ViewThatFits` that asks for a point less than it takes. `ViewThatFits` chooses twice: for the room, then
/// again in exactly the width its choice reported, where a third of a point of rounding made the same choice "not fit" and
/// the shorter one was drawn, off centre in the longer one's place (Al-Ankabut lost "The Spider", 2026-12-23).
private struct HairlineSlack: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let whole = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        guard let width = proposal.width else { return CGSize(width: whole.width - 1, height: whole.height) }
        return width >= whole.width - 1 ? whole : subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let choice = subviews.first else { return }
        let whole = choice.sizeThatFits(.unspecified)
        choice.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                     proposal: bounds.width >= whole.width - 1 ? .unspecified : ProposedViewSize(bounds.size))
    }
}

/// Offers the title pill a width of its own choosing. A `Menu` in the bar's title place asks its label only
/// for the size it would like, never saying how much room there is, so a long name was drawn over the
/// buttons on either side.
///
/// The room is taken whole and the pill centred in it, so every surah's title keeps one centre, midway
/// between the back button and the pair on the other side. Left to the bar, a name that no longer fitted the
/// middle of the screen went hard against the back button, and a short one did not: the title jumped from
/// surah to surah as the pages turned.
private struct TitlePillRoom: Layout {
    let width: CGFloat
    /// The pill stands at the start of the room, beside the back button.
    var leading = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let pill = subviews.first?.sizeThatFits(offer) else { return .zero }
        return CGSize(width: width.isFinite ? width : pill.width, height: pill.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: leading ? bounds.minX : bounds.midX, y: bounds.midY),
                              anchor: leading ? .leading : .center, proposal: offer)
    }

    private var offer: ProposedViewSize { ProposedViewSize(width: width, height: nil) }
}
#endif
