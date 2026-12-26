#!/usr/bin/env python3
"""Apply the corrections in Scripts/riwayah_errata.json to the nineteen riwayah texts.

    python3 Scripts/patch_riwayah_errata.py            # patch, rebuild qiraah.solidpack, verify
    python3 Scripts/patch_riwayah_errata.py --dry-run  # count what would change, write nothing
    python3 Scripts/patch_riwayah_errata.py --check    # fail unless every correction is in the texts

THE TWELVE LIFTED FROM PRINT ("texts" and "boundaries"). Hisham, Ibn Dhakwan, Khalaf, Khallad, ad-Duri
and Abu al-Harith from al-Kisai, Ibn Wardan, Ibn Jammaz, Ruways, Rawh, Ishaq and Idris were lifted by
machine from the printed volumes, and the lifting lost or misplaced marks: a shaddah on a joined first
letter, the long-a sign on a hamza, the dot of a softened hamza, a tanween, an imalah dot. It also set
a few pairs of words as one word, or one word as two. The first list was built on 2026-12-23 and the
second on 2026-12-24, and every row was checked against the print itself, not against another text:

  * the shaddah rows against the outline of each printed glyph (the shaddah is one fixed contour in
    the print's fonts), in a sweep of every word of all twelve volumes;
  * the long-a hamza and the softened-hamza rows against the glyph the print draws there, and the
    new spelling is the one the seven verified texts use for that same shape;
  * the single-word rows and the word-boundary rows on the page.

THE SEVEN OLDER TEXTS ("verified"). Warsh, Qalun, ad-Duri and as-Susi from Abu Amr, al-Bazzi, Qunbul
and Shubah come typed from the King Fahd Complex, and a handful of their words carry a typing slip:
a vowel left off, a letter out of order, two words with no space. Each row was read on the printed
page of that same riwayah on 2026-12-24. They are written to qiraat.qpk (what the app reads) and to
the seven sources in the sibling Quran-Tajweed-Engine checkout, which must stay the same text.

A THIRD LIST, later on 2026-12-24, came from rules and not from reading: scans that hold every word of
all nineteen texts to the notation its own text keeps everywhere else (the shape of a tanween for the
letter after it, a nun or a meem with no vowel, the long-vowel sign before a hamza, the vowel a joined
alef carries, a letter with no mark at all), and a word-for-word comparison of the seven older texts
with the Complex's two releases (the old one they were typed from, and v2.x, which corrects some of
its own slips). A row from a scan is a place where one word breaks a rule the rest of its text keeps
thousands of times; the reading-level ones were then looked at on the page. Their reasons say which.

A FOURTH LIST, the same day, is typing and nothing else: a sign typed on the wrong letter. The Complex's
own face draws a hamza on the line, a small ya and a small noon from a short typing (the sign straight
after the letter before it, with no line under it), and every other face stacks that sign on the
letter's own marks, so شَيۡـٔٗا drew as a blot 77 times a text. Those rows type the sign on a line
(U+0640), as Hafs's text types the same words; Qalun's 22 resting hamzas on a small alef are spelled as
Hafs's and al-Bazzi's texts spell them; an invisible direction mark or joiner inside a word is removed.
No letter and no reading changes in that list. 81:24 is the one place where the fix went the other
way: the texts keep the Complex's ضظ and the bundled faces learnt to draw the small ظ over the ض.

A FIFTH LIST, on 2026-12-25, came from counting every printed glyph against every word of the twelve
(each glyph named by its outline, since a glyph number means a different shape in another copy of the
same font, and a fit over the whole volume learning what each outline draws). 201 rows, each read on a
600 dpi picture of the page first: the must-stop meem and the paired three dots that four volumes had
lifted as the ordinary pause sign, pause signs the lifting dropped, nine letters and vowels, the vowel
of a joined alef, and a few words whose signs were typed in another order than the Complex's.

A SIXTH LIST, later on 2026-12-25, came from holding each text to its own notation where two words meet
(inside an ayah, across an ayah end, across a surah end) and from asking where one narrator, or both
narrators of one reader, stand alone against the other texts. 374 rows, each read on the page first:
the fatha of a joined alef after a prefix in Ruways and Rawh (349, typing only), the shaddah of
Khalaf's merge into waw and yaa where his volume left it off (19) and where Khallad's volume carried
it over (1), and five single words the volumes themselves set wrong.

A SEVENTH LIST, last on 2026-12-25, came from reading each printed word's ink colour against whether
the typed word differs from Hafs's, from reading the 185 rarest glyph outlines by eye, and from holding
every text to its reader's rules (the small merges, the leaning, the pronoun's vowel, the madd sign,
the joined plural meem). 277 rows, each read on the page first: the round dot of ishmam the page
draws in place of the kasrah of قيل and its sisters, typed as the Complex types Qalun's س۬يٓءَ (244, in
seven texts), the softened second hamzah the lifting had typed as Hafs's hamzah (19), يَدِيٓ at 5:28 in
Ibn Amir's two (2), and twelve single signs the volumes themselves set wrong.

A word may be corrected twice (a later pass found a second slip in it). Both rows stay, in the order
they were made, and the first counts as already there once the word holds what the second made of it.

A reason that ends "(print slip ...)" marks a word the printed page itself sets wrong; those follow
the sister narrator's volume, the same word elsewhere in the same volume and the verified texts.
Docs/Quran/Qiraat Sources Audit.md has the method, the counts and what is still open.

A word row names a word by surah, the text's OWN ayah number (the counts differ between readers) and
its place in the ayah split on spaces, with the word as it was and as it should be. A boundary row
names the words as they were and as they should be, starting at that place: one word made two, two
made one, or two set in the other order. The boundary rows of an ayah are applied first, so a word
row's place is its place AFTER them. A word or a boundary that already has the new spelling is left
alone, so a second run changes nothing; anything else at that place stops the run before a file is
written.

A boundary row changes how many words its ayah has, and three tables count words. After a run that
applies one, rebuild them from the texts (none of them is patched by hand):

  * the printed-line tables: Quran-Tajweed-Engine/sources/Qiraat/_staging-riwayat/pipeline/
    printlines_build.py (--check first), then build_solidpacks for lines.solidpack;
  * the colour tables: Scripts/build_tajweed_v2.py --write, then build_solidpacks for
    tajweed.solidpack;
  * the wasl-sign codes: Quran-Tajweed-Engine/scripts/al-islam/build_wasl_signs.py --app <this repo>.

After any run: the wasl-sign codes, QiraatPlaces.json.xz again (-exportQiraatPlaces) and the Qiraat
tests. Scripts/patch_riwayah_marks.py --check must still pass: it owns how a mark is typed.

These corrections live in the app's copy of the texts. Emitting the twelve again from the lifting
pipeline (Quran-Tajweed-Engine/sources/Qiraat/_staging-riwayat) would undo them: run this after it.
"""
from __future__ import annotations

