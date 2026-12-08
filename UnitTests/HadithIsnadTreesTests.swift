import XCTest
@testable import iPhone

/// The trees of narrators (HadithIsnadTrees.swift): the shipped pack reads back exactly what
/// Scripts/build_isnad_trees.py built (its generated `HadithIsnadTreeSamples`), every tree is well
/// formed, its narrators have profiles, its narrations are on the shelf and name those narrators, and
/// the page's layout keeps a narration's own road straight.
final class HadithIsnadTreesTests: XCTestCase {
    private func book(_ slug: String) throws -> HadithBookData {
        let url = try XCTUnwrap(HadithPack.bundledURL(slug), slug)
        return HadithBookData(pack: try XCTUnwrap(HadithPack(slug: slug, url: url), slug))
    }

    private func pack() throws -> HadithIsnadTreesPack {
        let url = try XCTUnwrap(HadithIsnadTreesPack.bundledURL(), "HadithIsnadTrees.qpk is not bundled")
        return try XCTUnwrap(HadithIsnadTreesPack(url: url), "HadithIsnadTrees.qpk does not open")
    }

    /// The script's outline of a tree, rebuilt from the app's decoding: one line per node in preorder.
    private func outline(_ tree: HadithIsnadTree) -> [String] {
        var lines: [String] = []
        var names: [Int: String] = [:]
        func walk(_ index: Int, depth: Int) {
            let node = tree.nodes[index]
            switch node.kind {
            case .root:
                lines.append("\(depth):root")
            case .compiler:
                let refs = node.refs.map { "\($0.idInBook)\($0.raised ? "^" : "")" }.joined(separator: ",")
                lines.append("\(depth):\(node.slug):\(refs)")
            case .narrator:
                let ids = node.narratorIDs.isEmpty ? "0" : node.narratorIDs.map(String.init).joined(separator: "+")
                let text: String
                if let id = node.narratorID {
                    if names[id] == nil { names[id] = HadithNarratorStore.shared.profile(id: id)?.name ?? "" }
                    text = names[id] ?? ""
                } else {
                    text = node.text
                }
                lines.append("\(depth):\(ids)\(node.raised ? "^" : ""):\(text)")
            }
            for child in node.children { walk(child, depth: depth + 1) }
        }
        walk(0, depth: 0)
        return lines
    }

    func testThePackOpensAsTheScriptWroteIt() throws {
        let pack = try pack()
        XCTAssertEqual(pack.slugs, HadithIsnadTreeSamples.books)
        XCTAssertEqual(pack.rowCount, HadithIsnadTreeSamples.rowCount)
        XCTAssertEqual(pack.treeCount, HadithIsnadTreeSamples.treeCount)
        XCTAssertEqual(pack.shardSize, HadithIsnadTreeSamples.shard)
        XCTAssertEqual(pack.rankedCount, HadithIsnadTreeSamples.rankedCount)
        XCTAssertGreaterThan(pack.rowCount, 20_000)
        XCTAssertGreaterThan(pack.treeCount, 10_000)
        XCTAssertNil(pack.tree(id: 0))
        XCTAssertNil(pack.tree(id: pack.treeCount + 1))
        XCTAssertNil(pack.summary(slug: "bukhari", idInBook: 0))
        XCTAssertNil(pack.summary(slug: "nowhere", idInBook: 1))
        // A row with one chain in its family has no tree: Ibn Majah's first row, which the script found none for.
        XCTAssertNil(pack.summary(slug: "ibnmajah", idInBook: 1))
    }

