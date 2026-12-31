#if os(iOS)
import SwiftUI
import Combine

// The study kit: what the Reading Test (Arabic Alphabet) and the Tajweed Test (Tajweed Course) share,
// so the two ladders look like one feature and like the course's own cards (Abu, 2026-10-25: "rework
// arabic test mode and make it better and more comprehensive and match the rest of the app. Add
// Tajweed test mode too for tajweed course").
//
// Here: the ladder's progress store (best score and attempts per tier, mastery, the placement Find My
// Level gave, the missed items kept for review, the Speed Round best), and the views a session is
// built from: the choice button, the hint chip, the full-width result button, the score card, the stage
// header, the tier row, the match-pairs board and the tap-a-word line. Nothing in here knows what a
// question is about: each test keeps its own model and its own session view.

// MARK: - Progress

/// One tier's record: how the scored test went, and the best practice round per skill.
struct StudyRecord: Codable, Equatable {
    /// Best scored test, as right answers out of a hundred.
    var best = 0
    var attempts = 0
    /// A pass with no hint used and nothing missed.
    var mastered = false
    var lastPlayed: Date? = nil
    /// Practice rounds, which never count against the tier: the best round per skill, out of a hundred.
    var skillBest: [String: Int] = [:]

    var passed: Bool { best >= StudyLadderProgress.passMark }

    init(best: Int = 0, attempts: Int = 0, mastered: Bool = false, lastPlayed: Date? = nil, skillBest: [String: Int] = [:]) {
        self.best = best
        self.attempts = attempts
        self.mastered = mastered
        self.lastPlayed = lastPlayed
        self.skillBest = skillBest
    }

    private enum CodingKeys: String, CodingKey { case best, attempts, mastered, lastPlayed, skillBest }

    /// `skillBest` arrived on 2026-10-25; the records already on disk (and in iCloud backups) have no
    /// such field, so it is read as empty rather than failing the whole ladder.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        best = try container.decodeIfPresent(Int.self, forKey: .best) ?? 0
        attempts = try container.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        mastered = try container.decodeIfPresent(Bool.self, forKey: .mastered) ?? false
        lastPlayed = try container.decodeIfPresent(Date.self, forKey: .lastPlayed)
        skillBest = try container.decodeIfPresent([String: Int].self, forKey: .skillBest) ?? [:]
    }
}

/// Something missed in a scored test, kept so it can be practised again. `id` is whatever the test
/// needs to rebuild the question (a word, a lesson and a source).
struct StudyMissedItem: Codable, Equatable, Identifiable {
    let id: String
    let tier: String
    var count: Int
    var last: Date
}

/// A ladder's progress. Small, in UserDefaults, like `TajweedLessonProgress`. One subclass per test
/// (`ReadingTestProgress`, `TajweedTestProgress`) names its keys and types its tiers.
class StudyLadderProgress: ObservableObject {
    /// Eight in ten passes a tier.
    static let passMark = 80
    /// How many missed items are kept: the review round draws from the newest.
    static let missedCap = 60

    let key: String
    let placementKey: String
    let missedKey: String
    let speedKey: String

    @Published private(set) var records: [String: StudyRecord]
    /// The tier Find My Level last sent the learner to, if they have taken it.
    @Published private(set) var placement: String?
    /// What scored tests missed, newest first.
    @Published private(set) var missed: [StudyMissedItem]
    /// The most right answers in one Speed Round.
    @Published private(set) var speedBest: Int

    /// True once this object has something on disk, so the wipe check below never clears a ladder
    /// that was only ever in memory (the DEBUG seed).
    private var hasSaved = false
    private var defaultsObserver: NSObjectProtocol?
    private var storageObserver: StoredContentObserver?

