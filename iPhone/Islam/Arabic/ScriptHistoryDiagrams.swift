#if os(iOS)
import SwiftUI
import CoreText

// Where the dots and the vowel signs came from, drawn (Abu, 2026-12-06: "add arabic dots and tashkeel origins
// ... how and when they were added and what they looked like, different iterations"). Two cards:
//
// - `ScriptStagesCard`: one phrase of 9:3 written five times, once for each stage of the writing, from the
//   bare outline of Uthman's copies to the printed muSHaf. What a stage added is drawn in full ink (in red
//   where the scribes used red); what was already there is grey. Each row is in the hand of its time: Hijazi
//   for Uthman's copies and Abu al-Aswad's dots, Kufic from the letter dots on, the print's Naskh last
//   (Abu, 2026-12-07: "wasn't Uthman's time Hijazi not the Kufi one").
// - `LetterShapesCard`: the outlines that several letters shared before the dots, and the letters each stood for.
//
// They show in "Dots, Vowels and the Uthmaani Script" (PreservationOfTheQuran.swift, as `.scriptStages` and
// `.letterShapes`) and on the Arabic tab's Tashkeel page. iPhone only: the watch keeps the article's words.
//
// The corpus builder (Scripts/build_islam_corpus.py) reads `ScriptStage(` and `LetterShape(` below for Ask AI,
// so keep their literal shape: every argument a string literal, in this order.

// MARK: - The phrase

/// The words every stage writes: the end of 9:3, "...from the polytheists, and [so is] His Messenger". It is
/// the ayah of the story the article tells, of the man who read the Messenger's vowel wrongly and moved Abu
/// al-Aswad to mark the vowels. The Hafs text is the Quran the app ships (checked by `ScriptHistoryTests`);
/// every earlier stage is worked out from it here, never typed by hand.
enum ScriptHistoryPhrase {
    static let reference = "9:3"
    /// Word indexes in the Hafs text of 9:3, from 0.
    static let words: ClosedRange<Int> = 12...14
    static let hafs = "مِّنَ ٱلۡمُشۡرِكِينَ وَرَسُولُهُۥۚ"

    /// Fatha, kasra, damma and the three tanween: the marks Abu al-Aswad wrote as dots.
    static let vowels: Set<UInt32> = [0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650]
    static let dammas: Set<UInt32> = [0x064C, 0x064F]
    static let kasras: Set<UInt32> = [0x064D, 0x0650]
    static let tanween: Set<UInt32> = [0x064B, 0x064C, 0x064D]

    /// The muSHaf's own signs for the reciter, which al-Khaleel's set did not have: the small high waw of a
    /// long ending, the pause signs, the maddah, the dagger alif.
    private static let printSigns: Set<UInt32> = Set(0x06D6...0x06DC).union([0x06E5, 0x06E6, 0x0653, 0x0670])

    /// Al-Khaleel's signs: the vowels, the shaddah and the sukoon on the same letters. His sukoon was already
    /// the head of a khaa, from khafeef (ad-Daani, al-MuHkam), so the muSHaf's U+06E1 stays; the alif of waSl
    /// is a plain alif.
    static var signs: String {
        mapped(hafs) { value in
            switch value {
            case 0x0671: return 0x0627
            case let mark where printSigns.contains(mark): return nil
            default: return value
            }
        }
    }

    /// The letters with all their dots, and the vowels (still drawn as Abu al-Aswad's dots).
    static var letterDots: String { mapped(signs) { [0x0651, 0x06E1].contains($0) ? nil : $0 } }

    /// The same before the letters had their dots.
    static var vowelDots: String { letterDots.removingArabicDots }

    /// The outline alone.
    static var rasm: String { mapped(vowelDots) { vowels.contains($0) ? nil : $0 } }

    private static func mapped(_ text: String, _ transform: (UInt32) -> UInt32?) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if let value = transform(scalar.value), let mapped = Unicode.Scalar(value) { scalars.append(mapped) }
        }
        return String(scalars)
    }
}

