#if HAS_ADHAN
import Foundation

// The Rakah Counter and the Prayer Tracker, joined (Abu, 2026-12-22: "could we link it with prayer
// tracker ... we can tell what time we pray and how many rakaat and we can even ask after").
//
// A counted prayer says two things: how many rakahs, and when. Together they name a prayer: four
// rakahs while Dhuhr's time is running were most likely Dhuhr. Most likely is not certain (the four
// before Dhuhr are a sunnah), so the counter never marks anything by itself. It ASKS, once, with the
// question the tracker and its notifications already ask ("Did you pray Dhuhr?"), and only when:
//   - the count is that prayer's rakahs (two for a four while traveling, two or four at Friday noon),
//   - the prayer's time was running when the first rakah was counted. Isha alone is still asked
//     about after the middle of the night, with "late" as an answer, because the app does not rule
//     on where its time ends (`Settings.prayerWindowEnd`),
//   - the tracker holds no answer for it yet, and the day is not paused,
//   - the reader has not put the tracker away by hand (phone). A tracker not on the Adhan
//     tab yet still asks: hiding never changes behaviour (TabSections.swift).
// The phone also shows the tracker's own three answers under LAST PRAYER. The watch holds no tracker,
// so a yes given there travels to the phone (`RakahWatchAnswers`).
//
// Only in the apps with prayer times (HAS_ADHAN: Al-Islam and Al-Adhan, not Al-Quran).
// Everything above "The app's side" is plain Swift, pinned by UnitTests/RakahTrackerLinkTests.swift.

enum RakahTrackerLink {
    /// One prayer of the tracker's day: as much of it as the match needs.
    struct Slot: Equatable {
        /// The name it is recorded under: "Dhuhr", "Jumuah", "Dhuhr/Asr".
        let name: String
        let begins: Date
        /// When its time runs out, nil when that could not be worked out.
        let ends: Date?
        /// Its obligatory rakahs. A combined traveling row has a count for each prayer in it.
        let rakahs: [Int]
        let isMarked: Bool
    }

    struct Match: Equatable {
        let slot: Slot
        /// Prayed after its time ran out (Isha, past the middle of the night): whether that was on
        /// time is the reader's to say, so the question offers "late" beside it.
        let offersLate: Bool

        /// Nothing to ask once the tracker holds an answer.
        var asks: Bool { !slot.isMarked }
    }

    /// The rakahs a slot can be prayed as, from the prayer table's text ("2", "4", "2 and 2",
    /// "3 and 2"; "2+" and words give nothing). Friday noon is listed as Jumuah's two, and whoever
    /// prays at home prays Dhuhr's four in its place.
    static func rakahs(of name: String, listed text: String) -> [Int] {
        let listed = text.components(separatedBy: " and ")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            .filter { $0 > 0 }
        return name == "Jumuah" ? [2, 4] : listed
    }

    /// The prayer a count of `counted` rakahs was, when its first rakah was counted at `moment`:
    /// the last of the day's prayers to have begun by then, if the count is its rakahs and its
    /// time was still running. `shortens` is traveling: a four is then prayed as two.
    static func match(counted: Int, at moment: Date, slots: [Slot], shortens: Bool) -> Match? {
        guard counted > 0,
              let slot = slots.filter({ $0.begins <= moment }).max(by: { $0.begins < $1.begins })
        else { return nil }
        let fits = slot.rakahs.contains(counted) || (shortens && counted == 2 && slot.rakahs.contains(4))
        guard fits else { return nil }
        // No end to judge by: today gets the benefit of the doubt, as the tracker's own tap gives it.
        guard let ends = slot.ends, moment >= ends else { return Match(slot: slot, offersLate: false) }
        // Its time is over. Two rakahs after sunrise are Duhaa far more often than a late Fajr, so
        // nothing is asked; only Isha, which many pray until Fajr, still is.
        guard slot.name.split(separator: "/").contains("Isha") else { return nil }
        return Match(slot: slot, offersLate: true)
    }

    /// Whether a matched prayer's question is raised once the counting screen closes. `trackerChoice`
    /// is the reader's own choice for the PRAYER TRACKER section: true shown, false put away, nil
    /// never chosen. Only a tracker put away by hand silences the question. One that is
    /// not on the tab yet still asks, as a tapped prayer notification does, and a yes is what brings
    /// the tracker onto the tab (found 2026-12-22: asking only while the section showed meant a
    /// new reader was never asked at all).
    static func raisesQuestion(asks: Bool, trackerChoice: Bool?) -> Bool {
        asks && trackerChoice != false
    }
}

