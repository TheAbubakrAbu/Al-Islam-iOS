#!/usr/bin/env python3
"""The chains of narrators and the narrators, as Hadith-JSON-Engine reads them, shipped in the app's
two packs: Resources/Data/Hadith/HadithChains.qpk and HadithNarrators.qpk.

    python3 Scripts/import_engine_chains.py [path/to/Hadith-JSON-Engine]   # default: ../Hadith-JSON-Engine

WHY (Abu, 2026-12-01: "So many Hadiths have chains but u read them wrong and can't read them ... Re
analyze all Hadiths ... Then when ready lets port to al islam"). Scripts/build_hadith_chains.py reads a
chain by rule, and on the whole Musnad it drew 48,288 chains and refused the rest; it also drew some
wrong (Abdullah ibn Ahmad, who passes on his father's book, as Ahmad's own teacher). The engine now
reads every row with sunnah.com's hand tagging of the six books and a tagger learned from it
(engine docs/14, "Every row, read again"): 76,000 chains in 18 books, each narrator one person
wherever sunnah.com says who he is. This script ships those, chain for chain and id for id, and
builds nothing of its own.

WHAT IT TAKES FROM THE ENGINE, AS IT IS: db/isnad/chains.json (every chain: token ranges into the
row's own Arabic, docs/10) and db/isnad/narrators.json (who each narrator id is, and the groups of
chains that are the same chain, docs/11). The packs here must be the engine's own (tools/pack/build.sh),
so a chain's token count is its row's; a row whose count differs is left out and counted.

WHAT IT WORKS OUT HERE, THE WAY build_hadith_chains.annotate DOES (the engine does not carry these):
a narrator page's title, his name in full as the chains themselves write it (vocalized, so its English
reads: "سُفْيَانُ بْنُ عُيَيْنَةَ", not sunnah.com's unvocalized "سفيان بن عيينة الهلالي") and no two
pages under one title where the books allow it (narrator_titles.py, 2026-12-13), its English
(arabic_translit), his other written forms, his generation, and the role "top of a chain that does not
name the Prophet ﷺ" (3). The engine's `key` stays his search key.

AND ONE BLOCK MORE IN HadithChains.qpk (2026-12-05, Abu: "Every arabic chain should have english
chain / Make sure they match too"): chain_phrases.build's {key: English}, the English of every
narrator a chain describes and does not name ("رجل من بني أسد", "a man of Banu Asad") and of every
name a chain writes that the narrator's page title does not carry ("الزهري" on Ibn Shihab's page).
HadithIsnadEnglish.narrator reads it; the engine's gate (tools/verify_packs.py) holds only its shape.
A description the grammar there cannot read is printed here as "NO ENGLISH": add it to
chain_phrases.WHOLE.

AND ONE BLOCK AFTER THE CARRIES' (2026-12-08, Abu: "Build joined chains"): db/isnad/joins.json (engine
docs/16), the chains that go on in another row's and the further chains a row gives beside its own, as
UTF-8 lines "slug<TAB>idInBook<TAB>join<TAB>also<TAB>also...". `join` is "" (none), "R" (the row names no
one: its chain is all of row R's), "R.g" (its chain in the books' blocks goes on in row R's from R's
shared generation g) or "R.g>code" (the row names only the roads below that generation: `code` is
their chain code with nothing after its "="). Each `also` is a chain code, "R.g>code" where it goes on
in row R's. A joined chain reaches the Prophet ﷺ as row R's does. HadithChainStore.joined reads it.

THE CODE (HadithChainDecoder.parse) gains three marks, read by the app from 2026-12-01:
  "<tokens>s:"           the chain is `suspended`: the compiler gives no link of his own to the first
                         narrator (Mishkat's "عن أبي هريرة", al-Bukhari's "وقال الليث"); drawn with a gap
  "<tokens>f<a>.<b>:"    the chain's `foot` is the man tokens a..b name, not the book's compiler
                         (Abdullah ibn Ahmad's own additions to the Musnad)
  "first.last.verb[...]p" a narrator written "وعنه" (and from him): the narrator of the row before, shown
                         by his name
"""
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import build_hadith_chains as hc  # noqa: E402
import chain_phrases  # noqa: E402
import narrator_titles  # noqa: E402

ENGINE = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 and not sys.argv[1].startswith("-") \
    else ROOT.parent / "Hadith-JSON-Engine"


