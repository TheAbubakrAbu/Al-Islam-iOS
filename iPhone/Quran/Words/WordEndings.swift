#if os(iOS)
import SwiftUI

// Why a word ends the way it does, for every word of the Quran (Abu, 2026-12-31: "explain why verbs have a nuun or not
// what i'raab the word is and explain why it ends with a Damma kasra etc"; wording approved 2027-01-01).
//
// `Resources/Data/Quran/WordEndings.json.xz` (Scripts/build_word_endings.py) holds codes: the state, the word's job, how
// the state shows, and the words of the ayah to quote. EVERY SENTENCE IS IN THIS FILE, one for each job and one for each
// sign, so a change of wording is a change here and nowhere else. The rules for the wording:
//   1. The first sentence says what the eye sees and why, and names the word in the ayah that caused it.
//   2. A reason is never guessed. Where scholars read it two ways, both stand under More; where the sources do not
//      settle it, the card says so.
//   3. A verb is never majrūr: a kasrah on one only joins it to the next word.

// MARK: - The reason, as codes

struct WordEnding: Equatable {
    enum State: String, CaseIterable { case marfu, mansub, majrur, majzum, fixed }

    /// A word of the ayah the sentence names: جَآءَ (“came”), with its place when it stands in another ayah.
    struct Quote: Equatable {
        let arabic: String
        let gloss: String
        let place: String
    }

    let state: State
    /// What the word does in its sentence, or what made the verb change: "subj", "gen", "lam".
    let job: String
    /// How the state shows: "u" a ḍammah, "alif" hidden on an alif, "cut_w3" a dropped nūn.
    let sign: String
    /// The tanwīn before a ب, which the mushaf writes as one vowel and a small meem: أَلِيمُۢ.
    let hasSmallMeem: Bool
    /// The second job, where scholars explain the ending in two ways; "you" for a women's verb that speaks to them.
    let other: String
    /// The pronoun attached after the word's own ending, كُمۡ.
    let attached: String
    /// Whether the word it follows shows the same state, or only stands in its place.
    let follows: String
    let quotes: [Quote]
    /// The word as it is by itself: مِنۡ for مِنَ, تَفۡعَلُونَ for تَفۡعَلُواْ.
    let own: String?

    init?(rule: String, quotes: [Quote]) {
        let parts = rule.components(separatedBy: "|")
        guard parts.count == 7, let state = State(rawValue: parts[0]) else { return nil }
        self.state = state
        job = parts[1]
        hasSmallMeem = parts[2].hasSuffix("_m")
        sign = hasSmallMeem ? String(parts[2].dropLast(2)) : parts[2]
        other = parts[3]
        attached = parts[4]
        follows = parts[5]
        own = parts[6] == "own" ? quotes.last?.arabic : nil
        self.quotes = parts[6] == "own" ? Array(quotes.dropLast()) : quotes
    }

    private static let presentJobs: Set<String> = [
        "free", "la", "ma", "in_neg", "qad", "ask", "sa", "sawfa", "an", "an_la", "lan", "kay", "li", "hatta", "fa", "waw", "aw",
        "joined", "lam", "lamma", "forbid", "let", "cond", "answer", "answer_cmd", "women", "emph", "?",
    ]

    var hasTwoReadings: Bool { !other.isEmpty && !isVerb }

    var isVerb: Bool { Self.presentJobs.contains(job) || job.hasPrefix("past_") || job.hasPrefix("cmd_") }
}

final class WordEndingStore: @unchecked Sendable {
    static let shared = WordEndingStore()
    private init() {}

    private struct Table {
        let rules: [String]
        let quotes: [WordEnding.Quote]
        /// surah id (as a string) -> ayahs -> tokens -> [rule, quote, quote, ...]; cast per surah on use.
        let words: [String: Any]
    }

    private let lock = NSLock()
    private var table: Table?
    private var loadFailed = false
    private var surahs: [Int: [[[Int]]]] = [:]

    /// Why one token of the ayah's raw Hafs text ends as it does; nil for the ۞ and ۩ tokens, or without the pack.
    func ending(at location: WordLocation) -> WordEnding? {
        guard let table = loadedTable(), let ayahs = rows(surah: location.surah, table: table),
              ayahs.indices.contains(location.ayah - 1), ayahs[location.ayah - 1].indices.contains(location.token) else { return nil }
        let row = ayahs[location.ayah - 1][location.token]
        guard let rule = row.first, table.rules.indices.contains(rule),
              row.dropFirst().allSatisfy({ table.quotes.indices.contains($0) }) else { return nil }
        return WordEnding(rule: table.rules[rule], quotes: row.dropFirst().map { table.quotes[$0] })
    }

    static func prewarm() {
        Task.detached(priority: .utility) { _ = WordEndingStore.shared.loadedTable() }
    }

    /// Every ayah's rows, for a reader of the whole Quran: `prepare` turns the rules into what it needs, once.
    func everyRow<Prepared>(_ prepare: ([String]) -> Prepared, visit: (Prepared, _ surah: Int, _ ayah: Int, _ rows: [[Int]]) -> Void) {
        guard let table = loadedTable() else { return }
        let prepared = prepare(table.rules)
        for surah in 1...114 {
            guard let ayahs = table.words[String(surah)] as? [[[Int]]] else { continue }
            for (index, rows) in ayahs.enumerated() { visit(prepared, surah, index + 1, rows) }
        }
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        surahs = [:]
        loadFailed = false
    }

    private func rows(surah: Int, table: Table) -> [[[Int]]]? {
        lock.lock()
        if let cached = surahs[surah] { lock.unlock(); return cached }
        lock.unlock()
        guard let rows = table.words[String(surah)] as? [[[Int]]] else { return nil }
        lock.lock(); defer { lock.unlock() }
        surahs[surah] = rows
        return rows
    }

    private func loadedTable() -> Table? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        let parsed: Table? = {
            guard let root = ThemesPack.json("WordEndings") as? [String: Any], let rules = root["rules"] as? [String],
                  let quotes = root["q"] as? [[String]], let words = root["w"] as? [String: Any] else { return nil }
            return Table(rules: rules, quotes: quotes.map { row in
                WordEnding.Quote(arabic: row.first ?? "", gloss: row.count > 1 ? row[1] : "", place: row.count > 2 ? row[2] : "")
            }, words: words)
        }()
        lock.lock(); defer { lock.unlock() }
        guard let parsed else { loadFailed = true; return nil }
        if table == nil { table = parsed }
        return table
    }
}

// MARK: - The wording

extension WordEnding {
    /// The reason in one go: what the eye sees, why, and how the state shows when no plain mark shows it.
    var sentence: String { composed.replacingOccurrences(of: Self.cut, with: " ") }

    /// The same words in their parts, each a card of its own: the reason, then what the ending looks like.
    var parts: [String] { composed.components(separatedBy: Self.cut).filter { !$0.isEmpty } }

    private var composed: String {
        if state == .fixed { return fixedSentence }
        return isVerb ? verbSentence : nounSentence
    }

    /// Where one explanation ends and the next begins (a private-use character, never shown).
    private static let cut = "\u{E000}"

    private func apart(_ reason: String, _ sign: String?) -> String {
        guard let sign, !sign.isEmpty else { return reason }
        return reason.isEmpty ? sign : reason + Self.cut + sign
    }

    /// Where the word's own ending stands when a pronoun is attached after it.
    var attachedNote: String? {
        guard !attached.isEmpty, state != .fixed || sign != "" else { return nil }
        return String(localized: "Look before the attached \(attached): that is where the word itself ends.")
    }

    // MARK: Pieces

    /// A quoted word with what it means, as in جَآءَ (“came”). The meanings are English only.
    private func quoted(_ index: Int) -> String {
        guard quotes.indices.contains(index) else { return "" }
        let quote = quotes[index]
        // A sentence sets each word put into it apart, and lays it out from the side of its first letter: with its meaning
        // behind it, جَآءَ (“came”) was drawn as (“came”) جَآءَ. A left-to-right mark in front keeps the two in order.
        var text = AppLanguage.isArabicScript ? quote.arabic : "\u{200E}" + quote.arabic
        if !quote.gloss.isEmpty, AppLanguage.isEnglish { text += " (\u{201C}\(quote.gloss)\u{201D})" }
        if !quote.place.isEmpty { text += " (\(quote.place))" }
        return text
    }

    private var x: String { quoted(0) }
    private var bareX: String { quotes.first?.arabic ?? "" }
    private var hasQuote: Bool { !quotes.isEmpty }

    private enum Show { case mark, hidden, swapped, letter }

    private var show: Show {
        switch sign {
        case "u", "un", "a", "an", "i", "in", "0": return .mark
        case "aat", "dip": return .swapped
        case "dual", "dual_cut", "smp", "smp_cut", "five": return .letter
        default: return .hidden
        }
    }

    /// The written mark with its article, to end a sentence with.
    private var mark: String {
        switch sign {
        case "u": return String(localized: "a ḍammah")
        case "un": return String(localized: "a ḍammah with tanwīn")
        case "a": return String(localized: "a fatḥah")
        case "an": return String(localized: "a fatḥah with tanwīn")
        case "i": return String(localized: "a kasrah")
        case "in": return String(localized: "a kasrah with tanwīn")
        default: return String(localized: "a sukūn")
        }
    }

    private var endsInMark: String { String(localized: "It ends in \(mark)") }

    /// The mark the state calls for, when it is not the one on the page.
    private var markIsDue: String {
        switch state {
        case .marfu: return String(localized: "A ḍammah is due")
        case .mansub: return String(localized: "A fatḥah is due")
        case .majrur: return String(localized: "A kasrah is due")
        case .majzum, .fixed: return String(localized: "A sukūn is due")
        }
    }

