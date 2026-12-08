// swift Scripts/check_uthmani_prose_font.swift Uthmani.ttf UthmaniProse.ttf words.txt
//
// The gate for Scripts/build_uthmani_prose_font.py: shapes every word (one per line) in both faces
// with CoreText, the engine the app draws with, and fails unless
//   * the prose face's glyphs equal the Hafs face's once its `yehdots` marks are taken out,
//   * a word gets one `yehdots` for every final ي (U+064A after a joining letter, ignoring marks),
//   * no word ending in ى (U+0649) gets one.
import CoreGraphics
import CoreText
import Foundation

func load(_ path: String) -> (CTFont, CGFont) {
    let data = try! Data(contentsOf: URL(fileURLWithPath: path))
    let cg = CGFont(CGDataProvider(data: data as CFData)!)!
    return (CTFontCreateWithGraphicsFont(cg, 40, nil, nil), cg)
}

func glyphNames(_ word: String, _ font: (CTFont, CGFont)) -> [String] {
    let attr = NSAttributedString(string: word, attributes: [kCTFontAttributeName as NSAttributedString.Key: font.0])
    let line = CTLineCreateWithAttributedString(attr)
    var names: [String] = []
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let n = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: n)
        CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
        names += glyphs.map { (font.1.name(for: $0) as String?) ?? "?" }
    }
    return names
}

let args = CommandLine.arguments
let hafs = load(args[1]), prose = load(args[2])
let words = try! String(contentsOfFile: args[3], encoding: .utf8).split(separator: "\n").map(String.init)

// Letters that do not join to the letter after them: a ي after one of these is standalone.
let nonJoining: Set<Character> = ["ا", "أ", "إ", "آ", "ٱ", "د", "ذ", "ر", "ز", "و", "ؤ", "ة", "ء", "ى"]
func isMark(_ s: Unicode.Scalar) -> Bool { (0x064B...0x065F).contains(s.value) || s.value == 0x0670 || (0x06D6...0x06ED).contains(s.value) }

func expectedFinals(_ word: String) -> Int {
    let letters = word.unicodeScalars.filter { !isMark($0) && $0.value != 0x0640 }.map(Character.init)
    var count = 0
    for (i, c) in letters.enumerated() where c == "ي" && i > 0 {
        let next = i + 1 < letters.count ? letters[i + 1] : nil
        // The hamza on the line (ء) joins neither way, so a ي before it is final too (شيء).
        let joinsNext = next.map { $0 != "ء" && $0.unicodeScalars.first!.properties.generalCategory == .otherLetter } ?? false
        if !joinsNext && !nonJoining.contains(letters[i - 1]) { count += 1 }
    }
    return count
}

var failures = 0, dotted = 0
for word in words {
    let a = glyphNames(word, hafs), b = glyphNames(word, prose)
    let marks = b.filter { $0 == "yehdots" }.count
    let stripped = b.filter { $0 != "yehdots" }
    let expected = expectedFinals(word)
    dotted += marks
    if stripped != a || marks != expected {
        failures += 1
        if failures <= 40 { print("MISMATCH", word, "expected", expected, "got", marks, "\n  hafs ", a, "\n  prose", b) }
    }
}
print("\(words.count) words shaped, \(dotted) final ya dotted, \(failures) mismatches")
exit(failures == 0 ? 0 : 1)
