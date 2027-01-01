import XCTest
@testable import iPhone

/// Shared links (`AppLink`, iPhone/Helpers/System/AppLink.swift): the grammar round-trips, anything
/// outside it is refused, every hadith's link leads back to that hadith, every article has a key of
/// its own, and the website's association file and the entitlement name the host the app builds
/// links on.
@MainActor
final class AppLinkTests: XCTestCase {

    private static let samples: [AppLink] = [
        .tab("settings"), .tab("qibla"),
        .surah(1), .surah(114), .ayah(surah: 2, ayah: 255), .ayah(surah: 114, ayah: 6),
        .ayahRange(surah: 2, from: 255, to: 257), .ayahRange(surah: 1, from: 1, to: 7),
        .hadithBook(slug: "bukhari"), .hadithBook(slug: "aladab_almufrad"),
        .hadithChapter(slug: "bukhari", chapter: 11), .hadithChapter(slug: "muslim", chapter: 1),
        .hadith(slug: "bukhari", reference: "1"), .hadith(slug: "muslim", reference: "8a"),
        .hadith(slug: "muslim", reference: "1211aa"), .hadith(slug: "muslim", reference: "intro-9"),
        .hadith(slug: "bulugh_almaram", reference: "3:12"), .hadith(slug: "tirmidhi", reference: "id-3033"),
        .article("pillars.shahadah"), .article("guides.evil-eye"),
        .sunnah("waking-praise"), .prophecy("byzantines"), .prophetMiracle("nuh-ark"), .miracle("big_bang_crunch"),
        .name(1), .name(99),
        .resource("zakahCalculator"),
        .tajweed("sukoon"), .tajweed("hamzatul-wasl"),
        .lesson("sukoon"), .lesson("madd-letters"),
        .grammar("verb-forms"), .grammar("idaafah"),
        .tafsir(surah: 2, ayah: 255), .translations(surah: 1, ayah: 5), .qiraah(surah: 112, ayah: 1),
        .explanation(slug: "bukhari", reference: "1"), .explanation(slug: "muslim", reference: "8a"),
        .encyclopedia("5907"),
        .dua("hisn-12"), .dua("allahumma-inni-as-aluka-al-afiyah"), .dhikr(1), .dhikr(26),
        .letter(1), .letter(28), .letter(46), .arabicTopic("tashkeel"), .arabicTopic("defaultTashkeel"),
    ]

    // MARK: The grammar

    func testEveryLinkRoundTripsThroughTheSharedAddress() throws {
        for link in Self.samples {
            let url = link.url
            XCTAssertEqual(url.scheme, "https", url.absoluteString)
            XCTAssertEqual(url.host, AppIdentifiers.linkHost, url.absoluteString)
            XCTAssertEqual(AppLink(url: url), link, url.absoluteString)
        }
    }

    func testEveryLinkRoundTripsThroughTheAppScheme() throws {
        for link in Self.samples {
            let url = try XCTUnwrap(link.schemeURL)
            XCTAssertEqual(url.scheme, AppIdentifiers.linkScheme)
            XCTAssertEqual(AppLink(url: url), link, url.absoluteString)
        }
    }

    /// The address is what a person reads in a chat: the pair stays legible, nothing percent-encoded.
    func testTheSharedAddressReadsPlainly() {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        XCTAssertEqual(AppLink.ayah(surah: 2, ayah: 255).url.absoluteString, base + "?quran=2:255")
        XCTAssertEqual(AppLink.hadith(slug: "muslim", reference: "8a").url.absoluteString, base + "?hadith=muslim:8a")
        XCTAssertEqual(AppLink.article("pillars.shahadah").url.absoluteString, base + "?article=pillars.shahadah")
    }

    /// A run of ayahs and a chapter carry the older link first and a second pair that narrows it, so
    /// a build from before them still opens the first ayah, or the book.
    func testRunsAndChaptersKeepTheOlderLinkFirst() throws {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        let run = AppLink.ayahRange(surah: 2, from: 255, to: 257)
        XCTAssertEqual(run.url.absoluteString, base + "?quran=2:255&to=257")
        XCTAssertEqual(run.schemeURL?.absoluteString, "\(AppIdentifiers.linkScheme)://open?quran=2:255&to=257")
        let chapter = AppLink.hadithChapter(slug: "bukhari", chapter: 11)
        XCTAssertEqual(chapter.url.absoluteString, base + "?hadith=bukhari&chapter=11")

        // What an older build reads: the first pair alone.
        let first = try XCTUnwrap(URLComponents(url: run.url, resolvingAgainstBaseURL: false)?.queryItems?.first)
        XCTAssertEqual(AppLink(key: first.name, value: first.value ?? ""), .ayah(surah: 2, ayah: 255))
        let book = try XCTUnwrap(URLComponents(url: chapter.url, resolvingAgainstBaseURL: false)?.queryItems?.first)
        XCTAssertEqual(AppLink(key: book.name, value: book.value ?? ""), .hadithBook(slug: "bukhari"))
    }

    func testRunsAndChaptersReadEveryWayTheyArrive() {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        let cases: [(String, AppLink)] = [
            (base + "?quran=2:255-257", .ayahRange(surah: 2, from: 255, to: 257)),
            (base + "?quran=2:257&to=255", .ayahRange(surah: 2, from: 255, to: 257)),
            (base + "?quran=2:255&to=255", .ayah(surah: 2, ayah: 255)),
            (base + "?TO=257&quran=2:255", .ayahRange(surah: 2, from: 255, to: 257)),
            (base + "?quran=2:255&to=999", .ayah(surah: 2, ayah: 255)),
            (base + "?quran=2&to=5", .surah(2)),
            (base + "quran/2/255-257", .ayahRange(surah: 2, from: 255, to: 257)),
            (base + "?hadith=bukhari:ch-11", .hadithChapter(slug: "bukhari", chapter: 11)),
            (base + "?hadith=bukhari&chapter=0", .hadithBook(slug: "bukhari")),
            (base + "?hadith=bukhari:1&chapter=11", .hadith(slug: "bukhari", reference: "1")),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(AppLink(url: URL(string: text)!), expected, text)
        }
        XCTAssertNil(AppLink(url: URL(string: base + "?quran=2:255-0")!))
        XCTAssertNil(AppLink(url: URL(string: base + "?hadith=bukhari:ch-")!))
    }

