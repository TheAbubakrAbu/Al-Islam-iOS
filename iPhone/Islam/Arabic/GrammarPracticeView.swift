#if os(iOS)
import SwiftUI

// Grammar Practice: the resource that only asks (Docs/Product/Foundations Course Practice Design.md).
// Grammar Foundations explains an idea, the Grammar Course teaches the ideas in order, and this tests
// them, in the shape of Arabic Practice and Tajweed Practice: the Grammar Test to start, then its skills
// one at a time over all eight chapters.

struct GrammarPracticeView: View {
    @ObservedObject private var progress = GrammarTestProgress.shared

    #if DEBUG
    /// `-grammarPracticeDrill <skill>`: that drill pushed as the page appears, for screenshots.
    @State private var debugDrillOpen = false
    private static let debugDrill = GrammarTestDebug.argument("-grammarPracticeDrill").flatMap(GrammarTestSkill.init(rawValue:))
    #endif

    var body: some View {
        List {
            Group {
                ResourceHeroSection(hero.folding(.message).withoutWatermark())

                Section {
                    NavigationLink(destination: LazyDestination { GrammarTestView() }) {
                        ArabicTopicLinkLabel(specimen: "نَحۡو", title: String(localized: "Grammar Test"),
                                             caption: testCaption, wideSpecimen: true, nextStep: nextStep)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "START HERE"), icon: "flag", accentTitle: true)
                }

                Section {
                    drillRows(GrammarTestSkill.lessonDrills)
                } header: {
                    ResourceSectionHeader(String(localized: "DRILLS"), count: GrammarTestSkill.lessonDrills.count, icon: "checklist")
                } footer: {
                    Text("Ten questions of one kind, from every chapter of the course.")
                }

                // One word of an ayah, and what it is (Abu, 2026-12-25): a section of their own, so the
                // first list stays the five it was.
                Section {
                    drillRows(GrammarTestSkill.wordDrills)
                } header: {
                    ResourceSectionHeader(String(localized: "ONE WORD AT A TIME"), count: GrammarTestSkill.wordDrills.count, icon: "text.magnifyingglass")
                } footer: {
                    Text("Ten questions about one word of an ayah: what kind it is, its gender, its number, its case, and what gave it its ending.")
                }

                if GrammarEndingDrill.isBundled {
                    Section {
                        drillRows(GrammarTestSkill.endingDrills)
                    } header: {
                        ResourceSectionHeader(String(localized: "GUESS THE ENDING"), count: GrammarTestSkill.endingDrills.count, icon: HeaderSymbol.marks)
                    } footer: {
                        Text("Ten āyahs from the whole Quran, each with one ending hidden. Put it back, then see why it is there.")
                    }
                }

                alsoInTheAppSection
            }
            .themedListRowBackground()
        }
        .pageFindBar(String(localized: "Search tests and drills")) { query in
            PracticeResults(query: query, parts: Self.parts)
        }
        .islamPageBar(resource: "grammarPractice")
        .navigationTitle("Grammar Practice")
        .openScreen(.grammarPractice)
        #if DEBUG
        .debugPushDestination(isPresented: $debugDrillOpen) {
            if let skill = Self.debugDrill { GrammarTestSessionView(mode: .drill(skill)) }
        }
        .onAppear {
            guard Self.debugDrill != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugDrillOpen = true }
        }
        #endif
    }

    /// What the search finds: the test, its chapters, and every drill.
    private static var parts: [PracticePart] {
        [PracticePart(id: "test", specimen: "نَحۡو", title: String(localized: "Grammar Test"),
                      caption: String(localized: "A scored test for every chapter, built from its lessons")) { GrammarTestView() }]
            + drills.map { skill in
                PracticePart(id: skill.rawValue, specimen: skill.specimen, title: skill.title, caption: skill.caption) {
                    GrammarTestSessionView(mode: .drill(skill))
                }
            }
            + GrammarTestTier.all.map { tier in
                PracticePart(id: "tier" + tier.id, specimen: tier.specimen, title: tier.title, caption: String(localized: "Grammar Test"),
                             keywords: tier.topics.map(\.title)) { GrammarTestTierView(tier: tier) }
            }
    }

    /// Every drill this build has the data for.
    private static let drills = GrammarTestSkill.allCases.filter { !$0.isEndingDrill || GrammarEndingDrill.isBundled }

    private func drillRows(_ skills: [GrammarTestSkill]) -> some View {
        ForEach(skills) { skill in
            NavigationLink(destination: LazyDestination { GrammarTestSessionView(mode: .drill(skill)) }) {
                ArabicTopicLinkLabel(specimen: skill.specimen, title: skill.title, caption: skill.caption, wideSpecimen: true,
                                     nextStep: progress.drillBest(skill).map { String(localized: "Best so far: \($0)%") })
            }
        }
    }

    // MARK: The words on the rows

    private var testCaption: String {
        let passed = progress.passedCount
        return passed > 0 ? String(localized: "\(passed) of \(GrammarTestTier.all.count) chapters passed")
            : String(localized: "A scored test for every chapter, built from its lessons")
    }

    /// The chapter the test opens on, in the words of its own button. Nothing once every chapter is passed.
    private var nextStep: String? {
        guard let next = progress.nextTier else { return nil }
        return progress.passedCount == 0 && progress.placement == nil
            ? String(localized: "Start: \(next.title)") : String(localized: "Continue: \(next.title)")
    }

    // MARK: The card

    private var hero: ResourceHero<ReadingLadderArt> {
        let next = progress.nextTier
        return ResourceHero(
            eyebrow: String(localized: "GRAMMAR PRACTICE"),
            systemImage: "checkmark.seal.fill",
            headline: String(localized: "A Book whose verses have been detailed, an Arabic Quran for a people who know."),
            source: String(localized: "Quran 41:3"),
            message: String(localized: "Test what you know of the Quran\u{2019}s grammar. The Grammar Test climbs the course a chapter at a time. The drills train one skill over every chapter at once: the job a word does, the word that does a job, what a word says, and what a term means."),
            stats: [
                ResourceHeroStat("\(GrammarTestTier.all.count)".localizedDigits, String(localized: "chapter tests")),
                ResourceHeroStat("\(Self.drills.count)".localizedDigits, String(localized: "drills")),
            ]
        ) {
            ReadingLadderArt(steps: [GrammarTestTier.all.map { tier in
                progress.record(for: tier).passed ? .passed : tier == next ? .next : .ahead
            }])
        }
    }

    // MARK: Also in the app

    private var alsoInTheAppSection: some View {
        Section {
            OpenScreenLink(screen: .grammarCourse) {
                ArabicGrammarView()
            } label: {
                TajweedLinkLabel(systemImage: "graduationcap.fill", title: String(localized: "Grammar Course"),
                                 caption: String(localized: "The same ideas taught in order, lesson by lesson, with a check after each step"))
            }

            OpenScreenLink(screen: .grammarFoundations) {
                GrammarFoundationsView()
            } label: {
                TajweedLinkLabel(systemImage: "lightbulb.fill", title: String(localized: "Grammar Foundations"),
                                 caption: String(localized: "Each idea on a page of its own, with one picture and a few ayahs"))
            }
        } header: {
            AlsoInTheAppHeader(count: 2)
        }
    }
}
#endif
