import SwiftUI

#if os(iOS)
// Buttons side by side inside a menu (Abu, 2026-12-21, on the reader's List / Pages / Printed PDF: "can u use
// the two/three buttons for all show as grid/list too and can u use that anywhere else it applies and other
// menu stuff to make things look organized and cooler and better"). Docs/Engineering/Design Grammar.md,
// section 16, has the rules; in short:
//
// - A CHOICE among two or three ways to show one thing is a row, the one that is on lit (`MenuChoiceRows`).
//   Six or twelve are rows of three. Choices that need a sentence stay a list.
// - The two or three things done MOST to an item lead its menu as a row (`MenuRow` of `MenuRowButton`s):
//   mark it, copy it, share it, in that order, in one or two words. Everything else stays a line.
// - One row of actions to a menu, or two; never a wall of symbols.
//
// The system draws it (UIMenu's medium element size): at the accessibility text sizes every row turns into
// plain lines by itself, and a fourth button in a row drops to a line of its own, so no row here has four.
// Below iOS 16.4 the rows are plain lines too.

/// Up to three buttons side by side in a menu. `title` is a small grey caption over the row. A `Section`
/// title or a `Text` in front of the row is dropped or drawn as a dead line, so the caption comes through here.
struct MenuRow<Content: View>: View {
    private let title: String?
    private let isLow: Bool
    private let content: Content

    /// `symbolsOnly` draws small symbols without their names (up to four): for a pair or two of
    /// "smaller, larger", never for an action whose symbol alone would be a guess.
    /// `wordsOnly` is the same low row for buttons that have words and no symbol: the system draws a low row's words
    /// only where there is no symbol to draw instead.
    init(_ title: String? = nil, symbolsOnly: Bool = false, wordsOnly: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.isLow = symbolsOnly || wordsOnly
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.4, *) {
            if isLow {
                group.controlGroupStyle(.compactMenu)
            } else {
                group.controlGroupStyle(.menu)
            }
        } else if let title {
            Section(title) { content }
        } else {
            content
        }
    }

    @ViewBuilder
    private var group: some View {
        if let title {
            ControlGroup { content } label: { Text(verbatim: title) }
        } else {
            ControlGroup { content }
        }
    }
}

/// A button of a `MenuRow`: its haptic, its symbol, its name in one or two words.
struct MenuRowButton: View {
    private let title: String
    private let systemImage: String
    private let columns: Int
    private let role: ButtonRole?
    private let action: () -> Void

    init(_ title: String, systemImage: String, columns: Int = 3, role: ButtonRole? = nil,
         action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.columns = columns
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role) {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Label(MenuRowTitle.fitted(title, columns: columns), systemImage: systemImage)
        }
    }
}

/// A button of a `MenuRow` that is on or off (Bookmark, Favorite): lit, and its symbol filled, while it is on.
/// One name in both states, as the system's own rows have it, so the row's words never change length.
struct MenuRowToggle: View {
    private let title: String
    private let systemImage: String
    private let columns: Int
    private let isOn: Bool
    private let action: () -> Void

    /// `systemImage` is the one to draw in the state the item is in.
    init(_ title: String, systemImage: String, isOn: Bool, columns: Int = 3, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isOn = isOn
        self.columns = columns
        self.action = action
    }

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in
            Settings.shared.hapticFeedback()
            action()
        })) {
            Label(MenuRowTitle.fitted(title, columns: columns), systemImage: systemImage)
        }
        // The app root's padded switch reaches into menus and draws a double-height row there.
        .toggleStyle(.automatic)
    }
}

/// One of the choices of a `MenuChoiceRows`.
struct MenuChoice<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    let systemImage: String
    /// Drawn instead of the symbol (an Arabic face's own letter).
    let picture: UIImage?
    let isEnabled: Bool

    var id: Value { value }

    init(_ value: Value, _ title: String, systemImage: String, picture: UIImage? = nil, isEnabled: Bool = true) {
        self.value = value
        self.title = title
        self.systemImage = systemImage
        self.picture = picture
        self.isEnabled = isEnabled
    }
}