    /// The ayah widgets' older form is the same grammar, read as a path.
    func testTheWidgetFormStillOpensItsAyah() {
        XCTAssertEqual(AppLink(url: URL(string: "alislam://ayah/2/255")!), .ayah(surah: 2, ayah: 255))
        XCTAssertEqual(AppLink(url: URL(string: "ALISLAM://AYAH/36/9")!), .ayah(surah: 36, ayah: 9))
        for (surah, ayah) in [(1, 1), (2, 255), (114, 6)] {
            let url = QuranDeepLink.ayah(surah: surah, ayah: ayah)!
            XCTAssertEqual(AppLink(url: url), .ayah(surah: surah, ayah: ayah))
        }
    }

    /// A prayer widget's tap: the prayer times themselves, so the Adhan tab closes a page left open over them.
    func testAPrayerWidgetsTapAsksForThePrayerTimes() {
        let navigation = AppNavigation.shared
        defer { navigation.pendingAdhan = nil; navigation.pendingTab = nil }
        navigation.pendingTab = nil
        XCTAssertEqual(AppLink(url: URL(string: "\(AppIdentifiers.linkScheme)://open?tab=adhan")!), .tab("adhan"))
        AppLinkRouter.open(.tab("adhan"))
        XCTAssertEqual(navigation.pendingAdhan, .tab)
        XCTAssertNil(navigation.pendingTab)
        XCTAssertEqual(AppLink(url: URL(string: "\(AppIdentifiers.linkScheme)://open?name=7")!), .name(7))
    }

    func testPathAndFragmentFormsReadTheSame() {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        let cases: [(String, AppLink)] = [
            (base + "quran/2/255", .ayah(surah: 2, ayah: 255)),
            (base + "quran/2", .surah(2)),
            (base + "hadith/muslim/8a", .hadith(slug: "muslim", reference: "8a")),
            (base + "hadith/nasai/3:12", .hadith(slug: "nasai", reference: "3:12")),
            (base + "hadith/bukhari", .hadithBook(slug: "bukhari")),
            (base + "article/pillars.shahadah", .article("pillars.shahadah")),
            (base + "#quran/2/255", .ayah(surah: 2, ayah: 255)),
            (base + "index.html?name=5", .name(5)),
            ("alislam://quran/2/255", .ayah(surah: 2, ayah: 255)),
            ("alislam://hadith/muslim/8a", .hadith(slug: "muslim", reference: "8a")),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(AppLink(url: URL(string: text)!), expected, text)
        }
    }

    /// A messenger or a tracker adds its own items; the link is the one the grammar knows.
    func testOtherQueryItemsAreSkipped() {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        XCTAssertEqual(AppLink(url: URL(string: base + "?utm_source=chat&quran=2:255&fbclid=abc")!), .ayah(surah: 2, ayah: 255))
        XCTAssertEqual(AppLink(url: URL(string: "HTTPS://\(AppIdentifiers.linkHost.uppercased())/ALISLAM/?quran=2:255")!),
                       .ayah(surah: 2, ayah: 255))
    }

    func testAnythingOutsideTheGrammarIsRefused() {
        let base = "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)"
        let refused = [
            base, base + "?", base + "?quran=", base + "?quran=0", base + "?quran=115", base + "?quran=2:0",
            base + "?quran=2:287", base + "?quran=2:255:1", base + "?quran=two", base + "?quran=00000000000002",
            base + "?name=0", base + "?name=100", base + "?name=five",
            base + "?hadith=bukhari:", base + "?hadith=bukhari:abc", base + "?hadith=bu%20khari:1",
            base + "?hadith=bukhari:1%3Cscript%3E", base + "?article=..%2F..%2Fetc", base + "?article=a%20b",
            // Arabic-Indic digits, percent-encoded as a browser would send them: a link is Western digits.
            base + "?hadith=bukhari:%D9%A1%D9%A5", base + "?quran=%D9%A2:%D9%A2%D9%A5%D9%A5", base + "?name=%D9%A5",
            base + "?tab=admin", base + "?unknown=1", base + "?islam=" + String(repeating: "a", count: 200),
            base + "?tafsir=2", base + "?tafsir=115:1", base + "?qiraah=2:287", base + "?translations=two:1",
            base + "?explanation=bukhari:", base + "?explanation=59a7", base + "?explanation=1234567890",
            base + "?lesson=a%20b",
            "https://example.com/alislam/?quran=2:255",
            "https://\(AppIdentifiers.linkHost)/other/?quran=2:255",
            "https://\(AppIdentifiers.linkHost)/?quran=2:255",
            "alislam://open", "alislam://", "alislam://ayah/2", "alislam://ayah/two/255",
            "ftp://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)?quran=2:255",
            "othersapp://open?quran=2:255",
        ]
        for text in refused {
            guard let url = URL(string: text) else { continue }
            XCTAssertNil(AppLink(url: url), text)
        }
    }

    // MARK: Hadith

    /// Every narration in every book: the link made for it leads back to the same row. The value is
    /// the number printed beside the hadith wherever that number is its own, so the `id-` form stays
    /// the exception it is meant to be.
    func testEveryHadithLinkLeadsBackToItsHadith() throws {
        var total = 0
        var byRow = 0
        for book in HadithCatalogBook.all {
            let data = try XCTUnwrap(HadithStore.shared.book(book), book.slug)
            for hadith in data.hadiths {
                let link = AppLink.hadith(hadith, in: book, data: data)
                guard case .hadith(let slug, let reference) = link else { return XCTFail("not a hadith link") }
                total += 1
                if reference.hasPrefix("id-") { byRow += 1 }
                XCTAssertEqual(slug, book.slug)
                XCTAssertEqual(AppLink(url: link.url), link, "\(book.slug) \(reference)")
                let resolved = AppLink.resolve(reference: reference, in: data)
                if resolved?.idInBook != hadith.idInBook {
                    XCTFail("\(book.slug) \(reference) opens row \(resolved.map { String($0.idInBook) } ?? "nothing"), not \(hadith.idInBook)")
                    return
                }
            }
        }
        print("APPLINK hadith links: \(total), carrying the row number: \(byRow)")
        XCTAssertGreaterThan(total, 30_000)
        // Two rows under one citation exist, but they are rare: most links carry the printed number.
        XCTAssertLessThan(Double(byRow), Double(total) * 0.01, "\(byRow) of \(total) links fell back to the row number")
    }