def node_of(record):
    node = hc.Node(record[0], record[1], record[2])
    extra = record[4] if len(record) > 4 else {}
    if "aside" in extra:
        node.aside = tuple(extra["aside"])
    node.joint = bool(extra.get("joint"))
    node.pronoun = bool(extra.get("pronoun"))
    node.narrator = record[3] or None
    return node


def encode_node(node):
    out = f"{node.first}.{node.last}.{node.verb}"
    if node.aside:
        out += f".{node.aside[0]}.{node.aside[1]}"
    if node.joint:
        out += "j"
    if node.pronoun:
        out += "p"
    if node.narrator:
        out += f"@{node.narrator}"
    return out


def encode_layers(layers):
    return "|".join("+".join(encode_node(n) for n in layer) for layer in layers)


def encode(record, shared, branches, tops):
    """The engine's record as the app's code: build_hadith_chains.encode's grammar, and the marks above."""
    out = str(record["tokens"])
    if record.get("suspended"):
        out += "s"
    if record.get("foot"):
        out += f"f{record['foot'][0]}.{record['foot'][1]}"
    out += ":"
    if branches:
        out += "#".join(f"{encode_layers(b)}^{'' if t is None else t}" for b, t in zip(branches, tops)) + "="
    out += encode_layers(shared)
    if record.get("prophet"):
        out += "!" + ("" if record.get("prophetVerb") is None else str(record["prophetVerb"]))
    if record.get("group"):
        out += f"~{record['group']}"
    return out


def read_books(body):
    """{slug: {idInBook: (code, item, raw, chain)}}, the chains of every book the engine reads."""
    books, skipped = {}, Counter()
    for book in body["books"]:
        slug = book["slug"]
        records = body["chains"][slug]
        rows = hc.Hadith(slug)
        codes = {}
        for index in range(len(rows.rows)):
            it = rows.item(index)
            record = records.get(str(it.id_in_book))
            if record is None:
                continue
            raw = it.arabic.split()
            if len(raw) != record["tokens"]:
                skipped[slug] += 1
                continue
            shared = [[node_of(r) for r in layer] for layer in record["shared"]]
            branches = [[[node_of(r) for r in layer] for layer in b["layers"]] for b in record.get("branches", [])]
            tops = [b.get("verb") for b in record.get("branches", [])]
            chain = {"merged": (shared, branches, tops), "prophet": bool(record.get("prophet")),
                     "prophet_verb": record.get("prophetVerb"), "keys": [hc.key(t) for t in raw],
                     "suspended": bool(record.get("suspended")), "foot": record.get("foot")}
            codes[str(it.id_in_book)] = (encode(record, shared, branches, tops), it, raw, chain)
        books[slug] = codes
    return books, skipped


# A page titled by this written form whatever its share of his mentions, by the engine's key. Abu,
# 2026-11-22: "for Ali it says just Ali ... instead of his full name Ali ibn Abi Talib". His full name
# is written 281 times; it was a fifth of his mentions until the bare "علي" at the top of 247 more
# chains was filed under him (2026-12-06, the chains that now say they reach the Prophet), and under a
# fifth his page and every chain's English fell back to "Ali".
OWN_NAME = {"علي بن ابي طالب هاشمي": "علي بن ابي طالب"}


def credit(entries, book, row, grade, roles, reach, joined=None):
    """One row's narrators into their records: `roles` {narrator: role} with `reach` the tops whose
    chain reaches the Prophet ﷺ, merged with the row's joined credit (`joined_credit`) when it has one."""
    if joined:
        extra, tops = joined
        for narrator_id, role in extra.items():
            roles[narrator_id] = max(roles.get(narrator_id, hc.ROLE_LINK), role,
                                     key=lambda r: (r == hc.ROLE_TOP, r == hc.ROLE_TEACHER))
        reach = reach | (tops & set(extra))
    for narrator_id, role in roles.items():
        entry = entries[narrator_id - 1]
        if role == hc.ROLE_TOP and narrator_id not in reach:
            role = hc.ROLE_END
        entry["refs"].append((book, row, role, grade))
        entry["from_prophet"] += role == hc.ROLE_TOP
        entry["ends"] += role == hc.ROLE_END
        entry["teacher"] += role == hc.ROLE_TEACHER
        entry["grades"][grade] += 1
        entry["books"][book] += 1