    init(key: String, placementKey: String, missedKey: String, speedKey: String) {
        self.key = key
        self.placementKey = placementKey
        self.missedKey = missedKey
        self.speedKey = speedKey
        let defaults = UserDefaults.standard
        let storedRecords = defaults.data(forKey: key).flatMap {
            UserDataRescue.decode([String: StudyRecord].self, from: $0, key: key, defaults: defaults)
        }
        let storedPlacement = defaults.string(forKey: placementKey)
        let storedMissed = defaults.data(forKey: missedKey).flatMap {
            UserDataRescue.decodeList(StudyMissedItem.self, from: $0, key: missedKey, defaults: defaults)
        }
        records = storedRecords ?? [:]
        placement = storedPlacement
        missed = storedMissed ?? []
        speedBest = defaults.integer(forKey: speedKey)
        hasSaved = storedRecords != nil || storedPlacement != nil || storedMissed != nil
            || defaults.object(forKey: speedKey) != nil

        // "Erase Everything" removes the whole defaults domain while this object still holds the
        // ladder. Settings.swift compiles into targets this file is not in, so it cannot call in
        // here: notice the keys going instead.
        // `queue: nil` (deliver on the posting thread), NOT `queue: .main`. A main-queue observer
        // of an app-wide notification makes every background post BLOCK on the main thread:
        // NotificationCenter delivers through an NSOperation and waits for it. `UserDefaults.set`
        // posts this notification, and the stores write defaults on their own io queues, so a
        // main-queue observer here put a main-thread hop inside every one of those writes - one
        // half of a deadlock that froze and then killed the app on Mac (2026-10-05, see
        // [[viewedlog-ioqueue-deadlock]]). The work below is a few defaults reads and a decision; it
        // needs no main thread, and the published properties are set on main explicitly.
        // The Speed Round's key too: without it a ladder whose only record was a Speed Round looked
        // erased on the very write that saved it, and its best went back to 0 in memory.
        let keys = [key, placementKey, missedKey, speedKey]
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            guard let self, self.hasSaved,
                  keys.allSatisfy({ UserDefaults.standard.object(forKey: $0) == nil }) else { return }
            // Observed by views, so they change on main - asynchronously, because the poster may BE
            // the main thread (an erase runs there) and a sync hop would deadlock on itself.
            DispatchQueue.main.async {
                // Looked at again here. "Reset Settings, Keep My Content" removes the whole domain
                // and puts the content back in the same breath: by the time this block ran the
                // keys were there again, and it emptied the ladder in memory all the same, so the
                // next answer saved an empty ladder over the progress the reset had kept (2026-12-25).
                guard keys.allSatisfy({ UserDefaults.standard.object(forKey: $0) == nil }) else { return }
                self.hasSaved = false
                if !self.records.isEmpty { self.records = [:] }
                if self.placement != nil { self.placement = nil }
                if !self.missed.isEmpty { self.missed = [] }
                if self.speedBest != 0 { self.speedBest = 0 }
            }
        }
        // The observer above only notices the keys GOING (an erase). A restore writes them, which
        // it cannot tell from this object's own save, so that case is announced instead.
        storageObserver = StoredContentObserver(reload: { [weak self] in self?.reloadFromStorage() })
    }

    /// The ladder on disk changed underneath this object (a restore): take it.
    private func reloadFromStorage() {
        let defaults = UserDefaults.standard
        let stored = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([String: StudyRecord].self, from: $0) }
        let storedPlacement = defaults.string(forKey: placementKey)
        let storedMissed = defaults.data(forKey: missedKey).flatMap { try? JSONDecoder().decode([StudyMissedItem].self, from: $0) } ?? []
        let storedSpeed = defaults.integer(forKey: speedKey)
        hasSaved = stored != nil || storedPlacement != nil || !storedMissed.isEmpty || storedSpeed != 0
        if records != stored ?? [:] { records = stored ?? [:] }
        if placement != storedPlacement { placement = storedPlacement }
        if missed != storedMissed { missed = storedMissed }
        if speedBest != storedSpeed { speedBest = storedSpeed }
    }

    // MARK: Reading

    func record(id: String) -> StudyRecord { records[id] ?? StudyRecord() }

    func passedCount(in ids: [String]) -> Int { ids.filter { record(id: $0).passed }.count }

    func masteredCount(in ids: [String]) -> Int { ids.filter { record(id: $0).mastered }.count }

    /// Where to go next: the first tier not yet passed, from the placement tier on when there is one.
    func nextID(in ids: [String]) -> String? {
        let start = placement.flatMap { id in ids.firstIndex(of: id) } ?? 0
        guard ids.indices.contains(start) else { return ids.first { !record(id: $0).passed } }
        return ids[start...].first { !record(id: $0).passed } ?? ids.first { !record(id: $0).passed }
    }

    /// The missed items of these tiers, newest first.
    func missed(in ids: [String]) -> [StudyMissedItem] {
        let wanted = Set(ids)
        return missed.filter { wanted.contains($0.tier) }
    }

    // MARK: Writing

    /// Files a finished scored test. `hints` and `missedIDs` decide mastery; the best score only ever
    /// rises; what was missed joins the review bank, and what was answered right leaves it.
    func finish(id: String, right: Int, of total: Int, hints: Int, missedIDs: [String], rightIDs: [String] = []) {
        guard total > 0 else { return }
        var record = record(id: id)
        let score = Int((Double(right) / Double(total) * 100).rounded())
        record.best = max(record.best, score)
        record.attempts += 1
        record.lastPlayed = Date()
        if right == total, hints == 0 { record.mastered = true }
        records[id] = record
        noteMissed(missedIDs, tier: id)
        if !rightIDs.isEmpty { forgetMissed(rightIDs, tier: id) }
        save()
    }

    /// Files a practice round: the skill's best only ever rises. Not scored against the tier.
    func recordPractice(id: String, skill: String, right: Int, of total: Int) {
        guard total > 0 else { return }
        var record = record(id: id)
        let score = Int((Double(right) / Double(total) * 100).rounded())
        if score > record.skillBest[skill] ?? -1 {
            record.skillBest[skill] = score
            records[id] = record
            save()
        }
    }

    /// Files a Speed Round: the best only ever rises.
    func recordSpeed(right: Int) {
        guard right > speedBest else { return }
        speedBest = right
        hasSaved = true
        UserDefaults.standard.set(right, forKey: speedKey)
    }

    /// A review round over the missed bank: what was answered right leaves the bank, what was missed
    /// again moves to the front.
    func finishReview(missedIDs: [(id: String, tier: String)], rightIDs: [(id: String, tier: String)]) {
        for (id, tier) in missedIDs { noteMissed([id], tier: tier) }
        for (id, tier) in rightIDs { forgetMissed([id], tier: tier) }
        save()
    }

    private func noteMissed(_ ids: [String], tier: String) {
        guard !ids.isEmpty else { return }
        let now = Date()
        var bank = missed
        for id in ids {
            if let index = bank.firstIndex(where: { $0.id == id && $0.tier == tier }) {
                var entry = bank.remove(at: index)
                entry.count += 1
                entry.last = now
                bank.insert(entry, at: 0)
            } else {
                bank.insert(StudyMissedItem(id: id, tier: tier, count: 1, last: now), at: 0)
            }
        }
        if bank.count > Self.missedCap { bank.removeLast(bank.count - Self.missedCap) }
        missed = bank
    }

    private func forgetMissed(_ ids: [String], tier: String) {
        let gone = Set(ids)
        let kept = missed.filter { !($0.tier == tier && gone.contains($0.id)) }
        if kept.count != missed.count { missed = kept }
    }

    /// Forgets the missed items `unreachable` names: ones the test can never ask again (a pack or bank
    /// update renamed or dropped what they point at), which no right answer could ever clear. Writes
    /// only when something goes.
    func forgetMissed(where unreachable: (StudyMissedItem) -> Bool) {
        let kept = missed.filter { !unreachable($0) }
        guard kept.count != missed.count else { return }
        missed = kept
        save()
    }

    func setPlacement(id: String) {
        placement = id
        hasSaved = true
        UserDefaults.standard.set(id, forKey: placementKey)
    }

    func reset() {
        hasSaved = false
        records = [:]
        placement = nil
        missed = []
        speedBest = 0
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: key)
        defaults.removeObject(forKey: placementKey)
        defaults.removeObject(forKey: missedKey)
        defaults.removeObject(forKey: speedKey)
    }

    private func save() {
        hasSaved = true
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(records) { defaults.set(data, forKey: key) }
        if missed.isEmpty {
            defaults.removeObject(forKey: missedKey)
        } else if let data = try? JSONEncoder().encode(missed) {
            defaults.set(data, forKey: missedKey)
        }
    }

    #if DEBUG
    /// Marks the first `count` of `ids` passed (every third mastered), for a screenshot of a ladder
    /// in use. Nothing is written to disk.
    func debugSeed(passed count: Int, in ids: [String]) {
        for (index, id) in ids.enumerated() where index < count {
            records[id] = StudyRecord(best: index % 3 == 0 ? 100 : 90, attempts: 2, mastered: index % 3 == 0, lastPlayed: Date())
        }
    }
    #endif
}

