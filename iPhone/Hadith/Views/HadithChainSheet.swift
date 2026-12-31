import SwiftUI

/// What the chain sheet shows, read as the sheet is made (2026-11-22; it used to open empty and fill
/// a moment later): the chain decoded with its English (the names come from the narrator index), the
/// group of chains it is the same as, and the tree of every chain of this narration. A decode of one
/// row's own words and three lookups, all in blocks the book's page already inflated.
@MainActor
final class HadithChainPage: ObservableObject {
    let chain: IsnadChain?
    /// The group of chains this one is the same as, with how many other narrations it carries.
    let sameChain: (group: Int, others: Int)?
    /// The tree of every chain of this narration and its similar ones, when the pack built one.
    let tree: HadithIsnadTreesPack.Summary?
    /// The hadith this one carries on from, and that hadith's chain, when this one does not give its
    /// whole chain itself (`HadithChainPack.carriesOn`): al-Bukhari 485, "وأن عبد الله بن عمر حدثه",
    /// under the chain 484 writes. Nil for a hadith that stands on its own words.
    let carried: Carried?
    /// The hadiths that carry on from this one, in book order (`HadithChainPack.carriedOnBy`): al-Bukhari
    /// 238 lists 239, which names no one and has all its chain here. Empty for most hadiths.
    let carriers: [HadithBookData.Hadith]
    /// Whether `chain` is joined: this hadith's own generations and the earlier hadith's above them
    /// (Abu, 2026-12-08: "Build joined chains"), so `carried` is a door and no second diagram.
    let chainIsJoined: Bool
    /// The further chains this hadith gives beside its own (a second Companion's road, roads that add
    /// a narrator, the roads al-Bukhari cites), each drawn whole. Empty for most hadiths.
    let further: [IsnadChain]

    struct Carried {
        let hadith: HadithBookData.Hadith
        /// Nil where the chain above already draws it (`chainIsJoined`).
        let chain: IsnadChain?
    }

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        let slug = book.slug
        let idInBook = hadith.idInBook
        let store = HadithChainStore.shared
        let bookData = HadithStore.shared.book(book)
        let row: (Int) -> HadithChainStore.SourceRow? = { id in
            bookData?.hadith(numbered: id).map { ($0.arabic, HadithCatalogBook.displayNumber($0.displayNumber)) }
        }
        let joined = store.joinedChain(slug: slug, idInBook: idInBook, arabic: hadith.arabic, bookTitle: book.displayTitle,
                                       english: true, row: row)
        chainIsJoined = joined != nil
        var carried: Carried?
        if let source = store.carriesOn(slug: slug, idInBook: idInBook) ?? (joined == nil ? nil : store.joinedFrom(slug: slug, idInBook: idInBook)),
           let earlier = bookData?.hadith(numbered: source) {
            if joined != nil {
                carried = Carried(hadith: earlier, chain: nil)
            } else if let earlierChain = store.chain(slug: slug, idInBook: source, arabic: earlier.arabic,
                                                     bookTitle: book.displayTitle, english: true) {
                carried = Carried(hadith: earlier, chain: earlierChain)
            }
        }
        self.carried = carried
        carriers = store.carriedOnBy(slug: slug, idInBook: idInBook).compactMap { bookData?.hadith(numbered: $0) }
        further = store.furtherChains(slug: slug, idInBook: idInBook, arabic: hadith.arabic, bookTitle: book.displayTitle,
                                      english: true, row: row)
        // A chain that starts midway says where it carries on from, where a citation says it has
        // no chain of the compiler's own.
        let chain = joined ?? store.chain(slug: slug, idInBook: idInBook, arabic: hadith.arabic,
                                          bookTitle: book.displayTitle, english: true,
                                          carriesOnFrom: carried.map { HadithCatalogBook.displayNumber($0.hadith.displayNumber) })
        self.chain = chain
        tree = chain == nil ? nil : HadithIsnadTreeStore.shared.summary(slug: slug, idInBook: idInBook)
        if chain != nil, let group = HadithChainStore.shared.chainGroup(slug: slug, idInBook: idInBook) {
            let others = HadithNarratorStore.shared.members(group: group).filter { $0.slug != slug || $0.idInBook != idInBook }
            sameChain = others.isEmpty ? nil : (group, others.count)
        } else {
            sameChain = nil
        }
    }
}