def joined_credit(people, books):
    """{(book, idInBook): ({narrator: role}, {narrators at the top of a chain that reaches the Prophet})}
    for the rows of the engine's db/isnad/joins.json: the engine credits each narrator of a joined chain
    and of a row's further chains (narrators.json), and a top reaches him as the chain he tops does: a
    joined one as the row it goes on in, a further one not joined as its own record says."""
    path = ENGINE / "db/isnad/joins.json"
    if not path.exists():
        return {}
    joins = json.loads(path.read_text(encoding="utf-8"))["joins"]
    engine = json.loads((ENGINE / "db/isnad/chains.json").read_text(encoding="utf-8"))["chains"]
    rows = {(hc.BOOK_SLUGS.index(slug), int(row)) for slug, rs in joins.items() for row in rs}
    roles = defaultdict(dict)
    for e in people["narrators"]:
        for book, row, role, _ in e["refs"]:
            if (book, row) in rows:
                roles[(book, row)][e["id"]] = role

    def tops(record):
        return {n[3] for n in record["shared"][-1] if n[3]} if record.get("prophet") and record.get("shared") else set()

    out = {}
    for slug, rs in joins.items():
        for row, record in rs.items():
            reach = set()
            for link, own in [(record.get("join"), None)] + [(a.get("join"), a) for a in record.get("also", [])]:
                if link:
                    reach |= tops(engine[slug][str(link["from"])])
                elif own is not None:
                    reach |= tops(own)
            key = (hc.BOOK_SLUGS.index(slug), int(row))
            out[key] = (roles.get(key, {}), reach)
    return out


