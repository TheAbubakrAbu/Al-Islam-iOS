#if os(iOS)
import SwiftUI

// A narrator's page, the index of every narrator, and the narrations carried by one chain
// (HadithNarrators.swift), reached from a chain of narrators (Abu, 2026-10-27: "click on each person
// in the chain and see where else they are mentioned and see how many they are in, how many sahih,
// daif, etc and how many Hadiths they narrated and show all of them"; "all chains that are the exact
// same"). The pages read what the pack shipped and list the rows through `HadithResolvedList`.
//
// Since 2026-11-22 (Abu: "when I click on a narrator one theres a progress view that loads", "make it
// look prettier and match the rest of the app ui", "more powerful and useful and stronger and better
// filtering and easy to do things", "instead of filtering being at the top right put it at the bottom
// right with a search bar similar to Arabic or Quran for narrators"): each page is whole on the frame
// it opens (the profile and the list of rows are two lookups in blocks already in memory, and no
// text is read until a row is drawn); each opens on the app's hero card; a narrator's counts are the
// buttons that narrow his list; and the search field sits at the foot with the options beside it.

// MARK: - One narrator

/// A narrator's narrations by the grader the reader goes by (`HadithGrader`), All Graders among them: his
/// grades are the ones his books' own pages count (`HadithGraderTable`).
@MainActor
enum HadithNarratorGrading {
    /// Every narration naming him, each with its grade.
    static func refs(id: Int) -> [HadithNarratorRef] {
        let refs = HadithNarratorStore.shared.refs(id: id)
        var books: [String: Book] = [:]
        return refs.map { ref in
            let book = books[ref.slug] ?? Book(slug: ref.slug)
            books[ref.slug] = book
            guard let grade = book.grade(numbered: ref.idInBook) else { return ref }
            return HadithNarratorRef(slug: ref.slug, idInBook: ref.idInBook, role: ref.role, grade: grade)
        }
    }

    /// A book's grades by the hadith's number (`HadithBookData.hadith(numbered:)` finds its row).
    @MainActor
    private final class Book {
        private let data: HadithBookData?
        private let grades: [UInt8]

        init(slug: String) {
            data = HadithCatalogBook.bySlug[slug].flatMap { HadithStore.shared.cachedBook(slug) ?? HadithStore.shared.book($0) }
            grades = data.flatMap { HadithPictureData.shared.book(slug, rows: $0.hadiths.count)?.grades } ?? []
        }

        func grade(numbered number: Int) -> HadithGradeCategory? {
            guard let row = data?.hadith(numbered: number)?.row, grades.indices.contains(row) else { return nil }
            return HadithGradeCategory(rawValue: Int(grades[row]))
        }
    }

    static func profile(_ profile: HadithNarratorProfile, refs: [HadithNarratorRef]) -> HadithNarratorProfile {
        var counts = [Int](repeating: 0, count: HadithGradeCategory.allCases.count)
        for ref in refs { counts[ref.grade.rawValue] += 1 }
        return profile.graded(counts)
    }

    /// The narrator last asked for: a popover's body asks each time it is drawn.
    private static var last: (grader: HadithGrader, profile: HadithNarratorProfile)?

    static func profile(id: Int) -> HadithNarratorProfile? {
        let grader = HadithGrader.current
        if let last, last.grader == grader, last.profile.id == id { return last.profile }
        guard let pack = HadithNarratorStore.shared.profile(id: id) else { return nil }
        let graded = profile(pack, refs: refs(id: id))
        last = (grader, graded)
        return graded
    }
}

/// What a narrator's page shows, read as the page is made: his profile and the list of every
/// narration naming him, each row knowing where he stands in its chain and what grade it is counted
/// under.
@MainActor
final class HadithNarratorPage: ObservableObject {
    let profile: HadithNarratorProfile?
    let list: HadithListModel
    /// Whom he narrated from and whom he passed it on to, for the river (`NarratorRiverSection`).
    let streams: (from: [NarratorStream], onto: [NarratorStream])

    /// `scope`: the book or the chapter whose narrators he was opened from. His list then opens
    /// held to it, his narrations there and no others, one tap from all of them: the book through
    /// its own chip in BOOKS, a chapter through the row that says so (`HadithListModel.held`).
    init(narratorID: Int, scope: HadithNarratorScope? = nil) {
        let found = HadithNarratorStore.shared.profile(id: narratorID)
        let refs = found == nil ? [] : HadithNarratorGrading.refs(id: narratorID)
        let profile = found.map { HadithNarratorGrading.profile($0, refs: refs) }
        self.profile = profile
        // A row says where he stands when it is an end of the chain; a middle link says nothing.
        let badges = Dictionary(uniqueKeysWithValues: HadithListModel.places.map { ($0.role, $0.title) })
        list = HadithListModel(requests: refs.map { ref in
            HadithListEntry.Request(slug: ref.slug, idInBook: ref.idInBook,
                                    secondaryBadge: ref.role == .link ? nil : badges[ref.role],
                                    role: ref.role, category: ref.grade)
        }, narrator: true)
        streams = profile.map { NarratorStream.all(of: $0) } ?? ([], [])
        guard let scope else { return }
        let slug = scope.book.slug
        if let chapter = scope.chapter {
            list.held = (Set(chapter.rows.map { "\(slug)-\($0)" }),
                         String(localized: "This chapter of \(scope.book.displayTitle)"))
        } else if list.books.count > 1, list.books.contains(where: { $0.book.slug == slug }) {
            list.hiddenBooks = Set(list.books.map(\.book.slug)).subtracting([slug])
        }
    }
}

/// One narrator: his name in both scripts, where he stands in the chains, his counts as the buttons
/// that narrow the list under them, the books he is found in, the other ways the shelf writes him,
/// then every narration naming him.
struct HadithNarratorView: View {
    let narratorID: Int
    var scope: HadithNarratorScope? = nil

    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue

    var body: some View {
        // Made again when the reader goes by another grader: every count and every row's grade follow it.
        HadithNarratorScreen(narratorID: narratorID, scope: scope)
            .id(grader)
    }
}

private struct HadithNarratorScreen: View {
    let narratorID: Int

    @StateObject private var page: HadithNarratorPage

    init(narratorID: Int, scope: HadithNarratorScope? = nil) {
        self.narratorID = narratorID
        _page = StateObject(wrappedValue: HadithNarratorPage(narratorID: narratorID, scope: scope))
    }

