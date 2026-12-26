#if os(iOS)
import SwiftUI

// Share Hadith: the sheet, the words it shares and the card it draws. The Share Ayah sheet, for a
// narration (Abu, 2026-11-30: "For share Hadith make it pretty like share Ayah and maybe allow
// custom backgrounds too", then the chain "whether horizontal or vertical", the hadith's tags,
// "all related Hadiths", "when the person who compiled it died, the full name of the book, mention
// the chapter", and "the full absolute chain of all Hadiths").
//
// The sheet's shape and its controls are Share Ayah's (ShareSupport.swift), the card is drawn by the
// composer the three share cards share (ShareCard.swift), and the chain by ShareHadithChain.swift.
// It was `HadithShareSheet` in HadithComponents.swift until then: four switch rows under a
// thumbnail, and a black card that was one attributed string.

// MARK: - What a share carries

/// The choices a hadith's share is made by. Persisted, and read back by `HadithShareSheet.composedText`,
/// so Copy Hadith from a row's menu copies exactly what the sheet would have shared.
struct HadithShareOptions: Equatable {
    var arabic = true
    var english = true
    var reference = true
    var note = true
    var hideTashkeel = false
    /// The row's own chips: its grading, Agreed upon, Qudsi, its chains and books, its name by the
    /// narrowest point, whose words it ends with, the narrators in its chain.
    var tags = false
    var chapter = false
    var fullTitle = false
    /// The compiler, and when he died.
    var compiler = false
    /// Every narration the shelf holds of the same text, or nearly (SimilarHadiths.swift).
    var related = false
    /// One switch on the sheet (Abu, 2026-12-01: "only have one chain of narration type of
    /// sharing"): `.all` when on, which draws the tree where there is one and the narration's own
    /// chain where there is only that (`chain(for:)`).
    var chain: HadithShareChain = .off

    enum Key {
        static let arabic = "shareHadithArabic"
        static let english = "shareHadithEnglish"
        static let reference = "shareHadithReference"
        static let note = "shareHadithIncludeNote"
        static let hideTashkeel = "shareHadithHideTashkeel"
        static let fontFace = "shareHadithFontFace"
        static let actionMode = "shareHadithLastActionMode"
        static let backdrop = "shareHadithBackdrop"
        static let tags = "shareHadithTags"
        static let chapter = "shareHadithChapter"
        static let fullTitle = "shareHadithFullTitle"
        static let compiler = "shareHadithCompiler"
        static let related = "shareHadithRelated"
        static let chain = "shareHadithChain"
    }

    /// The remembered choices. An absent key takes the sheet's own default, so the two can never
    /// disagree about what a fresh install shares; Hide Tashkeel follows the app-wide setting until
    /// it is chosen here.
    static var stored: HadithShareOptions {
        let defaults = UserDefaults.standard
        func flag(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        return HadithShareOptions(
            arabic: flag(Key.arabic, true),
            english: flag(Key.english, true),
            reference: flag(Key.reference, true),
            // The reader's own words, so asked for and never sent along unasked (the ayah sheet's rule, 2026-12-25).
            note: flag(Key.note, false),
            // Until the sheet's own switch is touched, what the reader shows (the Hadith tab's switch).
            hideTashkeel: flag(Key.hideTashkeel, Settings.shared.hideHadithTashkeel),
            tags: flag(Key.tags, false),
            chapter: flag(Key.chapter, false),
            fullTitle: flag(Key.fullTitle, false),
            compiler: flag(Key.compiler, false),
            related: flag(Key.related, false),
            // A choice saved before the one switch ("own", "all") is on.
            chain: (HadithShareChain(rawValue: defaults.string(forKey: Key.chain) ?? "") ?? .off) == .off ? .off : .all
        )
    }

    /// The choices as several narrations shared at once can carry them (the Select Hadiths bar): what
    /// names one narration alone (its tags, its chain, the narrations like it) is off, and its chapter
    /// is said only when they all share one.
    func fitted(count: Int, oneChapter: Bool) -> HadithShareOptions {
        guard count > 1 else { return self }
        var fitted = self
        fitted.tags = false
        fitted.related = false
        fitted.chain = .off
        if !oneChapter { fitted.chapter = false }
        return fitted
    }

    /// The scripts as a narration can give them: where the only one left on is one it does not have, the one it has
    /// goes instead. A hadith with no English was shared, and copied, as its number alone after a share of the English
    /// of another (2026-12-25). Both off is the reference alone, which is a choice.
    func within(arabic hasArabic: Bool, english hasEnglish: Bool) -> HadithShareOptions {
        guard arabic || english, !(arabic && hasArabic), !(english && hasEnglish) else { return self }
        var fitted = self
        fitted.arabic = hasArabic
        fitted.english = hasEnglish
        return fitted
    }

    /// The chain this narration's share draws: the one asked for where it has it, the nearest it
    /// has where it does not (a narration with one chain on the shelf has no tree; a compilation's
    /// row may have a tree of its sources and no chain of its own).
    func chain(for source: HadithShareSource) -> HadithShareChain {
        switch chain {
        case .off: return .off
        case .own: return source.chain != nil ? .own : .off
        case .all: return source.treeSummary != nil ? .all : (source.chain != nil ? .own : .off)
        }
    }
}

/// What a share says about a narration beyond its own words: read from the packs the reading rows
/// read (the chains, the trees, the attribution index, the similar lists). `HadithShareLoader` fills it.
struct HadithShareSource {
    struct Tag {
        enum Kind {
            /// One rung of the grading, in its colour.
            case grade(HadithVerdictTier)
            /// Where its graders differ, by All Graders: the lowest rung to the highest, each end in its colour.
            case range(HadithVerdictTier, HadithVerdictTier)
            /// Its chains, hadiths and books.
            case counts
            /// Its name by the narrowest point, the count beside it.
            case narrowest(Int)
            case plain
        }
        let kind: Kind
        let text: String
    }

    var tags: [Tag] = []
    /// The tags as one line of words, for a share made of text.
    var tagsLine = ""
    /// "Chapter 1", or "Introduction".
    var chapterNumber = ""
    var chapterEnglish = ""
    var chapterArabic = ""
    /// The compiler's own chapter heading over the hadith (al-Bukhari's "How the Divine Revelation
    /// started"), under the book's chapter, while Show Chapter Headings is on; "" for none.
    var headingEnglish = ""
    var headingArabic = ""
    /// This narration's own chain, with its English.
    var chain: IsnadChain?
    /// The tree of every chain of it, when the pack built one.
    var treeSummary: HadithIsnadTreesPack.Summary?
    var hasRelated = false

    // What names narrations in other books, read off the main thread (`HadithShareLoader.shelf`).
    var tree: HadithIsnadTree?
    var treeLabels = HadithIsnadTreeLabels()
    var related: [(book: HadithCatalogBook, numbers: [String])] = []
    var shelfLoaded = false

    var hasChapter: Bool { !chapterNumber.isEmpty || !chapterEnglish.isEmpty || !chapterArabic.isEmpty }
}

/// Reads a narration's `HadithShareSource`.
@MainActor
enum HadithShareLoader {
    /// What is read in place: binary searches in mapped packs and one decode of the row's own
    /// chain. `everything` false reads only what `options` asks for (Copy Hadith over a whole chapter).
    ///
    /// `others`: the narrations shared with it, whose heading may be another one in the same chapter; it is
    /// left out then.
    static func immediate(book: HadithCatalogBook, hadith: HadithBookData.Hadith,
                          options: HadithShareOptions? = nil, others: [HadithBookData.Hadith] = []) -> HadithShareSource {
        var source = HadithShareSource()
        let slug = book.slug
        let idInBook = hadith.idInBook

        if options?.tags ?? true {
            let reach = HadithIsnadTreeStore.shared.reach(slug: slug, idInBook: idInBook)
            let attribution = hadith.row >= 0 ? HadithAttributionIndex.shared.attribution(slug: slug, row: hadith.row) : nil
            let qudsi = hadith.row >= 0 && HadithAttributionIndex.shared.isQudsi(slug: slug, row: hadith.row)
            let agreed = hadith.row >= 0 && HadithAttributionIndex.shared.isAgreedUpon(slug: slug, row: hadith.row)
            let verdicts = HadithVerdicts(slug: slug, grades: hadith.grades, chapterId: hadith.chapterId, grader: .current)
            // The reading row's chips, in its order.
            if let verdicts {
                source.tags.append(.init(kind: verdicts.agree ? .grade(verdicts.lowest) : .range(verdicts.lowest, verdicts.highest),
                                         text: HadithReachLine.gradeWords(verdicts)))
            }
            if agreed { source.tags.append(.init(kind: .plain, text: String(localized: "Agreed upon"))) }
            if qudsi { source.tags.append(.init(kind: .plain, text: String(localized: "Hadith Qudsi"))) }
            if let reach, reach.chains > 0 {
                source.tags.append(.init(kind: .counts, text: HadithReachLine.words(reach)))
                if let name = reach.narrowness { source.tags.append(.init(kind: .narrowest(reach.narrowest), text: name.title)) }
            }
            if let attribution { source.tags.append(.init(kind: .plain, text: attribution.title)) }
            if let length = reach?.length, length > 0 {
                source.tags.append(.init(kind: .plain, text: HadithReachLine.lengthWords(length)))
            }
            source.tagsLine = HadithReachLine.spoken(reach, attribution: attribution, verdicts: verdicts, qudsi: qudsi, agreed: agreed)
        }

        if options?.chapter ?? true, let data = HadithStore.shared.book(book), let chapter = data.chapter(of: hadith) {
            let ordinal = data.position(of: chapter)
            source.chapterNumber = hadith.isIntroduction || ordinal == 0 ? String(localized: "Introduction") : String(localized: "Chapter \(ordinal)")
            source.chapterEnglish = chapter.english
            source.chapterArabic = chapter.arabic
            // A bare "باب" ("Chapter") names nothing the line above has not.
            if Settings.shared.showHadithChapterHeadings, hadith.row >= 0,
               let heading = HadithChapterHeadingIndex.shared.heading(slug: slug, row: hadith.row),
               heading.arabic != "باب",
               others.allSatisfy({ other in
                   other.row >= 0 && HadithChapterHeadingIndex.shared.heading(slug: slug, row: other.row).map { $0.arabic == heading.arabic && $0.english == heading.english } ?? false
               }) {
                source.headingEnglish = heading.english
                source.headingArabic = heading.arabic
            }
        }

        if (options.map { $0.chain != .off }) ?? true {
            // A chain that goes on in an earlier hadith's is shared whole, as its sheet draws it.
            let data = HadithStore.shared.book(book)
            source.chain = HadithChainStore.shared.joinedChain(slug: slug, idInBook: idInBook, arabic: hadith.arabic,
                                                               bookTitle: book.displayTitle, english: true) { id in
                data?.hadith(numbered: id).map { ($0.arabic, HadithCatalogBook.displayNumber($0.displayNumber)) }
            } ?? HadithChainStore.shared.chain(slug: slug, idInBook: idInBook, arabic: hadith.arabic,
                                               bookTitle: book.displayTitle, english: true)
            source.treeSummary = HadithIsnadTreeStore.shared.summary(slug: slug, idInBook: idInBook)
        }
        source.hasRelated = SimilarHadithsStore.shared.hasMatches(slug: slug, idInBook: idInBook)
        return source
    }

