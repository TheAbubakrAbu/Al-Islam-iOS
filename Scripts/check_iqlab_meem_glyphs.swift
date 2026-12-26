// swift Scripts/check_iqlab_meem_glyphs.swift Uthmani-before.ttf Uthmani.ttf words.txt
//
// The gate for Scripts/patch_iqlab_meem_glyphs.py: draws every word (one per line) in both faces with
// CoreText, the engine the app draws with, and fails unless
//   * the two drawings match pixel for pixel (allowing only anti-aliasing where two contours that were
//     one glyph now overlap as two),
//   * every word is as wide as it was, so no line or mushaf page breaks differently,
//   * every small meem (U+06E2, U+06ED) starts a glyph of its own in the patched face, the meem the
//     iqlab paint colours, except where it shares one with the kasra over it (قِۭ, which this gate allows and
//     patch_word_ligature_colors.py cut on 2026-12-24).
import CoreGraphics
import CoreText
import Foundation

func load(_ path: String) -> CTFont {
    let data = try! Data(contentsOf: URL(fileURLWithPath: path))
    let cg = CGFont(CGDataProvider(data: data as CFData)!)!
    return CTFontCreateWithGraphicsFont(cg, 48, nil, nil)
}

let args = CommandLine.arguments
/// For a face whose small meems were never cut (Warsh.ttf): only a meem that lost its glyph fails.
let meemsAsBefore = args.contains("--meems-as-before")
let before = load(args[1]), after = load(args[2])
let words = try! String(contentsOfFile: args[3], encoding: .utf8).split(separator: "\n").map(String.init)

func line(_ word: String, _ font: CTFont) -> CTLine {
    CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [kCTFontAttributeName as NSAttributedString.Key: font]))
}

/// The word drawn in grey levels, 3x the em high, with room either side.
func pixels(_ line: CTLine, width: Int) -> [UInt8] {
    let height = 48 * 3
    var buffer = [UInt8](repeating: 0, count: width * height)
    buffer.withUnsafeMutableBytes { raw in
        let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: 0, alpha: 1)
        context.textPosition = CGPoint(x: 48, y: 60)
        CTLineDraw(line, context)
    }
    return buffer
}

/// UTF-16 offsets where a glyph starts.
func glyphStarts(_ line: CTLine) -> Set<Int> {
    var starts = Set<Int>()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let count = CTRunGetGlyphCount(run)
        var indices = [CFIndex](repeating: 0, count: count)
        CTRunGetStringIndices(run, CFRange(location: 0, length: count), &indices)
        indices.forEach { starts.insert($0) }
    }
    return starts
}

var failures = 0, meems = 0, ownBefore = 0, ownAfter = 0, withKasra = 0, worstPixel = 0, changedWords = 0
for word in words {
    let a = line(word, before), b = line(word, after)
    let widthA = CTLineGetTypographicBounds(a, nil, nil, nil), widthB = CTLineGetTypographicBounds(b, nil, nil, nil)
    var problems: [String] = []
    if abs(widthA - widthB) > 0.001 { problems.append("width \(widthA) -> \(widthB)") }

    let width = Int(widthA.rounded(.up)) + 96
    let pa = pixels(a, width: width), pb = pixels(b, width: width)
    var differing = 0, largest = 0
    for i in 0..<pa.count where abs(Int(pa[i]) - Int(pb[i])) > 8 {
        differing += 1
        largest = max(largest, abs(Int(pa[i]) - Int(pb[i])))
    }
    if differing > 0 { changedWords += 1 }
    worstPixel = max(worstPixel, largest)
    // Coverage summed where two parts overlap differs by some grey levels on a handful of pixels; a part
    // out of place moves hundreds of pixels by up to the full 255. Under 9 levels is not counted.
    if differing > 40 || largest > 96 { problems.append("\(differing) pixels differ, up to \(largest)") }

    let units = Array(word.utf16)
    let startsA = glyphStarts(a), startsB = glyphStarts(b)
    for (i, unit) in units.enumerated() where unit == 0x06E2 || unit == 0x06ED {
        meems += 1
        if startsA.contains(i) { ownBefore += 1 }
        if startsB.contains(i) {
            ownAfter += 1
        } else if i > 0 && units[i - 1] == 0x0650 && startsB.contains(i - 1) {
            withKasra += 1
        } else {
            if startsA.contains(i) || !meemsAsBefore { problems.append("meem at \(i) shares a glyph") }
        }
    }
    if !problems.isEmpty {
        failures += 1
        if failures <= 40 { print("MISMATCH", word, problems.joined(separator: "; ")) }
    }
}
print("\(words.count) words drawn, \(changedWords) with any pixel changed (worst \(worstPixel) grey levels)")
print("\(meems) small meems: \(ownBefore) a glyph of their own before, \(ownAfter) after, \(withKasra) shared with the kasra over them (قِۭ)")
print("\(failures) mismatches")
exit(failures == 0 ? 0 : 1)