    private var lead: String { show == .mark ? endsInMark : markIsDue }

    /// The state inside a sentence: "which is marfūʿ too".
    var stateWord: String {
        switch state {
        case .marfu: return String(localized: "marfūʿ")
        case .mansub: return String(localized: "manṣūb")
        case .majrur: return String(localized: "majrūr")
        case .majzum: return String(localized: "majzūm")
        case .fixed: return String(localized: "fixed")
        }
    }

    private func sentences(_ parts: String?...) -> String {
        parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    // MARK: Nouns

    private var nounSentence: String {
        switch job {
        case "unsure": return String(localized: "It is \(stateWord). Scholars differ over what makes it so here, and our sources do not settle it.")
        case "dual_fixed":
            return state == .marfu
                ? String(localized: "Words like this keep one ending, until they mean two. Then an alif, -āni, shows that the word is marfūʿ.")
                : String(localized: "Words like this keep one ending, until they mean two. Then a yāʾ, -ayni, shows that the word is \(stateWord).")
        case "ayy": return String(localized: "\(endsInMark) because of its place in the sentence. Of all the question words, only أَيّ changes its ending.")
        default: break
        }
        if hasTwoReadings {
            switch show {
            case .mark: return apart(String(localized: "\(endsInMark), and scholars explain it in two ways. Both give \(mark)."), nounSign)
            case .hidden, .swapped: return apart(String(localized: "\(markIsDue), and scholars explain it in two ways. Both call for it."), nounSign)
            case .letter: return apart(String(localized: "Scholars explain it in two ways, and both make it \(stateWord)."), nounSign)
            }
        }
        if show == .letter { return apart(reason(of: job), nounSign) }
        return apart(because, nounSign)
    }

    /// The job as the cause of the ending: "It ends in a ḍammah because it is the doer of جَآءَ (“came”)."
    private var because: String {
        switch job {
        case "gen": return String(localized: "\(lead) because of the \(x) before it.")
        case "oath": return String(localized: "\(lead) because of the \(x) before it: this \(bareX) swears an oath, “by”.")
        case "poss": return String(localized: "\(lead) because it completes \(x). The noun after “of” is majrūr.")
        case "poss_z": return String(localized: "\(lead) because it completes \(x). The noun after a word of place or time is majrūr.")
        case "subj": return hasQuote ? String(localized: "\(lead) because it is the doer of \(x).") : String(localized: "\(lead) because it is the doer.")
        case "pass": return hasQuote
            ? String(localized: "\(lead) because it stands in for the doer: \(x) does not say who did it.")
            : String(localized: "\(lead) because it stands in for a doer that is not named.")
        case "obj": return hasQuote ? String(localized: "\(lead) because it is the object of \(x).") : String(localized: "\(lead) because it is an object, the one an action falls on.")
        case "obj_hid": return String(localized: "\(lead) because it is the object of a verb that is understood and not said.")
        case "adj":
            guard hasQuote else { return String(localized: "\(lead) because it describes a word before it, which is \(stateWord) too.") }
            return follows == "same" ? String(localized: "\(lead) because it describes \(x), which is \(stateWord) too.")
                : String(localized: "\(lead) because it describes \(x), which stands in a \(stateWord) place.")
        case "adj_place": return String(localized: "\(lead) because it describes \(x) by its place in the sentence. The مِنۡ before \(bareX) only adds force: without it, that word would be marfūʿ.")
        case "app":
            guard hasQuote else { return String(localized: "\(lead) because it explains a word before it, which is \(stateWord) too.") }
            return follows == "same" ? String(localized: "\(lead) because it explains \(x), which is \(stateWord) too.")
                : String(localized: "\(lead) because it explains \(x), which stands in a \(stateWord) place.")
        case "named": return String(localized: "\(lead) because it names what \(x) points at.")
        case "stress":
            guard hasQuote else { return String(localized: "\(lead) because it stresses a word before it, which is \(stateWord) too.") }
            return follows == "same" ? String(localized: "\(lead) because it stresses \(x), which is \(stateWord) too.")
                : String(localized: "\(lead) because it stresses \(x), which stands in a \(stateWord) place.")
        case "conj":
            return follows == "same" ? String(localized: "\(lead) because \(x) joins it to \(quoted(1)), which is \(stateWord) too.")
                : String(localized: "\(lead) because \(x) joins it to \(quoted(1)), which stands in a \(stateWord) place.")
        case "conj0":
            guard hasQuote else { return String(localized: "\(lead) because it is joined to a word before it, which is \(stateWord) too.") }
            return follows == "same" ? String(localized: "\(lead) because it is joined to \(x), which is \(stateWord) too.")
                : String(localized: "\(lead) because it is joined to \(x), which stands in a \(stateWord) place.")
        case "khabar": return hasQuote ? String(localized: "\(lead) because it is what the sentence tells about \(x).")
            : String(localized: "\(lead) because it is what the sentence tells: the second half of a noun sentence.")
        case "khabar_first": return hasQuote ? String(localized: "\(lead) because it is what the sentence tells about \(x), even though it comes first.")
            : String(localized: "\(lead) because it is what the sentence tells, even though it comes first.")
        case "mubtada": return String(localized: "\(lead) because it is what the sentence is about.")
        case "mubtada_late": return String(localized: "\(lead) because it is what the sentence is about, even though it comes second.")
        case "half": return String(localized: "\(lead) because it is one half of a noun sentence.")
        case "inna_s": return String(localized: "\(lead) because of \(x): it makes the first half of its sentence manṣūb.")
        case "inna_k": return String(localized: "\(lead) because it is the second half of the sentence, and \(x) changes only the first.")
        case "kana_s", "ma_s": return String(localized: "\(lead) because it is the first half of the sentence, and \(x) changes only the second.")
        case "kana_k": return String(localized: "\(lead) because of \(x): it makes the second half of its sentence manṣūb.")
        case "ma_k": return String(localized: "\(lead) because of \(x): it works like لَيۡسَ here, and makes the second half of its sentence manṣūb.")
        case "hal": return String(localized: "\(lead) because it tells how: the state someone or something is in at that moment.")
        case "tam": return String(localized: "\(lead) because it makes the meaning clear: of what, or in what.")
        case "mutlaq": return hasQuote ? String(localized: "\(lead) because it strengthens \(x), or says how it was done or how much.")
            : String(localized: "\(lead) because it strengthens its verb, or says how it was done or how much.")
        case "prp": return String(localized: "\(lead) because it says why it was done.")
        case "exc": return String(localized: "\(lead) because the \(x) before it, “except”, sets it apart.")
        case "illa": return String(localized: "\(lead) because the sentence says “no” or “not” before \(x). The word after it then takes the place of the one denied, and that place is \(stateWord).")
        case "zarf": return String(localized: "\(lead) because it says when or where.")
        case "voc_poss": return String(localized: "\(lead) because it is being called, “O”, and another word completes it.")
        case "voc_any": return String(localized: "\(lead) because it is being called, “O”, and no one in particular is meant.")
        case "called": return String(localized: "\(lead) because it names the one \(x) calls.")
        default: return String(localized: "\(lead): it is \(stateWord).")
        }
    }

    /// The job by itself, for an ending that shows with a letter, and for each of two explanations under More.
    private func reason(of job: String) -> String {
        switch job {
        case "gen": return String(localized: "The \(x) before it makes it majrūr.")
        case "oath": return String(localized: "The \(x) before it swears an oath, “by”, and makes it majrūr.")
        case "poss": return String(localized: "It completes \(x). The noun after “of” is majrūr.")
        case "poss_z": return String(localized: "It completes \(x). The noun after a word of place or time is majrūr.")
        case "subj": return hasQuote && self.job == job ? String(localized: "It is the doer of \(x).") : String(localized: "It is the doer.")
        case "pass": return hasQuote && self.job == job
            ? String(localized: "It stands in for the doer: \(x) does not say who did it.")
            : String(localized: "It stands in for a doer that is not named.")
        case "obj": return hasQuote && self.job == job ? String(localized: "It is the object of \(x).") : String(localized: "It is an object, the one an action falls on.")
        case "obj_hid": return String(localized: "It is the object of a verb that is understood and not said.")
        case "adj":
            guard hasQuote, self.job == job else { return String(localized: "It describes a word before it, and shares its state.") }
            return follows == "same" ? String(localized: "It describes \(x), which is \(stateWord) too.")
                : String(localized: "It describes \(x), which stands in a \(stateWord) place.")
        case "app":
            guard hasQuote, self.job == job else { return String(localized: "It explains a word before it, and shares its state.") }
            return follows == "same" ? String(localized: "It explains \(x), which is \(stateWord) too.")
                : String(localized: "It explains \(x), which stands in a \(stateWord) place.")
        case "named": return String(localized: "It names what \(x) points at.")
        case "stress":
            guard hasQuote, self.job == job else { return String(localized: "It stresses a word before it, and shares its state.") }
            return follows == "same" ? String(localized: "It stresses \(x), which is \(stateWord) too.")
                : String(localized: "It stresses \(x), which stands in a \(stateWord) place.")
        case "conj":
            guard quotes.count > 1, self.job == job else { return String(localized: "It is joined to a word before it, and shares its state.") }
            return follows == "same" ? String(localized: "The \(x) joins it to \(quoted(1)), which is \(stateWord) too.")
                : String(localized: "The \(x) joins it to \(quoted(1)), which stands in a \(stateWord) place.")
        case "conj0":
            guard hasQuote, self.job == job else { return String(localized: "It is joined to a word before it, and shares its state.") }
            return String(localized: "It is joined to \(x), and shares its state.")
        case "khabar", "khabar_first": return hasQuote && (self.job == job || self.job == "named")
            ? String(localized: "It is what the sentence tells about \(x).")
            : String(localized: "It is what the sentence tells: the second half of a noun sentence.")
        case "mubtada": return String(localized: "It is what the sentence is about.")
        case "mubtada_late": return String(localized: "It is what the sentence is about, even though it comes second.")
        case "half": return String(localized: "It is one half of a noun sentence.")
        case "inna_s": return String(localized: "\(x) makes the first half of its sentence manṣūb, and this is that half.")
        case "inna_k": return hasQuote && self.job == job
            ? String(localized: "It is the second half of the sentence, and \(x) changes only the first.")
            : String(localized: "It is the second half of a sentence with إِنَّ, which changes only the first.")
        case "kana_s", "ma_s": return hasQuote && self.job == "kana_s"
            ? String(localized: "It is the first half of the sentence, and \(x) changes only the second.")
            : String(localized: "It is the first half of a sentence with كَانَ, which changes only the second.")
        case "kana_k": return hasQuote && self.job == job
            ? String(localized: "\(x) makes the second half of its sentence manṣūb, and this is that half.")
            : String(localized: "It is the second half of a sentence with كَانَ, which makes that half manṣūb.")
        case "ma_k": return String(localized: "\(x) works like لَيۡسَ here. It makes the second half of its sentence manṣūb, and this is that half.")
        case "hal": return String(localized: "It tells how: the state someone or something is in at that moment.")
        case "tam": return String(localized: "It makes the meaning clear: of what, or in what.")
        case "mutlaq": return hasQuote && self.job == job
            ? String(localized: "It strengthens \(x), or says how it was done or how much.")
            : String(localized: "It strengthens its verb, or says how it was done or how much.")
        case "prp": return String(localized: "It says why it was done.")
        case "exc": return String(localized: "The word إِلَّا, “except”, sets it apart.")
        case "illa": return String(localized: "The sentence says “no” or “not” before \(x). The word after it then takes the place of the one denied, and that place is \(stateWord).")
        case "zarf": return String(localized: "It says when or where.")
        case "maa": return String(localized: "The وَ before it means “together with”.")
        case "voc", "voc_poss": return String(localized: "It is being called, “O”, and another word completes it.")
        case "called": return String(localized: "It names the one \(x) calls.")
        default: return String(localized: "It is \(stateWord).")
        }
    }

    /// How the state shows when no plain mark shows it.
    private var nounSign: String? {
        if hasSmallMeem { return String(localized: "The small meem is that tanwīn: before a ب it is read “m”.") }
        switch sign {
        case "alif": return String(localized: "It does not show, because an alif cannot carry a vowel.")
        case "alif_tan": return String(localized: "It does not show, because an alif cannot carry a vowel. The tanwīn moves to the letter before it.")
        case "ya": return state == .marfu ? String(localized: "It does not show, because a ḍammah is too heavy to say on a yāʾ at the end.")
            : String(localized: "It does not show, because a kasrah is too heavy to say on a yāʾ at the end.")
        case "ya_cut": return String(localized: "It does not show: it belongs on a yāʾ that is dropped here. The kasrah you see comes before that yāʾ.")
        case "my": return String(localized: "It does not show, because the letter before “my” always takes a kasrah.")
        case "my_cut": return String(localized: "It does not show, because the letter before “my” always takes a kasrah. Here the ي of “my” is dropped, and that kasrah is what is left of it.")
        case "my_alif": return String(localized: "It does not show. The alif at the end is “my”, and the letter before an alif always takes a fatḥah.")
        case "my_run": return String(localized: "It does not show, because the last letter runs into the ي of “my”.")
        case "merge": return String(localized: "It does not show, because the last letter runs into the next word.")
        case "aat": return String(localized: "A plural in -āt never takes one: it takes a kasrah instead.")
        case "dip": return String(localized: "This word never takes one: it takes a fatḥah instead.")
        case "dual": return state == .marfu ? String(localized: "A word for two shows that with an alif: -āni.") : String(localized: "A word for two shows that with a yāʾ: -ayni.")
        case "dual_cut": return state == .marfu
            ? String(localized: "A word for two shows that with an alif. Its nūn drops, because another word completes it.")
            : String(localized: "A word for two shows that with a yāʾ. Its nūn drops, because another word completes it.")
        case "smp": return state == .marfu ? String(localized: "This plural shows that with a wāw: -ūn.") : String(localized: "This plural shows that with a yāʾ: -īn.")
        case "smp_cut": return state == .marfu
            ? String(localized: "This plural shows that with a wāw. Its nūn drops, because another word completes it.")
            : String(localized: "This plural shows that with a yāʾ. Its nūn drops, because another word completes it.")
        case "five":
            switch state {
            case .marfu: return String(localized: "It is one of the Five Nouns, and they show that with a wāw.")
            case .mansub: return String(localized: "It is one of the Five Nouns, and they show that with an alif.")
            default: return String(localized: "It is one of the Five Nouns, and they show that with a yāʾ.")
            }
        default: return nil
        }
    }

    // MARK: Verbs

    private var verbSentence: String {
        switch state {
        case .marfu: return apart(marfuVerb, marfuSign)
        default: return changedVerb
        }
    }

    private var keepsNun: Bool { sign.hasPrefix("nun") }

    private var marfuVerb: String {
        if job == "free" {
            if keepsNun { return sign == "nun_emph" ? "" : String(localized: "It keeps its nūn, because nothing before it changes it.") }
            return sign == "u" ? String(localized: "Nothing before it changes it, so it keeps its own ending: a ḍammah.")
                : String(localized: "Nothing before it changes it, so a ḍammah is due.")
        }
        let kept: String
        if keepsNun { kept = String(localized: "It keeps its nūn.") } else if sign == "u" { kept = String(localized: "It keeps its ḍammah.") } else { kept = String(localized: "A ḍammah is still due.") }
        switch job {
        case "la", "ma", "in_neg": return sentences(kept, String(localized: "The \(x) before it only says “not”, and that \(bareX) changes nothing."))
        case "ask": return sentences(kept, String(localized: "The \(x) before it only asks, and changes nothing."))
        case "sa", "sawfa": return sentences(kept, String(localized: "The \(x) before it only puts it in the future, and changes nothing."))
        default: return sentences(kept, String(localized: "The \(x) before it changes nothing."))
        }
    }

    private var marfuSign: String? {
        switch sign {
        case "nun_w3": return String(localized: "After و, “they”, the nūn stands in place of a ḍammah.")
        case "nun_w2": return String(localized: "After و, “all of you”, the nūn stands in place of a ḍammah.")
        case "nun_a3": return String(localized: "After ا, “the two of them”, the nūn stands in place of a ḍammah.")
        case "nun_a2": return String(localized: "After ا, “the two of you”, the nūn stands in place of a ḍammah.")
        case "nun_y": return String(localized: "After ي, “you” to a woman, the nūn stands in place of a ḍammah.")
        case "nun_merge": return String(localized: "It runs into the nūn of “me” after it, so the two are one nūn with a shaddah.")
        case "nun_my": return String(localized: "Its kasrah is what is left of “me”.")
        case "nun_emph": return String(localized: "The nūn with the shaddah adds force: “surely”. Nothing before the verb changes it, and the ḍammah before this nūn is what is left of و, “they” or “all of you”.")
        case "hid_alif": return String(localized: "It does not show, because an alif cannot carry a vowel.")
        case "hid_waw": return String(localized: "It does not show, because a ḍammah is too heavy to say on a wāw at the end.")
        case "hid_ya": return String(localized: "It does not show, because a ḍammah is too heavy to say on a yāʾ at the end.")
        case "ya_cut": return String(localized: "It does not show: it belongs on a yāʾ that is dropped here.")
        case "merge_n": return String(localized: "It does not show, because its nūn runs into the nūn of “us”. The lips round for a moment where the ḍammah was.")
        default: return nil
        }
    }

    /// The verb after a word that changes it. The opening says what the eye sees, then the cause, then the sign.
    private var changedVerb: String {
        if job == "?" {
            return state == .majzum ? String(localized: "It is majzūm, so it ends in a sukūn. Scholars explain what makes it so here in more than one way.")
                : String(localized: "It is manṣūb, so it ends in a fatḥah. Scholars explain what makes it so here in more than one way.")
        }
        let opening: String
        var note: String?
        switch sign {
        case "a", "0": opening = endsInMark
        case "cut_w2", "cut_w3", "cut_a2", "cut_a3", "cut_y":
            opening = String(localized: "Its nūn dropped")
            if let own { note = String(localized: "Without that, it is \(own).") }
        case "cut_emph":
            opening = String(localized: "Its nūn dropped")
            note = String(localized: "The nūn you see, with the shaddah, is another one: it adds force.")
        case "weak":
            opening = String(localized: "Its last letter dropped")
            note = String(localized: "A verb that ends in a wāw, a yāʾ or an alif loses that letter in place of a sukūn.")
        case "hid_alif":
            opening = markIsDue
            note = String(localized: "It does not show, because an alif cannot carry a vowel.")
        case "join":
            opening = markIsDue
            note = String(localized: "The kasrah is only there to join it to the next word.")
        case "merge":
            opening = markIsDue
            note = String(localized: "It is not written, because the last letter runs into the next one.")
        case "yaku":
            opening = markIsDue
            note = String(localized: "Here the nūn dropped as well, to make the word lighter.")
        case "dbl":
            opening = markIsDue
            note = String(localized: "The last letter is doubled, so it takes a light fatḥah instead.")
        case "dbl_i":
            opening = markIsDue
            note = String(localized: "The last letter is doubled, so it takes a light kasrah instead.")
        default: opening = markIsDue
        }

        if sign == "join" || sign == "merge", job == "lam" || job == "lamma" {
            return apart(String(localized: "The \(x) before it gives it a sukūn."), note)
        }
        let cause: String
        switch job {
        case "an", "an_la", "lan", "kay", "li", "lam", "lamma":
            cause = String(localized: "\(opening) because of the \(x) before it.")
        case "hatta": cause = String(localized: "\(opening) because of the \(x) before it, “until”.")
        case "fa": cause = String(localized: "\(opening) because of the \(x) before it, which comes after a command, a question, a wish or a “not”.")
        case "waw": cause = String(localized: "\(opening) because of the \(x) before it, which means “while” here.")
        case "aw": cause = String(localized: "\(opening) because of the \(x) before it, “or”. Here it means “or that”, with an أَن understood.")
        case "forbid": cause = String(localized: "\(opening) because of the \(x) before it: this \(bareX) forbids, “do not”.")
        case "let": cause = String(localized: "\(opening) because of the \(x) before it, which asks for it to be done: “let him”.")
        case "cond": cause = String(localized: "\(opening) because of \(x): this is the “if” part of the sentence.")
        case "answer": cause = String(localized: "\(opening) because of \(x): this is the “then” part of the sentence.")
        case "answer_cmd": cause = String(localized: "\(opening) because it answers the command \(x): do that, and this follows.")
        case "joined":
            cause = follows == "same" ? String(localized: "\(opening) because it is joined to \(x), which is \(stateWord) too.")
                : String(localized: "\(opening) because it is joined to \(x), which stands in a \(stateWord) place.")
        default: cause = String(localized: "\(opening): it is \(stateWord).")
        }
        return apart(cause, note)
    }

    // MARK: Fixed words

    /// The doer a past verb or a command carries, and what it means.
    static let doers: [String: (letters: String, meaning: String)] = [
        "1S": ("تُ", String(localized: "I")), "1P": ("نَا", String(localized: "we")),
        "2MS": ("تَ", String(localized: "you")), "2FS": ("تِ", String(localized: "you, to a woman")),
        "2D": ("تُمَا", String(localized: "the two of you")), "2MD": ("تُمَا", String(localized: "the two of you")),
        "2MP": ("تُمۡ", String(localized: "all of you")), "2FP": ("تُنَّ", String(localized: "all of you, to women")),
        "3MP": ("وا", String(localized: "they")), "3MD": ("ا", String(localized: "the two of them")),
        "3FD": ("تَا", String(localized: "the two of them, feminine")), "3FP": ("نَ", String(localized: "they, for women")),
    ]

    private var fixedSentence: String {
        if job.hasPrefix("past_") { return pastSentence }
        if job.hasPrefix("cmd_") { return commandSentence }
        switch job {
        case "women": return other == "you"
            ? String(localized: "This nūn means “you”, said to women. It is the doer, not an ending, so it never drops.")
            : String(localized: "This nūn means “they”, the women. It is the doer, not an ending, so it never drops.")
        case "emph": return sign == "emph_light"
            ? String(localized: "The nūn at the end adds force, and is written here as a tanwīn: “surely”. The verb takes a fatḥah to join it.")
            : String(localized: "The nūn with the shaddah adds force: “surely”. The verb takes a fatḥah to join it.")
        // Nouns that keep one ending
        case "ayyuha": return String(localized: "A word that is called with “O”, and that nothing completes, is fixed on a ḍammah. So أَيُّ has one, and the هَا after it only calls for attention.")
        case "allahumma": return String(localized: "It means “O Allah”. A name that is called is fixed on a ḍammah, and the مَّ at the end stands in place of “O”.")
        case "voc_one":
            let why = String(localized: "A word that is called with “O”, and that nothing completes, is fixed on a ḍammah.")
            return show == .mark ? why : apart(why, nounSign)
        case "la_kind":
            return show == .mark ? String(localized: "It ends in a fatḥah without tanwīn because of the \(x) before it: this \(bareX) denies the whole kind, “no … at all”.")
                : apart(String(localized: "The \(x) before it denies the whole kind, “no … at all”, and fixes this word on its fatḥah."), sign == "alif" ? nounSign : String(localized: "This word shows a fatḥah with a yāʾ."))
        case "cutoff": return String(localized: "It is fixed on a ḍammah, because the word that completes it is understood and not said: before that, after that.")
        case "haythu": return String(localized: "It always ends in a ḍammah. حَيۡثُ, “where”, never changes its ending.")
        case "thatday": return String(localized: "It is two words in one, as in “on that day”. The tanwīn stands for a sentence that is understood: the day when that happens.")
        case "now": return String(localized: "It always ends in a fatḥah. This word, “now”, never changes its ending.")
        case "num_first", "num_second": return String(localized: "The numbers from 11 to 19 are two words made into one, and both parts end in a fatḥah wherever they stand.")
        case "motherson": return String(localized: "“Son of my mother” is said here as one word, and it is fixed on a fatḥah.")
        case "small":
            switch sign {
            case "time": return String(localized: "A word of time like this one never changes its ending.")
            case "place": return String(localized: "A word of place like this one never changes its ending.")
            case "howmany": return String(localized: "This word for “how many” never changes its ending.")
            case "nameverb": return String(localized: "It is a word that does the work of a verb, and it never changes its ending.")
            default: return String(localized: "A word like this one never changes its ending.")
            }
        // Small words
        case "letters": return String(localized: "These are letters, read by their names. They have no ending that changes.")
        case "pron": return joined(String(localized: "A pronoun never changes its ending. It is \(own ?? bareX) wherever it stands."))
        case "pron_iyya": return joined(String(localized: "A pronoun never changes its ending. إِيَّا carries it when it comes before its verb or stands apart from it."))
        case "pron_prep": return joined(String(localized: "It is two words in one, the preposition \(x) and the pronoun \(own ?? quoted(1)). Neither ever changes its ending."))
        case "prep_pron": return joined(String(localized: "It is two words in one, the preposition \(x) and the pronoun \(own ?? quoted(1)). Neither ever changes its ending."))
        case "rel": return joined(String(localized: "A word like this one never changes its ending. It is \(own ?? bareX) wherever it stands."))
        case "rel_prep": return joined(String(localized: "It is two words in one, \(x) and \(own ?? quoted(1)). Neither ever changes its ending."))
        case "dem": return joined(String(localized: "A word that points, like “this” and “that”, never changes its ending."))
        case "dem_prep": return joined(String(localized: "It is two words in one, \(x) and \(own ?? quoted(1)). Neither ever changes its ending."))
        case "prep": return quotes.count > 1
            ? joined(String(localized: "A preposition never changes its ending. It is what makes \(quoted(1)) majrūr."))
            : joined(String(localized: "A preposition never changes its ending."))
        case "inna": return quotes.count > 1
            ? String(localized: "It never changes its own ending. It is what makes \(quoted(1)) manṣūb.")
            : String(localized: "It never changes its own ending. It makes the first half of its sentence manṣūb.")
        case "inna_pron": return String(localized: "It is two words in one, \(x) and the pronoun \(quoted(1)). Neither ever changes its ending.")
        case "innama": return String(localized: "It is \(x) with a مَا after it. That مَا stops it from changing the words that follow.")
        case "makes_n": return joined(String(localized: "It never changes its own ending. It is what makes \(quoted(1)) manṣūb."))
        case "makes_z": return joined(String(localized: "It never changes its own ending. It is what makes \(quoted(1)) majzūm."))
        case "makes_lakind": return String(localized: "It never changes its own ending. It denies the whole kind, and gives \(quoted(1)) its fatḥah without tanwīn.")
        case "makes_laysa": return String(localized: "It never changes its own ending. It works like لَيۡسَ here, and makes \(quoted(1)) manṣūb.")
        case "makes_exc": return String(localized: "It never changes its own ending. It is what makes \(quoted(1)) manṣūb.")
        case "not": return joined(String(localized: "It only says “not”. It never changes its ending, and it changes nothing after it."))
        case "qadword": return joined(String(localized: "It only makes the verb more certain. It never changes its ending, and it changes nothing after it."))
        case "sawfaword": return String(localized: "It only puts the verb in the future. It never changes its ending, and it changes nothing after it.")
        case "joiner": return joined(String(localized: "It never changes its own ending. It joins the word after it to the one before, so the two share one state."))
        case "askword": return joined(String(localized: "A question word never changes its ending, except أَيّ."))
        case "idhan": return String(localized: "It never changes its ending. What looks like a tanwīn is the nūn of إِذَنۡ, “then”.")
        case "two": return String(localized: "It is two words in one, \(x) and \(quoted(1)). Neither ever changes its ending.")
        case "two_governs_a": return String(localized: "It is two words in one, \(x) and \(quoted(1)). Neither changes its own ending, and \(bareX) is what makes \(quoted(2)) manṣūb.")
        case "two_governs_z": return String(localized: "It is two words in one, \(x) and \(quoted(1)). Neither changes its own ending, and they are what makes \(quoted(2)) majzūm.")
        default: return joined(String(localized: "A small word like this one never changes its ending."))
        }
    }

    /// A small word that borrowed a vowel to meet the quiet letter after it: مِنۡ read as مِنَ.
    private func joined(_ sentence: String) -> String {
        guard let own else { return sentence }
        switch sign {
        case "join_a": return apart(sentence, String(localized: "By itself it is \(own), and the fatḥah is only there to join it to the next word."))
        case "join_u": return apart(sentence, String(localized: "By itself it is \(own), and the ḍammah is only there to join it to the next word."))
        case "join_i": return apart(sentence, String(localized: "By itself it is \(own), and the kasrah is only there to join it to the next word."))
        default: return sentence
        }
    }

    private var pastSentence: String {
        let rule = String(localized: "A past verb never changes for the word before it.")
        switch job {
        case "past_he":
            return sentences(rule, sign == "hid_alif" ? String(localized: "For “he” a fatḥah is due, and it does not show, because an alif cannot carry a vowel.")
                : String(localized: "For “he” it ends in a fatḥah."))
        case "past_she":
            switch sign {
            case "join_i", "join_a": return apart(sentences(rule, String(localized: "For “she” it ends in a quiet تۡ.")), String(localized: "The vowel you see is only there to join it to the next word."))
            case "merge": return sentences(rule, String(localized: "For “she” it ends in a quiet تۡ, which runs into the next word here."))
            default: return sentences(rule, String(localized: "For “she” it ends in a quiet تۡ."))
            }
        default:
            guard let doer = Self.doers[job.components(separatedBy: "_").last ?? ""] else { return rule }
            return sentences(rule, job.hasPrefix("past_pass_")
                ? String(localized: "It ends in \(doer.letters), “\(doer.meaning)”, the one it was done to.")
                : String(localized: "It ends in \(doer.letters), “\(doer.meaning)”, the doer."))
        }
    }

    private var commandSentence: String {
        let rule = String(localized: "A command never changes for the word before it.")
        switch job {
        case "cmd_one":
            switch sign {
            case "weak": return sentences(rule, String(localized: "To one man its weak last letter drops."))
            case "dbl": return sentences(rule, String(localized: "To one man it ends in a sukūn. The last letter is doubled, so it takes a light fatḥah instead."))
            case "join_i", "join_a", "join_u": return apart(sentences(rule, String(localized: "To one man it ends in a sukūn.")), String(localized: "The vowel you see is only there to join it to the next word."))
            case "merge": return sentences(rule, String(localized: "To one man it ends in a sukūn. It is not written, because the last letter runs into the next one."))
            case "emph": return sentences(rule, String(localized: "The nūn with the shaddah adds force, and the verb takes a fatḥah to join it."))
            default: return sentences(rule, String(localized: "To one man it ends in a sukūn."))
            }
        case "cmd_2FS": return sentences(rule, String(localized: "To one woman it ends in ي."))
        case "cmd_2MD", "cmd_2D": return sentences(rule, String(localized: "To two it ends in ا."))
        case "cmd_2FP": return sentences(rule, String(localized: "To women it ends in نَ."))
        default: return sentences(rule, String(localized: "To more than one it ends in وا."))
        }
    }
}

// MARK: - One step further

extension WordEnding.State {
    var name: String {
        switch self {
        case .marfu: return String(localized: "Marfūʿ")
        case .mansub: return String(localized: "Manṣūb")
        case .majrur: return String(localized: "Majrūr")
        case .majzum: return String(localized: "Majzūm")
        case .fixed: return String(localized: "Mabnī")
        }
    }

