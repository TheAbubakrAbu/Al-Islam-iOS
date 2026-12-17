import AVFoundation
import Foundation

// The meaning read aloud (2026-12-15). Abu: "recitation: put a language picker at the top allowing us to change
// language". What exists is not a recitation in another language (the Quran is recited in Arabic) but a
// translation read out, one file an ayah, so the app calls it that: Translation Audio.
//
// - One voice a language: the sets that are complete. Sixty ayahs picked at random were asked of each on
//   2026-12-15 and all sixty were there. They are streamed, and kept by `PlaybackAudioCache` like any ayah.
// - How it plays is QuranPlayer's business (`ayahParts`): each ayah's recitation and then its meaning, or the
//   meaning alone, as ONE player item, so repeats, ranges, skips and Play From Ayah are what they always were.

/// A translation of the Quran read aloud.
struct TranslationVoice: Identifiable, Equatable {
    enum Host: Equatable {
        /// QuranEnc.com: a folder a translation, SSSAAA.mp3.
        case quranEnc
        /// AlQuran Cloud's CDN, at this bitrate: the ayah's number out of 6,236.
        case alQuranCloud(bitrate: Int)
        /// everyayah.com's translations folder, SSSAAA.mp3.
        case everyAyah
    }

    /// The source's own name for the set, and what `Settings.translationVoiceID` stores.
    let id: String
    let language: String
    /// Whose words are read.
    let translation: String
    /// Who reads them, where the source says.
    let reader: String?
    /// The text in `QuranTranslation.all` that this voice reads; nil where the app has none.
    let textID: String?
    let host: Host

    var languageInfo: QuranLanguage {
        QuranLanguage.named(language) ?? QuranLanguage(code: language, ownName: language, englishName: language)
    }

    /// "Urdu", and for English, which is not in the list of languages to read.
    var languageName: String { languageInfo.displayName }

    /// "Read by Shamshad Ali Khan" or, where the reader is not named, the translation alone.
    var detail: String {
        guard let reader else { return translation }
        return String(localized: "\(translation), read by \(reader)")
    }

    func url(surah: Int, ayah: Int) -> URL? {
        let name = String(format: "%03d%03d.mp3", surah, ayah)
        switch host {
        case .quranEnc:
            return URL(string: "https://d.quranenc.com/data/audio/\(id)/\(name)")
        case .everyAyah:
            return URL(string: "https://everyayah.com/data/translations/\(id)/\(name)")
        case .alQuranCloud(let bitrate):
            guard let index = QuranAyahIndex.index(surah: surah, ayah: ayah) else { return nil }
            return URL(string: "https://cdn.islamic.network/quran/audio/\(bitrate)/\(id)/\(index + 1).mp3")
        }
    }

    /// Whether `url` is an ayah of one of these sets: their servers are not the reciters'.
    static func reads(_ url: URL) -> Bool { all.contains { url.path.contains("/\($0.id)/") } }

    static func find(_ id: String) -> TranslationVoice? { id.isEmpty ? nil : all.first { $0.id == id } }

    /// The voice of the interface's language, offered first.
    static var suggested: TranslationVoice? {
        let code = AppLanguage.code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en"
        return all.first { $0.language == code }
    }

