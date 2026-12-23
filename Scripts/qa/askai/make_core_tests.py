#!/usr/bin/env python3
"""Writes UnitTests/AskAIAnswerKeyTests.swift: the answer key's core, as a test that runs in the app.

    make_core_tests.py            write the test file
    make_core_tests.py --check    say whether the file on disk is what would be written (exit 1 if not)

The test is a ratchet. It holds about forty questions of the answer key that the Theme Atlas places
today with two of their key sources among the first eight passages, and a few questions that have
no subject in the library and must stay unplaced. A change to the themes, the word tables or the
resolver that loses one of them fails the test in the app, without a simulator run of the whole key.

Run it again after a deliberate change (a theme reworked, a question's key sources revised) and read
what it prints: a question that left the core is named.
"""

from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parents[1]))
sys.path.insert(0, str(HERE))
import askai_atlas as atlas_module  # noqa: E402
import keylib  # noqa: E402

OUT = ROOT / "UnitTests" / "AskAIAnswerKeyTests.swift"
# How many of each group the core holds, in the key's own order.
QUOTA = {"theme": 14, "ruling": 14, "reworded": 8, "hard": 4}
QUIET = 8
LIMIT, CAP = 8, 5


def first_eight(quran, hadith):
    """The test's own rule (it must match `firstEight` in the Swift file): best first, verses ahead
    on a tie, neither family past five while the other still has passages to give."""
    merged = [(code, worth, "q") for code, worth in quran] + [(code, worth, "h") for code, worth in hadith]
    merged.sort(key=lambda row: -row[1])
    out, held, counts = [], [], {"q": 0, "h": 0}
    for code, _, family in merged:
        if len(out) >= LIMIT:
            break
        if counts[family] < CAP:
            out.append(code)
            counts[family] += 1
        else:
            held.append(code)
    return set(out + held[: LIMIT - len(out)])