import json
import pathlib
import sys
import zlib

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_solidpacks  # noqa: E402
import reblock_packs  # noqa: E402

ROOT = HERE.parent
DATA = ROOT / "Resources" / "Data" / "Quran"
ERRATA = HERE / "riwayah_errata.json"
QIRAAT_QPK = DATA / "qiraat.qpk"
ENGINE_SOURCES = ROOT.parent / "Quran-Tajweed-Engine" / "sources" / "Qiraat"
# The seven older texts: the engine's source file, and the reading's key inside qiraat.qpk.
VERIFIED = {"QiraahWarsh": "warsh", "QiraahQaloon": "qaloon", "QiraahDuri": "duri", "QiraahSusi": "susi",
            "QiraahBuzzi": "bazzi", "QiraahQunbul": "qunbul", "QiraahShubah": "shubah"}


def dumps(obj) -> bytes:
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def inflate(raw: bytes) -> bytes:
    return zlib.decompressobj(-zlib.MAX_WBITS).decompress(raw)


def deflate(payload: bytes) -> bytes:
    packer = zlib.compressobj(9, zlib.DEFLATED, -zlib.MAX_WBITS)
    return packer.compress(payload) + packer.flush()


def apply(name: str, texts: dict, boundaries: list, rows: list, reasons: list[str]) -> tuple[int, int]:
    """Corrects `texts` ({(surah, ayah): text}) in place. Returns (changed, already there)."""
    split: dict[tuple[int, int], list[str]] = {}
    changed = already = 0

    def words_of(surah: int, ayah: int) -> list[str]:
        key = (surah, ayah)
        if key not in texts:
            raise SystemExit(f"{name} {surah}:{ayah}: no such ayah")
        return split.setdefault(key, texts[key].split(" "))

    # A word may be corrected more than once (a later pass found a second slip in it): the rows stay in
    # the order they were made, and a row whose word a later row corrected again is already there when
    # the word holds what the later row made of it.
    later: dict[tuple[int, int, int], list[str]] = {}
    for surah, ayah, index, _old, new, _reason in rows:
        later.setdefault((surah, ayah, index), []).append(new)

    def stands(surah: int, ayah: int, index: int, word: str, new: str, after: int) -> bool:
        return word == new or word in later.get((surah, ayah, index), [])[after:]

    for surah, ayah, index, old, new, reason in boundaries:
        words = words_of(surah, ayah)
        if len(words) >= index + len(new) and all(stands(surah, ayah, index + k, words[index + k], new[k], 0)
                                                  for k in range(len(new))):
            already += 1
        elif words[index:index + len(old)] == old:
            words[index:index + len(old)] = new
            changed += 1
        else:
            raise SystemExit(f"{name} {surah}:{ayah} words from {index}: found {' '.join(words[index:index + len(old)])}, "
                             f"expected {' '.join(old)} (to become {' '.join(new)}: {reasons[reason]})")
    seen: dict[tuple[int, int, int], int] = {}
    for surah, ayah, index, old, new, reason in rows:
        words = words_of(surah, ayah)
        if index >= len(words):
            raise SystemExit(f"{name} {surah}:{ayah}: no word {index}")
        nth = seen[(surah, ayah, index)] = seen.get((surah, ayah, index), 0) + 1
        if stands(surah, ayah, index, words[index], new, nth):
            already += 1
        elif words[index] == old:
            words[index] = new
            changed += 1
        else:
            raise SystemExit(f"{name} {surah}:{ayah} word {index}: found {words[index]}, expected {old} "
                             f"(to become {new}: {reasons[reason]})")
    for key, words in split.items():
        texts[key] = " ".join(words)
    return changed, already


