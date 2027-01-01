#if os(iOS)
import SwiftUI
import Charts

/// The zakah calculator: enter what you own, subtract what is due now, and a fortieth of the rest is
/// owed once it has sat at or above the nisab for a lunar year. It does no currency conversion and
/// fetches no metal prices; every field is a plain amount in the user's own currency, and the nisab
/// is worked out from a price per gram the user looks up.
/// (`ZakahView` is taken - that's the Pillars & Beliefs page ABOUT zakah, in PillarViews.swift.)
struct ZakahCalculatorView: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Which metal sets the threshold. Silver is the default because it is nearly always the lower
    /// of the two, and the lower one takes in more payers: the reading Ibn Baz and the Permanent
    /// Committee gave for banknotes, which have no metal of their own.
    private enum NisabBasis: String, CaseIterable {
        case silver, gold, custom

        var label: String {
            switch self {
            case .silver: return String(localized: "Silver")
            case .gold: return String(localized: "Gold")
            case .custom: return String(localized: "Enter it")
            }
        }

        /// Twenty mithqal of gold and a hundred and forty of silver, at Ibn Uthaymeen's weights (Majmu' al-Fatawa 18/138). Ibn Baz weighed them at 92 g and 644 g.
        var grams: Double {
            switch self {
            case .silver: return 595
            case .gold: return 85
            case .custom: return 0
            }
        }
    }

    /// A lunar year is the year zakah is measured in. Somebody who counts on the Gregorian calendar
    /// pays over eleven extra days each year, so the rate is raised to keep the two equal: the
    /// correction contemporary fatwa bodies settled on.
    private enum YearBasis: String, CaseIterable {
        case lunar, solar

        var label: String { self == .lunar ? String(localized: "Lunar year") : String(localized: "Solar year") }
        var rate: Double { self == .lunar ? 0.025 : 0.02577 }
        /// "2.5%" and "2.577%", written the way the interface writes a percentage.
        var rateText: String { rate.formatted(.percent.precision(.fractionLength(0...3))) }
    }

    // Persisted so a work-in-progress calculation survives leaving the screen. Stored as strings
    // because they back TextFields directly; parsing happens in one place (`amount(_:)`).
    @AppStorage("zakahCash") private var cash = ""
    @AppStorage("zakahGold") private var gold = ""
    @AppStorage("zakahSilver") private var silver = ""
    @AppStorage("zakahTradeShares") private var tradeShares = ""
    @AppStorage("zakahLongShares") private var longShares = ""
    @AppStorage("zakahBusiness") private var business = ""
    @AppStorage("zakahOwedToYou") private var owedToYou = ""
    @AppStorage("zakahDebts") private var debts = ""

    @AppStorage("zakahNisabBasis") private var nisabBasisRaw = NisabBasis.silver.rawValue
    /// One price per metal. A single field (`zakahMetalPrice`) used to serve both: the gold price
    /// typed for a gold nisab was multiplied by silver's 595 grams the moment the basis changed,
    /// and a threshold seven times too high said "Nothing due". The old key is read once more, by
    /// `migrateMetalPrice`.
    @AppStorage("zakahGoldPrice") private var goldPrice = ""
    @AppStorage("zakahSilverPrice") private var silverPrice = ""
    @AppStorage("zakahMetalPrice") private var legacyMetalPrice = ""
    @AppStorage("zakahNisab") private var customNisab = ""
    @AppStorage("zakahYearBasis") private var yearBasisRaw = YearBasis.lunar.rawValue

    @AppStorage("zakahFitrPeople") private var fitrPeople = 1
    @AppStorage("zakahFitrCost") private var fitrCost = ""

    @FocusState private var focusedField: Bool

    /// The four less common asset rows. Starts open when any of them already has a figure, so a
    /// calculation saved earlier is never hidden behind a closed disclosure.
    @State private var showMoreAssets = false

    private var nisabBasis: NisabBasis { NisabBasis(rawValue: nisabBasisRaw) ?? .silver }
    private var yearBasis: YearBasis { YearBasis(rawValue: yearBasisRaw) ?? .lunar }

    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    /// Any keyboard's digits and either separator convention (`TypedAmount`, A11).
    private func amount(_ text: String) -> Double {
        TypedAmount.parse(text)
    }

    private var totalAssets: Double {
        [cash, gold, silver, tradeShares, longShares, business, owedToYou].map(amount).reduce(0, +)
    }

    private var debtsDue: Double { amount(debts) }
    private var netWealth: Double { max(totalAssets - debtsDue, 0) }

    /// The threshold in the user's own currency: grams of metal times the price they looked up, or
    /// a figure they entered themselves.
    private var nisabValue: Double {
        switch nisabBasis {
        case .custom: return amount(customNisab)
        case .gold: return amount(goldPrice) * nisabBasis.grams
        case .silver: return amount(silverPrice) * nisabBasis.grams
        }
    }

    /// The single old price belonged to whichever metal was chosen when it was typed, so it goes to
    /// that metal (never over a price already there) and the old key is emptied. Under a custom
    /// threshold nothing says which metal it was, and it is dropped rather than guessed.
    private func migrateMetalPrice() {
        guard !legacyMetalPrice.isEmpty else { return }
        switch nisabBasis {
        case .gold: if goldPrice.isEmpty { goldPrice = legacyMetalPrice }
        case .silver: if silverPrice.isEmpty { silverPrice = legacyMetalPrice }
        case .custom: break
        }
        legacyMetalPrice = ""
    }

    /// 4.6.2 and 4.6.3 had one field for gold and silver, one for every investment, and a threshold typed in
    /// currency with no metal to choose. After an update the first two were read by nothing, so the total
    /// quietly left them out (2026-12-26). Moved once, never over a figure typed since, and the old key goes.
    /// True when an investment came over, whose row sits behind More.
    @discardableResult
    static func carryOverOldFigures(in defaults: UserDefaults = .standard) -> Bool {
        func text(_ key: String) -> String { defaults.string(forKey: key) ?? "" }
        func move(_ old: String, to new: String, unless other: String) -> Bool {
            let figure = text(old)
            guard !figure.isEmpty else { return false }
            defaults.removeObject(forKey: old)
            guard text(new).isEmpty, text(other).isEmpty else { return false }
            defaults.set(figure, forKey: new)
            return true
        }
        _ = move("zakahGoldSilver", to: "zakahGold", unless: "zakahSilver")
        // Silver is where the metal picker starts, so nothing is stored until it is touched: a price typed since
        // then was typed for silver, and the older threshold stays out of it.
        if !text("zakahNisab").isEmpty, defaults.object(forKey: "zakahNisabBasis") == nil,
           text("zakahSilverPrice").isEmpty, text("zakahMetalPrice").isEmpty {
            defaults.set(NisabBasis.custom.rawValue, forKey: "zakahNisabBasis")
        }
        return move("zakahInvestments", to: "zakahTradeShares", unless: "zakahLongShares")
    }

    /// Below-nisab only when the threshold is actually known; with the price field empty the
    /// calculator doesn't pretend to know it and simply shows the fortieth.
    private var knowsNisab: Bool { nisabValue > 0 }
    private var isBelowNisab: Bool { knowsNisab && netWealth < nisabValue }

    private var zakahDue: Double { netWealth * yearBasis.rate }
    /// The same sum with nothing taken off for the debt, because whether a debt cancels zakah on
    /// wealth already in hand is a real difference among the scholars.
    private var zakahBeforeDebts: Double { totalAssets * yearBasis.rate }

    /// The result card as text, for Share Summary: what is due, then the working the card shows.
    private var shareSummary: String {
        var lines = [isBelowNisab ? String(localized: "Nothing due")
                                  : "\(String(localized: "Zakaah due (\(yearBasis.rateText))")): \(formatted(zakahDue))"]
        if totalAssets > 0 {
            lines.append("\(String(localized: "Total assets")): \(formatted(totalAssets))")
            if debtsDue > 0 { lines.append("\(String(localized: "Less debts due")): \(formatted(-debtsDue))") }
            if knowsNisab { lines.append("\(String(localized: "NiSaab")): \(formatted(nisabValue))") }
        }
        return lines.joined(separator: "\n")
    }

    private func formatted(_ value: Double) -> String {
        Self.currencyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    /// "-zakahSection <name>": render one section alone. Everything below the nisab picker sits
    /// past the fold on a phone, and a simulator screenshot cannot scroll, so this is how the lower
    /// half gets verified headlessly.
    private func shows(_ name: String) -> Bool {
        #if DEBUG
        return Self.debugSection == nil || Self.debugSection == name
        #else
        return true
        #endif
    }

    #if DEBUG
    private static let debugSection: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-zakahSection"),
              index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }()
    #endif

    var body: some View {
        ScrollViewReader { proxy in
        List {
            Group {
                // The ANSWER first (Abu, 2026-09-19). The old order put seven empty amount rows and
                // ~340 words of footer between the reader and the number they opened the screen for.
                // The hero above it is short on purpose: the answer stays on the first screen.
                #if os(iOS)
                if shows("result") {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: String(localized: "THE THIRD PILLAR"),
                        systemImage: "chart.pie.fill",
                        headline: String(localized: "Take, [O, Muhammad], from their wealth a charity by which you purify them and cause them increase."),
                        source: String(localized: "Quran 9:103"),
                        message: String(localized: "Enter what you own and what you owe. The calculator weighs it against the niSaab and works out what is due, with zakaat al-fiTr beside it."),
                        stats: [
                            ResourceHeroStat(YearBasis.lunar.rateText, String(localized: "the rate")),
                            ResourceHeroStat(String(localized: "1 year"), String(localized: "held (hawl)")),
                            ResourceHeroStat("8".localizedDigits, String(localized: "recipient groups")),
                        ]
                    ) {
                        ZakahQuarterTenthArt()
                    }.folding(.message).learnMore(proxy))
                }
                #endif
                if shows("result") { resultSection }
                if shows("assets") { assetsSection }
                if shows("liabilities") { liabilitiesSection }
                if shows("nisab") { nisabSection }
                if shows("year") { yearSection }
                if shows("fitr") { fitrDoorSection }
                #if os(iOS)
                // After the figures, which come first on a calculator.
                if shows("pictures") {
                    InPicturesSection {
                        NavigationLink(destination: LazyDestination { ZakahPicturesView() }) {
                            PictureDoorLabel(title: String(localized: "Zakaah in Pictures"),
                                             caption: String(localized: "Out of every forty, the niSaab to size, the eight it goes to, and what a herd owes")) {
                                FortyCoinsPlate()
                            }
                        }
                    }
                }
                #endif
                if shows("other") { otherZakahSection }
                if shows("notes") { notesSection }

                // A calculator answers "how much". These answer "what is this, and why"
                // (Abu, 2026-09-19: link the tools to what they are), as the libraries' ALSO IN THE APP.
                #if os(iOS)
                if shows("about") {
                    AlsoInTheAppSection(doors: [.article("ZakahView"), .article("HowToZakahView"), .article("IslamPillarView")])
                }
                #endif
            }
            .themedListRowBackground()
        }
        .islamPageBar(resource: "zakahCalculator")
        .navigationTitle("Zakaah Calculator")
        .applyConditionalListStyle()
        .onAppear {
            let broughtInvestments = Self.carryOverOldFigures()
            migrateMetalPrice()
            if broughtInvestments || otherAssetsTotal > 0 { showMoreAssets = true }
        }
        #if DEBUG
        // "-focusAmount": focus the amount fields after appear (keyboard toolbar screenshot runs).
        // "-zakahSeed": a worked example, for screenshot runs.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-zakahSeed") {
                cash = "12000"; gold = "4500"; silver = ""; tradeShares = "3000"
                longShares = ""; business = "1500"; owedToYou = "800"; debts = "2000"
                nisabBasisRaw = NisabBasis.silver.rawValue
                silverPrice = "0.95"
                fitrPeople = 4
                fitrCost = "12"
            }
            if arguments.contains("-focusAmount") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { focusedField = true }
            }
        }
        #endif
        .toolbar {
            // Content only while a field is focused: with no keyboard up, SwiftUI laid the accessory
            // bar's item out with a negative width ("Invalid frame dimension" runtime issue; see
            // InheritanceView, lldb-verified 2026-09-04).
            ToolbarItemGroup(placement: .keyboard) {
                if focusedField {
                    Spacer(minLength: 0)
                    KeyboardDoneButton { focusedField = false }
                }
            }
        }
        }
    }

    // MARK: What you own

    private var assetsSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "WHAT YOU OWN"), icon: "banknote")) {
            // The three most people need are always here; the other four are behind a disclosure
            // (Abu, 2026-09-19 - seven rows of "0" was most of the first screen). It opens by
            // itself when any of them already holds a figure, so a saved calculation is never hidden.
            amountRow(String(localized: "Cash & bank balances"), systemImage: "banknote", text: $cash)
            amountRow(String(localized: "Gold you own"), systemImage: "circle.hexagongrid", text: $gold)
            amountRow(String(localized: "Silver you own"), systemImage: "circle.grid.cross", text: $silver)

            DisclosureGroup(isExpanded: $showMoreAssets) {
                amountRow(String(localized: "Shares held to trade"), systemImage: "chart.line.uptrend.xyaxis", text: $tradeShares)
                amountRow(String(localized: "Long-term shares"), systemImage: "building.columns", text: $longShares)
                amountRow(String(localized: "Business stock"), systemImage: "shippingbox", text: $business)
                amountRow(String(localized: "Money owed to you"), systemImage: "person.crop.circle.badge.checkmark", text: $owedToYou)
            } label: {
                HStack {
                    Text("Shares, business, money owed")
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    if otherAssetsTotal > 0 && !showMoreAssets {
                        Text(formatted(otherAssetsTotal))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.accent2)
                    }
                }
            }
            .tint(settings.accentColor.color)

            ExplainerButton(
                title: String(localized: "What counts, and what does not"),
                body_: String(localized: "What you have held for a full lunar year, in your own currency. Your home, your car, your furniture and the tools you work with are not zakaatable, and neither is a pension you cannot draw on yet.\n\nGold and silver count whatever they are for, jewellery included, even a woman's own jewellery kept for wearing. Abu Hanifah held it is due; Malik, ash-Shaafi\u{2018}i and Ahmad exempted jewellery kept for lawful use. Ibn Baz, al-Albani and the Permanent Committee held it is due, on the hadith of the woman whose daughter wore two heavy gold bangles and who was asked \u{201C}Do you pay the zakaah on this?\u{201D} (Abu Dawud 1563). This calculator follows that view; if you follow the other, leave the field empty.\n\nA debt somebody owes YOU and you expect back counts every year, as if it were in your hand. A debt on somebody who denies it or cannot pay is not counted until you actually receive it, and then for one year.\n\nShares bought to trade are counted at today's market value. Shares held for the long term are counted on the zakaatable assets of the company behind them, not on the share price, so enter that part alone. Business stock is valued at what you would sell it for today, not what you paid."),
                caption: String(localized: "Held for a lunar year. Your home, car and tools are not counted.")
            )
        }
    }

    private var otherAssetsTotal: Double {
        [tradeShares, longShares, business, owedToYou].map(amount).reduce(0, +)
    }

    private var liabilitiesSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "WHAT YOU OWE"), icon: "creditcard")) {
            amountRow(String(localized: "Debts due now"), systemImage: "creditcard", text: $debts)

            ExplainerButton(
                title: String(localized: "Which debts come off"),
                body_: String(localized: "Only what is actually due now: this month's bills, this year's instalments, a debt somebody can demand today. A mortgage stretching over twenty years is not subtracted whole, or almost nobody would ever pay zakaah again."),
                caption: String(localized: "Only what is due now, not a whole mortgage.")
            )
        }
    }

    // MARK: The threshold

    private var nisabSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "THE THRESHOLD (NISAAB)"), icon: "scalemass")) {
            Picker("NiSaab basis", selection: $nisabBasisRaw) {
                ForEach(NisabBasis.allCases, id: \.rawValue) { basis in
                    Text(basis.label).tag(basis.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.vertical, 2)

            if nisabBasis == .custom {
                amountRow(String(localized: "NiSaab threshold"), systemImage: "scalemass", text: $customNisab)
            } else {
                amountRow(nisabBasis == .gold ? String(localized: "Gold price per gram") : String(localized: "Silver price per gram"),
                          systemImage: "tag", text: nisabBasis == .gold ? $goldPrice : $silverPrice)

                HStack {
                    Text("NiSaab (\(Int(nisabBasis.grams))g)")
                        .font(.subheadline)
                    Spacer()
                    Text(knowsNisab ? formatted(nisabValue) : String(localized: "Enter a price"))
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(knowsNisab ? .primary : .secondary)
                }
            }

            ExplainerButton(title: String(localized: "About the niSaab"), body_: nisabFooter,
                            caption: nisabCaption)
        }
    }

    /// The one line that stays on the screen; the rest is behind the explainer.
    private var nisabCaption: String {
        switch nisabBasis {
        case .silver: return String(localized: "595g of silver: nearly always the lower of the two, and the better one for the poor.")
        case .gold:   return String(localized: "85g of gold, twenty mithqaal.")
        case .custom: return String(localized: "Enter the threshold directly, or leave it empty to skip the check.")
        }
    }

    private var nisabFooter: String {
        switch nisabBasis {
        case .silver:
            return String(localized: "The silver niSaab is 595g, and it is nearly always the lower of the two. Banknotes are not gold or silver, so they are measured against whichever niSaab is lower: that takes in more payers and is the better of the two for the poor, which is how Ibn Baz and the Permanent Committee read it. Look up today's silver price per gram and enter it.")
        case .gold:
            return String(localized: "The gold niSaab is 85g, twenty mithqaal. Look up today's gold price per gram and enter it. Gold you actually own is measured against this one; for cash, most scholars use the lower threshold instead.")
        case .custom:
            return String(localized: "Enter the threshold directly if you already know it in your currency. Leave it empty to skip the check and just see the fortieth.")
        }
    }

    private var yearSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "THE YEAR"), icon: "calendar")) {
            Picker("Year", selection: $yearBasisRaw) {
                ForEach(YearBasis.allCases, id: \.rawValue) { basis in
                    Text(basis.label).tag(basis.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.vertical, 2)

            ExplainerButton(
                title: String(localized: "Why a lunar year"),
                body_: String(localized: "Zakaah falls due when wealth has been at or above the niSaab for one full lunar year (Hawl). If it drops below the niSaab during the year, the year starts again once it reaches the niSaab: the view of Malik, ash-Shafi‘i, Ahmad and most scholars. Abu Hanifah held that only the two ends of the year matter. If you count your year on the Gregorian calendar instead, the rate is raised to 2.577% to make up the eleven extra days."),
                caption: yearBasis == .lunar ? String(localized: "A fortieth, once the wealth has sat a lunar year.") : String(localized: "2.577%, to make up the eleven days a solar year adds.")
            )
        }
    }

    // MARK: The answer

    private var resultSection: some View {
        Section {
            CalculatorResultCard(
                title: isBelowNisab ? String(localized: "Nothing due") : String(localized: "Zakaah due (\(yearBasis.rateText))"),
                value: isBelowNisab ? formatted(0) : formatted(zakahDue)
            ) {
                if isBelowNisab {
                    Text("Your wealth is below the niSaab, so no zakaah is due on it. Give what you like as Sadaqah instead.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if totalAssets == 0 {
                    Text("Enter what you own below and this updates as you type.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        workingRow(String(localized: "Total assets"), value: totalAssets)
                        if debtsDue > 0 { workingRow(String(localized: "Less debts due"), value: -debtsDue) }
                        if knowsNisab { workingRow(String(localized: "NiSaab"), value: nisabValue) }
                    }
                }
            }
            .contextMenu {
                MenuRow {
                    MenuRowButton(String(localized: "Copy Amount"), systemImage: "doc.on.doc", columns: 2) {
                        AppClipboard.copy(formatted(isBelowNisab ? 0 : zakahDue))
                    }
                    MenuRowButton(String(localized: "Share Summary"), systemImage: "square.and.arrow.up", columns: 2) {
                        AppLinkShare.share(PageShare(link: .resource("zakahCalculator"), title: String(localized: "Zakaah Calculator"),
                                                     sheetTitle: String(localized: "Share Summary"), words: { shareSummary }))
                    }
                }
            }

            if totalAssets > 0 {
                wealthChart
            }

            if !isBelowNisab, debtsDue > 0 {
                ExplainerButton(
                    title: String(localized: "Why two figures?"),
                    body_: String(localized: "Whether a debt cancels the zakaah on wealth already in your hand is a real difference among the scholars, so both are worth knowing. Without deducting the debt you would owe \(formatted(zakahBeforeDebts)). The safer of the two is the larger."),
                    caption: String(localized: "Without deducting the debt: \(formatted(zakahBeforeDebts))")
                )
            } else if isBelowNisab, debtsDue > 0, totalAssets >= nisabValue {
                // Only the debt put the wealth under the threshold. On the view that a debt is not
                // deducted the whole sum is still due, and "Nothing due" alone hid that figure in
                // exactly the case where the two views differ most.
                ExplainerButton(
                    title: String(localized: "Why might something still be due?"),
                    body_: String(localized: "What you own reaches the niSaab; it is only after your debts that it falls below it. Whether a debt cancels the zakaah on wealth already in your hand is a real difference among the scholars. On the view that it does, nothing is due. On the view that it does not, you would owe \(formatted(zakahBeforeDebts)). The safer of the two is the larger."),
                    caption: String(localized: "Without deducting the debt: \(formatted(zakahBeforeDebts))")
                )
            }
        }
    }

    // MARK: The wealth against the threshold

    /// One kind of wealth in the chart. Its colour is its place in `wealthKinds`, never its rank, so a
    /// kind keeps its colour when another is emptied.
    private struct WealthPart: Identifiable {
        let kind: Int
        let name: String
        let value: Double
        var id: Int { kind }
    }

    private var wealthKinds: [(name: String, value: Double)] {
        [(String(localized: "Cash"), amount(cash)),
         (String(localized: "Gold"), amount(gold)),
         (String(localized: "Silver"), amount(silver)),
         (String(localized: "Shares"), amount(tradeShares) + amount(longShares)),
         (String(localized: "Business stock"), amount(business)),
         (String(localized: "Owed to you"), amount(owedToYou))]
    }

    /// What you own, by kind, as one bar; under it what is left after the debts due now; and the
    /// niSaab as a line across both (Abu, 2026-12-06: "add diagrams and whatnot to other places too
    /// everywhere"). The figures stay in the card above: the chart shows where the wealth stands.
    private var wealthChart: some View {
        let kinds = wealthKinds
        let parts = kinds.enumerated().compactMap { index, kind in
            kind.value > 0 ? WealthPart(kind: index, name: kind.name, value: kind.value) : nil
        }
        let own = String(localized: "You own")
        let left = String(localized: "After debts")
        let top = max(totalAssets, knowsNisab ? nisabValue : 0) * 1.06
        return DataChartBlock(title: String(localized: "Your wealth against the niSaab"),
                              note: knowsNisab
                                ? (isBelowNisab
                                   ? String(localized: "What is left after your debts stops short of the line, so nothing is due.")
                                   : String(localized: "What is left after your debts passes the line, so a fortieth of it is due."))
                                : String(localized: "Enter a price for gold or silver below and the niSaab appears as a line.")) {
            VStack(alignment: .leading, spacing: 8) {
                Chart {
                    ForEach(parts) { part in
                        BarMark(x: .value("Amount", part.value), y: .value("Row", own), height: .fixed(20))
                            .foregroundStyle(by: .value("Kind", part.name))
                            .annotation(position: .top, alignment: .leading, spacing: 3) {
                                // The row's name over its start, once.
                                if part.id == parts.first?.id { rowName(own) }
                            }
                            .accessibilityLabel(part.name)
                            .accessibilityValue(formatted(part.value))
                    }
                    if debtsDue > 0 {
                        BarMark(x: .value("Amount", netWealth), y: .value("Row", left), height: .fixed(20))
                            .foregroundStyle(Color.primary.opacity(0.45))
                            .annotation(position: .top, alignment: .leading, spacing: 3) { rowName(left) }
                            .accessibilityLabel(left)
                            .accessibilityValue(formatted(netWealth))
                    }
                    if knowsNisab {
                        RuleMark(x: .value("NiSaab", nisabValue))
                            .foregroundStyle(Color.primary)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .accessibilityLabel(String(localized: "NiSaab"))
                            .accessibilityValue(formatted(nisabValue))
                    }
                }
                // Only the kinds with a figure, each still in its own kind's colour; the legend is drawn
                // below by hand so the niSaab's line can join it.
                .chartForegroundStyleScale(domain: parts.map(\.name),
                                           range: parts.map { DataPalette.categorical($0.kind) })
                .chartLegend(.hidden)
                // Rows are named over their bars, not on an axis (`DataRowChart` on why).
                .chartYAxis(.hidden)
                .chartXScale(domain: 0...max(top, 1))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .top) {
                            if let number = value.as(Double.self) { Text(DataChartFormat.short(number)) }
                        }
                    }
                }
                .dataChartScrub { proxy, location in
                    wealthPoint(proxy, at: location, parts: parts, own: own, left: left)
                }
                .frame(height: debtsDue > 0 ? 130 : 84)

                wealthLegend(parts)
            }
        }
    }

    /// What the finger is over: the niSaab's line when it is close to it, else the kind of wealth under
    /// it on the top bar, or the whole of the bar after the debts.
    private func wealthPoint(_ proxy: ChartProxy, at location: CGPoint, parts: [WealthPart],
                             own: String, left: String) -> DataScrubPoint? {
        if knowsNisab, let line = proxy.position(forX: nisabValue), abs(line - location.x) < 10 {
            return DataScrubPoint(id: "nisab", x: line,
                                  callout: DataCallout(nil, lines: [DataCallout.Line(label: String(localized: "NiSaab"),
                                                                                     value: formatted(nisabValue))]))
        }
        if debtsDue > 0, proxy.value(atY: location.y, as: String.self) == left {
            guard let middle = proxy.position(forX: netWealth / 2) else { return nil }
            return DataScrubPoint(id: "left", x: middle,
                                  callout: DataCallout(nil, lines: [DataCallout.Line(label: left, value: formatted(netWealth),
                                                                                     color: Color.primary.opacity(0.45))]))
        }
        // The kinds run end to end in their order: the one whose stretch holds the finger's amount.
        guard let amount = proxy.value(atX: location.x, as: Double.self), !parts.isEmpty else { return nil }
        var start = 0.0
        var found = (part: parts[parts.count - 1], start: parts.dropLast().reduce(0) { $0 + $1.value })
        for part in parts {
            if amount < start + part.value {
                found = (part, start)
                break
            }
            start += part.value
        }
        guard let middle = proxy.position(forX: found.start + found.part.value / 2) else { return nil }
        return DataScrubPoint(id: found.part.id, x: middle,
                              callout: DataCallout(own, lines: [DataCallout.Line(label: found.part.name, value: formatted(found.part.value),
                                                                                 color: DataPalette.categorical(found.part.kind))]))
    }

    private func rowName(_ name: String) -> some View {
        Text(name)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.primary)
            .fixedSize()
    }

    /// The kinds in their colours, then the niSaab's dashed line with its figure.
    private func wealthLegend(_ parts: [WealthPart]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(parts) { part in
                HStack(spacing: 5) {
                    Circle().fill(DataPalette.categorical(part.kind)).frame(width: 8, height: 8)
                    Text(part.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            if knowsNisab {
                HStack(spacing: 5) {
                    Path { path in
                        path.move(to: CGPoint(x: 1, y: 0))
                        path.addLine(to: CGPoint(x: 1, y: 11))
                    }
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    .frame(width: 2, height: 11)
                    Text("NiSaab \(formatted(nisabValue))").font(.caption2.weight(.semibold)).lineLimit(1)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func workingRow(_ title: String, value: Double) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(formatted(value))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Zakat al-Fitr

    /// Its own screen, not a section here (Abu, 2026-09-19). Its own footer said it best: "a separate
    /// obligation from the zakah above, and it is not worked out on wealth". A different calculation
    /// on a different basis, sharing a screen with the wealth zakah, was a real part of the confusion.
    private var fitrDoorSection: some View {
        Section {
            NavigationLink(destination: LazyDestination { ZakatAlFitrView() }) {
                SettingsRowLabel(
                    title: String(localized: "Zakaat al-FiTr"),
                    systemImage: "takeoutbag.and.cup.and.straw",
                    subtitle: String(localized: "The Eid obligation, given as food, worked out per person, not on wealth."),
                    subtitleLineLimit: 2
                )
            }
        }
    }

    // MARK: The kinds this screen does not compute

    private var otherZakahSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "OTHER ZAKAAH, NOT COUNTED ABOVE"), icon: "list.bullet")) {
            DataChartBlock(title: String(localized: "How Much Is Due of Each"),
                           note: String(localized: "Livestock goes by the number of head, not by a share.")) {
                DataRowChart(bars: Self.rates, figure: { Self.percent($0.value) })
            }
            .padding(.vertical, 4)
            otherRow(String(localized: "Crops and fruit"),
                     detail: String(localized: "A tenth of what rain or a spring watered, a twentieth of what you paid to irrigate (al-Bukhari 1483). Due on harvest day, with no year to wait out: وَءَاتُوا حَقَّهُۥ يَومَ حَصَادِهِۦ, \"and give its due on the day of its harvest\" (6:141). The threshold is five awsuq, about 612kg of the dried crop.")
                         + " " + String(localized: "That is by Ibn ʿUthaymīn's measure, 2.04kg to the saa'. At the 3kg the Zakāt al-Fiṭr page gives, to be safe, it would be 900kg."))
            otherRow(String(localized: "Grazing livestock"),
                     detail: String(localized: "Camels, cattle and sheep left to graze for most of the year and kept for milk or breeding. The first thresholds are five camels, thirty cattle and forty sheep, and the tables above them are long, so take the herd to someone who knows them."))
            otherRow(String(localized: "Buried treasure (rikaaz)"),
                     detail: String(localized: "A fifth, straight away: وَفِى ٱلرِّكَازِ ٱلخُمُسُ (al-Bukhari 1499). No threshold and no year to wait."))
        }
    }

    /// The rates of the rows below, beside the calculator's own fortieth.
    private static let rates: [DataBar] = [
        (String(localized: "Wealth held a year"), 1.0 / 40), (String(localized: "Crops you irrigate"), 1.0 / 20),
        (String(localized: "Crops rain waters"), 1.0 / 10), (String(localized: "Buried treasure"), 1.0 / 5),
    ].map { DataBar(label: $0.0, value: $0.1, spoken: percent($0.1)) }

    private static func percent(_ share: Double) -> String { share.formatted(.percent.precision(.fractionLength(0 ... 1))) }

    private func otherRow(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(appearance.proseTashkeel(detail).localizedDigits)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    /// The notes as an article section rather than one caption-sized block (Abu, 2026-10-03: "make it
    /// pretty like pillars and beliefs"): what zakah is as the lead card, the sides the calculator
    /// takes as bullets, and the caution as a callout. The words are the old single string's, split at
    /// its paragraph breaks.
    private var notesSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "WHAT THIS ASSUMES"), icon: "info.circle")) {
            ArticleLead(Self.notesLead, eyebrow: String(localized: "IN SHORT"))
                .heroInfo()
            #if os(iOS)
            ArticleFigureCard("zakahCoins").articleCardRow()
            #endif

            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: Self.notesSides)
                    .font(.prose)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(Self.notesPositions, id: \.self) { position in
                    ArticleBullet(verbatim: position)
                }
            }
            .padding(.vertical, 4)

            ArticleCallout(paragraphs: [Self.notesCaution], title: String(localized: "Not a Fatwa"),
                           systemImage: "exclamationmark.triangle.fill")
        }
    }

    static let notesLead = String(localized: "Zakaah is a fortieth of the wealth that has sat with you at or above the niSaab for a lunar year. وَأَقِيمُوا ٱلصَّلَوٰةَ وَءَاتُوا ٱلزَّكَوٰةَ \"And establish prayer and give zakaah\" (2:110). It goes to the eight kinds of people named in 9:60, and not to your parents, your children or your wife, who are yours to support anyway.")

    static let notesSides = String(localized: "Where scholars differ, this calculator takes a side, and you should know which:")

    static let notesPositions = [
        String(localized: "Gold and silver jewellery is counted, even a woman's own jewellery kept for wearing. Abu Hanifah held it is due; Malik, ash-Shafi‘i and Ahmad exempted jewellery kept for lawful use. Ibn Baz, al-Albani and the Permanent Committee held it is due, on the hadith of the woman whose daughter wore two heavy gold bangles and who was asked \"Do you pay the zakaah on this?\" (Abu Dawud 1563). If you follow the other view, leave the field empty."),
        String(localized: "Banknotes are measured against the lower of the two niSaabs, which is silver."),
        String(localized: "A debt somebody owes YOU and you expect back counts every year, as if it were in your hand. A debt on somebody who denies it or cannot pay is not counted until you actually receive it, and then for one year."),
        String(localized: "Shares bought to trade are counted at today's market value. Shares held for the long term are counted on the zakaatable assets of the company behind them, not on the share price, so enter that part alone."),
        String(localized: "Business stock is valued at what you would sell it for today, not what you paid."),
    ]

    static let notesCaution = String(localized: "This is a quick guide for the ordinary case, and nothing more. It is not a fatwa. Property held to rent, a business with debtors and creditors on both sides, retirement accounts, crops, livestock, gold mixed with stones, a year you are unsure of: every one of those needs a knowledgeable scholar of Ahl as-Sunnah wa al-Jamaa‘ah who can hear your actual situation. Ask one before you rely on this number.")

    // MARK: Rows

    private func amountRow(_ title: String, systemImage: String, text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .foregroundColor(settings.accentColor.color)
                .frame(width: 24, alignment: .center)

            Text(title)
                .font(.subheadline)
                // Wraps before it scales: at the large text sizes "Cash & bank balances" was
                // "Cash & bank bala..." beside the amount field. A third line before any shrinking,
                // and then only a little.
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 8)

            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.subheadline.monospacedDigit())
                .frame(maxWidth: 120)
                .focused($focusedField)
        }
        .padding(.vertical, 2)
    }

    private func resultRow(_ title: String, value: Double) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)

            Spacer()

            Text(formatted(value))
                .font(.subheadline.monospacedDigit())
                .foregroundColor(.primary)
        }
    }
}

#Preview {
    AlIslamPreviewContainer {
        ZakahCalculatorView()
    }
}
#endif
