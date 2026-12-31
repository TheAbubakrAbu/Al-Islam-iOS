#if os(iOS)
import SwiftUI

/// Zakat al-Fitr, on its own screen.
///
/// It used to be a section at the foot of the wealth calculator, which is where a lot of the
/// confusion came from (Abu, 2026-09-19): it is a different obligation, on a different basis, with
/// a different unit. Nothing here is worked out on wealth - it is one sa' of food per person, and
/// the money field exists only to tell you what that food will cost.
///
/// The position followed is the one Ibn Baz, Ibn 'Uthaymin and the Permanent Committee held: it is
/// given as FOOD, not as its price.
struct ZakatAlFitrView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @AppStorage("zakahFitrPeople") private var fitrPeople = 1
    @AppStorage("zakahFitrCost") private var fitrCost = ""

    @FocusState private var focusedField: Bool

    /// One sa' is about 3 kg of rice or dates.
    private static let kilosPerSa: Double = 3

    private var totalKilos: Int { Int((Double(fitrPeople) * Self.kilosPerSa).rounded()) }

    /// Any keyboard's digits and either separator convention (`TypedAmount`, A11).
    private func amount(_ text: String) -> Double {
        TypedAmount.parse(text)
    }

    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private func formatted(_ value: Double) -> String {
        Self.currencyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    var body: some View {
        List {
            Group {
                Section {
                    CalculatorResultCard(title: String(localized: "Food to give"),
                                         value: String(localized: "\(fitrPeople) sa\u{2018}")) {
                        VStack(alignment: .leading, spacing: 4) {
                            FitrSacks(people: fitrPeople)
                                .padding(.vertical, 6)

                            Text("About \(totalKilos) kg of the staple your household eats: rice, dates, flour.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            if amount(fitrCost) > 0 {
                                Text("Roughly \(formatted(amount(fitrCost) * Double(fitrPeople))) to buy.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section(header: Text("YOUR HOUSEHOLD")) {
                    Stepper(value: $fitrPeople, in: 1...30) {
                        HStack {
                            // A third line before any shrinking, and then only a little.
                            Text("People you are responsible for")
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: 8)
                            Text("\(fitrPeople)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundColor(settings.accentColor.accent2)
                        }
                    }
                    .padding(.vertical, 2)

                    HStack(spacing: 10) {
                        Image(systemName: "cart")
                            .foregroundColor(settings.accentColor.color)
                            .frame(width: 24)

                        Text("Cost of one sa\u{2018} locally")
                            .font(.subheadline)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .minimumScaleFactor(0.85)

                        Spacer(minLength: 8)

                        TextField("0", text: $fitrCost)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.subheadline.monospacedDigit())
                            .frame(maxWidth: 120)
                            .focused($focusedField)
                    }
                    .padding(.vertical, 2)

                    ExplainerButton(
                        title: String(localized: "Why the cost is only a guide"),
                        body_: String(localized: "Ibn Baz, Ibn \u{2018}Uthaymin and the Permanent Committee all held that zakaat al-FiTr must be given as FOOD and not as its price; Abu Hanifah allowed the money. This app follows the first view, so the amount here is only to tell you what the food will run to; it is not the thing you give."),
                        caption: String(localized: "Given as food, not money. The cost is only so you can budget for it.")
                    )
                }

                // The two explaining sections in the article kit, the way the Pillars & Beliefs pages
                // read (Abu, 2026-10-03): what it is as the lead card, the early-giving allowance as a
                // callout. The words are unchanged.
                Section(header: Text("WHAT IT IS")) {
                    ArticleLead(String(localized: "A separate obligation from the zakaah on wealth, and it is not worked out on wealth at all. One sa\u{2018} of the staple food people eat, for every person you are responsible for, given before the Eid prayer."),
                                eyebrow: String(localized: "IN SHORT"))

                    ScriptureQuote(hadith: "bukhari:1503", cite: "Ṣaḥīḥ al-Bukhārī 1503",
                                   arabic: 29...62, english: 0...47)
                }

                Section(header: Text("WHEN TO GIVE IT")) {
                    FitrTimeLine()

                    Text(verbatim: String(localized: "Before the Eid prayer. Ibn \u{2018}Abbas said the Prophet (peace and blessings be upon him) made it obligatory as a purification for the fasting person from idle talk and obscenity, and as food for the poor: whoever gives it before the prayer, it is an accepted zakaah, and whoever gives it after the prayer, it is one charity among charities (Sunan Abi Dawud 1609; graded hasan by al-Albani).").localizedDigits)
                        .font(.prose)
                        .fixedSize(horizontal: false, vertical: true)

                    ArticleCallout(paragraphs: [String(localized: "It may be given a day or two early, as Ibn \u{2018}Umar and the people of his time used to do (Sahih al-Bukhari 1511), so that it reaches the poor in time for the day itself.")],
                                   title: String(localized: "A Day or Two Early"), systemImage: "calendar.badge.clock")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "zakahCalculator")
        .navigationTitle("Zakaat al-FiTr")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if focusedField {
                    Spacer(minLength: 0)
                    KeyboardDoneButton { focusedField = false }
                }
            }
        }
    }
}

// MARK: - One sack a person

/// The food as it would stand by the door: one tied sack for each person, smaller as the household grows so
/// thirty still fit in three rows.
private struct FitrSacks: View {
    @Environment(\.appearance) private var appearance
    let people: Int

    private var side: CGFloat { people <= 6 ? 44 : people <= 14 ? 34 : 26 }

    var body: some View {
        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
            ForEach(0..<people, id: \.self) { _ in
                SackShape()
                    .fill(appearance.accent.opacity(0.22))
                    .overlay(SackShape().stroke(appearance.accent, lineWidth: 1.5))
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(appearance.accent)
                            .frame(width: side * 0.36, height: side * 0.08)
                            .offset(y: side * 0.24)
                    }
                    .frame(width: side, height: side)
            }
        }
        // The value above and the line below say the same thing in words.
        .accessibilityHidden(true)
    }
}

/// A full sack, tied at the neck.
private struct SackShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: point(0.36, 0.28))
        path.addCurve(to: point(0.08, 0.76), control1: point(0.22, 0.40), control2: point(0.08, 0.56))
        path.addCurve(to: point(0.26, 0.97), control1: point(0.08, 0.90), control2: point(0.13, 0.97))
        path.addLine(to: point(0.74, 0.97))
        path.addCurve(to: point(0.92, 0.76), control1: point(0.87, 0.97), control2: point(0.92, 0.90))
        path.addCurve(to: point(0.64, 0.28), control1: point(0.92, 0.56), control2: point(0.78, 0.40))
        path.addLine(to: point(0.74, 0.07))
        path.addQuadCurve(to: point(0.50, 0.12), control: point(0.62, 0.16))
        path.addQuadCurve(to: point(0.26, 0.07), control: point(0.38, 0.16))
        path.closeSubpath()
        return path
    }
}

