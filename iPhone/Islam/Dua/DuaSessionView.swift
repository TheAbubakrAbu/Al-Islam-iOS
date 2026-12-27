import SwiftUI

#if os(iOS)

// Guided dua sessions - the collection screens read as a reference list, which is right for looking
// something up and wrong for actually SAYING them. A session takes one collection and walks it a
// supplication at a time, full screen, with a tally for the ones meant to be repeated.
//
// What this deliberately does NOT do: invent repeat counts. A dua starts at the count its source gives
// (Hisn al-Muslim records "Recite 3x" and the like, `DuaItem.repeatCount`; until 2026-12-26 the session
// never read it, and a dua said three times asked for one tap), and at 1 where the source gives none.
// The target stays the user's to change, with the counts the Sunnah actually uses as quick picks, and
// the app never asserts a number the source didn't give it.

// MARK: - Resume state

/// Where each collection was left off, so reopening a session continues rather than restarting.
/// Keyed by the collection's title (its own `id`), which is stable across launches.
///
/// The tally is NOT stored: a count belongs to a sitting. Resuming tomorrow at dua 7 is helpful;
/// resuming at "you were 19 of 33 through this tasbih" is a claim about an act of worship that the
/// app has no business making on the user's behalf.
@MainActor
final class DuaSessionProgress: ObservableObject {
    static let shared = DuaSessionProgress()

    private static let storageKey = "duaSessionProgressData"

    /// Titles respelled since a place was saved under them (4.6.4 to 4.6.9), old to new. The place is kept by
    /// title, so a chapter whose title was corrected forgot where its session had been left (2026-12-26). A title
    /// corrected from here on needs its line.
    nonisolated static let respelledTitles: [String: String] = [
        "Concerning the athan (the call to prayer)": "Concerning the adhān (the call to prayer)",
        "Concerning the athaan (the call to prayer)": "Concerning the adhān (the call to prayer)",
        "At the start of the prayer (after takbeer)": "At the start of the prayer (after takbīr)",
        "Prayers upon the Prophet (ﷺ) ﷺ after the tashahhud": "Prayers upon the Prophet (ﷺ) after the tashahhud",
        "After the last tashahhud and before salam": "After the last tashahhud and before salām",
        "After the last tashahhud and before salaam": "After the last tashahhud and before salām",
        "After salam": "After salām",
        "After salaam": "After salām",
        "Qunoot Al-Witr": "Qunūt Al-Witr",
        "Excellence of Tasbih, Tahmid, Tahlil, and Takbir": "Excellence of Tasbīḥ, Taḥmīd, Tahlīl, and Takbīr",
        "Excellence of TasbeeH, TaHmeed, Tahleel, and Takbeer": "Excellence of Tasbīḥ, Taḥmīd, Tahlīl, and Takbīr",
        "After Salah": "After Salaah",
    ]

    nonisolated static func respelled(_ saved: [String: Int]) -> [String: Int] {
        var out: [String: Int] = [:]
        for (title, place) in saved {
            let now = respelledTitles[title] ?? title
            out[now] = max(out[now] ?? 0, place)
        }
        return out
    }