/// The last button of a `MenuChoiceRows` that is a door to more of them ("Other Languages…"), never lit.
struct MenuMoreChoices {
    let title: String
    let systemImage: String
    let action: () -> Void
}

/// A choice drawn as buttons side by side, the one that is on lit: two or three in a row, more as rows of
/// three. `choose` runs only for a choice that is not already on.
///
/// The system draws a line between two rows and no app can take it away, so a line should mean something:
/// where the choices fall into kinds, give each kind a `MenuChoiceRows` of its own with its own caption (the
/// Quran sorts), and every line opens a named group. A group without the current choice has nothing lit.
struct MenuChoiceRows<Value: Hashable>: View {
    private let title: String
    private let showsTitle: Bool
    private let choices: [MenuChoice<Value>]
    private let selection: Value
    private let more: MenuMoreChoices?
    private let choose: (Value) -> Void

    /// `showsTitle: false` where the menu itself already says what is being chosen; the title is still what
    /// the plain picker below iOS 16.4 is called.
    init(_ title: String, showsTitle: Bool = true, choices: [MenuChoice<Value>], selection: Value,
         more: MenuMoreChoices? = nil, choose: @escaping (Value) -> Void) {
        self.title = title
        self.showsTitle = showsTitle
        self.choices = choices
        self.selection = selection
        self.more = more
        self.choose = choose
    }

    /// A place in the rows: a choice, or the door after the last one.
    private enum Slot {
        case choice(MenuChoice<Value>)
        case more(MenuMoreChoices)
    }

    private var slots: [Slot] {
        choices.map { .choice($0) } + (more.map { [.more($0)] } ?? [])
    }

    private var slotNames: [String] {
        choices.map(\.title) + (more.map { [$0.title] } ?? [])
    }

    var body: some View {
        if #available(iOS 16.4, *) {
            let rows = MenuRowTitle.choiceRows(of: slots, names: slotNames)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                MenuRow(showsTitle && index == 0 ? title : nil) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, slot in
                        switch slot {
                        case .choice(let choice): button(choice, columns: row.count)
                        case .more(let more): moreButton(more, columns: row.count)
                        }
                    }
                }
            }
            // A menu's marks are read when its rows are built: rebuilt per choice, they never lie.
            .id(selection)
        } else {
            Picker(title, selection: Binding(get: { selection }, set: { pick($0) })) {
                // A picker's row cannot be greyed here, so one that may not be chosen is left out (2026-12-26).
                ForEach(choices.filter { $0.isEnabled || $0.value == selection }) { choice in
                    Label(choice.title, systemImage: choice.systemImage).tag(choice.value)
                }
            }
            .pickerStyle(.inline)
            if let more { moreButton(more, columns: 1) }
        }
    }

    private func moreButton(_ more: MenuMoreChoices, columns: Int) -> some View {
        MenuRowButton(more.title, systemImage: more.systemImage, columns: columns, action: more.action)
    }

    private func button(_ choice: MenuChoice<Value>, columns: Int) -> some View {
        let isOn = choice.value == selection
        return Toggle(isOn: Binding(get: { isOn }, set: { _ in pick(choice.value) })) {
            Label {
                Text(verbatim: MenuRowTitle.fitted(choice.title, columns: columns))
            } icon: {
                if isOn && !Self.lightsTheChoice {
                    Image(systemName: "checkmark.circle.fill")
                } else if let picture = choice.picture {
                    Image(uiImage: picture)
                } else {
                    Image(systemName: choice.systemImage)
                }
            }
        }
        .toggleStyle(.automatic)
        .disabled(!choice.isEnabled)
    }

    /// iOS 17 and earlier draw every button of the row alike, on or off: there the symbol carries the mark.
    private static var lightsTheChoice: Bool {
        if #available(iOS 18.0, *) { return true }
        return false
    }

    private func pick(_ value: Value) {
        guard value != selection else { return }
        Settings.shared.hapticFeedback()
        choose(value)
    }
}