def narrators_of(people, books):
    """The app's narrator records (build_hadith_chains.annotate's shape), by the engine's ids. A row
    with a joined chain or further chains (`joined_credit`) credits their narrators too."""
    joined = joined_credit(people, books)
    forms = defaultdict(lambda: defaultdict(Counter))
    depths = defaultdict(Counter)
    in_books = set()          # every narrator a chain of the books' blocks names
    entries = []
    for e in people["narrators"]:
        entries.append({"id": e["id"], "key": e["key"], "name": e["name"], "english": "", "depth": 0, "forms": [],
                        "refs": [], "from_prophet": 0, "teacher": 0, "ends": 0, "grades": [0] * 6,
                        "books": [0] * len(hc.BOOK_SLUGS)})
    for slug, codes in books.items():
        book = hc.BOOK_SLUGS.index(slug)
        for id_text, (_, it, raw, chain) in codes.items():
            keys = chain["keys"]
            grade = hc.grade_category(slug, it.grades)
            roles = {}
            for node, role, depth in hc.chain_nodes(chain):
                if not node.narrator:
                    continue
                in_books.add(node.narrator)
                written = hc.narrator_key(hc.node_key(node, keys))
                text = hc.node_text(raw, node)
                # "عن أبيه سبرة بن معبد": the relation the chain writes before his name is no part of
                # it (until 2026-12-05 his page was titled "Abih Sabrah ibn Ma'bad").
                parts = text.split()
                if len(parts) > 1 and hc.key(parts[0]) in chain_phrases.RELATION_FIRST and written:
                    text = ' '.join(parts[1:])
                    written = hc.narrator_key(' '.join(k for k in (hc.key(w) for w in parts[1:]) if k))
                # "وعنه", and a relation sunnah.com names ("حدثنا أبي" is Mu'adh ibn Mu'adh): no form
                # of his name, so never his page's title. Nor is a description ("مولى لأسامة بن زيد",
                # "بعض عمومته"), which the chain's English reads as it is written (chain_phrases).
                if not node.pronoun and written and text and not chain_phrases.description_of(text) \
                        and hc.key(parts[0]) not in ('بعض', 'احد') and not chain_phrases.relation_alone(text):
                    forms[node.narrator][hc.cleaned(written)][text] += 1
                if chain["prophet"]:
                    depths[node.narrator][depth] += 1
                if role == hc.ROLE_TEACHER and (chain["suspended"] or chain["foot"]):
                    role = hc.ROLE_LINK          # the compiler does not say he heard it from him
                roles[node.narrator] = max(roles.get(node.narrator, hc.ROLE_LINK), role,
                                           key=lambda r: (r == hc.ROLE_TOP, r == hc.ROLE_TEACHER))
            reach = {n for n, r in roles.items() if r == hc.ROLE_TOP and chain["prophet"]}
            credit(entries, book, int(id_text), grade, roles, reach, joined.pop((book, int(id_text)), None))
    # The joined rows with no chain of their own in the books' blocks.
    shelves = {}
    for (book, row), extra in sorted(joined.items()):
        slug = hc.BOOK_SLUGS[book]
        if slug not in shelves:
            shelf = hc.Hadith(slug)
            shelves[slug] = {it.id_in_book: it for it in (shelf.item(i) for i in range(len(shelf.rows)))}
        credit(entries, book, row, hc.grade_category(slug, shelves[slug][row].grades), {}, set(), extra)
    # The page's title: his name in full, and no two pages under one title where the books allow it
    # (narrator_titles; until 2026-12-13 the fullest written form met in a fifth of his mentions).
    persons = {e["id"] for e in people["narrators"] if e.get("sunnah")}
    pages = {entry["id"]: {"key": entry["key"], "canonical": entry["name"], "person": entry["id"] in persons,
                           "mentions": len(entry["refs"]), "forms": forms[entry["id"]],
                           "own": OWN_NAME.get(entry["key"])}
             for entry in entries if forms[entry["id"]]}
    entries_by_id = {entry["id"]: entry for entry in entries}
    titled = narrator_titles.titles(pages, hc.transliterate)
    # A person the books never write by name ("عن أبيه" every time) is named in English from
    # sunnah.com's name for him, where the shelf vocalizes its every word one way (2026-12-13; until
    # then his page had no English at all, 270 people).
    unwritten = sorted(((entry["id"], entry["name"]) for entry in entries
                        if entry["id"] in persons and not forms[entry["id"]] and entry["refs"] and entry["id"] in in_books
                        and not chain_phrases.relation_alone(entry["name"])),
                       key=lambda pair: (-len(entries_by_id[pair[0]]["refs"]), pair[0]))
    named = narrator_titles.from_canonical(unwritten, pages, hc.transliterate, hc.key,
                                           {hc.transliterate(text).lower() for _, text, _ in titled.values()}
                                           | {hc.transliterate(entry["name"]).lower() for entry in entries
                                              if not forms[entry["id"]] and entry["refs"] and entry["id"] not in in_books})
    for entry in entries:
        k = entry["id"]
        if forms[k]:
            # The other forms listed under it, "أبي بريدة" (my father Buraydah) counted as "بريدة".
            own_key, entry["name"], _ = titled[k]
            written = narrator_titles.own_forms(pages[k])
            entry["forms"] = sorted(((c.most_common(1)[0][0], sum(c.values())) for key, c in written.items() if key != own_key),
                                    key=lambda f: (-f[1], f[0]))
        # A page named only by relations keeps the engine's name (sunnah.com's, unvocalized), with the
        # English read from it where the shelf vocalizes its words (`named`), else none: the chain reads
        # the relation ("my father") in English either way, the app's own tables first. A page named
        # only in a joined row's roads or further chains (docs/16: Ishaq al-Kalbi, al-Bukhari 3299) has
        # no form counted here, and its engine name is the form that row writes: it reads in English.
        only_joined = not forms[k] and entry["refs"] and k not in in_books
        entry["english"] = hc.transliterate(entry["name"]) if forms[k] or only_joined else named.get(k, "")
        entry["depth"] = min(depths[k].most_common(1)[0][0], 255) if depths[k] else 0
        entry["refs"].sort()
    groups = [[tuple(m) for m in g["members"]] for g in people["groups"]]
    rules = Counter(why for _, _, why in titled.values())
    shared = Counter(entry["english"].lower() for entry in entries if entry["english"])
    print(f"narrator titles: {len(titled):,} pages; " + ", ".join(f"{n:,} {why}" for why, n in rules.most_common())
          + f"; people titled by one word {sum(1 for e in entries if e['id'] in persons and len(e['english'].split()) == 1):,}"
          + f"; titles on two pages or more {sum(1 for n in shared.values() if n > 1):,}"
          + f" ({sum(n for n in shared.values() if n > 1):,} pages)"
          + f"; people never written by name {len(unwritten):,}, named from sunnah.com's name {len(named):,}")
    return entries, groups


def read_carries(books):
    """{slug: {idInBook: idInBook}}: the engine's db/isnad/carries.json, the row each row carries on
    from. A link is kept where the app has the chain it names; a row with no chain of its own keeps
    its link, which is all the chain it has."""
    path = ENGINE / "db/isnad/carries.json"
    if not path.exists():
        return {}, 0
    carries, dropped = {}, 0
    for slug, links in json.loads(path.read_text(encoding="utf-8"))["links"].items():
        kept = {int(row): source for row, source in links.items() if str(source) in books.get(slug, {})}
        dropped += len(links) - len(kept)
        if kept:
            carries[slug] = kept
    return carries, dropped


