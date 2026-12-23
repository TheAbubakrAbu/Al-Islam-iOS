import Foundation
import FoundationModels

// A Mac probe for Ask AI's theme answers: one small pass per facet of a hand-written theme (three
// to five passages, about ninety tokens of rules, one plain sentence per passage), then one pass
// that turns the facet sentences into a two-sentence opening. Prompt ideas are tried here in
// seconds, without building the app.
//
//   swiftc -O -parse-as-library facet.swift -o facet
//   ./facet <theme.json from facet_data.py> [one|flow]
//
//   one    one sentence per passage, a numbered line each (the form that stayed faithful)
//   flow   two or three flowing sentences for the facet, each ending with its passage numbers
//
// Prints one JSON object: the opening, and per facet its label, the model's lines and the seconds.

struct Passage: Decodable { var ref: String; var kind: String; var text: String }
struct Facet: Decodable { var label: String; var passages: [Passage] }
struct Theme: Decodable { var id: String; var title: String; var question: String; var facets: [Facet] }

let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

func ask(_ instructions: String, _ prompt: String, tokens: Int) async -> (String, Double) {
    let started = Date()
    let session = LanguageModelSession(model: model, instructions: instructions)
    do {
        let response = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0, maximumResponseTokens: tokens))
        return (response.content.trimmingCharacters(in: .whitespacesAndNewlines), Date().timeIntervalSince(started))
    } catch {
        return ("ERROR: \(String(describing: error).prefix(160))", Date().timeIntervalSince(started))
    }
}

@main
struct FacetProbe {
    static func main() async {
        let arguments = CommandLine.arguments
        guard arguments.count > 1, let data = FileManager.default.contents(atPath: arguments[1]),
              let theme = try? JSONDecoder().decode(Theme.self, from: data) else {
            print("usage: facet <theme.json> [one|flow]")
            return
        }
        let flow = arguments.count > 2 && arguments[2] == "flow"
        let rules = flow
            ? "You explain passages of the Quran and the hadith to a reader in plain words. Write two or three short sentences on what the numbered passages teach about the heading. Say only what the passages say. End each sentence with the numbers of the passages it rests on, like [1] or [2][3]. Do not name narrators or give references. No list, no heading."
            : "You explain passages of the Quran and the hadith to a reader in plain words. For each numbered passage write ONE short sentence on what it teaches about the heading. Say only what the passage says. Do not name narrators or give references. One line per passage, starting with its number in brackets."
        var facets: [[String: Any]] = []
        var said: [String] = []
        for facet in theme.facets.prefix(4) {
            let list = facet.passages.enumerated().map { index, passage in
                "[\(index + 1)] \(passage.kind == "verse" ? "Quran" : "Hadith"): \(passage.text)"
            }.joined(separator: "\n\n")
            let (text, seconds) = await ask(rules, "HEADING: \(theme.title): \(facet.label)\n\n\(list)", tokens: 180)
            facets.append(["label": facet.label, "text": text, "seconds": (seconds * 100).rounded() / 100,
                           "refs": facet.passages.map(\.ref)])
            said.append("\(facet.label): \(text.replacingOccurrences(of: "\n", with: " "))")
        }
        let (opening, seconds) = await ask(
            "You write the opening of an answer about Islam from notes. Write two plain sentences that answer the reader's question from the notes alone. Add nothing that is not in the notes. No numbers in brackets, no list.",
            "QUESTION: \(theme.question)\n\nNOTES\n\(said.joined(separator: "\n"))", tokens: 90)
        let out: [String: Any] = ["theme": theme.title, "mode": flow ? "flow" : "one", "opening": opening,
                                  "openingSeconds": (seconds * 100).rounded() / 100, "facets": facets]
        if let line = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) {
            print(String(decoding: line, as: UTF8.self))
        }
    }
}
