#if os(iOS)
import SwiftUI

// Tajweed Practice: the resource that only asks (Docs/Product/Foundations Course Practice Design.md).
// Foundations explains a rule, the Course teaches the rules in order, and this tests them, in Arabic
// Practice's shape: the Tajweed Test to start, then its skills one at a time over all ten chapters, then
// the tongue twisters. Until 2026-12-24 the test and the twisters were the course's TEST YOURSELF
// (Abu: "should we have a separate ... tajweed practice/test?"). Each chapter keeps its own test at the
// foot of its lessons.

struct TajweedPracticeView: View {
    @ObservedObject private var progress = TajweedTestProgress.shared
    /// The reader's rule switches decide whether Find It in the Ayah can be asked (its answers are graded
    /// against the reader's colours).
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// Parsed off the main thread, as the course's index does.
    @State private var course: TajweedLessonsStore.Course? = TajweedLessonsStore.shared.courseIfLoaded
    /// The skills the course can ask with the reader's rules as they are. Kept, not worked out in the
    /// body: it reads all 58 lessons.
    @State private var skills: [TajweedTestSkill] = []

    #if DEBUG
    /// `-tajweedPracticeDrill <skill>`: that drill pushed as the page appears, for screenshots.
    @State private var debugDrillOpen = false
    private static var debugDrill: TajweedTestSkill? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-tajweedPracticeDrill"), arguments.indices.contains(index + 1) else { return nil }
        return TajweedTestSkill(rawValue: arguments[index + 1])
    }
    #endif

    private var tiers: [TajweedTestTier] { course.map(TajweedTestLadder.tiers(in:)) ?? [] }

    var body: some View {
        let tiers = self.tiers
        List {
            Group {
                ResourceHeroSection(hero(tiers).folding(.message).withoutWatermark())

                Section {
                    NavigationLink(destination: LazyDestination { TajweedTestView() }) {
                        ArabicTopicLinkLabel(specimen: "تَرۡتِيل", title: String(localized: "Tajweed Test"),
                                             caption: testCaption(tiers), wideSpecimen: true, nextStep: nextStep(tiers))
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "START HERE"), icon: "flag", accentTitle: true)
                }

                if skills.isEmpty {
                    if TajweedLessonsStore.isBundled {
                        Section { LoadingStateView(message: nil, symbol: "checklist", size: .row) }
                    }
                } else {
                    Section {
                        ForEach(skills) { skill in
                            NavigationLink(destination: LazyDestination { TajweedTestSessionView(mode: .drill(skill), tiers: tiers) }) {
                                ArabicTopicLinkLabel(specimen: skill.specimen, title: skill.title, caption: skill.caption,
                                                     wideSpecimen: true, nextStep: best(skill))
                            }
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "DRILLS"), count: skills.count, icon: "checklist")
                    } footer: {
                        Text("Ten questions of one kind, from every chapter of the course.")
                    }
                }

                Section {
                    ForEach(ArabicTopicCatalog.tongueTwisterTopics) { topic in
                        NavigationLink(destination: LazyDestination { ArabicTopicDestination(id: topic.id) }) {
                            ArabicTopicLinkLabel(specimen: topic.specimen, title: topic.title, caption: topic.caption,
                                                 face: topic.face, wideSpecimen: true)
                        }
                    }
                } header: {
                    let count = ArabicTopicCatalog.tongueTwisterTopics.count
                    ResourceSectionHeader(String(localized: "SAY IT FAST"), count: count > 1 ? count : nil, icon: "hare")
                }

                alsoInTheAppSection
            }
            .themedListRowBackground()
        }
        .pageFindBar(String(localized: "Search tests and drills"),
                     share: PageShare(link: .resource("tajweedPractice"), title: String(localized: "Tajweed Practice"))) { query in
            PracticeResults(query: query, parts: parts(tiers))
        }
        .islamPageBar()
        .navigationTitle("Tajweed Practice")
        .openScreen(.tajweedPractice)
        .task {
            if course == nil, TajweedLessonsStore.isBundled {
                course = await Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value
            }
            readSkills()
        }
        // A rule turned on or off in the settings and back here.
        .onAppear { if course != nil { readSkills() } }
        #if DEBUG
        .debugPushDestination(isPresented: $debugDrillOpen) {
            if let skill = Self.debugDrill { TajweedTestSessionView(mode: .drill(skill), tiers: self.tiers) }
        }
        .onChange(of: skills.isEmpty) { empty in
            guard !empty, Self.debugDrill != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugDrillOpen = true }
        }
        #endif
    }

    /// What the search finds: the test, its chapters, the drills the reader's rules allow, the tongue twisters.
    private func parts(_ tiers: [TajweedTestTier]) -> [PracticePart] {
        [PracticePart(id: "test", specimen: "تَرۡتِيل", title: String(localized: "Tajweed Test"),
                      caption: String(localized: "A scored test for every chapter, built from its lessons")) { TajweedTestView() }]
            + skills.map { skill in
                PracticePart(id: skill.rawValue, specimen: skill.specimen, title: skill.title, caption: skill.caption) {
                    TajweedTestSessionView(mode: .drill(skill), tiers: tiers)
                }
            }
            + ArabicTopicCatalog.tongueTwisterTopics.map { PracticePart($0) }
            + tiers.map { tier in
                PracticePart(id: "tier" + tier.id, specimen: tier.lessons.first?.titleAr ?? "تَجۡوِيد", title: tier.title, caption: String(localized: "Tajweed Test"),
                             keywords: tier.lessons.map(\.titleEn)) { TajweedTestTierView(tier: tier, tiers: tiers) }
            }
    }

    private func readSkills() {
        var factory = TajweedTestFactory(tiers: tiers, quran: QuranData.shared)
        factory.visibleCategories = Set(TajweedLegendCategory.allCases.filter(Settings.shared.isTajweedCategoryVisible))
        let now = factory.drillSkills
        if skills != now { skills = now }
    }

    // MARK: The words on the rows

    private func testCaption(_ tiers: [TajweedTestTier]) -> String {
        let passed = progress.passedCount(in: tiers)
        return passed > 0 ? String(localized: "\(passed) of \(tiers.count) chapters passed")
            : String(localized: "A scored test for every chapter, built from its lessons")
    }

    /// The chapter the test opens on, in the words of its own button. Nothing once every chapter is passed.
    private func nextStep(_ tiers: [TajweedTestTier]) -> String? {
        guard let next = progress.nextTier(in: tiers) else { return nil }
        return progress.passedCount(in: tiers) == 0 && progress.placement == nil
            ? String(localized: "Start: \(next.title)") : String(localized: "Continue: \(next.title)")
    }

    private func best(_ skill: TajweedTestSkill) -> String? {
        progress.drillBest(skill).map { String(localized: "Best so far: \($0)%") }
    }

    // MARK: The card

    private func hero(_ tiers: [TajweedTestTier]) -> ResourceHero<ReadingLadderArt> {
        ResourceHero(
            eyebrow: String(localized: "TAJWEED PRACTICE"),
            systemImage: "checkmark.seal.fill",
            headline: String(localized: "Those to whom We have given the Book recite it with its true recital."),
            source: String(localized: "Quran 2:121"),
            message: String(localized: "Test what you know of tajweed. The Tajweed Test climbs the course a chapter at a time. The drills train one skill over every chapter at once, and the tongue twisters race through the letters people mix up."),
            stats: tiers.isEmpty ? [] : [
                ResourceHeroStat("\(tiers.count)".localizedDigits, String(localized: "chapter tests")),
                ResourceHeroStat("\(TajweedTestSkill.allCases.count)".localizedDigits, String(localized: "drills")),
            ]
        ) {
            ReadingLadderArt(steps: ladder(tiers))
        }
    }

    /// The ladder's steps by stage: the ones passed, the next one, the rest. Before the course is parsed,
    /// ten unlit bars, so the card keeps its height.
    private func ladder(_ tiers: [TajweedTestTier]) -> [[ReadingLadderArt.Step]] {
        guard let course, !tiers.isEmpty else { return [Array(repeating: .ahead, count: 10)] }
        let next = progress.nextTier(in: tiers)
        return TajweedTestLadder.stages(in: course).map { stage in
            stage.tiers.map { tier in
                if progress.record(for: tier).passed { return .passed }
                return tier == next ? .next : .ahead
            }
        }
    }

    // MARK: Also in the app

    private var alsoInTheAppSection: some View {
        Section {
            OpenScreenLink(screen: .tajweedCourse) {
                TajweedCourseView()
            } label: {
                TajweedLinkLabel(systemImage: "graduationcap.fill", title: String(localized: "Tajweed Course"),
                                 caption: String(localized: "The same rules taught in order, lesson by lesson, with ayahs to play and a quiz in each"))
            }

            OpenScreenLink(screen: .tajweedFoundations) {
                TajweedFoundationsView()
            } label: {
                TajweedLinkLabel(systemImage: "waveform", title: String(localized: "Tajweed Foundations"),
                                 caption: String(localized: "Every rule on a page of its own, to look up"))
            }
        } header: {
            AlsoInTheAppHeader(count: 2)
        }
    }
}

private extension TajweedTestSkill {
    /// The word on a drill's plate: one the skill is about.
    var specimen: String {
        switch self {
        case .recall: return "تَجۡوِيد"
        case .name: return "مَدّ"
        case .spot: return "ءَايَة"
        case .letters: return "ق ط ب"
        case .count: return "جَآءَ"
        case .fix: return "صِرَٰط"
        case .term: return "إِدۡغَام"
        }
    }
}
#endif
