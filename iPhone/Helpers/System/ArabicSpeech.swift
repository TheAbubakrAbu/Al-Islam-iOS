import AVFoundation
import SwiftUI

/// The one serial queue every blocking AVAudioSession call in the app goes through. `setActive`,
/// `setCategory` and `setPreferredIOBufferDuration` all talk to mediaserverd and routinely block their
/// caller for tens to hundreds of milliseconds; off the main thread that is invisible, on it that is a
/// hang. Serial, not concurrent, because the calls are order-dependent: an activation must not overtake
/// the deactivation of the sound before it.
///
/// Here rather than beside the Quran player, its busiest user, because every app has the speech
/// engine and the adhan previews (SettingsAdhanView) but only two have the player.
enum AudioSessionLane {
    static let queue = DispatchQueue(label: "com.alislam.audio-session", qos: .userInitiated)
}

/// Whether an Arabic voice is installed, published on its own.
///
/// The voice resolves off the main thread (`ArabicSpeech.resolveVoice`), usually after the first rows
/// have drawn. A view that shows a Listen control by reading `ArabicSpeech.shared.isAvailable` without
/// observing the speech engine keeps the answer from before the voice was known: the adhkar and dua
/// rows (Equatable, and kept off `ArabicSpeech` so a Listen All queue does not re-render every row on
/// each phrase) came up with no Listen button until something redrew them (found 2026-10-09). Watching
/// THIS (`ArabicVoiceGate`) redraws such a view when the answer changes, and never per phrase.
@MainActor
final class ArabicVoiceAvailability: ObservableObject {
    static let shared = ArabicVoiceAvailability()

    @Published private(set) var isAvailable: Bool

    private init() {
        // Touching the engine starts the background resolution if nothing has asked yet.
        isAvailable = ArabicSpeech.shared.isAvailable
    }

    fileprivate func update(_ available: Bool) {
        if isAvailable != available { isAvailable = available }
    }
}

/// Shows `content` only while an Arabic voice is installed, and brings it in the moment one resolves
/// (see `ArabicVoiceAvailability`). Renders nothing otherwise, so a stack spends no spacing on it.
struct ArabicVoiceGate<Content: View>: View {
    @ObservedObject private var availability = ArabicVoiceAvailability.shared
    @ViewBuilder let content: () -> Content

    var body: some View {
        if availability.isAvailable {
            content()
        }
    }
}

/// Speaks Arabic aloud with the system voice.
///
/// The alphabet screens have no recorded audio, so the names of the tashkeel marks and the syllables they make
/// are synthesized instead. That is the whole point of using speech synthesis here: a mark plus a letter is a
/// combination, not a fixed asset, so there are far too many of them (24 marks × 30 letters) to record.
///
/// Speaking is best-effort. If the device has no Arabic voice installed, `speak` quietly does nothing rather than
/// falling back to an English voice, which would mispronounce every word it was given.
@MainActor
final class ArabicSpeech: NSObject, ObservableObject {
    static let shared = ArabicSpeech()

    private let synthesizer = AVSpeechSynthesizer()

    /// True while a "Listen All" queue is playing - drives the header pill's play/stop toggle.
    @Published private(set) var isSpeakingQueue = false

    /// The Arabic text being spoken right now (single tap or queue item), nil when silent. Rows compare
    /// their own text against this to flip Listen -> Stop and to highlight themselves; during Listen All
    /// it advances item by item as the queue moves.
    @Published private(set) var currentText: String? {
        didSet { Self.isAnythingSpoken = currentText != nil }
    }

    /// One voice at a time in this app (2026-12-25: a hadith or a dua read aloud ran over a recitation
    /// already playing, and a recitation started over one being read). Speech asks what else plays here
    /// to give way through `quietOtherAudio`, a hook like `recitationOwnsSession` and for its reason;
    /// whatever starts playing calls `giveWay`.
    /// Set once at the player's start, called on the main thread.
    nonisolated(unsafe) static var quietOtherAudio: (() -> Void)?

    nonisolated(unsafe) private static var isAnythingSpoken = false

