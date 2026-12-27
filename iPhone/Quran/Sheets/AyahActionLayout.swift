import Foundation

/// How the ayah and hadith actions sheets lay out the actions their strips have no room for: one panel, in the
/// strip's own four columns, so every symbol on either sheet stands under Bookmark, Note, Copy or Share (Abu,
/// 2026-12-26: "I want consistency between the two"; the ayah's nine had stood three across, the hadith's
/// eight four across).
///
/// Which actions exist depends on the riwayah on display, the bundled packs, the hadith and Apple
/// Intelligence, so their number moves: up to five take one row, and never is an action alone on one (Abu,
/// 2026-11-18: "long hold ayah has copy ayah on its own row which is ugly").
enum AyahActionLayout {
    /// How many actions stand side by side for `count` of them.
    static func panelColumns(count: Int) -> Int {
        guard count > 5 else { return max(1, count) }
        return count % columns == 1 ? columns - 1 : columns
    }

    /// Bookmark, Note, Copy and Share: the strip both sheets have.
    static let columns = 4
}