// MARK: - The stages

/// One stage of the writing: when, who, what it added. Drawn by `ScriptStagesCard`, read by the corpus builder.
struct ScriptStage: Identifiable {
    enum Kind: Int, CaseIterable { case rasm, vowelDots, letterDots, signs, print }

    let kind: Kind
    let when: String
    let who: String
    let change: String
    var id: Int { kind.rawValue }

    init(_ kind: Kind, when: String, who: String, change: String) {
        self.kind = kind
        self.when = when
        self.who = who
        self.change = change
    }

    static let title = "One phrase of 9:3, stage by stage"
    static let note = "What each stage added is in full ink, and in red where the scribes used red; what was there before is grey. The first two rows are in the slanting Hijazi hand of Uthman’s copies and the decades after them; the next two are in the angular Kufic that replaced it in copies of the Quran from the end of the 1st century AH. Within each hand only the marks change."

    static let all: [ScriptStage] = [
        ScriptStage(.rasm, when: "About 25 AH · 645 CE", who: "Uthman’s copies",
                    change: "The outline alone: no vowel signs, and only the odd letter given its dots, drawn here with none. Without them ش looks like س, and the letters ب ن ي share one tooth."),
        ScriptStage(.vowelDots, when: "d. 69 AH · 688 CE", who: "Abu al-Aswad ad-Du’ali",
                    change: "Dots in a colour unlike the ink, in practice red: above the letter for a, in front of it (to its left) for u, beneath it for i, and two for tanween. The dot in front of the laam of rasooluhu is the vowel the reciter got wrong."),
        ScriptStage(.letterDots, when: "By about 90 AH · 709 CE", who: "NaSr ibn Aasim and Yahya ibn Ya‘mur",
                    change: "Dots in the ink of the letters, now on every letter that needs them: ش from س, and ن and ي from ب. A few such dots were older, and the reports place this work under al-Hajjaaj. The red vowel dots stay."),
        ScriptStage(.signs, when: "d. 170 AH · 786 CE", who: "al-Khaleel ibn Ahmad",
                    change: "Small letters take the place of the red dots: a flat alif above for a, a small waw for u, a yaa beneath for i, a shin (from shadeed) for a doubled letter and a khaa (from khafeef) for no vowel. Copyists of the muSHaf kept the dots for generations; these signs spread in its copies from the 4th century AH."),
        ScriptStage(.print, when: "1342 AH · 1924 CE", who: "The printed muSHaf, Cairo then Madinah",
                    change: "Signs for the reciter: the mark of waSl over the alif, the small waw of the long ending, and the small jeem of a permitted pause. A small round zero (not in these words) marks a letter written but never pronounced."),
    ]
}

/// How a stage draws its words: the face, the text, and which parts are lit.
struct ScriptLook {
    enum Paint { case lit, faded, redLit, redFaded, hidden }

    let font: String
    let size: CGFloat
    let text: String
    var letters: Paint = .faded
    /// Letters whose detached small parts (their dots, the waSl sign over an alif) are lit while the rest of
    /// the letter stays `letters`.
    var lightsDots: (UInt32) -> Bool = { _ in false }
    /// Glyphs lit whatever they are (the small waw is a letter to Unicode, but a sign to the reader).
    var litScalars: Set<UInt32> = []
    var mark: (UInt32) -> Paint = { _ in .hidden }

