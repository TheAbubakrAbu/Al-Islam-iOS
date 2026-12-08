#if os(iOS)
import SwiftUI

// The plumbing shared by the three "signs" libraries - Miracles of the Quran, Miracles of the
// Prophets and Prophecies of the Prophet - plus the bridge between a prophet's miracles and his
// story.
//
// Two things live here (Abu, 2026-09-19):
//
//   1. `AboutSignsSection`, the orientation card at the foot of each library. The Hadith tab has
//      carried one for a long time ("What is the Sunnah?", "What are Hadiths?") and it is the thing
//      that turns a list of narrations into a subject you can start from. The three signs libraries
//      argue for prophethood and had no such card, so a reader who did not already know what a
//      miracle is FOR met two hundred science articles with no frame around them.
//
//   2. `ProphetSigns`, the map from a prophet to (a) his page in Pillars & Beliefs and (b) the
//      article about his signs. It is read from BOTH ends: the miracles library shows "read his
//      story", and each of the 25 prophet pages shows "see his miracles". One table, so the two
//      directions can never drift apart.
//
// Both follow the one-link-per-List-row rule: a single `@State` enum and a single `.pushDestination`
// on the List, never two NavigationLinks in one row (they all activate on any tap).

// MARK: - About card

/// A pillar article the "About" card can open. Each case names an existing screen; nothing here is
/// new prose, it is a door to the article that already answers the question.
enum SignsAboutDoor: String, Identifiable, Hashable, CaseIterable {
    case quran
    case prophet
    case prophets
    case sunnah
    case hadith
    case god
    case allah
    case islam
    case muslim
    case tawhid
    case makeDua
    case salah
    case sawm
    case zakah
    case hajj
    case tajweed
    // Added for the TOOLS (Abu, 2026-09-19: "link tools with what they are all over the app"). A
    // calculator answers "how much"; these answer "what is this and why". Only articles that already
    // exist are here - there is no halal-food or faraid article to point at, so those two tools link
    // to the nearest thing that IS written rather than to a promise.
    case howToZakah
    case hijriCalendarArticle
    case sacredMonths
    case masjidHaram
    case masjidNabawi
    case dhikrVirtue
    /// The 99 Names article in Pillars & Beliefs, the written half of the names library.
    case namesOfAllahArticle
    /// The Proving Islam library (2026-09-29): what the signs libraries argue, as one cumulative case.
    case provingIslam

    var id: String { rawValue }

    /// The question as the card asks it, which is also the destination's own navigation title.
    var title: String {
        switch self {
        case .quran:    return "What is the Quran?"
        case .prophet:  return "Who is Prophet Muhammad \u{FDFA}?"
        case .prophets: return "Belief in the Prophets"
        case .sunnah:   return "What is the Sunnah?"
        case .hadith:   return "What are Hadiths?"
        case .god:      return "Does God Exist?"
        case .allah:    return "Who is Allah \u{FDFB}\u{200E}?"
        case .islam:    return "What is Islam?"
        case .muslim:   return "What is a Muslim?"
        case .tawhid:   return "TawHeed: The Oneness of Allah"
        case .makeDua:  return "How to Make Dua"
        case .salah:    return "Salaah (Five Daily Prayers)"
        case .sawm:     return "Sawm (Fasting in Ramadan)"
        case .zakah:    return "Zakaah (Annual Charity)"
        case .hajj:     return "Hajj (Pilgrimage to Makkah)"
        case .tajweed:  return "Tajweed"
        case .howToZakah:          return "How to Give Zakaah"
        case .hijriCalendarArticle: return "The Hijri Calendar"
        case .sacredMonths:        return "The Four Sacred Months"
        case .masjidHaram:         return "Al-Masjid al-Haraam"
        case .masjidNabawi:        return "Al-Masjid an-Nabawi"
        case .dhikrVirtue:         return "TasbeeH and Dhikr"
        case .namesOfAllahArticle: return "The 99 Names of Allah"
        case .provingIslam:        return "Is Islam True? The Complete Case"
        }
    }

