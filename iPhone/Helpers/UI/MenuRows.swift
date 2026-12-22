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
    private let symbolsOnly: Bool
    private let content: Content

    /// `symbolsOnly` draws small symbols without their names (up to four): for a pair or two of
    /// "smaller, larger", never for an action whose symbol alone would be a guess.
    init(_ title: String? = nil, symbolsOnly: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbolsOnly = symbolsOnly
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.4, *) {
            if symbolsOnly {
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
    let isEnabled: Bool

    var id: Value { value }

    init(_ value: Value, _ title: String, systemImage: String, isEnabled: Bool = true) {
        self.value = value
        self.title = title
        self.systemImage = systemImage
        self.isEnabled = isEnabled
    }
}

/// A choice drawn as buttons side by side, the one that is on lit: two or three in a row, more as rows of
/// three. `choose` runs only for a choice that is not already on.
struct MenuChoiceRows<Value: Hashable>: View {
    private let title: String
    private let showsTitle: Bool
    private let choices: [MenuChoice<Value>]
    private let selection: Value
    private let choose: (Value) -> Void

    /// `showsTitle: false` where the menu itself already says what is being chosen; the title is still what
    /// the plain picker below iOS 16.4 is called.
    init(_ title: String, showsTitle: Bool = true, choices: [MenuChoice<Value>], selection: Value,
         choose: @escaping (Value) -> Void) {
        self.title = title
        self.showsTitle = showsTitle
        self.choices = choices
        self.selection = selection
        self.choose = choose
    }

    var body: some View {
        if #available(iOS 16.4, *) {
            let rows = MenuRowTitle.rows(of: choices)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                MenuRow(showsTitle && index == 0 ? title : nil) {
                    ForEach(row) { choice in
                        button(choice, columns: row.count)
                    }
                }
            }
            // A menu's marks are read when its rows are built: rebuilt per choice, they never lie.
            .id(selection)
        } else {
            Picker(title, selection: Binding(get: { selection }, set: { pick($0) })) {
                ForEach(choices) { choice in
                    Label(choice.title, systemImage: choice.systemImage).tag(choice.value)
                }
            }
            .pickerStyle(.inline)
        }
    }

    private func button(_ choice: MenuChoice<Value>, columns: Int) -> some View {
        let isOn = choice.value == selection
        return Toggle(isOn: Binding(get: { isOn }, set: { _ in pick(choice.value) })) {
            Label(MenuRowTitle.fitted(choice.title, columns: columns),
                  systemImage: isOn && !Self.lightsTheChoice ? "checkmark.circle.fill" : choice.systemImage)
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
        let next = min(max(size.value.wrappedValue + step, size.range.lowerBound), size.range.upperBound)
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
/// each began with "Copy".
struct CopyPartsMenuRow: View {
    let arabic: String
    let transliteration: String
    let translation: String

    var body: some View {
        MenuRow(String(localized: "Copy")) {
            MenuRowButton(String(localized: "Arabic"), systemImage: "character.ar") { AppClipboard.copy(arabic) }
            MenuRowButton(String(localized: "Transliteration"), systemImage: "character.textbox") {
                AppClipboard.copy(transliteration)
            }
            MenuRowButton(String(localized: "Translation"), systemImage: "character.book.closed") {
                AppClipboard.copy(translation)
            }
        }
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

    private static func broken(_ title: String, room: CGFloat) -> String {
        let font = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .medium)
        func width(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width }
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
