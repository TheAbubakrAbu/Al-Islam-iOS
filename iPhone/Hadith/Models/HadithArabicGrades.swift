import SwiftUI

/// A hadith's grading in Arabic (HadithArabicGrades.bin, built by Scripts/build_hadith_arabic_grades.py;
/// Abu, 2026-12-13: "I don't see Arabic grading anywhere"). The packs carry each verdict in sunnah.com's
/// English alone, so the Arabic above a hadith ended in an English verdict. A verdict's Arabic is, in
/// this order: sunnah.com's own Arabic where it gives one (al-Albani and Zubair Ali Za'i on Abu Dawud,
/// al-Adab al-Mufrad and Mishkat), else the verdict's technical term ("Hasan Sahih": حسن صحيح) from a
/// table the script holds to the source's own pairs, else nothing: a verdict written as a sentence is
/// left in the English it was written in and never translated here.
///
/// One small file read in place, as HadithAttribution.bin is: "HAG1", the graders, the verdicts, the
/// distinct lines (a row's verdicts in order), then two bytes a row naming its line.
final class HadithArabicGradeIndex: @unchecked Sendable {
    static let shared = HadithArabicGradeIndex()

    struct Verdict: Equatable {
        /// Its place among the row's English verdicts (`HadithBookData.Hadith.grades`), whose rung colours
        /// it; nil for a verdict the source gives in Arabic alone.
        let english: Int?
        /// The scholar, in Arabic.
        let name: String
        let grade: String
    }

    private let data: Data?
    private let graders: [String]
    private let verdicts: [String]
    private let lineCount: Int
    /// Where the lines' offsets (four bytes each, one more than the lines) and the lines themselves start.
    private let offsetsStart: Int
    private let linesStart: Int
    private let books: [String: (rows: Int, start: Int)]

    private static let noLine = 0xFFFF
    private static let arabicOnly = 255