    /// What a share names from other books: the similar narrations and the tree, before their
    /// numbers are known.
    struct ShelfPlan {
        var matches: [SimilarHadithMatch] = []
        var tree: HadithIsnadTree?
        var labels = HadithIsnadTreeLabels()
        /// The books whose numbering it needs.
        var slugs: [String] = []
    }

    /// Reads the similar list and the tree with its names. No book is opened: safe off the main thread.
    nonisolated static func plan(slug: String, idInBook: Int, treeID: Int?, related: Bool) -> ShelfPlan {
        var plan = ShelfPlan()
        if related { plan.matches = SimilarHadithsStore.shared.matches(slug: slug, idInBook: idInBook) }
        if let treeID, treeID > 0, let tree = HadithIsnadTreeStore.shared.tree(id: treeID) {
            plan.tree = tree
            for node in tree.nodes {
                for narrator in node.narratorIDs where plan.labels.names[narrator] == nil {
                    let profile = HadithNarratorStore.shared.profile(id: narrator)
                    plan.labels.names[narrator] = profile?.name ?? ""
                    plan.labels.english[narrator] = profile?.english ?? ""
                }
                if node.kind == .compiler, plan.labels.compilers[node.slug] == nil {
                    plan.labels.compilers[node.slug] = HadithChainStore.shared.pack?.books[node.slug]?.compilerArabic
                        ?? HadithCatalogBook.bySlug[node.slug]?.arabicTitle ?? node.slug
                }
            }
        }
        var seen: Set<String> = []
        for slug in plan.matches.map(\.slug) + (plan.tree?.refs.map(\.slug) ?? []) where seen.insert(slug).inserted {
            plan.slugs.append(slug)
        }
        return plan
    }

    /// The plan with every narration named by the number printed beside it in its book.
    nonisolated static func finish(_ plan: ShelfPlan, books: [String: HadithBookData], into source: inout HadithShareSource) {
        func number(_ slug: String, _ idInBook: Int) -> String {
            books[slug]?.hadith(numbered: idInBook)?.displayNumber ?? String(idInBook)
        }
        var labels = plan.labels
        for ref in plan.tree?.refs ?? [] {
            labels.numbers["\(ref.slug):\(ref.idInBook)"] = number(ref.slug, ref.idInBook)
        }
        source.tree = plan.tree
        source.treeLabels = labels
        // By book, the shelf's order; inside a book the pack's own (the closest match first).
        var byBook: [String: [String]] = [:]
        for match in plan.matches {
            byBook[match.slug, default: []].append(HadithCatalogBook.displayNumber(number(match.slug, match.idInBook)))
        }
        source.related = HadithCatalogBook.all.compactMap { book in
            byBook[book.slug].map { (book: book, numbers: $0) }
        }
        source.shelfLoaded = true
    }

    /// The sheet's way: the books opened off the main thread, the rest read there too.
    static func shelf(book: HadithCatalogBook, hadith: HadithBookData.Hadith, into source: HadithShareSource) async -> HadithShareSource {
        let slug = book.slug
        let idInBook = hadith.idInBook
        let treeID = source.treeSummary?.tree
        let plan = await Task.detached(priority: .userInitiated) {
            HadithShareLoader.plan(slug: slug, idInBook: idInBook, treeID: treeID, related: true)
        }.value
        var books: [String: HadithBookData] = [:]
        for needed in plan.slugs {
            guard let catalog = HadithCatalogBook.bySlug[needed] else { continue }
            if let data = await HadithStore.shared.openOffMain(catalog) { books[needed] = data }
        }
        let opened = books
        let start = source
        return await Task.detached(priority: .userInitiated) {
            var filled = start
            HadithShareLoader.finish(plan, books: opened, into: &filled)
            return filled
        }.value
    }

    /// Copy Hadith's way, with no sheet to wait in: read where it is called.
    static func shelfNow(book: HadithCatalogBook, hadith: HadithBookData.Hadith, options: HadithShareOptions,
                         into source: inout HadithShareSource) {
        let wantsTree = options.chain(for: source) == .all
        guard options.related || wantsTree else { return }
        let plan = plan(slug: book.slug, idInBook: hadith.idInBook, treeID: wantsTree ? source.treeSummary?.tree : nil,
                        related: options.related)
        var books: [String: HadithBookData] = [:]
        for needed in plan.slugs {
            if let catalog = HadithCatalogBook.bySlug[needed], let data = HadithStore.shared.book(catalog) { books[needed] = data }
        }
        finish(plan, books: books, into: &source)
    }
}

// MARK: - The words

/// A hadith's share as text.
enum HadithShareText {
    /// "[سُنَن أَبِي داوُد ١٢٠]": the book's Arabic title with the citation in Arabic-Indic digits, the
    /// ayah share's "[سورة البقرة ٢:١٢٠]" for hadith. A citation's letter suffix ("8a") stays Latin: it
    /// is sunnah.com's, not Arabic.
    static func arabicReference(book: HadithCatalogBook, number: String, hideTashkeel: Bool) -> String {
        "[\(arabicReferenceTitle(book: book, hideTashkeel: hideTashkeel)) \(arabicNumber(number))]"
    }

    /// A hadith's number as an Arabic reference prints it: "٣", and a row of Sahih Muslim's Introduction
    /// "المقدمة ٣" (its number is sunnah.com's "Introduction 3", whose English word sat inside the
    /// Arabic reference until 2026-11-30).
    static func arabicNumber(_ number: String) -> String {
        let introduction = "Introduction "
        guard number.hasPrefix(introduction) else { return arabicDigits(number) }
        return "المُقَدِّمَة " + arabicDigits(String(number.dropFirst(introduction.count)))
    }

    /// The Arabic title as the reference prints it: bare when the share hides tashkeel, so the heading
    /// is as clean as the text under it.
    static func arabicReferenceTitle(book: HadithCatalogBook, hideTashkeel: Bool) -> String {
        hideTashkeel ? book.arabicTitle.removingArabicDiacriticsAndSigns : book.arabicTitle
    }

    /// "[Sahih al-Bukhari 1]", the ayah share's "[Al-Baqarah 2:120]" for hadith.
    static func englishReference(book: HadithCatalogBook, number: String) -> String {
        "[\(book.markedTitle) \(number)]"
    }

    /// ASCII digits to Arabic-Indic (٠…٩); everything else passes through.
    static func arabicDigits(_ ascii: String) -> String {
        String(ascii.map { ch -> Character in
            guard ch.isASCII, let digit = ch.wholeNumberValue, let scalar = UnicodeScalar(0x0660 + digit) else { return ch }
            return Character(scalar)
        })
    }

    /// The lines that say where a narration is from, as the card's foot and the text both print
    /// them. `latin`: the share carries English, so they read in the interface's language; an
    /// Arabic-only share takes the Arabic names.
    static func details(book: HadithCatalogBook, options: HadithShareOptions, source: HadithShareSource,
                        latin: Bool) -> (chapter: String?, heading: String?, titleArabic: String?, title: [String], compiler: String?) {
        var chapter: String?
        var heading: String?
        if options.chapter, source.hasChapter {
            let name: String
            if latin {
                // A chapter with no English name gives the Arabic one after the number.
                name = (AppLanguage.isArabicScript || source.chapterEnglish.isEmpty) && !source.chapterArabic.isEmpty
                    ? source.chapterArabic : source.chapterEnglish
            } else {
                name = source.chapterArabic.isEmpty ? source.chapterEnglish : source.chapterArabic
            }
            let shown = options.hideTashkeel ? name.removingArabicDiacriticsAndSigns : name
            chapter = [source.chapterNumber, shown].filter { !$0.isEmpty }.joined(separator: ": ")
            // The compiler's heading under it, in the same script as the chapter's name.
            let useArabic = latin ? AppLanguage.isArabicScript && !source.headingArabic.isEmpty : !source.headingArabic.isEmpty
            let words = useArabic ? source.headingArabic : source.headingEnglish
            if !words.isEmpty {
                heading = options.hideTashkeel ? words.removingArabicDiacriticsAndSigns : words
            }
        }
        var titleArabic: String?
        var title: [String] = []
        if options.fullTitle {
            let name = book.name
            if !latin || options.arabic || AppLanguage.isArabicScript, !name.fullArabic.isEmpty {
                titleArabic = options.hideTashkeel ? name.fullArabic.removingArabicDiacriticsAndSigns : name.fullArabic
            }
            if latin, !AppLanguage.isArabicScript {
                if !name.fullTransliteration.isEmpty { title.append(name.fullTransliteration) }
                if !name.fullMeaning.isEmpty { title.append("“\(name.fullMeaning)”") }
            }
        }
        var compiler: String?
        if options.compiler {
            let who = latin ? book.displayAuthor : (book.authorArabic.isEmpty ? book.displayAuthor : book.authorArabic)
            let shown = options.hideTashkeel && !latin ? who.removingArabicDiacriticsAndSigns : who
            compiler = [shown, book.eraDisplay].filter { !$0.isEmpty }.joined(separator: JoinSeparator.dot)
        }
        return (chapter, heading, titleArabic, title, compiler)
    }

