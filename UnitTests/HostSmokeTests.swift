import Combine
import SwiftUI
import XCTest
import UIKit
@testable import iPhone

/// A crash sweep that needs no UI automation: the app is this bundle's test host, so a test run IS a
/// launch of the real app, with the scheme's launch arguments (the Test action uses the Run
/// action's). The test keeps the main run loop turning while the app opens whatever screen those
/// arguments ask for, then keeps a picture of the app's own window in the result bundle. A crash
/// in that time takes the host down, and xcodebuild reports the test as crashed.
///
/// This is how the Mac ("My Mac (Designed for iPad)") is swept: XCUITest there needs macOS
/// Automation Mode, which asks for a password. Skipped unless `TEST_RUNNER_QA_SMOKE_SECONDS` is set
/// on the xcodebuild line, so an ordinary unit test run never waits.
final class HostSmokeTests: XCTestCase {
    @MainActor
    func testHostSurvivesItsLaunchScreen() throws {
        guard let raw = ProcessInfo.processInfo.environment["QA_SMOKE_SECONDS"], let seconds = Double(raw) else {
            throw XCTSkip("set TEST_RUNNER_QA_SMOKE_SECONDS to run the host smoke sweep")
        }
        let name = ProcessInfo.processInfo.environment["QA_SMOKE_NAME"] ?? "host"
        if ProcessInfo.processInfo.environment["QA_SMOKE_UNTIL_STRESS"] == "1" {
            // The host was launched with "-stressWalk": keep it alive until the walk (or a
            // "-stressRestore" pass) says it is done, the seconds being the ceiling. The trail file
            // comes along as an attachment, so a result bundle tells the story without the container.
            let deadline = Date().addingTimeInterval(seconds)
            while !StressWalker.finished, Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(1))
            }
            XCTAssertTrue(StressWalker.finished, "\(name): the stress walk did not finish within \(Int(seconds)) s")
            let trails = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("stress")
            for file in (try? FileManager.default.contentsOfDirectory(at: trails, includingPropertiesForKeys: nil)) ?? []
                where file.pathExtension == "log" {
                if let text = try? String(contentsOf: file, encoding: .utf8) {
                    let attachment = XCTAttachment(string: text)
                    attachment.name = file.lastPathComponent
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
        } else {
            RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        }

        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { !$0.isHidden && $0.bounds.width > 0 }
        let window = try XCTUnwrap(windows.first { $0.isKeyWindow } ?? windows.first, "\(name): no window on screen")
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let shot = XCTAttachment(image: image)
        shot.name = "\(name) \(Int(window.bounds.width))x\(Int(window.bounds.height))"
        shot.lifetime = .keepAlways
        add(shot)
    }
}

/// `LockedStores` (AppLifecycle.swift): a run started before the phone's first unlock ends before it
/// reads a store as empty. The two questions are handed in here; a real answer needs a phone that was
/// restarted and left locked.
final class LockedStoresTests: XCTestCase {
    func testOnlyBothAnswersTogetherEndTheRun() {
        let path = "/settings.plist"
        // The seal: the file refuses, and no sealed file can be made.
        XCTAssertTrue(LockedStores.areLocked(settingsPath: path, openError: { _ in EPERM }, canMakeSealedFile: { false }))
        // The file refuses for some other reason while the phone is open: the app carries on.
        XCTAssertFalse(LockedStores.areLocked(settingsPath: path, openError: { _ in EPERM }, canMakeSealedFile: { true }))
        // A new install has no settings file yet.
        XCTAssertFalse(LockedStores.areLocked(settingsPath: path, openError: { _ in ENOENT }, canMakeSealedFile: { false }))
        XCTAssertFalse(LockedStores.areLocked(settingsPath: path, openError: { _ in EACCES }, canMakeSealedFile: { false }))
        // The ordinary start: the file opens, and the second question is never asked.
        var asked = false
        XCTAssertFalse(LockedStores.areLocked(settingsPath: path, openError: { _ in nil }, canMakeSealedFile: { asked = true; return false }))
        XCTAssertFalse(asked)
        XCTAssertFalse(LockedStores.areLocked(settingsPath: nil, openError: { _ in EPERM }, canMakeSealedFile: { false }))
    }

    func testThisRunIsNotLocked() throws {
        // The host app is running, so its stores opened: the real questions must agree.
        XCTAssertTrue(LockedStores.canMakeSealedFile())
        XCTAssertFalse(LockedStores.areLocked(settingsPath: LockedStores.settingsPath))
        let missing = (NSTemporaryDirectory() as NSString).appendingPathComponent("no-such-file-\(UUID().uuidString)")
        XCTAssertEqual(LockedStores.openError(missing), ENOENT)
    }
}