extension HadithChainPage {
    /// The number over this hadith's chain, for the hold sheet: the same chain the page draws, decoded
    /// without its English. 0 where the page draws none of the hadith's own.
    static func narrators(book: HadithCatalogBook, hadith: HadithBookData.Hadith) -> Int {
        let store = HadithChainStore.shared
        let bookData = HadithStore.shared.book(book)
        let chain = store.joinedChain(slug: book.slug, idInBook: hadith.idInBook, arabic: hadith.arabic, bookTitle: book.displayTitle,
                                      row: { id in bookData?.hadith(numbered: id).map { ($0.arabic, HadithCatalogBook.displayNumber($0.displayNumber)) } })
            ?? store.chain(slug: book.slug, idInBook: hadith.idInBook, arabic: hadith.arabic, bookTitle: book.displayTitle)
        return chain.map(HadithChainSheet.narratorCount) ?? 0
    }
}

/// A hadith a chain carries on from, or one that carries on from it, as a door: its reference, and a
/// tap closes the sheet and opens it in its book (`hadithOpenInBook`). A view of its own because that
/// request is set by the sheet's root, below the sheet's own environment.
private struct HadithCarriedDoor: View {
    @Environment(\.hadithOpenInBook) private var openInBook
    private let settings = Settings.shared

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    var subtitle = String(localized: "The hadith this one carries on from")

    var body: some View {
        let label = SettingsRowLabel(title: book.displayReference(hadith.displayNumber), systemImage: "link",
                                     subtitle: subtitle,
                                     showsChevron: openInBook != nil)
            .contentShape(Rectangle())
        if let openInBook {
            Button {
                settings.hapticFeedback()
                openInBook(book.slug, hadith.idInBook)
            } label: {
                label
            }
            .buttonStyle(.plain)
        } else {
            label
        }
    }
}

/// One narration's chain of narrators (HadithChains.swift), opened from the row's menu or a tap on its
/// grade: the isnad as the narration writes it, in Arabic, from the Prophet ﷺ down to the collector,
/// with the word each narrator received it by, each name and word in English under it, always
/// (Abu, 2026-11-15: "Don't have a button for chain of narrators to be English just always have it";
/// a toolbar switch from 2026-10-31 until then), and the way to share it as an image. A tap on a
/// narrator opens his page (HadithNarratorViews.swift), and above the chain (Abu: "put tree at the
/// top rather than the bottom") the doors to the other narrations carried by exactly this chain and
/// to the tree of every chain of this narration (HadithIsnadTreeView.swift).
struct HadithChainSheet: View {
    @Environment(\.dismiss) private var dismiss

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith

    @StateObject private var page: HadithChainPage
    @State private var pushedNarrator: Int?
    @State private var pushSameChain = false
    @State private var pushTree = false
    #if DEBUG
    /// The launch arguments below act once, not each time the sheet comes back from a push.
    @State private var ranDebugArguments = false
    #endif

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        self.book = book
        self.hadith = hadith
        _page = StateObject(wrappedValue: HadithChainPage(book: book, hadith: hadith))
    }

    /// "Sahih al-Bukhari 1", as the reader sees it.
    private var reference: String { book.displayReference(hadith.displayNumber) }

    /// The narrators the chain names, the collector among them. The Prophet ﷺ is the chain's
    /// source, not one of its narrators.
    static func narratorCount(_ chain: IsnadChain) -> Int {
        let layers = chain.top + chain.branches.flatMap(\.layers) + chain.bottom
        return layers.reduce(0) { $0 + $1.nodes.filter { $0.role != .prophet }.count }
    }

    /// The section of the hadiths that carry on from this one, for `-scrollChainSheetToCarriers`.
    private static let carriersSection = "carriers"
    /// The section of the further chains, for `-scrollChainSheetToFurther`.
    private static let furtherSection = "further"

    var body: some View {
        SheetNavigationContainer {
            ScrollViewReader { proxy in
                List {
                    Group {
                        if let chain = page.chain {
                            // The doors first: a chain can run ten generations, and the tree is what a
                            // reader comes back for.
                            if page.sameChain != nil || page.tree != nil {
                                Section {
                                    if let tree = page.tree {
                                        HadithIsnadTreeDoor(summary: tree) { pushTree = true }
                                    }
                                    if let sameChain = page.sameChain {
                                        HadithSameChainDoor(others: sameChain.others) { pushSameChain = true }
                                    }
                                }
                            }

                            Section {
                                IsnadDiagram(chain: chain, onNarratorTap: { pushedNarrator = $0 },
                                             narratorCard: { id, openPage in
                                                 AnyView(HadithNarratorCardPopover(narratorID: id, open: openPage))
                                             },
                                             hadith: true)
                                    .padding(.vertical, 4)
                                    // The chain reads right to left in every interface: the first road is
                                    // the first one the narration gives.
                                    .environment(\.layoutDirection, .rightToLeft)

                                if #available(iOS 16.0, *) {
                                    IsnadShareButton(label: String(localized: "Share the Chain as an Image"),
                                                     title: reference, subtitle: HadithTashkeel.name("سَنَدُ الحَدِيثِ"), chain: chain, hadith: true,
                                                     salt: "en")
                                        // The image takes the direction its button sits in: the diagram's.
                                        .environment(\.layoutDirection, .rightToLeft)
                                }
                            } header: {
                                // The app's section header, the count being the narrators it names.
                                SectionPillHeader(title: String(localized: "Chain of Narrators").localizedUppercase,
                                                  count: Self.narratorCount(chain))
                            } footer: {
                                QuotedArabicText(String(localized: "Read from this narration's own Arabic: each narrator as it names him, and above him the word by which he received it from the one above (حدثنا، أخبرنا، عن، سمعت). The English under each name is a transliteration made ahead of time, and under each word its meaning. Where the collector gives it by more than one road, the roads are drawn side by side below the narrator where they meet. Tap a narrator to see every narration that names him."), .footnote)
                            }
                        } else if page.carried == nil {
                            Section {
                                EmptyStateView("This narration's chain could not be drawn.",
                                               symbol: "point.3.connected.trianglepath.dotted", tint: .orange, size: .page)
                            }
                        }

                        // The chain it carries on from, beneath its own (or alone, where it names no
                        // one itself: "وبهذا الإسناد"). Where the chain above is joined, that hadith's
                        // part is already drawn there, and this is only the door to it.
                        if let carried = page.carried {
                            Section {
                                HadithCarriedDoor(book: book, hadith: carried.hadith)

                                if let carriedChain = carried.chain {
                                    IsnadDiagram(chain: carriedChain, onNarratorTap: { pushedNarrator = $0 },
                                                 narratorCard: { id, openPage in
                                                     AnyView(HadithNarratorCardPopover(narratorID: id, open: openPage))
                                                 },
                                                 hadith: true)
                                        .padding(.vertical, 4)
                                        .environment(\.layoutDirection, .rightToLeft)
                                }
                            } header: {
                                SectionPillHeader(title: String(localized: "Carries On From").localizedUppercase,
                                                  // The door alone: the one hadith it carries on from.
                                                  count: carried.chain.map(Self.narratorCount) ?? 1)
                            } footer: {
                                if carried.chain == nil {
                                    Text("This hadith does not give its whole chain. It carries on from an earlier hadith in the book, and the rest of its chain, drawn above, is that hadith's.")
                                } else {
                                    Text("This hadith does not give its whole chain. It carries on from an earlier hadith in the book, and the rest of its chain is that hadith's, drawn here.")
                                }
                            }
                        }

                        // The other chains the hadith gives beside its own: a road to a second
                        // Companion, roads that add a narrator, the roads the collector cites.
                        if !page.further.isEmpty {
                            Section {
                                ForEach(page.further.indices, id: \.self) { index in
                                    IsnadDiagram(chain: page.further[index], onNarratorTap: { pushedNarrator = $0 },
                                                 narratorCard: { id, openPage in
                                                     AnyView(HadithNarratorCardPopover(narratorID: id, open: openPage))
                                                 },
                                                 hadith: true)
                                        .padding(.vertical, 4)
                                        .environment(\.layoutDirection, .rightToLeft)
                                }
                            } header: {
                                SectionPillHeader(title: String(localized: "More Chains in This Hadith").localizedUppercase,
                                                  count: page.further.count)
                            } footer: {
                                Text("This hadith gives more than one chain: a road to another Companion, a road that adds a narrator, or a road the collector cites, drawn with a gap below it. Each is read from this hadith's own words, and where one goes on in an earlier hadith's chain, the rest is that hadith's.")
                            }
                            .id(Self.furtherSection)
                        }

                        // The other way round (Abu, 2026-12-08: "list a hadith under the one it carries on
                        // from"): the hadiths whose chain goes on in this one's, each a door to it.
                        if !page.carriers.isEmpty {
                            Section {
                                ForEach(page.carriers, id: \.idInBook) { carrier in
                                    HadithCarriedDoor(book: book, hadith: carrier,
                                                      subtitle: String(localized: "Carries on from this hadith"))
                                }
                            } header: {
                                SectionPillHeader(title: String(localized: "Carried On By").localizedUppercase,
                                                  count: page.carriers.count)
                            } footer: {
                                Text("These hadiths do not give their whole chain. Each carries on from this one, and the rest of its chain is this hadith's, drawn above.")
                            }
                            .id(Self.carriersSection)
                        }
                    }
                    .themedListRowBackground()
                }
                .applyConditionalListStyle()
                .pushDestination(item: $pushedNarrator) { narratorID in
                    HadithNarratorView(narratorID: narratorID)
                }
                .pushDestination(isPresented: $pushSameChain) {
                    if let sameChain = page.sameChain {
                        HadithSameChainView(group: sameChain.group, book: book, hadith: hadith)
                    }
                }
                .pushDestination(isPresented: $pushTree) {
                    if let tree = page.tree {
                        HadithIsnadTreeView(book: book, hadith: hadith, summary: tree)
                    }
                }
                #if DEBUG
                // "-openNarrator 1" / "-openSameChain" / "-openIsnadTree" (with -openHadithChain): the
                // narrator's page, the same-chain list or the tree, pushed once the chain is drawn.
                // Headless verification only.
                .onAppear {
                    guard !ranDebugArguments else { return }
                    ranDebugArguments = true
                    let arguments = ProcessInfo.processInfo.arguments
                    if let index = arguments.firstIndex(of: "-openNarrator"), arguments.indices.contains(index + 1),
                       let id = Int(arguments[index + 1]) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { pushedNarrator = id }
                    } else if arguments.contains("-openSameChain"), page.sameChain != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { pushSameChain = true }
                    } else if arguments.contains("-openIsnadTree"), page.tree != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { pushTree = true }
                    } else if arguments.contains("-scrollChainSheetToCarriers"), !page.carriers.isEmpty {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            proxy.scrollTo(Self.carriersSection, anchor: .bottom)
                        }
                    } else if arguments.contains("-scrollChainSheetToFurther"), !page.further.isEmpty {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            proxy.scrollTo(Self.furtherSection, anchor: .top)
                        }
                    }
                }
                #endif
                .navigationTitle(reference)
                .sheetSubtitle(String(localized: "Chain of Narrators"), under: reference)
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
            }
        }
        // A sheet's screens end ABOVE their bottom bars (`AdaptiveSafeArea`): a narrator's page
        // pushed here carries a search bar, and without this its rows ran under the field.
        .environment(\.nowPlayingInSheet, true)
        // A stack of its own: opened from a narrator's page, it still leads to that narrator.
        .openScreenRoot()
        .hadithOpenInBook(dismiss: dismiss)
    }
}