    /// Stops the voice if it is speaking. Asks the flag first: silent is the usual answer, and it must
    /// not wake the synthesizer (whose `isSpeaking` waits for its own thread, see `stop`).
    ///
    /// A Listen tap still waiting for the voices is forgotten too (2026-12-25). The first tap after the
    /// app opens waits for the list of voices (a moment on a phone, up to 22 seconds on a Mac, see
    /// `resolveVoice`); a recitation started inside that wait was stopped, seconds later, by a reading
    /// nobody was waiting for any more. Only here, not in `stop`: a screen that stops the voice as it
    /// closes must not take the next screen's first reading with it.
    nonisolated static func giveWay() {
        guard isAnythingSpoken || hasWaitingTaps else { return }
        if Thread.isMainThread {
            MainActor.assumeIsolated { shared.yieldToOtherAudio() }
        } else {
            DispatchQueue.main.async { MainActor.assumeIsolated { shared.yieldToOtherAudio() } }
        }
    }

    /// Whether a Listen tap is waiting for the voices (`pendingVoiceContinuations`), for `giveWay`.
    nonisolated(unsafe) private static var hasWaitingTaps = false

    private func yieldToOtherAudio() {
        pendingVoiceContinuations.removeAll()
        if currentText != nil { stop() }
    }

    /// The BEST Arabic voice installed right now - premium beats enhanced beats the compact default,
    /// and within a tier ar-SA (the register closest to recitation) beats other Arabic locales.
    /// `AVSpeechSynthesisVoice(language: "ar-SA")` returned whatever quality the system defaulted to -
    /// the robotic compact voice - even when the user had downloaded a vastly better Enhanced/Premium
    /// voice. Cached per resolution, re-resolved on each queue START (not per phrase): the user can
    /// download a better voice in Settings mid-session, and the next tap should get it.
    /// Published: it resolves asynchronously now (see `resolveVoice`), and `isAvailable` /
    /// `onlyCompactVoiceAvailable` gate the Listen buttons and the voice-quality hint. Without a
    /// publish those rows would keep the answer from before the voice was known.
    @Published private var arabicVoice: AVSpeechSynthesisVoice?

    /// `nonisolated`: this runs on `voiceQueue`, never on main (see `resolveVoice`). It touches no
    /// instance state, only the AVFoundation voice catalog, so it carries no actor isolation.
    nonisolated private static func bestArabicVoice() -> AVSpeechSynthesisVoice? {
        let arabic = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("ar") }
        guard !arabic.isEmpty else { return nil }