    func testAHadithReferenceReadsAsTheSearchReadsIt() throws {
        let muslim = try XCTUnwrap(HadithCatalogBook.bySlug["muslim"])
        let data = try XCTUnwrap(HadithStore.shared.book(muslim))
        XCTAssertEqual(AppLink.resolve(reference: "8a", in: data)?.citation, "8a")
        XCTAssertEqual(AppLink.resolve(reference: "intro-9", in: data)?.isIntroduction, true)
        XCTAssertNil(AppLink.resolve(reference: "99999", in: data))
        XCTAssertNil(AppLink.resolve(reference: "id-999999", in: data))
        // A number written in Arabic or Persian digits (a reminder set on a phone that writes them) is
        // the same hadith (2026-12-25).
        let eight = try XCTUnwrap(AppLink.resolve(reference: "8", in: data))
        XCTAssertEqual(AppLink.resolve(reference: "\u{0668}", in: data)?.idInBook, eight.idInBook)
        XCTAssertEqual(AppLink.resolve(reference: "\u{06F8}", in: data)?.idInBook, eight.idInBook)
    }

    // MARK: Articles and libraries

    func testEveryArticleHasALinkKeyOfItsOwn() {
        var seen: [String: String] = [:]
        for entry in IslamArticleCatalog.all {
            let key = entry.linkKey
            XCTAssertNil(seen[key.lowercased()], "\(entry.id) and \(seen[key.lowercased()] ?? "") share \(key)")
            seen[key.lowercased()] = entry.id
            XCTAssertEqual(AppLink(key: "article", value: key), .article(key), key)
            XCTAssertEqual(IslamArticleCatalog.entry(linkKey: key)?.id, entry.id, key)
            XCTAssertEqual(AppLink.articlePage(id: entry.id)?.link, .article(key), entry.id)
        }
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "PILLARS.SHAHADAH")?.id, "ShahadahView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "ShahadahView")?.id, "ShahadahView")
        XCTAssertNil(IslamArticleCatalog.entry(linkKey: "pillars.no-such-page"))
    }

    /// A library page's id goes into its link as written, so it has to be inside the link alphabet.
    func testEveryLibraryPageHasALink() {
        for entry in SunnahView.entries {
            XCTAssertEqual(AppLink(key: "sunnah", value: entry.id), .sunnah(entry.id), entry.id)
            XCTAssertEqual(AppLink.articlePage(id: "Sunnah-\(entry.id)")?.link, .sunnah(entry.id))
        }
        for entry in PropheciesView.entries {
            XCTAssertEqual(AppLink(key: "prophecy", value: entry.id), .prophecy(entry.id), entry.id)
            XCTAssertEqual(AppLink.articlePage(id: "Prophecy-\(entry.id)")?.link, .prophecy(entry.id))
        }
        for entry in ProphetMiraclesView.entries {
            XCTAssertEqual(AppLink(key: "sign", value: entry.id), .prophetMiracle(entry.id), entry.id)
            XCTAssertEqual(AppLink.articlePage(id: "ProphetMiracle-\(entry.id)")?.link, .prophetMiracle(entry.id))
        }
        let miracles = MiraclesStore.shared.library()?.articles ?? []
        XCTAssertFalse(miracles.isEmpty)
        for article in miracles {
            XCTAssertEqual(AppLink(key: "miracle", value: article.slug), .miracle(article.slug), article.slug)
        }
        XCTAssertNil(AppLink.articlePage(id: "NoSuchView"))
    }

    /// Every Tajweed Foundations page has a key of its own (2026-11-23), its page id leads to that key,
    /// and a key read back in any case names the same page.
    func testEveryTajweedPageHasALink() {
        var seen = Set<String>()
        for topic in TajweedTopic.allCases {
            XCTAssertTrue(seen.insert(topic.linkKey).inserted, "\(topic) shares \(topic.linkKey)")
            XCTAssertEqual(AppLink(key: "tajweed", value: topic.linkKey), .tajweed(topic.linkKey), topic.linkKey)
            XCTAssertEqual(TajweedTopic(linkKey: topic.linkKey), topic)
            XCTAssertEqual(TajweedTopic(linkKey: topic.linkKey.uppercased()), topic)
            XCTAssertEqual(TajweedTopic(linkKey: topic.rawValue), topic)
            XCTAssertEqual(AppLink.articlePage(id: topic.pageID)?.link, .tajweed(topic.linkKey), topic.pageID)
        }
        XCTAssertNil(TajweedTopic(linkKey: "no-such-page"))
        XCTAssertEqual(AppLink.tajweed("hamzatul-wasl").url.absoluteString,
                       "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)?tajweed=hamzatul-wasl")
    }

    /// Every Arabic Grammar page has a key of its own (2026-12-07), its page id leads to that key, and a
    /// key read back in any case, or the page's raw value, names the same page.
    func testEveryGrammarPageHasALink() {
        var seen = Set<String>()
        for topic in ArabicGrammarTopic.allCases {
            XCTAssertTrue(seen.insert(topic.linkKey).inserted, "\(topic) shares \(topic.linkKey)")
            XCTAssertEqual(AppLink(key: "grammar", value: topic.linkKey), .grammar(topic.linkKey), topic.linkKey)
            XCTAssertEqual(ArabicGrammarTopic(linkKey: topic.linkKey), topic)
            XCTAssertEqual(ArabicGrammarTopic(linkKey: topic.linkKey.uppercased()), topic)
            XCTAssertEqual(ArabicGrammarTopic(linkKey: topic.rawValue), topic)
            XCTAssertEqual(AppLink.articlePage(id: topic.pageID)?.link, .grammar(topic.linkKey), topic.pageID)
        }
        XCTAssertNil(ArabicGrammarTopic(linkKey: "no-such-page"))
        XCTAssertEqual(AppLink.grammar("verb-forms").url.absoluteString,
                       "https://\(AppIdentifiers.linkHost)\(AppIdentifiers.linkPath)?grammar=verb-forms")
    }

    /// Every Grammar Foundations page has a key of its own (2026-12-24), the way the course's lessons do, and
    /// the website names it.
    func testEveryGrammarFoundationHasALink() throws {
        let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Website/public/links.js")
        let website = try String(contentsOf: script, encoding: .utf8)
        let named = try XCTUnwrap(website.components(separatedBy: "var FOUNDATIONS = {").last?.components(separatedBy: "};").first)
        XCTAssertTrue(website.contains("\"foundation\""), "links.js does not know the kind")
        var seen = Set<String>()
        for topic in GrammarFoundation.allCases {
            XCTAssertTrue(seen.insert(topic.linkKey).inserted, "\(topic) shares \(topic.linkKey)")
            XCTAssertEqual(AppLink(key: "foundation", value: topic.linkKey), .foundation(topic.linkKey), topic.linkKey)
            XCTAssertEqual(GrammarFoundation(linkKey: topic.linkKey.uppercased()), topic)
            XCTAssertEqual(GrammarFoundation(linkKey: topic.rawValue), topic)
            XCTAssertEqual(AppLink.articlePage(id: topic.pageID)?.link, .foundation(topic.linkKey), topic.pageID)
            XCTAssertTrue(named.contains(topic.linkKey.contains("-") ? "\"\(topic.linkKey)\":" : "\(topic.linkKey):"),
                          "links.js has no \(topic.linkKey)")
        }
        XCTAssertNil(GrammarFoundation(linkKey: "no-such-page"))
    }

    /// The website names every grammar page a link can carry, by the same key the app writes.
    func testTheWebsiteNamesEveryGrammarPage() throws {
        let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Website/public/links.js")
        let text = try String(contentsOf: script, encoding: .utf8)
        for topic in ArabicGrammarTopic.allCases {
            let key = topic.linkKey.contains("-") ? "\"\(topic.linkKey)\":" : "\(topic.linkKey):"
            XCTAssertTrue(text.contains(key), "links.js has no \(topic.linkKey)")
        }
    }

    /// Every Tajweed Foundations page the corpus reads is in the shipped pack with prose, and a cited
    /// one reopens (the Ask AI chat's citations, Summarize with AI).
    func testEveryTajweedPageIsInTheArticleCorpus() {
        for topic in TajweedTopic.allCases {
            guard let id = topic.articleID else { continue }
            let article = IslamArticles.all.first { $0.id == id }
            XCTAssertNotNil(article, id)
            XCTAssertFalse(article?.sections.isEmpty ?? true, id)
            XCTAssertNotNil(IslamArticles.destination(for: id), id)
        }
    }

    /// Every lesson of the Tajweed Course has a link of its own that leads back to it.
    func testEveryTajweedLessonHasALink() throws {
        let course = try XCTUnwrap(TajweedLessonsStore.shared.course())
        XCTAssertFalse(course.lessons.isEmpty)
        for lesson in course.lessons {
            let page = try XCTUnwrap(AppLink.articlePage(id: IslamArticle.lessonPrefix + lesson.id), lesson.id)
            XCTAssertEqual(page.link, .lesson(lesson.id))
            XCTAssertEqual(AppLink(url: page.link.url), .lesson(lesson.id), lesson.id)
            // The AI reads the lesson's words, not an empty page.
            XCTAssertFalse(lesson.aiArticle.sections.isEmpty, lesson.id)
        }
    }

    // MARK: Citations in the prose

    /// The house style of the articles' citations reads as links to what they cite.
    func testCitationsInProseOpenWhatTheyCite() {
        func links(_ text: String) -> [AppLink] { ScriptureCitations.hits(in: text).map(\.link) }
        XCTAssertEqual(links("whoever is ill or on a journey (Quran 2:185)."), [.ayah(surah: 2, ayah: 185)])
        XCTAssertEqual(links("(Quran 52:35-36)"), [.ayah(surah: 52, ayah: 35)])
        XCTAssertEqual(links("(Quran 2:43, 110)"), [.ayah(surah: 2, ayah: 43), .ayah(surah: 2, ayah: 110)])
        XCTAssertEqual(links("(Quran 2:255; 3:18)"), [.ayah(surah: 2, ayah: 255), .ayah(surah: 3, ayah: 18)])
        XCTAssertEqual(links("(Quran 16:43, quoted above)"), [.ayah(surah: 16, ayah: 43)])
        XCTAssertEqual(links("(Quran 17:23, 24 times)"), [.ayah(surah: 17, ayah: 23)])
        XCTAssertEqual(links("(Sahih Muslim 379; Sunan Abi Dawud 499, graded hasan sahih by al-Albani)"),
                       [.hadith(slug: "muslim", reference: "379"), .hadith(slug: "abudawud", reference: "499")])
        XCTAssertEqual(links("prayer (Sahih al-Bukhari 831) and of the testimony after wudhu (Sahih Muslim 234)."),
                       [.hadith(slug: "bukhari", reference: "831"), .hadith(slug: "muslim", reference: "234")])
        XCTAssertEqual(links("(Jami` at-Tirmidhi 2516)"), [.hadith(slug: "tirmidhi", reference: "2516")])
        XCTAssertEqual(links("(Sahih Muslim 8a)"), [.hadith(slug: "muslim", reference: "8a")])
        XCTAssertEqual(links("(Sahih Muslim Introduction 9)"), [.hadith(slug: "muslim", reference: "intro-9")])
        XCTAssertEqual(links("(Sahih al-Bukhari 6306, Sahih Muslim 2705)"),
                       [.hadith(slug: "bukhari", reference: "6306"), .hadith(slug: "muslim", reference: "2705")])
        // Not citations: a year, a count, a name that is only a name.
        XCTAssertEqual(links("Imam al-Bukhari died in 870, and Ahmad 241 years before"), [])
        XCTAssertEqual(links("Muslims pray five times a day"), [])
        XCTAssertEqual(links("peace be upon him"), [])
    }

    /// A citation's link carries exactly the words that cite, so the tap target is the citation.
    func testACitationsRangeIsItsWords() {
        let text = "the tashahhud (Sahih al-Bukhari 831) and"
        let hit = ScriptureCitations.hits(in: text).first
        XCTAssertEqual(hit.map { (text as NSString).substring(with: $0.range) }, "Sahih al-Bukhari 831")
        let quran = "(Quran 2:43, 110)"
        XCTAssertEqual(ScriptureCitations.hits(in: quran).map { (quran as NSString).substring(with: $0.range) },
                       ["Quran 2:43", "110"])
    }

    /// A tafsir's bare references open their ayahs; a bracket that names another book, or numbers
    /// that are no surah and ayah, stay text.
    func testATafsirsReferencesOpenTheirAyahs() {
        let text = "stirred to life (41:39). As in [ 2:255] and (39:47,48); see (see 2:43). (Genesis 1:3) (Al-Kubra 5:12) (1:554) (115:1) (the Most Great, the Most High) 13:9. Read on"
        XCTAssertEqual(ScriptureCitations.tafsirHits(in: text).map(\.link),
                       [.ayah(surah: 41, ayah: 39), .ayah(surah: 2, ayah: 255), .ayah(surah: 39, ayah: 47),
                        .ayah(surah: 39, ayah: 48), .ayah(surah: 2, ayah: 43), .ayah(surah: 13, ayah: 9)])
    }

    // MARK: Opening an ayah or a hadith in its tab

    /// Every way into an ayah or a hadith from outside its reader says the same words and shows the
    /// tab's own symbol (`OpenInTab`), whatever kind of link it is.
    func testEveryOpenNamesTheTabItLandsOn() {
        for link in [AppLink.ayah(surah: 2, ayah: 255), .surah(18), .tafsir(surah: 2, ayah: 255),
                     .translations(surah: 1, ayah: 5), .qiraah(surah: 112, ayah: 1)] {
            XCTAssertEqual(link.openTitle, OpenInTab.quranTitle, "\(link)")
            XCTAssertEqual(link.openSystemImage, "character.book.closed.ar", "\(link)")
        }
        for link in [AppLink.hadith(slug: "bukhari", reference: "1"), .hadithBook(slug: "muslim"),
                     .explanation(slug: "bukhari", reference: "1"), .encyclopedia("5907")] {
            XCTAssertEqual(link.openTitle, OpenInTab.hadithTitle, "\(link)")
            XCTAssertEqual(link.openSystemImage, "books.vertical", "\(link)")
        }
    }

    /// Al-Islam carries both tabs, so every door is drawn here; Al-Quran (no HAS_HADITH) and
    /// Al-Adhan (neither flag) hide the doors whose tab they lack (`opensInThisApp`).
    func testEveryDoorOpensInAnAppWithBothTabs() {
        for link in [AppLink.ayah(surah: 2, ayah: 255), .surah(18), .tafsir(surah: 2, ayah: 255),
                     .hadith(slug: "bukhari", reference: "1"), .hadithBook(slug: "muslim"),
                     .explanation(slug: "bukhari", reference: "1"), .encyclopedia("5907"),
                     .article("pillars.salah"), .miracle("pharaoh"), .lesson("sukoon")] {
            XCTAssertTrue(link.opensInThisApp, "\(link)")
        }
    }

    // MARK: A quote names its surah

    /// "Quran 5:3" reads with its surah, in the interface's script; anything that is not a single
    /// real ayah is left as it was.
    func testAQuranCitationNamesItsSurah() async throws {
        await QuranData.shared.waitUntilLoaded()
        let name = try XCTUnwrap(QuranData.shared.surah(13)).nameTransliteration
        XCTAssertEqual(QuranSurahNames.naming("Quran 13:28"), "Quran \(name) 13:28")
        XCTAssertEqual(QuranSurahNames.naming("Quran 21:87; Tirmidhi 3505, sahih"),
                       "Quran \(try XCTUnwrap(QuranData.shared.surah(21)).nameTransliteration) 21:87; Tirmidhi 3505, sahih")
        // Arabic-Indic digits are digits too.
        XCTAssertTrue(QuranSurahNames.naming("القرآن ١٣:٢٨").contains("١٣:٢٨"))
        XCTAssertNotEqual(QuranSurahNames.naming("القرآن ١٣:٢٨"), "القرآن ١٣:٢٨")
        // A hadith, an ayah that does not exist, and a line already named stay as they are.
        XCTAssertEqual(QuranSurahNames.naming("Bukhari 6306"), "Bukhari 6306")
        XCTAssertEqual(QuranSurahNames.naming("Quran 1:8"), "Quran 1:8")
        XCTAssertEqual(QuranSurahNames.naming("Quran \(name) 13:28"), "Quran \(name) 13:28")

        let cited = try XCTUnwrap(QuranSurahNames.cited("Quran 2:43, 110"))
        XCTAssertEqual(cited.reference.surah, 2)
        XCTAssertEqual(cited.names.number, 2)
        XCTAssertNil(QuranSurahNames.cited("Sahih al-Bukhari 1"))
    }

    // MARK: The remembrances

    /// The Tasbih Counter keeps each preset's count by its index in the list, so the first nine
    /// never move; every dhikr has its own id and names where it comes from.
    func testTheDhikrListKeepsItsOrderAndCitesEachOne() {
        XCTAssertEqual(Array(commonDhikrItems.prefix(9)).map(\.transliteration), [
            "Subḥāna llāh", "Al-ḥamdu li-llāh", "Allāhu akbar", "Lā ilāha illā llāh", "Astaghfiru llāh",
            "Lā ḥawla wa-lā quwwata illā bi-llāh", "Subḥāna llāhi wa-bi-ḥamdihi, subḥāna llāhi l-ʿaẓīm",
            "Allāhumma ṣalli ʿalā muḥammadin wa-ʿalā āli muḥammad",
            "Lā ilāha illā llāhu waḥdahu lā sharīka lah, lahu l-mulku wa-lahu l-ḥamd, wa-huwa ʿalā kulli shayʾin qadīr",
        ])
        XCTAssertGreaterThan(commonDhikrItems.count, 20)
        XCTAssertEqual(Set(commonDhikrItems.map(\.id)).count, commonDhikrItems.count)
        XCTAssertEqual(Set(commonDhikrItems.map(\.arabicText)).count, commonDhikrItems.count)
        for dhikr in commonDhikrItems {
            XCTAssertFalse((dhikr.source ?? "").isEmpty, dhikr.transliteration)
        }
    }

    /// Every dhikr has a `dhikr=` link that names it, and every dua on the Dua page a `dua=` link
    /// that finds it again: the keys are the link grammar's, and no two duas share one unless they
    /// are the same dua.
    func testEveryDuaAndDhikrHasALinkThatFindsIt() {
        for (index, dhikr) in commonDhikrItems.enumerated() {
            XCTAssertEqual(dhikr.linkNumber, index + 1, dhikr.transliteration)
            let link = AppLink.dhikr(index + 1)
            XCTAssertEqual(AppLink(url: link.url), link)
        }
        var seen: [String: DuaItem] = [:]
        for item in DuaLibrary.authored.flatMap(\.items) {
            guard let key = item.linkKey else {
                XCTFail("no link key: \(item.id)")
                continue
            }
            XCTAssertLessThanOrEqual(key.count, 48, key)
            let link = AppLink.dua(key)
            XCTAssertEqual(AppLink(url: link.url), link, key)
            if let other = seen[key] {
                XCTAssertEqual(other.transliteration, item.transliteration, "two duas share \(key)")
            }
            seen[key] = item
            XCTAssertEqual(DuaLinks.dua(key, in: DuaLibrary.shared)?.item.transliteration, item.transliteration, key)
            XCTAssertEqual(item.resolved().linkKey, key, "a dua is shared by the same key once its words are read")
        }
        XCTAssertEqual(DuaItem.linkSlug("Rabbana aatina fid-dunya hasanatan"), "rabbana-aatina-fid-dunya-hasanatan")
        XCTAssertEqual(DuaItem.linkSlug("A‘oodhu bikalimaatillahit-taammaati"), "aoodhu-bikalimaatillahit-taammaati")
        XCTAssertNil(AppLink(key: "dhikr", value: "0"))
        XCTAssertNil(AppLink(key: "dua", value: "two words"))
    }

    /// Every letter's `letter=` link finds that letter again, and the numbers are the ones the page
    /// counts by ("LETTER 2 OF 28"): alif 1, baa 2, yaa 28. The tables are only appended to; a letter
    /// slipped in among them would send every older link to its neighbour.
    func testEveryLetterHasALinkThatFindsIt() {
        XCTAssertEqual(LetterData.linked(1)?.letter, "\u{0627}")
        XCTAssertEqual(LetterData.linked(2)?.letter, "\u{0628}")
        XCTAssertEqual(LetterData.linked(28)?.letter, "\u{064A}")
        for (index, letter) in standardArabicLetters.enumerated() {
            XCTAssertEqual(letter.id, index + 1, letter.transliteration)
        }
        var seen = Set<Int>()
        for letter in LetterData.everyLetter {
            XCTAssertTrue(seen.insert(letter.id).inserted, "two letters share \(letter.id)")
            let link = AppLink.letter(letter.id)
            XCTAssertEqual(AppLink(url: link.url), link, letter.transliteration)
            XCTAssertEqual(LetterData.linked(letter.id), letter)
        }
        XCTAssertNil(LetterData.linked(999))
        XCTAssertNil(AppLink(key: "letter", value: "0"))
        XCTAssertNil(AppLink(key: "letter", value: "baa"))
    }

    /// Every page of the Arabic Alphabet and Arabic Practice whose id is a link word has an `arabic=`
    /// link that opens it, and the ids keep their case ("defaultTashkeel").
    func testEveryArabicTopicHasALinkThatFindsIt() {
        var linked = 0
        for topic in ArabicTopicCatalog.all {
            guard let link = AppLink(key: "arabic", value: topic.id) else { continue }
            linked += 1
            XCTAssertEqual(link, .arabicTopic(topic.id))
            XCTAssertEqual(AppLink(url: link.url), link, topic.id)
            XCTAssertEqual(ArabicTopicCatalog.topic(id: topic.id)?.id, topic.id)
        }
        XCTAssertGreaterThan(linked, 20)
        XCTAssertEqual(AppLink(url: URL(string: "alislam://open?arabic=defaultTashkeel")!), .arabicTopic("defaultTashkeel"))
        XCTAssertNil(AppLink(key: "arabic", value: "tier:one"))
    }

    /// A reminder's hadith opens in its book on the Hadith tab by the same link a shared hadith
    /// uses: a row link by its row, a citation by the citation.
    func testAReminderHadithOpensByItsLink() {
        XCTAssertEqual(DailyReminderEntry.HadithLink(slug: "tirmidhi", citation: "#3033").appLink,
                       .hadith(slug: "tirmidhi", reference: "id-3033"))
        XCTAssertEqual(DailyReminderEntry.HadithLink(slug: "muslim", citation: "8A").appLink,
                       .hadith(slug: "muslim", reference: "8a"))
    }

    // MARK: A page's own search

    /// A page built at runtime is found by its words and by its headings, and each match lands on
    /// the anchor the page put where the passage begins, heading or none.
    func testAPageSearchLandsOnItsAnchors() {
        let page = IslamArticle.searchable(id: "Test-page", title: "Test", passages: [
            .init(heading: "", anchor: "top", text: "A sukoon is the absence of a vowel."),
            .init(heading: "Common Mistakes", anchor: "mistakes", text: "Bouncing a letter that has no qalqalah."),
            .init(heading: "Empty", anchor: "empty", text: "  "),
        ])
        XCTAssertEqual(page.sections.count, 2, "an empty passage is left out")
        func landings(_ query: String) -> [String] {
            IslamArticleSearch.sectionHits(query, articleID: "Test-page", page: page).map(\.section.landing)
        }
        XCTAssertEqual(landings("vowel"), ["top"])
        XCTAssertEqual(landings("qalqalah"), ["mistakes"])
        XCTAssertEqual(landings("mistakes"), ["mistakes"], "a heading is searched with its words")
        XCTAssertEqual(landings("nowhere"), [])
    }

    /// The page's own text wins over the corpus's copy of the same page: a translated Tajweed
    /// Foundations page searches what the reader sees.
    func testAPagesOwnTextWinsOverTheCorpus() throws {
        let id = try XCTUnwrap(TajweedTopic.sukoon.articleID)
        let page = IslamArticle.searchable(id: id, title: "x", passages: [.init(heading: "H", anchor: "a", text: "zzqx")])
        XCTAssertEqual(IslamArticleSearch.sectionHits("zzqx", articleID: id, page: page).count, 1)
        XCTAssertFalse(IslamArticleSearch.sectionHits("sukoon", articleID: id).isEmpty)
        XCTAssertTrue(IslamArticleSearch.sectionHits("sukoon", articleID: id, page: page).isEmpty)
    }

    /// In English, a Tajweed Foundations page read for its search keeps the corpus's headings, save
    /// the apostrophe the corpus straightens, which comes back as the page's own ’ so the heading is
    /// the anchor its `ArticleHeader(String(localized:))` draws.
    func testATajweedPageReadForSearchKeepsItsHeadings() throws {
        for topic in TajweedTopic.allCases {
            guard let id = topic.articleID, let article = IslamArticles.all.first(where: { $0.id == id }) else { continue }
            let translated = article.translatedForSearch()
            XCTAssertEqual(translated.sections.map { $0.landing.replacingOccurrences(of: "\u{2019}", with: "'") },
                           article.sections.map(\.heading), id)
        }
        let sukoon = try XCTUnwrap(IslamArticles.all.first { $0.id == TajweedTopic.sukoon.articleID })
        XCTAssertTrue(sukoon.translatedForSearch().sections.contains {
            $0.landing == String(localized: "The 4 Types of Sukūn Marks in the Quran")
        })
    }

    /// Every lesson reads for its search, and every passage lands on one of the cards' anchors.
    func testEveryLessonsSearchLandsOnItsCards() throws {
        let course = try XCTUnwrap(TajweedLessonsStore.shared.course())
        let cards = Set(["hero", "videos", "rule", "definition", "images", "letters", "explanation", "words",
                         "keypoints", "table", "mistakes", "drills", "examples"].map(TajweedLesson.anchor))
        for lesson in course.lessons {
            let page = lesson.searchPage(quranData: QuranData.shared)
            XCTAssertEqual(page.id, IslamArticle.lessonPrefix + lesson.id)
            XCTAssertFalse(page.sections.isEmpty, lesson.id)
            for section in page.sections {
                XCTAssertTrue(cards.contains(section.landing), "\(lesson.id): \(section.landing)")
            }
        }
    }

    // MARK: The host, in the three places that must agree

    private static let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    /// The association file's entries: one per app, each its app ids and the paths it owns.
    private static func associationEntries() throws -> [(appIDs: [String], paths: [String])] {
        let file = repository.appendingPathComponent("Website/public/.well-known/apple-app-site-association")
        guard let data = try? Data(contentsOf: file) else { throw XCTSkip("the repository is not readable from here") }
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let details = try XCTUnwrap((root["applinks"] as? [String: Any])?["details"] as? [[String: Any]])
        return details.map {
            ($0["appIDs"] as? [String] ?? [], ($0["components"] as? [[String: Any]] ?? []).compactMap { $0["/"] as? String })
        }
    }

    /// The website's association file names this app and covers the path the app builds links on.
    func testTheAssociationFileCoversTheSharedAddress() throws {
        let entries = try Self.associationEntries()
        let mine = try XCTUnwrap(entries.first { $0.appIDs.contains { $0.hasSuffix("." + AppIdentifiers.bundleIdentifier) } })
        let prefix = AppIdentifiers.linkPath.hasSuffix("/") ? String(AppIdentifiers.linkPath.dropLast()) : AppIdentifiers.linkPath
        XCTAssertTrue(mine.paths.contains(prefix), "\(mine.paths)")
        XCTAssertTrue(mine.paths.contains(prefix + "/*"), "\(mine.paths)")
    }

    /// The scheme and the site folder are derived from the app's name (Globals.swift) so that the
    /// companion apps get their own. Here they are pinned: a build that drifted would strand every
    /// link already shared, and Info-Main.plist has to register the same word.
    func testTheLinkIdentityIsThisAppsOwn() throws {
        XCTAssertEqual(AppIdentifiers.linkScheme, "alislam")
        XCTAssertEqual(AppIdentifiers.linkPath, "/alislam/")
        XCTAssertEqual(QuranDeepLink.scheme, AppIdentifiers.linkScheme)
        let file = Self.repository.appendingPathComponent("Resources/Info-Main.plist")
        guard let data = try? Data(contentsOf: file) else { throw XCTSkip("the repository is not readable from here") }
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let schemes = (plist["CFBundleURLTypes"] as? [[String: Any]] ?? []).flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        XCTAssertEqual(schemes, [AppIdentifiers.linkScheme])
    }

    /// One site serves the three apps. Each has a folder of its own, named by the word its build
    /// derives as `linkScheme`, and no app's paths reach into another's: an overlap would open a
    /// link in whichever of the two apps the phone happens to have.
    func testEachAppOwnsItsFolderOfTheSite() throws {
        let folders = ["Islamic-Pillars": "alislam", "Beginner-Quran": "alquran", "Prayer-Times": "aladhan"]
        let entries = try Self.associationEntries()
        XCTAssertEqual(entries.count, folders.count)
        for (suffix, folder) in folders {
            let entry = try XCTUnwrap(entries.first { $0.appIDs.contains { $0.hasSuffix(".com.Quran.Elmallah." + suffix) } }, suffix)
            XCTAssertEqual(entry.appIDs.count, 1, "\(entry.appIDs)")
            XCTAssertEqual(entry.paths, ["/\(folder)", "/\(folder)/*"])
            let page = Self.repository.appendingPathComponent("Website/public/\(folder)/index.html")
            let html = try XCTUnwrap(try? String(contentsOf: page, encoding: .utf8), folder)
            XCTAssertTrue(html.contains("data-scheme=\"\(folder)\""), folder)
            XCTAssertTrue(html.contains("https://\(AppIdentifiers.linkHost)/\(folder)/icon.jpg"), folder)
            // The page sends a visitor without the app to THAT app's store page.
            let store = try XCTUnwrap(AppIdentifiers.appStoreIDs["com.Quran.Elmallah." + suffix], suffix)
            XCTAssertTrue(html.contains("data-store=\"\(store)\""), folder)
            XCTAssertTrue(html.contains("content=\"app-id=\(store)"), folder)
        }
    }

    /// Each app opens its OWN store page for "Leave a Review", "Share" and the update dialog. The
    /// number is picked by bundle id from the three (Globals.swift), and no review link writes a
    /// number out: one written-out number in a file the companion apps receive is how Al-Quran and
    /// Al-Adhan came to send their reviews to Al-Islam.
    func testTheStoreNumberIsThisAppsOwn() throws {
        XCTAssertEqual(AppIdentifiers.appStoreID, "6449729655")
        XCTAssertEqual(AppIdentifiers.appStoreIDs[AppIdentifiers.bundleIdentifier], AppIdentifiers.appStoreID)
        XCTAssertEqual(Set(AppIdentifiers.appStoreIDs.values).count, 3)
        XCTAssertEqual(AppIdentifiers.appStoreURL.absoluteString, "https://apps.apple.com/app/id6449729655")

        let sources = Self.repository.appendingPathComponent("iPhone")
        guard let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil) else {
            throw XCTSkip("the repository is not readable from here")
        }
        var read = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            read += 1
            XCTAssertNil(text.range(of: #"/app/id\d+\?action=write-review"#, options: .regularExpression),
                         "\(file.lastPathComponent) writes a store number into a review link: use AppIdentifiers.appStoreID")
        }
        if read == 0 { throw XCTSkip("the repository is not readable from here") }
    }

    func testTheEntitlementsNameTheSharedHost() throws {
        let file = Self.repository.appendingPathComponent("Resources/Entitlements-Main.entitlements")
        guard let data = try? Data(contentsOf: file) else { throw XCTSkip("the repository is not readable from here") }
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let domains = plist["com.apple.developer.associated-domains"] as? [String] ?? []
        XCTAssertTrue(domains.contains("applinks:\(AppIdentifiers.linkHost)"), "\(domains)")
        // Apple granted it on 2026-12-30. Without the key the app never shows up in a car.
        XCTAssertEqual(plist["com.apple.developer.carplay-audio"] as? Bool, true)
    }

    // MARK: The share screen of a page

    /// The card shows whole sentences, never one cut mid-word, and passes over a heading on a line of its own.
    func testAPagesOpeningWordsAreWholeSentences() {
        let text = "Overview\n\nThe first sentence is about forty letters long, or more. "
            + String(repeating: "Another sentence follows it here. ", count: 20)
        let opening = PageShare.opening(of: text)
        XCTAssertTrue(opening.hasPrefix("The first sentence"), opening)
        XCTAssertTrue(opening.hasSuffix("."), opening)
        XCTAssertLessThanOrEqual(opening.count, 330)
        XCTAssertEqual(PageShare.opening(of: "Al-Fatihah"), "Al-Fatihah", "a short text is its own opening")
        let endless = PageShare.opening(of: String(repeating: "word ", count: 400))
        XCTAssertTrue(endless.hasSuffix("word\u{2026}"), "one endless sentence is cut at a word: \(endless.suffix(12))")
    }

    /// Every page that names the resource it belongs to names a real one, whose name and link its Share then
    /// sends; and an article is shared with its own words. The names are read from the source.
    @MainActor
    func testEveryResourceAndArticleHasAShare() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("iPhone")
        let named = try NSRegularExpression(pattern: #"(?:islamPageBar\(resource: |PageShare\.resource\(|link: \.resource\()"(\w+)""#)
        var resources = Set<String>()
        for case let file as URL in try XCTUnwrap(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in named.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                resources.insert(String(source[Range(match.range(at: 1), in: source)!]))
            }
        }
        XCTAssertGreaterThan(resources.count, 20, "the scan found too few pages")
        for resource in resources {
            let share = PageShare.resource(resource)
            XCTAssertFalse(share.title.isEmpty, "\(resource) is not a resource of the Islam tab")
            XCTAssertNotNil(share.url, resource)
        }
        let article = try XCTUnwrap(PageShare.article(id: "ShahadahView"))
        XCTAssertFalse(article.title.isEmpty)
        XCTAssertFalse((article.text?() ?? "").isEmpty, "an article shares its words")
        XCTAssertEqual(article.url, AppLink.articlePage(id: "ShahadahView")?.link.url)
    }

    /// A page's name is shown whole: the system's own title where it fits, else a little smaller, then two lines
    /// (Abu, 2026-12-29: "what about long article names what do we do there").
    func testALongPageNameIsNeverCut() throws {
        let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        let room: CGFloat = 250
        XCTAssertNil(PageTitleFit.fitting("Shahadah", in: room, font: font), "a name that fits keeps the system's title")
        let titles = IslamArticleCatalog.all.map(\.title) + ["The Prophets Unique to Islam, and the Ones We Share with Others"]
        for title in titles {
            guard let fit = PageTitleFit.fitting(title, in: room, font: font) else { continue }
            XCTAssertLessThanOrEqual(fit.lines, 2, title)
            XCTAssertGreaterThanOrEqual(fit.font.pointSize, 11, "\(title): under Apple's smallest size")
            let box = (title as NSString).boundingRect(with: CGSize(width: fit.width, height: .greatestFiniteMagnitude),
                                                       options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                       attributes: [.font: fit.font], context: nil)
            XCTAssertLessThanOrEqual(box.height, fit.font.lineHeight * CGFloat(fit.lines) + 1, "\(title) is cut")
            XCTAssertLessThanOrEqual(box.height, 44, "\(title) is taller than the bar")
        }
    }
}
