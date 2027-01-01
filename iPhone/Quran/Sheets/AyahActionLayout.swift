import Foundation

/// How the ayah and hadith actions sheets lay out the actions of their Study section, the one whose number moves with
/// the riwayah on display, the bundled packs, the hadith and Apple Intelligence: up to five take one row, six two rows
/// of three, more the four columns of Copy and Share over it, and never is an action alone on a row (Abu, 2026-11-18:
/// "long hold ayah has copy ayah on its own row which is ugly"; 2026-12-26: "I want consistency between the two").
enum AyahActionLayout {
    /// How many actions stand side by side for `count` of them.
    static func panelColumns(count: Int) -> Int {
        guard count > 5 else { return max(1, count) }
        if count == 6 { return 3 }
        return count % columns == 1 ? columns - 1 : columns
    }

    /// Copy, Share, Select Text and Select Ayahs or Hadiths: the row both sheets have.
    static let columns = 4
}