    /// The chain as lines of names. Across: one line a road, the names joined by arrows from the
    /// Prophet ﷺ to the compiler. Down: a numbered line a narrator. English names where the share
    /// carries English and has them, the narration's own Arabic otherwise.
    static func chainLines(_ chain: IsnadChain, layout: HadithShareChainLayout, english: Bool, hideTashkeel: Bool) -> String {
        let roads: [[IsnadLayer]] = chain.branches.count > 1
            ? chain.branches.map { chain.top + $0.layers + chain.bottom }
            : [chain.top + (chain.branches.first?.layers ?? []) + chain.bottom]
        func name(_ layer: IsnadLayer) -> String {
            let useEnglish = english && layer.nodes.allSatisfy { !$0.name.isEmpty }
            let names = layer.nodes.map { useEnglish ? $0.name : (hideTashkeel ? $0.arabic.removingArabicDiacriticsAndSigns : $0.arabic) }
            return names.joined(separator: useEnglish ? " & " : " و ")
        }
        let allEnglish = english && roads.allSatisfy { $0.allSatisfy { $0.nodes.allSatisfy { !$0.name.isEmpty } } }
        return roads.map { road in
            let names = road.filter { !$0.nodes.isEmpty }.map(name)
            switch layout {
            case .horizontal:
                return names.joined(separator: allEnglish ? " → " : " ← ")
            case .vertical:
                return names.enumerated().map { "\(HadithDigits.display(String($0.offset + 1))). \($0.element)" }.joined(separator: "\n")
            }
        }.joined(separator: layout == .horizontal ? "\n" : "\n\n")
    }

    /// The tree as text: one line a road, from the Prophet ﷺ to the compiler and the narrations
    /// that road reaches in his book.
    static func treeLines(_ tree: HadithIsnadTree, labels: HadithIsnadTreeLabels, english: Bool, hideTashkeel: Bool) -> String {
        var lines: [String] = []
        func walk(_ index: Int, _ path: [String], depth: Int) {
            guard tree.nodes.indices.contains(index), depth < 64 else { return }
            let node = tree.nodes[index]
            switch node.kind {
            case .root:
                let head = english ? HadithIsnadEnglish.prophet : "رَسُولُ اللَّهِ ﷺ"
                for child in node.children { walk(child, [head], depth: depth + 1) }
            case .narrator:
                let arabic = node.narratorID.flatMap { labels.names[$0] }.flatMap { $0.isEmpty ? nil : $0 } ?? node.text
                let latin = node.narratorID.flatMap { labels.english[$0] } ?? HadithIsnadEnglish.relation(node.text) ?? ""
                let name = english && !latin.isEmpty ? latin : (hideTashkeel ? arabic.removingArabicDiacriticsAndSigns : arabic)
                for child in node.children { walk(child, path + [name], depth: depth + 1) }
            case .compiler:
                guard let book = HadithCatalogBook.bySlug[node.slug] else { return }
                let numbers = node.refs.map { HadithCatalogBook.displayNumber(labels.numbers["\(node.slug):\($0.idInBook)"] ?? String($0.idInBook)) }
                let leaf = "\(english ? book.displayTitle : (hideTashkeel ? book.arabicTitle.removingArabicDiacriticsAndSigns : book.arabicTitle)) \(numbers.joined(separator: ", "))"
                lines.append((path + [leaf]).joined(separator: english ? " → " : " ← "))
            }
        }
        if !tree.nodes.isEmpty { walk(0, [], depth: 0) }
        return lines.joined(separator: "\n")
    }

    /// The whole share as text. Each script's block opens with the reference in ITS OWN script, the
    /// Arabic under "[سُنَن أَبِي داوُد ١٢٠]" and the English under "[Sunan Abi Dawud 120]", so a
    /// reader of either half knows where the hadith is from without reading the other.
    static func compose(book: HadithCatalogBook, hadith: HadithBookData.Hadith, options: HadithShareOptions,
                        source: HadithShareSource, note: String?) -> String {
        var parts: [String] = []
        // One block lookup for all three strings (this runs in a loop when sharing a whole chapter).
        let text = hadith.allText
        let number = hadith.displayNumber
        let options = options.within(arabic: !text.arabic.isEmpty, english: !text.text.isEmpty || !text.narrator.isEmpty)
        let includeArabic = options.arabic && !text.arabic.isEmpty
        // The narrator is part of the English (no switch of its own, the reading rows' rule): English
        // on means the narrator line travels too, always.
        let includeEnglish = options.english && (!text.text.isEmpty || !text.narrator.isEmpty)
        if includeArabic {
            let arabic = options.hideTashkeel ? text.arabic.removingArabicDiacriticsAndSigns : text.arabic
            parts.append(options.reference
                ? "\(arabicReference(book: book, number: number, hideTashkeel: options.hideTashkeel))\n\(arabic)"
                : arabic)
        }
        if includeEnglish {
            var english: [String] = []
            if !text.narrator.isEmpty { english.append(text.narrator) }
            if !text.text.isEmpty { english.append(text.text) }
            let block = english.joined(separator: "\n\n")
            parts.append(options.reference ? "\(englishReference(book: book, number: number))\n\(block)" : block)
        } else if options.reference, !includeArabic {
            // The reference alone (every text part off): the bare English citation, as before; the
            // Arabic one in the Arabic interface.
            parts.append(AppLanguage.isArabicScript
                ? arabicReference(book: book, number: number, hideTashkeel: options.hideTashkeel)
                : englishReference(book: book, number: number))
        }
        // ALWAYS, with no option gating it: whoever receives a hadith must be able to tell sahih from
        // da'if, so the grading is not something a share can drop.
        let grades = hadith.grades
        // In Arabic too when the share carries the Arabic (HadithArabicGrades.bin) and the reader has
        // the Arabic grading on (`showHadithArabicGrade`, off by default): the text reads as the page does.
        if includeArabic, Settings.shared.showHadithArabicGrade, hadith.row >= 0 {
            let arabicGrades = HadithArabicGradeLine.ordered(HadithArabicGradeIndex.shared.verdicts(slug: book.slug, row: hadith.row),
                                                             english: grades).verdicts
            if !arabicGrades.isEmpty { parts.append(HadithArabicGradeLine.label + HadithArabicGradeLine.joined(arabicGrades)) }
        }
        if !grades.isEmpty { parts.append(String(localized: "Grade: \(HadithGradeLine.joined(grades))")) }
        if options.tags, !source.tagsLine.isEmpty { parts.append(source.tagsLine) }

        // Where it is from: the chapter, the book's full title, its compiler.
        let latin = includeEnglish || !includeArabic
        let details = details(book: book, options: options, source: source, latin: latin)
        var lines: [String] = []
        if let chapter = details.chapter { lines.append(chapter) }
        if let heading = details.heading { lines.append(heading) }
        if let arabic = details.titleArabic {
            lines.append(details.title.isEmpty ? arabic : String(localized: "Full title: \(arabic)"))
        }
        lines.append(contentsOf: details.title)
        if let compiler = details.compiler { lines.append(compiler) }
        if !lines.isEmpty { parts.append(lines.joined(separator: "\n")) }

        switch options.chain(for: source) {
        case .off:
            break
        case .all:
            if let tree = source.tree {
                parts.append(String(localized: "Tree of Narrators") + ":\n"
                             + treeLines(tree, labels: source.treeLabels, english: includeEnglish, hideTashkeel: options.hideTashkeel))
            } else if let chain = source.chain {
                // The tree is still being read: the narration's own chain meanwhile.
                parts.append(String(localized: "Chain of Narrators") + ":\n"
                             + chainLines(chain, layout: .horizontal, english: includeEnglish, hideTashkeel: options.hideTashkeel))
            }
        case .own:
            if let chain = source.chain {
                parts.append(String(localized: "Chain of Narrators") + ":\n"
                             + chainLines(chain, layout: .horizontal, english: includeEnglish, hideTashkeel: options.hideTashkeel))
            }
        }

        if options.related, !source.related.isEmpty {
            let list = source.related.map { "\($0.book.displayTitle) \($0.numbers.joined(separator: ", "))" }.joined(separator: "\n")
            parts.append(String(localized: "Similar Hadiths") + ":\n" + list)
        }
        // As the ayah share writes it (2026-12-13): "Note" on a line of its own, the note under it.
        if options.note, let note { parts.append(String(localized: "Note") + "\n" + note) }
        return parts.joined(separator: "\n\n")
    }