// MARK: - Sessions

/// How a scored round ends. Shared by both sessions' result cards.
enum StudyOutcome {
    case mastered, passed, failed

    var title: String {
        switch self {
        case .mastered: return String(localized: "Mastered")
        case .passed: return String(localized: "Passed")
        case .failed: return String(localized: "Not passed yet")
        }
    }

    var systemImage: String {
        switch self {
        case .mastered: return "checkmark.seal.fill"
        case .passed: return "checkmark.circle.fill"
        case .failed: return "arrow.clockwise.circle"
        }
    }
}

/// How a choice draws once the question is answered.
enum StudyChoiceState {
    /// Not answered yet.
    case idle
    /// The right answer, shown whether or not it was picked.
    case right
    /// The wrong one that was picked.
    case wrong
    /// A wrong one that was not picked: faded.
    case faded

    init(answered: Bool, isAnswer: Bool, picked: Bool) {
        if !answered { self = .idle } else if isAnswer { self = .right } else if picked { self = .wrong } else { self = .faded }
    }
}

/// Speed Round: how long one lasts.
enum StudySpeed {
    static let seconds = 60
}

// MARK: - Shared text

/// Arabic in the Islam tab's face. Text printed without marks (`plain`) keeps that face only when it
/// dots a final yaa (`arabicFaceDrawsEveryDot`: the phone's Uthmani, IndoPak, Kufi), and otherwise
/// falls back to the system face: the mushaf face draws a final yaa without its dots, Hijazi drops
/// every dot, and a bare, dotless yaa spells something else. Abu, 2026-12-09: "Let's not use basic
/// font if using uthmani/indopak/others".
struct StudyArabicText: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let base: CGFloat
    let style: Font.TextStyle
    var plain = false

    var body: some View {
        let custom = appearance.useFontArabic && (!plain || arabicFaceDrawsEveryDot(appearance.islamArabicFontName))
        Text(text)
            .font(custom ? appearance.islamArabicFont(base: base, relativeTo: style) : .system(size: base * 0.9))
            .arabicFontDesign(custom: custom && appearance.islamUsesCustomArabicFace)
    }
}

/// An icon and a title side by side. Not a `Label`: inside a List row a Label's icon is given a column
/// of its own (so that titles line up down the list), which opens a wide gap in a button or a capsule.
struct StudyIconText: View {
    let title: String
    let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)

            Text(title)
        }
    }
}

// MARK: - Buttons

/// One answer of a multiple-choice question: a rounded tile that takes the answer's colour once the
/// question is settled. The label is whatever the test draws (Arabic in its face, a reading, a word).
struct StudyChoiceButton<Label: View>: View {
    let state: StudyChoiceState
    /// A long answer (an ayah, a sentence) draws in one column with a lower tile.
    var long = false
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        let stroke: Color = state == .right ? .green : state == .wrong ? .red : .clear