    var arabic: String {
        switch self {
        case .marfu: return "مَرۡفُوع"
        case .mansub: return "مَنۡصُوب"
        case .majrur: return "مَجۡرُور"
        case .majzum: return "مَجۡزُوم"
        case .fixed: return "مَبۡنِيّ"
        }
    }
}

extension WordEnding {
    var stateName: String { state.name }
    var stateArabic: String { state.arabic }

    /// What the state's name means, in plain words.
    var stateMeaning: String {
        switch state {
        case .marfu: return isVerb ? String(localized: "The u-case: a present verb on its own")
            : String(localized: "The u-case: the doer, and both halves of a noun sentence")
        case .mansub:
            if isVerb { return String(localized: "The a-case: a present verb after an or lan") }
            return job == "obj" || job == "obj_hid" ? String(localized: "The a-case: the object, the one the action falls on")
                : String(localized: "The a-case: the object, the word after inna, and words that say how, when or why")
        case .majrur: return String(localized: "The i-case: after a preposition, and the owner in “the … of …”")
        case .majzum: return String(localized: "The stop: a present verb after lam, or a lā that forbids")
        case .fixed where job == "la_kind": return String(localized: "Fixed on a fatḥah, for as long as this لَا stands before it")
        case .fixed where job == "cutoff": return String(localized: "Fixed on a ḍammah, for as long as what completes it is left out")
        case .fixed: return String(localized: "Fixed: no word before it can change its ending")
        }
    }