/// A page opens on its skeleton and its rows are built behind it (`PageOpening`, Abu, 2026-12-30: "I don't want any lag").
@MainActor
final class PageOpeningTests: XCTestCase {
    private func until(_ what: String, _ done: () -> Bool) {
        let end = Date().addingTimeInterval(10)
        while !done(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertTrue(done(), what)
    }

    /// A name no page and no other test has.
    private let page = "test " + UUID().uuidString

    func testASlowPageBuildsBehindItsSkeletonAndThenShows() {
        for _ in 0..<2 { PagePace.took(page, 0.5) }
        let opening = PageOpening()
        opening.meet(page, shape: .list)
        var left: [PageOpening.Stage] = []
        let watch = opening.objectWillChange.sink { left.append(opening.stage) }
        defer { watch.cancel() }
        XCTAssertEqual(opening.stage, .skeleton)
        opening.begin()
        opening.begin()
        XCTAssertEqual(opening.stage, .skeleton, "the outline must be on the screen before anything is built")
        until("the page never came up") { opening.stage == .shown }
        XCTAssertEqual(left, [.skeleton, .building])
    }

    /// Four frames of gray in front of a page that needs three are a hiccup of their own.
    func testAQuickPageIsWholeFromItsFirstFrame() {
        PagePace.took(page, 0.05)
        let opening = PageOpening()
        opening.meet(page, shape: .resource)
        XCTAssertEqual(opening.stage, .shown)
        opening.begin()
        XCTAssertEqual(opening.stage, .shown)
    }

    /// Not timed yet: whole, unless the page names an outline of its own, or is a tab's root.
    func testAPageNobodyHasTimedGoesByItsOutline() {
        func stage(_ shape: SkeletonShape, heavy: Bool = false) -> PageOpening.Stage {
            let opening = PageOpening(heavy: heavy)
            opening.meet("\(page) \(shape) \(heavy)", shape: shape)
            return opening.stage
        }
        XCTAssertEqual(stage(.list), .shown)
        XCTAssertEqual(stage(.list, heavy: true), .skeleton)
        for shape in [SkeletonShape.resource, .article, .ayahs, .hadiths, MushafOutline.opening(surah: 1, ayah: nil)] { XCTAssertEqual(stage(shape), .skeleton, "\(shape)") }
    }

    func testOneBusyMomentDoesNotMakeAQuickPageSlowForLong() {
        PagePace.took(page, 0.05)
        XCTAssertTrue(PagePace.isQuick(page, untimed: false))
        PagePace.took(page, 0.5)
        XCTAssertFalse(PagePace.isQuick(page, untimed: true))
        PagePace.took(page, 0.05)
        XCTAssertTrue(PagePace.isQuick(page, untimed: false))
    }

    /// The page that opens on one of its rows: it has none until the list is built, and must not be seen before it is there.
    func testALandingWaitsForTheRowsAndComesBeforeThePageIsSeen() {
        let opening: PageOpening? = PageOpening()
        opening?.meet(page, shape: .resource)
        var landedIn: [PageOpening.Stage] = []
        opening.whenBuilt { landedIn.append(opening!.stage) }
        opening?.begin()
        XCTAssertEqual(landedIn, [])
        until("the page never came up") { opening?.stage == .shown }
        XCTAssertEqual(landedIn, [.building])
        opening.whenBuilt { landedIn.append(opening!.stage) }
        until("a page that is up must land too") { landedIn.count == 2 }
        XCTAssertEqual(landedIn, [.building, .shown])
    }

    /// No push and no sheet around it (a tab's root), and a page with no list to hold back.
    func testALandingWithNothingToWaitForStillHappens() {
        var landed = 0
        let none: PageOpening? = nil
        none.whenBuilt { landed += 1 }
        until("a page with no opening must land") { landed == 1 }
        let idle: PageOpening? = PageOpening()
        idle.whenBuilt { landed += 1 }
        until("a page that holds nothing back must land") { landed == 2 }
    }

    /// Another surah, another chapter, the list for the mushaf: the skeleton is up before the rows change.
    func testRowsThatTakeTheirTimeChangeBehindTheSkeleton() {
        let opening = PageOpening(shown: true)
        var changes: [SkeletonShape?] = []
        opening.cover(.ayahs, as: page) { changes.append(opening.covered) }
        XCTAssertEqual(opening.covered, .ayahs)
        XCTAssertEqual(changes, [], "the change must wait until the skeleton is on the screen")
        opening.cover(.hadiths, as: page) { changes.append(nil) }
        XCTAssertEqual(changes, [nil], "a second change under the same skeleton is made at once")
        until("the skeleton never lifted") { opening.covered == nil }
        XCTAssertEqual(changes, [nil, .ayahs])
        XCTAssertEqual(opening.stage, .shown)
    }

    func testQuickRowsJustChange() {
        PagePace.took("to " + page, 0.05)
        let opening = PageOpening(shown: true)
        var changed = false
        opening.cover(.ayahs, as: page) { changed = true }
        XCTAssertTrue(changed)
        XCTAssertNil(opening.covered)
    }

    /// What a page loads as it appears comes while its outline is up, when nothing has read it yet: the city's
    /// sheet said "No prayer times available" for the reader's own city.
    func testWhatAPageLoadsBehindItsOutlineIsDrawn() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for kind in LatePage.Kind.allCases {
            for _ in 0..<2 { PagePace.took("late:\(kind.rawValue)", 0.5) }
            let drawn = LatePage.Drawn()
            let window = UIWindow(windowScene: scene)
            window.rootViewController = UIHostingController(rootView: LazyDestination { LatePage(kind: kind, drawn: drawn) })
            window.isHidden = false
            defer { window.isHidden = true }
            until("\(kind): the rows never came") { !drawn.words.isEmpty }
            until("\(kind): the page stands there with what it had before") { drawn.words.last == "loaded" }
        }
    }

