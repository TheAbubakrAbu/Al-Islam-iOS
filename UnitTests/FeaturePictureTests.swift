import SwiftUI
import XCTest
@testable import iPhone

/// The features' pictures (FeaturePictures.swift, 2026-12-30): everything that should wear one does, no list shows one
/// twice, and every one of them draws something.
@MainActor
final class FeaturePictureTests: XCTestCase {
    func testEveryFeatureTutorialCardAndQuestionHasItsPicture() {
        for tip in TipCatalog.spotlight + TipCatalog.beginner {
            XCTAssertNotNil(tip.art, "\(tip.id) has no picture")
        }
        for step in TutorialCatalog.all {
            XCTAssertNotNil(FeatureArt.byTutorial[step.id], "\(step.id) has no picture")
        }
        for area in HelpDoorArea.allCases {
            for door in HelpDoorCatalog.doors(for: area, settings: .shared) {
                XCTAssertNotNil(FeatureArt.door(door.id, tip: door.tipID), "\(door.id) has no picture")
            }
        }
    }

    /// An id with no owner is a tip that was renamed: its picture would be gone without a word.
    func testEveryPictureIsStillSomebodys() {
        let tips = Set(TipCatalog.all.map(\.id)), steps = Set(TutorialCatalog.all.map(\.id))
        XCTAssertEqual(FeatureArt.byTip.keys.filter { !tips.contains($0) }.sorted(), [])
        XCTAssertEqual(FeatureArt.byTutorial.keys.filter { !steps.contains($0) }.sorted(), [])
        let notes = Set(WhatsNewCatalog.releases.flatMap(\.items).map(\.id))
        XCTAssertEqual(FeatureArt.byNote.keys.filter { !notes.contains($0) }.sorted(), [])
    }

    func testNoListShowsAPictureTwice() {
        var lists: [(String, [FeatureArt])] = [
            ("Unique Features", TipCatalog.spotlight.compactMap(\.art)),
            ("Beginner Features", TipCatalog.beginner.compactMap(\.art)),
        ]
        for area in HelpDoorArea.allCases {
            lists.append(("Need a Hand? \(area)", HelpDoorCatalog.doors(for: area, settings: .shared).compactMap { FeatureArt.door($0.id, tip: $0.tipID) }))
        }
        for tab in TutorialTab.allCases {
            lists.append(("Tutorial \(tab)", TutorialCatalog.steps(for: tab).compactMap { FeatureArt.byTutorial[$0.id] }))
        }
        for release in WhatsNewCatalog.releases {
            lists.append(("What's New \(release.version)", release.items.compactMap { FeatureArt.byNote[$0.id] }))
        }
        for (name, arts) in lists {
            let twice = Dictionary(grouping: arts) { $0 }.filter { $0.value.count > 1 }.map(\.key.rawValue).sorted()
            XCTAssertEqual(twice, [], name)
        }
    }

    /// Light and dark, at a tile's size: more colors than the wash alone has.
    func testEveryPictureDrawsSomething() throws {
        for scheme in [ColorScheme.light, .dark] {
            for art in FeatureArt.allCases {
                let renderer = ImageRenderer(content: FeaturePicture(art: art, tint: .green).frame(width: 150).environment(\.colorScheme, scheme))
                renderer.scale = 1
                let image = try XCTUnwrap(renderer.cgImage, art.rawValue)
                XCTAssertEqual(image.height, 68, art.rawValue)
                XCTAssertGreaterThan(try colors(in: image), 6, "\(art.rawValue) is empty in \(scheme)")
            }
        }
    }

    func testThePicturesWriteTheQuransOwnText() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        for (surah, number, text) in [(1, 1, QuranSample.basmala), (1, 2, QuranSample.hamd), (112, 1, QuranSample.ikhlas), (112, 2, QuranSample.samad)] {
            let ayah = try XCTUnwrap(data.ayah(surah: surah, ayah: number))
            XCTAssertEqual(Array(text.unicodeScalars), Array(ayah.textHafs.unicodeScalars), "\(surah):\(number)")
        }
        XCTAssertTrue(try XCTUnwrap(data.ayah(surah: 1, ayah: 2)).textTransliteration.hasPrefix(QuranSample.hamdInLatin))
    }

    private func colors(in image: CGImage) throws -> Int {
        var bytes = [UInt32](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        // The middle, where no rounded corner blends.
        return Set((14..<54).flatMap { row in bytes[(row * image.width + 14)..<((row + 1) * image.width - 14)] }).count
    }
}

/// SwiftUI leaves a view as it was drawn when the next one is equal. By their words alone the bars of two of the
/// welcome's questions were, and Continue on one was now and then still the page before's (2026-12-30).
@MainActor
final class WelcomeBarTests: XCTestCase {
    func testBarsThatReadAlikeButActOnDifferentThingsDiffer() {
        func bar(_ actsOn: String) -> WelcomeActionBar {
            WelcomeActionBar(primaryTitle: "Continue", primaryAction: {}, secondaryTitle: "Skip", backAction: {}, actsOn: actsOn)
        }
        XCTAssertEqual(bar("2"), bar("2"))
        XCTAssertNotEqual(bar("2"), bar("3"))
    }

    /// And the splash is handed each page's bar under that page's number.
    func testAPageHandsUpABarOfItsOwn() throws {
        var handed: [Int: WelcomeActionBar] = [:]
        let bar = WelcomeActionBar(primaryTitle: "Continue", primaryAction: {})
        for slot in [2, 3] {
            let host = UIHostingController(rootView: WelcomePageBar(bar: bar).environment(\.welcomeBarSlot, slot)
                .onPreferenceChange(WelcomeBarPreference.self) { bars in MainActor.assumeIsolated { handed.merge(bars) { $1 } } })
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
            window.rootViewController = host
            window.isHidden = false
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            window.isHidden = true
        }
        XCTAssertNotEqual(try XCTUnwrap(handed[2]), try XCTUnwrap(handed[3]))
    }
}
