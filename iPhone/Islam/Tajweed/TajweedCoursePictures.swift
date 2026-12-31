#if os(iOS)
import SwiftUI

// The Tajweed Course in pictures (Abu, 2026-12-16): its 58 lessons as blocks as wide as their minutes,
// filled as they are done; the Tajweed Test's chapters as the climb the Reading Test has; the best round of
// each kind of question; and how many words of the Quran each rule lesson opens.

/// Every lesson a block, a chapter a row, widths on one scale of minutes.
struct CourseShelf: View {
    let course: TajweedLessonsStore.Course
    let done: Set<String>
    let accent: Color
    let open: (TajweedLesson) -> Void
    @Environment(\.layoutDirection) private var direction

    private static let rowHeight: CGFloat = 26
    private static let titleHeight: CGFloat = 17
    private static let gap: CGFloat = 12
    private var rowStep: CGFloat { Self.rowHeight + Self.titleHeight + Self.gap }

    var body: some View {
        let longest = CGFloat(course.chapters.map { $0.lessons.reduce(0) { $0 + $1.minutes } }.max() ?? 1)
        let height = CGFloat(course.chapters.count) * rowStep - Self.gap
        let next = course.lessons.first { !done.contains($0.id) }?.id
        let lessons = Dictionary(course.lessons.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        HeightFromWidth(height: { _ in height }) {
            GeometryReader { geometry in
                let spots = spots(width: geometry.size.width, longest: longest)
                ZStack(alignment: .topLeading) {
                    ForEach(Array(course.chapters.enumerated()), id: \.element.id) { row, chapter in
                        HStack {
                            Text(chapter.title.localizedDisplay).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 6)
                            Text(verbatim: "\(chapter.lessons.filter { done.contains($0.id) }.count)/\(chapter.lessons.count)".localizedDigits).monospacedDigit()
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .environment(\.layoutDirection, direction)
                        .frame(width: geometry.size.width, height: Self.titleHeight)
                        .offset(y: CGFloat(row) * rowStep)
                    }
                    ForEach(spots) { spot in
                        if let lesson = lessons[spot.id] {
                            let color = lesson.accent(fallback: accent), isDone = done.contains(spot.id)
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isDone ? color : color.opacity(0.22))
                                .overlay {
                                    if spot.id == next { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(accent, lineWidth: 2) }
                                    if isDone { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(.white).shadow(color: .black.opacity(0.4), radius: 1) }
                                }
                                .frame(width: spot.frame.width, height: spot.frame.height)
                                .offset(x: spot.frame.minX, y: spot.frame.minY)
                        }
                    }
                    PictureScrub<String>(find: { nearestSpot(spots, to: $0, reach: 8) }, callout: { id in
                        lessons[id].map { DataCallout($0.titleEn.localizedDisplay, value: String(localized: "\($0.minutes) minutes")) }
                    }, tap: { id in lessons[id].map(open) })
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Every lesson, as wide as its minutes"))
        .accessibilityValue(String(localized: "\(course.lessons.filter { done.contains($0.id) }.count) of \(course.lessons.count) lessons done"))
    }

    private func spots(width: CGFloat, longest: CGFloat) -> [PictureSpot<String>] {
        // Lessons read from the side the language does.
        let mirrored = direction == .rightToLeft
        var spots: [PictureSpot<String>] = []
        for (row, chapter) in course.chapters.enumerated() {
            var x: CGFloat = 0
            let y = CGFloat(row) * rowStep + Self.titleHeight
            for lesson in chapter.lessons {
                let wide = width * CGFloat(lesson.minutes) / longest
                spots.append(PictureSpot(id: lesson.id, frame: CGRect(x: mirrored ? width - x - wide + 1 : x + 1, y: y, width: max(wide - 2, 4), height: Self.rowHeight), corner: 5))
                x += wide
            }
        }
        return spots
    }
}

struct TajweedCoursePicturesView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var lessons = TajweedLessonProgress.shared
    @ObservedObject private var test = TajweedTestProgress.shared
    @State private var course: TajweedLessonsStore.Course? = TajweedLessonsStore.shared.courseIfLoaded
    @State private var openedLesson: String?
    @State private var openedTier: String?

    /// The lessons read ahead of the page, for its door.
    static func warm() async {
        _ = await Task.detached(priority: .utility) { TajweedLessonsStore.shared.course() }.value
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "lanterns")
                if let course { sections(course) }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "tajweedCourse")
        .navigationTitle(String(localized: "Your Tajweed"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if course == nil { course = await Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value }
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-tajweedTestSeed"), arguments.indices.contains(index + 1), let count = Int(arguments[index + 1]), let course {
                test.debugSeed(passed: count, tiers: TajweedTestLadder.tiers(in: course))
            }
            #endif
        }
        .pushDestination(isPresented: Binding(get: { openedLesson != nil }, set: { if !$0 { openedLesson = nil } })) {
            if let openedLesson { TajweedLessonScreen(lessonID: openedLesson) }
        }
        .pushDestination(isPresented: Binding(get: { openedTier != nil }, set: { if !$0 { openedTier = nil } })) {
            if let course, let openedTier, let tier = TajweedTestLadder.tier(id: openedTier, in: course) {
                TajweedTestTierView(tier: tier, tiers: TajweedTestLadder.tiers(in: course))
            }
        }
    }

