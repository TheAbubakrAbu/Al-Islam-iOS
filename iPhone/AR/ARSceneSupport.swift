// What the AR scenes are made with: colours, pictures drawn in code, and the few shapes SceneKit has no
// primitive for (a ribbon across the sky, a chevron on the floor, a soft glow).
//
// Nothing here is UIKit: pictures are drawn with Core Graphics and words with Core Text, so the scenes can
// be built and drawn on a Mac from the command line, which is how they were checked while being made
// (the simulator has no camera, and a build of the whole app takes minutes).
import Foundation
import SceneKit
import CoreText
import simd
#if canImport(UIKit)
import UIKit
typealias ARPlatformColor = UIColor
#elseif canImport(AppKit)
import AppKit
typealias ARPlatformColor = NSColor
#endif

/// A colour as four numbers, so a scene can be described without UIKit.
struct ARColor: Equatable {
    var red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1

    init(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) {
        self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }

    init(white: CGFloat, _ alpha: CGFloat = 1) { self.init(white, white, white, alpha) }

    var platform: ARPlatformColor { ARPlatformColor(red: red, green: green, blue: blue, alpha: alpha) }
    var cg: CGColor { CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha) }
    var vector: simd_float4 { simd_float4(Float(red), Float(green), Float(blue), Float(alpha)) }

    func opacity(_ a: CGFloat) -> ARColor { ARColor(red, green, blue, alpha * a) }

    func mixed(with other: ARColor, _ t: CGFloat) -> ARColor {
        let k = max(0, min(1, t))
        return ARColor(red + (other.red - red) * k, green + (other.green - green) * k,
                       blue + (other.blue - blue) * k, alpha + (other.alpha - alpha) * k)
    }

    static let white = ARColor(1, 1, 1)
    static let black = ARColor(0, 0, 0)
    /// The gold of the Kaaba's band and door, and of the Qiblah line.
    static let gold = ARColor(0.93, 0.74, 0.30)
    static let deepGold = ARColor(0.72, 0.52, 0.16)
}

enum ARDraw {
    /// Whether the things that move on their own should hold still (the Reduce Motion setting). Nothing
    /// that moves this way says anything the still scene does not.
    static var holdsStill: Bool {
        #if canImport(UIKit)
        return UIAccessibility.isReduceMotionEnabled
        #else
        return false
        #endif
    }

    // MARK: Pictures

    /// A picture drawn in code. The context's origin is the top left, y down, in points of `size`.
    static func image(_ size: CGSize, scale: CGFloat = 2, opaque: Bool = false, _ draw: (CGContext, CGSize) -> Void) -> CGImage? {
        let width = Int((size.width * scale).rounded()), height = Int((size.height * scale).rounded())
        guard width > 0, height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: opaque ? CGImageAlphaInfo.noneSkipLast.rawValue
                                                                        : CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        draw(context, size)
        return context.makeImage()
    }

