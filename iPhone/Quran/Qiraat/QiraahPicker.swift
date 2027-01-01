#if os(iOS)
import SwiftUI

/// The app's own riwayah picker (Abu, 2026-12-29: "I thought I told u to add a custom qiraah picker instead of
/// just a menu but u never did cause the picker is messy and gross"). The ten readers down one card, each with
/// his city, his year and his two narrators: one tap, where the menu took one to open a reader and one more to
/// choose, and showed four of the ten at a time. `ArabicTextRiwayahPicker` raises it at its control in all
/// seven places that pick a riwayah, and the Legend raises the same card for whose rules it shows.
///
/// - The color is the reader's city's, the one he has in every picture of the qiraat, and it is at the left of his
///   row alone: twenty filled names were "messy" and "overwhelming" (Abu, 2027-01-01). The name chosen is the one
///   filled.
/// - Hafs has a ring round him and "Default" under his name, in every order.
/// - One date a row: the year the reader died, in the hijri years alone (Abu, 2027-01-01: "do we need the riwayah
///   date? I think just qiraah is enough also having two dates is lowkey overwhelming"). Both his years are on his
///   own card and page, and his narrators' on theirs.
/// - The chain beside the sort opens the chain of the riwayah in use, from the Prophet ﷺ to its narrator.
/// - A finger that slides over the names lights each as it comes to it and chooses the one it is lifted from; a tap
///   still chooses. Where the card is taller than its room a quick finger scrolls it, and one that rests a moment
///   first slides.
/// - The switch for the beta riwayat is on the card, over what it brings. Quran Settings had one switch that only
///   uncovered another.
struct QiraahPickerCard: View {
    /// A choice over the readers that is no riwayah: the Legend's "Currently Reading".
    struct Following {
        let title: String
        let isChosen: Bool
        let choose: () -> Void
    }

    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The order every copy of the picker shares (Abu, 2026-11-01: "sort by default, alphabetical, most common,
    /// date, and 7 + 3").
    @AppStorage("riwayahPickerSort") private var sortRaw = Settings.Riwayah.PickerSort.classical.rawValue

    /// The riwayah in use, canonical; nil when `following` is.
    let current: String?
    var includeHafs = true
    /// All twenty, with nothing said about beta: for a page of figures or of a printed mushaf's colors, which shows
    /// no text of its own.
    var everyRiwayah = false
    var following: Following? = nil
    /// Raises the card of the riwayah in use: its imam, his city and years, his two narrators.
    var about: (() -> Void)? = nil
    /// Opens the chain of the riwayah in use.
    var chain: (() -> Void)? = nil
    /// The owner's own answer to a tap, its haptic with it.
    let choose: (Settings.Riwayah.Option) -> Void
    let close: () -> Void

    @State private var places = SlidePlaces<String>()
    /// The name under the finger.
    @State private var lit: String?
    /// Wide enough for "Khalaf al-ʿAshir" and for "Madinah · d. 130 AH" on one line. It stops growing before the text does:
    /// at the largest sizes the narrators need the room, or "Abu al-Harith" is cut.
    @ScaledMetric(relativeTo: .caption2) private var readerWidth: CGFloat = 122

    private let settings = Settings.shared
    private static let space = "qiraahPicker"

    private var accent: Color { settings.accentColor.color }
    private var sort: Settings.Riwayah.PickerSort { Settings.Riwayah.PickerSort(rawValue: sortRaw) ?? .classical }
    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }
    private var showsBeta: Bool { everyRiwayah || quranDisplay.betaQiraatEnabled }
    private var options: [Settings.Riwayah.Option] {
        Settings.Riwayah.allOptions.filter { (includeHafs || !$0.tag.isEmpty) && (showsBeta || !$0.beta) }
    }

    var body: some View {
        // Its own height where the screen has room, and a scroll where it has not.
        ViewThatFits(in: .vertical) {
            card(scrolls: false)
            // Opened at the riwayah in use, which may be below the fold.
            ScrollViewReader { proxy in
                ScrollView { card(scrolls: true) }
                    .scrollDisabled(lit != nil)
                    .onAppear { if let current { proxy.scrollTo("pick-" + current, anchor: .center) } }
            }
        }
        .popoverCardWidth(372)
    }

