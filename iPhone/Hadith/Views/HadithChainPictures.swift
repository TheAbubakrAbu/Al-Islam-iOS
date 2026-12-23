#if os(iOS)
import SwiftUI

// The pictures of who narrated from whom (Abu, 2026-12-15: "Go go go more in Hadith"): a narrator's
// page as a river, those he narrated from on one side and those he passed it on to on the other; the
// most named narrators of five generations with the chains running down between them to the books; and
// the roads the most hadiths travelled. The counts are `HadithPictureData`'s, made ahead of time by
// Scripts/build_hadith_pictures.py; every stream and every road opens the narrations it stands for.

// MARK: - A narrator's river

/// One stream of a narrator's river: who is at its far end, and how many narrations run through it.
struct NarratorStream: Identifiable, Hashable {
    enum End: Hashable {
        case prophet
        case narrator(Int)
        /// A book whose compiler heard from him.
        case book(String)
        /// Everyone past the ones drawn, this many of them.
        case others(Int)
    }

    enum Side: Hashable { case from, onto }

    let side: Side
    let end: End
    let name: String
    let count: Int

    var id: Self { self }

    /// The most streams drawn on a side before the rest run together.
    static let drawn = 6

    /// Everyone the narrator has narrations from and everyone he passed them on to, the Prophet ﷺ and
    /// the compilers' books among them, the largest first.
    static func all(of profile: HadithNarratorProfile) -> (from: [NarratorStream], onto: [NarratorStream]) {
        let data = HadithPictureData.shared
        let store = HadithNarratorStore.shared
        func person(_ link: HadithPictureData.Link, _ side: Side) -> NarratorStream? {
            store.profile(id: link.id).map {
                NarratorStream(side: side, end: .narrator(link.id),
                               name: HadithNumbers.narratorName(arabic: $0.name, english: $0.english), count: link.count)
            }
        }
        var from = data.heardFrom(profile.id).compactMap { person($0, .from) }
        if profile.fromProphet > 0 {
            from.insert(NarratorStream(side: .from, end: .prophet, name: String(localized: "The Prophet ﷺ"), count: profile.fromProphet), at: 0)
        }
        var onto = data.passedOn(profile.id).compactMap { person($0, .onto) }
        if profile.teacher > 0 {
            var taught: [String: Int] = [:]
            for ref in store.refs(id: profile.id) where ref.role == .teacher { taught[ref.slug, default: 0] += 1 }
            onto += taught.compactMap { slug, count in
                HadithCatalogBook.bySlug[slug].map {
                    NarratorStream(side: .onto, end: .book(slug), name: $0.displayTitle, count: count)
                }
            }
        }
        // The Prophet ﷺ stands first whatever the counts; the rest by theirs.
        from.sort { ($0.end == .prophet ? 0 : 1, -$0.count, $0.name) < ($1.end == .prophet ? 0 : 1, -$1.count, $1.name) }
        onto.sort { (-$0.count, $0.name) < (-$1.count, $1.name) }
        return (from, onto)
    }

    /// The side as drawn: the largest streams, and the rest run together in one.
    static func folded(_ streams: [NarratorStream], side: Side) -> [NarratorStream] {
        guard streams.count > drawn + 1 else { return streams }
        let rest = streams.dropFirst(drawn)
        return Array(streams.prefix(drawn))
            + [NarratorStream(side: side, end: .others(rest.count), name: String(localized: "\(rest.count) more"),
                              count: rest.reduce(0) { $0 + $1.count })]
    }
}