/// "Show This Tab As": List or Grid, the same row in every tab's ⋯ menu (until 2026-12-21 one line that
/// flipped between "Show as Grid" and "Show as List").
struct MenuGridSwitch: View {
    let showsGrid: Bool
    let toggle: () -> Void

    var body: some View {
        MenuChoiceRows(
            String(localized: "Show This Tab As", comment: "Caption over List and Grid in a tab's More menu"),
            choices: [
                MenuChoice(false, String(localized: "List"), systemImage: "list.bullet"),
                MenuChoice(true, String(localized: "Grid", comment: "Beside List: a tab shown as tiles. One short word."),
                           systemImage: "square.grid.2x2"),
            ],
            selection: showsGrid
        ) { _ in toggle() }
    }
}

/// Smaller and larger, for the Arabic and for the English, in one row of four small letters (Abu, 2026-12-21:
/// "in list mode maybe also have Arabic and English a buttons to increase/decrease text size if they're on").
/// A script that is not on the page has no buttons. The menu stays open, so the size can be tapped up or down
/// while the text behind it changes.
struct MenuTextSizeRow: View {
    struct Size {
        let value: Binding<Double>
        let range: ClosedRange<Double>
        let step: Double

        init(_ value: Binding<Double>, in range: ClosedRange<Double>, step: Double) {
            self.value = value
            self.range = range
            self.step = step
        }
    }

    var arabic: Size? = nil
    var english: Size? = nil

    var body: some View {
        if arabic != nil || english != nil {
            if #available(iOS 16.4, *) {
                row.menuActionDismissBehavior(.disabled)
            } else {
                row
            }
        }
    }

    private var row: some View {
        MenuRow(symbolsOnly: true) {
            if let arabic {
                button(String(localized: "Smaller Arabic Text"), systemImage: "textformat.size.smaller.ar",
                       size: arabic, by: -arabic.step)
                button(String(localized: "Larger Arabic Text"), systemImage: "textformat.size.larger.ar",
                       size: arabic, by: arabic.step)
            }
            if let english {
                button(String(localized: "Smaller English Text"), systemImage: "textformat.size.smaller",
                       size: english, by: -english.step)
                button(String(localized: "Larger English Text"), systemImage: "textformat.size.larger",
                       size: english, by: english.step)
            }
        }
    }

    private func button(_ title: String, systemImage: String, size: Size, by step: Double) -> some View {
        let next = Settings.steppedTextSize(size.value.wrappedValue, by: step, in: size.range)
        return Button {
            Settings.shared.hapticFeedback()
            CompactSwitch.keepingPlace { size.value.wrappedValue = next }
        } label: {
            Label(title, systemImage: systemImage)
        }
        .disabled(next == size.value.wrappedValue)
    }
}

#if HAS_QURAN
/// How often to repeat an ayah or a surah: 2, 3, 5 over 10, 15, 20, then Forever.
struct RepeatCountMenuItems: View {
    let play: (Int) -> Void

    var body: some View {
        ForEach(MenuRowTitle.rows(of: [2, 3, 5, 10, 15, 20]), id: \.self) { counts in
            MenuRow(counts.first == 2 ? String(localized: "Repeat Count") : nil) {
                ForEach(counts, id: \.self) { count in
                    MenuRowButton(String(localized: "Repeat \(count)×"), systemImage: "\(count).circle") { play(count) }
                }
            }
        }

        Button {
            Settings.shared.hapticFeedback()
            play(QuranPlayer.infiniteRepeat)
        } label: {
            Label("Repeat Forever", systemImage: "infinity")
        }
    }
}
#endif

/// The parts of a dua or a dhikr that can be copied, under one caption: until 2026-12-21 three lines that
/// each began with "Copy". Two and two since 2026-12-31: in a third of the row "Transliteration" was
/// hyphenated ("Translitera-tion"), and it has no space to break at.
struct CopyPartsMenuRow: View {
    let arabic: String
    let transliteration: String
    let translation: String