    /// Behind the reason: the two explanations when there are two, else the rule of the word's job.
    var reasonDetails: [String] {
        guard !hasTwoReadings else {
            return [String(localized: "One: \(reason(of: job))"), String(localized: "Two: \(reason(of: other))")]
        }
        return [jobDetail ?? String(localized: "Pronouns, prepositions and most small words are fixed. Their place in the sentence can change, and the ending does not.")]
    }

    /// Behind the way it shows: the rule of a letter that stands for a mark, or of a mark that cannot be said.
    var signDetails: [String] { signDetail.map { [$0] } ?? [] }

    private var jobDetail: String? {
        switch job {
        case "gen": return String(localized: "\(bareX) is a preposition: a small word that ties a noun to the rest. Every noun it governs is majrūr, and the usual sign is a kasrah.")
        case "oath": return String(localized: "An oath in Arabic begins with وَ, بِ or تَ, and the word sworn by is majrūr.")
        case "poss": return String(localized: "When two nouns stand together as “the … of …”, the second is always majrūr, whatever the first one is. Arabic calls this iḍāfah.")
        case "poss_z": return String(localized: "Words like “before”, “under” and “between” are nouns in Arabic. So the word after them completes them, as in “the … of …”, and is majrūr.")
        case "subj": return String(localized: "The doer, in Arabic the fāʿil, comes after its verb and is marfūʿ. The usual sign is a ḍammah.")
        case "pass": return String(localized: "When a verb does not say who did it, as in “it was sent down”, its object moves into the doer’s place and takes the doer’s state.")
        case "obj": return String(localized: "The object, in Arabic the mafʿūl bihi, is the one the action falls on. It is manṣūb, and the usual sign is a fatḥah.")
        case "obj_hid": return String(localized: "Arabic leaves a verb out when the listener knows it, such as “remember” or “We sent”. Its object keeps its ending.")
        case "adj", "adj_place": return String(localized: "A describing word copies the state of the noun it describes. It also follows it in having al- or not.")
        case "app": return String(localized: "A second name for the same thing, or a clearer one, copies the state of the first. Arabic calls it badal.")
        case "named": return String(localized: "After هَٰذَا, ذَٰلِكَ and words like them, a noun with al- says what is being pointed at. The pointing word never changes its ending, so this noun shows the state of the two.")
        case "stress": return String(localized: "Words such as كُلّ and أَجۡمَعُونَ stress the one before them, “all of them”, and copy its state.")
        case "conj", "conj0", "joiner": return String(localized: "Words like وَ, فَ, ثُمَّ and أَوۡ join two words, and the second copies the state of the first.")
        case "khabar", "khabar_first", "mubtada", "half":
            return String(localized: "A noun sentence has two halves: the one it is about, the mubtadaʾ, and what it tells, the khabar. Both are marfūʿ when nothing before them changes them.")
        case "mubtada_late": return String(localized: "A noun sentence has two halves: the one it is about, the mubtadaʾ, and what it tells, the khabar. When the khabar is a phrase such as “in it” or “for them”, it may come first.")
        case "inna_s", "inna_k", "inna", "inna_pron":
            return String(localized: "The word إِنَّ and its sisters, أَنَّ, لَٰكِنَّ, كَأَنَّ, لَعَلَّ and لَيۡتَ, make the first half of a noun sentence manṣūb. The second half stays marfūʿ.")
        case "innama": return String(localized: "By itself إِنَّ makes the noun after it manṣūb. With this مَا the noun stays marfūʿ, and the meaning becomes “only”.")
        case "kana_s", "kana_k", "ma_s", "ma_k", "makes_laysa":
            return String(localized: "The verb كَانَ and its sisters, such as لَيۡسَ and أَصۡبَحَ, do the opposite of إِنَّ: the first half of the sentence stays marfūʿ, and the second becomes manṣūb.")
        case "hal": return String(localized: "Ask “how?” or “in what state?”, and this word answers. Arabic calls it ḥāl, and it is always manṣūb.")
        case "tam": return String(localized: "It often follows a number or a comparison, as in “thirty nights” or “more in wealth”. Arabic calls it tamyīz.")
        case "mutlaq": return String(localized: "It is most often a noun made from the verb’s own root, as in فَتَحۡنَا لَكَ فَتۡحٗا (48:1). Arabic calls it mafʿūl muṭlaq.")
        case "prp": return String(localized: "Ask “why?”, and this word answers. Arabic calls it mafʿūl li-ajlih, and it is always manṣūb.")
        case "exc", "illa", "makes_exc": return String(localized: "After إِلَّا a noun is manṣūb when the sentence before it is complete and has no “not” in it. With a “not”, it may take the state of the word it stands in for.")
        case "zarf": return String(localized: "Ask “when?” or “where?”, and this word answers. It is manṣūb unless a preposition comes before it.")
        case "voc", "voc_poss", "voc_any", "voc_one", "ayyuha", "allahumma", "called":
            return String(localized: "A call that another word completes is manṣūb, as in يَٰٓأَهۡلَ ٱلۡكِتَٰبِ (3:64). A call to one by name is fixed on a ḍammah, as in يَٰنُوحُ (11:32).")
        case "la_kind", "makes_lakind": return String(localized: "This لَا comes before a word without al-, as in لَا رَيۡبَۛ فِيهِ (2:2), “there is no doubt in it at all”.")
        case "cutoff": return String(localized: "When the word that completes it is said, its ending changes again: مِن قَبۡلِ and مِن قَبۡلِهِۦ.")
        case "ayy": return String(localized: "Every other question word keeps one ending, such as مَا, مَن, كَيۡفَ and أَيۡنَ.")
        case "unsure", "?": return String(localized: "A sentence can be read in more than one way, and the books of iʿrāb do not always choose the same one. The word itself is recited the same in all of them.")
        case "dual_fixed": return String(localized: "Words that point, such as هَٰذَا and ٱلَّذِي, keep one ending. For two they change: وَٱلَّذَانِ (4:16), ٱلَّذَيۡنِ (41:29).")
        case "idhan": return String(localized: "The word إِذٗا, “then” or “in that case”, answers what was said before it. The mushaf writes its nūn as a tanwīn on an alif.")
        case "thatday": return String(localized: "The second word in it is إِذۡ, “when”. Arabic leaves out the sentence that would follow, and a tanwīn stands in its place.")
        case "num_first", "num_second": return String(localized: "Only twelve is different. Its first part changes like any word for two: ٱثۡنَا (9:36), ٱثۡنَيۡ (5:12).")
        case "motherson": return String(localized: "These are Hārūn’s words to Mūsā: ٱبۡنَ أُمَّ (7:150) and يَبۡنَؤُمَّ (20:94). The “my” is left out.")
        // Verbs
        case "free", "qad", "ask", "sa", "sawfa", "ma", "in_neg", "qadword", "sawfaword":
            return String(localized: "Two kinds of words change a present verb. Words like لَن give it a fatḥah, and words like لَمۡ give it a sukūn. With neither before it, a ḍammah stays. A verb is never majrūr: that state belongs to nouns.")
        case "la", "not": return String(localized: "Another لَا forbids: “do not!” That one does change the verb, and the ḍammah becomes a sukūn, as in لَا تَحۡزَنۡ, “do not grieve” (9:40).")
        case "an", "an_la", "lan", "kay", "makes_n", "two_governs_a": return String(localized: "Small words like أَن, لَن and كَيۡ make the present verb after them manṣūb. Its usual sign is a fatḥah.")
        case "li": return String(localized: "This لِ means “so that”, or adds force after “it was never for …”. An أَن is understood after it, and that is what makes the verb manṣūb.")
        case "hatta", "fa", "waw", "aw": return String(localized: "An أَن is understood after this word, and that is what makes the verb manṣūb.")
        case "makes_z", "two_governs_z": return String(localized: "Words like لَمۡ and إِن, and a لَا that forbids, make the present verb after them majzūm. Its usual sign is a sukūn.")
        case "lam": return String(localized: "The word لَمۡ does two things: it takes the ḍammah away, and it moves the meaning to the past, “did not”.")
        case "lamma": return String(localized: "This لَمَّا means “not yet”. Like لَمۡ, it takes the ḍammah away and moves the meaning to the past.")
        case "forbid": return String(localized: "Another لَا only says “not”, and changes nothing: the verb after it keeps its ḍammah, as in لَا تَأۡخُذُهُۥ سِنَةٞ (2:255).")
        case "let": return String(localized: "This لِ asks for something to be done. After وَ or فَ it loses its own vowel and is read لۡ.")
        case "cond", "answer": return String(localized: "Words like إِن, مَن and مَا make a condition. The verb of the “if” part and the verb of the “then” part are both majzūm.")
        case "answer_cmd": return String(localized: "A verb that follows from a command is majzūm, as if the sentence said “if you do that, then …”.")
        case "joined": return String(localized: "Words like وَ, فَ and أَوۡ join two verbs, and the second copies the state of the first.")
        case "women": return String(localized: "Before this nūn a present verb always has a sukūn, whatever comes ahead of it. Even after أَن it stays: إِلَّآ أَن يَعۡفُونَ, “unless the women forgo it” (2:237).")
        case "emph": return String(localized: "This is not the nūn of يُؤۡمِنُونَ. It comes after an oath, a promise or a “do not”, often with a لَ in front of the verb.")
        // Small words
        case "pron", "pron_iyya", "pron_prep", "prep_pron", "prep", "rel", "rel_prep", "dem", "dem_prep", "two":
            return String(localized: "Pronouns, prepositions and most small words are fixed. Their place in the sentence can change, and the ending does not.")
        case "letters": return String(localized: "Some surahs open with letters like these. Allah knows best what He means by them.")
        default:
            if job.hasPrefix("past_") { return String(localized: "What changes its ending is only who did it: خَلَقَ, He created; خَلَقُواْ, they created (13:16); خَلَقۡنَا, We created (15:26).") }
            if job.hasPrefix("cmd_") { return String(localized: "Told to more than one, it ends in a wāw or an alif, and like the Five Verbs it has no nūn: ٱقۡرَءُواْ, “recite, all of you” (69:19).") }
            return nil
        }
    }

