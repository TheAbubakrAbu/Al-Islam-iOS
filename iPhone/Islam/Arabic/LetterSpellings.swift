import SwiftUI

/// The ways one Arabic letter is written in Latin letters: the app's own, and the three others a reader
/// meets elsewhere (Abu, 2026-12-22: "for each letter show all the options like saad is S and then the
/// diacritics version of S and we will stick to the diacritics version").
///
/// The app's column is the Library of Congress alphabet, the one every page here uses. "Books" is the
/// one-sign-a-letter style of academic books (DIN 31635 and its cousins), and "texting" the numbers people
/// type where a keyboard has no Arabic. Letters the four agree on carry one spelling and no card of four.
struct LetterSpellings: Equatable {
    let app: [String]
    let everyday: [String]
    let books: [String]
    let texting: [String]
    /// Everyday spelling mostly drops this letter altogether (ʿAlī, written Ali).
    var oftenLeftOut = false

    /// A letter everyone writes the same way.
    private init(_ same: String) {
        self.init([same], everyday: [same], books: [same], texting: [same])
    }

    private init(_ app: [String], everyday: [String], books: [String], texting: [String], oftenLeftOut: Bool = false) {
        self.app = app
        self.everyday = everyday
        self.books = books
        self.texting = texting
        self.oftenLeftOut = oftenLeftOut
    }

    var isSameEverywhere: Bool { everyday == app && books == app && texting == app && !oftenLeftOut }

    /// The spellings of a letter as the alphabet pages name it, nil where there is nothing to say: a
    /// letter of another language, or a joined pair.
    static func of(_ letter: String) -> LetterSpellings? { table[letter] }

    /// Every letter with a card, for the tests.
    static var letters: [String] { Array(table.keys) }

    private static let table: [String: LetterSpellings] = {
        let hamza = LetterSpellings(["ʾ"], everyday: ["'"], books: ["ʾ"], texting: ["2", "'"], oftenLeftOut: true)
        var table: [String: LetterSpellings] = [
            "ا": .init(["ā"], everyday: ["aa", "a"], books: ["ā"], texting: ["a", "aa"]),
            "ب": .init("b"),
            "ت": .init("t"),
            "ث": .init(["th"], everyday: ["th"], books: ["ṯ"], texting: ["th", "s"]),
            "ج": .init(["j"], everyday: ["j"], books: ["ǧ", "j"], texting: ["j", "g"]),
            "ح": .init(["ḥ"], everyday: ["h", "H"], books: ["ḥ"], texting: ["7", "h"]),
            "خ": .init(["kh"], everyday: ["kh"], books: ["ḫ", "ẖ"], texting: ["5", "7'", "kh"]),
            "د": .init("d"),
            "ذ": .init(["dh"], everyday: ["dh", "th"], books: ["ḏ"], texting: ["dh", "th", "z"]),
            "ر": .init("r"),
            "ز": .init("z"),
            "س": .init("s"),
            "ش": .init(["sh"], everyday: ["sh"], books: ["š"], texting: ["sh", "ch"]),
            "ص": .init(["ṣ"], everyday: ["s", "S"], books: ["ṣ"], texting: ["9", "s"]),
            "ض": .init(["ḍ"], everyday: ["d", "D", "dh"], books: ["ḍ"], texting: ["9'", "d"]),
            "ط": .init(["ṭ"], everyday: ["t", "T"], books: ["ṭ"], texting: ["6", "t"]),
            "ظ": .init(["ẓ"], everyday: ["z", "dh", "Dh"], books: ["ẓ"], texting: ["6'", "z"]),
            "ع": .init(["ʿ"], everyday: ["'", "a"], books: ["ʿ"], texting: ["3"], oftenLeftOut: true),
            "غ": .init(["gh"], everyday: ["gh"], books: ["ġ"], texting: ["3'", "gh"]),
            "ف": .init("f"),
            "ق": .init(["q"], everyday: ["q", "k"], books: ["q"], texting: ["q", "8", "9", "2"]),
            "ك": .init("k"),
            "ل": .init("l"),
            "م": .init("m"),
            "ن": .init("n"),
            "ه": .init("h"),
            "و": .init(["w", "ū"], everyday: ["w", "oo", "uu", "u"], books: ["w", "ū"], texting: ["w", "o", "ou", "u"]),
            "ي": .init(["y", "ī"], everyday: ["y", "ee", "ii", "i"], books: ["y", "ī"], texting: ["y", "i", "ee"]),
            "ى": .init(["ā"], everyday: ["aa", "a"], books: ["ā", "ỳ"], texting: ["a"]),
            "ة": .init(["h", "t"], everyday: ["h", "t", "a", "ah"], books: ["a", "at"], texting: ["a", "h", "t"]),
            "آ": .init(["ʾā"], everyday: ["aa", "a"], books: ["ʾā"], texting: ["2a", "a"]),
        ]
        for letter in ["ء", "أ", "إ", "ؤ", "ئ"] { table[letter] = hamza }
        return table
    }()
}

/// WAYS TO WRITE IT on a letter's page: this app's spelling first, lit, then the other three.
struct LetterSpellingsSection: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let spellings: LetterSpellings

    private var accent: Color { Settings.shared.accentColor.color }

    /// Kept left to right: "ʿ" and "3'" turn their marks round beside Arabic otherwise.
    private static func line(_ spellings: [String]) -> String {
        "\u{200E}" + spellings.joined(separator: "  \u{00B7}  ")
    }

    var body: some View {
        Section {
            if spellings.isSameEverywhere {
                Text("Everyone writes it \(Self.line(spellings.app)).")
                    .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote))
            } else {
                SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, spacing: WatchMetric.pick(8, watch: 4)) {
                    tile(String(localized: "This App"), spellings.app, isApp: true)
                    tile(String(localized: "Everyday"), spellings.everyday, leftOut: spellings.oftenLeftOut)
                    tile(String(localized: "Academic Books"), spellings.books)
                    tile(String(localized: "Texting"), spellings.texting)
                }
                .padding(.vertical, WatchMetric.pick(4, watch: 0))
                .watchBareRow()
            }
        } header: {
            Text("WAYS TO WRITE IT")
        } footer: {
            if !spellings.isSameEverywhere {
                Text("The first spelling is the one used here. You may meet the others elsewhere.")
            }
        }
    }

    private func tile(_ title: String, _ ways: [String], isApp: Bool = false, leftOut: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(4, watch: 0)) {
            HStack(spacing: 4) {
                Text(title)
                if isApp {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(accent)
                        .accessibilityHidden(true)
                }
            }
            .font(WatchMetric.pick(Font.caption.weight(.semibold), watch: Font.footnote))
            .foregroundColor(.secondary)

            Text(Self.line(ways))
                .font(WatchMetric.pick(Font.title3.weight(.semibold), watch: Font.body.weight(.semibold)))
                .foregroundColor(isApp ? accent : .primary)
                .fixedSize(horizontal: false, vertical: true)

            if leftOut {
                Text("Often left out")
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // The tile fills its row before its ground is drawn, so the two beside each other stay one height.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, WatchMetric.pick(12, watch: 8))
        .padding(.vertical, WatchMetric.pick(10, watch: 5))
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(accent.opacity(isApp ? 0.18 : 0.08))
        )
        .overlay {
            if isApp {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(accent.opacity(0.35), lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
