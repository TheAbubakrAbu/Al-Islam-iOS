#if os(iOS)
import SwiftUI

/// The app's own riwayah picker (Abu, 2026-12-29: "I thought I told u to add a custom qiraah picker instead of
/// just a menu but u never did cause the picker is messy and gross"). The ten readers down one card, each with
/// his city, his years and his two narrators: one tap, where the menu took one to open a reader and one more to
/// choose, and showed four of the ten at a time. `ArabicTextRiwayahPicker` raises it at its control in all
/// seven places that pick a riwayah, and the Legend raises the same card for whose rules it shows.
///
/// Since 2026-12-30 (Abu: "I want to use colors for qiraat", "make it clear hafs is default", "allow me to like
/// slide it with my hands"):
/// - A reader and his narrators wear his city's color, the one they have in every picture of the qiraat.
/// - Hafs has a ring round him and "Default" under his name, in every order.
/// - Years stand under every name. A birth no book gives leaves the death year alone.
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
    /// The owner's own answer to a tap, its haptic with it.
    let choose: (Settings.Riwayah.Option) -> Void
    let close: () -> Void

    @State private var places = SlidePlaces<String>()
    /// The name under the finger.
    @State private var lit: String?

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
        VStack(alignment: .leading, spacing: 10) {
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
        .padding(.top, 10)
        .padding(.bottom, 14)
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

    /// A reader to a row: who he is, where he taught and when he lived, then his two narrators.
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
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                ForEach(groups) { group in
                    GridRow {
                        reader(group, marksBeta: marksBeta)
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
                Text(verbatim: AppLanguage.isArabicScript ? group.teacherArabic : group.teacher.markedName)
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    Text(verbatim: Settings.Riwayah.teacherCity[group.teacher]?.localizedDisplay ?? "")
                        .foregroundStyle(.secondary)
                    if marksBeta, group.isBeta { BetaMark() }
                }
                .font(.caption2)
                if let years = QiraatProfiles.master(id: group.teacher)?.years {
                    Text(verbatim: years)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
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
        return Grid(horizontalSpacing: 8, verticalSpacing: 6) {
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
                Text("Beta text: read from its printed mushaf by machine, and it may contain errors.")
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
        let years = QiraatProfiles.narrator(tag: option.tag)?.years
        let label = option.displayLabel()
        let face = capsule(isChosen: isChosen, isLit: lit == tag, fill: color, ink: QiraatRoster.ink(onReader: option.teacher),
                           ring: isDefault ? color : nil) {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text(verbatim: QiraatProfiles.shortName(of: option.tag).localizedDisplay)
                        .font(.subheadline.weight(isChosen ? .semibold : .medium))
                    if marksBeta { BetaMark() }
                }
                Text(verbatim: [imam, years].compactMap { $0 }.joined(separator: JoinSeparator.dot))
                    .font(.caption2)
                    .monospacedDigit()
                    .opacity(0.8)
                if isDefault {
                    Text("Default")
                        .font(.caption2.weight(.bold))
                }
            }
        }
        return face
            .slideChoice(tag, places: places, space: Self.space, choose: choose(tag:))
            .accessibilityLabel(Text(verbatim: option.beta && !everyRiwayah ? String(localized: "\(label) (Beta)") : label))
            .accessibilityValue(Text(verbatim: years ?? ""))
            .accessibilityAddTraits(isChosen ? .isSelected : [])
            .accessibilityIdentifier("qiraahPick-\(option.tag.isEmpty ? "Hafs" : option.tag)")
            .id("pick-" + tag)
    }

    private func capsule<Words: View>(isChosen: Bool, isLit: Bool, fill: Color, ink: Color, ring: Color? = nil,
                                      @ViewBuilder _ words: () -> Words) -> some View {
        words()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isChosen ? ink : .primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, minHeight: 38, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 19, style: .continuous).fill(fill.opacity(isChosen ? 1 : isLit ? 0.45 : 0.16)))
            // Outside the fill, with air between, so it is there whether he is the one chosen or not.
            .overlay {
                if let ring {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(ring, lineWidth: 1.5).padding(-3)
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
    func qiraahPicker(isPresented: Binding<Bool>, current: String, includeHafs: Bool = true, everyRiwayah: Bool = false,
                      about: (() -> Void)? = nil,
                      choose: @escaping (Settings.Riwayah.Option) -> Void) -> some View {
        cardPopover(isPresented: isPresented) {
            QiraahPickerCard(current: Settings.Riwayah.canonicalTag(current), includeHafs: includeHafs, everyRiwayah: everyRiwayah,
                             about: about.map { raise in { isPresented.wrappedValue = false; raise() } },
                             choose: { option in
                                 isPresented.wrappedValue = false
                                 choose(option)
                             },
                             close: { isPresented.wrappedValue = false })
        }
    }
}
#endif