    var body: some View {
        MenuRow(String(localized: "Copy")) {
            MenuRowButton(String(localized: "Arabic"), systemImage: "character.ar", columns: 2) {
                AppClipboard.copy(arabic.sentTashkeel)
            }
            MenuRowButton(String(localized: "Transliteration"), systemImage: "character.textbox", columns: 2) {
                AppClipboard.copy(transliteration)
            }
        }
        MenuRow {
            MenuRowButton(String(localized: "Translation"), systemImage: "character.book.closed", columns: 2) {
                AppClipboard.copy(translation)
            }
            MenuRowButton(String(localized: "All"), systemImage: "doc.on.doc", columns: 2) {
                AppClipboard.copy([arabic.sentTashkeel, transliteration, translation]
                    .filter { !$0.isEmpty }.joined(separator: "\n\n"))
            }
        }
    }
}

/// Edit and Remove for a saved note, side by side: every ayah and hadith menu's, where Add Note was before
/// there was one (a Note submenu of two lines until 2026-12-22).
struct NoteMenuRow: View {
    let edit: () -> Void
    let remove: () -> Void

    var body: some View {
        MenuRow {
            MenuRowButton(String(localized: "Edit Note"), systemImage: "note.text", columns: 2, action: edit)
            MenuRowButton(String(localized: "Remove Note"), systemImage: "minus.circle", columns: 2, role: .destructive) {
                withAnimation(.easeInOut) { remove() }
            }
        }
    }
}

/// The Arabic faces side by side, each under its own ع, so the hand is seen and not only named (a submenu of
/// five names until 2026-12-22). The names are the caller's: the tabs spell them each their own way.
struct ArabicFaceMenuRows<Value: Hashable>: View {
    let faces: [(value: Value, title: String, fontName: String)]
    let selection: Value
    /// Not in a menu that is itself called Arabic Font.
    var isTitled = true
    let choose: (Value) -> Void

    var body: some View {
        MenuChoiceRows(String(localized: "Arabic Font"), showsTitle: isTitled, choices: faces.map {
            MenuChoice($0.value, $0.title, systemImage: "character.ar", picture: ArabicFaceGlyph.picture($0.fontName))
        }, selection: selection, choose: choose)
    }
}

extension ArabicFaceMenuRows where Value == Settings.IslamArabicFace {
    /// The five faces of the Islam and Hadith tabs, under the names given.
    init(uthmani: String, indopak: String, hijazi: String, kufi: String, selection: Value,
         choose: @escaping (Value) -> Void) {
        self.init(faces: [
            (.uthmani, uthmani, Value.uthmani.fontName),
            (.indopak, indopak, Value.indopak.fontName),
            (.hijazi, hijazi, Value.hijazi.fontName),
            (.kufi, kufi, Value.kufi.fontName),
            (.basic, String(localized: "Basic"), Value.basic.fontName),
        ], selection: selection, choose: choose)
    }
}

/// A face's ع as a menu symbol: drawn by its ink, since every face sits differently in its line.
@MainActor
private enum ArabicFaceGlyph {
    private static var pictures: [String: UIImage] = [:]

    static func picture(_ fontName: String) -> UIImage? {
        if let known = pictures[fontName] { return known }
        let system = UIFont.systemFont(ofSize: 40, weight: .medium)
        guard let font = fontName == Settings.systemArabicFontName
            ? system.fontDescriptor.withDesign(.rounded).map({ UIFont(descriptor: $0, size: 40) }) ?? system
            : UIFont(name: fontName, size: 40) else { return nil }

        let line = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{0639}", attributes: [
            .font: font, .foregroundColor: UIColor.black,
        ]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard ink.width > 0, ink.height > 0 else { return nil }

        let size = CGSize(width: 24, height: 24)
        let scale = min(20 / ink.width, 20 / ink.height)
        let drawn = UIGraphicsImageRenderer(size: size).image { context in
            let canvas = context.cgContext
            canvas.translateBy(x: size.width / 2, y: size.height / 2)
            canvas.scaleBy(x: scale, y: -scale)
            canvas.textPosition = CGPoint(x: -ink.midX, y: -ink.midY)
            CTLineDraw(line, canvas)
        }.withRenderingMode(.alwaysTemplate)
        pictures[fontName] = drawn
        return drawn
    }
}

