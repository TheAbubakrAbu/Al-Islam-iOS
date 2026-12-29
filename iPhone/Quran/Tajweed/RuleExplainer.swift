#if os(iOS)
import SwiftUI

// A tapped tajweed rule or stop sign explains itself where it stands (Abu, 2026-12-21: "When i click on a
// stop sign or tajweed rule and in double tap word or anywhere else it applies bring up the popover
// explaining it and have a button to open to see all tajweed rules or all stop signs").
//
// The card is the reader Legend's own (`LegendRuleCard`, `StopSignDetail`), so a rule says the same thing
// everywhere it can be tapped. Under it are the doors: the Legend, opened at that rule or on the signs, and
// the lesson that teaches it. Rows used to push the lesson straight away, a whole page to answer "what is
// this?"; the lesson is still one tap further.

/// What a tap can explain.
enum ExplainedTerm: Hashable {
    /// `LegendRule.id`.
    case rule(String)
    /// `StopSignInfo.key`.
    case sign(String)

    /// The term has a card: an id the Legend does not list is a row that opens its lesson, as before.
    var isListed: Bool {
        switch self {
        case .rule(let id): return LegendRuleSection.rule(id) != nil
        case .sign(let key): return StopSignInfo.all.contains { $0.key == key }
        }
    }
}

/// Anything that names a rule or a sign, as the button that raises its card.
struct ExplainButton<Label: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let term: ExplainedTerm
    /// The kind of the rule the tapped word is: its card leads with that kind.
    var focus: LegendRuleFocus? = nil
    /// The lesson of the Tajweed course that teaches it.
    var lessonID: String? = nil
    @ViewBuilder let label: () -> Label

    /// A page a door of the card leads to, in a sheet over whatever the card stood on.
    private enum Page: Identifiable {
        case all
        case lesson(String)

        var id: String {
            switch self {
            case .all: return "all"
            case .lesson(let id): return id
            }
        }
    }

    @State private var showsCard = false
    @State private var page: Page?

    private var accent: Color { Settings.shared.accentColor.color }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            showsCard.toggle()
        } label: {
            label().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Explains what this means"))
        .cardPopover(isPresented: $showsCard) { card }
        .sheet(item: $page) { page in
            SheetNavigationContainer { destination(page) }
                .smallMediumSheetPresentation(startLarge: true)
        }
        #if DEBUG
        // "-explain <rule id or sign key>": this card, for screenshots.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            guard let index = args.firstIndex(of: "-explain"), args.indices.contains(index + 1) else { return }
            switch term {
            case .rule(let id) where id == args[index + 1], .sign(let id) where id == args[index + 1]:
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showsCard = true }
            default: break
            }
        }
        #endif
    }

    // MARK: The card

    /// Its own height where there is room above or below the row, and a scroll where there is not. The
    /// doors stand under it either way, never scrolled out of sight.
    private var card: some View {
        VStack(spacing: 0) {
            LegendCardBody { explanation }
            Divider()
            doors
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
        .popoverCardWidth(LegendMetrics.cardWidth)
    }

    private var explanation: some View {
        Group {
            switch term {
            case .rule(let id):
                if let rule = LegendRuleSection.rule(id) { LegendRuleCard(rule: rule, focus: focus) }
            case .sign(let key):
                if let sign = StopSignInfo.all.first(where: { $0.key == key }) {
                    StopSignDetail(sign: sign, accent: accent)
                }
            }
        }
    }

    private var doors: some View {
        VStack(spacing: 8) {
            switch term {
            case .rule:
                door(String(localized: "All Tajweed Rules"), systemImage: "paintpalette", to: .all)
            case .sign:
                door(String(localized: "All Stop Signs"), systemImage: "hand.raised", to: .all)
            }
            if let lessonID, TajweedLessonsStore.isBundled {
                door(String(localized: "Open the Lesson"), systemImage: "text.book.closed", to: .lesson(lessonID))
            }
        }
    }

    /// Closes the card and opens the page as the card fades.
    private func door(_ title: String, systemImage: String, to page: Page) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            showsCard = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.page = page }
        } label: {
            SwiftUI.Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .foregroundColor(accent)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.14)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func destination(_ page: Page) -> some View {
        switch (page, term) {
        case (.lesson(let id), _):
            TajweedLessonScreen(lessonID: id).sheetDismissToolbar()
        case (.all, .rule(let id)):
            TajweedLegendView(opensAt: id)
        case (.all, .sign):
            QuranStopSignsLegendView().sheetDismissToolbar()
        }
    }
}

