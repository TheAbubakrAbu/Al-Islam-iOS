#!/usr/bin/env python3
"""Give every dua of Hisn al-Muslim its place on this app's hadith shelf, its grade, and a readable source note.

Reads Scripts/hisn_sources.json and writes, in place, into Resources/Data/Islam/HisnDuas.json.xz:

  shelf   "tirmidhi:3388", the narration of the app's own packs the dua stands in. Matched by the Arabic
          (every row of six books against the dua's own words) and read one by one, 2026-12-22.
  grades  [[grader, verdict], ...]: that row's own verdicts, copied from the pack, so a dua's card and the
          same hadith on the shelf never disagree. Bukhari and Muslim carry none there: a dua in either says
          Sahih by the book's name. A dua on none of the shelf's books carries the verdict `verdicts` gives,
          with where it was read. A grader the book names in its note is added after the pack's.
  repeat  how many times it is said, where the import read another number out of its words: "seven heavens"
          made "Recite 7x" (`repeat`, 24 of them).
  reference  the note cleaned: the import is a scan of the printed English, with "j§ (Marfu1)", "Sahih Ibn
          Mdjah" and footnote numbers in it. `RULES` mends what repeats, `notes` the rest by hand, among
          them those whose source or page itself was wrong (each says why).
  text    the import's slips in the words themselves: a footnote's number stuck to a word, a line printed
          twice, a sentence left out (`text`, each as the words found and the words meant).

Run after Scripts/build_hisn_duas.py, which calls this at its end, and after a hadith pack changes.

Usage: python3 Scripts/hisn_grades.py [--check]
"""
import json, lzma, os, re, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "Scripts"))
from hadith_spans import row  # noqa: E402

PACK = os.path.join(HERE, "Resources", "Data", "Islam", "HisnDuas.json.xz")
SOURCES = os.path.join(HERE, "Scripts", "hisn_sources.json")
SAHIHS = {"bukhari": "Al-Bukhari", "muslim": "Muslim"}
RULES = [
    (r"(\d)\s*/\s+(\d)", r"\1/\2"),
    (r"(\d)\s+/\s*(\d)", r"\1/\2"),
    (r"\b1 1/126", "11/126"),
    (r"4/1 772", "4/1772"),
    (r"Al-Bukhari4/", "Al-Bukhari 4/"),
    (r"Al-Bukhari7/", "Al-Bukhari 7/"),
    (r"['‘’]?Irwa['’a]*ul-Gha?[A-Za-zÉ\.]*l?(?:iL|W\.|in|eel|il)?\b\.?", "Irwaa’ul-Ghaleel"),
    (r"Irwaa['’]ul[ -]Gha?l?[a-z]*\.?", "Irwaa’ul-Ghaleel"),
    (r"Irwaa Al-Ghaleel", "Irwaa’ul-Ghaleel"),
    (r"Sahihul-J[a-zA-Z']*\s*['‘’]?\s*i?\s*['‘’]?\s*(?:a|A)S-S(?:a|A)gheer", "Sahihul-Jaami‘ AS-Sagheer"),
    (r"Sahihul-Jaami\s*['‘’]", "Sahihul-Jaami‘"),
    (r"Sahih\s?A[tT]-\s?Tirmidhi", "Sahih At-Tirmidhi"),
    (r"At- Tirmidhi", "At-Tirmidhi"),
    (r"Sahih\s?Abu Dawud", "Sahih Abu Dawud"),
    (r"Aboodaawood", "Abu Dawud"),
    (r"(?:SaHeeH|Sahih)\s?[iI]bn M(?:d|a)jah", "Sahih Ibn Majah"),
    (r"Ibn Mdjah", "Ibn Majah"),
    (r"Majah2/", "Majah 2/"),
    (r"(Tirmidhi|Dawud)(\d)", r"\1 \2"),
    (r"Kit[a-z]*ul-Ath?k[ad]a?a?r?\s?p\.\s*", "Kitaabul-Athkaar, p. "),
    (r"Kitaabul-Athkdr", "Kitaabul-Athkaar"),
    (r"SharHul- Athkaar", "SharHul-Athkaar"),
    (r"Al-Athkdr", "Al-Athkaar"),
    (r"Sahihul-Athkaar2/7l3", "Sahihul-Athkaar 2/713"),
    (r"Laylahp\.", "Laylah, p."),
    (r"Z[a-z]*ul-\s?Ma‘aad", "Zaadul-Ma‘aad"),
    (r"Al-Wdbil", "Al-Waabil"),
    (r"Aal-Imr[a-z]*n", "Aal-Imraan"),
    (r"Al-Imran 3:", "Aal-Imraan 3:"),
    (r"Ath-T[a-z]*habi", "Ath-Thahabi"),
    (r"FatHul-Bal 1/13", "Fathul-Bari 11/13"),
    (r"Fathul-Bari\.9", "Fathul-Bari 9"),
    (r"Asqalaani Fathul", "Asqalaani, Fathul"),
    (r"Hadeethno\.|\{?Hadith no\.", "Hadith no."),
    (r"Hadil\b", "Hadith"),
    (r"\bai Ahmad", "Ahmad"),
    (r"j§ \(Marfu1\)", "(Marfu‘)"),
    (r"Siivak", "Siwaak"),
    (r"\?Uyoon", "‘Uyoon"),
    (r"So\.'", "Sa‘"),
    (r"J[a-z]*mi'ul-USool", "Jaami‘ul-USool"),
    (r"Jaami'ul-USool", "Jaami‘ul-USool"),
    (r"Majma'\s?u?z?-?Zawaa’id|Majma' Az-Zawaa’id", "Majma‘uz-Zawaa’id"),
    (r"Silsilatul-A[a-zA-Z]*th As-Sahihah", "Silsilatul-AHaadeeth AS-SaHeeHah"),
    (r"\s+", " "),
    (r"\s+([,.;:)])", r"\1"),
    (r"\(\s+", "("),
    (r"(\d),(\d{3}\b)", r"\1,\2"),
    (r"Abdul-Azlz", "Abdul-Azeez"),
    (r"(ul|Al)-Akhy[a-z]*r\b", r"\1-Akhyaar"),
    (r"Hadeethno\.", "Hadith no."),
    (r"\bAl- (Albani|Yawm)", r"Al-\1"),
    (r"Amalul- Yawm", "Amalul-Yawm"),
    (r"wat- Tarheeb", "wat-Tarheeb"),
    (r"As- Sunni", "As-Sunni"),
    (r"Al Albani", "Al-Albani"),
    (r"Al-Albani Sahih", "Al-Albani, Sahih"),
    (r"Al-Bukhari, (\d)", r"Al-Bukhari \1"),
    (r"\bBukhari 7/163", "Al-Bukhari 7/163"),
    (r"\bAhmed\b", "Ahmad"),
    (r"\(no\.(\d)", r"(no. \1"),
    (r"\b3: 190", "3:190"),
    (r"al-Laylah p\.", "al-Laylah, p."),
    (r"\bpg\.", "p."),
    (r"ArnaaooT|Arnaa’ooT,", "Arnaa’ooT"),
]
# What a clean note never has: a scan's stray marks, a lone footnote number, a space before a stop.
JUNK = re.compile(r"[§«»{}|\\^~]|\bj§|Azlz|Akhydr|,:|Mdjah|Kitdb|Athkdr|Jdm|Wdbil|Hadil\b|\?[A-Z]|\s[,.;:](?!\.)|  |\u2014")


