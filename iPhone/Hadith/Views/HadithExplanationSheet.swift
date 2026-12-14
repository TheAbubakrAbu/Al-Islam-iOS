import SwiftUI

/// The Hadith Encyclopedia's page for one of the shelf's narrations (Abu, 2026-11-02: "bring hadith
/// explanation"), opened from the row's menu when HadithExplanations.qpk links the row to an entry
/// (HadithExplanations.swift): the entry's own text, its explanation, benefits and word meanings, as
/// the encyclopedia screen shows them (`HadeethEncHadithView`), with the encyclopedia's credit.
///
/// A shared link opens the same sheet (AppLink.swift, `explanation=`): by the narration it explains,
/// or by the encyclopedia entry itself for one the shelf does not link.
struct HadithExplanationSheet: View {
    private enum Target {
        case hadith(slug: String, idInBook: Int)
        case entry(String)
    }

    private let target: Target
    /// "Sahih al-Bukhari 1": the sheet is titled with the narration it explains, as the Tafsir sheet
    /// is titled "Al-Baqarah 2:255" (Abu, 2026-12-13: consistency between the Quran and the Hadith).
    /// An encyclopedia entry the shelf does not link keeps "Explanation".
    private let title: String

    @Environment(\.dismiss) private var dismiss
    @State private var entry: HadeethEncEntry?
    @State private var resolved = false

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        target = .hadith(slug: book.slug, idInBook: hadith.idInBook)
        title = book.displayReference(hadith.displayNumber)
    }

    init(slug: String, idInBook: Int) {
        target = .hadith(slug: slug, idInBook: idInBook)
        // A shared link: the pack is mapped, not read, so naming the hadith here is cheap.
        if let book = HadithCatalogBook.bySlug[slug],
           let hadith = HadithStore.shared.book(book)?.hadith(numbered: idInBook) {
            title = book.displayReference(hadith.displayNumber)
        } else {
            title = String(localized: "Explanation")
        }
    }

    init(entryID: String) {
        target = .entry(entryID)
        title = String(localized: "Explanation")
    }

    /// The narration this sheet explains, for its share link; nil for an encyclopedia entry.
    private var shelfHadith: (slug: String, idInBook: Int)? {
        if case .hadith(let slug, let idInBook) = target { return (slug, idInBook) }
        return nil
    }

    var body: some View {
        SheetNavigationContainer {
            Group {
                if let entry {
                    HadeethEncHadithView(entry: entry, titleOverride: title,
                                         shelfHadith: shelfHadith)
                } else if resolved {
                    List {
                        Section {
                            EmptyStateView("The Hadith Encyclopedia has no page for this narration.",
                                           symbol: "text.book.closed", size: .page)
                        }
                        .themedListRowBackground()
                    }
                    .applyConditionalListStyle()
                } else {
                    LoadingStateView(message: nil, symbol: "text.book.closed", size: .page)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(Text(verbatim: title))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        // A sheet's screens end ABOVE their bottom bars (`AdaptiveSafeArea`): the page's search bar
        // (2026-11-24) otherwise floated over the explanation, its text in full ink under the field.
        .environment(\.nowPlayingInSheet, true)
        .hadithOpenInBook(dismiss: dismiss)
        .task {
            let target = self.target
            // The link is a binary search; the encyclopedia's index inflates on first use (off main).
            let found = await Task.detached(priority: .userInitiated) { () -> HadeethEncEntry? in
                let id: String
                switch target {
                case .hadith(let slug, let idInBook):
                    guard let linked = HadithExplanationStore.shared.explanationID(slug: slug, idInBook: idInBook) else { return nil }
                    id = linked
                case .entry(let entryID):
                    id = entryID
                }
                return HadeethEncStore.shared.library()?.entriesById[id]
            }.value
            entry = found
            resolved = true
        }
    }
}