/// A row that names a tajweed rule: a tap raises the rule's card. A row about something with no card of its
/// own (a word Hafs reads his own way) opens its lesson instead, and one with neither is a plain row. The
/// mark at its end says which: an "i" for the card, a chevron for a page.
struct ExplainedRuleRow<Row: View>: View {
    /// `LegendRule.id`.
    let ruleID: String?
    /// The kind of that rule the row's word is.
    var focus: LegendRuleFocus? = nil
    let lessonID: String?
    @ViewBuilder let row: () -> Row

    var body: some View {
        if let ruleID, ExplainedTerm.rule(ruleID).isListed {
            ExplainButton(term: .rule(ruleID), focus: focus, lessonID: lessonID) { ExplainMark(alignment: .top) { row() } }
        } else if let lessonID, TajweedLessonsStore.isBundled {
            TajweedLessonLink(lessonID: lessonID) {
                ExplainMark(symbol: "chevron.forward", alignment: .top) { row() }.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens its lesson in the Tajweed course"))
        } else {
            // The mark's room is kept, so the Arabic names down the card's edge stay in one line.
            ExplainMark(symbol: nil) { row() }
        }
    }
}

/// A tappable row's content with its mark at the end: the "i" of a card by default, nil for the mark's
/// room alone.
struct ExplainMark<Row: View>: View {
    var symbol: String? = "info.circle"
    var alignment: VerticalAlignment = .center
    @ViewBuilder let row: () -> Row