    /// Several narrations of one book as one share (the Select Hadiths bar, Copy from it): each whole,
    /// under its own reference and with its own grading, one after another, and where they are from
    /// said once at the foot. One narration is `compose(book:hadith:...)`.
    static func compose(book: HadithCatalogBook, hadiths: [HadithBookData.Hadith], options: HadithShareOptions,
                        source: HadithShareSource, notes: [Int: String]) -> String {
        if hadiths.count == 1, let only = hadiths.first {
            return compose(book: book, hadith: only, options: options, source: source, note: notes[only.idInBook])
        }
        var each = options
        each.chapter = false
        each.fullTitle = false
        each.compiler = false
        each.tags = false
        each.related = false
        each.chain = .off
        var parts = hadiths.map { compose(book: book, hadith: $0, options: each, source: HadithShareSource(), note: notes[$0.idInBook]) }
        let details = details(book: book, options: options, source: source, latin: options.english || !options.arabic)
        var lines: [String] = []
        if let chapter = details.chapter { lines.append(chapter) }
        if let heading = details.heading { lines.append(heading) }
        if let arabic = details.titleArabic {
            lines.append(details.title.isEmpty ? arabic : String(localized: "Full title: \(arabic)"))
        }
        lines.append(contentsOf: details.title)
        if let compiler = details.compiler { lines.append(compiler) }
        if !lines.isEmpty { parts.append(lines.joined(separator: "\n")) }
        return parts.joined(separator: "\n\n")
    }
}

// MARK: - The card

/// A hadith's share card: a quote, like the ayah's. The Arabic leads under its Arabic reference, a
/// diamond rule parts it from the English, and what says where it is from (the citation, and the
/// chapter, the book's full title and its compiler where they were asked for) closes the card, with
/// the grading, the tags, the chain and the similar narrations between.
enum HadithShareCard {
    /// Everything the card is drawn from, captured on the main actor before the render hops queues:
    /// the render queue must never read view state a later choice could be rewriting (and
    /// `UIScreen.main` is main-thread-only).
    struct Input {
        var book: HadithCatalogBook
        var idInBook: Int
        var number: String
        /// The narration's Arabic as the card draws it (tashkeel already stripped where the share hides it).
        var arabic: String
        var narrator: String
        var english: String
        var grades: [(name: String, grade: String)]
        var note: String?
        var options: HadithShareOptions
        var source: HadithShareSource
        var backdrop: ShareBackdrop
        var arabicFontName: String
        var accent: UIColor
        var highlightAllahNames: Bool
        var screenWidth: CGFloat
        /// The narrations after the first, on a card of several (the Select Hadiths bar): each drawn
        /// whole under its own reference, the first's fields above being the first of them.
        var more: [Item] = []
        /// Whose verdict leads the grading (`HadithGrader.ordered`).
        var grader: HadithGrader = .current
    }

    /// One narration of a card of several: what its block draws.
    struct Item {
        var number: String
        var arabic: String
        var narrator: String
        var english: String
        var grades: [(name: String, grade: String)]
        var note: String?
    }

    /// How large the card's Arabic is drawn, as a multiple of the body size: a short narration is
    /// the card's headline, a long one settles toward reading size.
    static func arabicScale(words: Int) -> CGFloat {
        switch words {
        case ..<14: return 1.5
        case ..<40: return 1.34
        case ..<90: return 1.22
        default: return 1.14
        }
    }

    static func compose(_ input: Input) -> UIImage {
        let options = input.options
        let source = input.source
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let accent = inks.accent
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)
        let column = ShareCardComposer.column(width: width, backdrop: backdrop)

        // Every narration on the card, the first from the input's own fields. The measures below (the
        // Arabic's size, what is centred) read them all together, so a card of several sets them
        // as one long narration would.
        let items = [Item(number: input.number, arabic: input.arabic, narrator: input.narrator, english: input.english,
                          grades: input.grades, note: input.note)] + input.more
        let several = items.count > 1
        func shown(_ item: Item) -> HadithShareOptions {
            options.within(arabic: !item.arabic.isEmpty, english: !item.narrator.isEmpty || !item.english.isEmpty)
        }
        func joined(_ part: (Item) -> String) -> String { items.map(part).filter { !$0.isEmpty }.joined(separator: " ") }
        let arabic = joined { shown($0).arabic ? $0.arabic : "" }
        // The narrator travels with the English, never separately.
        let narrator = joined { shown($0).english ? $0.narrator : "" }
        let english = joined { shown($0).english ? $0.english : "" }
        let hasLatin = !narrator.isEmpty || !english.isEmpty
        let notes = options.note ? items.compactMap(\.note).joined(separator: " ") : ""
        let note: String? = notes.isEmpty ? nil : notes

        // --- Faces. Rounded, to match the app's system-font design (the `fontDesign` environment
        // does not reach this UIKit-drawn image, so the design is asked for explicitly).
        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let arabicWords = arabic.split(whereSeparator: { $0.isWhitespace }).count
        let arabicSize = (base * arabicScale(words: arabicWords)).rounded()
        func arabicFace(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
            UIFont(name: input.arabicFontName, size: size) ?? UIFont.roundedSystemFont(ofSize: size, weight: weight)
        }
        let arabicFont = arabicFace(arabicSize)
        let headingFont = arabicFace((base * 1.12).rounded(), weight: .semibold)
        let headingNumberFont = UIFont.roundedSystemFont(ofSize: (base * 0.82).rounded(), weight: .semibold)
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        let narratorFont = UIFont.italicSystemFont(ofSize: (base * 0.92).rounded())
        let citationFont = UIFont.roundedSystemFont(ofSize: (base * 0.94).rounded(), weight: .semibold)
        let captionSize = UIFont.preferredFont(forTextStyle: .caption1).pointSize
        let captionFont = UIFont.roundedSystemFont(ofSize: captionSize)
        let captionArabicFont = arabicFace((captionSize * 1.2).rounded())
        let chipFont = UIFont.roundedSystemFont(ofSize: captionSize, weight: .semibold)

        // --- Paragraphs. A short narration is centred, as a quote is; one long enough to be a
        // paragraph is set from its own side, where the eye can find the next line.
        let centersArabic = arabicWords <= 40
        let centersLatin = english.count <= 280 && narrator.count <= 140 && (note?.count ?? 0) <= 280
        let arabicParagraph = ShareCardComposer.paragraph(centersArabic ? .center : .right, .rightToLeft, lineSpacing: (arabicSize * 0.1).rounded())
        let latinParagraph = ShareCardComposer.paragraph(centersLatin ? .center : .left, .leftToRight, lineSpacing: 3, paragraphSpacing: 6)
        let labelParagraph = ShareCardComposer.paragraph(centersLatin ? .center : .left, .leftToRight)
        let centerParagraph = ShareCardComposer.paragraph(.center)
        let centerArabicParagraph = ShareCardComposer.paragraph(.center, .rightToLeft)

        // --- Attributes
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.text, .paragraphStyle: latinParagraph]
        var narratorAttr: [NSAttributedString.Key: Any] = [.font: narratorFont, .foregroundColor: palette.caption, .paragraphStyle: latinParagraph]
        if palette.textShadow {
            // Lines over scenery carry a soft shadow so they read on the sea.
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            bodyAttr[.shadow] = shadow
            narratorAttr[.shadow] = shadow
        }
        let arAttr: [NSAttributedString.Key: Any] = [.font: arabicFont, .foregroundColor: palette.arabic, .paragraphStyle: arabicParagraph]
        let headingNameAttr: [NSAttributedString.Key: Any] = [.font: headingFont, .foregroundColor: accent, .paragraphStyle: centerArabicParagraph]
        let headingNumberAttr: [NSAttributedString.Key: Any] = [.font: headingNumberFont, .foregroundColor: accent, .paragraphStyle: centerArabicParagraph]
        let citationAttr: [NSAttributedString.Key: Any] = [.font: citationFont, .foregroundColor: accent, .paragraphStyle: centerParagraph]
        let captionAttr: [NSAttributedString.Key: Any] = [.font: captionFont, .foregroundColor: palette.caption, .paragraphStyle: centerParagraph]
        let captionArabicAttr: [NSAttributedString.Key: Any] = [.font: captionArabicFont, .foregroundColor: palette.caption, .paragraphStyle: centerArabicParagraph]

        // --- The pieces, top to bottom
        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        /// Words on the card, every run on the card's ground at 3:1 or better.
        func addText(_ text: NSAttributedString, gap: CGFloat) {
            add(.text(inks.inked(text)), gap: gap)
        }
        /// The name of Allah in the card's own red, as the reading rows paint it.
        func words(_ string: String, _ attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
            let piece = NSMutableAttributedString(string: string, attributes: attributes)
            ShareAllahInk.apply(to: piece, source: string, enabled: input.highlightAllahNames, color: palette.allah)
            return piece
        }
        func tierInk(_ tier: HadithVerdictTier) -> UIColor {
            ShareInk.readable(UIColor(tier.color), on: palette.ground, dark: palette.isDark, minimum: 4.5)
        }

        // One narration: the Arabic under its reference, "صَحِيح البُخارِي ١" between two flanks (the
        // title in the share's face, the digits in the rounded one); the English, parted from the Arabic
        // by the rule, its narrator line leading it; the note; and the grading, ALWAYS (whoever receives
        // a hadith must be able to tell sahih from da'if), each verdict as the page has it, in the colour of the
        // rung it names, its grader beside it, the one the app goes by first and alone in bold
        // (`HadithGradeLine`). On a card of several each narration after the first
        // stands well apart, and each closes on its own citation where the card carries English.
        func addNarration(_ item: Item, opening: Bool) {
            let start = pieces.count
            // The gap above the block's first piece: the room between two narrations.
            func gap(_ within: CGFloat) -> CGFloat { !opening && pieces.count == start ? 40 : within }
            let scripts = shown(item)
            let arabic = scripts.arabic ? item.arabic : ""
            let narrator = scripts.english ? item.narrator : ""
            let english = scripts.english ? item.english : ""
            let hasLatin = !narrator.isEmpty || !english.isEmpty

            if !arabic.isEmpty {
                if options.reference {
                    let heading = NSMutableAttributedString(
                        string: "\(HadithShareText.arabicReferenceTitle(book: input.book, hideTashkeel: options.hideTashkeel)) ", attributes: headingNameAttr)
                    heading.append(NSAttributedString(string: HadithShareText.arabicNumber(item.number), attributes: headingNumberAttr))
                    add(.heading(heading), gap: gap(0))
                }
                addText(words(arabic, arAttr), gap: gap(12))
            }

            if hasLatin {
                if pieces.count > start { add(.rule, gap: 18) }
                if !narrator.isEmpty { addText(words(narrator, narratorAttr), gap: gap(18)) }
                if !english.isEmpty { addText(words(english, bodyAttr), gap: gap(narrator.isEmpty ? 18 : 6)) }
            }

            if options.note, let note = item.note {
                addText(ShareCardComposer.kicker(String(localized: "Note"), color: palette.caption, paragraph: labelParagraph), gap: gap(18))
                addText(words(note, bodyAttr), gap: 5)
            }

            if !item.grades.isEmpty {
                let line = NSMutableAttributedString(string: String(localized: "Grade: "), attributes: captionAttr)
                if let isolate = HadithGradeLine.verdictRunIsolate { line.append(NSAttributedString(string: isolate.open, attributes: captionAttr)) }
                let (grades, marked) = input.grader.ordered(item.grades)
                for (index, entry) in grades.enumerated() {
                    if index > 0 { line.append(NSAttributedString(string: " · ", attributes: captionAttr)) }
                    var verdict = captionAttr
                    verdict[.foregroundColor] = HadithVerdictTier.of(entry.grade).map(tierInk) ?? palette.text.withAlphaComponent(0.85)
                    if !marked || index == 0 { verdict[.font] = UIFont.roundedSystemFont(ofSize: captionSize, weight: .semibold) }
                    line.append(NSAttributedString(string: HadithGradeSpelling.verdict(entry.grade), attributes: verdict))
                    if !entry.name.isEmpty { line.append(NSAttributedString(string: " (\(HadithGradeSpelling.grader(entry.name)))", attributes: captionAttr)) }
                }
                if let isolate = HadithGradeLine.verdictRunIsolate { line.append(NSAttributedString(string: isolate.close, attributes: captionAttr)) }
                addText(line, gap: gap(20))
            }

            if several, options.reference, hasLatin || arabic.isEmpty {
                addText(NSAttributedString(string: input.book.displayReference(item.number), attributes: citationAttr), gap: gap(14))
            }
        }