    private init() {
        let url = Bundle.main.url(forResource: "HadithArabicGrades", withExtension: "bin", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithArabicGrades", withExtension: "bin", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithArabicGrades", withExtension: "bin")
        var graders: [String] = []
        var verdicts: [String] = []
        var lineCount = 0
        var offsetsStart = 0
        var linesStart = 0
        var found: [String: (rows: Int, start: Int)] = [:]
        var mapped: Data?
        if let url, let file = try? Data(contentsOf: url, options: .alwaysMapped), file.count > 8,
           file.prefix(4) == Data("HAG1".utf8) {
            let parsed: Bool = file.withUnsafeBytes { raw in
                var at = 4
                func u16() -> Int? {
                    guard at + 2 <= raw.count else { return nil }
                    defer { at += 2 }
                    return Int(raw.loadUnaligned(fromByteOffset: at, as: UInt16.self).littleEndian)
                }
                func u32() -> Int? {
                    guard at + 4 <= raw.count else { return nil }
                    defer { at += 4 }
                    return Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian)
                }
                func text(_ length: Int) -> String? {
                    guard at + length <= raw.count else { return nil }
                    defer { at += length }
                    return String(bytes: raw[at..<(at + length)], encoding: .utf8)
                }
                guard let graderCount = u16() else { return false }
                for _ in 0..<graderCount {
                    guard at < raw.count else { return false }
                    let length = Int(raw[at])
                    at += 1
                    guard let name = text(length) else { return false }
                    graders.append(name)
                }
                guard let verdictCount = u16() else { return false }
                verdicts.reserveCapacity(verdictCount)
                for _ in 0..<verdictCount {
                    guard let length = u16(), let verdict = text(length) else { return false }
                    verdicts.append(verdict)
                }
                guard let lines = u32(), at + 4 * (lines + 1) <= raw.count else { return false }
                lineCount = lines
                offsetsStart = at
                linesStart = at + 4 * (lines + 1)
                let linesLength = Int(raw.loadUnaligned(fromByteOffset: at + 4 * lines, as: UInt32.self).littleEndian)
                at = linesStart + linesLength
                guard at < raw.count else { return false }
                let bookCount = Int(raw[at])
                at += 1
                for _ in 0..<bookCount {
                    guard at < raw.count else { return false }
                    let length = Int(raw[at])
                    at += 1
                    guard let slug = text(length), let rows = u32(), let start = u32(),
                          start + 2 * rows <= raw.count else { return false }
                    found[slug] = (rows, start)
                }
                return true
            }
            if parsed { mapped = file }
        }
        data = mapped
        self.graders = mapped == nil ? [] : graders
        self.verdicts = mapped == nil ? [] : verdicts
        self.lineCount = mapped == nil ? 0 : lineCount
        self.offsetsStart = offsetsStart
        self.linesStart = linesStart
        books = mapped == nil ? [:] : found
    }

    var isBundled: Bool { data != nil }

    /// How many rows the file holds for a book: the tests hold it to the book's own count.
    func rowCount(slug: String) -> Int? { books[slug]?.rows }

    /// The row's verdicts in Arabic, in the order its English verdicts stand (`HadithBookData.Hadith.row`,
    /// its place in its book). Empty for a row with no grading, and for one none of whose verdicts has an
    /// Arabic; a line may leave out a verdict that has none.
    func verdicts(slug: String, row: Int) -> [Verdict] {
        guard let data, let book = books[slug], row >= 0, row < book.rows else { return [] }
        return data.withUnsafeBytes { raw in
            let line = Int(raw.loadUnaligned(fromByteOffset: book.start + 2 * row, as: UInt16.self).littleEndian)
            guard line != Self.noLine, line < lineCount else { return [] }
            let from = linesStart + Int(raw.loadUnaligned(fromByteOffset: offsetsStart + 4 * line, as: UInt32.self).littleEndian)
            guard from < raw.count else { return [] }
            let count = Int(raw[from])
            guard from + 1 + 4 * count <= raw.count else { return [] }
            return (0..<count).compactMap { index in
                let at = from + 1 + 4 * index
                let english = Int(raw[at])
                let grader = Int(raw[at + 1])
                let verdict = Int(raw.loadUnaligned(fromByteOffset: at + 2, as: UInt16.self).littleEndian)
                guard grader < graders.count, verdict < verdicts.count else { return nil }
                return Verdict(english: english == Self.arabicOnly ? nil : english, name: graders[grader], grade: verdicts[verdict])
            }
        }
    }

    /// Whether the row has an Arabic grading line at all: two bytes read, nothing built.
    func hasLine(slug: String, row: Int) -> Bool {
        guard let data, let book = books[slug], row >= 0, row < book.rows else { return false }
        return data.withUnsafeBytes { raw in
            Int(raw.loadUnaligned(fromByteOffset: book.start + 2 * row, as: UInt16.self).littleEndian) != Self.noLine
        }
    }
}

/// The grade line in Arabic, the twin of `HadithGradeLine`: "الدرجة: حسن صحيح (الألباني) · إسناده حسن
/// (زبير علي زئي)", each verdict in the colour of the rung its English names, so the two lines of one
/// hadith can never be coloured apart. Right-aligned and right to left in every interface, as the
/// Arabic it stands under is. Renders nothing for a row with no Arabic grading. The verdict the app goes by
/// comes first and stands out as it does in the English line.
struct HadithArabicGradeLine: View {
    let verdicts: [HadithArabicGradeIndex.Verdict]
    /// The row's English verdicts (`HadithBookData.Hadith.grades`), for the rung each names.
    let english: [(name: String, grade: String)]
    /// The point size of the English line it stands with (`HadithGradeLine`), sized by the caller. Both
    /// lines are the reader's to read, so this one is in the reader's Arabic face, not the system's.
    var size: CGFloat = 13

    @Environment(\.appearance) private var appearance

    /// The interface's own word for "Grade" in Arabic (the catalog's "Grade: ").
    static let label = "الدَّرَجَة: "