    /// Each stage in the hand of its time. Uthman's copies (c. 25 AH) and Abu al-Aswad's (d. 69 AH) were in
    /// the slanting Hijazi hand, as are the Birmingham, Sanaa and Paris leaves; Kufic grew out of it late in
    /// the 1st century AH and was the muSHaf's hand from the letter dots (c. 90 AH) to al-Khaleel and long
    /// after. The Hijazi face draws its letters dotless, which those two stages want; it could not draw the
    /// letter-dots row. Both early faces are drawn at `hand`: the Hijazi phrase is the Kufic one's size
    /// within a few points (245 x 34 against 265 x 28 at 27 pt).
    static func of(_ kind: ScriptStage.Kind, hand: CGFloat, print: CGFloat) -> ScriptLook {
        let phrase = ScriptHistoryPhrase.self
        let hijaziFont = Settings.hijaziFontName
        let kufiFont = Settings.kufiFontName
        switch kind {
        case .rasm:
            return ScriptLook(font: hijaziFont, size: hand, text: phrase.rasm, letters: .lit)
        case .vowelDots:
            return ScriptLook(font: hijaziFont, size: hand, text: phrase.vowelDots,
                              mark: { phrase.vowels.contains($0) ? .redLit : .hidden })
        case .letterDots:
            return ScriptLook(font: kufiFont, size: hand, text: phrase.letterDots, lightsDots: { _ in true },
                              mark: { phrase.vowels.contains($0) ? .redFaded : .hidden })
        case .signs:
            return ScriptLook(font: kufiFont, size: hand, text: phrase.signs, mark: { _ in .lit })
        case .print:
            let added: Set<UInt32> = [0x06E5, 0x06DA]
            return ScriptLook(font: Settings.hafsUthmaniFontName, size: print, text: phrase.hafs,
                              lightsDots: { $0 == 0x0671 }, litScalars: added,
                              mark: { added.contains($0) ? .lit : .faded })
        }
    }
}

// MARK: - Drawing

/// A line laid out once by Core Text and kept as filled outlines, sorted by how each part is painted. Core
/// Text places every glyph exactly as a Text would; the outlines let a vowel be swapped for a dot and a
/// letter's dots be lit apart from its body, which no attributed string can do.
struct ScriptDrawing {
    var lit = CGMutablePath()
    var faded = CGMutablePath()
    var redLit: [CGRect] = []
    var redFaded: [CGRect] = []
    var size: CGSize = .zero
    /// How many detached parts of letters were lit: a letter's dots, the waSl sign (for the tests).
    private(set) var litParts = 0

    private struct Glyph {
        let scalar: UInt32
        let index: Int
        let path: CGPath
        var box: CGRect { path.boundingBoxOfPath }
        var isMark: Bool {
            Unicode.Scalar(scalar)?.properties.generalCategory == .nonspacingMark
        }
    }