def clean(note):
    for pattern, new in RULES:
        note = re.sub(pattern, new, note)
    note = note.strip()
    return note + "." if note and note[-1] not in ".!?)'\"" else note


def main():
    check_only = "--check" in sys.argv
    root = json.loads(lzma.decompress(open(PACK, "rb").read()))
    table = json.load(open(SOURCES, encoding="utf-8"))
    problems, counts = [], {"on the shelf": 0, "graded off it": 0, "ungraded": 0}
    known = {e["id"] for e in root["entries"]}
    table["repeat"].pop("_about", None)
    for part in ("shelf", "verdicts", "also", "notes", "ungraded", "repeat", "text"):
        problems += [f"{part}: no entry {key}" for key in table[part] if key not in known]
    for entry in root["entries"]:
        key = entry["id"]
        entry.pop("shelf", None)
        entry.pop("grades", None)
        for field, slips in table["text"].get(key, {}).items():
            for found, meant in slips:
                if found in entry[field]:
                    entry[field] = entry[field].replace(found, meant)
                elif meant not in entry[field]:
                    problems.append(f"{key}: {field} has neither {found!r} nor its correction")
        if key in table["repeat"]:
            entry["repeat"] = table["repeat"][key]
            entry["notes"] = f"Recite {entry['repeat']}x"
        note = table["notes"].get(key)
        entry["reference"] = note["text"] if note else clean(entry["reference"])
        if not entry["reference"]:
            problems.append(f"{key}: no source note")
        if JUNK.search(entry["reference"]):
            problems.append(f"{key}: the note still has {JUNK.search(entry['reference']).group(0)!r}")
        link, grades = table["shelf"].get(key), []
        if link:
            slug, citation = link.split(":")
            found = row(slug, citation)
            if not found or found.citation != citation:
                problems.append(f"{key}: {link} is not on the shelf")
                continue
            entry["shelf"] = link
            grades = [[SAHIHS[slug], "Sahih"]] if slug in SAHIHS else [list(g) for g in found.grades]
        if key in table["verdicts"]:
            grades = [list(g) for g in table["verdicts"][key]["grades"]] + grades
        grades += [g for g in table["also"].get(key, []) if g[0] not in [x[0] for x in grades]]
        if key in table["ungraded"]:
            grades = []  # its words are not the hadith's, whatever its note quotes
        if grades:
            entry["grades"] = grades
            counts["on the shelf" if link else "graded off it"] += 1
        elif key in table["ungraded"]:
            counts["ungraded"] += 1
        else:
            problems.append(f"{key}: no grade and no reason for having none")
    if problems:
        print("\n".join(problems))
        print(f"{len(problems)} problems")
        sys.exit(1)
    print(", ".join(f"{n} {name}" for name, n in counts.items()))
    if check_only:
        print("(checked only, pack unchanged)")
        return
    raw = json.dumps(root, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(PACK, "wb") as f:
        f.write(lzma.compress(raw, preset=9))
    print(f"-> {PACK} ({os.path.getsize(PACK)} bytes)")


if __name__ == "__main__":
    main()