    @MainActor
    @ViewBuilder
    var destination: some View {
        switch self {
        case .quran:    QuranPillarView()
        case .prophet:  ProphetPillarView()
        case .prophets: ProphetsView()
        case .sunnah:   SunnahPillarView()
        case .hadith:   HadithPillarView()
        case .god:      GodPillarView()
        case .allah:    AllahPillarView()
        case .islam:    IslamPillarView()
        case .muslim:   MuslimPillarView()
        case .tawhid:   TawhidView()
        case .makeDua:  MakeDuaView()
        case .salah:    SalahView()
        case .sawm:     SawmView()
        case .zakah:    ZakahView()
        case .hajj:     HajjView()
        case .tajweed:  TajweedView()
        case .howToZakah:           HowToZakahView()
        case .hijriCalendarArticle: HijriCalendarView()
        case .sacredMonths:         SacredMonthsView()
        case .masjidHaram:          HaramView()
        case .masjidNabawi:         NabawiView()
        // The Tasbih counter counts dhikr, and the app's article on what dhikr IS is the Adhkar
        // library's own subject; `AllahPillarView` is what the 99 Names card already points at.
        case .dhikrVirtue:          AllahPillarView()
        case .namesOfAllahArticle:  NamesOfAllahPillarView()
        case .provingIslam:         ProvingIslamView().openScreen(.provingIslamLibrary)
        }
    }
}

/// The orientation card at the foot of a signs library: the questions behind the library, as doors to
/// the articles that answer them. The twin of the Hadith tab's "About Hadith & the Sunnah" card, down
/// to the glass chips and the closing pointer, so the four libraries read as one family.
///
/// The doors are Buttons writing one `@State`, not NavigationLinks: every chip here sits in the SAME
/// List row (this whole card is one row), and two links in one row both fire on any tap.
struct AboutSignsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The card's own heading, e.g. "About Miracles & Prophethood".
    let heading: String
    let systemImage: String
    /// Which pillar articles to offer, in order.
    let doors: [SignsAboutDoor]
    /// Written by the parent, which owns the single `.pushDestination` on its List.
    @Binding var openDoor: SignsAboutDoor?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .font(.subheadline)
                        .foregroundColor(settings.accentColor.color)

                    Text(heading)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                }

                ForEach(doors) { door in
                    Button {
                        settings.hapticFeedback()
                        openDoor = door
                    } label: {
                        HStack {
                            Text(door.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)

                            Spacer(minLength: 8)
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .contentSurface(clear: true, rectangle: true)
                        .contentShape(Rectangle())
                        .padding(.horizontal, -2)
                    }
                    .buttonStyle(.plain)
                }

                Text(verbatim: AppLanguage.article("Learn more under Al-Islam \u{2192} Pillars and Beliefs."))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 6)
            #if DEBUG
            .id("aboutSigns")
            #endif
        }
    }
}

extension View {
    /// The ONE destination a library's About card shares, attached to the List (a lazy row's own
    /// destination never fires - `PushDestination`'s rule).
    func aboutSignsDestination(_ openDoor: Binding<SignsAboutDoor?>) -> some View {
        pushDestination(isPresented: Binding(
            get: { openDoor.wrappedValue != nil },
            set: { if !$0 { openDoor.wrappedValue = nil } }
        )) {
            if let door = openDoor.wrappedValue { door.destination }
        }
    }
}

// MARK: - Article content

/// One paragraph or quote of a Prophecies or Miracles of the Prophets article. The two libraries
/// hold about 130 articles between them, so an article is data rendered by `SignArticleSections`
/// rather than a hand-built view per article (Abu, 2026-09-25: "there's barely any in there").
///
/// A hadith is a reference into the bundled shelf, token ranges and all, exactly as
/// `ScriptureQuote(hadith:)` takes it; `Scripts/verify_prophecies.py` reads every `.hadith(` here
/// back out of the packs, refuses a weak grade and a range outside the row, and prints the quote.
enum SignBlock {
    case text(String)
    /// "7:73" or "19:29-30", rendered from the app's own mushaf.
    case quran(String)
    case hadith(String, cite: String, arabic: ClosedRange<Int>, english: ClosedRange<Int>)
    /// Words from another book, as written, with where they are from inside the text: the Bible's
    /// promises of him (2026-11-24, Abu: "include some from the bible like the paraclete"). Never the
    /// Quran or a hadith, which are always the two cases above.
    case quote(String)
    /// A diagram or a key term from the article kit (`ArticleBlockView`): a timeline, a table, a
    /// tree, two sides, number tiles, a term, a word's root (Abu, 2026-12-06: "I want diagrams all over
    /// prophecies making it nice and pretty and cool and easy to follow"). It restates what the
    /// article's own words say, set out to be seen at a glance, and it is what the page's Diagrams
    /// version keeps (`SignArticleSections`).
    case card(ArticleBlock)