        func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
            if #available(iOS 16.0, watchOS 9.0, *), voice.quality == .premium { return 2 }
            return voice.quality == .enhanced ? 1 : 0
        }
        func localeRank(_ voice: AVSpeechSynthesisVoice) -> Int {
            voice.language == "ar-SA" ? 1 : 0
        }
        return arabic.max { a, b in
            (qualityRank(a), localeRank(a)) < (qualityRank(b), localeRank(b))
        }
    }

    /// The best English voice, for the hadith read aloud in English (2026-11-02): the same quality
    /// ladder as the Arabic one, the device's own English locale preferred, then en-US. Resolved in
    /// the same background pass as the Arabic voice (one catalog enumeration, never on main).
    @Published private var englishVoice: AVSpeechSynthesisVoice?

    nonisolated private static func bestEnglishVoice() -> AVSpeechSynthesisVoice? {
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        guard !english.isEmpty else { return nil }
        let preferred = AppLanguage.readerLanguages.first { $0.hasPrefix("en") }.map { $0.replacingOccurrences(of: "_", with: "-") }
        func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
            if #available(iOS 16.0, watchOS 9.0, *), voice.quality == .premium { return 2 }
            return voice.quality == .enhanced ? 1 : 0
        }
        func localeRank(_ voice: AVSpeechSynthesisVoice) -> Int {
            if let preferred, voice.language == preferred { return 2 }
            return voice.language == "en-US" ? 1 : 0
        }
        return english.max { a, b in
            (qualityRank(a), localeRank(a)) < (qualityRank(b), localeRank(b))
        }
    }

    var isEnglishAvailable: Bool { englishVoice != nil }

    /// Speaks English text (a hadith's narrator line and translation) with the English voice, cutting
    /// off whatever was being spoken. One utterance: the English voices pace themselves, and the row
    /// highlight compares against the whole text. Silent on a device with no English voice.
    func speakEnglish(_ text: String, rate: Float = AVSpeechUtteranceDefaultSpeechRate) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if !voiceResolved {
            // Resolving: speak when the voices land (`then` fires only on that path, see `resolveVoice`).
            resolveVoice(then: { _ in ArabicSpeech.shared.speakEnglish(text, rate: rate) })
            return
        }
        guard let voice = englishVoice, !reentering else { return }
        reentering = true
        defer { reentering = false }

        Self.quietOtherAudio?()
        stop()
        currentText = text
        activateSession { [self] in
            let item = AVSpeechUtterance(string: text)
            item.voice = voice
            item.rate = rate
            utteranceOwners[item] = text
            synthesizer.speak(item)
        }
    }

    /// The voices that say what Arabic does not (`ForeignSound`), by language code. Resolved with the other two.
    @Published private var foreignVoices: [String: AVSpeechSynthesisVoice] = [:]

    nonisolated private static func bestForeignVoices() -> [String: AVSpeechSynthesisVoice] {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        return ForeignSound.languages.reduce(into: [:]) { found, language in
            found[language] = voices
                .filter { $0.language == language || $0.language.hasPrefix(language + "-") }
                .max { $0.quality.rawValue < $1.quality.rawValue }
        }
    }

    /// The voice that says `sound`, and the spelling to hand it: the first of its languages this device has.
    private func foreignVoice(for sound: ForeignSound) -> (voice: AVSpeechSynthesisVoice, text: String)? {
        for spelling in sound.spellings {
            if let voice = spelling.language == "en" ? englishVoice : foreignVoices[spelling.language] {
                return (voice, spelling.text)
            }
        }
        return nil
    }

    func canSay(_ sound: ForeignSound) -> Bool { foreignVoice(for: sound) != nil }

    /// Says a sound Arabic does not have, in the voice of a language that has it. `currentText` is the word as the
    /// page writes it, so its row lights like any other. Silent on a device with none of the voices.
    func speak(_ sound: ForeignSound, rate: Float = 0.35) {
        if !voiceResolved {
            resolveVoice(then: { _ in ArabicSpeech.shared.speak(sound, rate: rate) })
            return
        }
        guard let (voice, text) = foreignVoice(for: sound), !reentering else { return }
        reentering = true
        defer { reentering = false }

        Self.quietOtherAudio?()
        stop()
        currentText = sound.shown
        activateSession { [self] in
            let item = AVSpeechUtterance(string: text)
            item.voice = voice
            item.rate = rate
            utteranceOwners[item] = sound.shown
            synthesizer.speak(item)
        }
    }

    /// Resolved once and kept, and resolved OFF the main thread.
    ///
    /// `speechVoices()` is documented above as 5-30 ms, which is what it costs on a phone. On a Mac it
    /// is an XPC round trip into `TextToSpeech` that lands in `axUnsafeForcedSync` on a semaphore, and
    /// a 2026-09-28 hang report caught it holding the main thread for **22 seconds** (the app was
    /// frozen the whole time). So nothing on the main thread may wait for it.
    ///
    /// Returns the voice when one is already resolved; otherwise it returns nil and resolves in the
    /// background, calling `then` on main when it lands. A tap that arrives before the first
    /// resolution therefore speaks as soon as the voice is known instead of being dropped.
    ///
    /// `then` fires ONLY on the resolve-in-the-background path, never when the voice is already
    /// known. Callers treat it as "the voice landed late, start over", so firing it on the resolved
    /// path re-entered the caller on the same stack: `speak` -> `resolveVoice` -> `then` -> `speak`,
    /// recursing until the main thread hit its stack guard page. That crashed the app on any device
    /// WITH an Arabic voice, on every "listen" button in the app
    /// (2026-10-06, iPhone-2026-10-06-183452.ips, EXC_BAD_ACCESS on thread 0). There is nothing to
    /// wait for once `voiceResolved` is set, so the return value is the whole answer.
    @discardableResult
    private func resolveVoice(then: (@MainActor (AVSpeechSynthesisVoice?) -> Void)? = nil) -> AVSpeechSynthesisVoice? {
        if voiceResolved { return arabicVoice }
        // A resolution already in flight (the one `init` starts, or a voices-changed re-run): the tap
        // waits with the others and speaks when the voice lands. Until 2026-10-11 this returned nil
        // WITHOUT keeping `then`, so every Listen tap during the first enumeration (22 s on a Mac, see
        // above) did nothing, and the Reading Test's automatic prompt arrived silent.
        if voiceResolving {
            if let then { pendingVoiceContinuations.append(then) }
            return nil
        }
        voiceResolving = true
        if let then { pendingVoiceContinuations.append(then) }
        Self.voiceQueue.async {
            let resolved = Self.bestArabicVoice()
            let english = Self.bestEnglishVoice()
            let foreign = Self.bestForeignVoices()
            Task { @MainActor in
                let speech = ArabicSpeech.shared
                speech.arabicVoice = resolved
                speech.englishVoice = english
                speech.foreignVoices = foreign
                speech.voiceResolved = true
                speech.voiceResolving = false
                ArabicVoiceAvailability.shared.update(resolved != nil)
                // The system's voice list changed while this pass ran: one more pass before anything
                // speaks, so no continuation uses a voice the system has just withdrawn.
                if speech.voiceResolveAgain {
                    speech.voiceResolveAgain = false
                    speech.voiceResolved = false
                    speech.resolveVoice()
                    return
                }
                // Each fires AFTER `voiceResolved` is set, so a caller coming back through
                // `resolveVoice` gets the voice at once and never re-enters this path (the 10-06 recursion).
                let continuations = speech.pendingVoiceContinuations
                speech.pendingVoiceContinuations = []
                continuations.forEach { $0(resolved) }
            }
        }
        return nil
    }

    private var voiceResolved = false
    private var voiceResolving = false
    /// Taps that arrived while the voice was resolving (see `resolveVoice`), spoken when it lands.
    private var pendingVoiceContinuations: [@MainActor (AVSpeechSynthesisVoice?) -> Void] = [] {
        didSet { Self.hasWaitingTaps = !pendingVoiceContinuations.isEmpty }
    }
    /// The system's voice list changed mid-resolution: run one more pass before the continuations fire.
    private var voiceResolveAgain = false

    /// Set while `speak`/`speakAll` is on the stack, so a continuation that calls back in cannot
    /// start a second pass on top of the first. `resolveVoice` no longer fires `then` synchronously,
    /// which is the real fix for the 10-06 stack overflow; this is the structural backstop, so a
    /// future continuation added to this class cannot bring the crash back.
    private var reentering = false
    private var voicesObserver: NSObjectProtocol?

    /// The lane `speechVoices()` runs on, so the main thread never waits on the TextToSpeech XPC reply.
    private static let voiceQueue = DispatchQueue(label: "arabic.speech.voices", qos: .userInitiated)

    override private init() {
        super.init()
        synthesizer.delegate = self
        // Not resolved here: this initializer runs on the main thread (the `shared` singleton is first
        // touched from a view), and the enumeration is the 22-second hang above. The first `speak`
        // resolves it in the background and then speaks.
        resolveVoice()
        if #available(iOS 17.0, watchOS 10.0, *) {
            // `queue: nil` deliberately: a `queue: .main` observer runs the handler as an NSOperation on
            // main, which is exactly how the enumeration below froze the app. The handler only flips
            // flags, and `resolveVoice` hops to main itself for the write.
            voicesObserver = NotificationCenter.default.addObserver(
                forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: nil
            ) { _ in
                Task { @MainActor in
                    let speech = ArabicSpeech.shared
                    if speech.voiceResolving {
                        // Mid-pass: `resolveVoice` would return without re-resolving and leave the
                        // stale voice. The landing block runs the extra pass instead.
                        speech.voiceResolveAgain = true
                    } else {
                        speech.voiceResolved = false
                        speech.resolveVoice()
                    }
                }
            }
        }
    }

    /// The session is activated on a serial background lane: `setActive(true)` blocks 10-50 ms, and
    /// it ran on the main thread on every tap. `sessionActive` skips the trip while speech is live
    /// (`releaseSessionIfIdle` clears it). `then` runs on main once the session is up, or at once
    /// when it already is; a tap that arrives meanwhile supersedes an older continuation.
    private var sessionActive = false
    private var speakGeneration = 0
    /// `AudioSessionLane` (above), not a lane of its own: speech and recitation share one
    /// AVAudioSession, so their category changes and activations have to be ordered against each other
    /// too, not just against themselves.
    private static var sessionQueue: DispatchQueue { AudioSessionLane.queue }

    private func activateSession(then continuation: @escaping () -> Void) {
        #if os(iOS)
        if sessionActive { continuation(); return }
        speakGeneration += 1
        let generation = speakGeneration
        Self.sessionQueue.async {
            // .duckOthers so a recitation playing in the background dips rather than being stopped outright, and
            // .playback so this is still audible with the ringer switch flipped to silent.
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let speech = ArabicSpeech.shared
                    guard generation == speech.speakGeneration else {
                        // Called off while the session came up: it is handed back, unless another Listen is on its way.
                        if speech.currentText == nil { ArabicSpeech.handBackSession() }
                        return
                    }
                    speech.sessionActive = true
                    continuation()
                }
            }
        }
        #else
        continuation()
        #endif
    }

    var isAvailable: Bool { arabicVoice != nil }

    /// True when the only installed Arabic voice is the compact default - drives the one-line
    /// "download a better voice" hint on the dua/adhkar screens. Enhanced/Premium voices are a
    /// dramatic quality jump and most users don't know they exist.
    var onlyCompactVoiceAvailable: Bool {
        guard let arabicVoice else { return false }
        if #available(iOS 16.0, watchOS 9.0, *), arabicVoice.quality == .premium { return false }
        return arabicVoice.quality != .enhanced
    }

    private func utterance(for text: String, rate: Float) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = arabicVoice
        // Slower than conversational: this is being used to learn a sound, not to listen to a sentence.
        utterance.rate = rate
        return utterance
    }

    /// Which full row text each queued phrase-utterance belongs to. Long texts are split into
    /// breath-sized phrases (below), but the row highlight compares against the ROW's full text - the
    /// delegate resolves a phrase back to its owner through this. Cleared on stop and on queue drain
    /// (queued utterances removed by `stopSpeaking` fire no delegate callback).
    private var utteranceOwners: [AVSpeechUtterance: String] = [:]

    // MARK: TTS pronunciation normalization

    /// The system voice reads DISPLAY orthography, and a few Quranic writing conventions defeat it.
    /// This is applied to the SPOKEN string only - the display text and the row-highlight owner keep
    /// the original.
    /// - NFC canonical ordering: sources author shaddah/vowel marks in varying orders, and
    ///   non-canonical sequences are what made shaddahs sound wrong.
    /// - Alef wasla (`ٱ` U+0671, hamzatul wasl): the engine doesn't know the dedicated character -
    ///   a plain alef reads correctly.
    /// - Dagger alif (U+0670): ignored by the engine (رَحمَٰن read short) - spell the long vowel out
    ///   as a real alef, which IS its pronunciation.
    /// - Tatweel: decorative, occasionally spelled out loud.
    /// - Targeted respellings for words the voice mis-stresses even when well-formed.
    nonisolated private static func normalizedForSpeech(_ text: String) -> String {
        var s = text.precomposedStringWithCanonicalMapping
        s = s.replacingOccurrences(of: "\u{0671}", with: "\u{0627}")   // ٱ → ا
        s = s.replacingOccurrences(of: "\u{0670}", with: "\u{0627}")   // dagger alif → full alef
        s = s.replacingOccurrences(of: "\u{0640}", with: "")           // tatweel
        for (written, spoken) in Self.pronunciationFixes {
            s = s.replacingOccurrences(of: written.precomposedStringWithCanonicalMapping, with: spoken)
        }
        return s
    }

    /// Words the voice mangles even in canonical form, replaced with phonetic respellings that make it
    /// say them right. Matched AFTER the wasla/dagger folds above, so one plain-alef key covers every
    /// written variant. Tune here as more offenders are reported.
    nonisolated private static let pronunciationFixes: [(written: String, spoken: String)] = [
        // The vocative lafz al-jalalah: the compressed spelling's implicit long vowel gets dropped or
        // mis-stressed ("alla-huma"). The explicit long-alif respelling reads "Allaahumma".
        ("اللَّهُمَّ", "اَللَّاهُمَّ"),
    ]

    /// Breath-sized phrases, split on Arabic/Latin phrase punctuation. One giant utterance is most of
    /// why long duas sounded bad: the synthesizer flattens prosody across it and never pauses. Phrase
    /// utterances with a short post-utterance breath read far more naturally - and the diacritized
    /// Arabic the app already ships gives the voice its best shot at each one.
    /// Parentheses too: a narrator's aside in a dua row ("(أَوْ قَالَ: ...)", see
    /// `WordRange.parenthesizingAsides`) is read as its own breath, the way a reader would.
    private static let phraseSeparators = CharacterSet(charactersIn: "،؛.…!؟?\n·()")

    private static func phrases(of text: String) -> [String] {
        let parts = text.components(separatedBy: phraseSeparators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? [text] : parts
    }

    /// Enqueues one full text as its phrase utterances, all owned by `text` for highlight purposes.
    /// `trailingDelay` is the breath after the LAST phrase (the between-items gap in Listen All).
    /// The SPOKEN string is pronunciation-normalized; `text` (the display original) stays the owner.
    private func enqueue(_ text: String, rate: Float, trailingDelay: TimeInterval) {
        let phrases = Self.phrases(of: Self.normalizedForSpeech(text))
        for (index, phrase) in phrases.enumerated() {
            let item = utterance(for: phrase, rate: rate)
            item.postUtteranceDelay = index == phrases.count - 1 ? trailingDelay : 0.25
            utteranceOwners[item] = text
            synthesizer.speak(item)
        }
    }

    /// Speaks `text` in Arabic, cutting off whatever was already being spoken. Tapping through the marks quickly
    /// should say the mark you last tapped, not queue up a backlog of every one you passed.
    func speak(_ text: String, rate: Float = 0.35) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // The voice may not be resolved yet (it resolves off-main; see `resolveVoice`). Speak as soon
        // as it lands rather than dropping this tap. Still silent when the device has no Arabic voice.
        // `then` runs only when the voice resolves LATE (see `resolveVoice`), so this re-entry is
        // one extra call, not a cycle. `reentering` is the backstop that keeps it that way.
        guard resolveVoice(then: { voice in
            guard voice != nil else { return }
            ArabicSpeech.shared.speak(text, rate: rate)
        }) != nil else { return }
        guard !reentering else { return }
        reentering = true
        defer { reentering = false }

        Self.quietOtherAudio?()
        stop()
        currentText = text
        activateSession { [self] in
            enqueue(text, rate: rate, trailingDelay: 0)
        }
    }

    /// Speaks every text in order - the "Listen All" button on the adhkar and dua sections. The synthesizer
    /// queues utterances natively, so each item is its own phrase run with a longer breath between items.
    func speakAll(_ texts: [String], rate: Float = 0.4) {
        let cleaned = texts.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !cleaned.isEmpty else { return }
        guard resolveVoice(then: { voice in
            guard voice != nil else { return }
            ArabicSpeech.shared.speakAll(cleaned, rate: rate)
        }) != nil else { return }
        guard !reentering else { return }
        reentering = true
        defer { reentering = false }

        Self.quietOtherAudio?()
        stop()
        isSpeakingQueue = true
        currentText = cleaned.first
        activateSession { [self] in
            for text in cleaned {
                enqueue(text, rate: rate, trailingDelay: 0.7)
            }
        }
    }

    /// Says `text` a moment from now, unless `stop()` (or another `speak`, which stops first) comes before
    /// it. A question that says its word as it arrives waited a third of a second with nothing to call it
    /// off: leave the page inside that wait and the word was spoken over the next screen (2026-12-25).
    func speak(_ text: String, after delay: TimeInterval) {
        let asked = stops
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(0, delay) * 1_000_000_000))
            guard let self, self.stops == asked else { return }
            self.speak(text)
        }
    }

    /// How many times `stop()` has run, so a delayed `speak(_:after:)` can tell it was called off.
    private var stops = 0

    func stop() {
        stops &+= 1
        // A reading still waiting for the audio session is called off too (2026-12-26).
        speakGeneration &+= 1
        isSpeakingQueue = false
        currentText = nil
        utteranceOwners.removeAll()
        // On main, like every synthesizer call here: `isSpeaking` and `stopSpeaking` each hop to
        // TextToSpeech's thread and wait for it, and with that thread busy this held the main thread
        // for 28 s on the iPad stress walk (2026-10-13). Moving these onto a GCD lane made it WORSE
        // (TextToSpeech performs its own waits on the calling thread's run loop, which a GCD thread
        // does not have; the walks gained 12-second stalls). A fix needs a run-loop thread of its
        // own for the synthesizer; until then the wait stays, and stays rare (a busy voice thread).
        guard synthesizer.isSpeaking else { return }
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// The delegate's cue that the queue drained on its own (stop() already clears the flags for manual
    /// stops - its stopSpeaking lands here too, via didCancel, so the session release below covers both).
    fileprivate func refreshQueueState() {
        if !synthesizer.isSpeaking {
            isSpeakingQueue = false
            currentText = nil
            utteranceOwners.removeAll()
            releaseSessionIfIdle()
        }
    }

    /// Resolves a finished/started phrase back to the full row text it belongs to.
    fileprivate func ownerText(of utterance: AVSpeechUtterance) -> String {
        utteranceOwners[utterance] ?? utterance.speechString
    }

    fileprivate func forgetUtterance(_ utterance: AVSpeechUtterance) {
        utteranceOwners.removeValue(forKey: utterance)
    }

    /// App-installed probe: does long-form playback (the Quran player) still own the shared audio
    /// session when speech goes idle? A HOOK rather than a direct `QuranPlayer` reference so this file
    /// compiles in sibling apps without the Quran module (Al-Adhan, Al-Hadith). `QuranPlayer.init`
    /// installs it; nil (no player in this app, or player never started) means nobody owns the session
    /// and it simply deactivates. Installed once at player startup, read on the main thread.
    nonisolated(unsafe) static var recitationOwnsSession: (() -> Bool)? = nil

    /// Hands the ONE shared audio session back when speech ends. Without this, the `.duckOthers`
    /// activation outlived the speech: a single letter tap left every other app's audio ducked
    /// indefinitely, and the category stayed `.spokenAudio` underneath the Quran player's long-form
    /// playback session.
    private func releaseSessionIfIdle() {
        #if os(iOS)
        guard !synthesizer.isSpeaking else { return }
        sessionActive = false
        Self.handBackSession()
        #endif
    }

    #if os(iOS)
    /// What is sounding on the session right now besides speech and the recitation: the in-app adhan, a
    /// sound's preview. A dua read aloud that ended under the adhan switched the session off, and the adhan
    /// with it (2026-12-25).
    static var sessionHolders: Set<String> = []

    /// The end of anything short that took the session: speech, the in-app adhan, a sound's preview.
    static func handBackSession() {
        guard sessionHolders.isEmpty else { return }
        // The voice is reading: the session is its own. An adhan, a preview or a qiraah clip that ended
        // under it switched the session off and cut the reading short (2026-12-25). It gets its own
        // category back instead (the one that ended may have left another).
        if isAnythingSpoken {
            sessionQueue.async {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            }
            return
        }
        let recitationOwnsSession = Self.recitationOwnsSession?() == true
        // Both branches block briefly (`setCategory` as much as `setActive`), so both go off the main
        // thread - and onto the SAME serial lane as the activation above, so a release can never
        // overtake an activation still in flight and leave the session down under live speech.
        sessionQueue.async {
            if recitationOwnsSession {
                // This app's recitation still owns audio - restore its category rather than
                // deactivating the session out from under it.
                try? AVAudioSession.sharedInstance().setCategory(.playback)
            } else {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
    #endif

    /// The delegate's cue that the next queued utterance began - moves the highlight to it.
    fileprivate func markSpeaking(_ text: String) {
        if currentText != text {
            currentText = text
        }
    }
}

extension ArabicSpeech: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in
            // The OWNER text, not the phrase: rows highlight by comparing their full text.
            ArabicSpeech.shared.markSpeaking(ArabicSpeech.shared.ownerText(of: utterance))
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            ArabicSpeech.shared.forgetUtterance(utterance)
            ArabicSpeech.shared.refreshQueueState()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            ArabicSpeech.shared.forgetUtterance(utterance)
            ArabicSpeech.shared.refreshQueueState()
        }
    }
}

