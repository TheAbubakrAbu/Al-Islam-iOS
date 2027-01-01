import SwiftUI

// Select mode for what you saved: several bookmarks or favorites ticked, then taken off the list together (Abu,
// 2027-01-01: "You know how we have select ayahs we should have select X for Quran view to mass unbookmark or unfavorite
// in all places that it's supported").
//
// Three parts, the same on every list of bookmarks or favorites:
//   SavedSelectButton            in the section's header, once it holds two or more
//   .picksSaved(_:id:name:)           on each of its rows and tiles: a tap ticks it
//   .givesWayToSavedSelection()  on the page's search field: the bar with the count, Select All, Remove and the ✕ stands
//                                in its place, so nothing on the page moves
//
// The iPhone's alone. The Watch compiles the lists too, and gets a button that draws nothing and rows left as they are.

/// A list of things you saved, and how several of them are taken off it.
enum SavedKind {
    case ayahs, surahs, hadiths, books, resources, names, letters, reciters, riwayat

    var isBookmarks: Bool { self == .ayahs || self == .hadiths }
}

#if os(iOS)
/// What is ticked, and on which list: one at a time in the whole app.
@MainActor
final class SavedSelection: ObservableObject {
    static let shared = SavedSelection()

    /// Nil: nothing is being picked.
    @Published private(set) var kind: SavedKind?
    @Published private(set) var picked: Set<String> = []
    private var listed: [String] = []

    var hasAll: Bool { !listed.isEmpty && picked.count >= listed.count }

    func begin(_ kind: SavedKind, listed: [String]) {
        self.listed = listed
        picked = []
        withAnimation(.easeInOut(duration: 0.25)) { self.kind = kind }
    }

    func end() {
        guard kind != nil else { return }
        withAnimation(.easeInOut(duration: 0.25)) { kind = nil }
        picked = []
    }

    func toggle(_ id: String) {
        if picked.remove(id) == nil { picked.insert(id) }
    }

    func toggleAll() { picked = hasAll ? [] : Set(listed) }

    /// Asked once for all of them, as every removal is. One alone is asked about as one.
    func askToRemove() {
        guard let kind, !picked.isEmpty else { return }
        let going = picked
        let title: String
        switch (kind.isBookmarks, going.count) {
        case (true, 1): title = String(localized: "Remove bookmark?")
        case (true, let count): title = String(localized: "Remove \(count) bookmarks?")
        case (false, 1): title = String(localized: "Remove from favorites?")
        case (false, let count): title = String(localized: "Remove \(count) favorites?")
        }
        RemovalConfirmation.present(
            title: title,
            message: kind.losesWords(going) ? String(localized: "Their notes and highlights are deleted too.") : String(localized: "You can add them again at any time."),
            confirmTitle: kind.isBookmarks ? String(localized: "Remove Bookmarks") : String(localized: "Remove from Favorites")
        ) { [weak self] in
            kind.remove(going)
            self?.end()
        }
    }
}

@MainActor
extension SavedKind {
    /// A note or a highlight goes with its bookmark.
    fileprivate func losesWords(_ ids: Set<String>) -> Bool {
        #if HAS_QURAN
        if self == .ayahs {
            return Settings.shared.bookmarkedAyahs.contains { ids.contains($0.id) && ($0.hasNote || $0.highlight != nil) }
        }
        #endif
        #if HAS_HADITH
        if self == .hadiths {
            return HadithUserData.shared.bookmarks.contains { ids.contains("\($0.slug)|\($0.idInBook)") && (!($0.note ?? "").isEmpty || $0.highlight != nil) }
        }
        #endif
        return false
    }

    func remove(_ ids: Set<String>) {
        let settings = Settings.shared
        switch self {
        case .resources:
            for id in ids where settings.isIslamResourceFavorite(id) { settings.toggleIslamResourceFavorite(id) }
        case .names:
            settings.favoriteNameNumbers.removeAll { ids.contains(String($0)) }
        case .letters:
            settings.favoriteLetters.removeAll { ids.contains($0.letter) }
        case .ayahs, .surahs, .reciters, .riwayat:
            #if HAS_QURAN
            if self == .ayahs { settings.removeBookmarks(ids) }
            if self == .surahs { settings.favoriteSurahs.removeAll { ids.contains(String($0)) } }
            if self == .reciters {
                for id in ids where settings.isReciterFavorite(reciterID: id) { settings.toggleReciterFavorite(reciterID: id) }
            }
            if self == .riwayat {
                for tag in ids where settings.isQiraahFavorite(tag: tag) { settings.toggleQiraahFavorite(tag: tag) }
            }
            #endif
        case .hadiths, .books:
            #if HAS_HADITH
            if self == .hadiths { HadithUserData.shared.removeBookmarks(ids) } else { HadithUserData.shared.removeFavorites(ids) }
            #endif
        }
    }
}

// MARK: - The bar