        for (index, item) in items.enumerated() {
            addNarration(item, opening: index == 0)
        }

        // The tags, as the reading row's chips.
        if options.tags, !source.tags.isEmpty {
            let plainInk = palette.text.withAlphaComponent(0.86)
            let plainFill = palette.text.withAlphaComponent(palette.isDark ? 0.10 : 0.07)
            let chips: [ShareCardChip] = source.tags.map { tag in
                func text(_ string: String, _ color: UIColor) -> NSAttributedString {
                    NSAttributedString(string: string, attributes: [.font: chipFont, .foregroundColor: color])
                }
                switch tag.kind {
                case .grade(let tier):
                    let ink = tierInk(tier)
                    return ShareCardChip(text: text(tag.text, ink), fill: ink.withAlphaComponent(0.16))
                case .range(let lowest, let highest):
                    let words = NSMutableAttributedString(attributedString: text(lowest.title, tierInk(lowest)))
                    words.append(text(" " + String(localized: "to", comment: "Between two grades: Da'if to Sahih") + " ", palette.caption))
                    words.append(text(highest.title, tierInk(highest)))
                    return ShareCardChip(text: words, fill: plainFill)
                case .counts:
                    return ShareCardChip(text: text(tag.text, accent), fill: accent.withAlphaComponent(0.16))
                case .narrowest(let count):
                    let words = NSMutableAttributedString(attributedString: text(count.formatted() + "  ", accent))
                    words.append(text(tag.text, plainInk))
                    return ShareCardChip(text: words, fill: plainFill, stroke: accent.withAlphaComponent(0.4))
                case .plain:
                    return ShareCardChip(text: text(tag.text, plainInk), fill: plainFill)
                }
            }
            add(.chips(chips), gap: input.grades.isEmpty ? 20 : 12)
        }

        // The chain: the tree of every chain of it, this narration's own road down the middle with the
        // words it was passed on by; its own chain alone where it has no tree (Abu, 2026-12-01: "only
        // have one chain of narration type of sharing and it'll be a mix of what we have").
        let chainMode = options.chain(for: source)
        if chainMode != .off {
            let type = ShareChainType(arabicFontName: input.arabicFontName)
            var drawing: ShareChainDrawing?
            var title = String(localized: "Chain of Narrators")
            // How small the card may draw it before it grows wider instead: a chain down the card is
            // drawn whole at the column's width; a tree needs the card wider.
            var minimumScale: CGFloat = 1
            if chainMode == .all, let tree = source.tree {
                let layout = HadithIsnadTreeLayout(tree: tree, source: (input.book.slug, input.idInBook), english: true,
                                                   gap: ShareChainDrawing.treeGap(words: source.chain != nil))
                drawing = .tree(layout, labels: source.treeLabels, chain: source.chain, type: type)
                title = String(localized: "Tree of Narrators")
                minimumScale = 0.74
            } else if let chain = source.chain {
                // The tree is still being read (or this narration has none): its own chain.
                drawing = .vertical(chain, width: column, type: type)
            }
            if var drawing, !drawing.isEmpty {
                if options.hideTashkeel {
                    for index in drawing.chips.indices { drawing.chips[index].arabic = drawing.chips[index].arabic.removingArabicDiacriticsAndSigns }
                    for index in drawing.labels.indices { drawing.labels[index].arabic = drawing.labels[index].arabic.removingArabicDiacriticsAndSigns }
                }
                addText(ShareCardComposer.kicker(title, color: palette.caption, paragraph: centerParagraph), gap: 26)
                add(.diagram(drawing.diagram(inks: inks, type: type, minimumScale: minimumScale)), gap: 14)
            }
        }

        // The narrations that carry the same text, or nearly: a line a book.
        if options.related, !source.related.isEmpty {
            addText(ShareCardComposer.kicker(String(localized: "Similar Hadiths"), color: palette.caption, paragraph: centerParagraph), gap: 26)
            var relatedAttr = captionAttr
            relatedAttr[.foregroundColor] = palette.text.withAlphaComponent(0.85)
            relatedAttr[.paragraphStyle] = ShareCardComposer.paragraph(.center, lineSpacing: 2, paragraphSpacing: 3)
            let lines = NSMutableAttributedString()
            for (index, entry) in source.related.enumerated() {
                if index > 0 { lines.append(NSAttributedString(string: "\n", attributes: relatedAttr)) }
                var titleAttr = relatedAttr
                titleAttr[.font] = UIFont.roundedSystemFont(ofSize: captionSize, weight: .semibold)
                lines.append(NSAttributedString(string: entry.book.displayTitle + "  ", attributes: titleAttr))
                lines.append(NSAttributedString(string: entry.numbers.joined(separator: ", "), attributes: relatedAttr))
            }
            addText(lines, gap: 7)
        }

        // Where it is from, once, under everything: the citation where the card carries English (the
        // Arabic has its own above it), then the chapter, the book's full title and its compiler.
        let latin = hasLatin || arabic.isEmpty
        var closes = false
        // A card of several closed each narration on its own citation.
        if options.reference, latin, !several {
            addText(NSAttributedString(string: input.book.displayReference(input.number), attributes: citationAttr), gap: 24)
            closes = true
        }
        let details = HadithShareText.details(book: input.book, options: options, source: source, latin: latin)
        func detail(_ string: String, arabic isArabic: Bool) {
            addText(NSAttributedString(string: string, attributes: isArabic ? captionArabicAttr : captionAttr), gap: closes ? 4 : 24)
            closes = true
        }
        func isArabic(_ string: String) -> Bool { string.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) } }
        if let chapter = details.chapter { detail(chapter, arabic: isArabic(chapter)) }
        if let heading = details.heading { detail(heading, arabic: isArabic(heading)) }
        if let title = details.titleArabic { detail(title, arabic: true) }
        for line in details.title { detail(line, arabic: false) }
        if let compiler = details.compiler {
            // The compiler and when he died, a line each: the two together wrapped mid-date.
            for line in compiler.components(separatedBy: JoinSeparator.dot) { detail(line, arabic: isArabic(line) && !latin) }
        }

        guard !pieces.isEmpty else { return UIImage() }

        // The editorial card's watermark: the book's name, faint and large, behind the words.
        var watermark: NSAttributedString?
        if backdrop == .editorial {
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            style.lineHeightMultiple = 1.2
            let size = max(26, (width * 0.2).rounded())
            watermark = NSAttributedString(string: input.book.arabicTitle.removingArabicDiacriticsAndSigns,
                                           attributes: [.font: arabicFace(size), .foregroundColor: palette.arabic, .paragraphStyle: style])
        }
        let overflow = NSAttributedString(string: String(localized: "The narration continues in the app."), attributes: captionAttr)
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width,
                                        watermark: watermark, overflowNote: overflow)
    }
}

// MARK: - The sheet