    var body: some View {
        ZStack {
            if let profile = page.profile {
                HadithNarratorContent(profile: profile, list: page.list, streams: page.streams)
            } else {
                EmptyStateView("This narrator's page could not be opened.",
                               symbol: "person.text.rectangle", tint: .orange, size: .page)
                    .padding()
            }
        }
        .openScreen(.hadithNarrator, id: "\(narratorID)")
        .navigationTitle(page.profile.map { $0.english.isEmpty ? $0.name : $0.english } ?? String(localized: "Narrator"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The page under its title: watches the list's model, so a count lights while the list is held to it.
private struct HadithNarratorContent: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openInstances

    let profile: HadithNarratorProfile
    @ObservedObject var list: HadithListModel
    let streams: (from: [NarratorStream], onto: [NarratorStream])

    @State private var door: NarratorRiverDoor?

    var body: some View {
        HadithResolvedList(
            model: list,
            emptyText: String(localized: "No narration naming this narrator could be read."),
            footnote: String(localized: "Counted ahead of time from the chains the app can read, nearly every narration in the books that carry them. A narrator is matched by his name as each narration writes it; the written forms of one man are joined only where a title, a case ending, a shorter form of his name under his own student, or a nisba tells them apart and nothing else does, and each joined form is listed above with its count. A name that could be two men is left apart.") + " " + HadithGrader.current.countingRule + " " + String(localized: "Sahih al-Bukhari and Sahih Muslim carry no grade line and count as sahih, as the collections are.")
        ) {
            hero
            NarratorRiverSection(profile: profile, from: streams.from, onto: streams.onto, door: $door)
            books
            forms
        }
        .pushDestination(item: $door) { door in
            NarratorRiverDestination(door: door, profile: profile, screens: openScreens, instances: openInstances)
        }
        #if DEBUG
        // `-openNarratorRiver everyone|road` (with a narrator's page open): what the river opens. Headless
        // verification only.
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-openNarratorRiver"), arguments.indices.contains(index + 1) else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            switch arguments[index + 1] {
            case "everyone": door = .everyone
            case "road":
                if case let .narrator(id)? = streams.onto.first?.end { door = .road(.link(teacher: profile.id, student: id)) }
            default: Int(arguments[index + 1]).map { door = .narrator($0) }
            }
        }
        #endif
    }

    // MARK: The hero

    /// "COMPANION" over the name in both scripts, how much he narrates, then his counts.
    private var hero: some View {
        let generation = HadithNarratorGeneration.label(profile.generation)
        let summary = String(localized: "\(profile.narrations) narrations") + " · " + String(localized: "\(profile.books.count) books")
        return ResourceHeroSection(ResourceHero(
            eyebrow: (generation.isEmpty ? String(localized: "Narrator") : generation).localizedUppercase,
            systemImage: "person.text.rectangle.fill",
            headline: profile.english.isEmpty ? profile.name : profile.english,
            arabic: profile.english.isEmpty ? nil : profile.name,
            message: summary
        ) {
            VStack(alignment: .leading, spacing: 10) {
                // Where he stands: the four places of a chain, which between them are every
                // narration naming him. Two to a row, so each name keeps one line; one to a row
                // where a count would not fit its half, never a count shrunk beside the others
                // (Abu, 2026-12-10: "it's chopped"). A row's tiles share its height.
                FittingColumnsGrid(columns: 2, spacing: 8) {
                    ForEach(HadithListModel.places, id: \.role) { entry in
                        place(entry.role, count(entry.role), entry.title)
                    }
                }

                let grades = HadithGradeCategory.allCases.filter { profile.count($0) > 0 }
                if grades.count > 1 {
                    // The grades as one bar (Abu, 2026-12-07: "theres gotta be even more places"), in
                    // the reader's grade colours, so how much of what he narrates is sound shows before
                    // any count is read. The chips under it carry the names and the figures.
                    DataSplitBar(parts: grades.map { category in
                        DataSplitBar.Part(id: "\(category.rawValue)", value: Double(profile.count(category)),
                                          color: Self.gradeColor(category),
                                          spoken: HadithShare.graded(profile.count(category), category, of: profile.narrations))
                    }, height: 8)
                }
                if !grades.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(grades, id: \.rawValue) { category in
                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) { list.grade = list.grade == category ? nil : category }
                            } label: {
                                Text(verbatim: HadithShare.graded(profile.count(category), category, of: profile.narrations))
                                    .monospacedDigit()
                            }
                            .buttonStyle(.accentChip(filled: list.grade == category))
                            .accessibilityAddTraits(list.grade == category ? .isSelected : [])
                        }
                    }
                }

                if let beside = profile.countBesideBaqi {
                    Text(beside)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Tap a count to see only those narrations. A chain that stops at this narrator, with no one named above, counts under Top of the Chain.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 2)
        }.folding(.message))
    }

    /// A grade's colour in the split bar: the verdict ladder's own for the three grades, greys for
    /// the rest, which are not a step on it.
    static func gradeColor(_ category: HadithGradeCategory) -> Color {
        switch category {
        case .sahih: return HadithVerdictTier.sahih.color
        case .hasan: return HadithVerdictTier.hasan.color
        case .daif: return HadithVerdictTier.daif.color
        case .differ: return Color.primary.opacity(0.45)
        case .other: return Color.primary.opacity(0.3)
        case .none: return Color.primary.opacity(0.15)
        }
    }

    /// How many of his narrations stand at a place, as the pack counted them.
    private func count(_ role: HadithNarratorRef.Role) -> Int {
        switch role {
        case .top: return profile.fromProphet
        case .end: return profile.ends
        case .teacher: return profile.teacher
        case .link: return max(0, profile.narrations - profile.fromProphet - profile.ends - profile.teacher)
        }
    }

    /// One place in the chain as a tile: the count over its name, lit while the list is held to it.
    /// A tap holds the list to it, a second tap lets go. A place he never stands in cannot be chosen.
    private func place(_ role: HadithNarratorRef.Role, _ count: Int, _ title: String) -> some View {
        let active = list.role == role
        let accent = appearance.accent
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { list.role = active ? nil : role }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(count.formatted())
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(active ? .white : accent)
                    .lineLimit(1)
                Text(title)
                    .font(.caption2)
                    .foregroundColor(active ? Color.white.opacity(0.9) : .secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    // No ideal width of its own: it wraps, so the count alone decides the columns.
                    .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(active ? AnyShapeStyle(accent) : AnyShapeStyle(Color.primary.opacity(0.05)))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .opacity(count == 0 ? 0.5 : 1)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: The books

    /// The books he is found in, one chip each with its count, in the shelf's order: a tap shows that
    /// book's narrations alone, a second tap every book's again.
    @ViewBuilder
    private var books: some View {
        if list.books.count > 1 {
            Section {
                // The books by how much of him each holds, the most first (Abu, 2026-12-07): the chips
                // under it, in the shelf's order, are what choose.
                let ranked = list.books.sorted { $0.count > $1.count }.prefix(8)
                DataRowChart(bars: ranked.map { entry in
                    DataBar(id: entry.book.slug, label: entry.book.displayTitle, value: Double(entry.count),
                            spoken: String(localized: "\(entry.count) narrations"))
                }, rowHeight: 24, labelLimit: 150)
                .padding(.vertical, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(list.books, id: \.book.slug) { entry in
                            let only = isOnly(entry.book.slug)
                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) {
                                    list.hiddenBooks = only ? [] : Set(list.books.map(\.book.slug)).subtracting([entry.book.slug])
                                }
                            } label: {
                                Text(verbatim: "\(entry.book.displayTitle) \(entry.count.formatted())")
                                    .monospacedDigit()
                            }
                            .buttonStyle(.accentChip(filled: only))
                            .accessibilityAddTraits(only ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 16)
                }
                // Edge to edge inside the card, so a chip slides out under the card's own edge.
                .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
            } header: {
                SectionPillHeader(title: String(localized: "Books").localizedUppercase, count: list.books.count)
            }
        }
    }

    /// Whether the list is held to this book alone.
    private func isOnly(_ slug: String) -> Bool {
        list.hiddenBooks.count == list.books.count - 1 && !list.hiddenBooks.contains(slug)
    }

    // MARK: The written forms

    /// The written forms joined into this page (Abu, 2026-10-31: "Aisha has 58?? ... make sure to
    /// normalize"): each with how many narrations write him so, so the join is in plain sight.
    @ViewBuilder
    private var forms: some View {
        if !profile.forms.isEmpty {
            Section {
                FlowLayout(spacing: 6) {
                    ForEach(Array(profile.forms.enumerated()), id: \.offset) { _, form in
                        HStack(spacing: 6) {
                            Text(form.name)
                                .font(appearance.islamArabicFont(base: 17, relativeTo: .footnote))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundStyle(.primary)
                            Text(form.count.formatted())
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundColor(appearance.accent)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .contentSurface(interactive: false, inRow: true, chip: .caption)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.vertical, 2)
            } header: {
                SectionPillHeader(title: String(localized: "Also Written As").localizedUppercase, count: profile.forms.count)
            } footer: {
                Text("Joined to this page by the shelf's own writing: a title set aside, the alef of the accusative, a shorter form of the name that only this narrator carries at that place in the chain or under that student, or a nisba dropped. The chain of each narration still shows the name as it writes it.")
            }
        }
    }
}

// MARK: - The narrators of one book, or of one chapter

/// The narrators named in the chains of one book, or of one of its chapters (Abu, 2026-11-23:
/// "Within each book at the bottom have narrators but only include if in the book ... would be nice
/// to have the same thing with each chapter"): who is named there, how often, and at which place of
/// the chain, counted inside that book or chapter alone (`HadithNarratorBookIndex`). The index of
/// narrators opens held to it (`HadithNarratorsIndexView(scope:)`), and a narrator opened from there
/// shows his narrations in it first (`HadithNarratorPage`).
struct HadithNarratorScope {
    struct Chapter {
        /// The chapter's id in its book.
        let id: Int
        /// The chapter's title as the reader sees it.
        let title: String
        /// The numbers (`idInBook`) of its narrations.
        let rows: [Int]
    }

    let book: HadithCatalogBook
    /// The chapter the scope is held to; nil for the whole book.
    let chapter: Chapter?
    /// By narrator id: everyone with a narration here, and no one else.
    let tallies: [Int: HadithNarratorTally]

    var count: Int { tallies.count }
    var isEmpty: Bool { tallies.isEmpty }

    /// The door's title, and the page's headline behind it.
    var title: String {
        chapter == nil ? String(localized: "Narrators in This Book") : String(localized: "Narrators in This Chapter")
    }

    /// How many narrators it holds, as the door's caption and the page's opening line.
    var caption: String { String(localized: "\(count) narrators named in its chains") }

    /// The scope counted, the book's index made first when it is not in hand: off the main thread
    /// (`HadithNarratorStore.bookIndex`). Also reads every profile once, so the page behind the
    /// door opens whole on its first frame (`HadithNarratorStore.allProfiles` keeps them). Empty
    /// for a book whose rows carry no chain the app reads.
    static func make(book: HadithCatalogBook, chapter: Chapter? = nil) -> HadithNarratorScope {
        let index = HadithNarratorStore.shared.bookIndex(slug: book.slug)
        _ = HadithNarratorStore.shared.allProfiles()
        return HadithNarratorScope(book: book, chapter: chapter, index: index)
    }

    /// The scope when the book's index is already made (a chapter opened from its book, a book
    /// come back to), else nil: nothing is walked, so the main thread may ask.
    static func ready(book: HadithCatalogBook, chapter: Chapter? = nil) -> HadithNarratorScope? {
        HadithNarratorStore.shared.cachedBookIndex(slug: book.slug).map {
            HadithNarratorScope(book: book, chapter: chapter, index: $0)
        }
    }

    private init(book: HadithCatalogBook, chapter: Chapter?, index: HadithNarratorBookIndex?) {
        self.book = book
        self.chapter = chapter
        tallies = chapter.map { index?.narrators(rows: $0.rows) ?? [:] } ?? index?.narrators ?? [:]
    }
}

/// The door to a book's or a chapter's narrators, at the foot of its page: the app's door row.
struct HadithScopedNarratorsDoor: View {
    private let settings = Settings.shared

    let scope: HadithNarratorScope
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            SettingsRowLabel(title: scope.title, systemImage: "person.text.rectangle.fill",
                             subtitle: scope.caption, showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Every narrator

/// What shapes the index of narrators, and the index as shaped: the search, the place in the chain,
/// the generation, the order and the grouping. Everything it reads was counted ahead of time
/// (HadithNarrators.qpk); a change files ten thousand profiles again, a millisecond or two.
@MainActor
final class HadithNarratorsIndexModel: ObservableObject {
    /// Where in the chain: the first narrator (who narrates from the Prophet ﷺ), one of the middle
    /// links, the last (the compiler's own teacher), or anywhere.
    enum Place: String, CaseIterable, Identifiable {
        case all, first, middle, last
        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return String(localized: "Anywhere in the Chain")
            case .first: return String(localized: "First: From the Prophet ﷺ")
            case .middle: return String(localized: "Middle Links")
            case .last: return String(localized: "Last: The Compilers' Teachers")
            }
        }

        /// How many of a narrator's narrations stand at this place: what his row counts, and what
        /// "Most Narrations" orders by, while the index is held to the place.
        func count(_ profile: HadithNarratorProfile) -> Int {
            switch self {
            case .all: return profile.narrations
            case .first: return profile.fromProphet
            case .last: return profile.teacher
            case .middle: return profile.narrations - profile.fromProphet - profile.ends - profile.teacher
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable {
        case narrations, name
        var id: String { rawValue }

        var title: String {
            switch self {
            case .narrations: return String(localized: "Most Narrations")
            case .name: return String(localized: "Name")
            }
        }
    }

    enum Grouping: String, CaseIterable, Identifiable {
        case generation, none
        var id: String { rawValue }

        var title: String {
            switch self {
            case .generation: return String(localized: "By Generation")
            case .none: return String(localized: "No Groups")
            }
        }
    }

    struct Bucket: Identifiable {
        let id: Int
        let title: String
        let rows: [HadithNarratorProfile]
    }

    let profiles: [HadithNarratorProfile]
    /// The generations the index holds, the Companions first and the unplaced last, with their counts.
    let generations: [(generation: Int, count: Int)]
    /// The book or chapter the index is held to: its narrators alone, each counted inside it. Nil
    /// for the whole shelf.
    let scope: HadithNarratorScope?

    @Published var query = "" { didSet { if query != oldValue { rebuild() } } }
    @Published var place: Place { didSet { if place != oldValue { rebuild() } } }
    /// The index held to one generation; nil shows them all.
    @Published var generation: Int? { didSet { if generation != oldValue { rebuild() } } }
    @Published var sort: Sort = .narrations { didSet { if sort != oldValue { rebuild() } } }
    @Published var grouping: Grouping = .generation { didSet { if grouping != oldValue { rebuild() } } }

    @Published private(set) var buckets: [Bucket] = []
    @Published private(set) var shown = 0

    /// What a typed name is looked for in, by the profile's place in `profiles`: the folded key and
    /// every other written form folded the same way, and the English without its apostrophes. Built
    /// once: off the main thread when the field is tapped (`warmSearch`), or by the first search when
    /// a letter arrives before that is done.
    private var haystacks: [(arabic: String, latin: String)] {
        if let madeHaystacks { return madeHaystacks }
        let made = Self.haystacks(of: profiles)
        madeHaystacks = made
        return made
    }
    private var madeHaystacks: [(arabic: String, latin: String)]?

    nonisolated private static func haystacks(of profiles: [HadithNarratorProfile]) -> [(arabic: String, latin: String)] {
        profiles.map { profile in
            (([profile.key] + profile.forms.map { HadithIsnadEnglish.fold($0.name) }).joined(separator: "\n"),
             latinFold(profile.english))
        }
    }

    /// The field was tapped: every name is folded off the main thread while the keyboard comes up
    /// (2026-12-26). The first letter typed used to fold all of them, several thousand, under the finger.
    func warmSearch() {
        guard madeHaystacks == nil else { return }
        let profiles = profiles
        Task { [weak self] in
            let made = await Task.detached(priority: .userInitiated) { Self.haystacks(of: profiles) }.value
            if let self, self.madeHaystacks == nil { self.madeHaystacks = made }
        }
    }

    init(place: Place = .all, scope: HadithNarratorScope? = nil) {
        let everyone = HadithNarratorStore.shared.allProfiles()
        let profiles = scope.map { scope in everyone.filter { scope.tallies[$0.id] != nil } } ?? everyone
        self.profiles = profiles
        self.scope = scope
        self.place = place
        var counts: [Int: Int] = [:]
        for profile in profiles { counts[profile.generation, default: 0] += 1 }
        generations = counts.keys.sorted(by: Self.generationOrder).map { ($0, counts[$0] ?? 0) }
        rebuild()
    }

    var isNarrowed: Bool {
        place != .all || generation != nil || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func reset() {
        place = .all
        generation = nil
        if !query.isEmpty { query = "" }
    }

    /// The Companions first, then each generation down, the unplaced last.
    private static func generationOrder(_ lhs: Int, _ rhs: Int) -> Bool {
        if lhs == 0 { return false }
        if rhs == 0 { return true }
        return lhs < rhs
    }

    /// How many of a narrator's narrations stand at a place: on the whole shelf (his profile's own
    /// counts), or inside the book or chapter the index is held to.
    func count(_ profile: HadithNarratorProfile, at place: Place) -> Int {
        guard let scope else { return place.count(profile) }
        guard let tally = scope.tallies[profile.id] else { return 0 }
        switch place {
        case .all: return tally.narrations
        case .first: return tally.fromProphet
        case .last: return tally.teacher
        case .middle: return tally.links
        }
    }

    /// Lower-case, the apostrophes of the hamza and 'ayn out, so "aishah" finds "A'ishah".
    nonisolated static func latinFold(_ text: String) -> String {
        text.foldedForLatinSearch.filter { $0 != "-" }
    }

    private func rebuild() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var rows: [HadithNarratorProfile]
        if trimmed.isEmpty {
            rows = profiles
        } else {
            // The query folded as the index is (`HadithIsnadEnglish.fold` for Arabic, lower-case
            // Latin without apostrophes for English), matched against the name, its English and
            // every other written form.
            let arabic = trimmed.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
            let needle = arabic ? HadithIsnadEnglish.fold(trimmed) : ""
            let spellings = arabic ? [] : LatinSpelling.alternatives(of: Self.latinFold(trimmed))
            let haystacks = haystacks
            rows = profiles.indices.compactMap { index in
                (arabic ? haystacks[index].arabic.contains(needle) : haystacks[index].latin.containsAny(of: spellings))
                    ? profiles[index] : nil
            }
        }
        let place = place
        if place != .all { rows = rows.filter { count($0, at: place) > 0 } }
        if let generation { rows = rows.filter { $0.generation == generation } }
        switch sort {
        case .narrations:
            // Counted once each, not once a comparison.
            let counts = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, count($0, at: place)) })
            rows.sort { (counts[$0.id] ?? 0, $1.id) > (counts[$1.id] ?? 0, $0.id) }
        case .name:
            rows.sort { ($0.key, $0.id) < ($1.key, $1.id) }
        }
        shown = rows.count
        guard grouping == .generation else {
            buckets = rows.isEmpty ? [] : [Bucket(id: 0, title: "", rows: rows)]
            return
        }
        var byGeneration: [Int: [HadithNarratorProfile]] = [:]
        for row in rows { byGeneration[row.generation, default: []].append(row) }
        buckets = byGeneration.keys.sorted(by: Self.generationOrder).map {
            Bucket(id: $0, title: HadithNarratorGeneration.title($0), rows: byGeneration[$0] ?? [])
        }
    }
}

/// The index's search field, which holds what is typed itself (2026-12-26): on the model every letter went
/// through all ten thousand names, sorted them again and ran the whole list's body. The model hears of it a
/// beat after the last letter, and at once when the field is emptied.
private struct HadithNarratorsSearchField: View {
    /// What the list is held to: Show All empties it from outside.
    let query: String
    let warm: () -> Void
    let search: (String) -> Void

    @State private var text = ""
    @State private var pending: Task<Void, Never>?

    var body: some View {
        SearchBar(text: $text, placeholder: String(localized: "Search narrators"), answeredText: query,
                  onFocusChanged: { if $0 { warm() } })
            .onChange(of: text) { typed in
                pending?.cancel()
                guard !typed.isEmpty else { search(""); return }
                pending = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    guard !Task.isCancelled else { return }
                    search(typed)
                }
            }
            .onChange(of: query) { settled in
                guard settled.isEmpty, !text.isEmpty else { return }
                pending?.cancel()
                text = ""
            }
    }
}

/// How many narrators stand in each generation, a bar each; a tap holds the list to that generation and a
/// second tap lets it go (number chips until 2026-12-30).
private struct HadithGenerationBars: View {
    let generations: [(generation: Int, count: Int)]
    let chosen: Int?
    let accent: Color
    let choose: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var grown: CGFloat = 1

    var body: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let top = CGFloat(max(generations.map(\.count).max() ?? 1, 1))
        let names = generations.map { HadithNarratorGeneration.title($0.generation) }
        let nameWidth = min(DataTextWidth.widest(names, size: 12, weight: .semibold) * grown + 2, 170)
        let countWidth = DataTextWidth.widest(generations.map { $0.count.formatted() }, size: 11) * grown + 4
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(generations.enumerated()), id: \.element.generation) { index, entry in
                let active = chosen == entry.generation
                layout {
                    Text(verbatim: names[index])
                        .font(.caption.weight(active ? .semibold : .regular))
                        .foregroundStyle(active ? accent : Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(stacked ? 0.55 : 0.75)
                        .frame(width: stacked ? nil : nameWidth, alignment: .leading)
                    GeometryReader { geometry in
                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(accent.opacity(chosen == nil || active ? 1 : 0.3))
                                .frame(width: max(2, (geometry.size.width - countWidth - 4) * CGFloat(entry.count) / top), height: 15)
                            Text(verbatim: entry.count.formatted())
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
                .frame(height: stacked ? 32 * grown + 6 : max(28, 20 * grown))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: names[index]))
                .accessibilityValue(Text(verbatim: String(localized: "\(entry.count) narrators")))
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { choose(entry.generation) }
            }
        }
        .dataSlotScrub(.vertical, count: generations.count, tap: { index in
            Settings.shared.hapticFeedback()
            choose(generations[index].generation)
        }) { index in
            DataCallout(names[index], value: String(localized: "\(generations[index].count) narrators"))
        }
    }
}