/// A yes given on the watch, on its way to the phone's tracker.
struct RakahWatchAnswer: Equatable {
    let prayerName: String
    /// When the prayer began. With the name it says which prayer this is.
    let begins: Date
    /// The tracker day the answer is filed under. Not always the day the prayer began on: where
    /// Isha begins after midnight it still belongs to the evening before.
    let day: Date
    /// `PrayerMark`'s raw value ("onTime", "late"). Text here, so this half stays plain Swift.
    let mark: String
    /// When it was given, by the watch's clock. It is the answer's identity: the phone takes each once.
    let answeredAt: Date

    init(prayerName: String, begins: Date, day: Date, mark: String, answeredAt: Date) {
        self.prayerName = prayerName
        self.begins = begins
        self.day = day
        self.mark = mark
        self.answeredAt = answeredAt
    }

    /// As it travels in the watch's sync payload (property-list values only).
    var plist: [String: Any] {
        ["n": prayerName, "b": begins.timeIntervalSince1970, "d": day.timeIntervalSince1970, "m": mark,
         "a": answeredAt.timeIntervalSince1970]
    }

    init?(plist: Any) {
        guard let entry = plist as? [String: Any],
              let name = entry["n"] as? String, !name.isEmpty,
              let begins = (entry["b"] as? NSNumber)?.doubleValue, begins.isFinite,
              let mark = entry["m"] as? String,
              let answeredAt = (entry["a"] as? NSNumber)?.doubleValue, answeredAt.isFinite
        else { return nil }
        // An answer without its day is filed under the day the prayer began on.
        let day = (entry["d"] as? NSNumber)?.doubleValue ?? begins
        guard day.isFinite else { return nil }
        self.init(prayerName: name, begins: Date(timeIntervalSince1970: begins),
                  day: Date(timeIntervalSince1970: day), mark: mark,
                  answeredAt: Date(timeIntervalSince1970: answeredAt))
    }
}

enum RakahWatchAnswers {
    /// The watch keeps its last few answers in every payload: the channel delivers the latest state,
    /// not each change, so an answer must still be there when the phone next listens.
    static let kept = 8

    static func appending(_ answer: RakahWatchAnswer, to answers: [RakahWatchAnswer]) -> [RakahWatchAnswer] {
        Array((answers + [answer]).suffix(kept))
    }

    static func decode(_ payload: Any?) -> [RakahWatchAnswer] {
        (payload as? [Any] ?? []).compactMap { RakahWatchAnswer(plist: $0) }
    }

    /// The answers of a payload the phone has not taken yet, oldest first. `seen` holds the
    /// `answeredAt` stamps already taken: an answer cleared on the phone afterwards must not come back
    /// with the next payload, which still carries it.
    static func unseen(in payload: Any?, seen: [Double]) -> [RakahWatchAnswer] {
        let taken = Set(seen)
        return decode(payload)
            .filter { !taken.contains($0.answeredAt.timeIntervalSince1970) }
            .sorted { $0.answeredAt < $1.answeredAt }
    }

    /// Whether the watch already sent a yes for this prayer, so it does not ask about it twice.
    static func holds(_ prayerName: String, begins: Date, in answers: [RakahWatchAnswer]) -> Bool {
        answers.contains { $0.prayerName == prayerName && abs($0.begins.timeIntervalSince(begins)) < 60 }
    }
}

// MARK: - The app's side

/// A counted prayer the tracker has a slot for.
struct RakahTrackerQuestion: Equatable {
    let prayer: Prayer
    /// The tracker day the answer is filed under (the evening before, for an Isha after midnight).
    let day: Date
    /// The prayer's name as the reader spells it.
    let displayName: String
    let offersLate: Bool
    /// False when the tracker already holds an answer: the slot is shown, the question is not asked.
    let asks: Bool

    var prayerName: String { prayer.nameTransliteration }
}

extension Settings {
    /// The tracker's slot for a prayer of `counted` rakahs whose first rakah was counted at `moment`,
    /// or nil when the count and the time name none (`RakahTrackerLink.match`) or the day is paused.
    func rakahTrackerQuestion(counted: Int, at moment: Date) -> RakahTrackerQuestion? {
        let day = currentTrackerDay(now: moment)
        guard !isTrackerExempt(on: day) else { return nil }
        let prayers = trackableSlots(for: day)
        #if os(watchOS)
        let sent = RakahWatchAnswers.stored
        #endif
        let slots = prayers.map { prayer -> RakahTrackerLink.Slot in
            let name = prayer.nameTransliteration
            #if os(watchOS)
            // The watch holds no tracker: what it knows is what it already sent.
            let isMarked = RakahWatchAnswers.holds(name, begins: prayer.time, in: sent)
            #else
            let isMarked = prayerMark(for: name, on: day) != nil
            #endif
            return RakahTrackerLink.Slot(
                name: name, begins: prayer.time, ends: prayerWindowEnd(forSlot: name, on: day),
                rakahs: RakahTrackerLink.rakahs(of: name, listed: prayer.rakah), isMarked: isMarked
            )
        }
        guard let match = RakahTrackerLink.match(counted: counted, at: moment, slots: slots, shortens: travelingMode),
              let prayer = prayers.first(where: { $0.nameTransliteration == match.slot.name })
        else { return nil }
        return RakahTrackerQuestion(
            prayer: prayer, day: day,
            displayName: shownPrayerName(for: prayer.nameTransliteration),
            offersLate: match.offersLate, asks: match.asks
        )
    }