def read_joins(books):
    """{slug: {idInBook: (join, [also])}}: the engine's db/isnad/joins.json as the joins block's fields
    (see the docstring). A row is kept where its words are the engine's (its token count) and every
    row it joins has a chain in the app; the others are left out and counted."""
    path = ENGINE / "db/isnad/joins.json"
    if not path.exists():
        return {}, 0
    body = json.loads(path.read_text(encoding="utf-8"))["joins"]
    out, dropped = {}, 0

    def code_of(record):
        shared = [[node_of(r) for r in layer] for layer in record.get("shared", [])]
        branches = [[[node_of(r) for r in layer] for layer in b["layers"]] for b in record.get("branches", [])]
        tops = [b.get("verb") for b in record.get("branches", [])]
        return encode(record, shared, branches, tops)

    def link_of(link):
        return str(link["from"]) + (f".{link['at']}" if "at" in link else "")

    for slug, rows in body.items():
        counts = {}
        shelf = hc.Hadith(slug)
        for index in range(len(shelf.rows)):
            it = shelf.item(index)
            counts[it.id_in_book] = len(it.arabic.split())
        kept = {}
        for row, record in rows.items():
            links = [record.get("join")] + [a.get("join") for a in record.get("also", [])]
            if counts.get(int(row)) != record["tokens"] or any(link and str(link["from"]) not in books.get(slug, {}) for link in links):
                dropped += 1
                continue
            join = ""
            if record.get("join"):
                join = link_of(record["join"])
                if record["join"].get("roads"):
                    join += ">" + code_of({"tokens": record["tokens"], "shared": [], "branches": record["join"]["roads"]})
            also = [(link_of(a["join"]) + ">" if a.get("join") else "") + code_of(a) for a in record.get("also", [])]
            kept[int(row)] = (join, also)
        if kept:
            out[slug] = kept
    return out, dropped


def write_samples(books, carries=None, joins=None):
    """build_hadith_chains.write_samples, and a chain of each mark the engine added (suspended, foot,
    "وعنه"), so HadithChainsTests holds the Swift decoder to all of them."""
    picks = []
    for slug in ("bukhari", "muslim", "abudawud", "nasai", "malik", "tirmidhi"):
        codes = books[slug]
        ids = sorted(codes, key=int)
        linear = [i for i in ids if "=" not in codes[i][0]][:3]
        multi = [i for i in ids if "=" in codes[i][0]][:1]
        joint = [i for i in ids if "j" in codes[i][0] and i not in linear][:1]
        picks += [(slug, i) for i in linear + multi + joint]
    marks = [("mishkat_almasabih", lambda c: c.split(":")[0].endswith("s")),
             ("ahmed", lambda c: "f" in c.split(":")[0]),
             ("riyad_assalihin", lambda c: "p" in c),
             ("bukhari", lambda c: c.split(":")[0].endswith("s"))]
    for slug, has in marks:
        found = next((i for i in sorted(books[slug], key=int) if has(books[slug][i][0])), None)
        if found:
            picks.append((slug, found))
    lines = ["// GENERATED by Scripts/import_engine_chains.py: do not edit. The engine's chains, as the",
             "// app must draw them (HadithChainsTests). Each layer is \"verb|name+name\", top to bottom.",
             "", "enum HadithChainSamples {",
             "    struct Sample { let slug: String; let idInBook: Int; let code: String; let top: [String]; let branches: [[String]] }",
             "    static let all: [Sample] = ["]
    for slug, i in picks:
        code, it, raw, chain = books[slug][i]
        top, branches = hc.layers_top_down(raw, chain["merged"] + (chain,))
        enc = lambda col: "[" + ", ".join(json.dumps(f"{t}|{'+'.join(ns)}", ensure_ascii=False) for t, ns in col) + "]"  # noqa: E731
        lines.append(f'        Sample(slug: "{slug}", idInBook: {i}, code: {json.dumps(code)}, top: {enc(top)}, '
                     f'branches: [{", ".join(enc(b) for b in branches)}]),')
    lines += ["    ]", ""]
    # The rows that carry on from another (the pack's last block): how many, and a few read by hand.
    carries = carries or {}
    wanted = [("bukhari", 4), ("bukhari", 239), ("bukhari", 476), ("bukhari", 483), ("bukhari", 5123),
              ("muslim", 875), ("muslim", 207), ("ahmed", 8963), ("tirmidhi", 1235), ("abudawud", 4394)]
    lines += [f"    static let carriesCount = {sum(len(c) for c in carries.values())}",
              "    /// (slug, the row, the row it carries on from)",
              "    static let carries: [(String, Int, Int)] = ["]
    lines += [f'        ("{slug}", {row}, {carries[slug][row]}),' for slug, row in wanted if row in carries.get(slug, {})]
    lines += ["    ]", ""]
    # The rows whose chain goes on in another row's, and the further chains a row gives (the pack's
    # joins block): how many, and a few of each kind read by hand.
    joins = joins or {}
    wanted = [("bukhari", 239), ("muslim", 875), ("muslim", 207), ("muslim", 982), ("muslim", 3557), ("bukhari", 4826),
              ("darimi", 3015)]
    lines += [f"    static let joinsCount = {sum(len(j) for j in joins.values())}",
              "    /// (slug, the row, its join field, its further chains)",
              "    static let joins: [(String, Int, String, [String])] = ["]
    lines += [f'        ("{slug}", {row}, {json.dumps(joins[slug][row][0])}, [{", ".join(json.dumps(a) for a in joins[slug][row][1])}]),'
              for slug, row in wanted if row in joins.get(slug, {})]
    lines += ["    ]", "}", ""]
    hc.SAMPLES.write_text("\n".join(lines), encoding="utf-8")