    private var signDetail: String? {
        if hasSmallMeem { return String(localized: "A nūn sound before a ب is recited as an “m”. Tajwīd calls this iqlāb, and the small meem is there to remind you.") }
        switch sign {
        case "alif": return String(localized: "Words such as مُوسَىٰ and ٱلۡهُدَىٰ end in a long ā, so they sound the same in all three cases. The ending is understood, and Arabic calls it muqaddar.")
        case "alif_tan": return String(localized: "In هُدٗى and فَتٗى the alif at the end is written and not read, and the tanwīn stands before it. They sound the same in all three cases.")
        case "ya": return String(localized: "On a yāʾ like this one only the fatḥah is light enough to say. The ḍammah and the kasrah are understood, and Arabic calls that muqaddar.")
        case "ya_cut": return isVerb
            ? String(localized: "The mushaf leaves this yāʾ out, and the word is read without it. This is not the dropping that لَمۡ causes, so the verb is still marfūʿ.")
            : String(localized: "A noun like this ends in a yāʾ that is often left out. With a fatḥah it comes back, as in هَادِيٗا (25:31).")
        case "my": return String(localized: "“My” is a ي, and the letter before a ي like this takes a kasrah to match it. So the word sounds the same in all three cases.")
        case "my_cut": return String(localized: "“My” is a ي, and the letter before it takes a kasrah to match it. The mushaf often leaves the ي out, above all in a call: رَبِّ, “my Lord” (3:35).")
        case "my_alif": return String(localized: "In a cry of grief or wonder, the ي of “my” can turn into an alif, as in يَٰٓأَسَفَىٰ, “oh, my sorrow” (12:84).")
        case "my_run": return String(localized: "Two of the same letter meet, the first one with no vowel, so they are said as one letter with a shaddah.")
        case "merge", "merge_n": return String(localized: "A letter with no vowel runs into the next one when the two are the same, or close to each other in the mouth. They are said as one letter with a shaddah. Tajwīd calls this idghām.")
        case "yaku": return String(localized: "The verb يَكُن, “he is”, is so common that its nūn may drop after a word like لَمۡ. It only does so when the next letter has a vowel.")
        case "dbl", "dbl_i": return String(localized: "A doubled letter is two letters in one, and the first already has a sukūn. Two sukūns cannot meet, so the second takes a light vowel.")
        case "nun_w2", "nun_w3", "nun_a2", "nun_a3", "nun_y", "nun_my", "nun_merge":
            return String(localized: "It is one of the Five Verbs, the forms for “they”, “you all”, “you two”, “those two”, and “you” to a woman. They show their state with a nūn: it stays in the u-case, and drops after words like لَن and لَمۡ, as in لَن تَفۡعَلُواْ (2:24).")
        case "nun_emph": return String(localized: "It is one of the Five Verbs, so it has a nūn of its own in the u-case. Three of them in a row are too many to say, so its own nūn drops before the one that adds force.")
        case "cut_w2", "cut_w3": return String(localized: "It is one of the Five Verbs. They show no vowel at the end, so losing the nūn is the sign. An alif after the wāw is spelling only and is not read.")
        case "cut_a2", "cut_a3", "cut_y", "cut_emph": return String(localized: "It is one of the Five Verbs. They show no vowel at the end, so losing the nūn is the sign.")
        case "hid_alif" where isVerb && state != .fixed, "hid_waw", "hid_ya", "weak":
            return String(localized: "When a verb ends in a wāw, a yāʾ or an alif, its ḍammah is only understood. After لَمۡ that last letter itself drops: يَخۡشَىٰ, he fears, becomes وَلَمۡ يَخۡشَ (9:18).")
        case "dual", "dual_cut": return String(localized: "A word for two changes a letter and not a mark: an alif when marfūʿ, a yāʾ when manṣūb or majrūr. The kasrah on its nūn is always there and says nothing about its state.")
        case "smp", "smp_cut": return String(localized: "A plural of this kind changes a letter and not a mark: -ūn when marfūʿ, -īn when manṣūb or majrūr. The fatḥah on its nūn is always there and says nothing about its state.")
        case "aat": return String(localized: "So a kasrah at the end does not always mean majrūr. In ٱلسَّمَٰوَٰتُ (19:90), where the word is the doer, it has its ḍammah like any other.")
        case "dip": return String(localized: "Some nouns take no tanwīn and no kasrah: many names, some plurals, and words shaped like “greater”. When al- comes before such a word, or another word completes it, the kasrah returns.")
        case "five": return String(localized: "The Five Nouns are the words for father, brother, father-in-law, mouth, and “owner of”. They change a long letter and not a mark: a wāw, an alif or a yāʾ.")
        default: return nil
        }
    }