/// The index of every narrator of the shelf's chains (Abu, 2026-10-31: "a narrators section ... that
/// shows all the narrators in all the different levels (like first middle or last or all), sort by
/// sahabah, tabieen, etc"), reached from the Hadith tab's NARRATORS section: searched by name in
/// either script from the bar at its foot, held to a generation by the bars of its hero or to a
/// place in the chain from the menu beside the search field, grouped by generation, sorted by how
/// much each narrates or by name.
struct HadithNarratorsIndexView: View {
    typealias Place = HadithNarratorsIndexModel.Place

    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    @StateObject private var model: HadithNarratorsIndexModel
    @State private var pushedNarrator: Int?

    /// `initialPlace`: where the page lands, a place in the chain to open on, or anywhere.
    /// `scope`: the book or chapter whose narrators these are; nil lists the whole shelf's.
    init(initialPlace: Place = .all, scope: HadithNarratorScope? = nil) {
        _model = StateObject(wrappedValue: HadithNarratorsIndexModel(place: initialPlace, scope: scope))
    }

    var body: some View {
        List {
            Group {
                hero

                if model.isNarrowed {
                    Section {
                        narrowedRow
                    }
                }

                ForEach(Array(model.buckets.enumerated()), id: \.element.id) { index, bucket in
                    Section {
                        ForEach(bucket.rows) { profile in
                            row(profile)
                        }
                    } header: {
                        if !bucket.title.isEmpty {
                            SectionPillHeader(title: bucket.title.localizedUppercase, count: bucket.rows.count,
                                              countText: bucket.rows.count.formatted())
                        }
                    } footer: {
                        if index == model.buckets.count - 1 {
                            Text("A generation is a narrator's usual distance from the Prophet ﷺ across the chains that reach him, as written: the Companions narrate from him, the Successors from them. A narrator whose chains never name the Prophet ﷺ is not placed. Names are matched as the narrations write them; the written forms of one man are joined only where a title, a case ending or a shorter form of his name tells them apart and nothing else does.")
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                HStack(spacing: 8) {
                    HadithNarratorsSearchField(query: model.query, warm: { model.warmSearch() }) { typed in
                        if model.query != typed { model.query = typed }
                    }

                    optionsMenu
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        .pushDestination(item: $pushedNarrator) { narratorID in
            HadithNarratorView(narratorID: narratorID, scope: model.scope)
        }
        .navigationTitle(String(localized: "Narrators"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// What the page is, how many it holds, and the generations as the bars that hold the list to
    /// one of them. Held to a book or a chapter, it says which: the book's title (and the
    /// chapter's) over the door's own words.
    private var hero: some View {
        let scope = model.scope
        let eyebrow = scope.map { [$0.book.displayTitle, $0.chapter?.title].compactMap { $0 }.joined(separator: " · ") }
            ?? String(localized: "Narrators of the Hadith")
        return ResourceHeroSection(ResourceHero(
            eyebrow: eyebrow.localizedUppercase,
            systemImage: "person.text.rectangle.fill",
            headline: scope?.title ?? String(localized: "Everyone the chains name"),
            message: scope?.caption
                ?? String(localized: "\(model.profiles.count) narrators of the chains the app can read, from the Companions down to the compilers' own teachers, each with every narration that names him.")
        ) {
            HadithGenerationBars(generations: model.generations, chosen: model.generation, accent: appearance.accent) { pick in
                withAnimation(.easeInOut) { model.generation = model.generation == pick ? nil : pick }
            }
            .padding(.top, 2)
        }.folding(.message))
    }

    /// What the index is held to, in one row: how many narrators are shown, and the way back to all.
    private var narrowedRow: some View {
        HStack(spacing: 10) {
            if model.shown == 0 {
                let query = model.query.trimmingCharacters(in: .whitespacesAndNewlines)
                EmptyStateView(query.isEmpty ? "No narrator stands at this place in the chain." : "No narrator's name carries \u{201C}\(query)\u{201D}.",
                               symbol: query.isEmpty ? "line.3.horizontal.decrease.circle" : "magnifyingglass")
            } else {
                Text(String(localized: "Showing \(model.shown) of \(model.profiles.count)"))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut) { model.reset() }
            } label: {
                Text("Show All")
            }
            .buttonStyle(.accentChip)
        }
        .font(.subheadline)
    }

    /// One narrator, in the catalog rows' family (a chapter's row): his English name and his count
    /// on the first line, his name as the shelf writes it and where he stands on the second. A
    /// Button through the List's one push door, as every list of these pages.
    private func row(_ profile: HadithNarratorProfile) -> some View {
        Button {
            settings.hapticFeedback()
            pushedNarrator = profile.id
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        // Names wrap rather than shrinking (Abu, 2026-12-10: "it's chopped").
                        EitherScriptTitle(profile.english.isEmpty ? profile.name : profile.english, .subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        // Grouped digits: Abu Hurairah's 6,922 read "6922" in the pill's own format.
                        let count = model.count(profile, at: model.place)
                        CountPill(count: count, countText: count.formatted())
                    }

                    HStack(alignment: .firstTextBaseline) {
                        if !profile.english.isEmpty {
                            Text(profile.name)
                                .font(appearance.islamArabicFont(base: 17, relativeTo: .footnote))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                        }

                        Spacer(minLength: 8)

                        // Where he stands, when the sections do not already say it.
                        let generation = model.grouping == .none ? HadithNarratorGeneration.label(profile.generation) : ""
                        let line = [generation, String(localized: "\(profile.books.count) books")].filter { !$0.isEmpty }.joined(separator: " · ")
                        Text(line)
                            .font(.caption2)
                            .foregroundColor(.secondaryOnGlass)
                            .monospacedDigit()
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// What shapes the index, as the menu at the search field's far side.
    private var optionsMenu: some View {
        Menu {
            Section("Place in the Chain") {
                Picker("Place in the Chain", selection: Binding(get: { model.place }, set: { pick in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { model.place = pick }
                })) {
                    ForEach(Place.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
            }
            Section("Sort By") {
                Picker("Sort By", selection: Binding(get: { model.sort }, set: { pick in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { model.sort = pick }
                })) {
                    ForEach(HadithNarratorsIndexModel.Sort.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
            }
            MenuChoiceRows(String(localized: "Group"), choices: HadithNarratorsIndexModel.Grouping.allCases.map {
                MenuChoice($0, $0.title, systemImage: $0 == .none ? "list.bullet" : "rectangle.3.group")
            }, selection: model.grouping) { pick in
                withAnimation(.easeInOut) { model.grouping = pick }
            }
            if model.isNarrowed {
                Section {
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.reset() }
                    } label: {
                        Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                    }
                }
            }
        } label: {
            Image(systemName: model.place != .all || model.generation != nil
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundColor(appearance.accent)
                .frame(width: 26, height: 26)
                .frame(width: 50, height: 50)
                .contentShape(Rectangle())
                .conditionalGlassEffect()
        }
        .fixedMenuOrder()
        .accessibilityLabel("Narrator list options")
    }
}

/// A door of the Narrators & Chains page: a small drawing of what is behind it, its name and one line.
struct HadithPictureDoorLabel: View {
    let title: String
    let caption: String
    let art: HadithDoorArt.Subject

    var body: some View {
        HStack(spacing: 8) {
            PictureDoorLabel(title: title, caption: caption) { HadithDoorArt(subject: art) }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

/// The drawings on those doors, in dots and lines: what a page is about, never its numbers.
struct HadithDoorArt: View {
    /// Layers that widen, many chains to one hadith, a short chain over a long one, chains of three
    /// narrowest points, and bars.
    enum Subject { case narrators, mostChains, shortest, kinds, numbers }

    @Environment(\.appearance) private var appearance
    let subject: Subject

    var body: some View {
        let accent = appearance.accent
        Canvas { context, size in
            func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat = 2.6, _ strength: Double = 1) {
                context.fill(Path(ellipseIn: CGRect(x: x * size.width - radius, y: y * size.height - radius,
                                                    width: radius * 2, height: radius * 2)), with: .color(accent.opacity(strength)))
            }
            func line(_ from: (CGFloat, CGFloat), _ to: (CGFloat, CGFloat), _ strength: Double = 0.45) {
                var path = Path()
                path.move(to: CGPoint(x: from.0 * size.width, y: from.1 * size.height))
                path.addLine(to: CGPoint(x: to.0 * size.width, y: to.1 * size.height))
                context.stroke(path, with: .color(accent.opacity(strength)), lineWidth: 1.2)
            }
            switch subject {
            case .narrators:
                for (row, count) in [3, 5, 8].enumerated() {
                    let spread = CGFloat(count - 1) * 0.12
                    for index in 0 ..< count {
                        dot(0.5 - spread / 2 + CGFloat(index) * 0.12, 0.16 + CGFloat(row) * 0.34, 3, 1 - Double(row) * 0.25)
                    }
                }
            case .mostChains:
                for index in 0 ..< 7 {
                    let x = 0.08 + CGFloat(index) * 0.14, middle = 0.5 + (x - 0.5) * 0.6
                    line((x, 0.1), (middle, 0.5))
                    line((middle, 0.5), (0.5, 0.9))
                    dot(x, 0.1, 2.4, 0.6)
                    dot(middle, 0.5, 2.4, 0.6)
                }
                dot(0.5, 0.9, 4)
            case .shortest:
                line((0.06, 0.28), (0.5, 0.28), 1)
                line((0.06, 0.74), (0.94, 0.74), 0.3)
                for index in 0 ..< 3 { dot(0.06 + CGFloat(index) * 0.22, 0.28, 3.6) }
                for index in 0 ..< 7 { dot(0.06 + CGFloat(index) * 0.88 / 6, 0.74, 2.6, 0.4) }
            case .kinds:
                for (column, waist) in [1, 2, 3].enumerated() {
                    let centre = 0.16 + CGFloat(column) * 0.34
                    for end in [-1, 0, 1] {
                        for point in 0 ..< waist {
                            let middle = centre + (CGFloat(point) - CGFloat(waist - 1) / 2) * 0.09
                            line((centre + CGFloat(end) * 0.11, 0.08), (middle, 0.5), 0.35)
                            line((middle, 0.5), (centre + CGFloat(end) * 0.11, 0.92), 0.35)
                        }
                        dot(centre + CGFloat(end) * 0.11, 0.08, 1.8, 0.5)
                        dot(centre + CGFloat(end) * 0.11, 0.92, 1.8, 0.5)
                    }
                    for point in 0 ..< waist { dot(centre + (CGFloat(point) - CGFloat(waist - 1) / 2) * 0.09, 0.5, 2.8) }
                }
            case .numbers:
                for (index, height) in [0.3, 0.6, 0.95, 0.75, 0.45, 0.25].enumerated() {
                    let bar = CGRect(x: (0.04 + CGFloat(index) * 0.16) * size.width, y: (1 - height) * size.height,
                                     width: 0.11 * size.width, height: height * size.height)
                    context.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(accent.opacity(index == 2 ? 1 : 0.55)))
                }
            }
        }
    }
}

/// The door to the index, on the Hadith tab under the books (TabSections.swift): the count and what
/// the page holds, pushed through the tab's one destination.
struct HadithNarratorsDoor: View {
    private let settings = Settings.shared

    let open: () -> Void

    @State private var count: Int?

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            HadithPictureDoorLabel(title: String(localized: "Narrators of the Hadith"),
                                   caption: count.map { String(localized: "\($0) narrators, from the Companions to the compilers' teachers") }
                                       ?? String(localized: "From the Companions to the compilers' teachers"),
                                   art: .narrators)
        }
        .buttonStyle(.plain)
        // The pack opens off the main thread; the row reads before the count arrives. The same
        // task reads every profile once, so the index behind this door opens whole on its first
        // frame (`HadithNarratorStore.allProfiles` keeps them).
        .task {
            let found = await Task.detached(priority: .utility) { () -> Int in
                let count = HadithNarratorStore.shared.narratorCount
                _ = HadithNarratorStore.shared.allProfiles()
                // Who heard from whom, and each book's grades: the first narrator's page of a session made both
                // as it was pushed (2026-12-26).
                _ = HadithPictureData.shared.heardFrom(1)
                for book in HadithCatalogBook.all {
                    guard let rows = HadithPictureData.shared.rowCount(book.slug) else { continue }
                    _ = HadithPictureData.shared.book(book.slug, rows: rows)
                }
                return count
            }.value
            if found > 0 { count = found }
        }
    }
}

// MARK: - The same chain

/// What the same-chain page shows, read as the page is made: the other narrations its chain
/// carries, and the tree of every chain of this narration when the pack built one.
@MainActor
final class HadithSameChainPage: ObservableObject {
    let list: HadithListModel
    let tree: HadithIsnadTreesPack.Summary?

    init(group: Int, slug: String, idInBook: Int) {
        let members = HadithNarratorStore.shared.members(group: group).filter { $0.slug != slug || $0.idInBook != idInBook }
        list = HadithListModel(requests: members.map { HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook) })
        tree = HadithIsnadTreeStore.shared.summary(slug: slug, idInBook: idInBook)
    }
}

/// The narrations carried by exactly one chain of narrators, the one of the narration this page was
/// opened from left out.
struct HadithSameChainView: View {
    let group: Int
    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith

    @StateObject private var page: HadithSameChainPage
    @State private var pushTree = false

    init(group: Int, book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        self.group = group
        self.book = book
        self.hadith = hadith
        _page = StateObject(wrappedValue: HadithSameChainPage(group: group, slug: book.slug, idInBook: hadith.idInBook))
    }

    var body: some View {
        HadithResolvedList(
            model: page.list,
            emptyText: String(localized: "No other narration is carried by this chain."),
            footnote: String(localized: "Found ahead of time: narrations whose chain names the same narrators, generation by generation, as this one's, among the chains the app can read.")
        ) {
            Section {
                Text(String(localized: "Narrated through the same chain as \(book.displayReference(hadith.displayNumber)), narrator for narrator."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let tree = page.tree {
                    HadithIsnadTreeDoor(summary: tree) { pushTree = true }
                }
            }
        }
        .pushDestination(isPresented: $pushTree) {
            if let tree = page.tree {
                HadithIsnadTreeView(book: book, hadith: hadith, summary: tree)
            }
        }
        .navigationTitle(String(localized: "Same Chain"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
// MARK: - Narrators & Chains

/// The Hadith tab's Narrators capsule opens this page (Abu, 2026-12-01: "do the same thing for narrators.
/// What should we call it? Narrators, chains?"): the three doors the NARRATORS section carried under the
/// books until then (every narrator, the hadiths with the most chains, the kinds of hadith), and the
/// Islam tab's two articles on how narrators and chains are judged. "Narrators & Chains" because the page
/// is both: who carried the hadiths, and what their chains show. The capsule says "Narrators", the word
/// the section wore.
struct HadithNarratorsHubView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    enum Door: Hashable { case index, mostChains, shortest, kinds, numbers }

    /// One piece of state for the three doors and one destination on the List (each door is a Button:
    /// the rows' own prewarm tasks ride on them, and one destination is the tab's rule too).
    @State private var open: Door?

    var body: some View {
        let ranked = HadithIsnadTreeStore.shared.mostChainsCount
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "NARRATORS & CHAINS"),
                systemImage: "person.text.rectangle.fill",
                headline: String(localized: "Who carried the hadiths, and how"),
                message: String(localized: "Every narrator in the chains of the books here, the hadiths that came down by the most chains, and each kind of hadith with how many of each.")
            ).scene("road").folding(.message))

            Section {
                HadithNarratorsDoor { open = .index }
                // The pack's own list, so the door is offered only where the pack has one.
                if ranked > 0 {
                    HadithMostChainsDoor(book: nil, count: ranked) { open = .mostChains }
                    // Its twin by the other measure: the fewest narrators to the Prophet ﷺ (Abu,
                    // 2026-12-06: "have another navigation link which is like shortest chain/link").
                    HadithShortestChainsDoor { open = .shortest }
                }
                // Offered where either source of the kinds is bundled.
                if ranked > 0 || HadithAttributionIndex.shared.isBundled {
                    HadithKindsDoor { open = .kinds }
                }
                // The shelf as charts (Abu, 2026-12-06: "diagrams and histograms ... to see data better").
                if ranked > 0 {
                    HadithInNumbersDoor { open = .numbers }
                }
            } header: {
                Text("ON THE SHELF")
            }

            Section {
                ForEach(Self.reading, id: \.id) { article in
                    NavigationLink(destination: LazyDestination {
                        IslamArticles.destination(for: article.id) ?? AnyView(EmptyView())
                    }) {
                        SettingsRowLabel(title: article.title, systemImage: article.systemImage, titleLineLimit: 2)
                    }
                    .tint(settings.accentColor.color)
                }
            } header: {
                Text("HOW CHAINS ARE JUDGED")
            } footer: {
                if EnglishOnly.isShown {
                    Label("These pages are available in English only.", systemImage: "globe")
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Narrators & Chains")
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $open) { door in
            switch door {
            case .index: HadithNarratorsIndexView()
            case .mostChains: HadithMostChainsView()
            case .shortest: LazyDestination { HadithClassView(kind: .shortestChains) }
            case .kinds: LazyDestination { HadithKindsView() }
            case .numbers: LazyDestination { StatsHost(.hadith) }
            }
        }
        #if DEBUG
        // The tab's `-launchHadithNarrators`, `-launchHadithMostChains` and `-launchHadithKinds` land
        // here and go one door further.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            let door: Door? = args.contains("-launchHadithNarrators") ? .index
                : args.contains("-launchHadithMostChains") ? .mostChains
                : args.contains("-launchHadithShortestChains") ? .shortest
                : args.contains("-launchHadithKinds") ? .kinds
                // With `-launchHadithNarratorsHub`, which lands on this page.
                : args.contains("-launchHadithNumbers") ? .numbers : nil
            guard let door, open == nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { open = door }
        }
        #endif
    }

    /// The Islam tab's articles on the narrators and the chains (Hadith & Its Sciences).
    private static let reading: [TabAboutArticle] = [
        TabAboutArticle(id: "HadithScienceRijalView", title: String(localized: "The Narrators and Their Critics"), systemImage: "person.2.fill"),
        TabAboutArticle(id: "HadithScienceBreaksView", title: String(localized: "When the Chain Breaks"), systemImage: "link.badge.plus"),
        TabAboutArticle(id: "HadithScienceGradesView", title: String(localized: "How to Read a Hadith's Grade"), systemImage: "checkmark.seal.fill"),
    ]
}

// MARK: - A narrator's card

/// A narrator's card, at his chip in a chain or a tree, before his page (Abu, 2026-12-01: "Yes do all
/// of that", of the qiraah card shown wherever someone is named): his name in both scripts and his
/// generation, how many narrations name him, in how many books, and where in the chain he most often
/// stands; their grades as one bar; the books he is most in; and the door to all of them. The pack
/// keeps no years or city for the shelf's narrators (they are numbered by the names the chains write,
/// Scripts/build_hadith_chains.py), so the card says what the chains count and nothing more.
struct HadithNarratorCard: View {
    @Environment(\.appearance) private var appearance
    let profile: HadithNarratorProfile
    /// Closes the card and opens his page.
    let open: () -> Void

    private var accent: Color { appearance.accent }

    var body: some View {
        // Its own height where the screen has room, and a scroll where it does not.
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        // The chain's diagram reads right to left in every interface; the card reads as the interface does.
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading
            // Fewer to a row where a figure would not fit its own, never one figure shrunk beside
            // the others (Abu, 2026-12-10: "it's chopped"). A row's tiles share its height.
            FittingColumnsGrid(columns: Self.mainPlace(profile) == nil ? 2 : 3, spacing: 6) { tiles }
            grades
            books
            // It said a scholar's count "may be higher". For the seven who narrated most the one usually
            // quoted is lower, being of one book, and the card gives both.
            Text(profile.countBesideBaqi ?? String(localized: "Counted from the chains in this app's books, once for every book that carries a narration, so it is not a scholar's count of his separate hadiths."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                Settings.shared.hapticFeedback()
                open()
            } label: {
                Label(String(localized: "All \(profile.narrations) Narrations"), systemImage: "person.text.rectangle")
            }
            .buttonStyle(.cardButton(tint: accent))
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .popoverCardWidth(320)
    }

    /// His English name over his generation, his Arabic name at the far side.
    private var heading: some View {
        let generation = HadithNarratorGeneration.label(profile.generation)
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                EitherScriptTitle(profile.english.isEmpty ? profile.name : profile.english, .headline)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: generation.isEmpty ? String(localized: "Narrator") : generation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            // The Arabic beside the transliteration; an Arabic-script interface already writes it.
            if !profile.english.isEmpty && !AppLanguage.isArabicScript {
                Text(verbatim: profile.name)
                    .font(appearance.islamArabicFont(base: 19, relativeTo: .headline))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(accent)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
    }

    /// The card's figures, for its grid.
    @ViewBuilder
    private var tiles: some View {
        tile(profile.narrations, String(localized: "Narrations"))
        tile(profile.books.count, String(localized: "Books"))
        if let place = Self.mainPlace(profile) {
            tile(place.count, place.title)
        }
    }

    private func tile(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 1) {
            Text(value.formatted())
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundColor(accent)
                .lineLimit(1)
            Text(verbatim: label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                // No ideal width of its own: it wraps, so the figure alone decides the columns.
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.07)))
    }

    /// Where in the chain he most often stands, of the page's four places: "From the Prophet ﷺ" for
    /// a Companion, "Taught the compiler" for a compiler's teacher. Nil when he has no narration.
    static func mainPlace(_ profile: HadithNarratorProfile) -> (count: Int, title: String)? {
        let counts: [HadithNarratorRef.Role: Int] = [
            .top: profile.fromProphet, .end: profile.ends, .teacher: profile.teacher,
            .link: max(0, profile.narrations - profile.fromProphet - profile.ends - profile.teacher),
        ]
        let best = HadithListModel.places.max { (counts[$0.role] ?? 0) < (counts[$1.role] ?? 0) }
        guard let best, let count = counts[best.role], count > 0 else { return nil }
        return (count, best.title)
    }

    /// The grades of his narrations as one bar, each in its rung's colour, and the counts under it.
    @ViewBuilder
    private var grades: some View {
        let present = HadithGradeCategory.allCases.filter { profile.count($0) > 0 }
        let total = present.reduce(0) { $0 + profile.count($1) }
        if total > 0 {
            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geometry in
                    let room = geometry.size.width - 2 * CGFloat(present.count - 1)
                    HStack(spacing: 2) {
                        ForEach(present, id: \.rawValue) { category in
                            Capsule()
                                .fill(Self.color(category))
                                .frame(width: max(3, room * CGFloat(profile.count(category)) / CGFloat(total)))
                        }
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())
                FlowLayout(spacing: 8) {
                    ForEach(present, id: \.rawValue) { category in
                        HStack(spacing: 4) {
                            Circle().fill(Self.color(category)).frame(width: 7, height: 7)
                            Text(verbatim: HadithShare.graded(profile.count(category), category, of: total))
                                .font(.caption)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// A grade's colour: the rung's own for the three, grey for the rest.
    static func color(_ category: HadithGradeCategory) -> Color {
        switch category {
        case .sahih: return HadithVerdictTier.sahih.color
        case .hasan: return HadithVerdictTier.hasan.color
        case .daif: return HadithVerdictTier.daif.color
        case .differ: return Color.secondary.opacity(0.7)
        case .other: return Color.secondary.opacity(0.45)
        case .none: return Color.secondary.opacity(0.25)
        }
    }

    /// The three books he is most in, with how many there name him.
    @ViewBuilder
    private var books: some View {
        let top = profile.books.sorted { $0.count > $1.count }.prefix(3)
        if !top.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: String(localized: "Books").localizedUppercase)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
                ForEach(Array(top), id: \.slug) { entry in
                    HStack(spacing: 6) {
                        Text(verbatim: HadithCatalogBook.bySlug[entry.slug]?.displayTitle ?? entry.slug)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(entry.count.formatted())
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// A narrator's card by his id, as a popover's content: the card, or a line where his profile cannot
/// be read.
struct HadithNarratorCardPopover: View {
    let narratorID: Int
    let open: () -> Void

    var body: some View {
        Group {
            if let profile = HadithNarratorGrading.profile(id: narratorID) {
                HadithNarratorCard(profile: profile, open: open)
            } else {
                EmptyStateView("This narrator's page could not be opened.",
                               symbol: "person.text.rectangle", tint: .orange)
                    .padding()
            }
        }
        .compactPopover()
    }
}
#endif