/// One-line hint shown on the dua/adhkar screens when only the compact (robotic) Arabic voice is
/// installed: the Enhanced/Premium voices are a dramatic quality jump, and almost nobody knows the
/// download exists. Renders nothing once a better voice is installed - or when no Arabic voice exists
/// at all (the Listen buttons are hidden then anyway).
struct SpeechQualityHint: View {
    @ObservedObject private var speech = ArabicSpeech.shared

    var body: some View {
        if speech.isAvailable, speech.onlyCompactVoiceAvailable {
            Label {
                Text("For a much better voice, download an Enhanced Arabic voice in Settings → Accessibility → Spoken Content → Voices → Arabic.")
            } icon: {
                Image(systemName: "waveform.badge.plus")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }
}

/// The "Listen All" pill for section headers: plays every Arabic text in the section in order, and turns
/// into a Stop button while the queue is speaking, counting where it is ("Stop 3/9"). Renders nothing
/// when the device has no Arabic voice. Drawn as a `ListenChipLabel`, the same family as each row's
/// Listen button.
struct ListenAllPill: View {
    @ObservedObject private var speech = ArabicSpeech.shared

    let texts: [String]

    var body: some View {
        if speech.isAvailable {
            let playing = speech.isSpeakingQueue
            ListenChipLabel(title: playing ? String(localized: "Stop") : String(localized: "Listen All"),
                            systemImage: playing ? "stop.fill" : "play.fill",
                            active: playing,
                            detail: playing ? progress : nil)
                // The watch's disc is 22 pt: the finger's room reaches past it.
                .padding(WatchMetric.pick(0, watch: 8))
                .contentShape(Rectangle())
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    if speech.isSpeakingQueue {
                        speech.stop()
                    } else {
                        speech.speakAll(texts)
                    }
                }
                .padding(WatchMetric.pick(0, watch: -8))
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(playing ? String(localized: "Stop listening") : String(localized: "Listen to every item in order"))
        }
    }

    /// "3/9": the item being read and the section's count, while the queue plays.
    private var progress: String? {
        guard let current = speech.currentText, let index = texts.firstIndex(of: current) else { return nil }
        return "\(index + 1)/\(texts.count)".localizedDigits
    }
}

/// The look of the Listen and Listen All buttons (Abu, 2026-11-24: "Make the listen and listen all
/// buttons look better"). They were a glass capsule with a wide gap between the speaker and the word,
/// each row's on a line of its own; now both are one family: a capsule tinted in the accent with the
/// glyph in its own disc, so they read as buttons and as the same kind of button. While speaking the
/// capsule deepens, the glyph turns to stop and a small waveform moves beside the word (still where
/// decorative animation is off). A content surface, not glass: it sits in a row, it does not float.
struct ListenChipLabel: View {
    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .caption) private var disc: CGFloat = 20

