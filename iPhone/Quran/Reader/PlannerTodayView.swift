#if os(iOS)
import SwiftUI

// What the planner shows first (Abu, 2026-12-29: "show em everything I need to read and I can click on it and mark
// each surah as done or each page as done or each juz as done"): today's reading by name, a row to tick for each
// piece of it, and the days after it one tap away.

/// Opens the reader at an ayah, once the planner's sheet is down.
typealias PlannerRead = (_ surah: Int, _ ayah: Int) -> Void

// MARK: - Today

/// The surahs, large, then the pages, then one small page for each of them that fills as it is read (Abu, 2027-01-01:
/// "make it by surah and page takes more precedence than ayahs, we need to show it like diagrams").
struct PlannerTodaySection: View {
    let kind: PlannerKind
    let today: PlannerToday
    /// What stands over it when the plan is behind or past its date.
    var notice: String?
    let read: PlannerRead

    @Environment(\.appearance) private var appearance
    @AppStorage("plannerGroup") private var group = PlannerGroup.surah

    var body: some View {
        let quran = QuranData.shared.quran, left = today.left, pages = today.pages
        let isOnePiece = pages.count <= 1 && Set(today.refs.map(\.surahID)).count <= 1
        Section {
            VStack(alignment: .leading, spacing: 12) {
                head(quran)
                PlannerPageStrip(pages: pages) { page in
                    guard let ayah = page.refs.first(where: { !today.done.contains($0.key) }) ?? page.refs.first else { return }
                    Settings.shared.hapticFeedback()
                    read(ayah.surahID, ayah.ayahID)
                }
            }
            .padding(.vertical, 8)
            .listRowSeparator(.hidden)

            if let next = left.first {
                CardButtonRow {
                    Button {
                        Settings.shared.hapticFeedback()
                        read(next.surahID, next.ayahID)
                    } label: { Text(verbatim: startTitle) }
                        .buttonStyle(.cardButton(isMain: true))
                    Button {
                        Settings.shared.hapticFeedback()
                        markAll(left)
                    } label: { Text(verbatim: allTitle) }
                        .buttonStyle(.cardButton)
                }
                .padding(.bottom, 4)
                .listRowSeparator(.hidden)
            }

            if !isOnePiece {
                Picker("Show today by", selection: $group) {
                    ForEach(PlannerGroup.allCases) { Text($0.rawValue.localizedDisplay).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("plannerGroup")
            }

            ForEach(PlannerItem.items(today.refs, by: group, quran: quran)) { item in
                PlannerItemRow(item: item, done: item.refs.filter { today.done.contains($0.key) }.count,
                               tick: { tick(item) }, open: { open(item) })
            }
        } header: {
            Text("TODAY")
        } footer: {
            Text("What you read in the app is marked for you. Tap a circle for anything you read elsewhere, and tap it again to take it back.")
        }
        .themedListRowBackground()
    }

    private func head(_ quran: [Surah]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let notice {
                line(notice, symbol: "exclamationmark.triangle.fill", tint: .orange)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)
            }
            if today.isDone {
                line(String(localized: "Done for today"), symbol: "checkmark.seal.fill", tint: appearance.accent)
                    .font(.headline)
                    .foregroundStyle(appearance.accent)
                    .padding(.bottom, 2)
            }
            Text(verbatim: PlannerWords.names(today.refs, quran: quran))
                .font(.title2.weight(.bold))
                .foregroundStyle(today.isDone ? .secondary : .primary)
            Text(verbatim: PlannerWords.line(today.refs))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let edges = PlannerWords.edges(today.refs, quran: quran) {
                Text(verbatim: edges)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plannerToday")
    }

    private func line(_ words: String, symbol: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(verbatim: words)
        }
    }

    private var startTitle: String {
        switch (kind, today.done.isEmpty) {
        case (.khatm, true): return String(localized: "Start Reading")
        case (.khatm, false): return String(localized: "Continue Reading")
        case (.revision, true): return String(localized: "Start Revising")
        case (.revision, false): return String(localized: "Continue Revising")
        }
    }

    private var allTitle: String {
        switch (kind, today.done.isEmpty) {
        case (.khatm, true): return String(localized: "Mark All as Read")
        case (.khatm, false): return String(localized: "Mark the Rest as Read")
        case (.revision, true): return String(localized: "Mark All as Revised")
        case (.revision, false): return String(localized: "Mark the Rest as Revised")
        }
    }

    /// At the first ayah of it still to be read.
    private func open(_ item: PlannerItem) {
        guard let ayah = item.refs.first(where: { !today.done.contains($0.key) }) ?? item.refs.first else { return }
        Settings.shared.hapticFeedback()
        read(ayah.surahID, ayah.ayahID)
    }

    private func tick(_ item: PlannerItem) {
        Settings.shared.hapticFeedback()
        let left = item.keys.filter { !today.done.contains($0) }
        if left.isEmpty {
            kind.takeBack(item.keys, named: item.name)
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { kind.mark(left) }
            if left.count == today.left.count { AppReviewManager.shared.bank(.small) }
        }
    }

    /// The one tap that marks a whole day, so its Undo is offered at once.
    private func markAll(_ left: [PlannerBook.Ref]) {
        let keys = left.map(\.key)
        withAnimation(.easeInOut(duration: 0.2)) { kind.mark(keys) }
        // Today is done: a small win for the review prompt, asked about when the planner closes (AppReview.swift).
        AppReviewManager.shared.bank(.small)
        AppNotice.shared.removed(kind == .khatm ? String(localized: "Marked as read") : String(localized: "Marked as revised"),
                                 systemImage: "checkmark.circle.fill") { _ = kind.unmark(keys) }
    }
}

extension PlannerKind {
    /// Takes a surah, a page or a juz back, with an Undo.
    @MainActor
    func takeBack(_ keys: [Int], named name: String) {
        guard let undo = withAnimation(.easeInOut(duration: 0.2), { unmark(keys) }) else { return }
        AppNotice.shared.removed(self == .khatm ? String(localized: "\(name) is not read") : String(localized: "\(name) is not revised"),
                                 systemImage: "circle", undo: undo)
    }
}

/// A surah, a page or a juz of today: its circle marks it, the rest of the row opens it.
private struct PlannerItemRow: View {
    let item: PlannerItem
    let done: Int
    let tick: () -> Void
    let open: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var isDone: Bool { done >= item.refs.count }