    /// Every sample row's summary and tree are what the script built, node for node.
    func testTheSampleTreesReadBack() throws {
        let pack = try pack()
        for sample in HadithIsnadTreeSamples.all {
            let summary = try XCTUnwrap(pack.summary(slug: sample.slug, idInBook: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(summary.tree, sample.tree)
            XCTAssertEqual(summary.narrations, sample.narrations)
            XCTAssertEqual(summary.books, sample.books)
            XCTAssertEqual(summary.chains, sample.chains, "\(sample.slug) \(sample.idInBook)")
            // A chain is counted once however many narrations repeat it, over a family no wider
            // than the tree's: never more chains than narrations.
            XCTAssertLessThanOrEqual(summary.chains, summary.narrations)
            let tree = try XCTUnwrap(pack.tree(id: sample.tree), "tree \(sample.tree)")
            XCTAssertEqual(outline(tree), sample.outline, "\(sample.slug) \(sample.idInBook)")
            // The counts agree with the tree: as many books as compilers' books, and every narration
            // counted is reached by some road.
            let slugs = Set(tree.nodes.filter { $0.kind == .compiler }.map(\.slug))
            XCTAssertEqual(slugs.count, sample.books)
            XCTAssertEqual(tree.refs.count, sample.narrations)
            // A chain its compiler gives without his own link, or with another man at its foot, hangs
            // from no compiler, so a tree leaves it out (Scripts/build_isnad_trees.py, 2026-12-01).
            let own = HadithChainStore.shared.pack?.code(slug: sample.slug, idInBook: sample.idInBook).flatMap(HadithChainDecoder.parse)
            XCTAssertTrue(tree.refs.contains { $0.slug == sample.slug && $0.idInBook == sample.idInBook } || own == nil
                          || own?.suspended == true || own?.foot != nil,
                          "\(sample.slug) \(sample.idInBook) is not in its own tree")
        }
    }

    /// Every tree of al-Bukhari's first fifty rows is well formed: the root first, every child index
    /// ahead of its parent, a compiler at every leaf and only there, every narrator a profile, every
    /// narration on the shelf with a chain that names the narrators of its road.
    func testTheTreesOfAlBukhariAreWellFormed() throws {
        let pack = try pack()
        let chains = try XCTUnwrap(HadithChainStore.shared.pack)
        var books: [String: HadithBookData] = [:]
        var checked = 0
        for row in pack.rows(slug: "bukhari").prefix(50) {
            let tree = try XCTUnwrap(pack.tree(id: row.summary.tree), "bukhari \(row.idInBook)")
            XCTAssertEqual(tree.nodes.first?.kind, .root)
            var parents = [Int?](repeating: nil, count: tree.nodes.count)
            for (index, node) in tree.nodes.enumerated() {
                for child in node.children {
                    XCTAssertGreaterThan(child, index)
                    XCTAssertLessThan(child, tree.nodes.count)
                    parents[child] = index
                }
                switch node.kind {
                case .root:
                    XCTAssertEqual(index, 0)
                    XCTAssertFalse(node.children.isEmpty)
                case .narrator:
                    XCTAssertFalse(node.children.isEmpty, "a narrator with no road beneath")
                    XCTAssertTrue(node.narratorIDs.isEmpty ? !node.text.isEmpty : node.text.isEmpty)
                    for id in node.narratorIDs {
                        XCTAssertNotNil(HadithNarratorStore.shared.profile(id: id), "narrator \(id) has no profile")
                    }
                case .compiler:
                    XCTAssertTrue(node.children.isEmpty)
                    XCTAssertFalse(node.refs.isEmpty)
                    XCTAssertTrue(pack.slugs.contains(node.slug))
                    // The road above the compiler: every numbered narrator on it is named by each narration's chain.
                    var road: [Int] = []
                    var at = parents[index]
                    while let here = at {
                        road += tree.nodes[here].narratorIDs
                        at = parents[here]
                    }
                    for ref in node.refs {
                        let data = try books[node.slug] ?? book(node.slug)
                        books[node.slug] = data
                        XCTAssertNotNil(data.hadith(numbered: ref.idInBook), "\(node.slug) \(ref.idInBook) is not on the shelf")
                        let code = try XCTUnwrap(chains.code(slug: node.slug, idInBook: ref.idInBook), "\(node.slug) \(ref.idInBook) has no chain")
                        XCTAssertEqual(code.contains("!"), ref.raised, "\(node.slug) \(ref.idInBook)")
                        let named = Set(HadithChainDecoder.parse(code)?.shared.flatMap { $0 }.compactMap(\.narrator) ?? [])
                            .union(HadithChainDecoder.parse(code)?.branches.flatMap { $0.layers.flatMap { $0 } }.compactMap(\.narrator) ?? [])
                        // The road names the narrators as this narration writes them, or the fuller
                        // names they were joined to: at least one id of every node must be the narration's own.
                        var atNode = parents[index]
                        while let here = atNode {
                            let ids = tree.nodes[here].narratorIDs
                            XCTAssertTrue(ids.isEmpty || !named.isDisjoint(with: ids), "\(node.slug) \(ref.idInBook): \(ids) not in its chain")
                            atNode = parents[here]
                        }
                    }
                    _ = road
                }
            }
            checked += 1
        }
        XCTAssertEqual(checked, 50)
    }

    /// The page's layout: the narration's own road is one straight column down the middle, the root
    /// over it (Abu, 2026-12-01: "have the prophet ﷺ be in the middle rather than on the right"), the
    /// other roads to either side, the counts in the rail beside the own road, and no two nodes share a
    /// place.
    func testTheLayoutKeepsTheOwnRoadStraight() throws {
        let pack = try pack()
        let sample = try XCTUnwrap(HadithIsnadTreeSamples.all.first)
        let tree = try XCTUnwrap(pack.tree(id: sample.tree))
        let layout = HadithIsnadTreeLayout(tree: tree, source: (sample.slug, sample.idInBook))
        XCTAssertEqual(layout.roads, tree.roads)
        XCTAssertEqual(layout.placed.count, tree.nodes.count)
        let own = layout.placed.filter(\.highlighted)
        XCTAssertGreaterThan(own.count, 2)
        let middle = layout.width / 2
        XCTAssertEqual(layout.spineX, middle, accuracy: 0.01)
        // The count rail stands beside the own road, clear of its chips and of the roads to its right.
        XCTAssertGreaterThan(layout.railX - 13, middle + HadithIsnadTreeLayout.chipWidth / 2, "the counts overlap the own road")
        let right = layout.placed.filter { $0.center.x > middle + 1 }.map { $0.center.x - HadithIsnadTreeLayout.chipWidth / 2 }
        if let nearest = right.min() { XCTAssertLessThan(layout.railX + 13, nearest, "the counts overlap a road beside it") }
        XCTAssertFalse(layout.levels.isEmpty)
        XCTAssertTrue(layout.levels.allSatisfy { $0.count >= 1 && $0.depth >= 1 })
        // The hadith of intentions: Umar alone at the top.
        XCTAssertEqual(layout.levels.first?.count, 1)
        for placed in own {
            XCTAssertEqual(placed.center.x, middle, accuracy: 0.01, "the own road bends")
        }
        XCTAssertEqual(layout.placed[0].center.x, middle, accuracy: 0.01, "the root is not over the own road")
        // Roads on both sides of it.
        XCTAssertTrue(layout.placed.contains { $0.center.x < middle - 1 })
        let places = layout.placed.map { "\(Int($0.center.x))|\(Int($0.center.y))" }
        XCTAssertEqual(Set(places).count, places.count, "two nodes share a place")
        for placed in layout.placed {
            XCTAssertLessThanOrEqual(placed.center.x + HadithIsnadTreeLayout.chipWidth / 2, layout.width - HadithIsnadTreeLayout.inset + 0.01)
            XCTAssertGreaterThanOrEqual(placed.center.x - HadithIsnadTreeLayout.chipWidth / 2, HadithIsnadTreeLayout.inset - 0.01)
            XCTAssertLessThanOrEqual(placed.center.y + layout.chipHeight / 2, layout.height)
        }
        // Pruned to nothing but the own narration's family, the tree keeps at least its own road.
        let kept = try XCTUnwrap(tree.pruned { slug, id in slug == sample.slug && id == sample.idInBook })
        XCTAssertEqual(kept.roads, 1)
        XCTAssertNil(tree.pruned { _, _ in false })
        // With the English under each name the chips are taller and the generations keep their gap.
        let english = HadithIsnadTreeLayout(tree: tree, source: (sample.slug, sample.idInBook), english: true)
        XCTAssertGreaterThan(english.chipHeight, layout.chipHeight)
        XCTAssertEqual(english.rowPitch - english.chipHeight, layout.rowPitch - layout.chipHeight)
        XCTAssertEqual(english.roads, layout.roads)
    }

    /// The hadiths with the most chains (Abu, 2026-11-23): the shelf's list and each book's are the
    /// script's, most chains first, a row once, every row with a tree and three chains at least; a
    /// row whose text only points at another narration ("مثله") counts none and is on no list.
    func testTheListsOfTheMostChainsAreTheScripts() throws {
        let pack = try pack()
        let shelf = pack.mostChains(slug: nil)
        XCTAssertEqual(shelf.count, HadithIsnadTreeSamples.rankedCount)
        XCTAssertGreaterThan(shelf.count, 1_000)
        for (found, sample) in zip(shelf, HadithIsnadTreeSamples.mostChains) {
            XCTAssertEqual(found.slug, sample.slug)
            XCTAssertEqual(found.idInBook, sample.idInBook)
            XCTAssertEqual(pack.summary(slug: found.slug, idInBook: found.idInBook)?.chains, sample.chains)
        }
        XCTAssertEqual(Set(shelf.map { "\($0.slug):\($0.idInBook)" }).count, shelf.count, "a row is listed twice")
        var previous: HadithIsnadTreesPack.Summary?
        for row in shelf {
            let summary = try XCTUnwrap(pack.summary(slug: row.slug, idInBook: row.idInBook), "\(row.slug) \(row.idInBook) has no tree")
            XCTAssertGreaterThanOrEqual(summary.chains, 3)
            XCTAssertLessThanOrEqual(summary.chains, summary.narrations)
            if let previous {
                XCTAssertNotEqual(HadithIsnadTreesPack.Summary.mostChainsFirst(summary, previous), true,
                                  "\(row.slug) \(row.idInBook) stands under a row with fewer chains")
            }
            previous = summary
        }
        // Read with `reach`: since 2026-12-06 a row that only points ("عن النبي ﷺ مثله") is no longer
        // matched to the other rows that only point, so it has a chain and counts none, and has no tree.
        for pointing in HadithIsnadTreeSamples.pointing {
            XCTAssertEqual(pack.reach(slug: pointing.slug, idInBook: pointing.idInBook)?.chains, 0,
                           "\(pointing.slug) \(pointing.idInBook) only points at another narration")
            XCTAssertFalse(shelf.contains { $0.slug == pointing.slug && $0.idInBook == pointing.idInBook })
        }
        for slug in pack.slugs {
            let own = pack.mostChains(slug: slug)
            XCTAssertEqual(own.count, HadithIsnadTreeSamples.rankedInBook[slug], slug)
            XCTAssertTrue(own.allSatisfy { $0.slug == slug })
            XCTAssertEqual(Set(own.map(\.idInBook)).count, own.count, "\(slug) lists a row twice")
            var last: HadithIsnadTreesPack.Summary?
            for row in own {
                let summary = try XCTUnwrap(pack.summary(slug: slug, idInBook: row.idInBook))
                XCTAssertGreaterThanOrEqual(summary.chains, 3)
                if let last { XCTAssertNotEqual(HadithIsnadTreesPack.Summary.mostChainsFirst(summary, last), true, slug) }
                last = summary
            }
        }
        XCTAssertTrue(pack.mostChains(slug: "nowhere").isEmpty)
    }

    /// A list put in the order of the most chains stands as the pack's own list does: the page of
    /// them and the Most Chains order of any other list are one order (`Summary.mostChainsFirst`,
    /// then the shelf's order).
    @MainActor
    func testAListSortedByTheMostChainsStandsAsThePacksList() throws {
        let shelf = HadithIsnadTreeStore.shared.mostChains()
        XCTAssertFalse(shelf.isEmpty)
        // Handed over in the shelf's order, so the model's own sort does the work.
        let requests = shelf.map { HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook) }
        let scrambled = HadithListModel(requests: requests.reversed(), sort: .chains, grouping: HadithListModel.Grouping.none)
        XCTAssertEqual(scrambled.entries.count, shelf.count, "a listed narration is not on the shelf")
        XCTAssertEqual(scrambled.sections.count, 1)
        XCTAssertEqual(scrambled.sections.first?.rows.map(\.id), shelf.map { "\($0.slug)-\($0.idInBook)" })
        XCTAssertTrue(scrambled.sorts.contains(.chains))
        // Any other list offers the order too, and a row with no tree stands last in it.
        let mixed = HadithListModel(requests: [.init(slug: "ibnmajah", idInBook: 1), .init(slug: shelf[0].slug, idInBook: shelf[0].idInBook)])
        XCTAssertNil(mixed.entries.first { $0.book.slug == "ibnmajah" }?.tree)
        mixed.sort = .chains
        mixed.grouping = .none
        XCTAssertEqual(mixed.sections.first?.rows.last?.book.slug, "ibnmajah")
    }

    /// What the narrowest point's card draws (2026-11-30): the heads and feet of the counted chains, the
    /// narrations counted, the own chain's length, and who stands at the narrowest point, as the script
    /// wrote them. The hadith of intentions stands on Umar alone; a level every chain passes is never
    /// below the narrowest point.
    func testTheNarrowestPointsEndsAreTheScripts() throws {
        let pack = try pack()
        for sample in HadithIsnadTreeSamples.ends {
            let reach = try XCTUnwrap(pack.reach(slug: sample.slug, idInBook: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.top, sample.top, "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.bottom, sample.bottom, "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.counted, sample.counted, "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.length * 4 + (reach.whole ? 2 : 0) + (reach.raised ? 1 : 0), sample.length,
                           "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.narrowestIDs, sample.cut, "\(sample.slug) \(sample.idInBook)")
            if reach.top > 0 {
                XCTAssertGreaterThanOrEqual(reach.top, reach.narrowest)
                XCTAssertGreaterThanOrEqual(reach.bottom, reach.narrowest)
            }
        }
        let intentions = try XCTUnwrap(pack.reach(slug: "bukhari", idInBook: 1))
        XCTAssertEqual(intentions.narrowestIDs.count, 1)
        XCTAssertTrue(intentions.raised)
        XCTAssertGreaterThan(intentions.length, 3)
    }

    /// The Shortest Chains page lists whole roads only, each under its length (2026-12-06): al-Bukhari's
    /// thulaathiyyaat through al-Makki, Yazid and Salamah, Ibn Majah's through Jubarah, Kathir and Anas,
    /// and at-Tirmidhi's one stand at three. Musnad Ahmad 24578 and 20337, whose second roads start
    /// mid-chain ("قال وأخبرني عروة", "وعن محمد بن سيرين"), Muslim 5109, which leaves out al-Layth, and
    /// Abu Dawud 3094, which has Yahya hear Aisha, do not. Al-Bukhari 2788 (two chains read as one,
    /// once eleven) has five; an-Nasa'i 3614 (al-Ahnaf hears Uthman ask Ali, Talha, az-Zubayr and Sa'd,
    /// once eleven) seven.
    func testTheShortestChainsAreWholeRoads() throws {
        let pack = try pack()
        func reach(_ slug: String, _ id: Int) throws -> HadithIsnadTreesPack.Summary {
            try XCTUnwrap(pack.reach(slug: slug, idInBook: id), "\(slug) \(id)")
        }
        for (slug, id) in [("bukhari", 2203), ("bukhari", 1855), ("ibnmajah", 2996), ("tirmidhi", 2328)] {
            let found = try reach(slug, id)
            XCTAssertTrue(HadithClass.isWholeChain(found), "\(slug) \(id)")
            XCTAssertEqual(found.length, 3, "\(slug) \(id)")
        }
        for (slug, id) in [("ahmed", 24578), ("ahmed", 20337), ("muslim", 5109), ("abudawud", 3094)] {
            let found = try reach(slug, id)
            XCTAssertFalse(HadithClass.isWholeChain(found) && found.length <= 3, "\(slug) \(id): \(found.length)")
        }
        for (slug, id, length) in [("bukhari", 2788, 5), ("nasai", 3614, 7)] {
            let found = try reach(slug, id)
            XCTAssertTrue(HadithClass.isWholeChain(found), "\(slug) \(id)")
            XCTAssertEqual(found.length, length, "\(slug) \(id)")
        }
    }

    /// Every row with a chain is counted, with or without a tree, and its narrowest point is the
    /// script's (Abu, 2026-11-28: "for every Hadith mention how many chains and book it's in ... whether
    /// ahad or Aziz or mutawaatir"): the hadith of intentions ghareeb through Umar, Alqamah, at-Taymi and
    /// Yahya; "whoever lies upon me" mutawaatir.
    func testTheNarrowestPointIsTheScripts() throws {
        let pack = try pack()
        XCTAssertEqual(pack.rowCount, HadithIsnadTreeSamples.rowCount)
        XCTAssertGreaterThan(pack.rowCount, HadithIsnadTreeSamples.treeRowCount)
        XCTAssertEqual(pack.slugs.reduce(0) { $0 + pack.rows(slug: $1).count }, HadithIsnadTreeSamples.treeRowCount,
                       "a row without a tree is listed as one with")
        for sample in HadithIsnadTreeSamples.narrowest {
            let reach = try XCTUnwrap(pack.reach(slug: sample.slug, idInBook: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(reach.hasTree, sample.hasTree, "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(pack.summary(slug: sample.slug, idInBook: sample.idInBook) != nil, sample.hasTree)
            XCTAssertEqual(reach.chains, sample.chains)
            XCTAssertEqual(reach.narrowest, sample.narrowest, "\(sample.slug) \(sample.idInBook)")
            XCTAssertLessThanOrEqual(reach.narrowest, reach.chains)
        }
        for sample in HadithIsnadTreeSamples.all {
            XCTAssertEqual(pack.reach(slug: sample.slug, idInBook: sample.idInBook)?.narrowest, sample.narrowest,
                           "\(sample.slug) \(sample.idInBook)")
        }
        XCTAssertEqual(pack.reach(slug: "bukhari", idInBook: 1)?.narrowness, .ghareeb)
        XCTAssertEqual(pack.reach(slug: "muslim", idInBook: 7371)?.narrowness, .mutawaatir)
        XCTAssertNil(pack.reach(slug: "bukhari", idInBook: 0))
        // The names by the count, as the Sciences of Hadith card draws them.
        XCTAssertNil(HadithNarrowness(0))
        XCTAssertEqual(HadithNarrowness(1), .ghareeb)
        XCTAssertEqual(HadithNarrowness(2), .azeez)
        XCTAssertEqual(HadithNarrowness(3), .mashhoor)
        XCTAssertEqual(HadithNarrowness(9), .mashhoor)
        XCTAssertEqual(HadithNarrowness(10), .mutawaatir)
        XCTAssertFalse(HadithNarrowness.mutawaatir.isAaHaad)
        // Pointing rows count nothing and are named nothing.
        for pointing in HadithIsnadTreeSamples.pointing {
            XCTAssertNil(pack.reach(slug: pointing.slug, idInBook: pointing.idInBook)?.narrowness)
        }
    }

    /// The orders read from the counts, and the filter by the name (Abu, 2026-11-28: "allow me to filter
    /// and sort: most books, most chains, most Hadith").
    @MainActor
    func testAListSortsByTheMostHadithsAndBooksAndFiltersByTheName() throws {
        let shelf = Array(HadithIsnadTreeStore.shared.mostChains().prefix(300))
        XCTAssertFalse(shelf.isEmpty)
        let model = HadithListModel(requests: shelf.map { HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook) },
                                    sort: .hadiths, grouping: HadithListModel.Grouping.none)
        let hadiths = (model.sections.first?.rows ?? []).map { $0.reach?.narrations ?? 0 }
        XCTAssertEqual(hadiths.count, model.entries.count)
        XCTAssertEqual(hadiths, hadiths.sorted(by: >))
        model.sort = .books
        let books = (model.sections.first?.rows ?? []).map { $0.reach?.books ?? 0 }
        XCTAssertEqual(books, books.sorted(by: >))
        XCTAssertTrue(model.sorts.contains(.hadiths) && model.sorts.contains(.books))
        model.narrowness = .mutawaatir
        XCTAssertGreaterThan(model.shown, 0)
        XCTAssertEqual(model.shown, model.count(narrowness: .mutawaatir))
        XCTAssertTrue(model.sections.flatMap(\.rows).allSatisfy { $0.reach?.narrowness == .mutawaatir })
        XCTAssertTrue(model.isNarrowed)
        model.reset()
        XCTAssertNil(model.narrowness)
        XCTAssertEqual(model.shown, model.entries.count)
    }

    func testTheStoreAnswersAndSurvivesAPurge() throws {
        let store = HadithIsnadTreeStore.shared
        let summary = try XCTUnwrap(store.summary(slug: "bukhari", idInBook: 1))
        XCTAssertNotNil(store.tree(id: summary.tree))
        store.purge()
        XCTAssertEqual(store.summary(slug: "bukhari", idInBook: 1), summary)
        XCTAssertEqual(store.mostChains().count, store.mostChainsCount)
        XCTAssertEqual(store.tree(id: summary.tree)?.nodes.count, store.tree(id: summary.tree)?.nodes.count)
    }
}