// MARK: - When to give it

/// The page's own times on one line up to the Eid prayer and past it. It runs the way the interface reads.
private struct FitrTimeLine: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Stretch: Identifiable {
        let id: Int
        let title: String
        let note: String
        /// How solid its part of the line is; nil past the prayer, where the line is only dashes.
        let strength: Double?
    }

    private static let stretches = [
        Stretch(id: 0, title: String(localized: "A Day or Two Early"), note: String(localized: "It may be given"), strength: 0.35),
        Stretch(id: 1, title: String(localized: "Before the Prayer"), note: String(localized: "An accepted zakaah"), strength: 1),
        Stretch(id: 2, title: String(localized: "After the Prayer"), note: String(localized: "One charity among charities"), strength: nil),
    ]

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Self.stretches) { stretch in
                        VStack(alignment: .leading, spacing: 6) {
                            bar(stretch)
                            words(stretch, alignment: .leading)
                        }
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(Self.stretches) { stretch in
                        VStack(spacing: 14) {
                            bar(stretch)
                                .overlay(alignment: .leading) {
                                    if stretch.strength == nil { prayer }
                                }
                            words(stretch, alignment: .center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 28)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private func bar(_ stretch: Stretch) -> some View {
        Capsule()
            .fill(appearance.accent.opacity(stretch.strength ?? 0))
            .overlay {
                if stretch.strength == nil {
                    Capsule().strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                }
            }
            .frame(height: 10)
    }

    private func words(_ stretch: Stretch, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(stretch.title)
                .font(.subheadline.weight(.semibold))
            Text(stretch.note)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The Eid prayer, standing on the join of the second stretch and the third.
    private var prayer: some View {
        Image(systemName: NewerSymbol.named("sun.horizon.fill"))
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 28, height: 28)
            .background(Circle().fill(appearance.accent))
            .overlay(alignment: .top) {
                Text("The Eid prayer")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .fixedSize()
                    .insidePicture()
                    .alignmentGuide(.top) { $0.height + 4 }
            }
            .alignmentGuide(.leading) { $0[HorizontalAlignment.center] + 2 }
    }
}

#Preview {
    AlIslamPreviewContainer {
        ZakatAlFitrView()
    }
}
#endif