    /// A card the Diagrams version keeps.
    var isCard: Bool {
        if case .card(let block) = self { return block.showsInDiagrams && block.drawsRow }
        return false
    }
}

struct SignSection {
    let heading: String
    let blocks: [SignBlock]

    init(_ heading: String, _ blocks: [SignBlock]) {
        self.heading = heading
        self.blocks = blocks
    }

    /// How many cards the section holds: the ones its Diagrams version shows.
    var visuals: Int { blocks.filter(\.isCard).count }
}

extension IslamArticle {
    /// A generated page (a prophecy, a prophet's sign) in the shape its own search bar scans: one
    /// section per `ArticleHeader`, its paragraphs joined, folded once. The corpus is lifted from
    /// SwiftUI prose and never carries these pages, so `selectableArticleList(article:fallback:)`
    /// takes this in place of the corpus article. Same prose as the index's `searchKey`: the text
    /// blocks, not the quoted ayat and narrations.
    static func generated(id: String, title: String, sections: [SignSection]) -> IslamArticle {
        IslamArticle(
            id: id,
            title: title,
            sections: sections.map { section -> IslamArticle.Section in
                let text = section.blocks.compactMap { block -> String? in
                    if case .text(let text) = block { return text }
                    return nil
                }.joined(separator: "\n")
                return IslamArticle.Section(heading: section.heading, text: text, folded: IslamArticles.fold(text),
                                            visuals: section.visuals)
            },
            foldedTitle: IslamArticles.fold(title)
        )
    }
}

/// An article's sections, in order, each under its `ArticleHeader`.
///
/// Drawn with the article design kit (2026-09-29, Abu: "pretty designs ... so it's not just a blob of
/// text"): the entry's one-line summary opens the page as its lead card; the sections that tell what
/// history did ("WHAT HAPPENED" and its kin) run down a timeline rail; and the sections that step back
/// to judge it ("WHY IT IS STRIKING", "A NOTE") are set as one card. The words are the data's own.
struct SignArticleSections: View {
    let sections: [SignSection]
    /// The entry's summary, drawn as the page's `ArticleLead`. Nil draws no lead.
    var lead: String? = nil

    /// The version on screen: the article, or its Diagrams (the lead and the cards alone, each under
    /// the heading it sits under in the article). A page with no cards has no switch and is always the
    /// article (ArticleLength.swift).
    @Environment(\.articleLength) private var length

    /// How a section's prose is drawn, read from its heading.
    enum Style {
        case plain
        case timeline
        case note(systemImage: String)

        init(heading: String) {
            switch heading {
            // "HOW TO KEEP IT" is the Sunnahs library's steps section (2026-10-26): a sequence of
            // things to do reads on the same rail as a sequence of things that happened.
            case "WHAT HAPPENED", "WHAT CAME OF IT", "WHAT IS SEEN NOW", "WHAT THEY DID WITH IT", "HOW TO KEEP IT":
                self = .timeline
            case "A NOTE":
                self = .note(systemImage: "text.bubble.fill")
            default:
                self = heading.hasPrefix("WHY ") ? .note(systemImage: "sparkles") : .plain
            }
        }
    }

    /// One List row: a paragraph, a card of paragraphs, a quote, or a diagram.
    private enum Row {
        case text(String, style: Style, first: Bool, last: Bool)
        case note([String], systemImage: String)
        case block(SignBlock)

        /// A card that is its own row edge to edge (a word's root, as in `ArticleBlockView`): its cell
        /// clear and without insets, set on the row's outermost view.
        var isEdgeCard: Bool {
            if case .block(.card(.root)) = self { return true }
            return false
        }
    }