    private static func lay(_ text: String, font: CTFont) -> [Glyph] {
        let units = Array(text.utf16)
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
        var glyphs: [Glyph] = []
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var ids = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            var indices = [CFIndex](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(), &ids)
            CTRunGetPositions(run, CFRange(), &positions)
            CTRunGetStringIndices(run, CFRange(), &indices)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
            for i in 0..<count {
                var place = CGAffineTransform(translationX: positions[i].x, y: positions[i].y)
                guard let path = CTFontCreatePathForGlyph(runFont, ids[i], &place), !path.isEmpty,
                      units.indices.contains(indices[i]) else { continue }
                glyphs.append(Glyph(scalar: UInt32(units[indices[i]]), index: indices[i], path: path))
            }
        }
        return glyphs
    }

    /// A letter's outline split into its body and its dots: the small outlines whose middle lies outside the
    /// bounds of its largest one. A counter (the hole of a waw or a meem) sits inside those bounds and stays
    /// with the body. Lighting dots by laying out a dotless twin and clipping did not work: Noto Kufi draws a
    /// dotted medial yaa 1.5 pt wider than any dotless tooth, so a sliver of its body lit up.
    private static func split(_ path: CGPath, size: CGFloat) -> (body: CGMutablePath, dots: [CGPath]) {
        var parts: [CGMutablePath] = []
        path.applyWithBlock { element in
            let points = element.pointee.points
            switch element.pointee.type {
            case .moveToPoint:
                let part = CGMutablePath()
                part.move(to: points[0])
                parts.append(part)
            case .addLineToPoint: parts.last?.addLine(to: points[0])
            case .addQuadCurveToPoint: parts.last?.addQuadCurve(to: points[1], control: points[0])
            case .addCurveToPoint: parts.last?.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .closeSubpath: parts.last?.closeSubpath()
            @unknown default: break
            }
        }
        let body = CGMutablePath()
        var dots: [CGPath] = []
        func area(_ part: CGPath) -> CGFloat { part.boundingBoxOfPath.width * part.boundingBoxOfPath.height }
        guard let main = parts.max(by: { area($0) < area($1) }) else { return (body, dots) }
        let mainBox = main.boundingBoxOfPath
        for part in parts {
            let box = part.boundingBoxOfPath
            if part !== main, max(box.width, box.height) < size * 0.22, !mainBox.contains(CGPoint(x: box.midX, y: box.midY)) {
                dots.append(part)
            } else {
                body.addPath(part)
            }
        }
        return (body, dots)
    }

    init(_ look: ScriptLook) {
        let font = CTFontCreateWithName(look.font as CFString, look.size, nil)
        let glyphs = Self.lay(look.text, font: font)
        let radius = look.size * 0.085

        // Everything in the line's own space (y up, baseline at 0); flipped into the view's at the end.
        let lit = CGMutablePath(), faded = CGMutablePath()
        var redLit: [CGRect] = [], redFaded: [CGRect] = []
        var bounds = CGRect.null
        var litParts = 0

        func add(_ path: CGPath, _ paint: ScriptLook.Paint) {
            switch paint {
            case .lit: lit.addPath(path)
            case .faded: faded.addPath(path)
            default: return
            }
            bounds = bounds.union(path.boundingBoxOfPath)
        }

        let letters = glyphs.filter { !$0.isMark }
        for glyph in glyphs {
            if look.litScalars.contains(glyph.scalar) {
                add(glyph.path, .lit)
            } else if !glyph.isMark {
                if look.lightsDots(glyph.scalar) {
                    let (body, dots) = Self.split(glyph.path, size: look.size)
                    add(body, look.letters)
                    for dot in dots { add(dot, .lit) }
                    litParts += dots.count
                } else {
                    add(glyph.path, look.letters)
                }
            } else {
                let paint = look.mark(glyph.scalar)
                switch paint {
                case .redLit, .redFaded:
                    // The vowel as Abu al-Aswad wrote it: a dot where the sign would sit, and for u, a dot
                    // in front of the letter ("amaam al-Harf", to its left, where the next letter is
                    // written), at the height of the sign. Core Text lists a right-to-left run's glyphs
                    // in visual order, so the letter is found by its place in the string.
                    let box = glyph.box
                    var center = CGPoint(x: box.midX, y: box.midY)
                    if ScriptHistoryPhrase.dammas.contains(glyph.scalar),
                       let base = glyphs.filter({ !$0.isMark && $0.index < glyph.index }).max(by: { $0.index < $1.index }) {
                        center = CGPoint(x: base.box.minX - radius * 0.4, y: box.midY - radius * 0.6)
                    }
                    let offsets: [CGFloat] = ScriptHistoryPhrase.tanween.contains(glyph.scalar) ? [radius * 1.3, -radius * 1.3] : [0]
                    // A dot never sits on a letter's ink. The Hijazi face sets the kasra of a medial kaf
                    // inside the kaf's flat stroke, and the u dot in front of a seen meets the head of the
                    // waw after it: such a dot steps down (for i) or up, half a radius at a time, until it
                    // is clear, as a scribe would have set it beside the stroke.
                    let down = ScriptHistoryPhrase.kasras.contains(glyph.scalar)
                    for _ in 0..<16 {
                        let touches = offsets.contains { dx in
                            let dot = CGRect(x: center.x + dx - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                            let circle = CGPath(ellipseIn: dot, transform: nil)
                            return letters.contains { $0.box.intersects(dot) && circle.intersects($0.path) }
                        }
                        guard touches else { break }
                        center.y += down ? -radius * 0.5 : radius * 0.5
                    }
                    for dx in offsets {
                        let dot = CGRect(x: center.x + dx - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                        if paint == .redLit { redLit.append(dot) } else { redFaded.append(dot) }
                        bounds = bounds.union(dot)
                    }
                default:
                    add(glyph.path, paint)
                }
            }
        }

        guard !bounds.isNull else { return }
        bounds = bounds.insetBy(dx: -radius, dy: -radius)
        var flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -bounds.minX, ty: bounds.maxY)
        func flipped(_ path: CGPath) -> CGMutablePath {
            path.mutableCopy(using: &flip) ?? CGMutablePath()
        }
        func flipped(_ rect: CGRect) -> CGRect { rect.applying(flip) }

        self.lit = flipped(lit)
        self.faded = flipped(faded)
        self.redLit = redLit.map(flipped)
        self.redFaded = redFaded.map(flipped)
        self.size = bounds.size
        self.litParts = litParts
    }
}

