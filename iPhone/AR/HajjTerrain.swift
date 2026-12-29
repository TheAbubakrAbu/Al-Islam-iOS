// The ground from Makkah to Arafah, for the Hajj's map in 3D (HajjModel.swift): heights in metres above the sea
// on a grid of 234 by 157 points, 90 metres apart, over 21 by 14 kilometres.
//
// From NASA's Shuttle Radar Topography Mission, one reading every 30 metres or so, taken in February 2000 and
// free for anyone to use; read here through the open Terrain Tiles (tile N21E039 and N21E040), smoothed over
// about 60 metres and kept to the nearest half metre. The credits page names it. Made by a script, never by hand.
//
// Kept in the code, packed, rather than as a file beside it: 37 kilobytes, and a model that loads nothing.
import Foundation

enum HajjTerrain {
    /// Points from west to east, and from north to south.
    static let columns = 234, rows = 157
    /// The map's own units (HajjModel.metresPerUnit): how far apart the points are, and how wide the whole is.
    static let width: Float = 42, depth: Float = 28
    /// Where the middle of the map is on the Earth.
    static let latitude = 21.385, longitude = 39.905

    /// The heights, in metres, a row at a time from the north-western corner. Empty if they cannot be unpacked,
    /// which a unit test would catch.
    static let heights: [Float] = {
        guard let packed = Data(base64Encoded: packed),
              let raw = try? (packed as NSData).decompressed(using: .zlib) as Data,
              raw.count == columns * rows * 2 else { return [] }
        let count = columns * rows
        var out = [Float](repeating: 0, count: count)
        // Low bytes first, then high bytes; each point is written as its step from the one to its west, and the
        // first of a row as its step from the first of the row above.
        raw.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var first = 0
            for row in 0 ..< rows {
                var value = first
                for column in 0 ..< columns {
                    let i = row * columns + column
                    let step = Int(Int16(bitPattern: UInt16(bytes[i]) | UInt16(bytes[count + i]) << 8))
                    value += step
                    if column == 0 { first = value }
                    out[i] = Float(value) / 2
                }
            }
        }
        return out
    }()

    private static let packed = """
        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\
        aLD1Jp+aqC1nef3/638=
        """
}