    /// The section's rows: in a note section, a run of paragraphs becomes one card.
    private static func rows(_ blocks: [SignBlock], style: Style) -> [Row] {
        var rows: [Row] = []
        var pending: [String] = []
        func flush(_ systemImage: String) {
            if !pending.isEmpty { rows.append(.note(pending, systemImage: systemImage)); pending = [] }
        }
        let texts = blocks.enumerated().compactMap { index, block -> Int? in
            if case .text = block { return index }
            return nil
        }
        for (index, block) in blocks.enumerated() {
            switch (block, style) {
            case (.text(let text), .note):
                pending.append(text)
            case (.text(let text), _):
                rows.append(.text(text, style: style, first: index == texts.first, last: index == texts.last))
            default:
                if case .note(let icon) = style { flush(icon) }
                rows.append(.block(block))
            }
        }
        if case .note(let icon) = style { flush(icon) }
        return rows
    }

    /// The sections the version on screen shows, by their index in the article (the identity a switch
    /// keeps): every one in the article, and in the Diagrams version only the cards, a section with
    /// none left out.
    private var shown: [(index: Int, heading: String, blocks: [SignBlock])] {
        sections.enumerated().compactMap { index, section in
            guard length == .diagrams else { return (index, section.heading, section.blocks) }
            let cards = section.blocks.filter(\.isCard)
            return cards.isEmpty ? nil : (index, section.heading, cards)
        }
    }

    var body: some View {
        // The switch between the article and its diagrams, then the page's contents (2026-11-29),
        // each line a jump to its section; no switch on a page without cards, no contents on a page
        // of a section or two.
        ArticleLengthSection()
        if let lead {
            Section {
                ArticleLead(lead)
            }
        }
        ForEach(shown, id: \.index) { section in
            Section(header: ArticleHeader(section.heading)) {
                ForEach(Array(Self.rows(section.blocks, style: Style(heading: section.heading)).enumerated()), id: \.offset) { _, row in
                    // One view by its type, as a List row must be (see `OneRow`).
                    OneRow {
                        switch row {
                        case let .text(text, style, first, last):
                            if case .timeline = style {
                                SignTimelineParagraph(text: text, first: first, last: last)
                            } else {
                                ArticleParagraph(verbatim: text)
                            }
                        case let .note(paragraphs, systemImage):
                            SignNoteCard(paragraphs: paragraphs, systemImage: systemImage)
                        case .block(.quran(let reference)):
                            ScriptureQuote(quran: reference)
                        case let .block(.hadith(link, cite, arabic, english)):
                            ScriptureQuote(hadith: link, cite: cite, arabic: arabic, english: english)
                        case let .block(.quote(text)):
                            ScriptureQuote(text: text, dimmed: true)
                        case .block(.text(let text)):
                            ArticleParagraph(verbatim: text)
                        case .block(.card(let block)):
                            ArticleBlockView(block: block)
                        }
                    }
                    .articleCardRow(when: row.isEdgeCard)
                }
            }
        }
    }
}

/// A paragraph of what history did, on a rail: a dot at the start of each paragraph and a line that
/// runs on to the next, so a section of three events reads as a sequence.
private struct SignTimelineParagraph: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let first: Bool
    let last: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(appearance.accent)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(appearance.accent.opacity(0.25), lineWidth: 4))
                    .padding(.top, 6)
                Rectangle()
                    .fill(appearance.accent.opacity(last ? 0 : 0.3))
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 12)
            .accessibilityHidden(true)

            ArticleParagraph(verbatim: text, highlightsAllah: true)
        }
    }
}

/// The paragraphs of a "why" or "note" section as one card: the section's heading already names it,
/// so the card carries only its mark.
private struct SignNoteCard: View {
    @Environment(\.appearance) private var appearance

    let paragraphs: [String]
    let systemImage: String

    var body: some View {
        let accent = appearance.accent
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 26)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    ArticleParagraph(verbatim: paragraph, highlightsAllah: true)
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.12), accent.opacity(0.03)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(accent.opacity(0.2), lineWidth: 1))
        )
        .padding(.vertical, 3)
    }
}

// MARK: - Strongest

/// The STRONGEST section each signs library leads with: the first three, then a "Show more" row for
/// the rest (Abu, 2026-09-25: "show like 3 and have a show more button to see all"). The pick is the
/// app's own in all three libraries, which the footer says. The Sunnahs library leads with the same
/// section under its own heading ("MOST EMPHASISED", 2026-10-26): `title` and `icon`.
struct StrongestSection<Item: Identifiable, Row: View>: View {
    @Environment(\.appearance) private var appearance

