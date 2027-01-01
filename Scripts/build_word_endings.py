#!/usr/bin/env python3
"""Why every word of the Quran ends the way it does: Resources/Data/Quran/WordEndings.json.xz.

The pack holds CODES, never sentences. Each word has one rule, "state|job|sign|other job|attached pronoun|state of the
word it follows|own", and the words of the ayah that the card quotes ("the doer of جَآءَ"). The sentences themselves are
in iPhone/Quran/Words/WordEndings.swift, one template for each job and each sign, so a change of wording needs no rebuild.

Where the codes come from (none of it is copied into this repository):
  ~/.claude/word-endings/engine      the rules (endings.py and the modules it reads)
  ~/.claude/word-endings/download    the Extended Quranic Treebank (MIT): each word's place in its sentence
  ~/.claude/word-endings/quranpedia  five books of i'rab, read only to confirm a job or to find a second opinion:
                                     al-Jadwal (Mahmud Safi), ad-Da''as, al-Mujtaba, at-Tibyan (al-'Ukbari), an-Nahhas
The case and mood are the ones build_word_grammar.py ships, corrections included. A word whose job the sources do not
settle is coded "unsure" and the card says so.

  python3 Scripts/build_word_endings.py [--check]
"""
import collections, json, lzma, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Resources", "Data", "Quran", "WordEndings.json.xz")
ENGINE = os.environ.get("WORD_ENDINGS", os.path.expanduser("~/.claude/word-endings/engine"))

STATES = {"marfu", "mansub", "majrur", "majzum", "fixed"}
# what a written last mark can stand for, when nothing is hidden or replaced
MARKS = {"u": "marfu", "un": "marfu", "a": "mansub", "an": "mansub", "i": "majrur", "in": "majrur", "0": "majzum",
         "un_m": "marfu", "an_m": "mansub", "in_m": "majrur"}  # _m: the tanween before a baa', written with a small meem


def main():
    sys.path.insert(0, ENGINE)
    import endings as E

    rules, quotes, rule_id, quote_id = [], [], {}, {}
    words = collections.defaultdict(list)
    problems = []
    for (s, a, t) in sorted(E.OUT):
        rule, said = E.OUT[s, a, t]
        state, job, sign, other, attached, follows, own = rule.split("|")
        where = f"{s}:{a}:{t}"
        if state not in STATES:
            problems.append(f"{where} has no state: {rule}")
        if sign in MARKS and state != "fixed" and MARKS[sign] != state:
            problems.append(f"{where} ends in {sign} but is {state}")
        if "?" in sign:
            problems.append(f"{where} has an ending no rule reads: {rule}")
        if rule not in rule_id:
            rule_id[rule] = len(rules)
            rules.append(rule)
        row = [rule_id[rule]]
        for q in said:
            q = list(q) if q[2] else list(q[:2]) if q[1] else [q[0]]
            key = tuple(q)
            if key not in quote_id:
                quote_id[key] = len(quotes)
                quotes.append(q)
            row.append(quote_id[key])
        ayahs = words[s]
        while len(ayahs) < a:
            ayahs.append([])
        while len(ayahs[a - 1]) < t:  # the ۞ that opens a quarter, and the ۩ of a prostration, are tokens of their own
            ayahs[a - 1].append([])
        ayahs[a - 1].append(row)
    if problems:
        sys.exit("\n".join(problems[:40]) + f"\n{len(problems)} problems, nothing written")

    pack = {"v": 1, "rules": rules, "q": quotes, "w": {str(s): words[s] for s in sorted(words)}}
    data = json.dumps(pack, ensure_ascii=False, separators=(",", ":")).encode()
    packed = lzma.compress(data, preset=9 | lzma.PRESET_EXTREME)
    total = sum(1 for s in words.values() for a in s for w in a if w)
    print(f"{total:,} words, {len(rules):,} rules, {len(quotes):,} quoted words, {len(packed):,} bytes")
    jobs = collections.Counter(r.split("|")[1] for s in words.values() for a in s for w in a if w for r in [rules[w[0]]])
    print(f"{jobs['unsure']} unsure, {jobs['?']} with a state and no reason, "
          f"{sum(1 for s in words.values() for a in s for w in a if w and rules[w[0]].split('|')[3]):,} explained in two ways")
    if "--check" in sys.argv:
        same = lzma.decompress(open(OUT, "rb").read()) == data
        sys.exit(0 if same else "WordEndings.json.xz is not what this script builds")
    open(OUT, "wb").write(packed)


if __name__ == "__main__":
    main()