/// Where the search field stands: how many are ticked, all of them or none, the button that takes them off the list, and
/// the field's own ✕.
private struct SavedSelectionBar: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var selection = SavedSelection.shared
    let kind: SavedKind

    var body: some View {
        let isEmpty = selection.picked.isEmpty
        HStack(spacing: 8) {
            HStack(spacing: 12) {
                Text("\(selection.picked.count) Selected")
                    .monospacedDigit()
                    .foregroundColor(.primary)
                    .accessibilityAddTraits(.updatesFrequently)

                Spacer(minLength: 0)

                Button {
                    Settings.shared.hapticFeedback()
                    selection.toggleAll()
                } label: {
                    Text(selection.hasAll ? "Deselect All" : "Select All")
                        .foregroundColor(appearance.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    Settings.shared.hapticFeedback()
                    selection.askToRemove()
                } label: {
                    Image(systemName: kind.isBookmarks ? "bookmark.slash.fill" : "star.slash.fill")
                        .foregroundColor(.red)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)
                .opacity(isEmpty ? 0.35 : 1)
                .accessibilityLabel(kind.isBookmarks ? Text("Remove Bookmarks") : Text("Remove from Favorites"))
                .accessibilityIdentifier("savedSelectionRemove")
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.leading, 18)
            .padding(.trailing, 6)
            .frame(height: 50)
            .conditionalGlassEffect(systemGlass: true)

            Button {
                Settings.shared.hapticFeedback()
                selection.end()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)
                    .frame(width: 50, height: 50)
                    .contentShape(Circle())
                    .conditionalGlassEffect(circle: true, systemGlass: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")
            .accessibilityIdentifier("savedSelectionCancel")
        }
    }
}

private struct GivesWayToSavedSelection: ViewModifier {
    @ObservedObject private var selection = SavedSelection.shared
    let kinds: [SavedKind]

    func body(content: Content) -> some View {
        let kind = selection.kind.flatMap { kinds.contains($0) ? $0 : nil }
        content
            .opacity(kind == nil ? 1 : 0)
            .allowsHitTesting(kind == nil)
            .accessibilityHidden(kind != nil)
            .overlay {
                if let kind {
                    SavedSelectionBar(kind: kind)
                        .transition(.opacity)
                }
            }
            // Another tab, or a page opened from a row of another section: the picking ends with the page.
            .onDisappear { if let now = selection.kind, kinds.contains(now) { selection.end() } }
    }
}

// MARK: - The rows

private struct PicksSaved: ViewModifier {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var selection = SavedSelection.shared
    let kind: SavedKind?
    let id: String
    let name: String
    let isTile: Bool

    func body(content: Content) -> some View {
        let isOn = kind != nil && selection.kind == kind
        let isPicked = isOn && selection.picked.contains(id)
        content
            // A row makes room for its tick at the leading edge, as the system's own lists do; a tile wears it on the corner.
            .padding(.leading, isOn && !isTile ? 36 : 0)
            .allowsHitTesting(!isOn)
            .overlay {
                if isOn {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.15)) { selection.toggle(id) }
                    } label: {
                        tick(isPicked)
                            .padding(isTile ? 6 : 0)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTile ? .topTrailing : .leading)
                            .overlay {
                                if isTile, isPicked {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(appearance.accent, lineWidth: 2)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Select") + Text(verbatim: " " + name))
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                    .transition(.opacity)
                }
            }
    }

    private func tick(_ isPicked: Bool) -> some View {
        Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22, weight: .regular))
            .foregroundStyle(isPicked ? Color.white : Color.secondary, isPicked ? appearance.accent : Color.secondary)
            .background(Circle().fill(Color(uiColor: .secondarySystemGroupedBackground)).padding(1))
    }
}
#endif

// MARK: - The header's button

/// Starts the picking, from the section's header. Nothing to draw for a list of one: its own menu takes it off.
struct SavedSelectButton: View {
    let kind: SavedKind
    let ids: [String]
    #if os(iOS)
    @Environment(\.appearance) private var appearance
    @ObservedObject private var selection = SavedSelection.shared
    #endif

    init(_ kind: SavedKind, ids: [String]) {
        self.kind = kind
        self.ids = ids
    }

    var body: some View {
        #if os(iOS)
        if ids.count > 1 {
            let isOn = selection.kind == kind
            Image(systemName: isOn ? "xmark" : "checklist")
                .font(.caption2.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
                .contentSurface(circle: true)
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    if isOn { selection.end() } else { selection.begin(kind, listed: ids) }
                }
                .accessibilityLabel(isOn ? Text("Cancel") : Text("Select"))
                .accessibilityRemoveTraits(.isImage)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("selectSaved.\(kind)")
        }
        #endif
    }
}

extension View {
    /// A row or a tile of a list you can pick from, `name` what VoiceOver says with "Select". `kind` nil: the same row drawn on a list that is not one of them.
    @ViewBuilder
    func picksSaved(_ kind: SavedKind?, id: String, name: String, isTile: Bool = false) -> some View {
        #if os(iOS)
        modifier(PicksSaved(kind: kind, id: id, name: name, isTile: isTile))
        #else
        self
        #endif
    }

    /// The search field of a page with one of these lists on it.
    @ViewBuilder
    func givesWayToSavedSelection(_ kinds: SavedKind...) -> some View {
        #if os(iOS)
        modifier(GivesWayToSavedSelection(kinds: kinds))
        #else
        self
        #endif
    }
}