    let title: String
    let systemImage: String
    var active: Bool = false
    /// Small figures after the title ("3/9").
    var detail: String? = nil

    var body: some View {
        let accent = appearance.accent
        HStack(spacing: WatchMetric.pick(6, watch: 4)) {
            Image(systemName: systemImage)
                .font(.system(size: disc * 0.45, weight: .bold))
                .frame(width: disc, height: disc)
                .background(Circle().fill(accent.opacity(active ? 0.3 : 0.18)))
            // The glyph alone on the watch: a header there has no room for the word, which drew as "...".
            #if os(iOS)
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            #endif
            if let detail {
                Text(detail)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .opacity(0.75)
            }
            if active {
                SpeakingWave(animated: !appearance.reduceAnimations)
            }
        }
        .foregroundColor(accent)
        .padding(.leading, WatchMetric.pick(4, watch: 1))
        .padding(.trailing, WatchMetric.pick(11, watch: active ? 6 : 1))
        .padding(.vertical, WatchMetric.pick(4, watch: 1))
        .background(Capsule().fill(accent.opacity(active ? 0.2 : 0.1)))
        .overlay(Capsule().strokeBorder(accent.opacity(active ? 0.5 : 0.28), lineWidth: 1))
        .contentShape(Capsule())
        .animation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.2), value: active)
    }
}

/// The waveform beside a speaking chip's word: its bars light in turn (iOS 17 / watchOS 10 symbol
/// effect), a still glyph before that or where decorative animation is off.
private struct SpeakingWave: View {
    let animated: Bool

    var body: some View {
        let glyph = Image(systemName: "waveform").font(.caption2.weight(.semibold))
        if animated, #available(iOS 17.0, watchOS 10.0, *) {
            glyph.symbolEffect(.variableColor.iterative, options: .repeating)
        } else {
            glyph
        }
    }
}