    /// The lesson of the course that explains it best: the one about the sign where the sign is special, else the job's.
    var lesson: ArabicGrammarTopic { signLesson ?? jobLesson }

    private var signLesson: ArabicGrammarTopic? {
        switch sign {
        case "nun_w2", "nun_w3", "nun_a2", "nun_a3", "nun_y", "nun_my", "nun_merge", "nun_emph", "cut_w2", "cut_w3", "cut_a2", "cut_a3", "cut_y", "cut_emph": return .fiveVerbs
        case "hid_alif", "hid_waw", "hid_ya", "weak": return isVerb ? .weakVerbs : .endings
        case "aat": return .plurals
        case "dip": return .diptotes
        case "five": return .fiveNouns
        default: return nil
        }
    }

    var jobLesson: ArabicGrammarTopic {
        switch job {
        case "prep": return .harf
        case "poss", "poss_z", "cutoff": return .idaafah
        case "subj", "pass": return .verbal
        case "obj", "obj_hid", "mutlaq", "prp", "zarf": return .objects
        case "adj", "adj_place": return .adjectives
        case "named" where other == "khabar": return .nominal
        case "named", "dem", "dem_prep", "rel", "rel_prep", "dual_fixed": return .pointing
        case "conj", "conj0", "joiner": return .andThenNot
        case "khabar", "khabar_first", "mubtada", "mubtada_late", "half": return .nominal
        case "inna_s", "inna_k", "inna", "inna_pron", "innama": return .inna
        case "kana_s", "kana_k", "ma_s", "ma_k", "makes_laysa": return .kaana
        case "hal", "tam": return .haalTamyeez
        case "exc", "illa", "makes_exc": return .exception
        case "la_kind", "makes_lakind", "not", "askword", "ayy": return .negation
        case "num_first", "num_second": return .counting
        case "cond", "answer": return .conditional
        case "women", "emph": return .present
        case "pron", "pron_iyya": return .pronouns
        case "pron_prep", "prep_pron": return .attachedPronouns
        case "app", "stress": return .noun
        default: break
        }
        if job.hasPrefix("past_") { return .verb }
        if job.hasPrefix("cmd_") { return .verb }
        return isVerb || job == "makes_n" || job == "makes_z" || job.hasPrefix("two_governs") || job == "qadword" || job == "sawfaword" ? .moods : .endings
    }
}

// MARK: - Two sukūns

/// A word that ends in a sukūn of its own and borrows a vowel, because the next word opens on hamzat al-waṣl:
/// إِنۡ and ٱمۡرُؤٌاْ are read إِنِ ٱمۡرُؤٌاْ. 1,997 words of the Hafs text, 46 of them a tanwīn, whose nūn is heard and not
/// written. The pack marks 1,425 of them; the others (كُمۡ, هُمۡ, the wāw of “they”, إِذۡ) are read off the word.
struct WordJoin: Equatable {
    enum Vowel: String, CaseIterable { case kasrah, dammah, fathah, nun }