    var body: some View {
        let isStacked = typeSize.isAccessibilitySize
        HStack(spacing: 2) {
            Button(action: tick) {
                PlannerTick(done: done, total: item.refs.count, font: .title2)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: item.name))
            .accessibilityValue(isDone ? Text("Done") : done > 0 ? Text("Partly done") : Text("Not done"))
            .accessibilityAddTraits(isDone ? [.isSelected] : [])
            .accessibilityIdentifier("plannerTick\(item.number)")

            Button(action: open) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.name)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(isDone ? .secondary : .primary)
                        Text(verbatim: item.holds)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if isStacked { arabicName }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    if !isStacked { arabicName }

                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens it in the reader")
            .accessibilityIdentifier("plannerOpen\(item.number)")
        }
        // The circle's own edge lines up with everything else in the section; its room to tap runs past it.
        .padding(.leading, -10)
    }

    @ViewBuilder private var arabicName: some View {
        if let arabic = item.arabic, !AppLanguage.isArabicScript {
            Text(Settings.shared.cleanedQuranArabic(arabic))
                .arabicName(.subheadline, face: .quran)
                .foregroundStyle(.secondary)
        }
    }
}

/// One small page for each page of a day, ten to a row, each filling from its top as it is read. Its number stands in
/// it where there is room, and a tap opens it.
struct PlannerPageStrip: View {
    let pages: [PlannerToday.Page]
    /// The small row under a day that is still to come: no numbers and nothing to tap.
    var isSmall = false
    var open: ((PlannerToday.Page) -> Void)?

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private func frames(_ width: CGFloat) -> [CGRect] {
        // A day of more than sixty pages (a khatm two days from its date) would be a wall of them.
        let columns = isSmall ? 30 : pages.count > 60 ? 20 : 10
        let gap: CGFloat = isSmall ? 3 : columns == 20 ? 4 : 6
        let wide = min((width - gap * CGFloat(columns - 1)) / CGFloat(columns), isSmall ? 9 : 34), tall = (wide * 1.36).rounded()
        return pages.indices.map { index in
            let x = (wide + gap) * CGFloat(index % columns)
            return CGRect(x: direction == .rightToLeft ? width - x - wide : x, y: (tall + gap) * CGFloat(index / columns), width: wide, height: tall)
        }
    }

