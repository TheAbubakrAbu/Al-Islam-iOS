#if os(iOS)
import SwiftUI

/// Arabic Practice in pictures (Abu, 2026-12-16): the Reading Test's 21 tiers as a trail up a mountain,
/// the 28 letters filled by how the Letter Quiz went, and the pairs mixed up most. Everything on it is the
/// reader's own practice, kept on the phone.
struct PracticePicturesView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = ReadingTestProgress.shared
    @State private var tally: [String: LetterTally.Letter] = [:]
    @State private var opened: String?
    @State private var showQuiz = false

    var body: some View {
        let pairs = LetterMixUps.pairs(tally)
        List {
            Group {
                SceneSection(scene: "summit")
                Section {
                    DataChartBlock(title: String(localized: "From one letter to a page with no tashkeel"),
                                   note: String(localized: "Touch a stone to read its tier, tap it to open it.")) {
                        StudyClimb(stages: Self.stages(progress), accent: appearance.accent) { opened = $0 }
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "THE CLIMB"), icon: NewerSymbol.named("mountain.2"))
                }

                Section {
                    DataChartBlock(title: String(localized: "The 28, by how you name them"),
                                   note: tally.isEmpty
                                       ? String(localized: "Each letter fills as you answer it in the Letter Quiz.")
                                       : String(localized: "A full tile is a letter you name right every time in the Letter Quiz.")) {
                        LetterTallyMap(tally: tally, accent: appearance.accent)
                    }

                    if !pairs.isEmpty {
                        DataChartBlock(title: String(localized: "The pairs you mix up"), note: nil) {
                            LetterMixUps(tally: tally, accent: appearance.accent)
                        }
                    }

                    Button {
                        Settings.shared.hapticFeedback()
                        showQuiz = true
                    } label: {
                        Label("Take a Letter Quiz", systemImage: "play.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(appearance.accent)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "YOUR LETTERS"), icon: HeaderSymbol.arabicLetters)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicPractice")
        .navigationTitle(String(localized: "Your Practice"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(isPresented: $showQuiz) { LetterQuizView() }
        .pushDestination(isPresented: Binding(get: { opened != nil }, set: { if !$0 { opened = nil } })) {
            if let opened, let tier = ReadingTier.tier(id: opened) { ReadingTierView(tier: tier) }
        }
        .onAppear {
            #if DEBUG
            LetterTally.seedIfAsked()
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-readingTestSeed"), arguments.indices.contains(index + 1), let count = Int(arguments[index + 1]) {
                progress.debugSeed(passed: count)
            }
            #endif
            tally = LetterTally.letters()
        }
    }

    static func stages(_ progress: ReadingTestProgress) -> [StudyClimbStage] {
        let next = progress.nextTier
        return ReadingStage.allCases.map { stage in
            StudyClimbStage(id: stage.rawValue, title: stage.title, systemImage: stage.systemImage,
                            tiers: ReadingTier.tiers(in: stage).map { tier in
                                .init(id: tier.id, title: tier.title, record: progress.record(for: tier), isNext: tier == next)
                            })
        }
    }
}
#endif