    let vowel: Vowel
    /// The word as it stands on the page, and as it is when you stop on it.
    let word: String
    let own: String
    let next: String
    /// What a tanwīn is heard as: “-uni”.
    let heard: String

    init?(ending: WordEnding, tokens: [String], at index: Int) {
        guard tokens.indices.contains(index),
              let after = tokens.dropFirst(index + 1).first(where: { $0 != "۞" && $0 != "۩" }),
              after.unicodeScalars.first == "\u{0671}" else { return nil }
        var letters = Array(GrammarWordFacts.withoutStops(tokens[index]).unicodeScalars)
        // The shaddah a word takes from the one before it (مِّنَ) is not its own.
        if letters.count > 2, letters[1] == "\u{0651}" { letters.remove(at: 1) }
        guard letters.count > 1, let last = letters.last else { return nil }
        let sukoon: Unicode.Scalar = "\u{06E1}"
        func text(_ scalars: [Unicode.Scalar]) -> String { String(String.UnicodeScalarView(scalars)) }

        next = GrammarWordFacts.withoutStops(after)
        word = text(letters)
        if ["un", "an", "in"].contains(ending.sign) || ending.job == "thatday" {
            vowel = .nun
            own = word
            heard = ending.sign == "un" ? "-uni" : ending.sign == "an" ? "-ani" : "-ini"
            return
        }
        heard = ""
        // The wāw of “they”, with the alif that is only written after it: ٱشۡتَرَوُاْ.
        if letters.count > 4, Array(letters.suffix(4)) == ["\u{0648}", "\u{064F}", "\u{0627}", "\u{0652}"] {
            vowel = .dammah
            letters[letters.count - 3] = sukoon
            own = text(letters)
            return
        }
        switch last {
        case "\u{0650}": vowel = .kasrah
        case "\u{064F}": vowel = .dammah
        case "\u{064E}": vowel = .fathah
        default: return nil
        }
        let before = letters[letters.count - 2]
        // كُمُ, هُمُ, هِمُ and تُمُ, unless the ḍammah is the word's own case.
        let isPronoun = vowel == .dammah && before == "\u{0645}" && letters.count > 3
            && ["\u{064F}", "\u{0650}"].contains(letters[letters.count - 3])
            && ["\u{0643}", "\u{0647}", "\u{062A}"].contains(letters[letters.count - 4])
            && !(ending.attached.isEmpty && ending.sign == "u")
        let isSmallWord = vowel == .kasrah && ending.state == .fixed && ["", "time"].contains(ending.sign)
            && ["two", "small", "word"].contains(ending.job)
        let isDual = vowel == .kasrah && before == "\u{064A}" && ending.sign == "dual_cut"
        guard ending.sign.hasPrefix("join") || isPronoun || isSmallWord || isDual else { return nil }
        own = text(letters.dropLast() + [sukoon])
    }

    var sentence: String {
        switch vowel {
        case .nun: return String(localized: "A tanwīn ends in a hidden nūn with a sukūn. The ٱ after it is silent, so another sukūn would follow at once. Two sukūns cannot meet, so the nūn is read with a kasrah: “\(heard)”.")
        case .kasrah: return String(localized: "By itself it is \(own), with a sukūn. The ٱ after it is silent, so another sukūn would follow at once. Two sukūns cannot meet, so the first becomes a kasrah.")
        case .dammah: return String(localized: "By itself it is \(own), with a sukūn. The ٱ after it is silent, so another sukūn would follow at once. Two sukūns cannot meet, so the first becomes a ḍammah.")
        case .fathah: return String(localized: "By itself it is \(own), with a sukūn. The ٱ after it is silent, so another sukūn would follow at once. Two sukūns cannot meet, so the first becomes a fatḥah.")
        }
    }

    var details: [String] {
        [String(localized: "The ٱ is hamzat al-waṣl. You say it only when you begin with it. When you read on, you skip it, and the letter after it has no vowel of its own."),
         vowel == .nun ? String(localized: "This nūn is heard and not written. Stop on the word, and it is gone.")
            : String(localized: "Stop on the word, and the sukūn is back: you say \(own).")]
    }
}

private extension WordJoin.Vowel {
    var title: String {
        switch self {
        case .kasrah: return String(localized: "A kasrah")
        case .dammah: return String(localized: "A ḍammah")
        case .fathah: return String(localized: "A fatḥah")
        case .nun: return String(localized: "A nūn with a kasrah")
        }
    }

    var place: String {
        switch self {
        case .kasrah: return String(localized: "After most words")
        case .dammah: return String(localized: "After كُمۡ, هُمۡ and تُمۡ, and after the wāw of “they”")
        case .fathah: return String(localized: "After مِنۡ, when al- follows")
        case .nun: return String(localized: "After a tanwīn")
        }
    }

    var example: String {
        switch self {
        case .kasrah: return "إِنِ ٱمۡرُؤٌاْ"
        case .dammah: return "عَلَيۡكُمُ ٱلصِّيَامُ"
        case .fathah: return "وَمِنَ ٱلنَّاسِ"
        case .nun: return "نُوحٌ ٱبۡنَهُۥ"
        }
    }
}

// MARK: - The cards

/// The cards of a word's ending, one for each explanation, from the nearest to the widest: why it ends as it does, the
/// vowel that joins it to the next word, how the ending shows, where to look when a pronoun is attached, the word before
/// it, the person in it, and the name of its state. Each says its one thing in a line or two; a tap opens the rest of it
/// in a card out of it (Abu, 2027-01-01: "make like each explanation a separate card easy to read ... click on a popover
/// to learn more").
struct WordEndingCards: View {
    @Environment(\.appearance) private var appearance

    let ending: WordEnding
    var join: WordJoin?
    /// A name or a borrowed word, whose endings have a reason of their own.
    var name: RootlessWord?
    /// The word itself, for the cards about the word before it and the person in its ending.
    var location: WordLocation?
    var grammar: WordGrammar?
    let fontName: String
    let onOpenWord: (WordLocation) -> Void

    /// How the ending shows, in words, unless all it says is that a vowel joins the next word: that has its own card.
    private var shows: String? {
        guard ending.parts.count > 1, join == nil || !ending.sign.hasPrefix("join") else { return nil }
        return ending.parts[1]
    }