def main():
    body = json.loads((ENGINE / "db/isnad/chains.json").read_text(encoding="utf-8"))
    people = json.loads((ENGINE / "db/isnad/narrators.json").read_text(encoding="utf-8"))
    order = [b["slug"] for b in body["books"]]
    assert people["books"] == order, "narrators.json and chains.json name different books"
    # The books and their compilers are the engine's (18 since 2026-12-01).
    hc.BOOKS.clear()
    hc.BOOKS.update({b["slug"]: (b["compiler"], b["compilerArabic"]) for b in body["books"]})
    hc.BOOK_SLUGS[:] = order
    books, skipped = read_books(body)
    for slug in order:
        print(f"{slug:22} {len(books[slug]):6,} chains" + (f"  ({skipped[slug]} left out: the row's words differ)" if skipped[slug] else ""))
    narrators, groups = narrators_of(people, books)
    # The English of the narrators a chain describes ("رجل من بني أسد") or writes by a name his page's
    # title does not carry ("الزهري"): chain_phrases.py, shipped as the pack's last block.
    phrases, unread = chain_phrases.build(books, narrators, chain_phrases.swift_static(ROOT))
    for text, mentions, where in unread:
        print(f"  NO ENGLISH for the unnamed narrator \"{text}\" ({mentions}x, e.g. {where}): add it to chain_phrases.WHOLE")
    carries, dropped = read_carries(books)
    joins, unjoined = read_joins(books)
    total, raw = hc.write_pack(books, phrases, carries, joins)
    print(f"  {sum(len(c) for c in carries.values()):,} rows that carry on from another"
          + (f" ({dropped} left out: the app has no chain for the row they name)" if dropped else ""))
    print(f"  {sum(len(j) for j in joins.values()):,} rows with a joined chain or further chains, "
          f"{sum(len(a) for j in joins.values() for _, a in j.values()):,} further chains"
          + (f" ({unjoined} left out: their words or the row they join differ)" if unjoined else ""))
    print(f"{hc.OUT.relative_to(ROOT)}: {total:,} chains, {raw:,} -> {hc.OUT.stat().st_size:,} bytes, read back and verified; "
          f"{sum('|' not in k for k in phrases):,} descriptions and {sum('|' in k for k in phrases):,} other names in English")
    write_samples(books, carries, joins)
    raw = hc.write_narrators_pack(narrators, groups)
    print(f"{hc.NARRATORS_OUT.relative_to(ROOT)}: {len(narrators):,} narrators, {len(groups):,} groups, "
          f"{raw:,} -> {hc.NARRATORS_OUT.stat().st_size:,} bytes, read back and verified")
    hc.write_narrator_samples(narrators, groups, books)
    print(f"{hc.SAMPLES.relative_to(ROOT)} and {hc.NARRATOR_SAMPLES.relative_to(ROOT)} written")


if __name__ == "__main__":
    main()
