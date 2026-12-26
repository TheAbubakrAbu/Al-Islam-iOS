// shape_words <font.ttf> <words.txt>
//
// How CoreText, the engine the app draws with, sets each word (one per line) in a face. For every word, one line:
// the word, a tab, then each glyph from left to right as name[place in the word]@x,y, in hundredths of a point at
// 48 points. A glyph of another font (the face has none for that letter) is written as !name.
// Used by Scripts/patch_crowded_marks.py.
import CoreGraphics
import CoreText
import Foundation

let args = CommandLine.arguments
let data = try! Data(contentsOf: URL(fileURLWithPath: args[1]))
let font = CTFontCreateWithGraphicsFont(CGFont(CGDataProvider(data: data as CFData)!)!, 48, nil, nil)
let face = CTFontCopyPostScriptName(font) as String

for word in try! String(contentsOfFile: args[2], encoding: .utf8).split(separator: "\n").map(String.init) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [kCTFontAttributeName as NSAttributedString.Key: font]))
    var glyphs: [String] = []
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let all = CFRange(location: 0, length: CTRunGetGlyphCount(run))
        var ids = [CGGlyph](repeating: 0, count: all.length), places = [CFIndex](repeating: 0, count: all.length)
        var points = [CGPoint](repeating: .zero, count: all.length)
        CTRunGetGlyphs(run, all, &ids)
        CTRunGetStringIndices(run, all, &places)
        CTRunGetPositions(run, all, &points)
        let own = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        let other = CTFontCopyPostScriptName(own) as String == face ? "" : "!"
        for i in 0..<all.length {
            let name = CTFontCopyNameForGlyph(own, ids[i]) as String? ?? "gid\(ids[i])"
            glyphs.append("\(other)\(name)[\(places[i])]@\(Int((points[i].x * 100).rounded())),\(Int((points[i].y * 100).rounded()))")
        }
    }
    print("\(word)\t\(glyphs.joined(separator: " "))")
}