def patch_json(path: pathlib.Path, name: str, boundaries: list, rows: list, reasons: list[str],
               write: bool) -> tuple[int, int]:
    """One text kept as compact JSON {surah: [{id, text}]}: a .json.deflate of the twelve, or an engine source."""
    packed = path.name.endswith(".deflate")
    payload = inflate(path.read_bytes()) if packed else path.read_bytes()
    data = json.loads(payload)
    if dumps(data) != payload:
        raise SystemExit(f"{path.name}: not the compact JSON this script knows how to rewrite losslessly")
    ayahs = {(int(surah), ayah["id"]): ayah for surah, rows_ in data.items() for ayah in rows_}
    texts = {key: ayah["text"] for key, ayah in ayahs.items()}
    changed, already = apply(name, texts, boundaries, rows, reasons)
    if changed and write:
        for key, text in texts.items():
            ayahs[key]["text"] = text
        path.write_bytes(deflate(dumps(data)) if packed else dumps(data))
    return changed, already


def qpk_readings(pack) -> dict[str, list[tuple[int, int, str]]]:
    return {(bytes(key).decode("utf-8") if not isinstance(key, str) else key):
            [(sid, aid, text.decode("utf-8")) for sid, aid, text in ayahs] for key, ayahs in pack.records()}


def patch_qpk(older: dict, reasons: list[str], write: bool) -> dict[str, tuple[int, int]]:
    """The seven older texts as the app reads them: one solid block, rewritten whole when a word changes."""
    pack = reblock_packs.Qpk(QIRAAT_QPK.read_bytes(), "qiraat")
    if len(pack.blocks) != 1:
        raise SystemExit("qiraat.qpk is not one solid block; run Scripts/reblock_packs.py first")
    readings = qpk_readings(pack)
    counts = {}
    for name, key in VERIFIED.items():
        texts = {(sid, aid): text for sid, aid, text in readings[key]}
        counts[name] = apply(f"qiraat.qpk {key}", texts, older.get("boundaries", {}).get(name, []),
                             older.get("texts", {}).get(name, []), reasons)
        readings[key] = [(sid, aid, texts[(sid, aid)]) for sid, aid, _ in readings[key]]
    if write and any(changed for changed, _ in counts.values()):
        out = bytearray()
        for key, _counts, _block in pack.entries:       # the pack's own order of readings
            key = bytes(key).decode("utf-8") if not isinstance(key, str) else key
            for _sid, aid, text in readings[key]:
                out += aid.to_bytes(4, "little") + reblock_packs.string_field(text.encode("utf-8"))
        pack.blocks[0]["raw"] = bytes(out)
        QIRAAT_QPK.write_bytes(pack.serialize())
    return counts