    var body: some View {
        HeightFromWidth(height: { (frames($0).last?.maxY ?? 0) + 1 }) {
            GeometryReader { geometry in
                let frames = frames(geometry.size.width)
                Canvas { context, _ in
                    for (page, frame) in zip(pages, frames) { draw(page, in: frame.insetBy(dx: 0.5, dy: 0.5), context) }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    guard let open, let index = frames.firstIndex(where: { $0.insetBy(dx: -3, dy: -3).contains(tap.location) }) else { return }
                    open(pages[index])
                }, including: open == nil ? .subviews : .all)
            }
        }
        // Each page is a row of the list under it (Pages), to open and to check.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: String(localized: "\(pages.filter(\.isDone).count) of \(pages.count) pages read.")))
        .accessibilityHidden(isSmall)
    }

    private func draw(_ page: PlannerToday.Page, in frame: CGRect, _ context: GraphicsContext) {
        let accent = appearance.accent, corner: CGFloat = isSmall ? 1.5 : min(frame.width * 0.16, 4)
        let sheet = Path(roundedRect: frame, cornerRadius: corner)
        context.fill(sheet, with: .color(accent.opacity(isSmall ? 0.3 : 0.12)))
        if isSmall { return }
        // A page half read is half tinted, never half solid: a solid edge through the middle of its number cut it in two.
        var inside = context
        inside.clip(to: sheet)
        inside.fill(Path(CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height * CGFloat(page.isDone ? 1 : page.share))),
                    with: .color(accent.opacity(page.isDone ? 1 : 0.4)))
        context.stroke(sheet, with: .color(accent.opacity(page.isDone ? 1 : 0.55)), lineWidth: 1)
        // Three figures need about twenty points.
        guard frame.width >= 23 else { return }
        context.draw(Text(verbatim: "\(page.id)".localizedDigits).font(.system(size: 11, weight: .semibold)).monospacedDigit()
            .foregroundColor(page.isDone ? PlannerInk.on(accent) : .primary), at: CGPoint(x: frame.midX, y: frame.midY))
    }
}

/// Small words on a fill of the accent: white or near black, whichever reads better on it.
enum PlannerInk {
    static func on(_ accent: Color) -> Color {
        let ground = UIColor(accent), dark = UIColor(white: 0.06, alpha: 1)
        return ShareInk.contrast(.white, on: ground) >= 3.5 ? .white : Color(dark)
    }
}

// MARK: - The days after it

/// The next three days, and the page of every one.
struct PlannerComingSection: View {
    let kind: PlannerKind
    let isTodayDone: Bool

    var body: some View {
        let quran = QuranData.shared.quran, days = kind.comingDays(quran)
        if !days.isEmpty {
            Section {
                if isTodayDone {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation { kind.addTomorrow(quran) }
                    } label: {
                        SettingsActionLabel(title: kind == .khatm ? String(localized: "Read Tomorrow’s Today") : String(localized: "Revise Tomorrow’s Today"), systemImage: "plus.circle.fill")
                    }
                    .accessibilityIdentifier("plannerAddTomorrow")
                }

                ForEach(days.prefix(3)) { PlannerDayRow(day: $0, isLead: false) }

                if days.count > 3 {
                    NavigationLink(destination: LazyDestination { PlannerDaysPage(kind: kind) }) {
                        SettingsRowLabel(title: String(localized: "Every Day"), systemImage: "calendar",
                                         accessory: AnyView(CountPill(count: days.count, countText: days.count == 1 ? String(localized: "\(days.count) day") : String(localized: "\(days.count) days"))))
                    }
                    .accessibilityIdentifier("plannerAllDays")
                }
            } header: {
                Text("COMING UP")
            }
            .themedListRowBackground()
        }
    }
}

/// A day, its surahs, its pages, and the pages drawn.
private struct PlannerDayRow: View {
    let day: PlannerDay
    /// Today's, on the page of every day.
    let isLead: Bool

    @Environment(\.appearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: PlannerWords.day(day.date))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isLead ? AnyShapeStyle(appearance.accent) : AnyShapeStyle(.secondary))
            Text(verbatim: PlannerWords.names(day.refs, quran: QuranData.shared.quran))
                .font(.body.weight(.semibold))
            Text(verbatim: PlannerWords.line(day.refs))
                .font(.footnote)
                .foregroundStyle(.secondary)
            PlannerPageStrip(pages: PlannerToday.pages(day.refs), isSmall: true)
                .padding(.top, 5)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

/// Every day of the plan, today first.
struct PlannerDaysPage: View {
    let kind: PlannerKind

    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared

    var body: some View {
        let quran = quranData.quran
        let today = PlannerToday(kind, quran: quran).map { PlannerDay(date: Calendar.current.startOfDay(for: Date()), refs: $0.refs) }
        let days = [today].compactMap { $0 } + kind.comingDays(quran)
        ScrollViewReader { proxy in
        List {
            // Three days are read at a glance as they are.
            if days.count > 3 {
                Section {
                    PlannerCalendar(days: days, quran: quran) { day in
                        withAnimation(.easeInOut) { proxy.scrollTo(day.id, anchor: .top) }
                    }
                }
                .themedListRowBackground()
            }

            Section {
                ForEach(days) { PlannerDayRow(day: $0, isLead: $0.id == today?.id) }
            } footer: {
                Text(kind == .khatm ? "Worked out from what is left to read. Read more one day, or miss one, and the days after it change with you."
                     : "Worked out from what is left of this cycle. Revise more one day, or miss one, and the days after it change with you.")
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        }
        .navigationTitle("Every Day")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