    @ViewBuilder
    private func sections(_ course: TajweedLessonsStore.Course) -> some View {
        let all = course.lessons, left = all.filter { !lessons.isDone($0.id) }.reduce(0) { $0 + $1.minutes }
        Section {
            DataChartBlock(title: String(localized: "Every lesson, as wide as its minutes"),
                           note: left == 0 ? String(localized: "You have done them all.") : String(localized: "\(left) minutes left. Touch a lesson to read its name, tap it to open it.")) {
                CourseShelf(course: course, done: lessons.done, accent: appearance.accent) { openedLesson = $0.id }
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE COURSE ON ONE SHELF"), icon: "books.vertical")
        }

        let tiers = TajweedTestLadder.tiers(in: course), next = test.nextTier(in: tiers)
        Section {
            DataChartBlock(title: String(localized: "The Tajweed Test, chapter by chapter"), note: String(localized: "Touch a stone to read its chapter, tap it to open its test.")) {
                StudyClimb(stages: TajweedTestLadder.stages(in: course).enumerated().map { index, group in
                    StudyClimbStage(id: index, title: group.stage?.titleEn.localizedDisplay ?? String(localized: "More chapters"),
                                    systemImage: TajweedTestLadder.systemImage(for: group.stage),
                                    tiers: group.tiers.map { .init(id: $0.id, title: $0.title, record: test.record(for: $0), isNext: $0 == next) })
                }, accent: appearance.accent) { openedTier = $0 }
            }

            let skills = skills(tiers)
            if !skills.isEmpty {
                DataChartBlock(title: String(localized: "Your best rounds"), note: String(localized: "By kind of question, over the chapters you have practised it in.")) {
                    DataRowChart(bars: skills, figure: { String(localized: "\(Int($0.value.rounded()))%") })
                }
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE CLIMB"), icon: NewerSymbol.named("mountain.2"))
        }

        let worth = worth(course)
        if !worth.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "What each rule lesson opens"), note: String(localized: "How many times the rule comes in the Quran. Tap one to open its lesson.")) {
                    DataRowChart(bars: worth, labelLimit: 190) { openedLesson = $0.id }
                }
            } header: {
                ResourceSectionHeader(String(localized: "WHAT A LESSON IS WORTH"), icon: "key")
            }
        }
    }

    /// The best practice round of each kind of question, averaged over the chapters it was tried in.
    private func skills(_ tiers: [TajweedTestTier]) -> [DataBar] {
        TajweedTestSkill.allCases.compactMap { skill in
            let rounds = tiers.compactMap { test.record(for: $0).skillBest[skill.rawValue] }
            guard !rounds.isEmpty else { return nil }
            let mean = Double(rounds.reduce(0, +)) / Double(rounds.count)
            return DataBar(id: skill.rawValue, label: skill.title, value: mean, spoken: String(localized: "\(Int(mean.rounded()))%"))
        }
    }

    private func worth(_ course: TajweedLessonsStore.Course) -> [DataBar] {
        var seen = Set<String>()
        return course.lessons.compactMap { lesson -> DataBar? in
            guard let code = lesson.ruleCode, let count = TajweedRuleTimes.byRule[code] else { return nil }
            // The natural madd is taught twice: its own lesson, in the chapter of the madds, speaks for it.
            if course.lessons.last(where: { $0.ruleCode == code })?.id != lesson.id || !seen.insert(code).inserted { return nil }
            return DataBar(id: lesson.id, label: lesson.titleEn.localizedDisplay.components(separatedBy: ":")[0], value: Double(count.times), spoken: String(localized: "\(count.times) times"))
        }
        .sorted { $0.value > $1.value }
    }
}

/// A shelf of lessons in miniature, for the door on the course.
struct CourseShelfPlate: View {
    @Environment(\.appearance) private var appearance
    private static let rows: [[CGFloat]] = [[6, 6, 4, 8, 6, 5], [8, 7, 7, 5, 6], [4, 5, 6, 4, 5, 7], [6, 5, 8, 4, 4, 5, 4]]
    private static let colors = [0, 1, 2, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Self.rows.indices, id: \.self) { row in
                HStack(spacing: 1.5) {
                    ForEach(Self.rows[row].indices, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 1.5).fill(DataPalette.categorical(Self.colors[row]).opacity(row < 2 || index < 2 ? 1 : 0.35))
                            .frame(width: Self.rows[row][index] * 1.75, height: 8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif
