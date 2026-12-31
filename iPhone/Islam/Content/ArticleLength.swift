import SwiftUI

// Every article in two lengths (Abu, 2026-11-25: "We should do that for every single article have a
// setting picker that says long or short articles by default short and have a button at the top to read
// full article or short (defaults each time to whatever the setting was) and ask if they wanna change in
// settings. So we need to create a short and long version of each article").
//
// One source, two readings. A part only one version shows is marked where it is written, and everything
// unmarked is in both:
// - a data-backed article's section: `ArticleSection("HEADING", only: .long, [ ... ])`;
// - one block of a section: `.longOnly(.text("..."))`, `.shortOnly(.text("..."))`;
// - a view-based page's sections: `ArticleOnly(.long) { Section(header: ArticleHeader("...")) { ... } }`,
//   whole Sections only, never a row: a row that is a branch makes the List build every row of the page
//   on each update (see `OneRow`).
// The corpus builder (Scripts/build_islam_corpus.py) reads the same marks. The search and the Ask AI read
// the long version, each section flagged when only the long version shows it (a hit there opens the page
// long), and it writes `ArticleLengths.minutes` (ArticleLengths.swift) for the pages written twice: the
// pages that draw the switch, the first row of the page (`ArticleLengthSection`).
//
// A third reading, Diagrams (Abu, 2026-11-29: "add a third option in picker: short full diagrams which
// shows important diagrams and key terms"): the page's summary card and then nothing but its diagrams
// and key terms (`ArticleBlock.isVisual`), each under the heading it sits under in the full article. It
// needs no marks: a data-backed page filters its own blocks (`ArticleSection.shown`), and a view-based
// page is swapped for the list of its cards the corpus builder writes (`ArticleVisuals`, iPhone only).

/// Which version of an article is on screen.
enum ArticleLength: String, CaseIterable, Sendable {
    case short, long
    /// The page's diagrams and key terms alone.
    case diagrams

    /// What every article opens in: Islam Settings, Libraries. Short until the reader says otherwise.
    static var preferred: ArticleLength {
        ArticleLength(rawValue: Settings.shared.islamArticleLengthRaw) ?? .short
    }

    /// The version whose prose this one reads: the diagrams are the full article's.
    var prose: ArticleLength { self == .short ? .short : .long }
}

/// What the top of a page reads and does: the version on screen and the ones the page has, how long
/// each takes, the choice, the question the switch asks after one (asked from the switch, so its
/// popover points at it), and the jump the contents make to a section.
struct ArticleLengthControl {
    /// The page's catalog id.
    let article: String
    let length: ArticleLength
    /// The versions the switch offers, in its order. One (a page written once, with no diagrams) is
    /// no switch.
    let versions: [ArticleLength]
    /// Nil for a page written once.
    let minutes: ArticleLengths.Minutes?
    /// How many diagrams and key terms the page has.
    let visuals: Int
    let choose: (ArticleLength) -> Void
    /// The version just chosen, while the question about making it the default is up.
    let asking: Binding<ArticleLength?>
    /// Scrolls the page to a section heading.
    let jump: (String) -> Void
    /// The page's own section headings, for a page the builder's contents table does not carry (a
    /// prophecy, a prophet's sign, a sunnah: `selectableArticleList(fallback:)`).
    var headings: [String] = []
    /// The minutes a page written once takes, when the page can say (a page built at runtime counts its
    /// own words): the line under "Full Article" beside its Diagrams.
    var onceMinutes: Int? = nil
}

private struct ArticleLengthKey: EnvironmentKey {
    /// A page with no switch (not an article, or one written once) shows everything but what only a
    /// short version shows.
    static let defaultValue: ArticleLength = .long
}

private struct ArticleLengthControlKey: EnvironmentKey {
    static let defaultValue: ArticleLengthControl? = nil
}

private struct ArticleOpensLongKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The version the page shows (`ArticleLengthPage`).
    var articleLength: ArticleLength {
        get { self[ArticleLengthKey.self] }
        set { self[ArticleLengthKey.self] = newValue }
    }

    /// The top of the page: its switch and its contents, for a page with an article id.
    var articleLengthControl: ArticleLengthControl? {
        get { self[ArticleLengthControlKey.self] }
        set { self[ArticleLengthControlKey.self] = newValue }
    }

    /// Set by a search result that found its words where only the long version has them: the page
    /// opens long, whatever the setting, so the words are there to land on.
    var articleOpensLong: Bool {
        get { self[ArticleOpensLongKey.self] }
        set { self[ArticleOpensLongKey.self] = newValue }
    }
}

/// Sections of a view-based page that only one version shows. Goes round whole `Section`s: a branch
/// round a Section costs the List nothing, a branch round a row costs it every row.
struct ArticleOnly<Content: View>: View {
    @Environment(\.articleLength) private var length

    private let only: ArticleLength
    private let content: Content

    init(_ only: ArticleLength, @ViewBuilder content: () -> Content) {
        self.only = only
        self.content = content()
    }

    var body: some View {
        // The diagrams are a list of their own (`ArticleVisualsPage`); a page that has none to swap in
        // reads as the full article there.
        if length.prose == only {
            content
        }
    }
}

extension ArticleSection {
    /// One section as a version shows it: its index in the article (the row's identity, kept across a
    /// switch), its heading, and the blocks it draws, unwrapped.
    struct Shown {
        let index: Int
        let heading: String
        let rows: [Row]
    }

    struct Row {
        let index: Int
        let block: ArticleBlock
    }

    /// The sections `length` shows, each with the blocks it shows: a section marked for the other
    /// version is left out, and so is a block marked for it or one that draws no row here (a door this
    /// platform does not have, `drawsRow`). A section left with no rows is left out too.
    ///
    /// The diagrams are the full article's without its prose: each section keeps its diagrams and key
    /// terms (`ArticleBlock.isVisual`) and its links (`showsInDiagrams`), and SUMMARY its opening card,
    /// so the page still says what it is about.
    static func shown(_ sections: [ArticleSection], in length: ArticleLength) -> [Shown] {
        let prose = length.prose
        return sections.indices.compactMap { index in
            let section = sections[index]
            if let only = section.only, only != prose { return nil }
            var lead = length == .diagrams && section.heading == "SUMMARY"
            let rows = section.blocks.indices.compactMap { blockIndex -> Row? in
                guard let block = section.blocks[blockIndex].shown(in: prose), block.drawsRow else { return nil }
                if length == .diagrams, !block.showsInDiagrams {
                    guard lead else { return nil }
                    lead = false
                }
                return Row(index: blockIndex, block: block)
            }
            return rows.isEmpty ? nil : Shown(index: index, heading: section.heading, rows: rows)
        }
    }
}

extension ArticleBlock {
    /// The block as `length` draws it: unwrapped from its mark, or nil when only the other version
    /// shows it.
    func shown(in length: ArticleLength) -> ArticleBlock? {
        switch self {
        case .longOnly(let block): return length.prose == .long ? block.shown(in: length) : nil
        case .shortOnly(let block): return length.prose == .short ? block.shown(in: length) : nil
        default: return self
        }
    }

    /// A diagram or a key term: what the Diagrams version of a page keeps. The corpus builder keeps the
    /// same list (`VISUAL_CASES` in Scripts/build_islam_corpus.py) to count a page's cards and to write
    /// a view-based page's.
    var isVisual: Bool {
        switch self {
        case .term, .root, .stats, .chain, .timeline, .table, .tree, .isnad, .checklist, .versus,
             .gradeLadder, .countLadder, .readings, .facts, .scriptStages, .letterShapes,
             .qiraatJourney, .sevenAndSeven, .ahrufStair, .qiraatWithinAhruf, .sevenKinds, .qiraatMeaning, .figure,
             .holySite:
            return true
        case .longOnly(let block), .shortOnly(let block):
            return block.isVisual
        default:
            return false
        }
    }

    /// What the Diagrams version keeps besides the cards: the page's ways on, a door to another page or
    /// screen, a video, a link to the web, a picture (Abu, 2026-11-30: "for the diagrams picker also show
    /// other links like for ten qiraat the ten chains ... explore and YouTube videos ... everything
    /// shown that's not a huge wall of text"). Counted nowhere: the switch's "3 cards" are the cards.
    var showsInDiagrams: Bool {
        switch self {
        case .door, .row:
            return true
        case .longOnly(let block), .shortOnly(let block):
            return block.showsInDiagrams
        default:
            return isVisual
        }
    }
}

// MARK: - The switch