/// Share Hadith. The sheet's shape is Share Ayah's: what is being made at the top (the picture, the
/// words or a link), the live preview in the room that is left (the previous card STAYS on screen,
/// dimmed, while a new one is drawn, so the sheet never jumps), the card's design, what goes on it
/// as chips, and Copy beside Share feeding a `.sheet`-presented `ActivityView` that only dismisses
/// this sheet after a COMPLETED share.
struct HadithShareSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let book: HadithCatalogBook
    /// What is shared: one narration from a row, or the Select Hadiths bar's picks, of one book, in
    /// reading order, on one card or in one text (Abu, 2026-12-13: the Select Ayahs bar's Share).
    let hadiths: [HadithBookData.Hadith]

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        self.book = book
        self.hadiths = [hadith]
    }

    init(book: HadithCatalogBook, hadiths: [HadithBookData.Hadith]) {
        self.book = book
        self.hadiths = hadiths
    }

    /// The first narration: the one a single share is of, and what a card of several leads with.
    private var hadith: HadithBookData.Hadith { hadiths[0] }

    /// Past this many narrations there is no card, only text, as past `ShareAyahSheet.imageAyahLimit`
    /// ayahs: a hadith runs longer than an ayah, so the limit is lower.
    static let imageHadithLimit = 10

    private var imageAllowed: Bool { hadiths.count <= Self.imageHadithLimit }

    private var oneChapter: Bool { Set(hadiths.map(\.chapterId)).count == 1 }

    // What travels with the share: persisted, and shared with Copy Hadith so the two always agree
    // (`HadithShareOptions.stored` reads the same keys). The keys are written out here, not taken
    // from `HadithShareOptions.Key`, so Scripts/check_cloud_manifest.py sees each one.
    @AppStorage("shareHadithArabic") private var includeArabic = true
    @AppStorage("shareHadithEnglish") private var includeEnglish = true
    @AppStorage("shareHadithReference") private var includeReference = true
    // There is deliberately NO narrator option (user rule, 2026-08-29): the narrator is PART of the
    // English ("my father said, then he went to the Prophet..." is often the sentence the body's
    // "He is greater than us" only makes sense after), so English on means narrator on, always,
    // exactly as the reading rows do it.
    @AppStorage("shareHadithFontFace") private var shareFontFaceRaw = ""
    // DEFAULTS to the Hadith tab's Hide Tashkeel, the way the ayah share sheet takes the Quran's. Still
    // `@AppStorage`, deliberately: the key is also read by `HadithShareOptions.stored`, which is what
    // the context menu's Copy Hadith reads. An `@AppStorage` default only applies while the key is
    // ABSENT, so this follows the global until the reader touches it here and becomes their own
    // per-share choice afterwards, and `stored` reads it through the same absent-key fallback.
    @AppStorage("shareHadithHideTashkeel") private var hideTashkeel = Settings.shared.hideHadithTashkeel
    @AppStorage("shareHadithIncludeNote") private var includeNote = false
    /// ShareAyah's `shareAyahLastActionMode`, for hadith: the sheet reopens in the mode last used.
    @AppStorage("shareHadithLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`), the hadith card's own remembered choice.
    @AppStorage("shareHadithBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue
    @AppStorage("shareHadithTags") private var includeTags = false
    @AppStorage("shareHadithChapter") private var includeChapter = false
    @AppStorage("shareHadithFullTitle") private var includeFullTitle = false
    @AppStorage("shareHadithCompiler") private var includeCompiler = false
    @AppStorage("shareHadithRelated") private var includeRelated = false
    @AppStorage("shareHadithChain") private var chainRaw = HadithShareChain.off.rawValue

    // There is deliberately NO grade option: the grading is part of the hadith, not a preference, so
    // it always travels with the share, in the text AND on the card.

    @State private var actionMode: ActionMode = .image
    @State private var generatedImage: UIImage?
    @State private var activityItems: [Any] = []
    @State private var showingActivityView = false
    /// Whether the last system share actually completed (vs. cancelled): see the activity sheet below.
    @State private var didCompleteShare = false
    @State private var didInit = false
    @State private var didFinishInitialSetup = false
    @State private var isGeneratingImage = false
    @State private var isSharing = false
    /// ShareAyah's generation guard: rapid flips overlap renders, and without this the LAST render to
    /// FINISH won, so a stale frame could land over the current choices' image.
    @State private var imageGenerationID = 0
    /// What the share says beyond the narration's own words (`HadithShareSource`): read as the sheet
    /// appears, the other books' part a moment later, off the main thread.
    @State private var source = HadithShareSource()
    private static let shareImageQueue = DispatchQueue(label: "app.shareHadith.imageGeneration", qos: .userInitiated)

    /// The share's Arabic face: the reading face until the user picks one here.
    private var shareFace: Settings.IslamArabicFace {
        Settings.IslamArabicFace(rawValue: shareFontFaceRaw) ?? settings.islamArabicFace
    }

    private var shareFaceBinding: Binding<Settings.IslamArabicFace> {
        Binding(get: { shareFace }, set: { shareFontFaceRaw = $0.rawValue })
    }

    /// Each shared narration's note, by its number in the book.
    private var notes: [Int: String] { Self.notes(book: book, hadiths: hadiths) }

    static func notes(book: HadithCatalogBook, hadiths: [HadithBookData.Hadith]) -> [Int: String] {
        Dictionary(hadiths.compactMap { hadith in
            HadithStore.shared.note(slug: book.slug, idInBook: hadith.idInBook).map { (hadith.idInBook, $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    private var options: HadithShareOptions {
        HadithShareOptions(
            arabic: includeArabic, english: includeEnglish, reference: includeReference, note: includeNote,
            hideTashkeel: hideTashkeel, tags: includeTags, chapter: includeChapter, fullTitle: includeFullTitle,
            compiler: includeCompiler, related: includeRelated,
            // A choice saved before the one switch ("own") is on.
            chain: (HadithShareChain(rawValue: chainRaw) ?? .off) == .off ? .off : .all
        )
        .fitted(count: hadiths.count, oneChapter: oneChapter)
        .within(arabic: parts.arabic, english: parts.english)
    }

    /// The words as the sheet shares them: the sheet's own source, so the preview shows the similar
    /// narrations and the tree as soon as they are read.
    private var composed: String {
        HadithShareText.compose(book: book, hadiths: hadiths, options: options, source: source, notes: notes)
    }

    /// The sheet's title: the reference, and for several the numbers while they fit, else the count.
    private var title: String {
        guard hadiths.count > 1 else { return book.displayReference(hadith.displayNumber) }
        return hadiths.count <= 3
            ? book.displayReference(hadiths.map(\.displayNumber).joined(separator: ", "))
            : String(localized: "\(hadiths.count) Hadiths")
    }

    /// The link's own title: the one hadith it opens, though several are selected (`shareLink`).
    private var linkTitle: String { book.displayReference(hadith.displayNumber) }

    /// Which parts any shared narration has: what the chips and the options can offer.
    private var parts: (arabic: Bool, english: Bool) {
        var arabic = false, english = false
        for hadith in hadiths {
            let text = hadith.allText
            arabic = arabic || !text.arabic.isEmpty
            english = english || !text.text.isEmpty || !text.narrator.isEmpty
            if arabic && english { break }
        }
        return (arabic, english)
    }

    private var composedAttributedText: AttributedString {
        var text = AttributedString(composed)
        guard settings.highlightAllahNamesHadith else { return text }
        let plain = composed
        for range in ShareAllahInk.nsRanges(in: plain) {
            if let swiftRange = Range(range, in: plain), let attributed = Range(swiftRange, in: text) {
                text[attributed].foregroundColor = .red
            }
        }
        return text
    }

    /// The unified hadith text composition, honoring the persisted choices: used by the context
    /// menus' Copy Hadith, so copy and share always produce the same thing. `shelf` false leaves out
    /// what names narrations in other books (the similar list, the tree): a whole chapter copied at
    /// once would open the shelf for every row.
    static func composedText(book: HadithCatalogBook, hadith: HadithBookData.Hadith, shelf: Bool = true) -> String {
        let options = HadithShareOptions.stored
        var source = HadithShareLoader.immediate(book: book, hadith: hadith, options: options)
        if shelf { HadithShareLoader.shelfNow(book: book, hadith: hadith, options: options, into: &source) }
        let note = options.note ? HadithStore.shared.note(slug: book.slug, idInBook: hadith.idInBook) : nil
        return HadithShareText.compose(book: book, hadith: hadith, options: options, source: source, note: note)
    }

    /// Whether the sheet opens at full height. It does when it opens on the card, which is drawn at
    /// its real size and needs the room; Text and Link fit the medium detent.
    static func opensLarge(hadithCount: Int = 1) -> Bool {
        // A selection past the image limit opens on Text, which fits the medium detent.
        guard hadithCount <= imageHadithLimit else { return false }
        let raw = UserDefaults.standard.string(forKey: "shareHadithLastActionMode") ?? ActionMode.image.rawValue
        return ActionMode.restored(raw) == .image
    }

    /// How many of the three parts are on: the last one standing can't be turned off (an empty share is nothing).
    private var enabledPartCount: Int {
        let parts = self.parts, options = self.options
        return [options.reference,
                options.arabic && parts.arabic,
                options.english && parts.english].filter { $0 }.count
    }

    var body: some View {
        let parts = self.parts
        let title = self.title

        SheetNavigationContainer {
            VStack(spacing: 0) {
                // What is being made comes first, the picture, the words or a link; the preview and
                // the choices under it follow. Past `imageHadithLimit` narrations there is no card.
                Picker("Action Mode", selection: $actionMode) {
                    if imageAllowed { Text("Image").tag(ActionMode.image) }
                    Text("Text").tag(ActionMode.text)
                    Text("Link").tag(ActionMode.link)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)

                // The preview takes every point the controls leave it.
                GeometryReader { slot in
                    ZStack {
                        switch actionMode {
                        case .link:
                            ShareLinkPreview(title: linkTitle, link: shareLink)
                        case .image:
                            if let img = generatedImage {
                                // The PREVIOUS image stays on screen while a regeneration runs (it is
                                // never nilled mid-flight), dimmed slightly so the swap reads as an update.
                                ShareCardPreview(image: img, slot: slot.size, dimmed: isGeneratingImage) {
                                    ShareCopyMenu(text: composed, image: img)
                                }
                            } else {
                                // First render only.
                                LoadingStateView(message: nil, symbol: "photo", size: .page)
                            }
                        case .text:
                            // With the English in it the preview reads left to right in the Arabic
                            // interface too, as the shared text does; Arabic alone follows the interface.
                            ShareTextPreview(text: composedAttributedText, slot: slot.size,
                                             leftToRight: options.english && parts.english) {
                                ShareCopyMenu(text: composed, image: generatedImage)
                            }
                        }
                    }
                    .frame(width: slot.size.width, height: slot.size.height)
                }
                .scaleEffect(isSharing ? 0.98 : 1)
                .animation(.easeInOut(duration: 0.2), value: actionMode)
                .animation(.easeInOut, value: isSharing)

                // The card's design and what goes on it (or into the text); a link carries neither.
                // What shapes the Arabic rather than choosing what is shared (the face, the tashkeel
                // switch) is in the toolbar menu: `optionsMenu`.
                if actionMode != .link {
                    VStack(spacing: 12) {
                        if actionMode == .image { ShareStyleRow(selection: $storedBackdrop) }
                        includeRow(parts)
                    }
                    .padding(.top, 10)
                }

                if !imageAllowed {
                    // Past `imageHadithLimit` there is no card, and the sheet says why instead of greying
                    // a segment (the ayah sheet's words).
                    Text("Image cards are for up to \(Self.imageHadithLimit) hadiths; a longer selection shares as text.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                }

                ShareSheetActions(isSharing: isSharing, copy: performCopyOrGenerate, share: performShareOrGenerate)
                    .sheet(isPresented: $showingActivityView) {
                        // didCompleteShare gates the auto-dismiss below: cancelling the system sheet
                        // must not throw away the configured preview.
                        if #available(iOS 16.0, *) {
                            ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                                .presentationDetents([.medium])
                        } else {
                            ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                        }
                    }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // The options only shape the Arabic: nothing to offer without it, or for a link.
                    if options.arabic, parts.arabic, actionMode != .link {
                        optionsMenu
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            // Full-size before the wash so the background always covers the whole sheet.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accentWashedBackground()
        }
        // Switched to the card in a sheet that opened at the medium detent (on Text): the card is
        // drawn at its real size, so the sheet rises to show it.
        .sheetPrefersLarge(didFinishInitialSetup && actionMode == .image && imageAllowed)
        .accentColor(settings.accentColor.color)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            source = HadithShareLoader.immediate(book: book, hadith: hadith, others: hadiths)

            withAnimation {
                actionMode = imageAllowed ? ActionMode.restored(storedActionModeRaw) : .text
                if imageAllowed { generatePreviewImage() }
            }

            DispatchQueue.main.async {
                didFinishInitialSetup = true
            }
        }
        .task {
            // The similar narrations and the tree name rows of other books: read once, off the main
            // thread, and drawn when they arrive if the share asks for them.
            // Several narrations carry nothing from the shelf (`HadithShareOptions.fitted`).
            guard !source.shelfLoaded, hadiths.count == 1 else { return }
            let start = HadithShareLoader.immediate(book: book, hadith: hadith)
            guard start.hasRelated || start.treeSummary != nil else { return }
            let filled = await HadithShareLoader.shelf(book: book, hadith: hadith, into: start)
            source = filled
            if includeRelated || options.chain(for: filled) == .all { generatePreviewImage() }
        }
        // Every trigger below is gated on didFinishInitialSetup, the ayah sheet's rule: onAppear already
        // renders once explicitly, and its own state seeding used to echo through as a second, discarded render.
        .onChange(of: options) { _ in regenerate() }
        .onChange(of: shareFontFaceRaw) { _ in regenerate() }
        .onChange(of: storedBackdrop) { _ in
            guard didFinishInitialSetup else { return }
            generatePreviewImage()
        }
        .onChange(of: actionMode) { newValue in
            if didFinishInitialSetup { settings.hapticFeedback() }
            // A link is a one-off, never the mode the sheet reopens in (`ActionMode.restored`), and a
            // selection forced to text by its length does not change what the next share opens in.
            if imageAllowed, newValue != .link { storedActionModeRaw = newValue.rawValue }
            if newValue == .image && generatedImage == nil { generatePreviewImage() }
        }
        .onChange(of: showingActivityView) { open in
            // Close the whole sheet only after a COMPLETED share. On cancel, stay put with the
            // configured preview intact.
            if !open && didCompleteShare {
                // A finished share with the sheet on its way out: a natural break for the review
                // prompt (AppReview.swift). `ActivityView` has already counted the share itself.
                AppReviewManager.shared.notePause()
                presentationMode.wrappedValue.dismiss()
            }
        }
    }

    private func regenerate() {
        guard didFinishInitialSetup else { return }
        settings.hapticFeedback()
        generatePreviewImage()
    }

    // MARK: What goes on the card

    /// What goes on the card or into the text, one chip each: on is the filled chip. The narration's
    /// own parts are chips; what says more about it (its tags, where it is from, the similar
    /// narrations) is behind More, and the chain behind Chain, each a menu that stays open while its
    /// switches are flipped. They were three switch rows, and none of the rest was offered at all.
    private func includeRow(_ parts: (arabic: Bool, english: Bool)) -> some View {
        let options = self.options
        // A script that stands in for the one left on (`HadithShareOptions.within`) is not the reader's to turn off.
        return CenteredChipFlow(spacing: 8) {
            if parts.arabic {
                ShareIncludeChip("Arabic", isOn: options.arabic,
                                 locked: enabledPartCount == 1 || options.arabic != includeArabic) { includeArabic = $0 }
            }
            // English carries its narrator line (no separate switch: see the include flags).
            if parts.english {
                ShareIncludeChip("English", isOn: options.english,
                                 locked: enabledPartCount == 1 || options.english != includeEnglish) { includeEnglish = $0 }
            }
            ShareIncludeChip("Reference", isOn: includeReference, locked: enabledPartCount == 1) { includeReference = $0 }
            moreChip
            // Each narration's chain is its own: one share of several draws none.
            if hadiths.count == 1, source.chain != nil || source.treeSummary != nil { chainChip }
            if !notes.isEmpty {
                ShareIncludeChip("Note", isOn: includeNote) { includeNote = $0 }
            }
        }
        .padding(.horizontal, 16)
    }

    /// More about the narration: its tags, its chapter, its book's full title, its compiler and the
    /// narrations like it. Filled while any of them is on.
    private var moreChip: some View {
        Menu {
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            // A share of several carries no one narration's tags or similar narrations, and names a
            // chapter only when they share one (`HadithShareOptions.fitted`).
            if hadiths.count == 1, !source.tags.isEmpty {
                Toggle(isOn: $includeTags.animation(.easeInOut)) { Label("Tags", systemImage: "tag") }
                    .toggleStyle(.automatic)
            }
            if source.hasChapter, oneChapter {
                Toggle(isOn: $includeChapter.animation(.easeInOut)) { Label("Chapter", systemImage: "list.bullet.rectangle") }
                    .toggleStyle(.automatic)
            }
            Toggle(isOn: $includeFullTitle.animation(.easeInOut)) { Label("Full Title", systemImage: "text.book.closed") }
                .toggleStyle(.automatic)
            Toggle(isOn: $includeCompiler.animation(.easeInOut)) { Label("Compiler", systemImage: "person.text.rectangle") }
                .toggleStyle(.automatic)
            if hadiths.count == 1, source.hasRelated {
                Toggle(isOn: $includeRelated.animation(.easeInOut)) { Label("Similar Hadiths", systemImage: "doc.text.magnifyingglass") }
                    .toggleStyle(.automatic)
            }
        } label: {
            ShareIncludeChipLabel(title: "More", isOn: moreIsOn, isMenu: true)
        }
        .fixedMenuOrder()
        .modifier(ShareMenuStaysOpen())
    }

    private var moreIsOn: Bool {
        let fitted = options
        return (fitted.tags && !source.tags.isEmpty) || (fitted.chapter && source.hasChapter) || fitted.fullTitle || fitted.compiler
            || (fitted.related && source.hasRelated)
    }

    /// The chain, one switch (Abu, 2026-12-01: "only have one chain of narration type of sharing"):
    /// the tree with this narration's road down the middle, or its own chain where it has no tree.
    /// Remembered from share to share: each hadith's chain is its own.
    private var chainChip: some View {
        ShareIncludeChip("Chain", isOn: options.chain(for: source) != .off) { on in
            withAnimation(.easeInOut) { chainRaw = on ? HadithShareChain.all.rawValue : HadithShareChain.off.rawValue }
        }
    }

    /// What shapes the Arabic on the card, as the toolbar options menu (Design Grammar 6, the ayah
    /// share sheet's layout): the face in image mode, and the tashkeel switch.
    private var optionsMenu: some View {
        Menu {
            if actionMode == .image {
                // The face is a property of the drawn card, not of the text.
                ArabicFaceMenuRows(
                    uthmani: String(localized: "Uthmani"), indopak: String(localized: "IndoPak"),
                    hijazi: String(localized: "Hijazi"), kufi: String(localized: "Kufi"),
                    selection: shareFaceBinding.wrappedValue
                ) { shareFaceBinding.wrappedValue = $0 }
            }
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            Toggle(isOn: $hideTashkeel) {
                Label("Hide Tashkeel and Signs", systemImage: "textformat")
            }
            .toggleStyle(.automatic)
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Share options")
    }

    // MARK: Copy and share

    private func animateShare(completion: @escaping () -> Void) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
            isSharing = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            completion()

            withAnimation(.easeOut(duration: 0.18)) {
                isSharing = false
            }
        }
    }

    private func presentShareSheet(with items: [Any]) {
        animateShare {
            didCompleteShare = false
            activityItems = items
            showingActivityView = true
        }
    }

    private func performCopyOrGenerate() {
        settings.hapticFeedback()
        // Copying a hadith to take somewhere else is a small win for the review prompt
        // (AppReview.swift), and with this sheet about to close, a moment it may ask at.
        AppReviewManager.shared.celebrate(.small)
        switch actionMode {
        case .link:
            AppClipboard.copy(shareLink.url.absoluteString)
            presentationMode.wrappedValue.dismiss()
        case .text:
            AppClipboard.copy(composed)
            presentationMode.wrappedValue.dismiss()
        case .image:
            // Not while a render is in flight: the image on screen then predates the last choice.
            if !isGeneratingImage, let img = generatedImage {
                AppClipboard.copy(img)
                presentationMode.wrappedValue.dismiss()
            } else {
                generatePreviewImage { img in
                    AppClipboard.copy(img)
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
    }

    private func performShareOrGenerate() {
        switch actionMode {
        case .link:
            presentShareSheet(with: [AppLinkShareItem(link: shareLink, title: linkTitle)])
        case .text:
            presentShareSheet(with: [composed])
        case .image:
            if !isGeneratingImage, let img = generatedImage {
                presentShareSheet(with: [img])
            } else {
                generatePreviewImage { img in
                    presentShareSheet(with: [img])
                }
            }
        }
    }

    /// The Link mode's link (AppLink.swift): the hadith by the number printed beside it, checked
    /// against the book so the link leads back to this row and no other. Of several, the first, as
    /// the ayah sheet links a selection's first ayah.
    private var shareLink: AppLink {
        AppLink.hadith(hadith, in: book, data: HadithStore.shared.book(book))
    }

    // MARK: Card rendering

    private func renderInput() -> HadithShareCard.Input {
        Self.cardInput(book: book, hadiths: hadiths, options: options, source: source, notes: notes,
                       face: shareFace, backdrop: ShareBackdrop(rawValue: storedBackdrop) ?? .classic)
    }

    /// What the card is drawn from, the sheet's and Copy Hadith's alike: captured on the main actor.
    static func cardInput(book: HadithCatalogBook, hadiths: [HadithBookData.Hadith], options: HadithShareOptions,
                          source: HadithShareSource, notes: [Int: String], face: Settings.IslamArabicFace,
                          backdrop: ShareBackdrop) -> HadithShareCard.Input {
        let settings = Settings.shared
        // Hide Tashkeel, the Share Ayah option's twin: strip the diacritics for a cleaner card.
        let items: [HadithShareCard.Item] = hadiths.map { hadith in
            let text = hadith.allText
            return HadithShareCard.Item(
                number: hadith.displayNumber,
                arabic: HadithTashkeel.pictured(text.arabic, hideTashkeel: options.hideTashkeel),
                narrator: text.narrator,
                english: text.text,
                // No choice: the grading always travels with the share.
                grades: hadith.grades,
                note: notes[hadith.idInBook]
            )
        }
        let first = items[0]
        // The KFGQPC faces DROP contextual shaping past a length cliff (every letter renders isolated),
        // so the longest narrations fall back to the system face on the card too, the live rows' rule,
        // see `arabicShapingCharacterLimit`. "Basic" is a sentinel with no real UIFont, and lands on the
        // rounded-system fallback in the composer.
        let longest = items.map(\.arabic.count).max() ?? 0
        let usesCustomFace = face != .basic && longest < Settings.arabicShapingCharacterLimit
        return HadithShareCard.Input(
            book: book,
            idInBook: hadiths[0].idInBook,
            number: first.number,
            arabic: first.arabic,
            narrator: first.narrator,
            english: first.english,
            grades: first.grades,
            note: first.note,
            options: options,
            source: source,
            backdrop: backdrop,
            arabicFontName: usesCustomFace ? face.fontName : Settings.systemArabicFontName,
            accent: settings.accentColor.color.uiColor,
            highlightAllahNames: settings.highlightAllahNamesHadith,
            // Clamped to a phone-like measure, exactly like the ayah card: on iPad/Mac the SCREEN is
            // 800-1400pt wide even when the window is narrow, and a card laid out that wide reads terribly.
            screenWidth: min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth),
            more: Array(items.dropFirst())
        )
    }

    /// Copy Hadith, from a row's menu or swipe and from the Select Hadiths bar: what Share last made,
    /// the card or the words, as Copy Ayah follows Share Ayah (Abu, 2026-12-13: "consistency between
    /// Quran and Hadith"). The sheet's remembered choices shape either; past `imageHadithLimit`
    /// narrations, or after a share of text, it copies the words. It copied the words alone until then.
    static func copyToPasteboard(book: HadithCatalogBook, hadiths: [HadithBookData.Hadith]) {
        guard let first = hadiths.first else { return }
        let defaults = UserDefaults.standard
        let options = HadithShareOptions.stored
            .fitted(count: hadiths.count, oneChapter: Set(hadiths.map(\.chapterId)).count == 1)
        var source = HadithShareLoader.immediate(book: book, hadith: first, options: options, others: hadiths)
        if hadiths.count == 1 { HadithShareLoader.shelfNow(book: book, hadith: first, options: options, into: &source) }
        let notes = options.note ? notes(book: book, hadiths: hadiths) : [:]
        let remembered = ActionMode.restored(defaults.string(forKey: HadithShareOptions.Key.actionMode) ?? ActionMode.image.rawValue)
        guard remembered == .image, hadiths.count <= imageHadithLimit else {
            AppClipboard.copy(HadithShareText.compose(book: book, hadiths: hadiths, options: options, source: source, notes: notes), countsForReview: true)
            return
        }
        let face = Settings.IslamArabicFace(rawValue: defaults.string(forKey: HadithShareOptions.Key.fontFace) ?? "")
            ?? Settings.shared.islamArabicFace
        let backdrop = ShareBackdrop(rawValue: defaults.string(forKey: HadithShareOptions.Key.backdrop) ?? "") ?? .classic
        let input = cardInput(book: book, hadiths: hadiths, options: options, source: source, notes: notes,
                              face: face, backdrop: backdrop)
        shareImageQueue.async {
            let image: UIImage = autoreleasepool { HadithShareCard.compose(input) }
            DispatchQueue.main.async {
                AppClipboard.copy(image, countsForReview: true)
            }
        }
    }

    /// Renders off the main thread on a serial queue, ShareAyah's way, so a choice never hitches the sheet.
    private func generatePreviewImage(completion: @escaping (UIImage) -> Void = { _ in }) {
        // A selection past the image limit is text only (see `imageAllowed`); nothing to draw.
        guard imageAllowed else { return }
        let input = renderInput()
        let generationID = imageGenerationID + 1
        imageGenerationID = generationID
        // The previous image deliberately STAYS visible (dimmed via isGeneratingImage) while this render
        // runs: nilling it here would collapse the preview and make the sheet jump.
        isGeneratingImage = true
        Self.shareImageQueue.async {
            // Superseded before we even started drawing? Skip the render entirely instead of drawing an
            // image only to discard it. main.sync is deadlock-free here: nothing on the main thread ever
            // blocks on this queue.
            let stillCurrent = DispatchQueue.main.sync { self.imageGenerationID == generationID }
            guard stillCurrent else { return }

            let img: UIImage = autoreleasepool { HadithShareCard.compose(input) }
            DispatchQueue.main.async {
                guard self.imageGenerationID == generationID else { return }
                // Scoped to the image swap only: an unscoped withAnimation animates the whole sheet's
                // layout and amplifies the jump.
                withAnimation(.easeInOut(duration: 0.15)) {
                    self.generatedImage = img
                    self.isGeneratingImage = false
                }
                if self.actionMode == .image {
                    self.activityItems = [img]
                }
                completion(img)
            }
        }
    }
}

#if DEBUG
extension HadithShareSheet {
    /// "-shareHadithGallery <tag> [-shareHadithSample slug:id]": the narration's card on every design
    /// and with each of the choices the sheet offers, one PNG each in
    /// Documents/sharecards/<tag>/ (read them with `simctl get_app_container <udid> <bid> data`),
    /// then "SHARE HADITH GALLERY <folder>" in the log. Headless verification only.
    @MainActor
    static func debugRenderGallery(tag: String, sample: String) {
        let parts = sample.split(separator: ":")
        guard parts.count == 2, let idInBook = Int(parts[1]), let book = HadithCatalogBook.bySlug[String(parts[0])],
              let data = HadithStore.shared.book(book), let hadith = data.hadith(numbered: idInBook) else {
            NSLog("SHARE HADITH GALLERY no such hadith %@", sample)
            return
        }
        let settings = Settings.shared
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("sharecards/\(tag)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var everything = HadithShareOptions()
        everything.tags = true
        everything.chapter = true
        everything.fullTitle = true
        everything.compiler = true
        everything.related = true
        everything.chain = .all
        var source = HadithShareLoader.immediate(book: book, hadith: hadith)
        HadithShareLoader.shelfNow(book: book, hadith: hadith, options: everything, into: &source)

        let text = hadith.allText
        let face = settings.islamArabicFace
        let usesCustomFace = face != .basic && text.arabic.count < Settings.arabicShapingCharacterLimit
        func card(_ options: HadithShareOptions, _ backdrop: ShareBackdrop) -> UIImage {
            HadithShareCard.compose(HadithShareCard.Input(
                book: book, idInBook: hadith.idInBook, number: hadith.displayNumber,
                arabic: HadithTashkeel.pictured(text.arabic, hideTashkeel: options.hideTashkeel),
                narrator: text.narrator, english: text.text, grades: hadith.grades, note: nil,
                options: options, source: source, backdrop: backdrop,
                arabicFontName: usesCustomFace ? face.fontName : Settings.systemArabicFontName,
                accent: settings.accentColor.color.uiColor, highlightAllahNames: settings.highlightAllahNamesHadith,
                screenWidth: 402))
        }
        func write(_ name: String, _ options: HadithShareOptions, _ backdrops: [ShareBackdrop] = ShareBackdrop.allCases) {
            for backdrop in backdrops {
                try? card(options, backdrop).pngData()?.write(to: folder.appendingPathComponent("\(name)-\(backdrop.rawValue).png"))
            }
        }
        let slug = sample.replacingOccurrences(of: ":", with: "-")
        write("\(slug)-plain", HadithShareOptions())
        var details = HadithShareOptions()
        details.tags = true
        details.chapter = true
        details.fullTitle = true
        details.compiler = true
        details.related = true
        write("\(slug)-details", details)
        var english = HadithShareOptions()
        english.arabic = false
        write("\(slug)-english", english, [.classic, .editorial])
        var arabic = HadithShareOptions()
        arabic.english = false
        arabic.chapter = true
        arabic.compiler = true
        write("\(slug)-arabic", arabic, [.classic, .frosted])
        // The one chain: the tree with this narration's road down the middle, or its own chain.
        var chain = HadithShareOptions()
        chain.chain = .all
        write("\(slug)-chain", chain)
        // Its own chain alone, as a narration with no tree shares it.
        var own = HadithShareOptions()
        own.chain = .own
        write("\(slug)-own", own, [.classic])
        let words = HadithShareText.compose(book: book, hadith: hadith, options: everything, source: source, note: nil)
        try? words.write(to: folder.appendingPathComponent("\(slug)-text.txt"), atomically: true, encoding: .utf8)
        NSLog("SHARE HADITH GALLERY %@", folder.path)
    }
}
#endif
#endif
