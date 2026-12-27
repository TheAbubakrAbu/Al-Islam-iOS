#if os(iOS)
import SwiftUI

// The Journal: a shelf of notebooks for what you learn, not a feelings log.
//
// Entries come in kinds (a note, lecture notes, a khutbah, a class, a study session, a reflection,
// a dua), carry tags, can be favorites, and hold attachments carried in from the rest of the app (an
// ayah, a bookmarked hadith, a dua) as snapshots, so an entry still reads whole years later. The
// notes left on bookmarked ayahs and hadiths appear in the same timeline, since they are journal
// entries the reader wrote in the margin. A daily prompt gives the pen something to start on.
// Ported from Tilawa's journal (Jamil Hammoudeh, with permission).

// MARK: - Model

enum JournalKind: String, Codable, CaseIterable, Identifiable {
    case note, lecture, khutbah, classNotes = "class", study, reflection, dua

    var id: String { rawValue }

    var title: String {
        switch self {
        case .note: return String(localized: "Note")
        case .lecture: return String(localized: "Lecture")
        case .khutbah: return String(localized: "KhuTbah")
        case .classNotes: return String(localized: "Class")
        case .study: return String(localized: "Study")
        case .reflection: return String(localized: "Reflection")
        case .dua: return String(localized: "Dua")
        }
    }

    var symbol: String {
        switch self {
        case .note: return "note.text"
        case .lecture: return "person.wave.2"
        case .khutbah: return "building.columns"
        case .classNotes: return "graduationcap"
        case .study: return "book"
        case .reflection: return "sparkles"
        case .dua: return NewerSymbol.named("hands.and.sparkles")
        }
    }

    var placeholder: String {
        switch self {
        case .note: return String(localized: "Write it down before it slips away...")
        case .lecture: return String(localized: "What was said, and what you want to keep from it...")
        case .khutbah: return String(localized: "What the khuTbah argued, and what to act on...")
        case .classNotes: return String(localized: "What was taught, the evidences, your questions...")
        case .study: return String(localized: "What you studied today, and what it opened up...")
        case .reflection: return String(localized: "What stayed with you, and why...")
        case .dua: return String(localized: "What you are asking Allah for...")
        }
    }

    /// The headline of an entry with nothing to take one from.
    var untitled: String {
        switch self {
        case .note: return String(localized: "Untitled note")
        case .lecture: return String(localized: "Untitled lecture")
        case .khutbah: return String(localized: "Untitled khuTbah")
        case .classNotes: return String(localized: "Untitled class")
        case .study: return String(localized: "Untitled study")
        case .reflection: return String(localized: "Untitled reflection")
        case .dua: return String(localized: "Untitled dua")
        }
    }

    /// The kinds that record who spoke and where.
    var isTalk: Bool { self == .lecture || self == .khutbah || self == .classNotes }

    /// Starter headings for a fresh entry of this kind; scaffolding, never counted as writing.
    var template: String? {
        switch self {
        case .khutbah:
            return String(localized: "## First khuTbah\n\n## Second khuTbah\n\n## Action points\n- ")
        case .lecture, .classNotes:
            return String(localized: "## Key points\n- \n\n## Evidences\n\n## Questions\n- ")
        case .study:
            return String(localized: "## Passage\n\n## Benefits\n- ")
        default:
            return nil
        }
    }
}

enum JournalAttachmentKind: String, Codable {
    case ayah, hadith, dua, name
}

/// A snapshot of something carried in from the rest of the app: enough to read the entry whole
/// without the source, plus the reference to open it.
struct JournalAttachment: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    let kind: JournalAttachmentKind
    /// "2:255", "bukhari:1", a dua id, a name number.
    let refID: String
    let title: String
    var subtitle: String = ""
    var arabic: String = ""
    var body: String = ""
    var source: String = ""
}

/// Lenient decoding for the journal's two types: a field one build adds (or another drops) takes its
/// default instead of failing the entry. An unknown kind reads as a note.
extension JournalAttachment {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = try container.decode(JournalAttachmentKind.self, forKey: .kind)
        refID = try container.decodeIfPresent(String.self, forKey: .refID) ?? ""
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        arabic = try container.decodeIfPresent(String.self, forKey: .arabic) ?? ""
        body = try container.decodeIfPresent(String.self, forKey: .body) ?? ""
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? ""
    }
}

extension JournalEntry {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = (try? container.decodeIfPresent(JournalKind.self, forKey: .kind)) ?? .note
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        speaker = try container.decodeIfPresent(String.self, forKey: .speaker) ?? ""
        place = try container.decodeIfPresent(String.self, forKey: .place) ?? ""
        // An attachment this build cannot read goes; the entry and its writing stay.
        attachments = ((try? container.decodeIfPresent([UserDataRescue.Lossy<JournalAttachment>].self, forKey: .attachments)) ?? nil)?
            .compactMap(\.value) ?? []
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
    }
}

struct JournalEntry: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var kind: JournalKind = .note
    var title: String = ""
    var text: String = ""
    var tags: [String] = []
    var speaker: String = ""
    var place: String = ""
    var attachments: [JournalAttachment] = []
    /// A favorite, in every word the reader sees; "pinned" is the name it was stored under before 2026-12-19.
    var pinned: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    /// Nothing written, named, tagged or attached: a template's headings alone do not count.
    var isEmpty: Bool {
        let body = text
        let template = kind.template ?? ""
        return title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || body.trimmingCharacters(in: .whitespacesAndNewlines) == template.trimmingCharacters(in: .whitespacesAndNewlines))
            && attachments.isEmpty && tags.isEmpty
            && speaker.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The first line of the writing, for rows without a title.
    var headline: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty { return trimmedTitle }
        let firstLine = text.split(whereSeparator: { $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("## ") && $0 != "-" }
        if let firstLine { return String(firstLine.prefix(80)) }
        if let attachment = attachments.first { return attachment.title.localizedDisplay }
        return kind.untitled
    }

    var searchKey: String {
        IslamArticles.fold(([title, text, speaker, place] + tags + attachments.flatMap { [$0.title, $0.body, $0.subtitle] }).joined(separator: " "))
    }
}

/// A tag as the user typed it, folded the way they are compared ("#Fiqh " and "fiqh" are one tag).
func journalNormalizeTag(_ raw: String) -> String {
    raw.trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        .lowercased()
        .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
}

// MARK: - Store

/// The entries, kept as one JSON file in Documents (a journal must survive an app update and a
/// backup, and Documents is what a backup carries).
@MainActor
final class JournalStore: ObservableObject {
    static let shared = JournalStore()

    @Published private(set) var entries: [JournalEntry] = []