    /// English first, then in the order of the languages' English names.
    static let all: [TranslationVoice] = [
        .init(id: "en.walk", language: "en", translation: "Saheeh International", reader: "Ibrahim Walk",
              textID: nil, host: .alQuranCloud(bitrate: 192)),
        .init(id: "assamese_rafeeq", language: "as", translation: "Rafiqul Islam Habibur-Rahman", reader: nil,
              textID: "assamese_rafeeq", host: .quranEnc),
        .init(id: "azeri_musayev", language: "az", translation: "Alikhan Musayev", reader: nil,
              textID: "azeri_musayev", host: .quranEnc),
        .init(id: "besim_korkut_ajet_po_ajet", language: "bs", translation: "Besim Korkut", reader: nil,
              textID: "bs.korkut", host: .everyAyah),
        .init(id: "chinese_suliman", language: "zh", translation: "Ma Jian, reviewed by Muhammad Sulaiman", reader: nil,
              textID: "chinese_suliman", host: .quranEnc),
        .init(id: "dutch_center", language: "nl", translation: "Dutch Islamic Center", reader: nil,
              textID: "dutch_center", host: .quranEnc),
        .init(id: "french_rashid", language: "fr", translation: "Rachid Maach", reader: nil,
              textID: "french_rashid", host: .quranEnc),
        .init(id: "kk.khalifahaltai-audio", language: "kk", translation: "Khalifa Altai", reader: nil,
              textID: nil, host: .alQuranCloud(bitrate: 128)),
        .init(id: "persian_ih", language: "fa", translation: "Rowwad Translation Center", reader: nil,
              textID: "persian_ih", host: .quranEnc),
        .init(id: "portuguese_nasr", language: "pt", translation: "Helmi Nasr", reader: nil,
              textID: "portuguese_nasr", host: .quranEnc),
        .init(id: "ru.kuliev-audio", language: "ru", translation: "Elmir Kuliev", reader: nil,
              textID: "ru.kuliev", host: .alQuranCloud(bitrate: 128)),
        .init(id: "sinhalese_mahir", language: "si", translation: "Rowwad Translation Center", reader: nil,
              textID: "sinhalese_mahir", host: .quranEnc),
        .init(id: "somali_yacob", language: "so", translation: "Abdullah Hasan Yaqub", reader: nil,
              textID: "somali_yacob", host: .quranEnc),
        .init(id: "tagalog_rwwad", language: "tl", translation: "Rowwad Translation Center", reader: nil,
              textID: "tagalog_rwwad", host: .quranEnc),
        .init(id: "tamil_omar_brief", language: "ta", translation: "Omar Sharif (abridged)", reader: nil,
              textID: "tamil_omar_brief", host: .quranEnc),
        .init(id: "tr.vakfi-audio", language: "tr", translation: "Diyanet Vakfi", reader: nil,
              textID: "tr.vakfi", host: .alQuranCloud(bitrate: 128)),
        .init(id: "ur.khan", language: "ur", translation: "Fateh Muhammad Jalandhry", reader: "Shamshad Ali Khan",
              textID: "ur.jalandhry", host: .alQuranCloud(bitrate: 64)),
        .init(id: "uz.sodik-audio", language: "uz", translation: "Muhammad Sodik Muhammad Yusuf", reader: nil,
              textID: "uz.sodik", host: .alQuranCloud(bitrate: 128)),
        .init(id: "vietnamese_rwwad", language: "vi", translation: "Rowwad Translation Center", reader: nil,
              textID: "vietnamese_rwwad", host: .quranEnc),
    ]
}

/// Several audio files on disk played as one item, in order, with a short pause between them.
enum JoinedAudio {
    /// The files a joined asset is made of; none for any other asset.
    static func files(of asset: AVAsset) -> [URL] {
        (asset as? AVComposition)?.tracks.flatMap { $0.segments.compactMap(\.sourceURL) } ?? []
    }

    /// A stretch of one local file; nil `window` is all of it.
    struct Part {
        let file: URL
        var window: (fromMs: Int, toMs: Int)? = nil
    }

    /// The breath between a recitation and its meaning.
    static let pause = CMTime(seconds: 0.4, preferredTimescale: 44_100)

    /// The parts as one asset, and where each begins; nil when a file will not open (`broken` names it, so the
    /// caller can drop a bad copy).
    ///
    /// A track a part, never one track for all: the files come from different hosts at different rates (a 44.1 kHz
    /// recitation, a 22 kHz voice). Lengths are read from the files themselves, frame by frame: an mp3 without an
    /// index is otherwise guessed at from its bitrate, and a wrong guess cuts the last word.
    static func compose(_ parts: [Part], broken: inout URL?) -> (asset: AVMutableComposition, starts: [CMTime])? {
        let joined = AVMutableComposition()
        var starts: [CMTime] = []
        var at = CMTime.zero
        for part in parts {
            let range: CMTimeRange
            if let window = part.window {
                range = CMTimeRange(start: CMTime(value: CMTimeValue(window.fromMs), timescale: 1000),
                                    end: CMTime(value: CMTimeValue(window.toMs), timescale: 1000))
            } else if let file = try? AVAudioFile(forReading: part.file), file.length > 0 {
                range = CMTimeRange(start: .zero, duration: CMTime(value: file.length,
                                                                   timescale: CMTimeScale(file.processingFormat.sampleRate)))
            } else {
                broken = part.file
                return nil
            }
            let source = AVMutableComposition()
            let asset = part.window == nil
                ? AVURLAsset(url: part.file, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
                : AyahTimingStore.segmentAsset(part.file)
            guard (try? source.insertTimeRange(range, of: asset, at: .zero)) != nil,
                  let audio = source.tracks.first(where: { $0.mediaType == .audio }),
                  let track = joined.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
                  (try? track.insertTimeRange(audio.timeRange, of: audio, at: at)) != nil else {
                broken = part.file
                return nil
            }
            starts.append(at)
            at = at + audio.timeRange.duration + pause
        }
        return (joined, starts)
    }
}