    /// A soft round light: full at the middle, nothing at the rim. `core` is how much of the radius is solid.
    static func glow(_ color: ARColor, core: CGFloat = 0.18, pixels: CGFloat = 256) -> CGImage? {
        image(CGSize(width: pixels, height: pixels), scale: 1) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let colors = [color.cg, color.cg, color.opacity(0.35).cg, color.opacity(0).cg] as CFArray
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, core, min(0.98, core + 0.2), 1])
            else { return }
            context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                       endRadius: size.width / 2, options: [])
        }
    }

    /// Words as a picture, for the few that have to lie on the floor or a wall. Everything a person must be
    /// able to READ is drawn over the screen instead, by the stage, where it keeps its size.
    static func text(_ string: String, points: CGFloat, weight: CGFloat = 0.4, color: ARColor, padding: CGFloat = 4) -> (image: CGImage, size: CGSize)? {
        let base = CTFontCreateUIFontForLanguage(.system, points, nil) ?? CTFontCreateWithName("Helvetica" as CFString, points, nil)
        let traits: [CFString: Any] = [kCTFontWeightTrait: weight]
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(CTFontCopyFontDescriptor(base), [kCTFontTraitsAttribute: traits] as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, points, nil)
        let attributed = NSAttributedString(string: string, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color.cg,
        ])
        let line = CTLineCreateWithAttributedString(attributed)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let size = CGSize(width: ceil(width) + padding * 2, height: ceil(ascent + descent) + padding * 2)
        guard let picture = image(size, scale: 3, { context, size in
            // Core Text draws y up: turn the context back over for it.
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = CGPoint(x: padding, y: padding + descent)
            CTLineDraw(line, context)
        }) else { return nil }
        return (picture, size)
    }

    // MARK: Materials

    /// A surface that shows its own colour whatever the light: lines, glows, marks.
    static func flat(_ contents: Any, additive: Bool = false, doubleSided: Bool = true, depth: Bool = false) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = contents
        material.isDoubleSided = doubleSided
        material.blendMode = additive ? .add : .alpha
        material.writesToDepthBuffer = depth
        material.readsFromDepthBuffer = true
        return material
    }

    /// A surface the lights fall on: stone, cloth, metal.
    static func lit(_ contents: Any, roughness: CGFloat = 0.8, metalness: CGFloat = 0, emission: Any? = nil) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = contents
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        if let emission { material.emission.contents = emission }
        return material
    }

    // MARK: Shapes

    /// A band of even width along a line of points, each with its own colour. `side` says, for a point and the
    /// way the line runs there, which way the band's width lies: across the sky it is square to the line of
    /// sight, on the floor it is level.
    static func ribbon(_ points: [simd_float3], colors: [simd_float4], width: Float,
                       side: (_ point: simd_float3, _ along: simd_float3) -> simd_float3) -> SCNGeometry? {
        guard points.count >= 2, colors.count == points.count else { return nil }
        var vertices: [SCNVector3] = []
        var tints: [simd_float4] = []
        var indices: [Int32] = []
        vertices.reserveCapacity(points.count * 2)
        for i in points.indices {
            let before = points[max(0, i - 1)], after = points[min(points.count - 1, i + 1)]
            var along = after - before
            if simd_length(along) < 1e-6 { along = simd_float3(1, 0, 0) }
            let across = simd_normalize(side(points[i], simd_normalize(along))) * (width / 2)
            vertices.append(SCNVector3(points[i] - across))
            vertices.append(SCNVector3(points[i] + across))
            tints.append(colors[i])
            tints.append(colors[i])
            if i > 0 {
                let a = Int32(i * 2 - 2)
                indices.append(contentsOf: [a, a + 1, a + 2, a + 1, a + 3, a + 2])
            }
        }
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), colorSource(tints)],
                                   elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        geometry.materials = [flat(ARColor.white.platform)]
        return geometry
    }

    /// The width of a band across the sky: square to both the line of sight and the way the band runs.
    static func skySide(_ point: simd_float3, _ along: simd_float3) -> simd_float3 {
        let across = simd_cross(simd_normalize(point), along)
        return simd_length(across) < 1e-6 ? simd_float3(0, 1, 0) : across
    }

    /// The width of a band lying on the floor.
    static func floorSide(_ point: simd_float3, _ along: simd_float3) -> simd_float3 {
        let across = simd_cross(simd_float3(0, 1, 0), along)
        return simd_length(across) < 1e-6 ? simd_float3(1, 0, 0) : across
    }

    static func colorSource(_ colors: [simd_float4]) -> SCNGeometrySource {
        let data = colors.withUnsafeBufferPointer { Data(buffer: $0) }
        return SCNGeometrySource(data: data, semantic: .color, vectorCount: colors.count, usesFloatComponents: true,
                                 componentsPerVector: 4, bytesPerComponent: MemoryLayout<Float>.size,
                                 dataOffset: 0, dataStride: MemoryLayout<simd_float4>.stride)
    }

    /// A flat shape lying on the floor (y = 0), from its outline in x and z, as a fan about its first point.
    /// The outline must be convex or a chevron drawn tip first; that is all the scenes need.
    static func floorShape(_ outline: [simd_float2], color: ARColor) -> SCNGeometry {
        let vertices = outline.map { SCNVector3(simd_float3($0.x, 0, $0.y)) }
        var indices: [Int32] = []
        for i in 1 ..< max(1, outline.count - 1) {
            indices.append(contentsOf: [0, Int32(i), Int32(i + 1)])
        }
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices)],
                                   elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        geometry.materials = [flat(color.platform)]
        return geometry
    }

    /// A picture standing in the scene that always faces the eye.
    static func billboard(_ image: CGImage?, width: CGFloat, height: CGFloat, additive: Bool = false) -> SCNNode {
        let plane = SCNPlane(width: width, height: height)
        plane.materials = [flat(image as Any, additive: additive)]
        let node = SCNNode(geometry: plane)
        node.constraints = [SCNBillboardConstraint()]
        return node
    }

    /// A box whose six faces can each have their own surface, in SceneKit's order: front (+z), right (+x),
    /// back (-z), left (-x), top, bottom.
    static func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat, chamfer: CGFloat = 0, _ materials: [SCNMaterial]) -> SCNNode {
        let box = SCNBox(width: width, height: height, length: length, chamferRadius: chamfer)
        box.materials = materials
        return SCNNode(geometry: box)
    }
}

extension SCNNode {
    /// Adds a child and gives it back, so a scene reads top to bottom.
    @discardableResult
    func adding(_ child: SCNNode, at position: simd_float3 = simd_float3(0, 0, 0), named name: String? = nil) -> SCNNode {
        child.simdPosition = position
        if let name { child.name = name }
        addChildNode(child)
        return child
    }
}