        Button {
            guard state == .idle else { return }
            Settings.shared.hapticFeedback()
            // The pick settles in one transaction: the tiles, and the verdict rows the test shows under
            // them, ease in instead of popping (Abu, 2026-11-30: "no animations at all when selecting an
            // answer very ugly").
            withAnimation(StudyMotion.settle) { action() }
        } label: {
            label()
                .multilineTextAlignment(.center)
                .lineLimit(long ? 4 : 1)
                .minimumScaleFactor(0.45)
                // As tall as its row: an answer that shrinks to fit is shorter than the one beside it.
                .frame(maxWidth: .infinity, minHeight: long ? 52 : 64, maxHeight: .infinity)
                .padding(.horizontal, 8)
                .padding(.vertical, long ? 8 : 0)
                .background(
                    // Settled, the tile takes the verdict's colour, not the accent: a green accent made a
                    // wrong pick look as right as the answer (Abu, 2026-12-09: "some color to show
                    // difference between right wrong"). Until then it is gray: the Islam tab is red, and an
                    // answer nobody has tapped must not look wrong.
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(state == .right ? Color.green.opacity(0.18) : state == .wrong ? Color.red.opacity(0.16) : StudyMotion.idleFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(stroke, lineWidth: 2)
                )
                .opacity(state == .faded ? 0.45 : 1)
                .studyAnswerFeedback(state)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        #if DEBUG
        .onAppear {
            guard StudyAutoPick.claim() else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                guard state == .idle else { return }
                withAnimation(StudyMotion.settle) { action() }
            }
        }
        #endif
    }
}

#if DEBUG
/// `-studyAutoPick <n>`: the nth answer tile to appear in this launch (counting from 0) answers itself
/// 1.2 s later, once, so a settled question can be screenshot headlessly (simulated taps do not reach
/// the iOS 27 simulator).
enum StudyAutoPick {
    nonisolated(unsafe) private static var remaining: Int? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-studyAutoPick"), arguments.indices.contains(index + 1) else { return nil }
        return Int(arguments[index + 1])
    }()

    /// True for the one tile that should answer itself.
    static func claim() -> Bool {
        guard let left = remaining else { return false }
        remaining = left - 1
        return left == 0
    }
}
#endif

// MARK: - Answer motion

/// The animations a settled answer makes, shared by every multiple-choice test.
enum StudyMotion {
    /// An answer's tile until the question is settled: gray, for green and red are the verdict's.
    static let idleFill = Color.primary.opacity(0.07)
    /// The transaction a pick runs in: the tiles' colours and the verdict rows that appear under them.
    /// Nil under Reduce Motion or Low Power Mode, where the rows simply appear; the tiles still cross-fade
    /// (`StudyAnswerFeedback`), since a colour change is not motion.
    static var settle: Animation? {
        AppPerformance.shouldReduceAnimations ? nil : .easeInOut(duration: 0.25)
    }
}

/// How an answer tile reacts once its question is settled: its fill, stroke and fade cross-fade in, the
/// right answer gives a small spring pop, the wrong pick a short shake, and a check or a cross badge
/// grows in at its top-trailing corner. The pop and the shake are decoration, so Reduce Motion and Low
/// Power Mode keep only the cross-fade and a plain fade for the badge.
///
/// A reset to `.idle` is the next question arriving in the same tiles (the choices are often keyed by
/// position), so it draws at once: the old colours must not fade out over the new words.
struct StudyAnswerFeedback: ViewModifier {
    let state: StudyChoiceState
    /// The corner badge; off for a tile too small to carry one (a single word, a match-board half).
    var badge = true
    /// Fade a reset to `.idle` too: the match board's wrong flash comes apart, it is not a new question.
    var fadesReset = false

    @State private var popped = false
    @State private var shakes: CGFloat = 0

    func body(content: Content) -> some View {
        let reduced = AppPerformance.shouldReduceAnimations
        return content
            .overlay(alignment: .topTrailing) {
                if badge, let symbol = badgeSymbol {
                    Image(systemName: symbol.name)
                        .font(.system(size: 15, weight: .bold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, symbol.color)
                        .padding(5)
                        .transition(reduced ? AnyTransition.opacity : AnyTransition.scale(scale: 0.4).combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .scaleEffect(popped ? 1.04 : 1)
            .modifier(StudyShakeEffect(travel: shakes))
            .animation(state == .idle && !fadesReset ? nil : .easeOut(duration: 0.2), value: state)
            .onChange(of: state) { settled in
                guard !AppPerformance.shouldReduceAnimations else { return }
                switch settled {
                case .right:
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { popped = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { popped = false }
                    }
                case .wrong:
                    withAnimation(.linear(duration: 0.4)) { shakes += 1 }
                case .idle, .faded:
                    break
                }
            }
    }

    private var badgeSymbol: (name: String, color: Color)? {
        switch state {
        case .right: return (name: "checkmark.circle.fill", color: Color.green)
        case .wrong: return (name: "xmark.circle.fill", color: Color.red)
        case .idle, .faded: return nil
        }
    }
}

/// A side-to-side shake that dies away: three swings per whole step of `travel`, so animating it up by one
/// shakes once and leaves the view where it was.
private struct StudyShakeEffect: GeometryEffect {
    var travel: CGFloat

    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let phase = travel - travel.rounded(.down)
        let offset = 8 * (1 - phase) * sin(phase * .pi * 6)
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}

extension View {
    /// The settle animations of one answer tile (`StudyAnswerFeedback`).
    func studyAnswerFeedback(_ state: StudyChoiceState, badge: Bool = true, fadesReset: Bool = false) -> some View {
        modifier(StudyAnswerFeedback(state: state, badge: badge, fadesReset: fadesReset))
    }
}

/// A full-width row button on a results or tier page: filled in the accent when prominent, washed
/// otherwise. Result buttons in a Section need the separator hidden or stray hairlines cut between them.
struct StudyResultButton: View {
    let title: String
    let systemImage: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            StudyIconText(title, systemImage: systemImage)
        }
        .buttonStyle(.cardButton(isMain: prominent))
        #if os(iOS)
        // Buttons part themselves; a line between two of them began at their words, half way across the card.
        .listRowSeparator(.hidden)
        #endif
    }
}

/// The "Next" / "See Results" button under an answered question: glass, in the accent.
struct StudyAdvanceButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Text(title)
                .font(.body.weight(.semibold))
        }
        .buttonStyle(.glassAction)
    }
}