    var title: String = "STRONGEST"
    var icon: String = "star.fill"
    let items: [Item]
    let footer: String
    @ViewBuilder let row: (Item) -> Row

    @State private var showAll = false

    /// Enough to show what the pick is like without pushing the library's own browse off screen.
    static var collapsedCount: Int { 3 }

    var body: some View {
        if !items.isEmpty {
            Section(
                header: SectionPillHeader(title: title, count: items.count, icon: icon),
                footer: Text(footer)
            ) {
                ForEach(showAll ? items : Array(items.prefix(Self.collapsedCount))) { item in
                    row(item)
                }

                if items.count > Self.collapsedCount {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut) { showAll.toggle() }
                    } label: {
                        HStack {
                            // Both halves English with the library around them: the bare literal was
                            // looked up as "Show %lld more" and read Arabic beside an English "Show fewer".
                            Text(verbatim: showAll ? AppLanguage.article("Show fewer")
                                                   : AppLanguage.article("Show \(items.count - Self.collapsedCount) more"))
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Image(systemName: showAll ? "chevron.up" : "chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .foregroundColor(appearance.accent)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - The prophet bridge

/// A prophet who appears in both libraries: his story in Pillars & Beliefs, and his signs in Miracles
/// of the Prophets. Read from both ends so the two can never disagree about who has what.
struct ProphetSigns: Identifiable {
    /// The prophet page's view-type name, the id `IslamArticles` and `IslamArticleCatalog` use.
    let id: String
    /// His name as both indexes print it.
    let name: String
    let arabic: String
    /// The `ProphetMiraclesView.Entry` ids whose articles cover his signs, in the library's order.
    /// Musa has five; most prophets have one.
    let miracleEntries: [String]
    /// One line naming the signs, for the row under his name.
    let signs: String

    @MainActor
    @ViewBuilder
    var storyDestination: some View {
        switch id {
        case "ProphetNuhView":      ProphetNuhView()
        case "ProphetHudView":      ProphetHudView()
        case "ProphetSalihView":    ProphetSalihView()
        case "ProphetIbrahimView":  ProphetIbrahimView()
        case "ProphetLutView":      ProphetLutView()
        case "ProphetIsmailView":   ProphetIsmailView()
        case "ProphetYaqubView":    ProphetYaqubView()
        case "ProphetYusufView":    ProphetYusufView()
        case "ProphetAyyubView":    ProphetAyyubView()
        case "ProphetMusaView":     ProphetMusaView()
        case "ProphetHarunView":    ProphetHarunView()
        case "ProphetDawudView":    ProphetDawudView()
        case "ProphetSulaymanView": ProphetSulaymanView()
        case "ProphetYunusView":    ProphetYunusView()
        case "ProphetZakariyaView": ProphetZakariyaView()
        case "ProphetYahyaView":    ProphetYahyaView()
        case "ProphetIsaView":      ProphetIsaView()
        case "ProphetMuhammadView": ProphetMuhammadView()
        default:                    EmptyView()
        }
    }
}

enum ProphetSignsIndex {
    /// Every prophet whose signs the miracles library covers, in the order the Quran's history runs.
    static let all: [ProphetSigns] = [
        .init(id: "ProphetNuhView", name: "Nuh", arabic: "\u{0646}\u{064F}\u{0648}\u{062D}",
              miracleEntries: ["nuh-ark"], signs: "The ark, and the flood that was left as a sign"),
        .init(id: "ProphetHudView", name: "Hud", arabic: "\u{0647}\u{064F}\u{0648}\u{062F}",
              miracleEntries: ["hud-wind"], signs: "One man a whole nation could not touch, then the wind"),
        .init(id: "ProphetSalihView", name: "Salih", arabic: "\u{0635}\u{064E}\u{0627}\u{0644}\u{0650}\u{062D}",
              miracleEntries: ["salih-camel"], signs: "The she-camel, and the water shared with her"),
        .init(id: "ProphetIbrahimView", name: "Ibrahim", arabic: "\u{0625}\u{0650}\u{0628}\u{0631}\u{064E}\u{0627}\u{0647}\u{0650}\u{064A}\u{0645}",
              miracleEntries: ["ibrahim-fire", "ibrahim-birds", "ibrahim-guests", "ibrahim-ram"],
              signs: "The fire made cool, the four birds, the guests, and the ransom"),
        .init(id: "ProphetLutView", name: "Lut", arabic: "\u{0644}\u{064F}\u{0648}\u{0637}",
              miracleEntries: ["lut-city"], signs: "The angels at his door, and the city overturned"),
        .init(id: "ProphetIsmailView", name: "Isma‘il", arabic: "\u{0625}\u{0650}\u{0633}\u{0645}\u{064E}\u{0627}\u{0639}\u{0650}\u{064A}\u{0644}",
              miracleEntries: ["zamzam", "ibrahim-ram"], signs: "The spring of Zamzam, and the ransom at the sacrifice"),
        .init(id: "ProphetIshaqView", name: "Ishaq", arabic: "\u{0625}\u{0650}\u{0633}\u{062D}\u{064E}\u{0627}\u{0642}",
              miracleEntries: ["ibrahim-guests"], signs: "Announced by angels to a barren mother and an old father"),
        .init(id: "ProphetYaqubView", name: "Ya‘qub", arabic: "\u{064A}\u{064E}\u{0639}\u{0642}\u{064F}\u{0648}\u{0628}",
              miracleEntries: ["yusuf-dream-shirt"], signs: "His sight returned by his son's shirt"),
        .init(id: "ProphetYusufView", name: "Yusuf", arabic: "\u{064A}\u{064F}\u{0648}\u{0633}\u{064F}\u{0641}",
              miracleEntries: ["yusuf-dream-shirt"], signs: "The dream fulfilled, and the shirt that healed"),
        .init(id: "ProphetAyyubView", name: "Ayyub", arabic: "\u{0623}\u{064E}\u{064A}\u{064F}\u{0651}\u{0648}\u{0628}",
              miracleEntries: ["ayyub-spring"], signs: "The spring that healed him, and his family restored"),
        .init(id: "ProphetShuaybView", name: "Shu‘ayb", arabic: "\u{0634}\u{064F}\u{0639}\u{064E}\u{064A}\u{0628}",
              miracleEntries: ["shuayb-shade"], signs: "The day of the shade, the answer to a mocking demand"),
        .init(id: "ProphetMusaView", name: "Musa", arabic: "\u{0645}\u{064F}\u{0648}\u{0633}\u{064E}\u{0649}",
              miracleEntries: ["musa-river-mother", "musa-staff-hand", "musa-nine-signs", "musa-sea", "musa-desert",
                               "musa-cow", "musa-tur", "musa-khidr"],
              signs: "The river, the staff and the hand, the nine signs, the sea, the springs, the mountain"),
        .init(id: "ProphetHarunView", name: "Harun", arabic: "\u{0647}\u{064E}\u{0627}\u{0631}\u{064F}\u{0648}\u{0646}",
              miracleEntries: ["musa-staff-hand", "musa-sea"], signs: "Beside his brother before Pharaoh and at the sea"),
        .init(id: "ProphetDawudView", name: "Dawud", arabic: "\u{062F}\u{064E}\u{0627}\u{0648}\u{064F}\u{0648}\u{062F}",
              miracleEntries: ["dawud-iron"], signs: "Iron softened in his hands; the mountains glorifying Allah with him"),
        .init(id: "ProphetSulaymanView", name: "Sulayman", arabic: "\u{0633}\u{064F}\u{0644}\u{064E}\u{064A}\u{0645}\u{064E}\u{0627}\u{0646}",
              miracleEntries: ["sulayman-wind-jinn", "sulayman-ant-hoopoe", "sheba-throne"],
              signs: "The wind, the jinn, the speech of birds and ants, the throne of Sheba"),
        .init(id: "ProphetYunusView", name: "Yunus", arabic: "\u{064A}\u{064F}\u{0648}\u{0646}\u{064F}\u{0633}",
              miracleEntries: ["yunus-whale"], signs: "Kept alive in the belly of the whale"),
        .init(id: "ProphetZakariyaView", name: "Zakariya", arabic: "\u{0632}\u{064E}\u{0643}\u{064E}\u{0631}\u{0650}\u{064A}\u{064E}\u{0651}\u{0627}",
              miracleEntries: ["zakariya-yahya"], signs: "A son in old age, and three nights without speech"),
        .init(id: "ProphetYahyaView", name: "Yahya", arabic: "\u{064A}\u{064E}\u{062D}\u{064A}\u{064E}\u{0649}",
              miracleEntries: ["zakariya-yahya"], signs: "Born to a barren mother and an old father"),
        .init(id: "ProphetIsaView", name: "Isa", arabic: "\u{0639}\u{0650}\u{064A}\u{0633}\u{064E}\u{0649}",
              miracleEntries: ["isa-birth-cradle", "isa-signs", "table-spread", "isa-raised"],
              signs: "Speech in the cradle, healing, the dead raised, the table, and his raising"),
        .init(id: "ProphetMuhammadView", name: "Muhammad", arabic: "\u{0645}\u{064F}\u{062D}\u{064E}\u{0645}\u{064E}\u{0651}\u{062F}",
              miracleEntries: ["quran", "moon", "isra"], signs: "The Quran, the splitting of the moon, and more"),
    ]

    /// The prophets whose signs one miracles article covers.
    static func forEntry(_ entryID: String) -> [ProphetSigns] {
        all.filter { $0.miracleEntries.contains(entryID) }
    }

    /// The signs articles for a prophet page, if the library covers him.
    static func forProphet(_ viewID: String) -> ProphetSigns? {
        all.first { $0.id == viewID }
    }
}

// MARK: - Prophet page -> his miracles

/// The section a prophet's page in Pillars & Beliefs shows when the miracles library covers him: one
/// door to the article about his signs. `ProphetViews` has 25 pages and this is added by id, so a
/// prophet with no entry in `ProphetSignsIndex` renders nothing at all.
struct ProphetMiraclesLink: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The prophet page's own view-type name, e.g. "ProphetMusaView".
    let article: String

    /// The page's door, hosted on the page's List (`prophetMiraclesHost`): the destination used to
    /// hang off this Section, and a modifier on a Section inside a List is applied to each child, so
    /// up to seven destinations (header, footer, rows) shared one Bool: a double push, or a push
    /// dropped or popped (Quality Guide G2).
    @Environment(\.prophetMiracleDoor) private var openEntry

    private var entries: [ProphetMiraclesView.Entry] {
        guard let signs = ProphetSignsIndex.forProphet(article) else { return [] }
        return signs.miracleEntries.compactMap { id in ProphetMiraclesView.entries.first { $0.id == id } }
    }

    var body: some View {
        let entries = entries
        if !entries.isEmpty {
            Section(header: ArticleHeader("HIS MIRACLES"),
                    footer: Text("In Miracles of the Prophets, under Al-Islam.")) {
                ForEach(entries) { entry in
                    Button {
                        settings.hapticFeedback()
                        openEntry.wrappedValue = entry
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "staroflife")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(settings.accentColor.color)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.primary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(entry.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The prophet page's miracle door: set by `ProphetMiraclesLink`'s rows, pushed by the page List's one
/// destination (`prophetMiraclesHost`). A constant nil outside a host.
private struct ProphetMiracleDoorKey: EnvironmentKey {
    static let defaultValue: Binding<ProphetMiraclesView.Entry?> = .constant(nil)
}

extension EnvironmentValues {
    var prophetMiracleDoor: Binding<ProphetMiraclesView.Entry?> {
        get { self[ProphetMiracleDoorKey.self] }
        set { self[ProphetMiracleDoorKey.self] = newValue }
    }
}

/// Owns the door and hangs its ONE destination on the page's List (never on a Section or row).
struct ProphetMiraclesHost: ViewModifier {
    @State private var openEntry: ProphetMiraclesView.Entry?

    func body(content: Content) -> some View {
        content
            .environment(\.prophetMiracleDoor, $openEntry)
            .pushDestination(isPresented: Binding(
                get: { openEntry != nil },
                set: { if !$0 { openEntry = nil } }
            )) {
                // Hung outside the prophet page's own search chrome, so it would inherit the section
                // the page was opened on and open hidden, looking for a heading it does not have.
                if let openEntry { ProphetMiracleArticleView(entry: openEntry).environment(\.articleScrollTarget, nil) }
            }
    }
}
#endif