@MainActor
enum MenuRowTitle {
    /// Rows of three, and never one button alone at the end: four are two and two, seven are three, two, two.
    nonisolated static func rows<T>(of items: [T]) -> [[T]] {
        var rows: [[T]] = []
        var left = items[...]
        while !left.isEmpty {
            let count = left.count == 4 || left.count == 2 ? 2 : min(3, left.count)
            rows.append(Array(left.prefix(count)))
            left = left.dropFirst(count)
        }
        return rows
    }

    /// The rows of a choice. The one that is on is lit in a shape whose round ends eat into its name, and a
    /// name on two lines makes that shape taller than the others (Abu, 2026-12-23: "the roundness is different
    /// and it cuts it off and looks ugly"). So names in a row of three are one short word each, and where one
    /// is longer (another language) an even number of choices goes two to a row, which holds about twice as much.
    static func choiceRows<T>(of items: [T], names: [String]) -> [[T]] {
        let size = UIApplication.shared.preferredContentSizeCategory
        guard items.count > 4, items.count.isMultiple(of: 2), !size.isAccessibilityCategory,
              names.contains(where: { width($0) > room(columns: 3) - roundEnds }) else { return rows(of: items) }
        return stride(from: 0, to: items.count, by: 2).map { Array(items[$0..<min($0 + 2, items.count)]) }
    }

    /// What the lit shape's two round ends take from a name's line, at the height the name stands.
    private static let roundEnds: CGFloat = 13

    /// `title` with its line break where a reader would put it. A name a little too long for its button is
    /// hyphenated by the system ("Two Col-umns"); one that would be is broken at the space instead. A name
    /// that fits, or that the system would break at a space by itself, is left alone.
    static func fitted(_ title: String, columns: Int) -> String {
        guard columns > 1, title.contains(" ") else { return title }
        let size = UIApplication.shared.preferredContentSizeCategory
        // Plain lines there (see the top of the file).
        guard !size.isAccessibilityCategory else { return title }
        let key = "\(columns)|\(size.rawValue)|\(title)"
        if let known = fittedTitles[key] { return known }
        let fitted = broken(title, room: room(columns: columns))
        fittedTitles[key] = fitted
        return fitted
    }

    private static var fittedTitles: [String: String] = [:]

    /// The width of a name's line, measured on iOS 17, 18 and 27 (2026-12-21).
    private static func room(columns: Int) -> CGFloat {
        if #available(iOS 26.0, *) { return columns == 2 ? 118 : 79 }
        return columns == 2 ? 106 : 68
    }

    /// A name's own width in the row's font.
    private static func width(_ text: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .medium)
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    private static func broken(_ title: String, room: CGFloat) -> String {
        guard width(title) > room else { return title }

        let words = title.split(separator: " ").map(String.init)
        var line = words[0]
        for (index, word) in words.enumerated().dropFirst() {
            if width(line + " " + word) <= room {
                line += " " + word
                continue
            }
            // The word that does not fit: does any piece of it, with its hyphen?
            guard pieces(of: word).contains(where: { width(line + " " + $0 + "-") <= room }) else { return title }
            return words[..<index].joined(separator: " ") + "\n" + words[index...].joined(separator: " ")
        }
        return title
    }

    /// The beginnings of `word` it may be hyphenated after.
    private static func pieces(of word: String) -> [String] {
        let locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en") as CFLocale
        guard CFStringIsHyphenationAvailableForLocale(locale) else { return [] }
        let text = word as NSString
        var pieces: [String] = []
        var end = text.length
        while true {
            let place = CFStringGetHyphenationLocationBeforeIndex(
                text, end, CFRange(location: 0, length: text.length), 0, locale, nil)
            guard place != kCFNotFound, place > 0, place < end else { return pieces }
            pieces.append(text.substring(to: place))
            end = place
        }
    }
}
#endif