/// A hint, as a capsule under the question.
struct StudyHintChip: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let systemImage: String
    /// Beside another hint: as tall as the taller of the two (its row is `fixedSize` vertically).
    var fillsRow = false
    let action: () -> Void

    var body: some View {
        let accent = appearance.accent
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { action() }
        } label: {
            StudyIconText(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundColor(accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxHeight: fillsRow ? .infinity : nil)
                .background(ChipShape(.caption).fill(accent.opacity(0.12)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Undo, Clear, Check: the small controls of a hands-on question, in one row.
struct StudyControlButton: View {
    let title: String
    let systemImage: String
    var enabled = true
    var filled = false
    let action: () -> Void

    var body: some View {
        Button {
            guard enabled else { return }
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.15)) { action() }
        } label: {
            StudyIconText(title, systemImage: systemImage)
        }
        .buttonStyle(.cardButton(isMain: filled))
        .opacity(enabled ? 1 : 0.4)
    }
}

/// A round speaker that says `text` in the device's Arabic voice; louder while it is speaking.
struct StudySpeakerButton: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var speech = ArabicSpeech.shared

    let text: String
    var size: CGFloat = 44

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            speech.speak(text)
        } label: {
            Image(systemName: speech.currentText == text ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundColor(appearance.accent)
                .frame(width: size, height: size)
                .background(Circle().fill(appearance.accent.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hear it")
    }
}

/// The two small buttons of a hero's footer: Start/Continue and Find My Level.
struct StudyHeroButton: View {
    let title: String
    let systemImage: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            StudyIconText(title, systemImage: systemImage)
        }
        .buttonStyle(.cardButton(isMain: filled))
    }
}

// MARK: - Headers and rows

/// A stage of a ladder, as the course heads its stages: the symbol and the title in heavy type, the
/// Arabic name in the accent beside them, and what the stage covers under them.
struct StudyStageHeader: View {
    @Environment(\.appearance) private var appearance

    let systemImage: String
    let title: String
    var arabic: String? = nil
    var blurb: String? = nil
    /// The symbol's colour where the stage wears one of its own (a tajweed lesson's rule colour);
    /// nil is the accent. `TajweedLessonHeader` is this header with its colour set.
    var tint: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(tint ?? appearance.accent)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundColor(.primary)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 8)

                if let arabic, !arabic.isEmpty {
                    StudyArabicText(text: arabic, base: 17, style: .body)
                        .foregroundColor(appearance.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }

            if let blurb, !blurb.isEmpty {
                Text(blurb)
                    .font(.caption)
                    .foregroundColor(Color(.secondaryLabel))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .textCase(nil)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }
}

/// A plain uppercase section title with an icon: the smaller sections of a test page (REVIEW, MORE,
/// THE TEST), in the List's own header grey.
struct StudySectionHeader: View {
    let title: String
    let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            Text(title)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// Where a tier stands on its stage's path. A ladder is drawn as the Start Here path is (Design Grammar,
/// "A path of steps"): one line runs down through the tiles, the accent's where the tier above it is
/// passed. Abu, 2026-12-20, of Start Here: "looks great now anywhere else we can incorporate that"; a
/// ladder is the app's other path, tiers taken in order with some passed and one next.
struct StudyPathPlace {
    let isFirst: Bool
    let isLast: Bool
    /// The tier above it is passed, so the line down to it is the accent's.
    let reached: Bool

    /// `item`'s place in `run`, the tiers one stage lists.
    static func of<T: Equatable>(_ item: T, in run: [T], passed: (T) -> Bool) -> StudyPathPlace {
        let index = run.firstIndex(of: item) ?? 0
        return StudyPathPlace(isFirst: index == 0, isLast: index == run.count - 1,
                              reached: index > 0 && passed(run[index - 1]))
    }

    /// The line runs on from row to row from iOS 26, where a row can give up its air above and below
    /// (`studyPathRow`). Before it a row keeps that air, the line would stop short at each row's edge,
    /// and so it is left out, as Start Here leaves it out.
    static var joinsRows: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }
}

extension View {
    /// A tier on a ladder's path: on iOS 26 no rule under it and no air above or below, so the line
    /// through the tiles runs on from one row to the next. Earlier systems keep the plain rows.
    @ViewBuilder
    func studyPathRow() -> some View {
        if #available(iOS 26.0, *) {
            listRowInsets(.vertical, 0)
                .listRowSeparator(.hidden)
        } else {
            self
        }
    }
}

/// One tier on a ladder: its number, a glyph or a symbol, its name in both languages, one line about
/// it, and where the learner stands.
struct StudyTierRow: View {
    @Environment(\.appearance) private var appearance

    let number: Int
    /// The Arabic glyph in the tile, or nil to draw `systemImage` instead.
    var specimen: String? = nil
    var specimenPlain = false
    var systemImage: String = "target"
    /// The tile's colour: the accent, or a rule's colour where the tier wears one.
    var tint: Color? = nil
    let title: String
    var arabic: String? = nil
    let summary: String
    let record: StudyRecord
    let isNext: Bool
    /// Its place on the stage's path, for the line through the tiles; nil draws no line. Give the row
    /// `studyPathRow()` too.
    var path: StudyPathPlace? = nil

