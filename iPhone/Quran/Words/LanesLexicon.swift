#if os(iOS)
import SwiftUI

// Lane's full entry for a root, one tap under the app's own line about it (Abu, 2027-01-01: yes to "Lane's full
// entries"). The pack is built by Scripts/build_lanes_lexicon.py, which says what it holds and how it is laid out.
//
// The typed text is the Perseus Digital Library's, under Creative Commons Attribution-ShareAlike 3.0 (US): the pack
// keeps that license, apart from the app's own, and the credit line at the foot of the page is the one Perseus asks for.
// 1,604 of the 1,642 roots have an entry: Lane died before he finished, so some roots from qaaf on have none, and
// the door is not drawn for them.

// MARK: - The pack

struct LaneWord: Identifiable {
    struct Paragraph: Identifiable {
        let id: Int
        /// "2" where a new meaning begins, as Lane numbers them; empty for a shade of the same one.
        let number: String
        /// Lane's words, U+0001 and U+0002 around what he set in italics.
        let text: String
    }

    let id: Int
    let heading: String
    /// "Form II" for a verb; empty for a noun.
    let form: String
    let paragraphs: [Paragraph]

    /// The first thing he says it means, for the closed row. Only from the first paragraph: a later one may be
    /// about a name or a phrase made of the word.
    var gist: String {
        guard let text = paragraphs.first?.text, let start = text.firstIndex(of: "\u{1}") else { return "" }
        let words = text[start...].filter { $0 != "\u{1}" && $0 != "\u{2}" }.prefix { !";:([".contains($0) }
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,.])"))
        return words.count > 2 ? words.prefix(1).uppercased() + words.dropFirst() : ""
    }
}

struct LaneEntry {
    let words: [LaneWord]
    /// The root speaks of what Allah says of Himself, which some of Lane's sources explain as a figure of speech.
    let touchesAttributes: Bool
}

final class LanesLexicon: @unchecked Sendable {
    static let shared = LanesLexicon()
    private init() {}

    private static let none = 0xFFFF
    private static let headerLength = 16

    private let lock = NSLock()
    private var file: Data?
    private var failed = false

    /// Mapped, not read: the 20 KB of tables at the front are all a page without an entry ever touches.
    private func data() -> Data? {
        lock.lock(); defer { lock.unlock() }
        if let file { return file }
        guard !failed else { return nil }
        guard let url = Bundle.main.url(forResource: "LanesLexicon", withExtension: "lxk", subdirectory: "Data/Quran")
                ?? Bundle.main.url(forResource: "LanesLexicon", withExtension: "lxk"),
              let blob = try? Data(contentsOf: url, options: .mappedIfSafe),
              blob.count > Self.headerLength, blob.prefix(4).elementsEqual("LANE".utf8), Self.number(blob, 4, 2) == 1
        else { failed = true; return nil }
        file = blob
        return blob
    }

    private static func number(_ data: Data, _ offset: Int, _ bytes: Int) -> Int {
        guard offset >= 0, offset + bytes <= data.count else { return 0 }
        return (0..<bytes).reduce(0) { $0 | Int(data[data.startIndex + offset + $1]) << (8 * $1) }
    }

    /// Where a root's text lies: its block, its flags, its place in the block.
    private func row(ofRoot id: Int, in data: Data) -> (block: Int, flags: Int, start: Int, length: Int)? {
        let blocks = Self.number(data, 6, 2), roots = Self.number(data, 8, 4)
        guard (1...max(1, roots)).contains(id), roots > 0 else { return nil }
        let at = Self.headerLength + 16 * blocks + 12 * (id - 1)
        let block = Self.number(data, at, 2)
        guard block != Self.none, block < blocks else { return nil }
        return (block, Self.number(data, at + 2, 2), Self.number(data, at + 4, 4), Self.number(data, at + 8, 4))
    }

    func hasEntry(ofRoot id: Int) -> Bool {
        data().flatMap { row(ofRoot: id, in: $0) } != nil
    }

    /// Unpacks one block (1 MB of text), so a page asks for it off the main thread.
    func entry(ofRoot id: Int) -> LaneEntry? {
        guard let data = data(), let row = row(ofRoot: id, in: data) else { return nil }
        let at = Self.headerLength + 16 * row.block
        let offset = Self.number(data, at, 4), length = Self.number(data, at + 4, 4)
        guard offset + length <= data.count,
              let raw = SolidPack.xzDecompress(data.subdata(in: (data.startIndex + offset)..<(data.startIndex + offset + length))),
              row.start + row.length <= raw.count,
              let text = String(data: raw.subdata(in: (raw.startIndex + row.start)..<(raw.startIndex + row.start + row.length)), encoding: .utf8)
        else { return nil }
        return LaneEntry(words: Self.words(text), touchesAttributes: row.flags & 1 == 1)
    }