/// A narrator as a river: the narrations run in from those he narrated from, through him, and out to
/// those he passed them on to, each stream as wide as its narrations. A finger reads out a stream; a
/// tap chooses it, and the page offers its narrations and its narrator.
struct NarratorRiver: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction

    let from: [NarratorStream]
    let onto: [NarratorStream]
    let accent: Color
    @Binding var chosen: NarratorStream?
    /// "437 more": everyone, as a list.
    let openAll: () -> Void

    @State private var finger: NarratorStream?
    @ScaledMetric(relativeTo: .caption) private var rowHeight: CGFloat = 50

    private var rows: Int { max(from.count, onto.count, 1) }

    var body: some View {
        let sources = String(localized: "Narrated From"), students = String(localized: "Passed On To")
        if typeSize.isAccessibilitySize {
            // No room for two columns of names with a river between: the same streams, listed.
            VStack(alignment: .leading, spacing: 10) {
                if !from.isEmpty { heading(sources) }
                ForEach(from) { stream in listed(stream) }
                if !onto.isEmpty { heading(students).padding(.top, from.isEmpty ? 0 : 10) }
                ForEach(onto) { stream in listed(stream) }
            }
        } else {
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    heading(sources)
                    Spacer(minLength: 12)
                    heading(students)
                }
                GeometryReader { geometry in river(in: geometry.size) }
                    .frame(height: CGFloat(rows) * rowHeight)
                    .accessibilityRepresentation {
                        VStack { ForEach(from + onto) { stream in listed(stream) } }
                    }
            }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title.localizedUppercase)
            .font(.caption2.weight(.bold))
            .tracking(AppLanguage.letterSpacing(0.8))
            .foregroundStyle(accent)
            .accessibilityAddTraits(.isHeader)
    }

    private func listed(_ stream: NarratorStream) -> some View {
        Button { choose(stream) } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(stream.name).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(stream.count.formatted()).monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.caption)
            .foregroundStyle(stream == chosen ? accent : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(stream.name)
        .accessibilityValue(String(localized: "\(stream.count) narrations"))
    }

    private func choose(_ stream: NarratorStream) {
        Settings.shared.hapticFeedback()
        if case .others = stream.end {
            openAll()
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { chosen = chosen == stream ? nil : stream }
        }
    }

    /// The names' columns, and the river between them.
    private struct Plan {
        let size: CGSize
        let names: CGFloat
        let rowHeight: CGFloat
        let mirrored: Bool

        /// A row's middle: the shorter side stands in the middle of the taller.
        func middle(_ index: Int, of count: Int) -> CGFloat {
            (size.height - CGFloat(count) * rowHeight) / 2 + (CGFloat(index) + 0.5) * rowHeight
        }

        /// Whether a side is drawn on the left.
        func isLeft(_ side: NarratorStream.Side) -> Bool { (side == .from) != mirrored }
    }

    private func river(in size: CGSize) -> some View {
        let plan = Plan(size: size, names: min(max(size.width * 0.36, 96), 200), rowHeight: rowHeight, mirrored: direction == .rightToLeft)
        let lit = finger ?? chosen
        return ZStack(alignment: .topLeading) {
            RiverInk(from: from, onto: onto, lit: lit, accent: accent,
                     names: plan.names, rowHeight: rowHeight, mirrored: plan.mirrored)
            column(from, plan: plan, lit: lit)
            column(onto, plan: plan, lit: lit)

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { stream(at: $0, plan: plan) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: { location in
                    if let stream = stream(at: location, plan: plan) { choose(stream) }
                }
            )

            if let finger, let index = side(finger).firstIndex(of: finger) {
                DataCalloutPlacement(x: size.width / 2, top: plan.middle(index, of: side(finger).count) - rowHeight / 2, ceiling: 0) {
                    DataCalloutView(callout: callout(finger))
                        .environment(\.layoutDirection, direction)
                }
                .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func side(_ stream: NarratorStream) -> [NarratorStream] { stream.side == .from ? from : onto }

    private func column(_ streams: [NarratorStream], plan: Plan, lit: NarratorStream?) -> some View {
        ForEach(Array(streams.enumerated()), id: \.element) { index, stream in
            let left = plan.isLeft(stream.side)
            name(stream, trailing: !left)
                .foregroundStyle(stream == lit ? accent : .primary)
                .opacity(lit == nil || stream == lit ? 1 : 0.45)
                .frame(width: plan.names, height: plan.rowHeight, alignment: left ? .leading : .trailing)
                .environment(\.layoutDirection, .leftToRight)
                .position(x: left ? plan.names / 2 : plan.size.width - plan.names / 2, y: plan.middle(index, of: streams.count))
        }
    }

    private func name(_ stream: NarratorStream, trailing: Bool) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 0) {
            Text(stream.name)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(stream.count.formatted())
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(trailing ? .trailing : .leading)
    }

    private func stream(at location: CGPoint, plan: Plan) -> NarratorStream? {
        let left = location.x < plan.size.width / 2
        let streams = plan.isLeft(.from) == left ? from : onto
        guard !streams.isEmpty else { return nil }
        let top = (plan.size.height - CGFloat(streams.count) * plan.rowHeight) / 2
        return streams[min(max(Int((location.y - top) / plan.rowHeight), 0), streams.count - 1)]
    }

    private func callout(_ stream: NarratorStream) -> DataCallout {
        var lines = [DataCallout.Line(value: String(localized: "\(stream.count) narrations"), color: accent)]
        if case let .narrator(id) = stream.end, let profile = HadithNarratorStore.shared.profile(id: id) {
            let generation = HadithNarratorGeneration.label(profile.generation)
            if !generation.isEmpty { lines.append(DataCallout.Line(value: generation)) }
        }
        return DataCallout(stream.name, lines: lines)
    }
}

/// The river's ink: each stream drawn from its name to the narrator in the middle, as wide at him as
/// its share of his narrations, and no wider at its name than the row.
private struct RiverInk: View {
    let from: [NarratorStream]
    let onto: [NarratorStream]
    let lit: NarratorStream?
    let accent: Color
    let names: CGFloat
    let rowHeight: CGFloat
    let mirrored: Bool

    var body: some View {
        Canvas { context, size in
            let bar: CGFloat = 9
            let middle = size.width / 2
            let totals = [from, onto].map { $0.reduce(0) { $0 + $1.count } }
            let most = CGFloat(max(totals.max() ?? 1, 1))
            // The narrator stands most of the picture's height, a little in from its ends.
            let tall = max(size.height - 18, rowHeight * 0.8)
            for (streams, total) in zip([from, onto], totals) where total > 0 {
                let onLeft = (streams.first?.side == .from) != mirrored
                let outer = onLeft ? names + 5 : size.width - names - 5
                let inner = onLeft ? middle - bar / 2 : middle + bar / 2
                let top = (size.height - CGFloat(streams.count) * rowHeight) / 2
                var edge = size.height / 2 - tall * CGFloat(total) / most / 2
                for (index, stream) in streams.enumerated() {
                    let wide = tall * CGFloat(stream.count) / most
                    let y = top + (CGFloat(index) + 0.5) * rowHeight
                    let narrow = min(max(wide, 1.4), rowHeight * 0.66)
                    let path = Self.ribbon(x0: outer, y0: y, width0: narrow, x1: inner, y1: edge + wide / 2, width1: max(wide, 0.8))
                    edge += wide
                    context.fill(path, with: shading(stream, outer: outer, inner: inner))
                }
            }
            let narrator = CGRect(x: middle - bar / 2, y: (size.height - tall) / 2, width: bar, height: tall)
            context.fill(Path(roundedRect: narrator, cornerRadius: bar / 2), with: .color(accent))
        }
        .accessibilityHidden(true)
    }

    private func shading(_ stream: NarratorStream, outer: CGFloat, inner: CGFloat) -> GraphicsContext.Shading {
        let isLit = stream == lit
        var ink = accent
        if case .others = stream.end { ink = Color.primary.opacity(isLit ? 0.8 : 0.45) }
        let strength = lit == nil ? 1 : (isLit ? 1.7 : 0.35)
        return .linearGradient(Gradient(colors: [ink.opacity(min(0.2 * strength, 1)), ink.opacity(min(0.52 * strength, 1))]),
                               startPoint: CGPoint(x: outer, y: 0), endPoint: CGPoint(x: inner, y: 0))
    }

    static func ribbon(x0: CGFloat, y0: CGFloat, width0: CGFloat, x1: CGFloat, y1: CGFloat, width1: CGFloat) -> Path {
        var path = Path()
        let bend = (x1 - x0) * 0.5
        path.move(to: CGPoint(x: x0, y: y0 - width0 / 2))
        path.addCurve(to: CGPoint(x: x1, y: y1 - width1 / 2),
                      control1: CGPoint(x: x0 + bend, y: y0 - width0 / 2), control2: CGPoint(x: x1 - bend, y: y1 - width1 / 2))
        path.addLine(to: CGPoint(x: x1, y: y1 + width1 / 2))
        path.addCurve(to: CGPoint(x: x0, y: y0 + width0 / 2),
                      control1: CGPoint(x: x1 - bend, y: y1 + width1 / 2), control2: CGPoint(x: x0 + bend, y: y0 + width0 / 2))
        path.closeSubpath()
        return path
    }
}

/// The river on a narrator's page, and under it the doors of the stream chosen in it: the narrations
/// that run through it, and the page of whoever is at its end.
struct NarratorRiverSection: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreenInstances) private var openInstances
    private let settings = Settings.shared

    let profile: HadithNarratorProfile
    let from: [NarratorStream]
    let onto: [NarratorStream]
    @Binding var door: NarratorRiverDoor?

    @State private var chosen: NarratorStream?

    var body: some View {
        if !from.isEmpty || !onto.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    NarratorRiver(from: NarratorStream.folded(from, side: .from), onto: NarratorStream.folded(onto, side: .onto),
                                  accent: appearance.accent, chosen: $chosen) { door = .everyone }
                    Text("Each stream is as wide as the narrations that run through it. Tap a name to see those narrations or open that narrator's page.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)

                if let chosen {
                    narrationsRow(chosen)
                    personRow(chosen)
                }
            } header: {
                Text("TEACHERS & STUDENTS")
            }
        }
    }

    /// "1,062 Narrations / Ibn Shihab from ‘Urwah".
    private func narrationsRow(_ stream: NarratorStream) -> some View {
        let name = HadithNumbers.narratorName(arabic: profile.name, english: profile.english)
        let road: HadithRoad
        let line: String
        switch stream.end {
        case .prophet:
            road = .fromProphet(profile.id)
            line = String(localized: "\(name), from the Prophet ﷺ")
        case let .book(slug):
            road = .taught(profile.id, slug: slug)
            line = String(localized: "\(name), in \(stream.name)")
        case let .narrator(id):
            road = stream.side == .from ? .link(teacher: id, student: profile.id) : .link(teacher: profile.id, student: id)
            line = stream.side == .from ? String(localized: "\(name), from \(stream.name)") : String(localized: "\(stream.name), from \(name)")
        case .others:
            road = .fromProphet(profile.id)
            line = ""
        }
        return Button {
            settings.hapticFeedback()
            door = .road(road)
        } label: {
            SettingsRowLabel(title: String(localized: "\(stream.count) narrations"), systemImage: "text.book.closed",
                             subtitle: line, showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The narrator at the stream's end, greyed when the page came from his (`OpenScreens`).
    @ViewBuilder
    private func personRow(_ stream: NarratorStream) -> some View {
        if case let .narrator(id) = stream.end, let person = HadithNarratorStore.shared.profile(id: id) {
            let isOpen = openInstances.contains(OpenScreenInstance(screen: .hadithNarrator, id: "\(id)"))
            let generation = HadithNarratorGeneration.label(person.generation)
            let line = [generation, String(localized: "\(person.narrations) narrations")].filter { !$0.isEmpty }.joined(separator: " · ")
            Button {
                settings.hapticFeedback()
                door = .narrator(id)
            } label: {
                SettingsRowLabel(title: stream.name, systemImage: "person.text.rectangle",
                                 subtitle: isOpen ? OpenScreen.hadithNarrator.alreadyHereCaption : line, showsChevron: !isOpen)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isOpen)
            .opacity(isOpen ? 0.55 : 1)
        }
    }
}

/// What a narrator's river opens.
enum NarratorRiverDoor: Hashable {
    case road(HadithRoad)
    case narrator(Int)
    /// Everyone he narrated from and everyone he passed on to.
    case everyone
}

/// The page behind a river's door.
struct NarratorRiverDestination: View {
    let door: NarratorRiverDoor
    let profile: HadithNarratorProfile
    let screens: Set<OpenScreen>
    let instances: Set<OpenScreenInstance>

    var body: some View {
        switch door {
        case let .road(road):
            HadithRoadView(road: road)
        case let .narrator(id):
            LazyDestination { HadithNarratorView(narratorID: id) }
                .carryingOpenScreens(screens, instances)
        case .everyone:
            LazyDestination { HadithNarratorCircleView(profile: profile) }
                .carryingOpenScreens(screens, instances)
        }
    }
}

// MARK: - Everyone he narrated from and passed on to

/// Everyone at the ends of a narrator's streams, each with the narrations between them: the river's
/// "437 more", in full.
struct HadithNarratorCircleView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openInstances
    private let settings = Settings.shared

    let profile: HadithNarratorProfile

    @State private var query = ""
    @State private var door: NarratorRiverDoor?
    @State private var streams: (from: [NarratorStream], onto: [NarratorStream])

    init(profile: HadithNarratorProfile) {
        self.profile = profile
        _streams = State(initialValue: NarratorStream.all(of: profile))
    }

    var body: some View {
        let from = matching(streams.from), onto = matching(streams.onto)
        List {
            Group {
                section(String(localized: "Narrated From"), from)
                section(String(localized: "Passed On To"), onto)
                if from.isEmpty, onto.isEmpty {
                    Section {
                        EmptyStateView("No narrator's name carries \u{201C}\(query.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}.", symbol: "magnifyingglass")
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: $query, placeholder: String(localized: "Search narrators"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .pushDestination(item: $door) { door in
            NarratorRiverDestination(door: door, profile: profile, screens: openScreens, instances: openInstances)
        }
        .navigationTitle(HadithNumbers.narratorName(arabic: profile.name, english: profile.english))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func matching(_ streams: [NarratorStream]) -> [NarratorStream] {
        let wanted = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return streams }
        let spellings = LatinSpelling.alternatives(of: wanted)
        return streams.filter {
            $0.name.range(of: wanted, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || $0.name.foldedForLatinSearch.containsAny(of: spellings)
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ streams: [NarratorStream]) -> some View {
        if !streams.isEmpty {
            Section {
                ForEach(streams) { stream in row(stream) }
            } header: {
                SectionPillHeader(title: title.localizedUppercase, count: streams.count, countText: streams.count.formatted())
            }
        }
    }

    /// Opens the narrations between the two: the river's own rows open the person.
    private func row(_ stream: NarratorStream) -> some View {
        Button {
            settings.hapticFeedback()
            switch stream.end {
            case .prophet: door = .road(.fromProphet(profile.id))
            case let .book(slug): door = .road(.taught(profile.id, slug: slug))
            case let .narrator(id):
                door = .road(stream.side == .from ? .link(teacher: id, student: profile.id) : .link(teacher: profile.id, student: id))
            case .others: break
            }
        } label: {
            HStack(spacing: 10) {
                Text(stream.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                CountPill(count: stream.count, countText: stream.count.formatted())
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(stream.name)
        .accessibilityValue(String(localized: "\(stream.count) narrations"))
    }
}

// MARK: - The narrations of a road

/// Every narration that came down one road, under the road drawn as a line of beads.
struct HadithRoadView: View {
    @Environment(\.appearance) private var appearance

    let road: HadithRoad
    @StateObject private var list: HadithListModel

    init(road: HadithRoad) {
        self.road = road
        _list = StateObject(wrappedValue: HadithListModel(requests: road.narrations().map {
            HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook)
        }))
    }

    var body: some View {
        HadithResolvedList(
            model: list,
            emptyText: String(localized: "No narration naming this narrator could be read."),
            footnote: String(localized: "Counted ahead of time from the chains the app can read. Names are matched as the narrations write them, so one man written two ways can be two narrators.")
        ) {
            Section {
                VStack(spacing: 8) {
                    HadithRoadLine(names: HadithRoadLine.names(road.narrators), startsAtProphet: road.startsAtProphet,
                                   weight: 4, accent: appearance.accent)
                    Text(String(localized: "\(list.entries.count) narrations came down this road."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
        }
        .navigationTitle(String(localized: "Narrations"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A road as a line of beads, from the Prophet ﷺ (a ring) or a narrator on to the next, each name under
/// its bead.
struct HadithRoadLine: View {
    let names: [String]
    let startsAtProphet: Bool
    /// The line's thickness.
    let weight: CGFloat
    let accent: Color

    @ScaledMetric(relativeTo: .caption) private var bead: CGFloat = 13
    @Environment(\.dynamicTypeSize) private var typeSize

    static func names(_ narrators: [Int]) -> [String] {
        narrators.map { id in
            HadithNarratorStore.shared.profile(id: id).map { HadithNumbers.narratorName(arabic: $0.name, english: $0.english) } ?? ""
        }
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize { down } else { across }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(((startsAtProphet ? [String(localized: "The Prophet ﷺ")] : []) + names).formatted(.list(type: .and)))
    }

    /// At the largest text a name needs the whole line: the road runs down, a name beside each bead.
    private var down: some View {
        let stops = (startsAtProphet ? [String(localized: "The Prophet ﷺ")] : []) + names
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(stops.enumerated()), id: \.offset) { index, name in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle()
                        .fill(index == 0 && startsAtProphet ? accent.opacity(0.16) : accent)
                        .overlay(Circle().strokeBorder(accent, lineWidth: 1.4))
                        .frame(width: bead, height: bead)
                    Text(name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var across: some View {
        HStack(alignment: .top, spacing: 0) {
            if startsAtProphet {
                stop(isFirst: true, isLast: names.isEmpty, name: "") {
                    Circle().strokeBorder(accent, lineWidth: 1.4)
                        .background(Circle().fill(accent.opacity(0.16)))
                        .overlay(Text(verbatim: "ﷺ").font(.system(size: bead * 0.95, weight: .semibold)).foregroundStyle(accent))
                        .frame(width: bead * 1.7, height: bead * 1.7)
                }
                .frame(width: bead * 2.2)
            }
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                stop(isFirst: index == 0 && !startsAtProphet, isLast: index == names.count - 1, name: name) {
                    Circle().fill(accent).frame(width: bead, height: bead)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func stop<Bead: View>(isFirst: Bool, isLast: Bool, name: String, @ViewBuilder bead mark: () -> Bead) -> some View {
        VStack(spacing: 3) {
            ZStack {
                HStack(spacing: 0) {
                    Rectangle().fill(accent.opacity(isFirst ? 0 : 0.4)).frame(height: weight)
                    Rectangle().fill(accent.opacity(isLast ? 0 : 0.4)).frame(height: weight)
                }
                mark()
            }
            .frame(height: bead * 1.8)
            if !name.isEmpty {
                Text(name)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 3)
            }
        }
    }
}

// MARK: - Five generations, down to the books

/// The narrators named most in each of the first five generations, and the books at the foot, with the
/// narrations that ran between them.
struct GenerationFlow {
    struct Stop: Identifiable {
        enum Kind: Hashable { case prophet, narrator(Int), book(String) }
        let kind: Kind
        let name: String
        let count: Int
        let row: Int
        /// Across the picture, 0 to 1.
        var x: CGFloat
        var id: Kind { kind }
    }

    struct Run {
        let upper: Int
        let lower: Int
        let count: Int
    }

    var stops: [Stop] = []
    var runs: [Run] = []
    var rows = 0

    static let generations = 5
    static let across = 6

    static func make(_ narrators: [HadithNumbers.NarratorDot]) -> GenerationFlow {
        let data = HadithPictureData.shared
        guard data.isBundled else { return GenerationFlow() }
        var flow = GenerationFlow()
        flow.stops.append(Stop(kind: .prophet, name: String(localized: "The Prophet ﷺ"), count: 0, row: 0, x: 0.5))
        var above = [0]
        for generation in 1...generations {
            let chosen = narrators.filter { $0.generation == generation }.sorted { $0.narrations > $1.narrations }.prefix(across)
            let found = chosen.map { dot -> (dot: HadithNumbers.NarratorDot, links: [(stop: Int, count: Int)]) in
                let links = above.compactMap { index -> (stop: Int, count: Int)? in
                    switch flow.stops[index].kind {
                    case .prophet: return dot.fromProphet > 0 ? (index, dot.fromProphet) : nil
                    case let .narrator(teacher):
                        let count = data.count(from: teacher, to: dot.id)
                        return count > 0 ? (index, count) : nil
                    case .book: return nil
                    }
                }
                return (dot, links)
            }
            above = flow.place(found.map { entry in
                (Stop(kind: .narrator(entry.dot.id), name: entry.dot.displayName, count: entry.dot.narrations, row: generation, x: 0), entry.links)
            }, spreading: generation == 1)
        }
        // The books whose compilers heard from the last of them.
        var books: [String: [(stop: Int, count: Int)]] = [:]
        for index in above {
            guard case let .narrator(id) = flow.stops[index].kind else { continue }
            var taught: [String: Int] = [:]
            for ref in HadithNarratorStore.shared.refs(id: id) where ref.role == .teacher { taught[ref.slug, default: 0] += 1 }
            for (slug, count) in taught { books[slug, default: []].append((index, count)) }
        }
        let shown = books.sorted { ($1.value.reduce(0) { $0 + $1.count }, $0.key) < ($0.value.reduce(0) { $0 + $1.count }, $1.key) }.prefix(across)
        _ = flow.place(shown.compactMap { slug, links in
            HadithCatalogBook.bySlug[slug].map {
                (Stop(kind: .book(slug), name: $0.displayTitle, count: links.reduce(0) { $0 + $1.count }, row: generations + 1, x: 0), links)
            }
        }, spreading: false)
        flow.rows = generations + 2
        return flow
    }

    /// Sets a row of stops side by side, each as near as it can be under those it hears from, so the
    /// runs cross as little as they can; the Companions, who all hear from one, with the largest in the
    /// middle. Returns where they stand in `stops`.
    private mutating func place(_ row: [(stop: Stop, links: [(stop: Int, count: Int)])], spreading: Bool) -> [Int] {
        guard !row.isEmpty else { return [] }
        var order = Array(row.indices)
        if spreading {
            var spread: [Int] = []
            for (rank, index) in row.indices.enumerated() {
                if rank.isMultiple(of: 2) { spread.append(index) } else { spread.insert(index, at: 0) }
            }
            order = spread
        } else {
            let pull = row.map { entry -> CGFloat in
                let total = entry.links.reduce(0) { $0 + $1.count }
                guard total > 0 else { return 0.5 }
                return entry.links.reduce(0) { $0 + stops[$1.stop].x * CGFloat($1.count) } / CGFloat(total)
            }
            order.sort { (pull[$0], $0) < (pull[$1], $1) }
        }
        var placed: [Int] = []
        for (slot, index) in order.enumerated() {
            var stop = row[index].stop
            stop.x = (CGFloat(slot) + 0.5) / CGFloat(order.count)
            stops.append(stop)
            placed.append(stops.count - 1)
            for link in row[index].links { runs.append(Run(upper: link.stop, lower: stops.count - 1, count: link.count)) }
        }
        return placed
    }
}

/// The flow drawn: the Prophet ﷺ at the top, a row of beads for each generation, each bead as large as
/// its narrations, and the books at the foot, joined by runs as wide as the narrations between the two.
/// A finger lights the runs of the bead under it; a tap opens its page.
struct GenerationFlowPicture: View {
    let flow: GenerationFlow
    let accent: Color
    let open: (GenerationFlow.Stop.Kind) -> Void

    @State private var finger: GenerationFlow.Stop.Kind?

    private let rowHeight: CGFloat = 86
    private let head: CGFloat = 22

    /// Room under the last row for the books' names.
    private let foot: CGFloat = 46

    private var height: CGFloat { head + CGFloat(max(flow.rows - 1, 0)) * rowHeight - 10 + foot }

    static func radius(_ stop: GenerationFlow.Stop, most: Int) -> CGFloat {
        switch stop.kind {
        case .prophet: return 17
        case .book: return 8
        case .narrator: return max(18 * CGFloat((Double(stop.count) / Double(max(most, 1))).squareRoot()), 4)
        }
    }

    private func center(_ stop: GenerationFlow.Stop, width: CGFloat) -> CGPoint {
        let x = AppLanguage.isRightToLeft ? 1 - stop.x : stop.x
        return CGPoint(x: x * width, y: head + CGFloat(stop.row) * rowHeight - (stop.row == 0 ? 0 : 10))
    }

    var body: some View {
        GeometryReader { geometry in
            picture(width: geometry.size.width)
        }
        .frame(height: height)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How the hadiths travelled"))
        .accessibilityValue(flow.stops.compactMap { stop -> String? in
            if case .narrator = stop.kind { return "\(stop.name), " + String(localized: "\(stop.count) narrations") }
            return nil
        }.joined(separator: "; "))
    }

    private func picture(width: CGFloat) -> some View {
        let centers = flow.stops.map { center($0, width: width) }
        let shown = flow.stops.firstIndex { $0.kind == finger }
        return ZStack(alignment: .topLeading) {
            GenerationFlowInk(flow: flow, centers: centers, lit: shown, accent: accent)

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { nearest(to: $0, centers: centers) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: { location in
                    guard let found = nearest(to: location, centers: centers), found != .prophet else { return }
                    Settings.shared.hapticFeedback()
                    open(found)
                }
            )

            if let shown, flow.stops[shown].kind != .prophet {
                DataCalloutPlacement(x: centers[shown].x, top: centers[shown].y - 22, ceiling: 0) {
                    DataCalloutView(callout: callout(flow.stops[shown]))
                        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func nearest(to location: CGPoint, centers: [CGPoint]) -> GenerationFlow.Stop.Kind? {
        // A bead and the name under it are one target.
        let scored = centers.indices.map { (index: $0, distance: hypot(centers[$0].x - location.x, (centers[$0].y + 8 - location.y) * 0.8)) }
        guard let best = scored.min(by: { $0.distance < $1.distance }), best.distance < 44 else { return nil }
        return flow.stops[best.index].kind
    }

    private func callout(_ stop: GenerationFlow.Stop) -> DataCallout {
        var lines: [DataCallout.Line] = []
        switch stop.kind {
        case .prophet: break
        case .narrator:
            lines.append(DataCallout.Line(value: String(localized: "\(stop.count) narrations"), color: accent))
            lines.append(DataCallout.Line(value: HadithNarratorGeneration.title(stop.row)))
        case .book:
            lines.append(DataCallout.Line(value: String(localized: "\(stop.count) hadiths from the narrators above"), color: accent))
        }
        return DataCallout(stop.name, lines: lines)
    }
}

/// A name under a bead, as a canvas draws it: broken between its words (or after an "al-") on up to three
/// lines, each centred, a little smaller where a word would not fit its room whole.
struct NameUnderBead {
    let lines: [GraphicsContext.ResolvedText]
    let widths: [CGFloat]
    let lineHeight: CGFloat

    var height: CGFloat { lineHeight * CGFloat(lines.count) }
    var width: CGFloat { widths.max() ?? 0 }

    init(_ name: String, room: CGFloat, size: CGFloat = 10, in context: GraphicsContext) {
        var pieces: [(text: String, joined: Bool)] = []
        for word in name.split(separator: " ") {
            let parts = word.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            for (index, part) in parts.enumerated() where !part.isEmpty {
                pieces.append((index + 1 < parts.count ? part + "-" : part, index > 0))
            }
        }
        func resolved(_ text: String, _ size: CGFloat) -> (text: GraphicsContext.ResolvedText, width: CGFloat) {
            let text = context.resolve(Text(text).font(.system(size: size, weight: .semibold)).foregroundColor(.primary))
            return (text, text.measure(in: CGSize(width: 1000, height: 100)).width)
        }
        let smallest = size * 0.7
        for size in stride(from: size, through: smallest, by: -0.5) {
            var rows: [String] = []
            for piece in pieces {
                if let last = rows.last {
                    let longer = last + (piece.joined ? "" : " ") + piece.text
                    if resolved(longer, size).width <= room {
                        rows[rows.count - 1] = longer
                        continue
                    }
                }
                rows.append(piece.text)
            }
            let found = rows.map { resolved($0, size) }
            let fits = rows.count <= 3 && found.allSatisfy { $0.width <= room }
            guard fits || size - 0.5 < smallest else { continue }
            lines = Array(found.prefix(3).map(\.text))
            widths = Array(found.prefix(3).map(\.width))
            lineHeight = size * 1.2
            return
        }
        let whole = resolved(name, size * 0.7)
        lines = [whole.text]
        widths = [whole.width]
        lineHeight = size * 0.84
    }

    func draw(centeredOn x: CGFloat, top: CGFloat, in context: GraphicsContext) {
        for (index, line) in lines.enumerated() {
            context.draw(line, at: CGPoint(x: x, y: top + lineHeight * (CGFloat(index) + 0.5)), anchor: .center)
        }
    }
}

private struct GenerationFlowInk: View {
    let flow: GenerationFlow
    let centers: [CGPoint]
    let lit: Int?
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let most = flow.stops.map(\.count).max() ?? 1
            let widest = CGFloat(flow.runs.map(\.count).max() ?? 1)
            let radii = flow.stops.map { GenerationFlowPicture.radius($0, most: most) }
            // The stops the lit one is joined to, and itself.
            var near = Set<Int>()
            if let lit {
                near.insert(lit)
                for run in flow.runs where run.upper == lit || run.lower == lit { near.formUnion([run.upper, run.lower]) }
            }

            let room = size.width / CGFloat(GenerationFlow.across) - 3
            let names = flow.stops.map { stop in stop.row > 0 ? NameUnderBead(stop.name, room: room, in: context) : nil }
            let boxes = names.indices.map { index -> CGRect in
                guard let name = names[index] else { return .null }
                return CGRect(x: centers[index].x - name.width / 2, y: centers[index].y + radii[index] + 3,
                              width: name.width, height: name.height)
            }

            // The runs, thin under thick, with the names' places cleared through them.
            context.drawLayer { layer in
                for run in flow.runs.sorted(by: { $0.count < $1.count }) {
                    let isLit = lit == nil || run.upper == lit || run.lower == lit
                    let start = CGPoint(x: centers[run.upper].x, y: centers[run.upper].y)
                    let end = CGPoint(x: centers[run.lower].x, y: centers[run.lower].y)
                    var path = Path()
                    let bend = (end.y - start.y) * 0.5
                    path.move(to: start)
                    path.addCurve(to: end, control1: CGPoint(x: start.x, y: start.y + bend), control2: CGPoint(x: end.x, y: end.y - bend))
                    let width = max(15 * CGFloat(run.count) / widest, 0.7)
                    layer.stroke(path, with: .color(accent.opacity(isLit ? (lit == nil ? 0.36 : 0.75) : 0.07)),
                                 style: StrokeStyle(lineWidth: width, lineCap: .round))
                }
                layer.blendMode = .destinationOut
                for index in flow.stops.indices {
                    if !boxes[index].isNull {
                        layer.fill(Path(roundedRect: boxes[index].insetBy(dx: -2, dy: -0.5), cornerRadius: 4), with: .color(.black.opacity(0.82)))
                    }
                    let ring = radii[index] + 2
                    layer.fill(Path(ellipseIn: CGRect(x: centers[index].x - ring, y: centers[index].y - ring, width: ring * 2, height: ring * 2)), with: .color(.black))
                }
            }

            for (index, stop) in flow.stops.enumerated() {
                let dim = lit != nil && !near.contains(index)
                var layer = context
                layer.opacity = dim ? 0.3 : 1
                let circle = CGRect(x: centers[index].x - radii[index], y: centers[index].y - radii[index], width: radii[index] * 2, height: radii[index] * 2)
                switch stop.kind {
                case .prophet:
                    layer.fill(Path(ellipseIn: circle), with: .color(accent.opacity(0.16)))
                    layer.stroke(Path(ellipseIn: circle), with: .color(accent), lineWidth: 1.4)
                    layer.draw(Text(verbatim: "ﷺ").font(.system(size: 19, weight: .semibold)).foregroundColor(accent), at: centers[index], anchor: .center)
                case .narrator:
                    layer.fill(Path(ellipseIn: circle), with: .color(accent))
                case .book:
                    // A little book: its spine set off from its cover.
                    let cover = CGRect(x: circle.minX, y: circle.minY - 1, width: circle.width, height: circle.height + 2)
                    layer.fill(Path(roundedRect: cover, cornerRadius: 2.5), with: .color(.primary))
                    layer.fill(Path(CGRect(x: cover.minX + 3, y: cover.minY + 2, width: 1.2, height: cover.height - 4)), with: .color(Color(.systemBackground)))
                }
                names[index]?.draw(centeredOn: centers[index].x, top: boxes[index].minY, in: layer)
            }
        }
        .accessibilityHidden(true)
    }
}

#endif