    private static let tileSide: CGFloat = 46

    private var joinsPath: Bool { path != nil && StudyPathPlace.joinsRows }

    var body: some View {
        let accent = tint ?? appearance.accent
        HStack(alignment: .center, spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let specimen {
                        StudyArabicText(text: specimen, base: 22, style: .title2, plain: specimenPlain)
                            .lineLimit(1)
                            .minimumScaleFactor(0.35)
                            .padding(.horizontal, 3)
                    } else {
                        Image(systemName: systemImage)
                            .font(.system(size: 19, weight: .semibold))
                    }
                }
                .foregroundColor(accent)
                .frame(width: Self.tileSide, height: Self.tileSide)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(isNext ? 0.22 : 0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isNext ? accent : .clear, lineWidth: 1.5)
                )

                Text("\(number)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(Circle().fill(accent))
                    // Out past the tile's trailing corner, whichever side that is: an offset mirrors by itself.
                    .offset(x: 5, y: 5)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let arabic, !arabic.isEmpty {
                    Text(arabic)
                        .arabicName(.caption)
                        .foregroundColor(accent.opacity(0.9))
                        .lineLimit(1)
                }

                Text(summary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            StudyRecordBadge(record: record, isNext: isNext, tint: accent)
        }
        // On the path the row has no air of its own (`studyPathRow`), so it keeps the List's here (19 pt
        // keeps the ladder's rhythm as it was, measured on iOS 26.5), and fills the whole row: the line
        // meets the rows' edges only if the row it is drawn in reaches them.
        .padding(.vertical, joinsPath ? 19 : 4)
        .frame(maxHeight: .infinity)
        .background(alignment: .leading) {
            if let path, joinsPath {
                pathLine(path)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tier \(number), \(title). \(summary). \(StudyRecordBadge.label(record, isNext: isNext))")
    }

    /// The line above the tile and the line below it, each to the row's edge, so a stage's rows draw one
    /// line down through their tiles. Square ends, so two rows' halves meet without a pinch; the app's
    /// accent (not a tier's own colour) where the tier above is passed, the faint grey ahead.
    private func pathLine(_ path: StudyPathPlace) -> some View {
        func segment(shown: Bool, reached: Bool) -> some View {
            Rectangle()
                .fill(reached ? appearance.accent.opacity(0.55) : Color.secondary.opacity(0.25))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
                .opacity(shown ? 1 : 0)
        }
        return VStack(spacing: 3) {
            segment(shown: !path.isFirst, reached: path.reached)
            Color.clear.frame(width: Self.tileSide, height: Self.tileSide)
            segment(shown: !path.isLast, reached: record.passed)
        }
        .frame(width: Self.tileSide)
        .accessibilityHidden(true)
    }
}

/// A tier's standing, at the end of its row: a seal for mastered, a check for passed, the best score
/// after a failed attempt, NEXT for the tier the ladder points at.
struct StudyRecordBadge: View {
    @Environment(\.appearance) private var appearance

    let record: StudyRecord
    let isNext: Bool
    var tint: Color? = nil

    static func label(_ record: StudyRecord, isNext: Bool) -> String {
        if record.mastered { return String(localized: "Mastered") }
        if record.passed { return String(localized: "Passed, best \(record.best) percent") }
        if record.attempts > 0 { return String(localized: "Best \(record.best) percent") }
        return isNext ? String(localized: "Up next") : String(localized: "Not started")
    }

    var body: some View {
        let accent = tint ?? appearance.accent
        if record.mastered {
            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundColor(accent)
        } else if record.passed {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(accent)
        } else if record.attempts > 0 {
            Text("\(record.best)%")
                .font(.caption.weight(.bold))
                .foregroundColor(.secondary)
        } else if isNext {
            Text("NEXT")
                .font(.caption2.weight(.bold))
                .foregroundColor(accent)
        }
    }
}

/// A row that starts something: an icon chip, a title, a caption, and a play symbol at the end. The
/// REVIEW rows of a ladder and the PRACTICE ONE SKILL rows of a tier page.
struct StudyActionRow: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let systemImage: String
    let caption: String
    /// A small figure at the end, before the play symbol: a practice best, a count.
    var detail: String? = nil
    var tint: Color? = nil
    var trailingSymbol: String? = "play.circle.fill"
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: systemImage, tint: tint)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundColor(tint ?? .primary)

                    Text(caption)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                if let detail {
                    Text(detail)
                        .font(.caption.weight(.bold))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }

                if let trailingSymbol {
                    Image(systemName: trailingSymbol)
                        .font(.title3)
                        .foregroundColor(tint ?? appearance.accent)
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The header over a question: QUESTION n OF N (or a tier's name during Find My Level), the streak
/// when there is one, and the clock during a Speed Round.
struct StudyQuestionHeader: View {
    @Environment(\.appearance) private var appearance

    let title: String
    var streak = 0
    var secondsLeft: Int? = nil

    var body: some View {
        HStack {
            Text(title)

            Spacer()

            if let secondsLeft {
                StudyIconText(String(localized: "\(secondsLeft) s"), systemImage: "timer")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundColor(secondsLeft <= 10 ? .red : appearance.accent)
                    .textCase(nil)
            } else if streak > 1 {
                StudyIconText(String(localized: "\(streak) in a row"), systemImage: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .textCase(nil)
            }
        }
    }
}

/// The right-or-wrong line that opens a question's feedback.
struct StudyVerdictLine: View {
    let wasRight: Bool
    var hinted = false

    var body: some View {
        StudyIconText(wasRight ? (hinted ? String(localized: "Right, with a hint") : String(localized: "Right")) : String(localized: "Not quite"),
                      systemImage: wasRight ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundColor(wasRight ? .green : .red)
    }
}

/// The score as a ring, filled by the share that was right, with a notch where a pass begins.
private struct StudyScoreRing: View {
    @Environment(\.appearance) private var appearance

    let right: Int
    let total: Int
    let showsPassLine: Bool

    private static let side: CGFloat = 128
    private static let line: CGFloat = 13

    var body: some View {
        let share = total == 0 ? 0 : Double(right) / Double(total)
        let pass = Double(StudyLadderProgress.passMark) / 100
        let angle = (pass * 360 - 90) * .pi / 180
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: Self.line)
            Circle()
                .trim(from: 0, to: share)
                .stroke(appearance.accent, style: StrokeStyle(lineWidth: Self.line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(right) of \(total)")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: Self.side - Self.line * 2 - 8)
            if showsPassLine {
                Capsule()
                    .fill(Color.primary)
                    .frame(width: Self.line + 8, height: 3)
                    .rotationEffect(.radians(angle))
                    .offset(x: cos(angle) * Self.side / 2, y: sin(angle) * Self.side / 2)
                Text(pass.formatted(.percent.precision(.fractionLength(0))))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                    .offset(x: cos(angle) * (Self.side / 2 + 30), y: sin(angle) * (Self.side / 2 + 30))
                    .accessibilityHidden(true)
            }
        }
        .insidePicture()
        .frame(width: Self.side, height: Self.side)
        .padding(Self.line / 2 + 2)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .combine)
    }
}

/// A dot for each question in the order it was asked: filled for a right answer, a crossed ring for a miss.
private struct StudyAnswerDots: View {
    @Environment(\.appearance) private var appearance

    let marks: [Bool]

    var body: some View {
        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .center) {
            ForEach(marks.indices, id: \.self) { index in
                Image(systemName: marks[index] ? "circle.fill" : "xmark.circle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(marks[index] ? appearance.accent : .red)
            }
        }
        // The misses are listed in words under the card.
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// `-studyResult 1101111011` (a digit an answer) opens a round on its results page, and `-studyPlaced 4` a
/// placement on its answer. Nothing is saved.
enum StudyResultSeed {
    static let marks: [Bool]? = value("-studyResult").map { $0.map { $0 == "1" } }
    static let placed: Int? = value("-studyPlaced").flatMap(Int.init)

    private static func value(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
#endif

/// The top of a results page: the score as a ring, a dot an answer, the outcome, a sentence about it, the
/// hints used.
struct StudyScoreCard: View {
    @Environment(\.appearance) private var appearance

    let right: Int
    let total: Int
    /// Each answer in the order it was asked, right or not.
    var marks: [Bool] = []
    /// nil for a round that is not scored against a tier (practice, review).
    var outcome: StudyOutcome? = nil
    let message: String
    var hints = 0
    /// A Speed Round shows its best instead of "n of N".
    var speedBest: Int? = nil

    var body: some View {
        let accent = appearance.accent
        VStack(spacing: 8) {
            if speedBest != nil {
                Text("\(right)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundColor(accent)

                Text(right == 1 ? String(localized: "1 right in \(StudySpeed.seconds) seconds") : String(localized: "\(right) right in \(StudySpeed.seconds) seconds"))
                    .font(.headline)
                    .foregroundColor(accent)
            } else {
                StudyScoreRing(right: right, total: total, showsPassLine: outcome != nil)

                if marks.count == total, total > 1 {
                    StudyAnswerDots(marks: marks)
                        .padding(.vertical, 2)
                }
            }

            if let outcome {
                StudyIconText(outcome.title, systemImage: outcome.systemImage)
                    .font(.headline)
                    .foregroundColor(outcome == .failed ? .secondary : accent)
            }

            if !message.isEmpty {
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let speedBest, speedBest > 0 {
                StudyIconText(String(localized: "Best so far: \(speedBest)"), systemImage: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(accent)
            }

            if hints > 0 {
                StudyIconText(hints == 1 ? String(localized: "1 answer used a hint") : String(localized: "\(hints) answers used a hint"), systemImage: "lightbulb")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .listRowSeparator(.hidden)
    }

    /// The sentence under a scored round's outcome, the same on both ladders. None for a round that
    /// had no questions: there was nothing to get right.
    static func message(right: Int, total: Int, outcome: StudyOutcome?, passMark: Int) -> String {
        guard total > 0 else { return "" }
        switch outcome {
        case .mastered: return String(localized: "Every answer right, and no hints. This tier is yours.")
        case .passed:
            return right == total ? String(localized: "Every answer right. Do it once more without a hint to master the tier.")
                : String(localized: "That is a pass. The ones you missed are below.")
        case .failed: return String(localized: "\(passMark)% passes. Look at the ones you missed, practise that skill on its own, and take it again.")
        case nil:
            return right == total ? String(localized: "Every one right.") : String(localized: "Look at the ones you missed, then go again.")
        }
    }
}

// MARK: - Match pairs

/// Two columns to pair up: tap one on each side. A right pair locks in the accent, a wrong pair flashes
/// red and comes apart. Finished when every pair is made; `onFinish` hears how many wrong pairs it took.
struct StudyMatchBoard<Left: View, Right: View>: View {
    @Environment(\.appearance) private var appearance

    struct Pair: Identifiable {
        let id: Int
        /// Where this pair's halves sit in the two shuffled columns.
        let leftSlot: Int
        let rightSlot: Int
    }

    let pairs: [Pair]
    let finished: Bool
    let onFinish: (Int) -> Void
    @ViewBuilder let left: (Int) -> Left
    @ViewBuilder let right: (Int) -> Right

    @State private var pickedLeft: Int?
    @State private var pickedRight: Int?
    @State private var locked: Set<Int> = []
    @State private var wrongFlash: (left: Int, right: Int)?
    @State private var wrongCount = 0

    private var slotCount: Int { pairs.count }

    var body: some View {
        // Row by row, each row's two tiles one height (Abu, 2026-12-07: side by side, the same height).
        // Two separate columns let an Arabic tile and a two-line reading take their own heights, and
        // the rows below drifted out of line with each other.
        VStack(spacing: 8) {
            ForEach(0..<slotCount, id: \.self) { slot in
                HStack(alignment: .top, spacing: 10) {
                    tile(side: .left, slot: slot) { left(slot) }
                    tile(side: .right, slot: slot) { right(slot) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    private enum Side { case left, right }

    private func pair(side: Side, slot: Int) -> Pair? {
        pairs.first { side == .left ? $0.leftSlot == slot : $0.rightSlot == slot }
    }

    private func tile<Content: View>(side: Side, slot: Int, @ViewBuilder content: () -> Content) -> some View {
        let accent = appearance.accent
        let isLocked = pair(side: side, slot: slot).map { locked.contains($0.id) } ?? false
        let isPicked = side == .left ? pickedLeft == slot : pickedRight == slot
        let isFlashing = side == .left ? wrongFlash?.left == slot : wrongFlash?.right == slot
        let stroke: Color = isFlashing ? .red : isLocked ? .green : isPicked ? accent : .clear
        // A made pair pops as it locks, a wrong pair shakes while it flashes.
        let feedback: StudyChoiceState = isFlashing ? .wrong : isLocked ? .right : .idle

        return Button {
            guard !isLocked, !finished, wrongFlash == nil else { return }
            Settings.shared.hapticFeedback()
            pick(side: side, slot: slot)
        } label: {
            content()
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.45)
                .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isFlashing ? Color.red.opacity(0.16) : isLocked ? Color.green.opacity(0.18) : isPicked ? accent.opacity(0.14) : StudyMotion.idleFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(stroke, lineWidth: 2)
                )
                .opacity(isLocked && !finished ? 0.7 : 1)
                .studyAnswerFeedback(feedback, badge: false, fadesReset: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func pick(side: Side, slot: Int) {
        switch side {
        case .left: pickedLeft = pickedLeft == slot ? nil : slot
        case .right: pickedRight = pickedRight == slot ? nil : slot
        }
        guard let leftSlot = pickedLeft, let rightSlot = pickedRight else { return }
        let leftPair = pair(side: .left, slot: leftSlot)
        let rightPair = pair(side: .right, slot: rightSlot)
        if let leftPair, leftPair.id == rightPair?.id {
            withAnimation(.easeInOut(duration: 0.2)) { _ = locked.insert(leftPair.id) }
            pickedLeft = nil
            pickedRight = nil
            if locked.count == pairs.count { withAnimation(StudyMotion.settle) { onFinish(wrongCount) } }
        } else {
            wrongCount += 1
            withAnimation(.easeInOut(duration: 0.15)) { wrongFlash = (leftSlot, rightSlot) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    wrongFlash = nil
                    pickedLeft = nil
                    pickedRight = nil
                }
            }
        }
    }
}

// MARK: - Tap a word

/// An ayah (or a phrase) laid out word by word, from the right, each word a tile to tap. Once answered,
/// the right words show green, the tapped wrong one red, the rest fade.
struct StudyWordTapLine: View {
    let words: [String]
    let rightWords: Set<Int>
    /// The word tapped, nil until answered.
    let picked: Int?
    let fontName: String
    let size: CGFloat
    let onPick: (Int) -> Void

    var body: some View {
        FlowLayoutView(spacing: 8) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                let answered = picked != nil
                let isRight = rightWords.contains(index)
                let isWrongPick = answered && picked == index && !isRight
                let stroke: Color = !answered ? .clear : isRight ? .green : isWrongPick ? .red : .clear
                Button {
                    guard picked == nil else { return }
                    Settings.shared.hapticFeedback()
                    withAnimation(StudyMotion.settle) { onPick(index) }
                } label: {
                    Text(word)
                        .font(.custom(fontName, size: size))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(minWidth: 46, minHeight: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(answered && isRight ? Color.green.opacity(0.18) : isWrongPick ? Color.red.opacity(0.16) : StudyMotion.idleFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(stroke, lineWidth: 2)
                        )
                        .opacity(answered && !isRight && !isWrongPick ? 0.45 : 1)
                        // No corner badge: a one-word tile is too small to carry one.
                        .studyAnswerFeedback(StudyChoiceState(answered: answered, isAnswer: isRight, picked: picked == index),
                                             badge: false)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(word)
            }
        }
        .frame(maxWidth: .infinity)
        // Read from the right, as the ayah is, in either interface.
        .environment(\.layoutDirection, .rightToLeft)
    }
}
#endif