/// The top of an article, above SUMMARY: the switch between its versions (Abu, 2026-11-25: "Have a
/// picker or toggle or something at the top of each page that says short or long"; 2026-11-29: "add a
/// third option in picker: short full diagrams") and, under it, the page's contents, each line a jump
/// to its section (`ArticleContentsSection`). A data-backed page gets both from `ArticleSectionsView`;
/// a view-based page puts `ArticleLengthSection()` first in its List, before its SUMMARY. A page with
/// one version draws no switch, and a page of a section or two no contents.
struct ArticleLengthSection: View {
    @Environment(\.articleLengthControl) private var control

    init() {}

    var body: some View {
        // Branches round whole Sections: the List still counts the page's rows off their types.
        #if os(iOS)
        // The picture that opens the page (Figures/ScenePlaces.swift).
        if let control, let scene = ArticleScenes.placed(for: control.article) {
            Section {
                ArticleSceneCard(scene: scene)
            }
            .modifier(ArticleTopSpacing())
        }
        #endif
        if let control, control.versions.count > 1 {
            Section {
                ArticleLengthSwitch()
            }
            .modifier(ArticleTopSpacing())
        }
        ArticleContentsSection()
    }
}

/// The switch and the contents under it read as one block: the gap between two sections is the smaller
/// of the two they ask for, so the switch asks for a small one.
private struct ArticleTopSpacing: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, watchOS 10.0, *) {
            content.listSectionSpacing(10)
        } else {
            content
        }
    }
}

extension ArticleLength {
    /// The version's name on the switch. The full article is "Full" beside two others and spelled out
    /// when there is room.
    func switchTitle(among count: Int) -> String {
        switch self {
        case .short: return "Short"
        case .long: return count > 2 ? "Full" : "Full Article"
        case .diagrams: return "Diagrams"
        }
    }

    var switchSymbol: String {
        switch self {
        case .short: return "text.alignleft"
        case .long: return "text.justify.leading"
        case .diagrams: return "point.3.connected.trianglepath.dotted"
        }
    }
}