    var body: some View {
        EndingCard(id: "why", isLead: true, title: String(localized: "WHY IT ENDS THIS WAY"),
                   heading: ending.hasTwoReadings ? String(localized: "Two Explanations") : String(localized: "The Rule"),
                   door: .lesson(shows == nil ? ending.lesson : ending.jobLesson)) { _ in
            QuotedArabicText(ending.parts.first ?? "", .body, weight: .semibold)
                .foregroundStyle(.primary)
        } more: { _ in
            paragraphs(ending.reasonDetails + (shows == nil ? ending.signDetails : []))
        }

        if let join {
            EndingCard(id: "join", title: String(localized: "THE VOWEL THAT JOINS"), heading: String(localized: "Two Sukūns Cannot Meet"),
                       door: .wasl(join.vowel == .nun ? "tanween" : "sukoon")) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    WordJoinLine(join: join, fontName: fontName)
                    line(join.sentence)
                }
            } more: { _ in
                paragraphs(join.details)
                VStack(spacing: 0) {
                    ForEach(WordJoin.Vowel.allCases, id: \.self) { vowel in
                        EndingRow(title: vowel.title, caption: vowel.place, arabic: vowel.example, fontName: fontName, isOn: vowel == join.vowel)
                    }
                }
            }
        }

        if let shows {
            EndingCard(id: "shows", title: String(localized: "HOW IT SHOWS"), heading: String(localized: "How It Works"),
                       door: .lesson(ending.lesson)) { _ in
                line(shows)
            } more: { _ in
                paragraphs(ending.signDetails)
            }
        }

        if let note = ending.attachedNote {
            EndingCard(id: "look", title: String(localized: "WHERE TO LOOK"), heading: String(localized: "A Pronoun at the End"),
                       door: .lesson(.attachedPronouns)) { _ in
                line(note)
            } more: { _ in
                paragraphs([String(localized: "Arabic writes “his”, “your” and “them” onto the end of a word. The word’s own ending stands right before them, in the middle of what you see, and they never change it.")])
            }
        }

        if let location {
            WordNeighborCards(location: location, ending: ending, grammar: grammar, fontName: fontName, onOpenWord: onOpenWord)
        }

        EndingCard(id: "state", title: String(localized: "THE NAME FOR IT"), heading: String(localized: "The Five States"),
                   door: .lesson(ending.isVerb ? .moods : .endings)) { _ in
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ending.stateName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    line(ending.stateMeaning)
                }
                Spacer(minLength: 8)
                Text(ending.stateArabic)
                    .font(.custom(fontName, size: 26))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(appearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .layoutPriority(1)
            }
        } more: { _ in
            paragraphs([String(localized: "Arabic has a name for each way a word can end. The mark beside it is the usual one.")])
            VStack(spacing: 0) {
                ForEach(WordEnding.State.allCases, id: \.self) { state in
                    EndingRow(title: state.name, caption: state.users, arabic: state.arabic, value: state.mark, fontName: fontName,
                              isOn: state == ending.state)
                }
            }
        }

        if let own = name?.ending {
            EndingCard(id: "name", title: String(localized: "WHICH ENDINGS IT TAKES"), heading: String(localized: "The Same Word Elsewhere"),
                       door: .lesson(own.refusesKasra ? .diptotes : .endings)) { _ in
                line(own.reason)
            } more: { close in
                if let why = own.why { paragraphs([why]) }
                if let name {
                    RootlessEndingExamples(word: name, fontName: fontName) { location in
                        close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onOpenWord(location) }
                    }
                }
            }
        }
    }

    private func line(_ text: String) -> some View {
        QuotedArabicText(text, .subheadline)
            .foregroundStyle(.primary)
    }

    @ViewBuilder
    private func paragraphs(_ texts: [String]) -> some View {
        ForEach(texts, id: \.self) { text in
            QuotedArabicText(text, .subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One explanation: its line to read, and the rest of it in a card out of it.
struct EndingCard<Face: View, More: View>: View {
    enum Door: Identifiable {
        case lesson(ArabicGrammarTopic)
        /// The page on hamzat al-waṣl, opened at one of its sections.
        case wasl(String)
        /// The page on the small letters.
        case smallLetters

        var id: String {
            switch self {
            case .lesson(let topic): return topic.rawValue
            case .wasl(let section): return "wasl-" + section
            case .smallLetters: return "smallLetters"
            }
        }

        var title: String {
            switch self {
            case .lesson(let topic): return String(localized: "Lesson: \(topic.title)")
            case .wasl: return String(localized: "Lesson: \(String(localized: "Hamzatul WaSl"))")
            case .smallLetters: return String(localized: "Lesson: \(String(localized: "Small Letters"))")
            }
        }
    }

    @Environment(\.appearance) private var appearance
    @State private var showsMore = false
    @State private var page: Door?
    @ScaledMetric(relativeTo: .footnote) private var markRoom: CGFloat = 26

    let id: String
    var isLead = false
    let title: String
    let heading: String
    let door: Door
    @ViewBuilder let face: (_ close: @escaping () -> Void) -> Face
    @ViewBuilder let more: (_ close: @escaping () -> Void) -> More

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            showsMore.toggle()
        } label: {
            StudyCard(title: title, titleInset: markRoom, isLead: isLead) {
                face { showsMore = false }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "info.circle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(14)
                    .accessibilityHidden(true)
                    // Out of the mark and not the whole card, which would leave it only the room above or below.
                    .cardPopover(isPresented: $showsMore) { card }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Explains what this means"))
        .sheet(item: $page) { page in
            SheetNavigationContainer { destination(page) }
                .smallMediumSheetPresentation(startLarge: true)
        }
        #if DEBUG
        // "-wordEndingOpen why|shows|before|who|join|look|name|state|small-alif|small-waw|small-yaa|small-nun|small-mim|small-sin|same|others": this card's popover, for screenshots.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-wordEndingOpen"), arguments.indices.contains(index + 1), arguments[index + 1] == id else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showsMore = true }
        }
        #endif
    }

    private var card: some View {
        VStack(spacing: 0) {
            LegendCardBody {
                VStack(alignment: .leading, spacing: 10) {
                    Text(heading)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    more { showsMore = false }
                }
            }
            Divider()
            Button {
                Settings.shared.hapticFeedback()
                showsMore = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { page = door }
            } label: {
                SwiftUI.Label(door.title, systemImage: "graduationcap")
            }
            .buttonStyle(.cardButton(tint: appearance.accent))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .popoverCardWidth(LegendMetrics.cardWidth)
    }

    @ViewBuilder
    private func destination(_ page: Door) -> some View {
        switch page {
        case .lesson(let topic): topic.pagedDestination.sheetDismissToolbar()
        case .wasl(let section): HamzatulWaslView(opensAt: section).sheetDismissToolbar()
        case .smallLetters: SmallLettersView().sheetDismissToolbar()
        }
    }
}

extension View {
    /// The word's own row is lit past its words, so every row of a card starts on one line with the card's title. Its
    /// corners follow the card's (16, less the 6 between them).
    func endingRowGround(_ isOn: Bool, _ accent: Color) -> some View {
        background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isOn ? accent.opacity(0.14) : .clear).padding(.horizontal, -8))
    }
}

/// A row of a card's table, lit when it is the word's own.
struct EndingRow: View {
    @Environment(\.appearance) private var appearance

    let title: String
    var caption: String = ""
    let arabic: String
    var value: String?
    let fontName: String
    let isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(value.map { "\(title) · \($0)" } ?? title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isOn ? appearance.accent : .primary)
                if !caption.isEmpty {
                    QuotedArabicText(caption, .caption)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Text(arabic)
                .font(.custom(fontName, size: 20))
                .arabicFontDesign(custom: true)
                .foregroundStyle(isOn ? appearance.accent : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .layoutPriority(1)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .padding(.vertical, 7)
        .endingRowGround(isOn, appearance.accent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// إِنۡ + ٱمۡرُؤٌاْ ← إِنِ ٱمۡرُؤٌاْ, on one line that shrinks as one.
private struct WordJoinLine: View {
    @Environment(\.appearance) private var appearance
    let join: WordJoin
    let fontName: String

    var body: some View {
        let result = Text(verbatim: "\(join.word) \(join.next)").foregroundColor(appearance.accent)
        let line = join.vowel == .nun ? result
            : Text(verbatim: join.own) + sign(" + ") + Text(verbatim: join.next) + sign(" \u{2190} ") + result
        line
            .font(.custom(fontName, size: 28))
            .arabicFontDesign(custom: true)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .studySpecimen()
            .environment(\.layoutDirection, .rightToLeft)
            .accessibilityHidden(true)
    }

    private func sign(_ text: String) -> Text {
        Text(verbatim: text).font(.subheadline).foregroundColor(.secondary)
    }
}

private extension WordEnding.State {
    /// The mark a word in this state usually ends in.
    var mark: String {
        switch self {
        case .marfu: return String(localized: "ḍammah")
        case .mansub: return String(localized: "fatḥah")
        case .majrur: return String(localized: "kasrah")
        case .majzum: return String(localized: "sukūn")
        case .fixed: return String(localized: "never changes")
        }
    }

    var users: String {
        switch self {
        case .marfu, .mansub: return String(localized: "Nouns and present verbs")
        case .majrur: return String(localized: "Nouns only")
        case .majzum: return String(localized: "Present verbs only")
        case .fixed: return String(localized: "Past verbs, commands and small words")
        }
    }
}
#endif