def check_qpk_against_sources() -> None:
    """qiraat.qpk and the engine's seven sources are one text; a correction in one and not the other is a bug."""
    readings = qpk_readings(reblock_packs.Qpk(QIRAAT_QPK.read_bytes(), "qiraat"))
    for name, key in VERIFIED.items():
        source = json.loads((ENGINE_SOURCES / f"{name}.json").read_bytes())
        expected = [(int(s), a["id"], a["text"]) for s in sorted(source, key=int) for a in source[s]]
        if readings[key] != expected:
            raise SystemExit(f"qiraat.qpk reading {key} does not match {name}.json")
    print("qiraat.qpk: all seven readings match their sources in the engine checkout")


def main() -> None:
    dry_run, check = "--dry-run" in sys.argv, "--check" in sys.argv
    write = not (dry_run or check)
    errata = json.loads(ERRATA.read_text(encoding="utf-8"))
    reasons = errata["reasons"]
    verb = "applied" if write else "to apply"
    total = pending = 0

    def report(label: str, changed: int, already: int) -> None:
        nonlocal total, pending
        total += changed + already
        pending += changed
        print(f"  {label:22} {changed + already:4} corrections: {changed} {verb}, {already} already in the text")

    boundaries = errata.get("boundaries", {})
    unknown = set(boundaries) - set(errata["texts"])
    if unknown:
        raise SystemExit(f"boundaries for texts with no word list: {sorted(unknown)} (give each an empty list in texts)")
    for name, rows in errata["texts"].items():
        report(name, *patch_json(DATA / f"{name}.json.deflate", name, boundaries.get(name, []), rows, reasons, write))
    twelve_pending = pending
    print(f"{total} corrections in {len(errata['texts'])} texts lifted from print")

    older = errata.get("verified", {})
    stray = (set(older.get("texts", {})) | set(older.get("boundaries", {}))) - set(VERIFIED)
    if stray:
        raise SystemExit(f"verified: unknown texts {sorted(stray)}")
    before = total
    for name, (changed, already) in patch_qpk(older, reasons, write).items():
        if changed or already:
            report(f"{name} (qiraat.qpk)", changed, already)
    have_engine = all((ENGINE_SOURCES / f"{name}.json").exists() for name in VERIFIED)
    if have_engine:
        engine_pending = 0
        for name in VERIFIED:
            changed, _already = patch_json(ENGINE_SOURCES / f"{name}.json", f"{name}.json (engine)",
                                           older.get("boundaries", {}).get(name, []), older.get("texts", {}).get(name, []),
                                           reasons, write)
            engine_pending += changed
        pending += engine_pending
        print(f"{total - before} corrections in the seven older texts; their sources in the engine checkout: {engine_pending} {verb}")
    else:
        print(f"{total - before} corrections in the seven older texts; no engine checkout beside this repo, its sources not touched")

    if check:
        if pending:
            raise SystemExit(f"ERROR: {pending} corrections are not in the texts; run Scripts/patch_riwayah_errata.py")
        if have_engine:
            check_qpk_against_sources()
        print("every correction is in the texts")
        return
    if dry_run or not pending:
        return
    if have_engine:
        check_qpk_against_sources()
    if twelve_pending:
        # Only the pack these texts go into: the other families have their own builders and owners.
        build_solidpacks.build("qiraah.solidpack", build_solidpacks.FAMILIES["qiraah.solidpack"])
    print("next: the tables in this script's opening note, -exportQiraatPlaces, the Qiraat tests")


if __name__ == "__main__":
    main()