    private func card(scrolls: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let following {
                Button(action: following.choose) {
                    capsule(isChosen: following.isChosen, isLit: false, fill: accent, ink: Color(.systemBackground)) {
                        Text(verbatim: following.title)
                            .font(.subheadline.weight(following.isChosen ? .semibold : .medium))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(following.isChosen ? .isSelected : [])
            }
            // The verified readers and the beta ones stand apart in the app's own order alone (Abu, 2026-12-30: sorted
            // by anything else "stop showing non beta and beta"): an order of years or of names is broken in two by
            // it. There each beta reader, or narrator, says so himself.
            let parts = sort == .classical && !everyRiwayah
            Group {
                if sort.isFlat {
                    list(Settings.Riwayah.sortedOptions(options, by: sort))
                } else {
                    let groups = Settings.Riwayah.groups(options, sortedBy: sort)
                    rows(parts ? groups.filter { !$0.isBeta } : groups, marksBeta: !parts && !everyRiwayah)
                }
            }
            .slideToChoose(options.map(\.tag), places: places, space: Self.space, scrolls: scrolls, lit: $lit, choose: choose(tag:))
            if !everyRiwayah {
                Divider()
                betaSwitch
                if parts, showsBeta {
                    rows(Settings.Riwayah.groups(options, sortedBy: sort).filter(\.isBeta), marksBeta: false)
                        .slideToChoose(options.map(\.tag), places: places, space: Self.space, scrolls: scrolls, lit: $lit, choose: choose(tag:))
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .coordinateSpace(name: Self.space)
    }

    // MARK: The top

    private var header: some View {
        HStack(spacing: 2) {
            Text("Qiraah")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            Menu {
                Picker("Sort By", selection: Binding(get: { sort }, set: { chosen in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.2)) { sortRaw = chosen.rawValue }
                })) {
                    ForEach(Settings.Riwayah.PickerSort.allCases) { Text($0.title).tag($0) }
                }
            } label: {
                symbol("arrow.up.arrow.down")
            }
            .accessibilityLabel("Sort By")
            .accessibilityValue(sort.title)
            .accessibilityIdentifier("qiraahPickerSort")

            if let chain {
                Button {
                    settings.hapticFeedback()
                    chain()
                } label: {
                    symbol("link")
                }
                .accessibilityLabel(Text("The chain of \(Settings.Riwayah.option(for: current ?? "").displayLabel(omitsDefaultSuffix: true)) to the Prophet ﷺ"))
                .accessibilityIdentifier("qiraahPickerChain")
            }

            if let about {
                Button {
                    settings.hapticFeedback()
                    about()
                } label: {
                    symbol("info.circle")
                }
                .accessibilityLabel(Text("About \(Settings.Riwayah.option(for: current ?? "").displayLabel(omitsDefaultSuffix: true))"))
                .accessibilityIdentifier("qiraahPickerAbout")
            }

            Button(action: close) { symbol("xmark") }
                .accessibilityLabel("Close")
                .accessibilityIdentifier("qiraahPickerClose")
        }
        .buttonStyle(.plain)
        .padding(.trailing, -8)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(width: 38, height: 36)
            .contentShape(Rectangle())
    }

    // MARK: By reader

    /// A reader to a row: who he is, where he taught and when he died, then his two narrators.
    @ViewBuilder
    private func rows(_ groups: [Settings.Riwayah.Group], marksBeta: Bool) -> some View {
        if isLarge {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        reader(group, marksBeta: marksBeta)
                        HStack(spacing: 8) { narrators(group) }
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 5) {
                ForEach(groups) { group in
                    GridRow {
                        reader(group, marksBeta: marksBeta)
                            .frame(width: min(readerWidth, 136))
                        narrators(group)
                    }
                }
            }
            // Each row at the height of its own words. In a card as tall as its room the grid would share it out
            // evenly, and Hafs, who has a line more, would shrink.
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reader(_ group: Settings.Riwayah.Group, marksBeta: Bool) -> some View {
        HStack(spacing: 7) {
            Capsule()
                .fill(QiraatRoster.color(ofReader: group.teacher))
                .frame(width: 4)
                .padding(.vertical, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(verbatim: AppLanguage.isArabicScript ? group.teacherArabic : group.teacher.markedName)
                        .font(.subheadline.weight(.semibold))
                    if marksBeta, group.isBeta { BetaMark() }
                }
                Text(verbatim: [Settings.Riwayah.teacherCity[group.teacher]?.localizedDisplay,
                                QiraatProfiles.master(id: group.teacher)?.years].compactMap { $0 }.joined(separator: JoinSeparator.dot))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .lineLimit(isLarge ? nil : 1)
            .minimumScaleFactor(0.75)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func narrators(_ group: Settings.Riwayah.Group) -> some View {
        ForEach(group.options, id: \.tag) { pill($0, imam: nil, marksBeta: false) }
        // Hafs is what the others are compared with in some places: Shubah keeps his column there.
        if group.options.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
    }

    // MARK: One list

    /// Alphabetical and Most Common go by the narrator, so his imam is under his name: there are two ad-Duris.
    private func list(_ options: [Settings.Riwayah.Option]) -> some View {
        let columns = isLarge ? 1 : 2
        return Grid(horizontalSpacing: 6, verticalSpacing: 5) {
            ForEach(Array(stride(from: 0, to: options.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(options[start..<min(start + columns, options.count)], id: \.tag) { option in
                        pill(option, imam: AppLanguage.isArabicScript ? option.teacherArabic : option.teacher.markedName,
                             marksBeta: option.beta && !everyRiwayah)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Beta text

    /// The twelve whose text was read from print by machine. What that means is said here, so turning it on is
    /// already the answer to the question a dialog would ask.
    private var betaSwitch: some View {
        Toggle(isOn: Binding(get: { quranDisplay.betaQiraatEnabled }, set: { on in
            settings.hapticFeedback()
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                if on { settings.acceptedBetaQiraatNotice = true }
                quranDisplay.betaQiraatEnabled = on
            }
        })) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Beta Riwayat")
                    .font(.subheadline.weight(.semibold))
                Text("Read from print by machine, so it may have errors.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(accent)
        .accessibilityIdentifier("qiraahPickerBeta")
    }

    // MARK: A choice

    private func pill(_ option: Settings.Riwayah.Option, imam: String?, marksBeta: Bool) -> some View {
        let tag = Settings.Riwayah.canonicalTag(option.tag)
        let isChosen = current == tag
        let isDefault = option.tag == Settings.Riwayah.hafsTag
        let color = QiraatRoster.color(ofReader: option.teacher)
        let label = option.displayLabel()
        let face = capsule(isChosen: isChosen, isLit: lit == tag, fill: color, ink: QiraatRoster.ink(onReader: option.teacher),
                           ring: isDefault ? color : nil,
                           // In one list of names there is no reader's row to wear it: it is at the left of each name.
                           bar: imam == nil ? nil : color) {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text(verbatim: QiraatProfiles.shortName(of: option.tag).localizedDisplay)
                        .font(.subheadline.weight(isChosen ? .semibold : .medium))
                    if marksBeta { BetaMark() }
                }
                if let imam {
                    Text(verbatim: imam)
                        .font(.caption2)
                        .opacity(0.8)
                }
                if isDefault {
                    Text("Default")
                        .font(.caption2.weight(.bold))
                }
            }
        }
        return face
            .slideChoice(tag, places: places, space: Self.space, choose: choose(tag:))
            .accessibilityLabel(Text(verbatim: option.beta && !everyRiwayah ? String(localized: "\(label) (Beta)") : label))
            .accessibilityAddTraits(isChosen ? .isSelected : [])
            .accessibilityIdentifier("qiraahPick-\(option.tag.isEmpty ? "Hafs" : option.tag)")
            .id("pick-" + tag)
    }

    private func capsule<Words: View>(isChosen: Bool, isLit: Bool, fill: Color, ink: Color, ring: Color? = nil, bar: Color? = nil,
                                      @ViewBuilder _ words: () -> Words) -> some View {
        words()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(isChosen ? ink : .primary)
            .padding(.leading, bar == nil ? 6 : 16)
            .padding(.trailing, bar == nil ? 6 : 8)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isChosen ? fill : isLit ? fill.opacity(0.45) : Color.primary.opacity(0.08)))
            .overlay(alignment: .leading) {
                if let bar, !isChosen {
                    Capsule().fill(bar).frame(width: 4).padding(.vertical, 9).padding(.leading, 9)
                }
            }
            // Outside the fill, with air between, so it is there whether he is the one chosen or not.
            .overlay {
                if let ring {
                    RoundedRectangle(cornerRadius: 20.5, style: .continuous).strokeBorder(ring, lineWidth: 1.5).padding(-2.5)
                }
            }
            .scaleEffect(isLit && !reduceMotion ? 1.06 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isLit)
            .contentShape(Rectangle())
    }

    // MARK: A finger on the names

    private func choose(tag: String) {
        if let option = options.first(where: { $0.tag == tag }) { choose(option) }
    }
}

/// BETA on a name's own tint, where `BetaBadge`'s orange words would be lost.
struct BetaMark: View {
    var body: some View {
        Text("BETA")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.black)
            .fixedSize()
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Color.orange, in: Capsule())
            .accessibilityLabel("Beta")
    }
}

/// The riwayah a page of figures is about, on a row that raises the picker: all twenty, whatever text is on.
/// Every such page has this row. A side-scrolling strip of nineteen names and a menu of twenty stood on two of
/// them until 2026-12-30.
struct QiraahChoiceRow: View {
    let title: String
    @Binding var tag: String
    var includeHafs = true
    @State private var picks = false

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            picks = true
        } label: {
            HStack(spacing: 6) {
                SettingsRowLabel(title: title, systemImage: "person.wave.2",
                                 value: Settings.Riwayah.option(for: tag).displayLabel(omitsDefaultSuffix: true))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .qiraahPicker(isPresented: $picks, current: tag, includeHafs: includeHafs, everyRiwayah: true) { option in
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { tag = option.tag }
        }
    }
}

extension View {
    /// The picker at the control it is put on.
    /// `everyRiwayah` offers all twenty whatever text is on: for a page of figures, which shows no text of its own.
    /// `current` is nil while `following` is the one chosen.
    func qiraahPicker(isPresented: Binding<Bool>, current: String?, includeHafs: Bool = true, everyRiwayah: Bool = false,
                      following: QiraahPickerCard.Following? = nil, about: (() -> Void)? = nil,
                      choose: @escaping (Settings.Riwayah.Option) -> Void) -> some View {
        modifier(QiraahPickerModifier(isPresented: isPresented, current: current.map(Settings.Riwayah.canonicalTag),
                                      includeHafs: includeHafs, everyRiwayah: everyRiwayah, following: following,
                                      about: about, choose: choose))
    }
}

/// The card, and the chain it opens: a page of its own, so the card closes for it.
private struct QiraahPickerModifier: ViewModifier {
    @Binding var isPresented: Bool
    let current: String?
    let includeHafs: Bool
    let everyRiwayah: Bool
    let following: QiraahPickerCard.Following?
    let about: (() -> Void)?
    let choose: (Settings.Riwayah.Option) -> Void
    @State private var chain: RiwayahChain?

    func body(content: Content) -> some View {
        content
            .cardPopover(isPresented: $isPresented) {
                QiraahPickerCard(current: current, includeHafs: includeHafs, everyRiwayah: everyRiwayah,
                                 following: following.map { row in
                                     QiraahPickerCard.Following(title: row.title, isChosen: row.isChosen) {
                                         isPresented = false
                                         row.choose()
                                     }
                                 },
                                 about: about.map { raise in { isPresented = false; raise() } },
                                 chain: {
                                     isPresented = false
                                     chain = RiwayahChain(id: current ?? Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah))
                                 },
                                 choose: { option in
                                     isPresented = false
                                     choose(option)
                                 },
                                 close: { isPresented = false })
            }
            .sheet(item: $chain) { RiwayahChainSheet(tag: $0.id) }
    }
}

private struct RiwayahChain: Identifiable {
    /// The riwayah, canonical.
    let id: String
}

/// The chain the picker opens (Abu, 2027-01-01: "Next to the swap symbol for qiraah picker have a chain button that
/// opens the chain"), and under it the way to every other one.
private struct RiwayahChainSheet: View {
    let tag: String

    var body: some View {
        SheetNavigationContainer {
            QiraatIsnadPage(narratorTag: tag, offersEvery: true)
                .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation(startLarge: true)
    }
}
#endif
