#if os(iOS)
import SwiftUI

/// The question asked when the voice and the Quran text are of two riwayat: a reciter of Warsh chosen while the text
/// is Hafs's, or a surah played so (Abu, 2027-01-01: "When I play a Surah in another qiraah warn me and ask ifi want to
/// change similar to how we do it when changing qiraah. Should we make both of them popover instead of confirmation").
///
/// Both are the same card, at the place that was touched. Keeping the text is remembered for that pair until one of the
/// two changes, so the next surah simply plays.
@MainActor
enum RiwayahQuestion {
    struct Mismatch: Equatable {
        /// The riwayah of the Quran text, canonical ("" is Hafs).
        let text: String
        /// The reciter's, canonical.
        let recited: String
        /// The app shows a text of the reciter's riwayah: false for a beta one while beta text is off.
        let canSwitch: Bool
    }

    /// The pair the reader last kept as it is.
    private static var kept: Mismatch?

    /// Nil where the two are one.
    static func mismatch(reciterQiraah: String?, text: String, offered: [String]) -> Mismatch? {
        let recited = Settings.Riwayah.canonicalTag(reciterQiraah ?? ""), shown = Settings.Riwayah.canonicalTag(text)
        guard recited != shown else { return nil }
        return Mismatch(text: shown, recited: recited, canSwitch: offered.contains(recited))
    }

    static func mismatch(of reciter: Reciter) -> Mismatch? {
        mismatch(reciterQiraah: reciter.qiraah, text: Settings.shared.displayQiraah, offered: Settings.Riwayah.menuOptions.map(\.tag))
    }

    /// Plays at once where the two are one, or the reader has already kept them apart. Closing the card plays nothing.
    static func before(playing reciter: Reciter?, play: @escaping () -> Void) {
        guard let reciter, let found = mismatch(of: reciter), found != kept else { return play() }
        ask(found, reciter: reciter, plays: true, answered: play)
    }

    /// `answered` comes after either answer, not after the card is closed without one.
    static func ask(_ mismatch: Mismatch, reciter: Reciter, plays: Bool, answered: @escaping () -> Void) {
        Settings.shared.hapticWarning()
        CardAtTouch.present { close in
            RiwayahQuestionCard(mismatch: mismatch, reciter: reciter.name.markedName, plays: plays) { switches in
                Settings.shared.hapticFeedback()
                if switches {
                    withAnimation(.easeInOut) { Settings.shared.displayQiraah = mismatch.recited }
                } else {
                    kept = mismatch
                }
                close()
                answered()
            }
        }
    }
}

private struct RiwayahQuestionCard: View {
    let mismatch: RiwayahQuestion.Mismatch
    let reciter: String
    let plays: Bool
    /// True: the text changes to the reciter's riwayah.
    let answer: (Bool) -> Void

    private func label(_ tag: String) -> String { Settings.Riwayah.option(for: tag).displayLabel(omitsDefaultSuffix: true) }

    var body: some View {
        let recited = label(mismatch.recited), shown = label(mismatch.text)
        ViewThatFits(in: .vertical) {
            card(recited: recited, shown: shown)
            ScrollView { card(recited: recited, shown: shown) }
        }
        .popoverCardWidth(320)
        .accessibilityIdentifier("riwayahQuestion")
    }

    private func card(recited: String, shown: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(mismatch.canSwitch ? "Change Quran Text?" : "Another Riwayah")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(mismatch.canSwitch
                     ? "\(reciter) recites \(recited), and your Quran text is \(shown). Some words you hear will not match the words you see."
                     : "\(reciter) recites \(recited). That text is beta and is off in Settings, so your Quran text stays \(shown) and some words you hear will not match it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                if mismatch.canSwitch {
                    Button(plays ? "Switch to \(recited) and Play" : "Switch to \(recited)") { answer(true) }
                        .buttonStyle(.cardButton(isMain: true))
                }
                Button(plays ? "Keep \(shown) and Play" : "Keep \(shown)") { answer(false) }
                    .buttonStyle(.cardButton(isMain: !mismatch.canSwitch))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension QuranPlayer {
    /// `playSurah` for a button of the app's own: where the reciter and the Quran text are of two riwayat it asks first.
    /// CarPlay, Siri, the queue and Next and Previous call `playSurah` itself, and are never held up.
    func playSurahAsking(surahNumber: Int, surahName: String, certainReciter: Bool = false, repeatCount: Int = 1,
                         started: (() -> Void)? = nil) {
        RiwayahQuestion.before(playing: voice(certainReciter: certainReciter)) { [weak self] in
            self?.playSurah(surahNumber: surahNumber, surahName: surahName, certainReciter: certainReciter, repeatCount: repeatCount)
            started?()
        }
    }

    func resumeHistoryItemAsking(_ item: ListeningHistoryItem) {
        RiwayahQuestion.before(playing: item.reciter) { [weak self] in _ = self?.resumeHistoryItem(item) }
    }

    /// Who will recite. Nil under Random Reciter, which already picks one of the text's own riwayah where there is one.
    private func voice(certainReciter: Bool) -> Reciter? {
        if certainReciter, let last = Settings.shared.lastListenedSurah?.reciter { return last }
        return Settings.shared.reciter == Settings.randomReciterName ? nil : Settings.shared.resolvedSelectedReciterIgnoringRandom()
    }
}
#else
extension QuranPlayer {
    func playSurahAsking(surahNumber: Int, surahName: String, certainReciter: Bool = false, repeatCount: Int = 1,
                         started: (() -> Void)? = nil) {
        playSurah(surahNumber: surahNumber, surahName: surahName, certainReciter: certainReciter, repeatCount: repeatCount)
        started?()
    }
}
#endif