@MainActor
enum ScriptDrawingCache {
    static var drawings: [String: ScriptDrawing] = [:]

    static func drawing(_ kind: ScriptStage.Kind, hand: CGFloat, print: CGFloat) -> ScriptDrawing {
        let key = "\(kind.rawValue)-\(Int(hand * 10))-\(Int(print * 10))"
        if let drawing = drawings[key] { return drawing }
        let drawing = ScriptDrawing(ScriptLook.of(kind, hand: hand, print: print))
        drawings[key] = drawing
        return drawing
    }
}

/// One stage's words, drawn. As wide as the words at their size, narrower (and smaller) only when the row is.
struct ScriptStageLine: View {
    let kind: ScriptStage.Kind
    /// The Hijazi and Kufic rows' size.
    @ScaledMetric(relativeTo: .title2) private var handSize: CGFloat = 27
    @ScaledMetric(relativeTo: .title2) private var printSize: CGFloat = 31

    /// The red of the scribes' vowel dots, a shade lighter in the dark.
    static let red = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.96, green: 0.36, blue: 0.30, alpha: 1)
            : UIColor(red: 0.80, green: 0.16, blue: 0.12, alpha: 1)
    })

    var body: some View {
        let drawing = ScriptDrawingCache.drawing(kind, hand: handSize, print: printSize)
        if drawing.size.width > 0 {
            Canvas { context, size in
                let scale = size.width / drawing.size.width
                context.scaleBy(x: scale, y: scale)
                let grey = Color.primary.opacity(0.3)
                context.fill(Path(drawing.faded), with: .color(grey))
                context.fill(Path(drawing.lit), with: .color(.primary))
                for dot in drawing.redFaded {
                    context.fill(Path(ellipseIn: dot), with: .color(Self.red.opacity(0.4)))
                }
                for dot in drawing.redLit {
                    context.fill(Path(ellipseIn: dot), with: .color(Self.red))
                }
            }
            .aspectRatio(drawing.size.width / drawing.size.height, contentMode: .fit)
            .frame(maxWidth: drawing.size.width)
            // Its height follows its width, never a height the row offers: a List row first offers a
            // guessed height, and the line drew at a third of its size inside it.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The stages card

struct ScriptStagesCard: View {
    @Environment(\.appearance) private var appearance
    /// True on the Arabic tab's Tashkeel page, a translated screen: the card reads the interface language
    /// there (its words are manual catalog keys). In the Preservation article it keeps the article's
    /// English (`AppLanguage.article`), like the rest of that page.
    var translated = false

    private func shown(_ english: String) -> String {
        translated ? english.localizedDisplay : AppLanguage.article(english)
    }

    var body: some View {
        let accent = appearance.accent
        let stages = ScriptStage.all
        VStack(alignment: .leading, spacing: 0) {
            ArticleCardTitle(text: shown(ScriptStage.title), systemImage: "pencil.and.outline", accent: accent)
                .padding(.bottom, 12)

            ForEach(stages) { stage in
                let last = stage.id == stages.last?.id
                let when = shown(stage.when), who = shown(stage.who), change = shown(stage.change)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: when)
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundColor(accent)
                        .padding(.vertical, 2)
                        .padding(.horizontal, 8)
                        .background(Capsule().fill(accent.opacity(0.14)))

                    Text(verbatim: who)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    ScriptStageLine(kind: stage.kind)
                        .padding(.vertical, 4)

                    Text(verbatim: change)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, last ? 0 : 16)
                .padding(.leading, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                // The stop and the rail to the next one (`ArticleTimelineCard`'s).
                .background(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        Circle()
                            .strokeBorder(accent, lineWidth: 3)
                            .background(Circle().fill(accent.opacity(0.2)))
                            .frame(width: 14, height: 14)
                            .padding(.top, 4)
                        if !last {
                            Rectangle()
                                .fill(accent.opacity(0.35))
                                .frame(width: 2)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: 14)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(when), \(who). \(change)"))
            }

            Text(verbatim: shown(ScriptStage.note))
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard(shown(ScriptStage.title))
        .padding(.vertical, 3)
    }
}

// MARK: - One shape, several letters

/// An outline several letters shared before the dots: the shape, the letters, and their names (for VoiceOver
/// and Ask AI). The tooth and the faa-qaaf loop are shown in the middle of a word, where they share most.
struct LetterShape: Identifiable {
    let shape: String
    let letters: String
    let names: String
    var id: String { shape }

    init(_ shape: String, letters: String, names: String) {
        self.shape = shape
        self.letters = letters
        self.names = names
    }

    static let title = "One shape, several letters"
    static let note = "Before the dots, each grey outline stood for every letter under it, and the reader told them apart from the words he already knew. In the middle of a word five letters share one tooth."

    static let all: [LetterShape] = [
        LetterShape("ـٮـ", letters: "ـبـ ـتـ ـثـ ـنـ ـيـ", names: "bāʾ, tāʾ, thāʾ, nūn and yāʾ"),
        LetterShape("ح", letters: "ج ح خ", names: "jīm, ḥāʾ and khāʾ"),
        LetterShape("س", letters: "س ش", names: "sīn and shīn"),
        LetterShape("د", letters: "د ذ", names: "dāl and dhāl"),
        LetterShape("ر", letters: "ر ز", names: "rāʾ and zāy"),
        LetterShape("ص", letters: "ص ض", names: "ṣād and ḍād"),
        LetterShape("ط", letters: "ط ظ", names: "ṭāʾ and ẓāʾ"),
        LetterShape("ع", letters: "ع غ", names: "ʿayn and ghayn"),
        LetterShape("ـڡـ", letters: "ـفـ ـقـ", names: "fāʾ and qāf"),
    ]
}

struct LetterShapesCard: View {
    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .title2) private var shapeSize: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var lettersSize: CGFloat = 17

    var body: some View {
        let accent = appearance.accent
        let rows = stride(from: 0, to: LetterShape.all.count, by: 3).map { Array(LetterShape.all[$0..<min($0 + 3, LetterShape.all.count)]) }
        VStack(alignment: .leading, spacing: 10) {
            ArticleCardTitle(text: LetterShape.title, systemImage: "circle.grid.3x3", accent: accent)
                .padding(.bottom, 2)

            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: 8) {
                    ForEach(rows[index]) { shape in
                        tile(shape, accent: accent)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, .rightToLeft)
            }

            Text(verbatim: LetterShape.note)
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard(LetterShape.title)
        .padding(.vertical, 3)
    }

    private func tile(_ shape: LetterShape, accent: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: shape.shape)
                .font(.custom(Settings.kufiFontName, size: shapeSize))
                .foregroundColor(.primary.opacity(0.45))
            Text(verbatim: shape.letters)
                .font(.custom(Settings.kufiFontName, size: lettersSize))
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        // Every tile of a row as tall as the tallest.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(accent.opacity(0.06)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "One shape for \(shape.names)"))
    }
}
#endif