    @Published private var positions: [String: Int] {
        didSet {
            guard let data = try? JSONEncoder().encode(positions) else { return }
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private var storageObserver: StoredContentObserver?

    private init() {
        let data = UserDefaults.standard.data(forKey: Self.storageKey) ?? Data()
        positions = Self.respelled((try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:])
        storageObserver = StoredContentObserver(reload: { DuaSessionProgress.shared.reloadFromStorage() })
    }

    /// The positions on disk changed underneath this object (a restore, an erase). Assigning
    /// writes the same bytes straight back through the `didSet`, which is harmless; keeping the
    /// old dictionary was not, since the next `record` wrote all of it over the restored one.
    private func reloadFromStorage() {
        let data = UserDefaults.standard.data(forKey: Self.storageKey) ?? Data()
        let stored = Self.respelled((try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:])
        if stored != positions { positions = stored }
    }

    /// The saved position, clamped to the collection as it exists NOW - a content update that shortens
    /// a collection must not resume past its end.
    func position(for collection: DuaCollection) -> Int {
        guard let saved = positions[collection.id] else { return 0 }
        return min(max(0, saved), max(0, collection.items.count - 1))
    }

    func isStarted(_ collection: DuaCollection) -> Bool {
        (positions[collection.id] ?? 0) > 0
    }

    func record(_ index: Int, for collection: DuaCollection) {
        positions[collection.id] = index
    }

    func clear(_ collection: DuaCollection) {
        positions.removeValue(forKey: collection.id)
    }
}

// MARK: - Entry point

/// The button that starts (or resumes) a session, shown at the top of a collection screen.
struct DuaSessionStartButton: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var progress = DuaSessionProgress.shared
    @State private var showingSession = false

    let collection: DuaCollection

    var body: some View {
        let resumeIndex = progress.position(for: collection)
        let resuming = progress.isStarted(collection)

        Button {
            settings.hapticFeedback()
            showingSession = true
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: resuming ? "play.circle.fill" : "play.fill", size: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text(resuming ? String(localized: "Resume Session") : String(localized: "Start Session"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)

                    // A chapter of one dua has nothing to go through ("Go through all 1 one at a time").
                    if collection.items.count > 1 {
                        Text(resuming
                             ? String(localized: "Continue at \(resumeIndex + 1) of \(collection.items.count)")
                             : String(localized: "Go through all \(collection.items.count) one at a time"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            // Wraps at the larger text sizes rather than shrinking, then cutting.
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Closing the session is a natural break for the review prompt (AppReview.swift), and where a
        // finished one (`advance`) gets asked about.
        .fullScreenCover(isPresented: $showingSession, onDismiss: { AppReviewManager.shared.notePause() }) {
            DuaSessionView(collection: collection)
        }
    }
}

// MARK: - Session

struct DuaSessionView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var progress = DuaSessionProgress.shared
    @ObservedObject private var speech = ArabicSpeech.shared
    @Environment(\.dismiss) private var dismiss

    let collection: DuaCollection

    @State private var index = 0
    /// The tally for the CURRENT dua only - moving on resets it (see the note on `DuaSessionProgress`).
    @State private var count = 0
    @State private var target = 1
    @State private var finished = false
    /// Invalidates the delayed auto-advance. `tapCount` schedules its advance 0.45s out so the full
    /// ring is seen; if the user taps Next (or Back, or Restart) inside that window, the stale closure
    /// would land on the NEXT dua - where a fresh count of 1 against the default target of 1 satisfies
    /// its `count >= target` re-check and double-advances, silently skipping a supplication. Every
    /// movement bumps the generation; a pending closure from an older generation is a no-op.
    @State private var advanceGeneration = 0

    /// The counts the Sunnah actually uses, offered as quick picks rather than asserted per dua.
    private static let targetChoices = [1, 3, 7, 10, 33, 100]

    private var item: DuaItem? {
        collection.items.indices.contains(index) ? collection.items[index] : nil
    }

    private var isLast: Bool { index >= collection.items.count - 1 }

    /// How many times the source says the dua at `place` is said: Hisn al-Muslim's own count, one elsewhere.
    private func written(at place: Int) -> Int {
        collection.items.indices.contains(place) ? max(1, collection.items[place].repeatCount) : 1
    }

    // MARK: Movement

    private func advance() {
        advanceGeneration += 1
        speech.stop()
        guard !isLast else {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { finished = true }
            // A completed pass starts clean next time rather than resuming at the last item.
            progress.clear(collection)
            // Every dua of the collection said: a big win for the review prompt (AppReview.swift),
            // remembered until the session is closed.
            AppReviewManager.shared.bank(.big)
            return
        }
        settings.hapticFeedback()
        withAnimation(.easeInOut) {
            index += 1
            count = 0
            target = written(at: index)
        }
        progress.record(index, for: collection)
    }

    private func goBack() {
        guard index > 0 else { return }
        advanceGeneration += 1
        settings.hapticFeedback()
        speech.stop()
        withAnimation(.easeInOut) {
            index -= 1
            count = 0
            target = written(at: index)
        }
        progress.record(index, for: collection)
    }

    private func tapCount() {
        guard count < target else { return }
        settings.hapticFeedback()
        count += 1
        // Hitting the target advances on its own - the point of setting one is not having to watch it.
        // Deferred a beat so the full ring is actually seen; the generation guard keeps the deferred
        // closure from acting after any other movement (see `advanceGeneration`).
        if count >= target {
            let generation = advanceGeneration
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                guard generation == advanceGeneration, count >= target, !finished else { return }
                advance()
            }
        }
    }

    // MARK: Body

    var body: some View {
        NavigationView {
            Group {
                if finished {
                    completionView
                } else if let item {
                    sessionBody(item)
                } else {
                    // A collection with no items can't be walked; say so rather than showing a blank
                    // card with dead controls.
                    EmptyStateView(
                        message: Text(String(localized: "This collection has no supplications yet.")),
                        symbol: "hands.sparkles",
                        title: Text(String(localized: "Nothing to read")),
                        size: .page
                    )
                }
            }
            .navigationTitle(collection.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            // The house X on the LEFT, like every other sheet (Abu, 2026-09-18) - this one used a
            // filled `xmark.circle.fill` on the trailing side. Hand-rolled rather than
            // `.sheetDismissToolbar()` only because closing must also stop the speech.
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        settings.hapticFeedback()
                        speech.stop()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                    .accessibilityLabel("Close the session")
                }
            }
            .accentWashedBackground()
        }
        .navigationViewStyle(.stack)
        .onAppear {
            index = progress.position(for: collection)
            target = written(at: index)
        }
        .onDisappear {
            speech.stop()
        }
    }

    private func sessionBody(_ item: DuaItem) -> some View {
        VStack(spacing: 0) {
            progressHeader

            ScrollView {
                VStack(spacing: 18) {
                    duaCard(item)
                    counterRing
                    targetPicker
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 18)
            }

            controls(item)
        }
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(index + 1) of \(collection.items.count)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                if index > 0 {
                    Button {
                        settings.hapticFeedback()
                        speech.stop()
                        advanceGeneration += 1
                        withAnimation(.easeInOut) {
                            index = 0
                            count = 0
                            target = written(at: 0)
                        }
                        progress.clear(collection)
                    } label: {
                        Label("Restart", systemImage: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                }
            }

            ProgressView(value: Double(index + 1), total: Double(max(1, collection.items.count)))
                .progressViewStyle(.linear)
                .tint(settings.accentColor.color)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    private func duaCard(_ item: DuaItem) -> some View {
        VStack(spacing: 14) {
            Text.islamArabic(item.arabicText, highlightAllah: settings.highlightAllahNamesIslam)
                .font(
                    settings.islamUsesCustomArabicFace
                        ? Font.arabic(settings.nonQuranArabicFontName, size: settings.islamArabicSize(26), relativeTo: .title2)
                        : Font.arabicStyle(.title2, scale: settings.islamArabicScale)
                )
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                .multilineTextAlignment(.center)
                .lineSpacing(10)
                .frame(maxWidth: .infinity)

            Divider()

            Text(item.transliteration)
                .font(.subheadline.italic())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .leftToRightContent()

            Text(item.translation)
                .font(.body)
                .multilineTextAlignment(.center)
                .leftToRightContent()

            if let reference = item.displayReference {
                Text(reference)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(settings.accentColor.color)
                    .multilineTextAlignment(.center)
                    .leftToRightContent(!reference.isMostlyArabicScript)
            }
            if item.bookNumber != nil {
                DuaGradeLine(grades: item.grades)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .contentSurface(rectangle: true, interactive: false)
        // The session card is the one dua surface that ISN'T a List row, so the plain modifier gives
        // real drag-selection here - the Arabic, the transliteration and the translation all.
        .textSelection(.enabled)
    }

    /// The tally. A ring rather than a plain number so a target you set is visible as distance
    /// remaining, and the whole circle is the tap target - this is meant to be tapped without looking.
    private var counterRing: some View {
        let fraction = target > 0 ? min(1, Double(count) / Double(target)) : 0

        return Button {
            tapCount()
        } label: {
            ZStack {
                Circle()
                    .stroke(settings.accentColor.color.opacity(0.16), lineWidth: 11)

                if fraction > 0 {
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(
                            LinearGradient(colors: [settings.accentColor.color.opacity(0.75),
                                                    settings.accentColor.color],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 11, lineCap: .round)
                        )
                        .ringFromTop()
                        .animation(.easeInOut(duration: 0.2), value: fraction)
                }

                VStack(spacing: 2) {
                    Text("\(count)")
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(.primary)

                    Text(target > 1 ? String(localized: "of \(target)") : String(localized: "tap to count"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Counter, \(count) of \(target). Tap to count.")
    }

    private var targetPicker: some View {
        HStack(spacing: 8) {
            ForEach(Self.targetChoices, id: \.self) { choice in
                let selected = target == choice

                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        // Lowering the target to what is already counted, or below it, would strand the
                        // ring full, with every tap ignored; the tally restarts against the new intention.
                        if choice != target, count >= choice { count = 0 }
                        target = choice
                    }
                } label: {
                    Text("\(choice)×")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(selected ? .white : settings.accentColor.color)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selected
                                      ? settings.accentColor.color
                                      : settings.accentColor.color.opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func controls(_ item: DuaItem) -> some View {
        HStack(spacing: 10) {
            Button {
                settings.hapticFeedback()
                goBack()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.body.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(index > 0 ? settings.accentColor.color : Color.secondary.opacity(0.4))
            .disabled(index == 0)
            .conditionalGlassEffect(circle: true)

            Button {
                settings.hapticFeedback()
                if speech.currentText == item.arabicText {
                    speech.stop()
                } else {
                    speech.speak(item.arabicText, rate: 0.4)
                }
            } label: {
                let speaking = speech.currentText == item.arabicText
                Label(speaking ? String(localized: "Stop") : String(localized: "Listen"),
                      systemImage: speaking ? "stop.fill" : "speaker.wave.2")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(settings.accentColor.color)
            .conditionalGlassEffect(rectangle: true)

            Button {
                advance()
            } label: {
                Label(isLast ? String(localized: "Finish") : String(localized: "Next"), systemImage: isLast ? "checkmark" : "chevron.forward")
                    .font(.subheadline.weight(.semibold))
            }
            // The step forward: glass with the accent in it, beside Listen's plain glass (it was a
            // solid accent slab until 2026-11-18). 46 pt, the height of its two neighbours.
            .buttonStyle(.glassAction(minHeight: 46))
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }

    private var completionView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(settings.accentColor.color)

            Text("Session complete")
                .font(.title3.weight(.bold))

            Text("You went through all \(collection.items.count) of \(collection.displayTitle).")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            // No streak, no badge, no "you're on fire" - finishing is the reward, and inventing a
            // scoreboard around dhikr is exactly the thing this app doesn't do.
            Text.islamArabic("تَقَبَّلَ اللَّهُ مِنَّا وَمِنكُم", highlightAllah: settings.highlightAllahNamesIslam)
                .font(
                    settings.islamUsesCustomArabicFace
                        ? Font.arabic(settings.nonQuranArabicFontName, size: 20, relativeTo: .body)
                        : .body
                )
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            Spacer()

            VStack(spacing: 10) {
                Button {
                    settings.hapticFeedback()
                    advanceGeneration += 1
                    withAnimation(.easeInOut) {
                        finished = false
                        index = 0
                        count = 0
                        target = written(at: 0)
                    }
                } label: {
                    Text("Go Again")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.glassAction(minHeight: 48))

                Button {
                    settings.hapticFeedback()
                    dismiss()
                } label: {
                    // A word in the body, a symbol only in a toolbar (Abu, 2026-12-06: the 11-29 "no
                    // Done" rule "just meant for toolbar not for every single button").
                    Text("Done")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
    }
}

#endif