    private static var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return documents.appendingPathComponent("journal.json")
    }

    private var storageObserver: StoredContentObserver?

    /// The journal file's writes, in order (see `ActivityLog.ioQueue`): a restore waits here for a
    /// save already on its way, so it can never land on top of the restored file.
    private static let ioQueue = DispatchQueue(label: "JournalStore.io", qos: .utility)

    private init() {
        ObjectPublishCounter.attach(self, label: "JournalStore")
        load()
        storageObserver = StoredContentObserver(
            flush: { JournalStore.ioQueue.sync {} },
            reload: { JournalStore.shared.reloadFromStorage() }
        )
        #if DEBUG
        // "-journalSeed": two sample entries when the journal is empty, for screenshots.
        if entries.isEmpty, ProcessInfo.processInfo.arguments.contains("-journalSeed") {
            seedSamples()
        }
        #endif
    }

    /// Newest first; favorites first of all.
    var ordered: [JournalEntry] {
        entries.sorted { a, b in
            if a.pinned != b.pinned { return a.pinned }
            return a.createdAt > b.createdAt
        }
    }

    /// Every tag by use, most used first; rebuilt after a save (it sorted on every read before).
    private var tagsCache: [String]?
    var tags: [String] {
        if let tagsCache { return tagsCache }
        var counts: [String: Int] = [:]
        for entry in entries { for tag in entry.tags { counts[tag, default: 0] += 1 } }
        let sorted = counts.sorted { a, b in a.value != b.value ? a.value > b.value : a.key < b.key }.map(\.key)
        tagsCache = sorted
        return sorted
    }

    var speakers: [String] {
        Array(Set(entries.map(\.speaker).filter { !$0.isEmpty })).sorted()
    }

    func entry(id: String) -> JournalEntry? {
        entries.first { $0.id == id }
    }

    /// Adds or replaces; an emptied entry is dropped rather than kept as a blank row.
    func save(_ entry: JournalEntry) {
        var entry = entry
        entry.updatedAt = Date()
        entry.tags = Array(NSOrderedSet(array: entry.tags.map(journalNormalizeTag).filter { !$0.isEmpty })) as? [String] ?? []
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            if entry.isEmpty {
                entries.remove(at: index)
            } else {
                entries[index] = entry
            }
        } else if !entry.isEmpty {
            entries.append(entry)
        }
        persist()
    }

    func remove(id: String) {
        entries.removeAll { $0.id == id }
        persist()
    }

    func togglePin(id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].pinned.toggle()
        persist()
    }

    /// The whole journal as one text, for sharing or keeping outside the app. A pure function of
    /// the entries, so the share menu can run it detached and present when it is done.
    func exportText() -> String { Self.exportText(entries: entries) }

    nonisolated static func exportText(entries: [JournalEntry]) -> String {
        let ordered = entries.sorted { a, b in
            if a.pinned != b.pinned { return a.pinned }
            return a.createdAt > b.createdAt
        }
        var out = "# " + String(localized: "Islamic Journal") + "\n\n"
        let formatter = DateFormatter()
        formatter.locale = ClockFormat.locale
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        for entry in ordered {
            out += "## \(entry.headline)\n"
            out += "\(entry.kind.title) · \(formatter.string(from: entry.createdAt))"
            if !entry.speaker.isEmpty { out += " · \(entry.speaker)" }
            if !entry.place.isEmpty { out += " · \(entry.place)" }
            if !entry.tags.isEmpty { out += " · " + entry.tags.map { "#" + $0 }.joined(separator: " ") }
            out += "\n\n"
            if !entry.text.isEmpty { out += entry.text + "\n\n" }
            for attachment in entry.attachments {
                out += "> \(attachment.title.localizedDisplay)"
                if !attachment.arabic.isEmpty { out += "\n> \(attachment.arabic)" }
                if !attachment.body.isEmpty { out += "\n> \(attachment.body)" }
                if !attachment.source.isEmpty { out += "\n> (\(attachment.source))" }
                out += "\n\n"
            }
        }
        return out
    }

    /// Encodes and writes a snapshot off the main thread, atomically (the reflections store's rule);
    /// the tag cache goes with every change.
    private func persist() {
        tagsCache = nil
        let snapshot = entries
        let url = Self.fileURL
        Self.ioQueue.async {
            do {
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: url, options: .atomic)
            } catch {
                NSLog("Journal save failed: %@", "\(error)")
            }
        }
    }

    /// A journal this build cannot read is never overwritten: an entry that does not decode is
    /// dropped (the file copied aside first), and a file that does not decode at all is moved aside
    /// (`UserDataRescue`). A failed decode used to leave the journal empty, and the next edit wrote
    /// the empty journal over the reader's file.
    private func load() {
        guard let saved = UserDataRescue.loadList(JournalEntry.self, file: Self.fileURL) else { return }
        entries = saved
    }

    // MARK: The entry being written

    /// The editor's writing, kept on this device while the app is out of sight (2026-12-25). Notes taken
    /// through a khutbah sit in the editor, unsaved, for half an hour with the phone locked, and iOS may
    /// end an app nobody is looking at: the whole entry went with it. The editor leaves its entry here as
    /// the app leaves the screen, the journal opens it again the next time it is visited, and a Save or
    /// a Discard removes it. Not in Documents: it is no part of the journal, or of a backup.
    private static var draftURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("journal-draft.json")
    }

    /// Written at once, not queued: the app may be suspended a moment after it leaves the screen.
    func keepDraft(_ entry: JournalEntry) {
        guard let url = Self.draftURL, let data = try? JSONEncoder().encode(entry) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// Forgets the kept entry when it is this one. There is one slot, and until 2026-12-26 any editor
    /// that closed emptied it: an entry opened in the half second before the kept writing was offered
    /// deleted that writing by being closed.
    /// With no id, whatever is kept goes (the journal was erased).
    func dropDraft(of id: JournalEntry.ID? = nil) {
        guard let url = Self.draftURL, FileManager.default.fileExists(atPath: url.path) else { return }
        if let id, let kept = draft(), kept.id != id { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// The entry left unsaved when the app was ended, if there is one.
    func draft() -> JournalEntry? {
        guard let url = Self.draftURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(JournalEntry.self, from: data)
    }

    /// The file changed underneath this object (a restore): read it again. Every edit here writes
    /// the WHOLE journal, so a stale copy kept past a restore would replace it with the next pin.
    private func reloadFromStorage() {
        Self.ioQueue.sync {}
        tagsCache = nil
        entries = UserDataRescue.loadList(JournalEntry.self, file: Self.fileURL) ?? []
        // A journal erased (a reset) takes the entry being written with it.
        if entries.isEmpty { dropDraft() }
    }

    #if DEBUG
    private func seedSamples() {
        var khutbah = JournalEntry(kind: .khutbah, title: "Gratitude in hardship")
        khutbah.text = "## First khuṭbah\nThe khaṭīb built the whole khuṭbah on 14:7: gratitude is not a reaction to ease but the cause of increase.\n\n## Second khuṭbah\nThree practical ways to thank Allah with the limbs, not only the tongue.\n\n## Action points\n- Say al-ḥamdu li-llāh out loud after every prayer this week\n- Write down three blessings before sleeping"
        khutbah.tags = ["gratitude", "khutbah"]
        khutbah.speaker = "Sh. Yāsir"
        khutbah.place = "Masjid an-Nūr"
        khutbah.attachments = [JournalAttachment(kind: .ayah, refID: "14:7", title: "Ibrāhīm 14:7",
                                                 source: "Saheeh International")]
        khutbah.pinned = true
        khutbah.createdAt = Date().addingTimeInterval(-86_400 * 2)
        var study = JournalEntry(kind: .study, title: "Āyat al-Kursī word by word")
        study.text = "## Passage\nAl-Baqarah 2:255, with the morphology cards.\n\n## Benefits\n- Al-Ḥayy al-Qayyūm: the two names every other name returns to\n- lā taʾkhudhuhū sinatun wa-lā nawm: the order matters, drowsiness before sleep"
        study.tags = ["quran", "names-of-allah"]
        study.createdAt = Date().addingTimeInterval(-3_600 * 5)
        entries = [khutbah, study]
        persist()
    }
    #endif
}

/// Where the journal is kept, in a sentence that is true either way: on the device only, or in the
/// user's iCloud Backup profile as well (Docs/Engineering/iCloud Sync Guide.md, decision 7).
@MainActor
private var journalKeepingLine: String {
    #if HAS_ICLOUD_BACKUP
    if CloudBackupManager.shared.isEnabled {
        return String(localized: "Your journal is kept on this device and in your iCloud Backup profile (Settings, iCloud Backup). Export it as text any time from the menu.")
    }
    return String(localized: "Your journal stays on this device (it is in the app's Documents, so an iCloud or iTunes backup carries it, and iCloud Backup in Settings can keep it too). Export it as text any time from the menu.")
    #else
    // A companion app has no iCloud Backup of its own (HAS_ICLOUD_BACKUP is Al-Islam's).
    return String(localized: "Your journal stays on this device (it is in the app's Documents, so an iCloud or iTunes backup carries it). Export it as text any time from the menu.")
    #endif
}

// MARK: - Prompts

enum JournalPrompts {
    static let all: [String] = [
        String(localized: "What is one benefit from this week's khuTbah worth keeping?"),
        String(localized: "Which ayah did you sit with today, and what did it open?"),
        String(localized: "What did you learn recently that you do not want to forget?"),
        String(localized: "Write down one evidence you heard, and where it is from."),
        String(localized: "What would you teach someone else from your last class?"),
        String(localized: "Which word in the Quran surprised you this week?"),
        String(localized: "What are you asking Allah for today?"),
        String(localized: "What is one question you want to ask a person of knowledge?"),
        String(localized: "Which name of Allah did you lean on today?"),
        String(localized: "What did a hadith you read this week ask of you?"),
    ]

    /// The day's prompt (rotates daily, on the same boundary as every other "of the day" surface:
    /// Fajr by default, see `DailyRollover`); `step` moves to the next one. Main thread only.
    static func prompt(step: Int = 0) -> String {
        let day = Settings.shared.dailyDayIndex()
        let index = ((day + step) % all.count + all.count) % all.count
        return all[index]
    }
}

// MARK: - The margin notes (ayah and hadith bookmark notes) in the timeline

/// A note the reader left on a bookmarked ayah or hadith, read straight from the bookmark records.
struct JournalMarginNote: Identifiable {
    enum Source { case ayah(surah: Int, ayah: Int), hadith(slug: String, idInBook: Int) }
    let id: String
    let source: Source
    let title: String
    let text: String
    let preview: String
}

// MARK: - Screens

struct JournalView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var store = JournalStore.shared
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    #endif

    enum Filter: Hashable {
        case all, pinned, kind(JournalKind), tag(String), marginNotes
    }

    @State private var searchText = ""
    @State private var filter: Filter = .all
    @State private var promptStep = 0
    /// The day's prompt is worked out in the body: it turns with the day.
    @ObservedObject private var dailyTurn = DailyTurn.shared
    @State private var editing: JournalEntry?
    @State private var showExport = false
    @State private var confirmDelete: JournalEntry?

    private var accent: Color { settings.accentColor.color }

    /// Nothing to picture before the first entry.
    private var showsPictures: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-journalYear") { return true }
        #endif
        return !store.entries.isEmpty
    }

    private var notedSurahs: [Int] {
        shown.notes.compactMap { if case .ayah(let surah, _) = $0.source { return surah } else { return nil } }
    }

    /// What the timeline shows for the settled query, filter, entries and margin notes. Derived by
    /// `refreshShown()` (at once for a filter or store change, 150 ms after a keystroke) into state,
    /// never in the body, which used to fold every entry and both bookmark lists twice per evaluation
    /// and allocate a formatter per group.
    private struct Shown {
        var groups: [(title: String, entries: [JournalEntry])] = []
        var notes: [JournalMarginNote] = []
        var notesCount = 0
        /// The filter chips' counts, from one pass over the entries.
        var kindCounts: [JournalKind: Int] = [:]
        var pinnedCount = 0
        var tagCounts: [(tag: String, count: Int)] = []
    }
    @State private var shown = Shown()
    @State private var refreshTask: Task<Void, Never>?
    /// Each entry's and note's words folded for search, kept until those words change (2026-12-26: every pause in
    /// typing folded the whole journal again).
    private static var foldedKeys: [String: (source: String, key: String)] = [:]
    private static func foldedKey(_ id: String, _ source: String, _ fold: () -> String) -> String {
        if let kept = foldedKeys[id], kept.source == source { return kept.key }
        let key = fold()
        foldedKeys[id] = (source, key)
        return key
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        // The zone the phone is in now, not the one this was first used in: after a flight east with the
        // app still open, older entries sat under the day before (2026-12-26).
        formatter.timeZone = .autoupdatingCurrent
        // English keeps its own order ("SUNDAY, 25 OCTOBER 2026"); other languages take theirs.
        if AppLanguage.code.hasPrefix("en") {
            formatter.dateFormat = "EEEE, d MMMM yyyy"
        } else {
            formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
        }
        return formatter
    }()

    private var query: String { IslamArticles.fold(searchText.trimmingCharacters(in: .whitespacesAndNewlines)) }

    /// The notes the reader left on bookmarked ayahs and hadiths, read from the bookmark records.
    private func marginNotes() -> [JournalMarginNote] {
        var notes: [JournalMarginNote] = []
        #if HAS_QURAN
        for bookmark in settings.bookmarkedAyahs {
            guard let note = bookmark.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else { continue }
            let name = quranData.surah(bookmark.surah)?.nameTransliteration ?? String(localized: "Surah \(bookmark.surah)")
            // The meaning of the words noted, whichever number the riwayah on screen gives them.
            let hafs = QiraahComparison.hafsSpan(forReader: bookmark.ayah, surahID: bookmark.surah).lowerBound
            let preview = quranData.ayah(surah: bookmark.surah, ayah: hafs)
                .map { settings.oneMeaning(of: $0, surah: bookmark.surah).text } ?? ""
            notes.append(JournalMarginNote(id: "ayah-\(bookmark.surah)-\(bookmark.ayah)",
                                           source: .ayah(surah: bookmark.surah, ayah: bookmark.ayah),
                                           title: "\(name) \(bookmark.surah):\(bookmark.ayah)", text: note, preview: preview))
        }
        #endif
        #if HAS_HADITH
        for bookmark in HadithUserData.shared.bookmarks {
            guard let note = bookmark.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else { continue }
            notes.append(JournalMarginNote(id: "hadith-\(bookmark.slug)-\(bookmark.idInBook)",
                                           source: .hadith(slug: bookmark.slug, idInBook: bookmark.idInBook),
                                           title: bookmark.reference, text: note,
                                           preview: bookmark.englishPreview ?? bookmark.preview))
        }
        #endif
        return notes
    }

    private func refreshShown() {
        let terms = query.split(separator: " ").map(String.init)
        let allNotes = marginNotes()

        // The last entry of a kind, a tag or the favorites takes its chip with it: back to All, or the list
        // stayed empty with nothing lit to say why.
        let isGone: Bool
        switch filter {
        case .all: isGone = false
        case .marginNotes: isGone = allNotes.isEmpty
        case .pinned: isGone = !store.entries.contains(where: \.pinned)
        case .kind(let kind): isGone = !store.entries.contains { $0.kind == kind }
        case .tag(let tag): isGone = !store.entries.contains { $0.tags.contains(tag) }
        }
        if isGone {
            filter = .all   // Its `onChange` comes back here.
            return
        }

        var list = store.ordered
        switch filter {
        case .all, .marginNotes: break
        case .pinned: list = list.filter(\.pinned)
        case .kind(let kind): list = list.filter { $0.kind == kind }
        case .tag(let tag): list = list.filter { $0.tags.contains(tag) }
        }
        if filter == .marginNotes { list = [] }
        if !terms.isEmpty {
            list = list.filter { entry in
                let key = Self.foldedKey(entry.id, "\(entry.updatedAt.timeIntervalSinceReferenceDate)") { entry.searchKey }
                return terms.allSatisfy { key.contains($0) }
            }
        }

        var notes: [JournalMarginNote] = []
        if filter == .all || filter == .marginNotes {
            notes = terms.isEmpty ? allNotes : allNotes.filter { note in
                let words = note.title + " " + note.text + " " + note.preview
                let key = Self.foldedKey(note.id, words) { IslamArticles.fold(words) }
                return terms.allSatisfy { key.contains($0) }
            }
        }
        var next = Shown(groups: Self.dayGroups(of: list, filter: filter), notes: notes, notesCount: allNotes.count)
        var tagCounts: [String: Int] = [:]
        for entry in store.entries {
            next.kindCounts[entry.kind, default: 0] += 1
            if entry.pinned { next.pinnedCount += 1 }
            for tag in entry.tags { tagCounts[tag, default: 0] += 1 }
        }
        next.tagCounts = store.tags.prefix(12).map { ($0, tagCounts[$0] ?? 0) }
        shown = next
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            refreshShown()
        }
    }

    /// Entries grouped by calendar day, newest day first; favorites sit in their own group.
    private static func dayGroups(of entries: [JournalEntry], filter: Filter) -> [(title: String, entries: [JournalEntry])] {
        let pinned = entries.filter(\.pinned)
        let rest = entries.filter { !$0.pinned }
        var groups: [(String, [JournalEntry])] = []
        if !pinned.isEmpty, filter != .pinned { groups.append((String(localized: "FAVORITES"), pinned)) }
        let calendar = Calendar.current
        var byDay: [(Date, [JournalEntry])] = []
        for entry in (filter == .pinned ? entries : rest) {
            let day = calendar.startOfDay(for: entry.createdAt)
            if let index = byDay.firstIndex(where: { $0.0 == day }) {
                byDay[index].1.append(entry)
            } else {
                byDay.append((day, [entry]))
            }
        }
        for (day, list) in byDay {
            let title: String
            if calendar.isDateInToday(day) { title = String(localized: "TODAY") }
            else if calendar.isDateInYesterday(day) { title = String(localized: "YESTERDAY") }
            else { title = dayFormatter.string(from: day).localizedUppercase }
            groups.append((title, list))
        }
        return groups
    }

    var body: some View {
        let _ = RenderCounter.hit("JournalView")
        List {
            Group {
                if query.isEmpty {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: String(localized: "YOUR ISLAMIC JOURNAL"),
                        systemImage: "square.and.pencil",
                        headline: String(localized: "My Lord, increase me in knowledge."),
                        source: String(localized: "Quran 20:114"),
                        message: String(localized: "Notes from khutbahs, classes and your own reading, with every note you leave on an ayah or a hadith gathered beside them."),
                        stats: [
                            ResourceHeroStat(store.entries.count.formatted(), store.entries.count == 1 ? String(localized: "entry") : String(localized: "entries")),
                            ResourceHeroStat(shown.notesCount.formatted(), shown.notesCount == 1 ? String(localized: "margin note") : String(localized: "margin notes")),
                        ]
                    ) {
                        JournalDaysArt(dates: store.entries.map(\.createdAt))
                    }.folding(.message))
                    writeSection
                    if showsPictures {
                        InPicturesSection {
                            NavigationLink(destination: LazyDestination { JournalPicturesView(notedSurahs: notedSurahs) }) {
                                PictureDoorLabel(title: String(localized: "Your Journal in Pictures"),
                                                 caption: String(localized: "Your entries on a shelf, your year of writing, and what you write about")) {
                                    JournalShelfPlate()
                                }
                            }
                        }
                    }
                }

                filterSection

                let groups = shown.groups
                ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                    // Favorites, then a section per day (Design Grammar section 9: every header on a
                    // resource carries a symbol, and a count where it lists things you open).
                    let pinned = group.title == String(localized: "FAVORITES")
                    Section(header: ResourceSectionHeader(group.title, count: group.entries.count,
                                                          icon: pinned ? "star.fill" : "calendar", accentTitle: pinned)) {
                        ForEach(group.entries) { entry in
                            NavigationLink(destination: LazyDestination { JournalEntryView(entryID: entry.id) }) {
                                entryRow(entry)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) { confirmDelete = entry } label: { Label("Delete", systemImage: "trash") }
                                Button { store.togglePin(id: entry.id) } label: {
                                    Label(entry.pinned ? String(localized: "Unfavorite") : String(localized: "Favorite"), systemImage: entry.pinned ? "star.fill" : "star")
                                }
                                .tint(accent)
                            }
                        }
                    }
                }

                let notes = shown.notes
                if !notes.isEmpty {
                    Section(header: ResourceSectionHeader(String(localized: "NOTES ON AYAHS AND HADITHS"), count: notes.count,
                                                          icon: "text.quote")) {
                        ForEach(notes) { note in
                            marginNoteRow(note)
                        }
                    }
                }

                if groups.isEmpty, notes.isEmpty {
                    Section {
                        EmptyStateView(
                            message: Text(query.isEmpty
                                          ? String(localized: "Write what you learn: a khuTbah, a class, an ayah you sat with. Notes you leave on bookmarked ayahs and hadiths show up here too.")
                                          : String(localized: "Try another word, or clear the filter.")),
                            symbol: query.isEmpty ? "square.and.pencil" : "magnifyingglass",
                            title: Text(query.isEmpty ? String(localized: "Nothing written yet") : String(localized: "Nothing here matches that yet.")))
                    }
                }

                if query.isEmpty, !store.entries.isEmpty {
                    Section(footer:
                        Text(journalKeepingLine)
                    ) { EmptyView() }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
        .compactListSectionSpacing()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut), placeholder: String(localized: "Search your journal"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .navigationTitle("Islamic Journal")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refreshShown() }
        // Not `onReceive(store.$entries)`: that fires before the list is stored, and `refreshShown` reads
        // the stored one, so a new entry, a deleted one and a favorite each showed one change late.
        .onChange(of: store.entries) { _ in refreshShown() }
        .onChange(of: filter) { _ in refreshShown() }
        // TODAY and YESTERDAY are written into the list: made again when the date turns (2026-12-26).
        .onChange(of: dailyTurn.dayKey) { _ in refreshShown() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in refreshShown() }
        .onChange(of: searchText) { _ in scheduleRefresh() }
        // The journal's own menu, then the Islam Settings gear at the far right, in ONE toolbar (see
        // `IslamSettingsToolbar` for why this screen places the gear itself).
        .islamSettingsToolbar {
            Menu {
                Button {
                    settings.hapticFeedback()
                    editing = store.draft() ?? JournalEntry()
                } label: { Label("New Entry", systemImage: "square.and.pencil") }
                if !store.entries.isEmpty {
                    Button {
                        settings.hapticFeedback()
                        // The text of every entry is built detached, then the sheet presents.
                        let snapshot = store.entries
                        Task {
                            let text = await Task.detached(priority: .userInitiated) { JournalStore.exportText(entries: snapshot) }.value
                            presentSystemShareSheet(items: [text])
                        }
                    } label: { Label("Export as Text", systemImage: "square.and.arrow.up") }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .fixedMenuOrder()
            .tint(accent)
        }
        // The editor closing is a natural break for the review prompt (AppReview.swift).
        .sheet(item: $editing, onDismiss: { AppReviewManager.shared.notePause() }) { entry in
            JournalEditorSheet(entry: entry)
        }
        .confirmationDialog("Delete this entry?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let entry = confirmDelete { store.remove(id: entry.id) }
                confirmDelete = nil
            }
            Button("Cancel", role: .cancel) { confirmDelete = nil }
        }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-journalNew"), editing == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { editing = JournalEntry() }
            }
            #endif
            // An entry the app was ended under opens again, as it was left (`JournalStore.keepDraft`).
            // After the push has settled: a sheet asked for mid-push is dropped.
            if editing == nil, let draft = store.draft() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if editing == nil { editing = draft }
                }
            }
        }
    }

    // MARK: Sections

    private var writeSection: some View {
        Section {
            Button {
                settings.hapticFeedback()
                // Writing kept from before comes first (`JournalStore.keepDraft`): it is the new entry.
                editing = store.draft() ?? JournalEntry()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.pencil")
                        .font(.title3)
                        .foregroundColor(accent)
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Write an entry")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text("A note, a khuTbah, a class, an ayah you sat with")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // The day's prompt: the whole row seeds the editor with it; the small arrow turns the page.
            HStack(alignment: .top, spacing: 10) {
                Button {
                    settings.hapticFeedback()
                    var entry = JournalEntry(kind: .reflection)
                    entry.text = JournalPrompts.prompt(step: promptStep) + "\n\n"
                    editing = entry
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TODAY'S PROMPT")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(accent)
                        Text(JournalPrompts.prompt(step: promptStep))
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { promptStep += 1 }
                } label: {
                    Image(systemName: "arrow.2.circlepath")
                        .font(.body)
                        .foregroundColor(accent)
                        .frame(width: 32, height: 32)
                        .conditionalGlassEffect(circle: true, flat: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Another prompt")
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var filterSection: some View {
        let kinds = JournalKind.allCases.filter { (shown.kindCounts[$0] ?? 0) > 0 }
        let pinnedCount = shown.pinnedCount
        let notesCount = shown.notesCount
        if !store.entries.isEmpty || notesCount > 0 {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(String(localized: "All"), count: store.entries.count + notesCount, .all)
                        if pinnedCount > 0 { filterChip(String(localized: "Favorites"), count: pinnedCount, .pinned) }
                        ForEach(kinds) { kind in
                            filterChip(kind.title, count: shown.kindCounts[kind] ?? 0, .kind(kind))
                        }
                        if notesCount > 0 { filterChip(String(localized: "Margin notes"), count: notesCount, .marginNotes) }
                        ForEach(shown.tagCounts, id: \.tag) { item in
                            filterChip("#" + item.tag, count: item.count, .tag(item.tag))
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                }
                .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                .listRowBackground(Color.clear)
            }
        }
    }

    private func filterChip(_ title: String, count: Int, _ value: Filter) -> some View {
        let selected = filter == value
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { filter = value }
        } label: {
            HStack(spacing: 5) {
                Text(title)
                Text("\(count)")
                    .foregroundColor(selected ? .white.opacity(0.85) : .secondary)
                    .hiddenInSimple(.sectionCounts)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(selected ? .white : .primary)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(ChipShape(.caption).fill(selected ? accent : Color.primary.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }

    private func entryRow(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: entry.kind.symbol)
                    .font(.caption)
                    .foregroundColor(accent)
                Text(entry.kind.title.localizedUppercase)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
                if entry.pinned {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(ClockFormat.string(entry.createdAt))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Text(entry.headline)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            let excerpt = Self.excerpt(entry)
            if !excerpt.isEmpty {
                Text(excerpt)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            if !entry.attachments.isEmpty || !entry.tags.isEmpty || !entry.speaker.isEmpty {
                HStack(spacing: 6) {
                    if !entry.attachments.isEmpty {
                        Label("\(entry.attachments.count)", systemImage: "paperclip")
                    }
                    if !entry.speaker.isEmpty {
                        Label(entry.speaker, systemImage: "person")
                    }
                    ForEach(entry.tags.prefix(3), id: \.self) { tag in
                        Text("#" + tag)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }

    /// The writing after the headline, headings and empty bullets dropped.
    private static func excerpt(_ entry: JournalEntry) -> String {
        let lines = entry.text.split(whereSeparator: { $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("## ") && $0 != "-" }
        let body = entry.title.isEmpty ? Array(lines.dropFirst()) : lines
        return body.joined(separator: " ")
    }

    /// A margin note's title as the reader sees it: the surah's name and the hadith book's title in the
    /// interface's language, the numbers in its digits. `title` stays the English the search folds.
    private func marginNoteTitle(_ note: JournalMarginNote) -> String {
        switch note.source {
        #if HAS_QURAN
        case .ayah(let surah, let ayah):
            let name = quranData.surah(surah)?.displayName ?? String(localized: "Surah \(surah)")
            return "\(name) \(surah):\(ayah)".localizedDigits
        #else
        case .ayah:
            return note.title.localizedDigits
        #endif
        #if HAS_HADITH
        case .hadith(let slug, _):
            return HadithCatalogBook.displayReference(stored: note.title, slug: slug)
        #else
        case .hadith:
            return note.title
        #endif
        }
    }

    private func marginNoteRow(_ note: JournalMarginNote) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                switch note.source {
                case .ayah: Image(systemName: "book.closed").font(.caption).foregroundColor(accent)
                case .hadith: Image(systemName: "text.book.closed").font(.caption).foregroundColor(accent)
                }
                Text(marginNoteTitle(note))
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
            }
            Text(note.text)
                .font(.subheadline)
                .lineLimit(3)
            if !note.preview.isEmpty {
                Text(note.preview)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: note.preview)
            }
        }
        .padding(.vertical, 3)
        .textSelection(.enabled)
    }
}

// MARK: - Entry

struct JournalEntryView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var store = JournalStore.shared
    @Environment(\.dismiss) private var dismiss

    let entryID: String
    @State private var editing: JournalEntry?
    @State private var confirmDelete = false

    private var accent: Color { appearance.accent }
    private var entry: JournalEntry? { store.entry(id: entryID) }

    var body: some View {
        let _ = RenderCounter.hit("JournalEntryView")
        List {
            if let entry {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: entry.kind.symbol)
                                Text(entry.kind.title.localizedUppercase)
                                if entry.pinned { Image(systemName: "star.fill") }
                                Spacer()
                                Text(entry.createdAt, style: .date)
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundColor(accent)

                            Text(entry.headline)
                                .font(.title3.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)

                            if !entry.speaker.isEmpty || !entry.place.isEmpty {
                                Text([entry.speaker, entry.place].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            if !entry.tags.isEmpty {
                                FlowLayoutView(spacing: 6) {
                                    ForEach(entry.tags, id: \.self) { tag in
                                        Text("#" + tag)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(ChipShape(.caption2).fill(Color.primary.opacity(0.08)))
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    if !entry.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Section {
                            JournalTextBody(text: entry.text)
                                .padding(.vertical, 4)
                        }
                    }

                    if !entry.attachments.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "ATTACHED"), count: entry.attachments.count)) {
                            ForEach(entry.attachments) { attachment in
                                JournalAttachmentCard(attachment: attachment)
                            }
                        }
                    }
                }
                .themedListRowBackground()
            } else {
                Text("This entry is gone.")
                    .foregroundStyle(.secondary)
            }
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
        .compactListSectionSpacing()
        .islamPageBar()
        .navigationTitle(entry?.kind.title ?? String(localized: "Entry"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let entry {
                    Menu {
                        MenuRow {
                            MenuRowToggle(String(localized: "Favorite"), systemImage: entry.pinned ? "star.fill" : "star",
                                          isOn: entry.pinned) { store.togglePin(id: entry.id) }
                            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                                AppClipboard.copy(Self.shareText(entry))
                            }
                            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
                                presentSystemShareSheet(items: [Self.shareText(entry)])
                            }
                        }
                        Button {
                            Settings.shared.hapticFeedback()
                            editing = entry
                        } label: { Label("Edit", systemImage: "pencil") }
                        Divider()
                        Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .fixedMenuOrder()
                    .tint(accent)
                    // On the menu that asks, so the dialog comes out of the ⋯ (Abu, 2026-12-12).
                    .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            store.remove(id: entryID)
                            dismiss()
                        }
                        Button("Cancel", role: .cancel) {}
                    }
                }
            }
        }
        // The editor closing is a natural break for the review prompt (AppReview.swift).
        .sheet(item: $editing, onDismiss: { AppReviewManager.shared.notePause() }) { entry in
            JournalEditorSheet(entry: entry)
        }
    }

    static func shareText(_ entry: JournalEntry) -> String {
        // An entry with no title is headed by its own first line on the page: written over the words here, it said
        // that line twice (2026-12-25).
        let titled = !entry.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        var out = titled || entry.text.isEmpty ? entry.headline + "\n" : ""
        if !entry.text.isEmpty { out += (out.isEmpty ? "" : "\n") + entry.text + "\n" }
        for attachment in entry.attachments {
            out += "\n" + attachment.title.localizedDisplay
            if !attachment.arabic.isEmpty { out += "\n" + attachment.arabic }
            if !attachment.body.isEmpty { out += "\n" + attachment.body }
            if !attachment.source.isEmpty { out += "\n(" + attachment.source + ")" }
            out += "\n"
        }
        return out
    }
}

/// The writing, with "## " lines as headings and "- " lines as bullets.
struct JournalTextBody: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, rawLine in
                let line = String(rawLine)
                if line.hasPrefix("## ") {
                    Text(line.dropFirst(3))
                        .font(.subheadline.weight(.bold))
                        .padding(.top, 6)
                } else if line.hasPrefix("- ") {
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                        Text(line.dropFirst(2))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.body)
                } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    Spacer().frame(height: 2)
                } else {
                    Text(line)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textSelection(.enabled)
    }
}