    var body: some View {
        HStack(alignment: alignment, spacing: 8) {
            row()
            Image(systemName: symbol ?? "info.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .frame(width: 18)
                // Beside the first line of a row that has more under it, the rule's name.
                .padding(.top, alignment == .top ? 3 : 0)
                .opacity(symbol == nil ? 0 : 1)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Which rule a row is about

extension TajweedWordRule {
    /// The Legend's entry for this rule on this word: what set it off says it best (one color stands for
    /// several rules), then the rule its color stands for.
    func legendRuleID(cause: TajweedRuleCause?) -> String? {
        if let cause { return cause.legendRuleID }
        switch alias {
        case .idghamWithGhunnah: return "idghaamGhunnah"
        case .ikhfaaShafawi: return "ikhfaaShafawi"
        case nil: return LegendRule.standsFor[category]
        }
    }
}

extension TajweedRuleCause {
    var legendRuleID: String {
        switch kind {
        case .noonMerge(ghunnah: true, _): return "idghaamGhunnah"
        case .noonMerge(ghunnah: false, _): return "idghaamBilaaGhunnah"
        case .noonHidden(let heavy): return heavy ? "ikhfaaHeavy" : "ikhfaaLight"
        case .noonToMeem: return "iqlaab"
        case .meemMerge: return "idghaamShafawi"
        case .meemHidden: return "ikhfaaShafawi"
        case .shaddahGhunnah:
            let letter = bases.indices.contains(paintedIndex) ? bases[paintedIndex] : bases.first
            return letter == "م" ? "meemMushaddadah" : "noonMushaddadah"
        case .ghunnahReceived(let fromMeem): return fromMeem ? "idghaamShafawi" : "idghaamGhunnah"
        case .sunLetter: return "laamShamsiyyah"
        case .bounceSukoon: return "qalqalahSughra"
        case .bounceStop: return "qalqalahKubra"
        case .bounceStopDoubled: return "qalqalahAkbar"
        case .heavyLetter: return "heavyLetters"
        case .heavyRaa: return "raaHeavy"
        case .heavyLaam: return "laamAllah"
        case .longVowel: return "maddTabee"
        case .smallLongVowel: return "maddSmall"
        case .maddSeparated: return "munfasil"
        case .maddSeparatedInOne: return "munfasilHukmi"
        case .maddConnected: return "muttasil"
        case .maddNecessary, .maddQuestion: return "laazimKalimi"
        case .maddNecessaryLetter: return "laazimHarfi"
        case .silah: return "silahSughra"
        case .silahBeforeHamzah: return "silahKubra"
        case .maddStop: return "aarid"
        case .leenStop: return "leen"
        case .connectingAlif: return "hamzatWasl"
        case .silentPluralAlif, .silentLetter, .silentSecondYaa: return "harfZaaid"
        case .silentTanweenSeat: return "tanweenAlif"
        case .droppedBeforeWasl: return "longVowelDropped"
        case .stopOnlyAlif: return "sevenAlifs"
        case .mergedLetter: return mergedLettersRuleID
        case .smallAlifSeat: return "alifSeat"
        case .hamzaThenAlif: return "maddBadal"
        }
    }

    /// The kind of its Legend rule this word is, where that rule lists kinds: the card leads with it. A kind the
    /// word's row already names for itself (`named`) takes the card's names too.
    var legendFocus: LegendRuleFocus? {
        let letter = bases.indices.contains(paintedIndex) ? bases[paintedIndex] : bases.first
        switch kind {
        case .maddQuestion: return LegendRuleFocus(kind: "farq", takesNames: true)
        // Every necessary madd inside a word of the Hafs text is followed by a shaddah, but for ءَآلۡـَٰٔنَ,
        // which is `maddQuestion`.
        case .maddNecessary: return LegendRuleFocus(kind: "muthaqqal")
        case .maddSeparatedInOne(let particle): return LegendRuleFocus(kind: particle == .call ? "yaa" : "haa")
        case .noonMerge(ghunnah: true, let complete): return LegendRuleFocus(kind: complete ? "kaamil" : "naaqis")
        case .heavyLaam: return LegendRuleFocus(kind: "heavy")
        case .silentSecondYaa: return LegendRuleFocus(kind: "yaa")
        case .silentLetter:
            switch letter {
            case "ا": return LegendRuleFocus(kind: "alif")
            case "و": return LegendRuleFocus(kind: "waaw")
            case "ي", "ى": return LegendRuleFocus(kind: "yaa")
            default: return nil
            }
        default: return nil
        }
    }

    /// Two alike, two from one place in the mouth, or two from places close to each other.
    private var mergedLettersRuleID: String {
        guard bases.count > 1 else { return "mutamaathilayn" }
        if bases[0] == bases[1] { return "mutamaathilayn" }
        let close: [Set<Character>] = [["ق", "ك"], ["ل", "ر"]]
        return close.contains([bases[0], bases[1]]) ? "mutaqaaribayn" : "mutajaanisayn"
    }
}

extension TajweedLetterWeight {
    var legendRuleID: String {
        switch base {
        case "ر": return kind == .light ? "raaLight" : "raaHeavy"
        case "ل": return "laamAllah"
        default: return "heavyLetters"
        }
    }

    /// Heavy or light, on the laam of the Name: that card lists the two.
    var legendFocus: LegendRuleFocus? {
        base == "ل" ? LegendRuleFocus(kind: kind == .light ? "light" : "heavy") : nil
    }
}

extension TajweedReadingNote {
    /// Nil for a note about one word's own reading, which no rule of the Legend is.
    var legendRuleID: String? {
        switch kind {
        case .clearNoon: return "idhaarHalqi"
        case .clearNoonOneWord: return "idhaarMutlaq"
        case .clearMeem: return "idhaarShafawi"
        case .moonLetter: return "laamQamariyyah"
        case .firstLaamOfAllah: return "laamAllah"
        case .lesserQalqalah: return "qalqalahSughra"
        case .greaterQalqalah, .stopQalqalah: return "qalqalahKubra"
        case .softLetter, .stopLeen: return "leen"
        case .heavyAlif: return "alifFollows"
        case .maddBadal: return "maddBadal"
        case .mergedSame: return "mutamaathilayn"
        case .mergedSameExit: return "mutajaanisayn"
        case .mergedClose: return "mutaqaaribayn"
        case .mergedIncomplete: return "idghaamNaaqis"
        case .tanweenMeem: return "iqlaab"
        case .longVowelDropped: return "longVowelDropped"
        case .alifAtStop: return "sevenAlifs"
        case .startFatha, .startKasra, .startDamma: return "hamzatWasl"
        case .stopIwad: return "maddIwad"
        case .stopMadd: return "aarid"
        case .stopRaaHeavy, .stopRaaLight, .stopRaaEitherWay: return "raaStop"
        case .tanweenStacked, .tanweenStaggered, .stopTaaMarbootah, .saadAsSeen, .saadOrSeen, .ishmam,
             .softHamzah, .fathaOrDamma, .pauseOrMerge, .pauseKeepsClear, .raaEitherWay, .startSingle,
             .startEitherWay, .stopTanweenDropped, .stopDoubled, .stopEitherWay:
            return nil
        }
    }

    /// The kind of its rule the note is about, where the rule's card lists more than one.
    var legendFocus: LegendRuleFocus? {
        kind == .firstLaamOfAllah ? LegendRuleFocus(kind: "first") : nil
    }
}
#endif