    /// "حسن صحيح (الألباني) · إسناده حسن (زبير علي زئي)": the shared and copied text's line.
    static func joined(_ verdicts: [HadithArabicGradeIndex.Verdict]) -> String {
        verdicts.map { "\($0.grade) (\($0.name))" }.joined(separator: " · ")
    }

    /// The verdicts with the one the app goes by first, as `HadithGrader.ordered` puts the English line it
    /// stands with. Not `marked` where that verdict has no Arabic.
    static func ordered(_ verdicts: [HadithArabicGradeIndex.Verdict],
                        english: [(name: String, grade: String)]) -> (verdicts: [HadithArabicGradeIndex.Verdict], marked: Bool) {
        guard verdicts.count > 1, let chosen = HadithGrader.current.pick(english),
              let first = verdicts.firstIndex(where: { $0.english == chosen }) else { return (verdicts, false) }
        return ([verdicts[first]] + verdicts.indices.filter { $0 != first }.map { verdicts[$0] }, true)
    }

    /// The four rungs' own terms, which say their rung themselves (without their marks).
    static let plainTerms: [String: HadithVerdictTier] = [
        "صحيح": .sahih, "حسن صحيح": .sahih, "حسن": .hasan, "ضعيف": .daif, "موضوع": .mawdoo,
    ]

    /// The rung a verdict is coloured by: its own when it is a rung's plain term, else its English
    /// twin's, as that is the verdict the Arabic says. The two agree on all but two rows, where
    /// sunnah.com's Arabic and English differ (Abu Dawud 481 and 485, al-Albani: حسن beside "Sahih",
    /// صحيح beside "Hasan"); each line is coloured as it reads.
    static func tier(_ verdict: HadithArabicGradeIndex.Verdict, english: [(name: String, grade: String)]) -> HadithVerdictTier? {
        if let own = plainTerms[verdict.grade.removingArabicDiacriticsAndSigns] { return own }
        guard let index = verdict.english, english.indices.contains(index) else { return nil }
        return HadithVerdictTier.of(english[index].grade)
    }

    /// The words in `face`, and the colon, the dots and the brackets in the system's: IndoPak draws a
    /// bracket as nothing, which ran each scholar into the next verdict.
    private func line(_ face: Font) -> Text {
        func words(_ text: String) -> Text { Text(verbatim: text).font(face) }
        func sign(_ text: String) -> Text { Text(verbatim: text).foregroundColor(.secondary) }
        let (verdicts, marked) = Self.ordered(self.verdicts, english: english)
        var result = words(Self.label.trimmingCharacters(in: CharacterSet(charactersIn: ": "))).foregroundColor(.secondary) + sign(": ")
        for (index, entry) in verdicts.enumerated() {
            if index > 0 { result = result + sign(" · ") }
            let tier = Self.tier(entry, english: english)
            let bold = tier != nil && (!marked || index == 0)
            result = result + words(entry.grade).foregroundColor(tier?.color ?? .secondary).fontWeight(bold ? .semibold : nil)
            result = result + sign(" (") + words(entry.name).foregroundColor(marked && index == 0 ? .primary : .secondary) + sign(")")
        }
        return result
    }

    @ViewBuilder
    private var styledLine: some View {
        if let name = ArabicNameMetrics.fontName(.islam, in: appearance) {
            let arabicSize = size * ArabicNameMetrics.scale(for: name)
            line(.custom(name, fixedSize: arabicSize))
                .font(.system(size: size, design: .rounded))
                .arabicFontDesign(custom: true)
                .padding(.vertical, -(arabicSize * ArabicNameMetrics.trim).rounded())
        } else {
            line(.system(size: size, design: .rounded)).font(.system(size: size, design: .rounded))
        }
    }

    var body: some View {
        if !verdicts.isEmpty {
            styledLine
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // `.trailing` is the right edge only left to right: the line hugs the right edge in the
                // Arabic interface too, as the hadith's Arabic does.
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel(Text(verbatim: Self.label + Self.joined(Self.ordered(verdicts, english: english).verdicts)))
                .environment(\.locale, Locale(identifier: "ar"))
        }
    }
}
