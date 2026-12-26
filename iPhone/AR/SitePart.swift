// A place on a model that has a name: where its label points, and from where it can be seen.
import Foundation
import simd

struct SitePart: Equatable, Identifiable {
    let id: String
    /// Where its label points, in the units of the node `make()` gives back.
    let position: simd_float3
    /// Which labels give way when two would overlap: lower stays.
    let rank: Int
    /// The way it faces, out from its building, so its label is put away on the far side. Nil for what
    /// stands in the open and is seen from all round (a dome, a minaret).
    var facing: simd_float3? = nil
    /// How far round from the way it faces it can still be seen, as the cosine of that angle.
    var facingLimit: Float = 0.05
}
