#if os(iOS)
import SwiftUI

// What the planner shows first (Abu, 2026-12-29: "show em everything I need to read and I can click on it and mark
// each surah as done or each page as done or each juz as done"): today's reading by name, a row to tick for each
// piece of it, and the days after it one tap away.

/// Opens the reader at an ayah, once the planner's sheet is down.
typealias PlannerRead = (_ surah: Int, _ ayah: Int) -> Void

// MARK: - Today

struct PlannerTodaySection: View {
    let kind: PlannerKind
    let today: PlannerToday
    let read: PlannerRead

    @Environment(\.appearance) private var appearance
    @AppStorage("plannerGroup") private var group = PlannerGroup.surah

    var body: some View {
        let quran = QuranData.shared.quran, left = today.left
        let isOnePiece = Set(today.refs.map(\.page)).count <= 1 && Set(today.refs.map(\.surahID)).count <= 1
        Section {
            head(quran)
                .padding(.vertical, 8)
                .listRowSeparator(.hidden)

            if let next = left.first {
                HStack(spacing: 10) {
                    PlannerActionTile(title: startTitle, subtitle: String(localized: "from \(Surah.displayName(id: next.surahID, stored: next.surahName)) \(next.ayahID)"),
                                      symbol: "book.fill") { read(next.surahID, next.ayahID) }
                    PlannerActionTile(title: allTitle, subtitle: PlannerWords.count(left), symbol: "checkmark.circle.fill") { markAll(left) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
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
        let names = PlannerWords.names(today.refs, quran: quran), pages = PlannerWords.wholePages(today.refs)
        let count = today.done.isEmpty || today.isDone ? PlannerWords.count(today.refs)
            : String(localized: "\(today.done.count) of \(today.refs.count) ayahs")
        return HStack(spacing: 16) {
            PlannerRing(progress: today.share, accent1: appearance.accent, accent2: Settings.shared.accentColor.accent2)
                .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 3) {
                Text(today.isDone ? String(localized: "Done for today") : names)
                    .font(.title3.weight(.bold))
                Text(verbatim: (today.isDone ? names + " · " : "") + count + " · " + pages)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plannerToday")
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
            .accessibilityValue(isDone ? Text("Done") : done > 0 ? Text("\(done) of \(item.refs.count) ayahs") : Text("Not done"))
            .accessibilityAddTraits(isDone ? [.isSelected] : [])
            .accessibilityIdentifier("plannerTick\(item.number)")

            Button(action: open) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.name)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(isDone ? .secondary : .primary)
                        Text(verbatim: done > 0 && !isDone ? String(localized: "\(done) of \(item.refs.count) ayahs") + " · " + item.place : item.holds)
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

struct PlannerActionTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let action: () -> Void

    @Environment(\.appearance) private var appearance
    /// One room for every symbol, or the pair's titles stand on two lines: a book is wider and lower than a circle.
    @ScaledMetric(relativeTo: .title3) private var symbolHeight: CGFloat = 24

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(appearance.accent)
                    .frame(height: symbolHeight)
                    .accessibilityHidden(true)

                // The pair are equals, one height: a second line rather than a shrink (Abu, 2026-12-10: "it's chopped").
                Text(verbatim: title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(verbatim: subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentSurface(rectangle: true)
    }
}

// MARK: - The days after it

struct PlannerComingSection: View {
    let kind: PlannerKind
    let isTodayDone: Bool

    @Environment(\.appearance) private var appearance

    var body: some View {
        let quran = QuranData.shared.quran, days = kind.comingDays(quran)
        if let next = days.first {
            Section {
                PlannerDayRow(day: next, isLead: false)

                if isTodayDone {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation { kind.addTomorrow(quran) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .frame(minWidth: 29)
                                .accessibilityHidden(true)
                            Text(kind == .khatm ? "Read It Today" : "Revise It Today")
                        }
                        .foregroundStyle(appearance.accent)
                    }
                    .accessibilityIdentifier("plannerAddTomorrow")
                }

                NavigationLink(destination: LazyDestination { PlannerDaysPage(kind: kind) }) {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar")
                            .foregroundStyle(appearance.accent)
                            .frame(minWidth: 29)
                            .accessibilityHidden(true)
                        Text("Every Day of the Plan")
                        Spacer(minLength: 8)
                        CountPill(count: days.count, countText: days.count == 1 ? String(localized: "\(days.count) day") : String(localized: "\(days.count) days"))
                    }
                }
                .accessibilityIdentifier("plannerAllDays")
            } header: {
                Text("COMING UP")
            }
            .themedListRowBackground()
        }
    }
}

/// A day, and what it asks for.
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
            Text(verbatim: PlannerWords.count(day.refs) + " · " + PlannerWords.wholePages(day.refs))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 2)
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
        .navigationTitle("Every Day of the Plan")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