    /// The phone's pause, as the watch takes it: the tracker's own two values, which everything that asks reads
    /// (`isTrackerExempt`). Nothing is written when nothing changed, and a payload without it says nothing.
    func applyTrackerPause(_ since: Any?) {
        guard let since = (since as? NSNumber)?.doubleValue, since.isFinite, since >= 0 else { return }
        if mensesPauseStartStamp != since { mensesPauseStartStamp = since }
        if mensesPauseActive != (since > 0) { mensesPauseActive = since > 0 }
    }

    /// The watch's key in the sync payload (`watchSyncSnapshot`): sent by the watch alone, taken by
    /// the phone alone, never a setting. One way, like `watchActivityKey`.
    static let watchRakahAnswersKey = "watchRakahAnswers"
}

#if os(watchOS)
extension RakahWatchAnswers {
    private static let storeKey = "rakahWatchAnswers"

    /// The answers this watch has given, oldest first.
    static var stored: [RakahWatchAnswer] {
        decode(UserDefaults.standard.array(forKey: storeKey))
    }

    /// What `watchSyncSnapshot` carries; empty while the watch has nothing to say ("no opinion").
    static var payload: [[String: Any]] {
        stored.map(\.plist)
    }

    /// Keeps a yes and sends it to the phone, which marks its tracker (`applyWatchRakahAnswers`).
    @MainActor
    static func send(_ mark: PrayerMark, for question: RakahTrackerQuestion, now: Date = Date()) {
        let answer = RakahWatchAnswer(prayerName: question.prayerName, begins: question.prayer.time,
                                      day: question.day, mark: mark.rawValue, answeredAt: now)
        UserDefaults.standard.set(appending(answer, to: stored).map(\.plist), forKey: storeKey)
        WatchConnectivityManager.shared.flushPendingSync()
    }
}
#endif

#if os(iOS)
extension Settings {
    private static let watchRakahSeenKey = "rakahWatchAnswersSeen"

    /// Whether the phone asks about a counted prayer (`RakahTrackerLink.raisesQuestion`). The
    /// tracker is read again here, at the moment of asking: the answer may have been given since
    /// the match was made.
    func raisesRakahTrackerQuestion(_ question: RakahTrackerQuestion) -> Bool {
        RakahTrackerLink.raisesQuestion(asks: question.asks, trackerChoice: tabSectionChoice(.adhanTracker))
            && prayerMark(for: question.prayerName, on: question.day) == nil
    }

    /// Takes the watch's answers into the tracker, each once. The phone's own answer stands: a slot
    /// already marked here (or cleared here after the watch's yes was taken) is left as it is.
    @MainActor
    func applyWatchRakahAnswers(_ payload: Any?, now: Date = Date()) {
        let store = UserDefaults.standard
        var seen = (store.array(forKey: Self.watchRakahSeenKey) as? [NSNumber] ?? []).map(\.doubleValue)
        let fresh = RakahWatchAnswers.unseen(in: payload, seen: seen)
            .filter { answer in Self.contentErasedAt.map { answer.answeredAt > $0 } ?? true }
        guard !fresh.isEmpty else { return }
        for answer in fresh {
            seen.append(answer.answeredAt.timeIntervalSince1970)
            guard Self.trackablePrayerNames.contains(answer.prayerName),
                  let mark = PrayerMark(rawValue: answer.mark), mark.isPrayed,
                  // A prayer that has not begun cannot have been prayed: a watch clock set wrong.
                  answer.begins <= now, answer.day <= now,
                  !isTrackerExempt(on: answer.day),
                  prayerMark(for: answer.prayerName, on: answer.day) == nil
            else { continue }
            UsageLog.prayerMarked(answer.prayerName, on: answer.day)
            setPrayerMark(answer.prayerName, on: answer.day, mark: mark)
            settleQadaMisses(on: answer.day)
        }
        store.set(Array(seen.suffix(RakahWatchAnswers.kept * 4)), forKey: Self.watchRakahSeenKey)
    }
}
#endif
#endif