struct JournalAttachmentCard: View {
    @Environment(\.appearance) private var appearance
    let attachment: JournalAttachment

    /// A verse attachment reads its words from the Quran the app ships, by the reference it stored
    /// (`refID`, "14:7"), so a saved entry shows the mushaf's text rather than a copy taken when it
    /// was saved. Entries written before that carry the words themselves: those are the fallback.
    private var verse: QuranQuoteText? {
        guard attachment.kind == .ayah, let reference = QuranQuoteReference(attachment.refID) else { return nil }
        return QuranQuoteSource.resolve(reference)
    }

    private var arabic: String { verse?.arabic ?? attachment.arabic }
    private var english: String { verse?.english ?? attachment.body }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption)
                Text(displayTitle)
                    .font(.caption.weight(.bold))
                Spacer()
                if !attachment.subtitle.isEmpty {
                    Text(displaySubtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundColor(appearance.accent)

            if !arabic.isEmpty {
                Text(arabic.shownTashkeel)
                    .font(.custom(attachment.kind == .ayah ? appearance.quranDisplayFace : appearance.islamArabicFontName, size: 22))
                    .arabicFontDesign(custom: true)
                    .multilineTextAlignment(.trailing)
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                    .environment(\.layoutDirection, .leftToRight)
            }
            if !english.isEmpty {
                Text(english)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: english)
            }
            if !attachment.source.isEmpty {
                Text(attachment.source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .textSelection(.enabled)
    }

    /// The title as the reader sees it; the saved one stays as written ("Ibrahim 14:7", a hadith's
    /// English reference, "Dua"). An ayah's is rebuilt from its reference with the surah's name in the
    /// interface's language, a hadith's through its book, the rest looked up in the catalog.
    private var displayTitle: String {
        switch attachment.kind {
        case .ayah:
            #if HAS_QURAN
            if let reference = QuranQuoteReference(attachment.refID), let surah = QuranData.shared.surah(reference.surah) {
                return "\(surah.displayName) \(reference.text)".localizedDigits
            }
            #else
            break
            #endif
        case .hadith:
            #if HAS_HADITH
            let slug = attachment.refID.split(separator: ":").first.map(String.init) ?? ""
            return HadithCatalogBook.displayReference(stored: attachment.title, slug: slug)
            #else
            break
            #endif
        case .dua, .name:
            break
        }
        return attachment.title.localizedDisplay.localizedDigits
    }

    /// A hadith's number in the interface's digits; the rest as stored.
    private var displaySubtitle: String {
        #if HAS_HADITH
        if attachment.kind == .hadith { return HadithCatalogBook.displayNumber(attachment.subtitle) }
        #endif
        return attachment.subtitle
    }

    private var symbol: String {
        switch attachment.kind {
        case .ayah: return "book.closed"
        case .hadith: return "text.book.closed"
        case .dua: return NewerSymbol.named("hands.and.sparkles")
        case .name: return "star.circle"
        }
    }
}

// MARK: - Editor

struct JournalEditorSheet: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var store = JournalStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var entry: JournalEntry
    @State private var tagsText: String
    @State private var showAttach = false
    @State private var showRespectAlert = false
    @State private var confirmingDiscard = false
    /// The entry and its tags as the editor opened on them.
    @State private var opened: (entry: JournalEntry, tags: String)

    init(entry: JournalEntry) {
        let tags = entry.tags.map { "#" + $0 }.joined(separator: " ")
        _entry = State(initialValue: entry)
        _tagsText = State(initialValue: tags)
        // Measured against the entry as the journal holds it, not as the editor was handed it: an entry
        // brought back after the app was ended (`JournalStore.draft`) is unsaved writing from the start,
        // so closing it asks first, like any other.
        let base = JournalStore.shared.entry(id: entry.id) ?? (entry.isEmpty ? entry : JournalEntry())
        _opened = State(initialValue: (base, base.tags.map { "#" + $0 }.joined(separator: " ")))
    }

    /// Something typed or attached that closing would lose. Pulling the sheet down, or its X, used to
    /// throw a whole khutbah's notes away without a word (2026-12-25).
    private var hasUnsavedWriting: Bool {
        guard entry != opened.entry || tagsText != opened.tags else { return false }
        return !(isNew && entry.isEmpty && tagsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private static func tags(in text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { journalNormalizeTag(String($0)) }.filter { !$0.isEmpty }
    }

    private var accent: Color { appearance.accent }
    private var isNew: Bool { store.entry(id: entry.id) == nil }

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(JournalKind.allCases) { kind in
                                    let selected = entry.kind == kind
                                    Button {
                                        Settings.shared.hapticFeedback()
                                        withAnimation(.easeInOut) { choose(kind) }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: kind.symbol)
                                            Text(kind.title)
                                        }
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(selected ? .white : .primary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(ChipShape(.caption).fill(selected ? accent : Color.primary.opacity(0.08)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 4)
                        }
                        .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                        .listRowBackground(Color.clear)
                    }

                    Section {
                        TextField("Title (optional)", text: $entry.title)
                            .font(.headline)
                        if entry.kind.isTalk {
                            TextField("Speaker", text: $entry.speaker)
                            TextField("Place", text: $entry.place)
                        }
                    }

                    Section(header: Text("WRITING"), footer: Text("Start a line with ## for a heading and - for a bullet.")) {
                        ZStack(alignment: .topLeading) {
                            if entry.text.isEmpty {
                                Text(entry.kind.placeholder)
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                            }
                            TextEditor(text: $entry.text)
                                .frame(minHeight: 180)
                        }
                    }

                    Section(header: Text("TAGS")) {
                        TextField("#fiqh #ramadan", text: $tagsText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !store.tags.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(store.tags.prefix(12), id: \.self) { tag in
                                        Button {
                                            Settings.shared.hapticFeedback()
                                            if !Self.tags(in: tagsText).contains(tag) {
                                                tagsText = (tagsText + " #" + tag).trimmingCharacters(in: .whitespaces)
                                            }
                                        } label: {
                                            Text("#" + tag)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(ChipShape(.caption2).fill(Color.primary.opacity(0.08)))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    Section(header: SectionHeaderLine(String(localized: "ATTACHED")) {
                        SectionHeaderAction(String(localized: "Attach"), systemImage: "paperclip") {
                            showAttach = true
                        }
                    }) {
                        if entry.attachments.isEmpty {
                            EmptyStateView("An ayah, a bookmarked hadith or a dua, kept with the entry.", symbol: "paperclip")
                        }
                        ForEach(entry.attachments) { attachment in
                            JournalAttachmentCard(attachment: attachment)
                        }
                        .onDelete { offsets in entry.attachments.remove(atOffsets: offsets) }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle(disableNowPlayingInset: true)
            .compactListSectionSpacing()
            .navigationTitle(isNew ? String(localized: "New Entry") : String(localized: "Edit Entry"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar(onConfirm: {
                guard !textContainsProfanity(entry.text), !textContainsProfanity(entry.title) else {
                    showRespectAlert = true
                    // An entry refused is no moment for the review prompt (AppReview.swift).
                    AppReviewManager.shared.noteSetback(.minor)
                    return false
                }
                entry.tags = Self.tags(in: tagsText)
                store.save(entry)
                store.dropDraft(of: entry.id)
                // An entry written and kept is a small win for the review prompt, asked about once
                // this editor has closed. (Saving an empty one deletes it, which is not.)
                if !entry.isEmpty { AppReviewManager.shared.bank(.small) }
                return true
            }, onClose: {
                guard hasUnsavedWriting else { store.dropDraft(of: entry.id); return true }
                confirmingDiscard = true
                return false
            })
            // The app is leaving the screen with writing nobody saved: kept, in case iOS ends the app
            // before the writer is back (`JournalStore.keepDraft`).
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                // Nothing unsaved any more (the typing was undone): the copy kept at the last lock goes,
                // or it came back as unsaved writing on the next visit.
                guard hasUnsavedWriting else { store.dropDraft(of: entry.id); return }
                var kept = entry
                kept.tags = Self.tags(in: tagsText)
                store.keepDraft(kept)
            }
            // A swipe down with nothing unsaved closes without `onClose`.
            .onDisappear { if !hasUnsavedWriting { store.dropDraft(of: entry.id) } }
            .accentWashedBackground()
            .sheet(isPresented: $showAttach) {
                JournalAttachSheet { attachment in
                    entry.attachments.append(attachment)
                }
            }
            .confirmationDialog("Entry not saved", isPresented: $showRespectAlert, titleVisibility: .visible) {
                Button("OK") {}
            } message: {
                Text("Please keep the journal Islamic and respectful.")
            }
            .confirmationDialog(isNew ? String(localized: "Discard this entry?") : String(localized: "Discard your changes?"),
                                isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { store.dropDraft(of: entry.id); dismiss() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("What you wrote has not been saved.")
            }
        }
        .smallMediumSheetPresentation(startLarge: true, dismissDisabled: hasUnsavedWriting)
    }

    /// Picking a kind on an untouched entry lays out its template; typed writing is never replaced.
    private func choose(_ kind: JournalKind) {
        let current = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let untouched = current.isEmpty || current == (entry.kind.template ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        entry.kind = kind
        if untouched { entry.text = kind.template ?? "" }
    }
}

// MARK: - Attach

/// Carry something in: an ayah by reference, a bookmarked hadith, or a dua from the app's collections.
struct JournalAttachSheet: View {
    @Environment(\.appearance) private var appearance
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    #endif
    @Environment(\.dismiss) private var dismiss

    let onPick: (JournalAttachment) -> Void

    @State private var reference = ""
    @State private var duaQuery = ""
    /// Matches for the settled dua query (150 ms after the last keystroke), not a scan of every dua per body.
    @State private var duaMatches: [DuaItem] = []
    @State private var duaTask: Task<Void, Never>?
    @State private var showsEveryHadith = false

    private var accent: Color { appearance.accent }

    #if HAS_QURAN
    private var resolvedAyah: (surah: Surah, ayah: Ayah)? {
        let parts = reference.normalizingArabicIndicDigitsToWestern.replacingOccurrences(of: " ", with: "").split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, let surah = quranData.surah(parts[0]),
              let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
        return (surah, ayah)
    }
    #endif

    private static func duaMatches(for raw: String) -> [DuaItem] {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return [] }
        let spellings = RemembranceSearch.spellings(of: query)
        return Array(DuaView.allDuaItems.filter { $0.searchBlob.containsAny(of: spellings) }.prefix(12))
    }

    private func scheduleDuaFilter(_ text: String) {
        duaTask?.cancel()
        duaTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            duaMatches = Self.duaMatches(for: text)
        }
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    #if HAS_QURAN
                    Section(header: Text("AN AYAH"), footer: Text("Type the reference, surah:ayah.")) {
                        TextField("2:255", text: $reference)
                            .keyboardType(.numbersAndPunctuation)
                        if let resolved = resolvedAyah {
                            let meaning = Settings.shared.oneMeaning(of: resolved.ayah, surah: resolved.surah.id)
                            Button {
                                Settings.shared.hapticFeedback()
                                onPick(JournalAttachment(
                                    kind: .ayah, refID: "\(resolved.surah.id):\(resolved.ayah.id)",
                                    title: "\(resolved.surah.nameTransliteration) \(resolved.surah.id):\(resolved.ayah.id)",
                                    arabic: resolved.ayah.rawArabicText(surahId: resolved.surah.id, qiraahOverride: ""),
                                    body: meaning.text, source: meaning.name))
                                dismiss()
                            } label: {
                                VStack(alignment: .trailing, spacing: 6) {
                                    Text(resolved.ayah.rawArabicText(surahId: resolved.surah.id, qiraahOverride: ""))
                                        .font(.custom(appearance.quranDisplayFace, size: 22))
                                        .arabicFontDesign(custom: true)
                                        .multilineTextAlignment(.trailing)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                                        .environment(\.layoutDirection, .leftToRight)
                                    Text(meaning.text)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentDirection(of: meaning.text)
                                    Label("Attach this ayah", systemImage: "paperclip")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(accent)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    #endif

                    #if HAS_HADITH
                    let bookmarks = HadithUserData.shared.bookmarks
                    if !bookmarks.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "BOOKMARKED HADITHS"), count: bookmarks.count)) {
                            ForEach(showsEveryHadith ? bookmarks : Array(bookmarks.prefix(40))) { bookmark in
                                Button {
                                    Settings.shared.hapticFeedback()
                                    onPick(JournalAttachment(
                                        kind: .hadith, refID: "\(bookmark.slug):\(bookmark.idInBook)",
                                        title: bookmark.reference, subtitle: bookmark.displayNumber,
                                        arabic: bookmark.arabicPreview ?? "",
                                        body: bookmark.englishPreview ?? bookmark.preview))
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(bookmark.displayReference)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(accent)
                                        Text(bookmark.englishPreview ?? bookmark.preview)
                                            .font(.footnote)
                                            .foregroundColor(.primary)
                                            .lineLimit(3)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .leftToRightContent()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            if bookmarks.count > 40 {
                                ShowMoreRow(expanded: $showsEveryHadith, total: bookmarks.count, noun: "", translated: true)
                            }
                        }
                    }
                    #endif

                    Section(header: Text("A DUA"), footer: Text("Search the app's dua collections.")) {
                        TextField("Search duas", text: $duaQuery)
                        ForEach(duaMatches) { dua in
                            Button {
                                Settings.shared.hapticFeedback()
                                onPick(JournalAttachment(kind: .dua, refID: dua.id, title: "Dua",
                                                         arabic: dua.arabicText, body: dua.translation, source: dua.reference ?? ""))
                                dismiss()
                            } label: {
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(dua.arabicText.shownTashkeel)
                                        .font(.custom(appearance.islamArabicFontName, size: 20))
                                        .arabicFontDesign(custom: true)
                                        .multilineTextAlignment(.trailing)
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                                        .environment(\.layoutDirection, .leftToRight)
                                    Text(dua.translation)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .leftToRightContent()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle(disableNowPlayingInset: true)
            .compactListSectionSpacing()
            .navigationTitle("Attach")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: duaQuery) { text in scheduleDuaFilter(text) }
            .sheetDismissToolbar()
            .accentWashedBackground()
        }
        .smallMediumSheetPresentation()
    }
}
#endif