    private static func words(_ text: String) -> [LaneWord] {
        text.split(separator: "\u{1D}").enumerated().compactMap { index, word in
            let parts = word.split(separator: "\u{1E}", omittingEmptySubsequences: false)
            let title = (parts.first ?? "").split(separator: "\u{1F}", omittingEmptySubsequences: false)
            let paragraphs = parts.dropFirst().enumerated().compactMap { place, part -> LaneWord.Paragraph? in
                let fields = part.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)
                guard fields.count == 2, !fields[1].isEmpty else { return nil }
                return LaneWord.Paragraph(id: place, number: String(fields[0]), text: String(fields[1]))
            }
            guard !paragraphs.isEmpty else { return nil }
            return LaneWord(id: index, heading: String(title.first ?? ""), form: title.count > 1 ? String(title[1]) : "", paragraphs: paragraphs)
        }
    }
}

// MARK: - The door

/// Under a root's own lines, wherever a page shows them in full. Nothing where Lane has no entry.
struct LaneEntryDoor: View {
    @Environment(\.appearance) private var appearance

    let rootID: Int
    let letters: String
    /// A row of a List draws the system's own chevron; a card draws the look of its other doors.
    var inCard = false

    var body: some View {
        if LanesLexicon.shared.hasEntry(ofRoot: rootID) {
            NavigationLink {
                LazyDestination { LaneEntryView(rootID: rootID, letters: letters) }
            } label: {
                if inCard {
                    HStack(spacing: 8) {
                        Image(systemName: "text.book.closed")
                        Text("Lane\u{2019}s Full Entry")
                            .fontWeight(.medium)
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .font(.subheadline)
                    .foregroundColor(appearance.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(appearance.accent.opacity(0.10))
                    )
                } else {
                    Label("Lane\u{2019}s Full Entry", systemImage: "text.book.closed")
                        .font(.subheadline)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - The page

/// The whole article as Lane wrote it, a row a word: closed, what it first means; open, all he says. English in
/// every interface language, like the lines it is under.
struct LaneEntryView: View {
    @Environment(\.appearance) private var appearance

    let rootID: Int
    let letters: String

    @State private var entry: LaneEntry?
    @State private var isLoaded = false
    @State private var opened: Set<Int> = []
    @State private var showsHelp = false

    var body: some View {
        List {
            if let entry {
                about(entry)
                Section {
                    ForEach(entry.words) { word in
                        row(word)
                        if opened.contains(word.id) {
                            ForEach(word.paragraphs) { paragraph($0) }
                        }
                    }
                } header: {
                    SectionPillHeader(title: String(localized: "WORDS"), count: entry.words.count, icon: "character.book.closed")
                }
                credit
            } else if isLoaded {
                EmptyStateView("This entry could not be opened.", symbol: "text.book.closed", size: .page)
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Lane on \(letters)"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: rootID) {
            guard entry == nil else { return }
            let id = rootID
            let made = await Task.detached(priority: .userInitiated) { LanesLexicon.shared.entry(ofRoot: id) }.value
            entry = made
            isLoaded = true
            if let first = made?.words.first { opened = [first.id] }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-laneHelpOpen") { showsHelp = true }
            #endif
        }
    }

    private func about(_ entry: LaneEntry) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("An Arabic-English Lexicon, by Edward Lane")
                    .font(.subheadline.weight(.semibold))
                Text("He put the classical Arabic dictionaries into English from 1842 until he died in 1876, with the last letters unfinished. These are his words, not the app\u{2019}s.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if entry.touchesAttributes {
                    Text("Some of his sources explain what Allah says of Himself as a figure of speech. The app does not follow them: His attributes are true, in the way that befits Him.")
                        .font(.footnote)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 2)

            Button {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut) { showsHelp.toggle() }
            } label: {
                foldLine(isOpen: showsHelp) {
                    Text("How to Read It")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }
            }
            .buttonStyle(.plain)
            if showsHelp {
                ForEach(Self.help, id: \.mark) { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.mark)
                            .font(.footnote.weight(.semibold))
                        Text(line.meaning)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private static var help: [(mark: String, meaning: String)] {
        [
            (String(localized: "(S, K, TA)"),
             String(localized: "The dictionaries he takes it from. S is a\u{1E63}-\u{1E62}i\u{1E25}\u{0101}\u{1E25}, K al-Q\u{0101}m\u{016B}s, TA T\u{0101}j al-\u{02BF}Ar\u{016B}s, L Lis\u{0101}n al-\u{02BF}Arab, T at-Tahdh\u{012B}b, M al-Mu\u{1E25}kam, Msb al-Mi\u{1E63}b\u{0101}\u{1E25}, Mgh al-Mughrib, A al-As\u{0101}s.")),
            (String(localized: "Dark and gray"), String(localized: "Dark is what the word means. Gray is where it comes from and how it is used.")),
            (String(localized: "[ ]"), String(localized: "His own words, added to what the dictionaries say.")),
            (String(localized: "aor. \u{0640}\u{064E}"), String(localized: "The present tense, and the vowel in its middle.")),
            (String(localized: "inf. n."), String(localized: "The verbal noun, the ma\u{1E63}dar.")),
            (String(localized: "see 1, see 4"), String(localized: "The verb\u{2019}s forms by number: Form I, Form IV.")),
            (String(localized: "(tropical:)"), String(localized: "A use that grew out of the plain one, as a figure of speech.")),
            (String(localized: "pl., syn., q. v., trad., Kur"), String(localized: "Plural, a word of the same meaning, look that word up, hadith, Quran."))
        ]
    }

    private func foldLine<Words: View>(isOpen: Bool, @ViewBuilder words: () -> Words) -> some View {
        HStack(spacing: 8) {
            words()
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.down")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    private func row(_ word: LaneWord) -> some View {
        let isOpen = opened.contains(word.id)
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) {
                if isOpen { opened.remove(word.id) } else { opened.insert(word.id) }
            }
        } label: {
            foldLine(isOpen: isOpen) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if !word.heading.isEmpty {
                            Text(word.heading)
                                .islamArabicFace(base: 28, relativeTo: .title2)
                                .foregroundColor(appearance.accent)
                        }
                        if !word.form.isEmpty {
                            // Lane gives some forms by their number alone: then the number is the heading.
                            Text(verbatim: word.form)
                                .font(word.heading.isEmpty ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
                                .foregroundColor(word.heading.isEmpty ? appearance.accent : .secondary)
                        }
                    }
                    if !isOpen, !word.gist.isEmpty {
                        Text(verbatim: word.gist)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .leftToRightContent()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }

    private func paragraph(_ paragraph: LaneWord.Paragraph) -> some View {
        Text(Self.styled(paragraph))
            .font(.subheadline)
            .lineSpacing(3)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
            .leftToRightContent()
            // A List gives each row 11 points above and below: too far between a word and what is said of it.
            .padding(.top, paragraph.id == 0 ? -12 : -4)
            .listRowSeparator(.hidden)
            .accessibilityLabel(Self.spoken(paragraph))
    }

    private static func spoken(_ paragraph: LaneWord.Paragraph) -> String {
        paragraph.text.filter { $0 != "\u{1}" && $0 != "\u{2}" }
    }

    /// What he set in italics, the meanings, is dark and the rest of his English gray, since the interface's font
    /// has no italics that show. The Arabic is a size larger. The mark in front keeps a paragraph that opens in
    /// Arabic running left to right.
    static func styled(_ paragraph: LaneWord.Paragraph) -> AttributedString {
        var out = AttributedString("\u{200E}")
        if !paragraph.number.isEmpty {
            var number = AttributedString(paragraph.number + ".  ")
            number.font = .subheadline.weight(.bold)
            out += number
        }
        var run = "", isItalic = false, isArabic = false
        func close() {
            guard !run.isEmpty else { return }
            var piece = AttributedString(run)
            piece.font = isArabic ? .body : isItalic ? .subheadline.weight(.medium) : .subheadline
            piece.foregroundColor = isArabic || isItalic ? .primary : .secondary
            out += piece
            run = ""
        }
        for character in paragraph.text {
            switch character {
            case "\u{1}": close(); isItalic = true
            case "\u{2}": close(); isItalic = false
            default:
                if let scalar = character.unicodeScalars.first, !character.isWhitespace {
                    let arabic = (0x0600...0x06FF).contains(scalar.value)
                    if arabic != isArabic { close(); isArabic = arabic }
                }
                run.append(character)
            }
        }
        close()
        return out
    }

    private var credit: some View {
        Section {
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "Text provided by Perseus Digital Library, with funding from The U.S. Department of Education and The Max Planck Society.")
                Text("Corrected by the Lane\u{2019}s Lexicon project, and shared under [CC BY-SA 3.0 US](https://creativecommons.org/licenses/by-sa/3.0/us/). Changed here: the Arabic is in Arabic letters, each meaning starts a line, some typing slips are fixed, and four remarks that insult a people are left out.")
            }
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    /// `-rootPage <letters>` opens that root's page in place of the list, `-lanePage` its entry, for screenshots (DEBUG).
    @ViewBuilder
    func rootForScreenshots() -> some View {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let root = { (name: String) -> Int? in
            guard let at = arguments.firstIndex(of: name), arguments.indices.contains(at + 1) else { return nil }
            return RootMeaningStore.shared.id(ofLetters: arguments[at + 1])
        }
        if let id = root("-rootPage") {
            RootOccurrencesView(rootID: id)
        } else if let id = root("-lanePage") {
            LaneEntryView(rootID: id, letters: MorphologyStore.shared.root(id: id)?.letters ?? "")
        } else {
            self
        }
        #else
        self
        #endif
    }
}
#endif