def swift_string(text: str) -> str:
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build() -> tuple[str, list[str]]:
    atlas = atlas_module.cached()
    resolver = atlas_module.Resolver(atlas)
    library = atlas.library
    key = keylib.Key(keylib.load_questions(None), library)

    def code_of(reference: str):
        found = library.passage(reference)
        if found is None:
            return None
        if found[0] == "verse":
            return found[1]
        narration = found[1]
        return f"{narration.slug}#{narration.row}"

    def placed(question: str):
        shelves, sure, _ = resolver.resolve(question)
        quran, hadith = resolver.passages(shelves, 12, 12)
        verses = [(atlas_module.verse_reference(code), worth) for code, _, worth in quran]
        narrations = [(f"{member[0]}#{member[1]}", worth) for member, _, worth in hadith]
        return sure, first_eight(verses, narrations)

    core, quiet, notes = [], [], []
    taken = {group: 0 for group in QUOTA}
    for question in key.questions:
        group = question["group"]
        if group == "decline" and len(quiet) < QUIET:
            sure, _ = placed(question["q"])
            if not sure:
                quiet.append(question["q"])
            continue
        if group not in QUOTA or taken[group] >= QUOTA[group] or not question.get("must"):
            continue
        musts = []
        for item in question["must"]:
            codes = sorted({code for code in (code_of(ref) for ref in key.same(item)) if code})
            if codes:
                musts.append(codes)
        sure, top = placed(question["q"])
        hits = sum(1 for codes in musts if top & set(codes))
        if sure and hits >= 2:
            core.append((question["id"], question["q"], musts))
            taken[group] += 1
        else:
            notes.append(f"not in the core: {question['id']} ({'sure' if sure else 'unsure'}, {hits} key sources)")

    lines = [
        "import XCTest",
        "@testable import iPhone",
        "",
        "/// A ratchet over the answer key (Scripts/qa/askai/answer-key.json). The questions here are ones",
        "/// the Theme Atlas places today with two of their key sources among the first eight passages; a",
        "/// change to the themes, the word tables or the resolver that loses one of them fails. The",
        "/// questions of the second test have no subject in the library and must stay unplaced.",
        "///",
        "/// Written by Scripts/qa/askai/make_core_tests.py. Do not edit it by hand: run the script again",
        "/// after a deliberate change and read what it reports.",
        "final class AskAIAnswerKeyTests: XCTestCase {",
        "    private struct Row {",
        "        let id: String",
        "        let question: String",
        "        /// Per key source, every passage that counts as it: \"49:12\" or \"collection#row\".",
        "        let musts: [[String]]",
        "    }",
        "",
        "    private func code(_ passage: ThemeAtlas.Passage) -> String {",
        "        switch passage {",
        "        case .verse(let surah, let ayah): return \"\\(surah):\\(ayah)\"",
        "        case .narration(let slug, let row): return \"\\(slug)#\\(row)\"",
        "        }",
        "    }",
        "",
        "    /// The scoreboard's rule (`first_eight` in make_core_tests.py): best first, verses ahead on a",
        "    /// tie, neither family past five while the other still has passages to give.",
        "    private func firstEight(_ question: String) -> (sure: Bool, passages: Set<String>) {",
        "        let atlas = ThemeAtlas.shared",
        "        let resolution = atlas.resolve(question)",
        "        let found = atlas.candidates(for: resolution, verses: 12, narrations: 12)",
        "        let merged = (found.verses.map { (code($0.passage), $0.worth, true) }",
        "            + found.narrations.map { (code($0.passage), $0.worth, false) })",
        "            .enumerated()",
        "            .sorted { a, b in a.element.1 != b.element.1 ? a.element.1 > b.element.1 : a.offset < b.offset }",
        "            .map(\\.element)",
        f"        var out: [String] = [], held: [String] = [], verses = 0, narrations = 0",
        f"        for (passage, _, isVerse) in merged where out.count < {LIMIT} {{",
        f"            if (isVerse ? verses : narrations) < {CAP} {{",
        "                out.append(passage)",
        "                if isVerse { verses += 1 } else { narrations += 1 }",
        "            } else {",
        "                held.append(passage)",
        "            }",
        "        }",
        f"        return (resolution.isConfident, Set(out + held.prefix({LIMIT} - out.count)))",
        "    }",
        "",
        "    func testTheCoreQuestionsKeepTheirKeySources() throws {",
        "        try XCTSkipUnless(ThemeAtlas.shared.isAvailable, \"the Theme Atlas pack is not in this build\")",
        "        var lost: [String] = []",
        "        for row in Self.core {",
        "            let (sure, passages) = firstEight(row.question)",
        "            let held = row.musts.filter { !passages.isDisjoint(with: $0) }.count",
        "            if !sure || held < 2 {",
        "                lost.append(\"\\(row.id): \\(sure ? \"placed\" : \"not placed\"), \\(held) key sources (\\(row.question))\")",
        "            }",
        "        }",
        "        XCTAssertTrue(lost.isEmpty, \"\\n\" + lost.joined(separator: \"\\n\"))",
        "    }",
        "",
        "    func testQuestionsWithNoSubjectStayUnplaced() throws {",
        "        try XCTSkipUnless(ThemeAtlas.shared.isAvailable, \"the Theme Atlas pack is not in this build\")",
        "        for question in Self.quiet {",
        "            XCTAssertFalse(ThemeAtlas.shared.resolve(question).isConfident, question)",
        "        }",
        "    }",
        "",
        "    private static let quiet: [String] = [",
    ]
    lines += [f"        {swift_string(question)}," for question in quiet]
    lines += ["    ]", "", "    private static let core: [Row] = ["]
    for qid, question, musts in core:
        lines.append(f"        Row(id: {swift_string(qid)}, question: {swift_string(question)}, musts: [")
        for codes in musts:
            lines.append("            [" + ", ".join(swift_string(code) for code in codes) + "],")
        lines.append("        ]),")
    lines += ["    ]", "}", ""]
    notes.insert(0, f"{len(core)} core questions ("
                 + ", ".join(f"{group} {count}" for group, count in taken.items()) + f"), {len(quiet)} that must stay unplaced")
    return "\n".join(lines), notes


def main(argv) -> int:
    text, notes = build()
    if "--check" in argv:
        same = OUT.is_file() and OUT.read_text(encoding="utf-8") == text
        print("up to date" if same else f"{OUT.name} is not what the key and the themes give today: run make_core_tests.py")
        return 0 if same else 1
    OUT.write_text(text, encoding="utf-8")
    print("\n".join(notes))
    print(f"wrote {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