    /// Words that are being read may be there at once, so their outline waits a moment; a page's never does.
    func testOnlyTheOutlineOfWordsBeingReadWaits() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        for late in [true, false] {
            let canvas = SkeletonCanvas(late: late)
            window.addSubview(canvas)
            XCTAssertEqual(canvas.layer.animation(forKey: "come") != nil, late)
        }
    }

    /// A mushaf page's lines are the page's own: a disc for every ayah on it and a frame for every surah that
    /// begins there, all inside the page, on a phone's band and in half an iPad's book.
    func testAMushafPagesLinesAreItsOwn() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        let pages = MushafPagination.pages(quran: data.quran, qiraah: nil)
        XCTAssertEqual(pages.count, 604)
        for size in [CGSize(width: 402, height: 538), CGSize(width: 320, height: 380), CGSize(width: 600, height: 800)] {
            for page in pages {
                guard case .drawn(let drawing) = MushafOutline.page(page) else { return XCTFail("no drawing") }
                let drawn = drawing.draw(size), all = drawn.bars.boundingBox.union(drawn.tints.boundingBox), what = "page \(page.page) at \(size.width)"
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(all), "\(what) runs out of its room: \(all)")
                XCTAssertGreaterThan(all.width, size.width * 0.9, "\(what) is narrow")
                if page.page > 2 { XCTAssertGreaterThan(all.height, size.height * 0.85, "\(what) is short") }
            }
        }
    }

    /// Every outline fills its page and stays inside it, on a small phone, a large one and an iPad, both ways round.
    func testEveryOutlineFitsItsPage() throws {
        for size in [CGSize(width: 320, height: 568), CGSize(width: 440, height: 956), CGSize(width: 1032, height: 1376)] {
            for shape in [SkeletonShape.list, .resource, .article, .ayahs, .hadiths, .rows, .ayahRows] {
                for mirrored in [false, true] {
                    let canvas = SkeletonCanvas(frame: CGRect(origin: .zero, size: size))
                    canvas.wear(.init(shape: shape, card: .gray, tint: .green, still: true, mirrored: mirrored))
                    canvas.layoutIfNeeded()
                    // The cards, and the bars and marks in the layer the light passes over.
                    func paths(_ layer: CALayer) -> [CGRect] {
                        (layer.sublayers ?? []).flatMap { [($0 as? CAShapeLayer)?.path?.boundingBox].compactMap { $0 } + paths($0) }
                    }
                    let drawn = paths(canvas.layer).filter { !$0.isNull && !$0.isEmpty }.reduce(CGRect.null) { $0.union($1) }
                    XCTAssertFalse(drawn.isNull, "\(shape) draws nothing")
                    let what = "\(shape) at \(size.width), mirrored \(mirrored)"
                    XCTAssertGreaterThanOrEqual(drawn.minX, 0, what)
                    XCTAssertLessThanOrEqual(drawn.maxX, size.width + 0.01, what)
                    XCTAssertGreaterThan(drawn.maxY, size.height * 0.85, "\(what) leaves the foot of the page empty")
                }
            }
        }
    }
}

/// A page whose list alone reads what it loads as it appears, in the ways the app's pages are made.
private struct LatePage: View {
    enum Kind: UInt, CaseIterable { case readerInsideTheGate = 1, gateInsideTheReader, row, childsClosure }
    final class Drawn { var words: [String] = [] }

    let kind: Kind
    let drawn: Drawn
    @State private var word = "nothing"

    var body: some View {
        page.onAppear { word = "loaded" }
    }

    @ViewBuilder
    private var page: some View {
        switch kind {
        case .readerInsideTheGate:
            iPhone.ScrollViewReader { _ in List { line } }.applyConditionalListStyle(file: "late", line: kind.rawValue)
        case .gateInsideTheReader:
            iPhone.ScrollViewReader { _ in
                List { ForEach(0..<2, id: \.self) { _ in line } }.applyConditionalListStyle(file: "late", line: kind.rawValue)
            }
        case .row:
            List { ForEach(0..<2, id: \.self) { _ in line } }.applyConditionalListStyle(file: "late", line: kind.rawValue)
        case .childsClosure:
            List { Child { line } }.applyConditionalListStyle(file: "late", line: kind.rawValue)
        }
    }

    private var line: some View {
        drawn.words.append(word)
        return Text(marked: word)
    }

    private struct Child<Content: View>: View {
        @ViewBuilder let content: () -> Content
        var body: some View { content() }
    }
}