/// The switch's row (see `ArticleLengthSection`).
private struct ArticleLengthSwitch: View {
    @Environment(\.articleLengthControl) private var control
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // One container round the branch, so the row is one view whatever the page knows.
        ZStack {
            if let control {
                track(control)
            }
        }
        .frame(maxWidth: .infinity)
        .articleCardRow()
    }

    private func track(_ control: ArticleLengthControl) -> some View {
        let accent = appearance.accent
        // Three across leave no room for a name and its time on one line, and nor do the large text
        // sizes: the time goes under the name then. Chosen from the count and the size, never measured
        // (`ViewThatFits` in a List row sizes the row for its taller choice).
        let stacked = WatchMetric.pick(control.versions.count > 2 || typeSize >= .xxLarge, watch: true)
        return HStack(spacing: 3) {
            ForEach(control.versions, id: \.self) { length in
                segment(length, control: control, accent: accent, stacked: stacked)
            }
        }
        // Two or three names share a line: past this size they would be cut, not bigger.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(3)
        .background(shape(stacked).fill(accent.opacity(0.08)))
        .overlay(shape(stacked).strokeBorder(accent.opacity(0.16), lineWidth: 0.5))
        .modifier(ArticleLengthQuestion(asking: control.asking))
        .padding(.vertical, WatchMetric.pick(2, watch: 0))
    }

    /// A capsule round one line; two lines sit in a rounded rectangle, whose corners do not cut into
    /// the names.
    private func shape(_ stacked: Bool, inset: CGFloat = 0) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: (stacked ? 18 : 40) - inset, style: .continuous)
    }

    /// What sits beside or under a version's name: its reading time, or how many cards the diagrams
    /// are. Nil for the one version of a page written once.
    private func detail(_ length: ArticleLength, control: ArticleLengthControl) -> (shown: String, spoken: String)? {
        switch length {
        case .diagrams:
            let cards = AppLanguage.article(control.visuals == 1 ? "card" : "cards")
            return ("\(control.visuals) \(cards)", "\(control.visuals) \(cards)")
        case .short, .long:
            guard let minutes = control.minutes else {
                guard length == .long, let once = control.onceMinutes else { return nil }
                return ("\(once) \(AppLanguage.article("min"))", "\(once) \(AppLanguage.article("minutes"))")
            }
            let count = length == .short ? minutes.short : minutes.long
            return ("\(count) \(AppLanguage.article("min"))", "\(count) \(AppLanguage.article("minutes"))")
        }
    }

    private func segment(_ length: ArticleLength, control: ArticleLengthControl, accent: Color, stacked: Bool) -> some View {
        let selected = control.length == length
        let detail = detail(length, control: control)
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 1)) : AnyLayout(HStackLayout(spacing: 6))
        return Button {
            guard !selected else { return }
            Settings.shared.hapticFeedback()
            control.choose(length)
        } label: {
            layout {
                HStack(spacing: 5) {
                    // The watch's two names need the symbol's room ("S... 4 min", "F... 9 min").
                    #if !os(watchOS)
                    // At the largest sizes the name needs the symbol's room too ("Dia... 3 cards").
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: length.switchSymbol)
                            .font(.footnote.weight(.semibold))
                    }
                    #endif
                    Text(verbatim: AppLanguage.article(length.switchTitle(among: WatchMetric.pick(control.versions.count, watch: 3))))
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))
                }
                if let detail {
                    Text(verbatim: detail.shown)
                        .font(.footnote.monospacedDigit())
                        .foregroundColor(selected ? accent.opacity(0.85) : .secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundColor(selected ? accent : .secondary)
            // The chosen version's ground is as tall as the track, whichever name shrinks.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, WatchMetric.pick(stacked ? 6 : 10, watch: 2))
            .padding(.vertical, WatchMetric.pick(stacked ? 7 : 8, watch: 3))
            .background(shape(stacked, inset: 3).fill(selected ? accent.opacity(0.18) : Color.clear))
            .contentShape(shape(stacked, inset: 3))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: AppLanguage.article(length.spokenTitle)))
        .accessibilityValue(Text(verbatim: detail?.spoken ?? ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension ArticleLength {
    fileprivate var spokenTitle: String {
        switch self {
        case .short: return "Short version"
        case .long: return "Full article"
        case .diagrams: return "Diagrams and key terms"
        }
    }

    /// The question the switch asks after this version is chosen, and the answer that makes it the
    /// setting.
    fileprivate var question: (title: String, always: String) {
        switch self {
        case .short: return ("Open Every Article Short?", "Always Open Short Versions")
        case .long: return ("Open Every Article in Full?", "Always Open Full Articles")
        case .diagrams: return ("Open Every Article as Diagrams?", "Always Open Diagrams")
        }
    }
}

/// The question the switch asks when it is moved away from the setting: make that the default? On the
/// switch itself, so on iOS 26 its popover rises from the control the reader just touched.
private struct ArticleLengthQuestion: ViewModifier {
    @Binding var asking: ArticleLength?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(AppLanguage.article((asking ?? .long).question.title),
                                isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                                titleVisibility: .visible) {
                if let asking {
                    Button(AppLanguage.article(asking.question.always)) {
                        Settings.shared.islamArticleLengthRaw = asking.rawValue
                    }
                    Button(AppLanguage.article("Don’t Ask Again")) {
                        Settings.shared.islamArticleLengthNoAsk = true
                    }
                    Button(AppLanguage.article("Just This Article"), role: .cancel) {}
                }
            } message: {
                // The watch has no Islam Settings page to send anyone to. Its question is the title and
                // the buttons; switching back asks again, which is how it is changed there.
                #if os(iOS)
                Text(verbatim: AppLanguage.article("Articles open in the version set in Islam Settings, under Libraries, and you can change it there at any time."))
                #endif
            }
    }
}

// MARK: - The page

/// What `selectableArticleList` adds to an article page: the version on screen (each visit opens on the
/// setting's), the control the top of the page reads (its switch and its contents), and the state of
/// the question the switch asks when it is moved away from the setting: make that the default?
/// (`ArticleLengthQuestion`, on the switch.)
struct ArticleLengthPage: ViewModifier {
    let article: String?
    @ObservedObject var handle: ArticleScrollHandle
    /// The page's scroll, for the contents' jumps.
    let proxy: ScrollViewProxy
    /// A generated page's own sections (`selectableArticleList(fallback:)`), whose headings are its
    /// contents.
    var fallback: IslamArticle? = nil
    /// The cards of a page that counts its own (a Miracles of the Quran article,
    /// `searchablePage(visuals:)`); 0 for the rest.
    var counted = 0

    @Environment(\.articleOpensLong) private var opensLong
    /// The section the page opens on, when it opens on one (a search hit, a link).
    @Environment(\.articleScrollTarget) private var scrollTarget
    /// The version just chosen, while the question about making it the default is up.
    @State private var asking: ArticleLength?
    /// Set once the opening version is decided: coming back to the page from one it pushed must not
    /// undo a switch the reader made since.
    @State private var opened = false

    private var minutes: ArticleLengths.Minutes? { article.flatMap { ArticleLengths.minutes[$0] } }

    /// How many diagrams and key terms the page has: the builder's count for a corpus page, the cards
    /// of its own sections for a page built at runtime (`IslamArticle.Section.visuals`). None on the
    /// watch, which keeps to the two versions: a third segment does not fit its switch.
    private var visuals: Int {
        #if os(iOS)
        if let built = article.flatMap({ ArticleLengths.visuals[$0] }) { return built }
        return counted + (fallback?.sections.reduce(0) { $0 + $1.visuals } ?? 0)
        #else
        return 0
        #endif
    }

    /// The minutes a page built at runtime takes to read, at the builder's 220 words a minute
    /// (`ArticleLengths.minutes`): its prose, the quotes left out. Nil for the rest.
    private var onceMinutes: Int? {
        guard minutes == nil, let fallback else { return nil }
        let words = fallback.sections.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
        return max(1, Int((Double(words) / 220).rounded()))
    }

    /// A page built at runtime lists its own headings in its contents: every section in the article,
    /// and in the Diagrams version the ones that hold a card.
    private func headings(in length: ArticleLength) -> [String] {
        guard let fallback else { return [] }
        return fallback.sections
            .filter { length != .diagrams || $0.visuals > 0 }
            .map(\.landing)
            .filter { !$0.isEmpty }
    }

    /// The versions the page has, in the switch's order.
    private var versions: [ArticleLength] {
        (minutes == nil ? [.long] : [.short, .long]) + (visuals > 0 ? [.diagrams] : [])
    }

    /// The version on screen: the handle's, or what stands in for one this page does not have (a page
    /// written once is its full article; a page with no diagrams opens as the setting did before it
    /// had that choice, short).
    private func shown(_ versions: [ArticleLength]) -> ArticleLength {
        versions.contains(handle.length) ? handle.length : (versions.first ?? .long)
    }

    func body(content: Content) -> some View {
        let versions = versions
        let length = shown(versions)
        content
            .environment(\.articleLength, length)
            .environment(\.articleLengthControl, article.map { article in
                ArticleLengthControl(article: article, length: length, versions: versions, minutes: minutes,
                                     visuals: visuals, choose: { choose($0) }, asking: $asking,
                                     jump: { jump(to: $0) },
                                     headings: headings(in: length),
                                     onceMinutes: onceMinutes)
            })
            // The page's own: nothing it pushes opens long because this one did.
            .environment(\.articleOpensLong, false)
            .onAppear {
                guard !opened else { return }
                opened = true
                if versions.contains(.long), opensLong || landsOutsideVersion(length) { handle.length = .long }
                #if DEBUG
                // "-articleJump <HEADING>": what a tap on that line of the contents does, in the version
                // the page opened in (a section landing, `-articleSection`, always opens the full one).
                let arguments = ProcessInfo.processInfo.arguments
                if let index = arguments.firstIndex(of: "-articleJump"), arguments.indices.contains(index + 1) {
                    let heading = arguments[index + 1]
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { jump(to: heading) }
                }
                #endif
            }
    }

    /// The page opens on a section the version it would open in does not have (any way in: a search
    /// hit, a shared link, a door), so it opens in full: the landing would find no heading. The short
    /// version lacks what only the full article has, and the diagrams lack every section without one.
    private func landsOutsideVersion(_ length: ArticleLength) -> Bool {
        guard length != .long, let article, let target = scrollTarget, !target.isEmpty else { return false }
        if length == .diagrams { return true }
        guard let page = IslamArticles.all.first(where: { $0.id == article }) else { return false }
        let landing = page.sections.filter { $0.landing == target }
        return !landing.isEmpty && landing.allSatisfy { $0.only == .long }
    }

    private func choose(_ length: ArticleLength) {
        withAnimation(.easeInOut(duration: 0.2)) { handle.length = length }
        guard length != ArticleLength.preferred, !Settings.shared.islamArticleLengthNoAsk else { return }
        // After the switch has settled, so the question rises over the version it asks about.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { asking = length }
    }

    /// The contents' jump: the landing a search result makes (`ArticleScroll.land`), begun at once.
    private func jump(to heading: String) {
        ArticleScroll.land(on: heading, proxy: proxy, after: 0, handle: handle)
    }
}
