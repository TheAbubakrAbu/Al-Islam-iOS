#if os(iOS)
import SwiftUI

/// The app's own riwayah picker (Abu, 2026-12-29: "I thought I told u to add a custom qiraah picker instead of
/// just a menu but u never did cause the picker is messy and gross"). The ten readers down one card, each with
/// his city and his two narrators as buttons: one tap, where the menu took one to open a reader and one more to
/// choose, and showed four of the ten at a time. `ArabicTextRiwayahPicker` raises it at its control in all
/// seven places that pick a riwayah, and the Legend raises the same card for whose rules it shows.
struct QiraahPickerCard: View {
    /// A choice over the readers that is no riwayah: the Legend's "Currently Reading".
    struct Following {
        let title: String
        let isChosen: Bool
        let choose: () -> Void
    }

    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The order every copy of the picker shares (Abu, 2026-11-01: "sort by default, alphabetical, most common,
    /// date, and 7 + 3").
    @AppStorage("riwayahPickerSort") private var sortRaw = Settings.Riwayah.PickerSort.classical.rawValue

    /// The riwayah in use, canonical; nil when `following` is.
    let current: String?
    /// The riwayat offered. Those with beta text are in it only once that text is on.
    var options = Settings.Riwayah.textOptions
    /// Whether the note on beta text belongs here: not where only a printed mushaf's colors are shown.
    var explainsBeta = true
    var following: Following? = nil
    /// Raises the card of the riwayah in use: its imam, his city and years, his two narrators.
    var about: (() -> Void)? = nil
    /// The owner's own answer to a tap, its haptic with it.
    let choose: (Settings.Riwayah.Option) -> Void
    let close: () -> Void

    private let settings = Settings.shared

    private var accent: Color { settings.accentColor.color }
    private var sort: Settings.Riwayah.PickerSort { Settings.Riwayah.PickerSort(rawValue: sortRaw) ?? .classical }
    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        // Its own height where the screen has room, and a scroll where it has not.
        ViewThatFits(in: .vertical) {
            card
            // Opened at the riwayah in use, which may be below the fold.
            ScrollViewReader { proxy in
                ScrollView { card }
                    .onAppear { if let current { proxy.scrollTo("pick-" + current, anchor: .center) } }
            }
        }
        .popoverCardWidth(372)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let following {
                pill(following.title, detail: nil, isChosen: following.isChosen, spoken: following.title, action: following.choose)
            }
            if sort.isFlat {
                let flat = Settings.Riwayah.sortedOptions(options, by: sort)
                list(flat.filter { !$0.beta })
                beta(flat.contains(where: \.beta)) { list(flat.filter(\.beta)) }
            } else {
                let groups = Settings.Riwayah.groups(options, sortedBy: sort)
                rows(groups.filter { !$0.isBeta })
                beta(groups.contains(where: \.isBeta)) { rows(groups.filter(\.isBeta)) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 14)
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

    /// A reader to a row: who he is and where he taught, then his two narrators.
    @ViewBuilder
    private func rows(_ groups: [Settings.Riwayah.Group]) -> some View {
        if isLarge {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    reader(group)
                    HStack(spacing: 8) { narrators(group) }
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 4)
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                ForEach(groups) { group in
                    GridRow {
                        reader(group)
                        narrators(group)
                    }
                }
            }
        }
    }

    private func reader(_ group: Settings.Riwayah.Group) -> some View {
        // By the years, the years are shown.
        let dated = sort == .date || sort == .sevenPlusThree
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: AppLanguage.isArabicScript ? group.teacherArabic : group.teacher.markedName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(isLarge ? nil : 1)
                .minimumScaleFactor(0.75)
            if let detail = dated ? Settings.Riwayah.teacherDetail(group.teacher) : Settings.Riwayah.teacherCity[group.teacher]?.localizedDisplay {
                Text(verbatim: detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(isLarge ? nil : 1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func narrators(_ group: Settings.Riwayah.Group) -> some View {
        ForEach(group.options, id: \.tag) { pill($0, detail: nil) }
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
                        pill(option, detail: AppLanguage.isArabicScript ? option.teacherArabic : option.teacher.markedName)
                    }
                }
            }
        }
    }

    // MARK: Beta text

    @ViewBuilder
    private func beta<Content: View>(_ isShown: Bool, @ViewBuilder _ content: () -> Content) -> some View {
        if isShown {
            if explainsBeta {
                Divider()
                BetaTextNote()
            }
            content()
        }
    }

    // MARK: A choice

    private func pill(_ option: Settings.Riwayah.Option, detail: String?) -> some View {
        let label = option.displayLabel()
        return pill(QiraatProfiles.shortName(of: option.tag).localizedDisplay, detail: detail,
                    isChosen: current == Settings.Riwayah.canonicalTag(option.tag),
                    spoken: option.beta && explainsBeta ? String(localized: "\(label) (Beta)") : label) { choose(option) }
            .accessibilityIdentifier("qiraahPick-\(option.tag.isEmpty ? "Hafs" : option.tag)")
            .id("pick-" + Settings.Riwayah.canonicalTag(option.tag))
    }

    private func pill(_ title: String, detail: String?, isChosen: Bool, spoken: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(verbatim: title)
                    .font(.subheadline.weight(isChosen ? .semibold : .medium))
                if let detail {
                    Text(verbatim: detail)
                        .font(.caption2)
                        .opacity(0.75)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // The accent is legible on the page, so the page's own ground is legible on it, light and dark.
            .foregroundStyle(isChosen ? Color(.systemBackground) : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 38, maxHeight: .infinity)
            .background(Capsule().fill(isChosen ? accent : Color.primary.opacity(0.09)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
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
            QiraahPickerCard(current: Settings.Riwayah.canonicalTag(current),
                             options: (everyRiwayah ? Settings.Riwayah.allOptions : Settings.Riwayah.textOptions)
                                 .filter { includeHafs || !$0.tag.isEmpty },
                             explainsBeta: !everyRiwayah,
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
