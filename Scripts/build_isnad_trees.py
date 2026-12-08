#!/usr/bin/env python3
"""Merge, for every hadith on the shelf, the chains of narrators of every narration that carries its
text (and of the ones that say nearly the same thing) into one tree from the Prophet ﷺ down through
every fork to each compiler, and ship the trees: Resources/Data/Hadith/HadithIsnadTrees.qpk.

Abu, 2026-10-27: "in similar chains and similar Hadiths and show/share chain create one big chain
from prophet Muhammad and all the different forks and all the other chains ... Make all of this
preprocessed and efficient and done so beforehand".

What a tree is made of. A narration's family is itself and every row its similar list names
(SimilarHadiths.qpk: the same text under the same or another chain, and similar wording). Every
member whose chain the app can draw (HadithChains.qpk) contributes each of its roads as one path from
the Prophet ﷺ down to its compiler: the narrators top to bottom, a generation of two joint narrators
("حدثنا فلان وفلان قالا") giving one path through each. The paths are merged where they name the same
narrator (the shelf's narrator index, HadithNarrators.qpk: a name as written), and a relation ("أبيه",
"جده") is the relation of the narrator below it, merged only under the same one.

One join beyond the name as written (`join`), because the same man cited two ways ("عمر" and "عمر بن
الخطاب") would otherwise stand as two forks under the Prophet ﷺ: a shorter name is folded into the
fuller name it begins when that fuller name is the only one it fits among the narrators beside it
(the same narrator above, the same hadith), and, across every chain on the shelf under that same
narrator above, no other narrator of the shorter name is known, or the fuller one outnumbers every
other DOMINANCE to one. "سفيان" under يحيى بن سعيد is never joined to "سفيان بن عيينة" (the Thawri
narrates from him too); "عمر" under the Prophet ﷺ is joined to "عمر بن الخطاب" in the hadith of
intentions, where he is the only Umar beside it and outnumbers every other Umar there a hundred to
one. A relation is joined to another of the same word when the narrators they stand above are
joined. Nothing else is guessed: ابن شهاب and الزهري stay two narrators, as their profiles are. A tree
needs two chains at least; a row with one chain in its family (its own, or one similar row's) has no
tree, the chain sheet already draws it.

Where a chain does not name the Prophet ﷺ (the narrator's own words as written, or a report that
names him only inside the text), its path still hangs from the root, the narration marked as not
raised to him; the app draws that link dashed and says so. Nothing here raises a narration.

    python3 Scripts/build_isnad_trees.py             # writes the pack and UnitTests/HadithIsnadTreeSamples.swift
    python3 Scripts/build_isnad_trees.py --stats     # sizes and shapes, nothing written
    python3 Scripts/build_isnad_trees.py --inspect bukhari:1 muslim:7   # a row's tree as an outline

The pack is the app's pack container (the .qpk layout of QuranPack.swift, `write_pack`): the eager
section names the books in the catalog's order (a leaf names its compiler's book by that index) and
the counts; book n's block maps its rows to their trees (a row block by idInBook: varint tree id,
varint narrations, varint books), one tree being shared by every row whose family and chains come
to the same tree; the blocks after hold the trees, SHARD to a block by tree id, each tree written
in preorder (`serialize`): a flags byte (bits 0-1 the kind: 0 the Prophet ﷺ at the root, 1 a
narrator, 2 a compiler; bit 2 on a narrator when a narration beneath names the Prophet ﷺ), then
for a narrator varint ids (0 for a relation, followed by its text: u8 length, UTF-8), then that many
varint narrator ids, the fullest name first (the joined shorter forms after it), varint children; for a compiler u8 book, varint narrations, each varint idInBook and u8 raised. Names of
numbered narrators are not repeated here: the app reads them from the narrator index. Rerun after
any .hpk rebuild, after build_hadith_chains.py and after build_similar_hadiths.py (this reads both
packs); the samples test holds the pack to what the script built.

The hadiths with the most chains (Abu, 2026-11-23: "would be fire to see/filter Hadiths with the most
amount of chains ... as a filter thing or as another navigation link like most overlap most chains").
A row's fourth number is its CHAINS: how many different chains its narrations come down by, a chain
being the narrators as written from the top down to one compiler, counted once however many
narrations repeat it (the forty narrations of Hammam's sahifah in one book are one chain). It is
counted over a narrower family than the tree's, because two kinds of row are matched to rows that
are not the same hadith, and a count that ranks hadiths must not be led by them (`rank`):
  - a row whose own text only points at another ("عن النبي ﷺ مثله", "نحوه", "بهذا الإسناد"): ninety-six
    such rows carry the same three words and are each other's "same text". It counts no chains.
  - a row of at-Tirmidhi's, whose text ends in his own remarks ("وفي الباب عن ... هذا حديث حسن صحيح"):
    another row of his that is only SIMILAR to it may share nothing but those remarks. It is left
    out of the count; a row of his with the same text, or any other book's row, is counted.
The trees themselves are untouched by this (the tree of such a row still merges what its similar
list names). The last block lists the rows with the most chains, most first, one row for each
hadith (a row most of whose family is already listed is left out): the whole shelf's list, then
each book's own.

    python3 Scripts/build_isnad_trees.py --ranking 40    # the top of the shelf's list, nothing written
"""
import itertools
import json
import re
import struct
import sys
import time
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import build_hadith_chains as chains  # noqa: E402
import build_similar_hadiths as similar  # noqa: E402

OUT = ROOT / "Resources/Data/Hadith/HadithIsnadTrees.qpk"
SAMPLES = ROOT / "UnitTests/HadithIsnadTreeSamples.swift"
SLUGS = similar.SLUGS
KIND_ROOT, KIND_NARRATOR, KIND_LEAF = 0, 1, 2
FLAG_RAISED = 4
SHARD = 512
# A chain of several joint generations gives the product of their people as paths; past this many,
# only the first narrator of each joint generation is followed (never reached on the shelf as read).
MAX_PATHS = 64
# A shorter name joins the fuller one when, under the same narrator above across the shelf, the fuller
# one outnumbers every other narrator the shorter name fits this many to one (`dominant`).
DOMINANCE = 10
# Rows whose narrowest point the books of the science name, and two with no tree (one chain each).
NARROWEST_SAMPLES = [("bukhari", 1), ("muslim", 7371), ("bukhari", 13), ("bukhari", 6675), ("ibnmajah", 1), ("nasai", 2730)]
SAMPLE_ROWS = [("bukhari", 1), ("muslim", 7), ("tirmidhi", 1), ("nasai", 1), ("riyad_assalihin", 1), ("nawawi40", 1),
               ("bukhari", 54), ("ibnmajah", 4137)]
# A hadith is listed among those with the most chains from this many chains up.
MIN_RANKED = 3
# The words a row that only points at another narration is made of, beside the opening words and the
# honorifics (`similar.LEAD_IN`, `similar.NOISE`): "مثله", "نحوه", "بهذا الإسناد", "فذكر الحديث".
POINTER = {'مثله', 'بمثله', 'نحوه', 'بنحوه', 'مثل', 'بمثل', 'نحو', 'بنحو', 'نحوا', 'ذلك', 'فذكر', 'فذكره', 'يذكر', 'وذكر',
           'ذكر', 'معناه', 'بمعناه', 'الحديث', 'حديث', 'حديثه', 'بحديث', 'بهذا', 'هذا', 'بهذه', 'هذه', 'الاسناد',
           'باسناده', 'سواء', 'يفعل', 'القصه'}


# MARK: - What the two packs say

class Node:
    """A node of a chain code, as `chains.Node` with the narrator id the code names."""
    __slots__ = ('first', 'last', 'verb', 'aside', 'joint', 'narrator')

    def __init__(self, first, last, verb, aside, joint, narrator):
        self.first, self.last, self.verb, self.aside, self.joint, self.narrator = first, last, verb, aside, joint, narrator


def parse_layers(text):
    layers = []
    for layer_text in text.split('|'):
        layer = []
        for node_text in layer_text.split('+'):
            narrator = None
            if '@' in node_text:
                node_text, found = node_text.split('@')
                narrator = int(found)
            if node_text.endswith('p'):      # "وعنه", the narrator of the row before (2026-12-01)
                node_text = node_text[:-1]
            joint = node_text.endswith('j')
            if joint:
                node_text = node_text[:-1]
            numbers = [int(x) for x in node_text.split('.')]
            assert len(numbers) in (3, 5), node_text
            layer.append(Node(numbers[0], numbers[1], numbers[2], tuple(numbers[3:5]) if len(numbers) == 5 else None,
                              joint, narrator))
        layers.append(layer)
    return layers


def parse_code(code):
    """The mirror of `HadithChainDecoder.parse` (HadithChains.swift)."""
    if '~' in code:
        code, _ = code.split('~')
    count, body = code.split(':', 1)
    # "<tokens>[s][f<a>.<b>]": a chain its compiler gives without his own link, and one whose foot is
    # not the book's compiler (Hadith-JSON-Engine's marks, 2026-12-01).
    marks = count.lstrip('0123456789')
    count = count[:len(count) - len(marks)]
    prophet = '!' in body
    if prophet:
        body, _ = body.split('!')
    branches = []
    if '=' in body:
        roads, body = body.split('=')
        for road in roads.split('#'):
            layers_text, _, _ = road.partition('^')
            branches.append(parse_layers(layers_text))
    return dict(count=int(count), branches=branches, shared=parse_layers(body), prophet=prophet,
                suspended='s' in marks, foot='f' in marks)


def read_chains():
    """{(slug, idInBook): (parsed code, raw tokens, folded keys)} for every chain the app draws, and
    the compilers' names by slug."""
    eager, blocks, fields = chains.read_container(chains.OUT)
    pos = 4
    books = []
    for _ in range(struct.unpack_from('<I', eager, 0)[0]):
        found = []
        for _ in range(2):
            length = struct.unpack_from('<I', eager, pos)[0]
            found.append(eager[pos + 4:pos + 4 + length].decode('utf-8'))
            pos += 4 + length
        books.append((found[0], found[1], struct.unpack_from('<I', eager, pos)[0]))
        pos += 4
    out, compilers = {}, {}
    for (slug, compiler, count), raw_block in zip(books, blocks):
        compilers[slug] = compiler
        shelf = Hadith(slug)
        by_id = {row.idInBook: index for index, row in enumerate(shelf.rows)}
        for id_in_book, payload in chains.rows_of(raw_block, count):
            item = shelf.item(by_id[id_in_book])
            raw = item.arabic.split()
            parsed = parse_code(payload.decode('ascii'))
            assert parsed['count'] == len(raw), (slug, id_in_book)
            if parsed['suspended'] or parsed['foot']:
                # A tree hangs each road from its compiler; this one has no link of his own to its first
                # narrator, or another man at its foot, so it would draw a link the text does not make.
                continue
            out[(slug, id_in_book)] = (parsed, raw, [chains.key(t) for t in raw])
    return out, compilers


# The similar list's score of each pair (row, member), for the narrowest point (`narrowest_all`).
SCORES = {}


def read_similar():
    """{(slug, idInBook): [(slug, idInBook, tier), ...]} as SimilarHadiths.qpk lists them."""
    eager, blocks, fields = chains.read_container(similar.OUT)
    pos = 4
    books = []
    for _ in range(struct.unpack_from('<I', eager, 0)[0]):
        length = struct.unpack_from('<I', eager, pos)[0]
        slug = eager[pos + 4:pos + 4 + length].decode('utf-8')
        pos += 4 + length
        books.append((slug, struct.unpack_from('<I', eager, pos)[0]))
        pos += 4
    assert [slug for slug, _ in books] == SLUGS
    out = {}
    for (slug, count), raw_block in zip(books, blocks):
        for id_in_book, payload in chains.rows_of(raw_block, count):
            at, matches = 0, []
            while at < len(payload):
                (book, other, tier, score, _, _), at = similar.unpack_record(payload, at)
                matches.append((SLUGS[book], other, tier))
                SCORES[(slug, id_in_book, SLUGS[book], other)] = (tier, score)
            out[(slug, id_in_book)] = matches
    return out


def read_generations():
    """{narrator id: generation} from HadithNarrators.qpk (1 the Companions, 0 unknown)."""
    eager, blocks, fields = chains.read_container(chains.NARRATORS_OUT)
    pos = 4
    for _ in range(struct.unpack_from('<I', eager, 0)[0]):
        pos += 4 + struct.unpack_from('<I', eager, pos)[0]
    count = struct.unpack_from('<I', eager, pos)[0]
    out = {}
    for narrator_id, payload in chains.rows_of(blocks[0], count):
        # name, then u32 narrations, from the Prophet, teacher, ends, six grades, u8 books and their
        # u32 counts, u8 generation (decodeProfile, HadithNarrators.swift).
        at = 4 + struct.unpack_from('<I', payload, 0)[0] + 4 * 4 + 4 * 6
        at += 1 + 4 * payload[at]
        out[narrator_id] = payload[at]
    return out


def read_names():
    """{narrator id: name} from HadithNarrators.qpk, for the outline and the samples."""
    eager, blocks, fields = chains.read_container(chains.NARRATORS_OUT)
    pos = 4
    for _ in range(struct.unpack_from('<I', eager, 0)[0]):
        pos += 4 + struct.unpack_from('<I', eager, pos)[0]
    count = struct.unpack_from('<I', eager, pos)[0]
    names = {}
    for narrator_id, payload in chains.rows_of(blocks[0], count):
        length = struct.unpack_from('<I', payload, 0)[0]
        names[narrator_id] = payload[4:4 + length].decode('utf-8')
    return names


# MARK: - The tree

class Tree:
    __slots__ = ('kind', 'narrator', 'ids', 'texts', 'children', 'book', 'refs', 'raised', 'leaves', 'first')

    def __init__(self, kind, narrator=0, book=None):
        self.kind, self.narrator, self.book = kind, narrator, book
        # Every narrator id joined into this node, the fullest name first; {0} at the root.
        self.ids = [narrator] if narrator else []
        self.texts = Counter()
        self.children = {}
        self.refs = set()
        self.raised = False
        self.leaves = 0
        self.first = None

    @property
    def relation(self):
        return self.kind == KIND_NARRATOR and not self.narrator


WORDS = {}
# Across the shelf: who narrates from whom, by narrator id (0 for the Prophet ﷺ), as the chains name them.
BELOW = defaultdict(Counter)


def shelf_links(chain_rows):
    """Fill WORDS (a narrator id's folded name, as `narrator_key` files it) and BELOW."""
    for (slug, id_in_book), (parsed, raw, keys) in chain_rows.items():
        for path in paths(parsed):
            above = 0 if parsed['prophet'] else None
            for node in path:
                if node.narrator:
                    if node.narrator not in WORDS:
                        WORDS[node.narrator] = tuple((chains.narrator_key(chains.node_key(node, keys)) or '').split())
                    if above is not None:
                        BELOW[above][node.narrator] += 1
                    above = node.narrator
                else:
                    above = None


def is_prefix(short, full):
    return 0 < len(short) < len(full) and full[:len(short)] == short


def dominant(above, short, full_ids):
    """Across the shelf, under the narrators `above`, does the narrator `full_ids` stand alone among
    those the shorter name fits, or outnumber each of the others DOMINANCE to one?"""
    found = Counter()
    for parent in above:
        for child, count in BELOW[parent].items():
            if is_prefix(short, WORDS.get(child, ())):
                found[child] += count
    own = sum(found[i] for i in full_ids)
    others = max((count for child, count in found.items() if child not in full_ids), default=0)
    return others == 0 or own >= DOMINANCE * others


def absorb(into, other):
    """`other` becomes part of `into`: its ids, its spellings, its narrations, its children by key."""
    for narrator_id in other.ids:
        if narrator_id not in into.ids:
            into.ids.append(narrator_id)
    into.ids.sort(key=lambda i: (-len(WORDS.get(i, ())), i))
    if into.kind == KIND_NARRATOR and into.ids:
        into.narrator = into.ids[0]
    into.texts += other.texts
    into.refs |= other.refs
    for key, child in other.children.items():
        if key in into.children:
            absorb(into.children[key], child)
        else:
            into.children[key] = child


def join(node):
    """Fold each child whose name is the beginning of exactly one other child's (the header says when),
    then each relation into the one of the same word whose narrator below it is joined likewise, and
    go on below."""
    named = {c.narrator: c for c in node.children.values() if c.kind == KIND_NARRATOR and c.narrator}
    for narrator_id in sorted(named, key=lambda i: (len(WORDS.get(i, ())), i)):
        short = named.get(narrator_id)
        if short is None:
            continue
        words = WORDS.get(narrator_id, ())
        fuller = [c for c in named.values() if c is not short and any(is_prefix(words, WORDS.get(i, ())) for i in c.ids)]
        if len(fuller) != 1:
            continue
        full = fuller[0]
        if not node.relation and not dominant(node.ids or [0], words, set(full.ids)):
            continue
        absorb(full, short)
        del named[narrator_id]
        node.children = {k: c for k, c in node.children.items() if c is not short}
    relations = [(k, c) for k, c in node.children.items() if c.relation and isinstance(k[2], tuple) and k[2][0] != 'book']
    for key, short in relations:
        if key not in node.children:
            continue
        _, text, (anchor, distance) = key
        words = WORDS.get(anchor, ())
        fuller = [(k, c) for k, c in node.children.items()
                  if c is not short and c.relation and k[1] == text and isinstance(k[2], tuple) and k[2][0] != 'book'
                  and k[2][1] == distance and is_prefix(words, WORDS.get(k[2][0], ()))]
        if len(fuller) != 1:
            continue
        absorb(fuller[0][1], short)
        del node.children[key]
    for child in list(node.children.values()):
        if child.kind != KIND_LEAF:
            join(child)


def paths(parsed):
    """Every road of a chain as a list of nodes top to bottom (the Prophet ﷺ and the compiler left
    out): the shared part, then each branch; a joint generation gives a path through each of its
    narrators."""
    top_down = list(reversed(parsed['shared']))
    roads = [top_down + list(reversed(layers)) for layers in parsed['branches']] or [top_down]
    out = []
    for road in roads:
        combos = 1
        for layer in road:
            combos *= len(layer)
        if combos > MAX_PATHS:
            out.append([layer[0] for layer in road])
        else:
            out.extend(list(combo) for combo in itertools.product(*road))
    return out


def path_keys(path, book, keys):
    """What each node of a path is merged by: the narrator id, or for a relation ("أبيه") its folded
    text under the first numbered narrator below it (the one it is the relation of), at that distance."""
    out = []
    for index, node in enumerate(path):
        if node.narrator:
            out.append(('n', node.narrator))
            continue
        anchor = next(((other.narrator, j - index) for j, other in enumerate(path) if j > index and other.narrator), None)
        out.append(('r', chains.node_key(node, keys), anchor or ('book', book)))
    return out


def build_tree(members, chain_rows):
    """One tree over the chains of `members` [(slug, idInBook)]: paths merged from the root down."""
    root = Tree(KIND_ROOT)
    for slug, id_in_book in members:
        parsed, raw, keys = chain_rows[(slug, id_in_book)]
        book = SLUGS.index(slug)
        for path in paths(parsed):
            current = root
            for node, key in zip(path, path_keys(path, book, keys)):
                child = current.children.get(key)
                if child is None:
                    child = current.children[key] = Tree(KIND_NARRATOR, narrator=node.narrator or 0)
                if not node.narrator:
                    child.texts[chains.node_text(raw, node)] += 1
                current = child
            leaf = current.children.get(('book', book))
            if leaf is None:
                leaf = current.children[('book', book)] = Tree(KIND_LEAF, book=book)
            leaf.refs.add((id_in_book, parsed['prophet']))
    root.ids = [0]
    join(root)
    settle(root)
    return root


def settle(node):
    """Counts and the canonical order: the largest subtree first, then the shelf's order of the first
    narration beneath; a compiler's narrations by number."""
    if node.kind == KIND_LEAF:
        node.leaves = 1
        node.raised = any(raised for _, raised in node.refs)
        node.refs = sorted(node.refs)
        node.first = (node.book, node.refs[0][0])
        return
    for child in node.children.values():
        settle(child)
    ordered = sorted(node.children.values(), key=lambda c: (-c.leaves, c.first))
    node.children = ordered
    node.leaves = sum(c.leaves for c in ordered)
    node.raised = any(c.raised for c in ordered)
    node.first = ordered[0].first


def serialize(node, out=None):
    out = bytearray() if out is None else out
    flags = node.kind | (FLAG_RAISED if node.kind == KIND_NARRATOR and node.raised else 0)
    out.append(flags)
    if node.kind == KIND_LEAF:
        out.append(node.book)
        out += similar.varint(len(node.refs))
        for id_in_book, raised in node.refs:
            out += similar.varint(id_in_book) + bytes([1 if raised else 0])
        return out
    if node.kind == KIND_NARRATOR:
        out += similar.varint(len(node.ids))
        if not node.ids:
            text = node.texts.most_common(1)[0][0].encode('utf-8')
            assert len(text) < 256
            out += bytes([len(text)]) + text
        for narrator_id in node.ids:
            out += similar.varint(narrator_id)
    out += similar.varint(len(node.children))
    for child in node.children:
        serialize(child, out)
    return out


def outline(node, names, depth=0, lines=None):
    """The tree as lines, one per node in preorder: what the samples test rebuilds from the app's decoding."""
    lines = [] if lines is None else lines
    if node.kind == KIND_ROOT:
        lines.append(f'{depth}:root')
    elif node.kind == KIND_LEAF:
        refs = ','.join(f'{i}{"^" if raised else ""}' for i, raised in node.refs)
        lines.append(f'{depth}:{SLUGS[node.book]}:{refs}')
    else:
        text = names.get(node.narrator, '') if node.narrator else node.texts.most_common(1)[0][0]
        ids = '+'.join(str(i) for i in node.ids) if node.ids else '0'
        lines.append(f'{depth}:{ids}{"^" if node.raised else ""}:{text}')
    for child in node.children if node.kind != KIND_LEAF else []:
        outline(child, names, depth + 1, lines)
    return lines


def build_all(chain_rows, similar_rows):
    """({(slug, id): (tree id, narrations, books)}, [tree bytes by id - 1], [tree roots]) over the shelf."""
    index, trees, roots, ids = {}, [], [], {}
    for slug in SLUGS:
        shelf = Hadith(slug)
        for row in shelf.rows:
            key = (slug, row.idInBook)
            family = [key] + [(s, i) for s, i, _ in similar_rows.get(key, [])]
            members = [m for m in family if m in chain_rows]
            if len(members) < 2:
                continue
            root = build_tree(members, chain_rows)
            payload = bytes(serialize(root))
            tree_id = ids.get(payload)
            if tree_id is None:
                tree_id = ids[payload] = len(trees) + 1
                trees.append(payload)
                roots.append(root)
            index[key] = (tree_id, len(members), len({m[0] for m in members}))
    return index, trees, roots


# MARK: - The hadiths with the most chains

def substance(raw, parsed):
    """The words of a row's own text that say something: what follows its chain (the whole row when
    the app draws no chain for it) without the opening words, the honorifics and the pointing words."""
    start = 0
    if parsed:
        nodes = [node for layer in parsed['shared'] for node in layer]
        nodes += [node for layers in parsed['branches'] for layer in layers for node in layer]
        start = max((node.last for node in nodes), default=-1) + 1
    words = [similar.fold(token) for token in raw[start:]]
    return [w for w in words if w and w not in similar.LEAD_IN and w not in similar.NOISE and w not in similar.DROP
            and w not in POINTER]


def rank(index, chain_rows, similar_rows):
    """({(slug, id): chains}, the shelf's rows with the most chains, {slug: that book's}).

    The count and the two rules are the header's. The order is by chains, then by the books and the
    narrations of the row's tree (the numbers the app holds, so it sorts any list of its own the same
    way), then the shelf's order."""
    pointing, english = set(), {}
    for slug in SLUGS:
        shelf = Hadith(slug)
        for position, row in enumerate(shelf.rows):
            key = (slug, row.idInBook)
            found = chain_rows.get(key)
            if found is None and key not in index:
                continue
            item = shelf.item(position)
            english[key] = bool(item.text.strip())
            if len(substance(found[1] if found else item.arabic.split(), found[0] if found else None)) < 2:
                pointing.add(key)

    signatures = {}

    def signature(key):
        if key not in signatures:
            parsed, _, keys = chain_rows[key]
            book = SLUGS.index(key[0])
            signatures[key] = (book, frozenset(tuple(path_keys(path, book, keys)) for path in paths(parsed)))
        return signatures[key]

    families = {}

    def family(key):
        if key not in families:
            members = [key] if key in chain_rows else []
            for slug, id_in_book, tier in similar_rows.get(key, []):
                member = (slug, id_in_book)
                if member not in chain_rows or member in pointing:
                    continue
                if tier == similar.TIER_SIMILAR and slug == key[0] == 'tirmidhi':
                    continue
                members.append(member)
            families[key] = frozenset(members)
        return families[key]

    counts = {key: 0 if key in pointing else len({signature(member) for member in family(key)}) for key in index}

    def order(key):
        return (-counts[key], -index[key][2], -index[key][1], SLUGS.index(key[0]), key[1])

    def listed(keys, translated):
        taken, chosen, out = set(), set(), []
        for key in sorted(keys, key=order):
            if counts[key] < MIN_RANKED:
                break
            members = family(key)
            if key in taken or 2 * len(members & taken) >= len(members):
                taken |= members
                continue
            pick = key
            if translated and not english[key]:
                # The same hadith in a book the app has in English, when its own count is as good
                # as this one's to within a tenth: the row a reader of English can read.
                close = [m for m in members if m in index and english.get(m) and 10 * counts[m] >= 9 * counts[key]
                         and counts[m] >= MIN_RANKED]
                if close:
                    pick = min(close, key=order)
            taken |= members | family(pick) | {key, pick}
            # Two rows of one hadith can both be sent to the same translated row: it is listed once.
            if pick not in chosen:
                chosen.add(pick)
                out.append(pick)
        return sorted(out, key=order)

    shelf_list = listed(index, True)
    books = {slug: listed([key for key in index if key[0] == slug], False) for slug in SLUGS}
    # A row with a chain and no tree (no other narration of it has one) is one chain, or none when
    # its text only points at another; the narrowest point is counted for it as for any other.
    for key in chain_rows:
        if key not in counts:
            counts[key] = 0 if key in pointing else 1
    return counts, shelf_list, books, len(pointing), family, pointing


# MARK: - The narrowest point

# Abu, 2026-11-28: "for every Hadith mention how many chains and book it's in ... Can we mention whether
# ahad or Aziz or mutawaatir or whatever too there". The books of the science name a hadith by how few
# carry it at its narrowest level (Ibn Hajar, Nukhbat al-Fikar): one, ghareeb; two, azeez; three or more,
# mashhoor; so many at every level that they could not agree on a lie, mutawaatir. Counted here as the
# most chains that share no narrator: the fewest narrators whose removal would cut every chain from the
# Prophet ﷺ to its compilers (Menger: the same number). Where the chains meet in one man (the hadith of
# intentions in Umar, then Alqamah, then at-Taymi, then Yahya ibn Sa'id) that is one, however wide the
# fan below him. A narrator is one man wherever the row's tree joined his names (`join`); a relation
# ("أبيه") is the relation of the narrator below it. Over the same narrations as the chains count.
# The compilers themselves are not counted: two compilers who heard it from one teacher are one road.
#
# Mutawaatir is not given from a number: the majority hold it has no fixed count, and the shelf holds
# seventeen books of the hundreds that carried hadith, so a hadith that has fewer chains here may have
# more elsewhere. What the app says is the count at the narrowest point in these chains, and the name
# that count carries; MUTAWAATIR_FROM is as-Suyuti's floor (ten at every level, al-Azhar al-Mutanaathirah).
MUTAWAATIR_FROM = 10
# Similar wording counts toward the narrowest point from this score up. The similar script reads 60
# and up as the same narration in another book, but for a count that names a hadith 60 to 79 let in
# other hadiths of like words: at 60, "Islam is built on five" (bukhari:8) counted Mu'adh's "the keys
# of Paradise" and the hadith of Jibril and came to mashhoor; at 80 it is Ibn Umar and Jarir, azeez,
# as the books have it, and "whoever lies upon me" stays mutawaatir (12). Same text alone (101) is too
# strict: narrations told in their sense differ in words, and nearly everything fell to one.
SAME_NARRATION_SCORE = 80
NARROWEST_CAP = 99
# The most narrators the pack names at a narrowest point: ghareeb, azeez and the first of the mashhoor.
NAMED_CUT = 3


class Joins:
    """Union-find over narrator ids: the names a row's tree joined into one man are one man everywhere
    in that row's chains. For the count, one more join than the tree makes, because a count that names
    a hadith must err low, never high: a shorter name ("عبد الله") is one man with the fuller name it
    begins ("عبد الله بن عمر") when that is the only fuller one beside it, whatever the shelf says of
    the name elsewhere (the tree's `join` also asks the shelf, and keeps the two apart when it is not
    sure; here that doubt would make one Companion two)."""
    def __init__(self, root=None):
        self.parent = {}
        if root is not None:
            self.walk(root)

    def walk(self, node):
        if node.kind == KIND_NARRATOR and len(node.ids) > 1:
            for other in node.ids[1:]:
                self.union(node.ids[0], other)
        if node.kind == KIND_LEAF:
            return
        named = [c for c in node.children if c.kind == KIND_NARRATOR and c.ids]
        for short in named:
            words = WORDS.get(short.ids[0], ())
            if not words:
                continue
            fuller = [c for c in named if c is not short and any(is_prefix(words, WORDS.get(i, ())) for i in c.ids)]
            if len(fuller) == 1:
                self.union(fuller[0].ids[0], short.ids[0])
        for child in node.children:
            self.walk(child)

    def find(self, x):
        while self.parent.get(x, x) != x:
            self.parent[x] = self.parent.get(self.parent[x], self.parent[x])
            x = self.parent[x]
        return x

    def union(self, a, b):
        ra, rb = self.find(a), self.find(b)
        if ra != rb:
            self.parent[rb] = ra


def narrowest(members, chain_rows, joins):
    """The most chains of `members` that share no narrator (unit vertex capacities, Edmonds-Karp), with
    what the app draws around it (Abu, 2026-11-30: "I still don't get what narrower point means does that
    mean the companion? ... Should we show narrowest and widest point too? Like how many companions after
    the prophet (or if no prophet then the first guy in the chain) and how many of the last guys in the
    chain"): (count, TOP, BOTTOM, CUT). TOP is how many different narrators stand at the head of these
    chains (the Companions where they reach the Prophet ﷺ), BOTTOM how many at their feet (the compilers'
    own teachers); both are levels every chain passes, so neither is below the count. CUT is where the
    count is met nearest the Prophet ﷺ: the narrators of the smallest set every chain passes through, as
    narrator ids (0 for a relation, "أبيه"), empty when the count reached its cap."""
    if not members:
        return 0, 0, 0, []
    capacity = defaultdict(int)
    graph = defaultdict(set)

    def link(u, v, cap):
        if capacity[(u, v)] < cap:
            capacity[(u, v)] = cap
        graph[u].add(v)
        graph[v].add(u)

    infinite = 1 << 20
    # The chains that reach the Prophet ﷺ, where any does: a narration whose chain stops at a Companion
    # or a Successor (or names the Prophet ﷺ only further into its text than the parse reads) is not a
    # road of the Prophetic hadith, and its narrator at the top would stand as a road of his own.
    raised = [key for key in members if chain_rows[key][0]['prophet']]
    def ident_of(key_part):
        if key_part[0] == 'n':
            return ('n', joins.find(key_part[1]))
        _, text, anchor = key_part
        if anchor[0] != 'book':
            anchor = (joins.find(anchor[0]), anchor[1])
        return ('r', text, anchor)

    heads, feet = set(), set()
    for key in raised or members:
        parsed, _, keys = chain_rows[key]
        book = SLUGS.index(key[0])
        for path in paths(parsed):
            previous = 'S'
            for key_part in path_keys(path, book, keys):
                ident = ident_of(key_part)
                if previous == 'S':
                    heads.add(ident)
                link(previous, (ident, 0), infinite)
                link((ident, 0), (ident, 1), 1)
                previous = (ident, 1)
            link(previous, 'T', infinite)
    # The feet are every narration's, raised or not: the compilers' teachers who carried this text,
    # whether or not the parse saw the Prophet ﷺ named over its chain (the hadith of intentions has
    # one raised chain to the parse and thirteen narrations).
    for key in members:
        parsed, _, keys = chain_rows[key]
        book = SLUGS.index(key[0])
        for path in paths(parsed):
            if path:
                feet.add(ident_of(path_keys(path, book, keys)[-1]))
    flow = 0
    reachable = None
    while flow < NARROWEST_CAP:
        came = {'S': None}
        queue = ['S']
        for u in queue:
            if u == 'T':
                break
            for v in graph[u]:
                if v not in came and capacity[(u, v)] > 0:
                    came[v] = u
                    queue.append(v)
        if 'T' not in came:
            reachable = came
            break
        v = 'T'
        while came[v] is not None:
            u = came[v]
            capacity[(u, v)] -= 1
            capacity[(v, u)] += 1
            v = u
        flow += 1
    cut = []
    if reachable is not None:
        # The source side of the residual graph: a narrator entered but not passed is one the flow
        # saturated, the first such on every road down from the Prophet ﷺ.
        cut = sorted(ident[1] if ident[0] == 'n' else 0
                     for ident in {u[0] for u in reachable if isinstance(u, tuple) and u[1] == 0}
                     if (ident, 1) not in reachable)
    return flow, len(heads), len(feet), cut


def same_narration(key, member):
    """The member carries the row's text, or wording close enough to be the same narration."""
    tier, score = SCORES.get((key[0], key[1], member[0], member[1]), (similar.TIER_SIMILAR, 0))
    return tier != similar.TIER_SIMILAR or score >= SAME_NARRATION_SCORE


def narrowest_all(index, roots, chain_rows, counts, family, pointing):
    """{(slug, id): (the narrowest point, top, bottom, narrations counted, cut)} for every row the pack
    lists: 0 and nothing else where it counts no chains (`narrowest` says what top, bottom and cut are)."""
    out, cache = {}, {}
    for key in counts:
        if key in pointing or counts[key] == 0:
            out[key] = (0, 0, 0, 0, [])
            continue
        members = frozenset(m for m in family(key) if m == key or same_narration(key, m))
        # How many narrations the count is over (the row and those of its wording): the card says
        # so, beside the chains the row's line counts, which take in similar wording too.
        counted = sum(1 for m in members if m in chain_rows)
        tree_id = index[key][0] if key in index else 0
        found = cache.get((tree_id, members))
        if found is None:
            joins = Joins(roots[tree_id - 1]) if tree_id else Joins()
            found = cache[(tree_id, members)] = narrowest(sorted(members), chain_rows, joins)
        flow, top, bottom, cut = found
        if flow > counts[key]:
            # Never more than the chains the row is said to come down by: one narration's two roads
            # from two Companions is one chain to the reader, and the row says so. Its ends are then
            # left unsaid: two Companions over a narrowest point of one would draw a level that is
            # not there.
            out[key] = (counts[key], 0, 0, counted, [])
        else:
            # The cut is named only where there are few to name (ghareeb, azeez, three).
            out[key] = (flow, top, bottom, counted, cut if flow <= NAMED_CUT else [])
    return out


def own_length(key, chain_rows, teachers, generations):
    """How many narrators the row's own chain has on its counted road, the Prophet ﷺ and the compiler
    left out (Abu, 2026-11-30: "how many people in the chain?"), times four, plus two when that road is
    whole (`whole_road`), plus one when the chain names the Prophet ﷺ; 0 for a row with no chain the
    app reads."""
    if key not in chain_rows:
        return 0
    parsed, raw = chain_rows[key][0], chain_rows[key][1]
    roads = [story_told(piece, generations) for path in paths(parsed) if path
             for piece in chains_read_as_one(path, teachers[key[0]], raw, generations)]
    if not roads:
        return 0
    # A road counts when its foot is one of the compiler's own teachers: a narrator the same book
    # names at the foot of TEACHER_FEET or more chains of one road. A road that starts mid-chain is
    # short by everyone under its joint: Musnad Ahmad 20337 ("... عن الحسن، عن أبي بكرة، وعن محمد بن
    # سيرين، عن أبي بكرة") and 24578 ("عن الزهري، قال وأخبرني عروة بن الزبير، أن عائشة") read as two
    # narrators to the Prophet ﷺ, at the head of the Shortest Chains page (2026-12-06), where their
    # chains have five. Where no road's foot is a teacher, "وعن" ("and from") still marks a road
    # joined on below.
    taught = [path for path in roads if teachers[key[0]][foot_key(path[-1], raw)] >= TEACHER_FEET]
    if len(roads) > 1 and taught:
        road = min(taught, key=len)
    else:
        road = min([path for path in roads if not hangs_from_a_road(path, raw)] or roads, key=len)
    whole = ((len(roads) == 1 or bool(taught)) and whole_road(key[0], road, generations)
             and not corroborated(road, raw))
    return len(road) * 4 + (2 if whole else 0) + (1 if parsed['prophet'] else 0)


def corroborated(road, raw):
    """Whether a road takes in a narrator the text brings with "تابعه" ("he was corroborated by"): a
    second chain beside the first, not a link of it. Al-Bukhari 4826 ("حدثنا عثمان، حدثنا جرير، عن
    منصور، مثله. تابعه بشر عن ابن المبارك، عن شعبة. وتابعه ابن جريج ...") read as ten narrators for
    five, at the foot of the Shortest Chains page (2026-12-06)."""
    for node in road:
        if 0 <= node.verb < len(raw):
            word = re.sub(r'[\u064B-\u0652\u0670\u0640]', '', raw[node.verb]).strip('،,.:؛\u200f')
            if re.match(r'^و?تابع', word):
                return True
    return False


# How many generations later than the narrator it seems to hear from a compiler's teacher must stand
# for the two to be two chains read as one (`chains_read_as_one`).
JOINT_GENERATIONS = 2


def chains_read_as_one(road, teachers, raw, generations):
    """A road split into the chains it holds where the reader ran two together. A compiler who gives a
    second chain without a "ح" has it read as one road through both: al-Bukhari 2788 ("حدثنا مسدد ...
    عن علي، حدثنا قبيصة، حدثنا سفيان ... سمعت عليا") read as eleven narrators, 5972 and Musnad Ahmad
    1275 and 1681 as ten, where each chain has five (2026-12-06, the longest rows of the Shortest
    Chains page). The mark: a narrator named a second time (the same id, or the same name where the
    reader gave the second naming another id, as Ahmad 1681's "عبد الله بن جعفر"), heard from one of
    the compiler's teachers (`teachers`, by `foot_key`) who stands JOINT_GENERATIONS or more
    generations after the first naming. The chain above that teacher is one; the other runs from the
    second naming down, under the part of the road above the first. A name repeated without both (a
    relation the reader gave the wrong id, Malik 308's "or from") is left alone."""
    seen = {}
    for at, node in enumerate(road):
        keys = [key for key in (node.narrator, written_name(node, raw)) if key]
        first = next((seen[key] for key in keys if key in seen), None)
        if first is not None and at:
            above = road[at - 1]
            heard, teacher = generations.get(road[first].narrator, 0), generations.get(above.narrator, 0)
            if (heard and teacher and teacher - heard >= JOINT_GENERATIONS
                    and teachers[foot_key(above, raw)] >= TEACHER_FEET):
                return (chains_read_as_one(road[:at], teachers, raw, generations)
                        + chains_read_as_one(road[:first] + road[at:], teachers, raw, generations))
        for key in keys:
            seen.setdefault(key, at)
    return [road]


def written_name(node, raw):
    """A narrator's name as the chain writes it, marks and "و" off ("عبد الله بن جعفر"), for a name of
    two words or more; None for one word ("سفيان"), which too many share."""
    words = [re.sub(r'[\u064B-\u0652\u0670\u0640]', '', word).strip('،,.:؛\u200f') for word in raw[node.first:node.last + 1]]
    if words and words[0].startswith('و') and len(words[0]) > 2:
        words[0] = words[0][1:]
    return ('name', ' '.join(words)) if len(words) >= 2 else None


# Companions in a row at the top of a road past which they are the people a story names, not a chain.
STORY_COMPANIONS = 4


def story_told(road, generations):
    """A road counted from the Companion who tells the story, where STORY_COMPANIONS or more stand in a
    row at its top: an-Nasa'i 3614, 3615 and 3188, where al-Ahnaf hears Uthman ask Ali, Talha, az-Zubayr
    and Sa'd ("أنشدكم بالله"), read as eleven and ten narrators for seven (2026-12-06). Two or three in a
    row are left whole: a Companion from a Companion is common, and three can be a true chain (at-
    Tirmidhi 3117: Sahl from Marwan from Zayd ibn Thabit)."""
    companions = 0
    for node in road:
        if generations.get(node.narrator) != 1:
            break
        companions += 1
    return road[companions - 1:] if companions >= STORY_COMPANIONS else road


# A narrator at the foot of this many one-road chains of a book is one of its compiler's teachers.
TEACHER_FEET = 3
# The fewest narrators a whole road to a Companion can have: the compiler's teacher, a Successor, the
# Companion (al-Bukhari's thulaathiyyaat; Malik's Muwatta' counts Malik himself). Muslim, Abu Dawud and
# an-Nasa'i start at four: every one of their rows that read three on 2026-12-06 was a chain cut short
# (Muslim 5109 leaves out al-Layth under Muhammad ibn Rumh; Abu Dawud 3094 has Yahya hear Aisha).
SHORTEST_WHOLE = 3
SHORTEST_WHOLE_IN = {'muslim': 4, 'abudawud': 4, 'nasai': 4}


def whole_road(slug, road, generations):
    """Whether a counted road runs whole, from the compiler's teacher up to a Companion: its top is a
    Companion in the narrators pack (generation 1), and it is not shorter than a whole road can be. A
    road that stops at a Successor or later, or that skips a generation, was cut short where it was
    read; the Shortest Chains page lists only whole roads."""
    top = road[0].narrator
    return bool(top) and generations.get(top) == 1 and len(road) >= SHORTEST_WHOLE_IN.get(slug, SHORTEST_WHOLE)


def foot_key(node, raw):
    """Who stands at a road's foot: their narrator id, or the folded words where none was found."""
    if node.narrator:
        return node.narrator
    return ('text', ' '.join(re.sub(r'[\u064B-\u0652\u0670\u0640]', '', word).strip('،,.')
                             for word in raw[node.first:node.last + 1]))


def compilers_teachers(chain_rows):
    """{slug: Counter of foot keys}: who stands at the foot of each book's chains of one road."""
    out = defaultdict(Counter)
    for (slug, _), row in chain_rows.items():
        parsed, raw = row[0], row[1]
        if parsed['branches']:
            continue
        for path in paths(parsed):
            if path:
                out[slug][foot_key(path[-1], raw)] += 1
    return out


def hangs_from_a_road(path, raw):
    """Whether a road's foot is joined on with "وعن" rather than told by the compiler's teacher."""
    verb = path[-1].verb
    if not 0 <= verb < len(raw):
        return False
    word = re.sub(r'[\u064B-\u0652\u0670\u0640]', '', raw[verb]).strip('،,.')
    return word == 'وعن'


# MARK: - The pack

def row_values(index, counts, narrow, chain_rows):
    """{(slug, id): (tree id or 0, narrations, books, chains, narrowest, top, bottom, narrations counted,
    own length, cut count, cut ids...)} for every row the pack lists: the rows with a tree, and the rows
    with a chain and no tree (one narration, one book)."""
    out = {}
    teachers, generations = compilers_teachers(chain_rows), read_generations()
    for key in counts:
        tree_id, narrations, in_books = index.get(key, (0, 1, 1))
        flow, top, bottom, counted, cut = narrow[key]
        out[key] = (tree_id, narrations, in_books, counts[key], flow, top, bottom, counted, own_length(key, chain_rows, teachers, generations),
                    len(cut), *cut)
    return out


def write_pack(index, trees, counts, shelf_list, books, values):
    """HadithIsnadTrees.qpk (QuranPackContainer, QuranPack.swift):

      header (48), block table (16 per block); records = blocks, units = rows listed
      eager (LZFSE)   u32 books, then per book: string slug, u32 rows listed; u32 rows, u32 trees,
                      u32 shard, u32 shards
      block 0..B-1    book n's rows: a row block by idInBook, every row with a tree or a chain; a row's
                      payload varint tree id (0: no tree, its chain is its family's only one), varint
                      narrations in the tree, varint books in it, varint chains (`rank`), varint the
                      narrowest point (`narrowest_all`), then (2026-11-30) varint TOP and varint BOTTOM
                      (how many narrators head and foot the counted chains, 0 where unsaid), varint how
                      many narrations the narrowest point was counted over, varint the own chain's length (narrators on its counted road, times four, plus two when
                      that road runs whole to a Companion, plus one when it names the Prophet ﷺ; 0
                      with no chain; times two before 2026-12-06), varint how many narrators stand at the
                      narrowest point by name, and that many varint narrator ids (0 for a relation)
      block B..       the trees, SHARD to a block by tree id (1-based): a row block, a row's payload
                      the tree in preorder (`serialize`)
      the last block  the rows with the most chains, most first: a row block of B + 1 rows, row 0 the
                      whole shelf's (u8 book, varint idInBook each), row n + 1 book n's (varint idInBook)

    The eager section ends with one more u32 after the shards: how many rows the shelf's list holds.
    Then reads the file back as the app will and checks every row and tree."""
    eager = bytearray(struct.pack('<I', len(SLUGS)))
    blocks = []
    for slug in SLUGS:
        rows = [(i, b''.join(similar.varint(v) for v in found)) for (s, i), found in values.items() if s == slug]
        blocks.append(chains.row_block(rows))
        data = slug.encode('utf-8')
        eager += struct.pack('<I', len(data)) + data + struct.pack('<I', len(rows))
    shards = (len(trees) + SHARD - 1) // SHARD
    eager += struct.pack('<IIIII', len(values), len(trees), SHARD, shards, len(shelf_list))
    for shard in range(shards):
        members = trees[shard * SHARD:(shard + 1) * SHARD]
        blocks.append(chains.row_block([(shard * SHARD + n + 1, payload) for n, payload in enumerate(members)]))
    blocks.append(chains.row_block(ranking_rows(shelf_list, books)))
    chains.write_container(OUT, eager, blocks, len(blocks), len(values))
    verify_pack(values, trees, shelf_list, books)
    return sum(len(b) for b in blocks)


def ranking_rows(shelf_list, books):
    rows = [(0, b''.join(bytes([SLUGS.index(slug)]) + similar.varint(i) for slug, i in shelf_list))]
    for n, slug in enumerate(SLUGS):
        rows.append((n + 1, b''.join(similar.varint(i) for _, i in books[slug])))
    return rows


def verify_pack(values, trees, shelf_list, books):
    eager, blocks, fields = chains.read_container(OUT)
    assert fields[6] == len(blocks) and fields[7] == len(values)
    pos = 4
    assert struct.unpack_from('<I', eager, 0)[0] == len(SLUGS)
    for slug in SLUGS:
        length = struct.unpack_from('<I', eager, pos)[0]
        assert eager[pos + 4:pos + 4 + length].decode('utf-8') == slug
        pos += 4 + length
        assert struct.unpack_from('<I', eager, pos)[0] == sum(1 for s, _ in values if s == slug), slug
        pos += 4
    rows, count, shard, shards, ranked = struct.unpack_from('<IIIII', eager, pos)
    assert pos + 20 == len(eager) and rows == len(values) and count == len(trees) and shard == SHARD
    assert ranked == len(shelf_list) and len(blocks) == len(SLUGS) + shards + 1
    for book, slug in enumerate(SLUGS):
        expected = sorted((i, v) for (s, i), v in values.items() if s == slug)
        found = chains.rows_of(blocks[book], len(expected))
        assert [i for i, _ in found] == [i for i, _ in expected], slug
        for (id_in_book, payload), (_, wanted) in zip(found, expected):
            at = 0
            read = []
            while at < len(payload):
                value, at = similar.read_varint(payload, at)
                read.append(value)
            assert at == len(payload) and read == list(wanted) and len(read) == 10 + read[9], slug
    lists = chains.rows_of(blocks[-1], len(SLUGS) + 1)
    assert [row_id for row_id, _ in lists] == list(range(len(SLUGS) + 1))
    at, found = 0, []
    while at < len(lists[0][1]):
        book = lists[0][1][at]
        id_in_book, at = similar.read_varint(lists[0][1], at + 1)
        found.append((SLUGS[book], id_in_book))
    assert found == shelf_list
    for n, slug in enumerate(SLUGS):
        at, found = 0, []
        while at < len(lists[n + 1][1]):
            id_in_book, at = similar.read_varint(lists[n + 1][1], at)
            found.append((slug, id_in_book))
        assert found == books[slug], slug
    for shard_index in range(shards):
        members = trees[shard_index * SHARD:(shard_index + 1) * SHARD]
        for (row_id, payload), (n, expected) in zip(chains.rows_of(blocks[len(SLUGS) + shard_index], len(members)), enumerate(members)):
            assert row_id == shard_index * SHARD + n + 1 and payload == expected


def write_samples(index, roots, names, counts, shelf_list, books, values):
    lines = ['// GENERATED by Scripts/build_isnad_trees.py: do not edit. A few rows\' trees of narrators exactly',
             '// as HadithIsnadTrees.qpk holds them (HadithIsnadTreesTests): the tree in preorder, one line per',
             '// node, "depth:root", "depth:narrator ids joined by +[^ raised]:name" (0 is a relation, with its text), or',
             '// "depth:book:idInBook[^ raised],...".',
             '', 'enum HadithIsnadTreeSamples {',
             '    struct Sample { let slug: String; let idInBook: Int; let tree: Int; let narrations: Int; let books: Int; let chains: Int; let narrowest: Int; let outline: [String] }',
             f'    static let books = [{", ".join(json.dumps(s) for s in SLUGS)}]',
             f'    static let rowCount = {len(values)}',
             f'    static let treeRowCount = {len(index)}',
             f'    static let treeCount = {len(roots)}',
             f'    static let shard = {SHARD}',
             '    /// The rows with the most chains: how many the shelf\'s list holds, its first rows with their',
             '    /// chains, and how many each book\'s own list holds.',
             f'    static let rankedCount = {len(shelf_list)}',
             '    static let mostChains: [(slug: String, idInBook: Int, chains: Int)] = ['
             + ', '.join(f'("{slug}", {i}, {counts[(slug, i)]})' for slug, i in shelf_list[:12]) + ']',
             '    static let rankedInBook: [String: Int] = ['
             + ', '.join(f'"{slug}": {len(books[slug])}' for slug in SLUGS) + ']',
             '    /// The narrowest point of a few rows the books of the science name (and two with no tree):',
             '    /// the hadith of intentions ghareeb, "whoever lies upon me" mutawaatir; (slug, id, tree?, chains, narrowest).',
             '    static let narrowest: [(slug: String, idInBook: Int, hasTree: Bool, chains: Int, narrowest: Int)] = ['
             + ', '.join(f'("{slug}", {i}, {"true" if values[(slug, i)][0] else "false"}, {values[(slug, i)][3]}, {values[(slug, i)][4]})'
                         for slug, i in NARROWEST_SAMPLES) + ']',
             '    /// The same rows\' ends, narrations counted and own chain (2026-11-30): (slug, id, top, bottom,',
             '    /// counted, own length x4 + whole x2 + raised, cut ids).',
             '    static let ends: [(slug: String, idInBook: Int, top: Int, bottom: Int, counted: Int, length: Int, cut: [Int])] = ['
             + ', '.join(f'("{slug}", {i}, {values[(slug, i)][5]}, {values[(slug, i)][6]}, {values[(slug, i)][7]}, {values[(slug, i)][8]}, '
                         f'[{", ".join(str(n) for n in values[(slug, i)][10:])}])'
                         for slug, i in NARROWEST_SAMPLES) + ']',
             '    /// Rows whose own text only points at another narration: they count no chains.',
             '    static let pointing: [(slug: String, idInBook: Int)] = [("ahmed", 12820), ("ahmed", 1701), ("bukhari", 1162)]',
             '    static let all: [Sample] = [']
    for slug, id_in_book in SAMPLE_ROWS:
        found = index.get((slug, id_in_book))
        assert found, f'{slug}:{id_in_book} has no tree'
        tree_id, narrations, in_books = found
        text = ', '.join(json.dumps(line, ensure_ascii=False) for line in outline(roots[tree_id - 1], names))
        lines.append(f'        Sample(slug: "{slug}", idInBook: {id_in_book}, tree: {tree_id}, narrations: {narrations}, '
                     f'books: {in_books}, chains: {counts[(slug, id_in_book)]}, narrowest: {values[(slug, id_in_book)][4]}, '
                     f'outline: [{text}]),')
    lines += ['    ]', '}', '']
    SAMPLES.write_text('\n'.join(lines), encoding='utf-8')


def main():
    started = time.time()
    chain_rows, compilers = read_chains()
    similar_rows = read_similar()
    names = read_names()
    shelf_links(chain_rows)
    print(f'{len(chain_rows)} chains, {len(similar_rows)} rows with similar narrations, {len(names)} narrators '
          f'read in {time.time() - started:.0f} s')
    index, trees, roots = build_all(chain_rows, similar_rows)
    leaves = Counter()
    for (slug, _), (tree_id, _, _) in index.items():
        leaves[min(roots[tree_id - 1].leaves, 100) // 10 * 10] += 1
    raw = sum(len(t) for t in trees)
    biggest = max(roots, key=lambda r: r.leaves)
    joined = Counter()
    def walk(node):
        if node.kind == KIND_NARRATOR and node.ids:
            joined[min(len(node.ids), 4)] += 1
        for child in node.children if isinstance(node.children, list) else node.children.values():
            if child.kind != KIND_LEAF:
                walk(child)
    for root in roots:
        walk(root)
    print('narrator nodes by names joined: ' + ' '.join(f'{k}={v}' for k, v in sorted(joined.items())))
    print(f'{len(index)} rows with a tree, {len(trees)} distinct trees ({raw} bytes), the largest with '
          f'{biggest.leaves} roads; rows by roads: ' + ' '.join(f'{k}+={v}' for k, v in sorted(leaves.items())))
    per_book = Counter(slug for slug, _ in index)
    print('   ' + ' '.join(f'{slug}={per_book[slug]}' for slug in SLUGS))
    counts, shelf_list, books, pointing, family, pointing_rows = rank(index, chain_rows, similar_rows)
    narrow = narrowest_all(index, roots, chain_rows, counts, family, pointing_rows)
    names_by_count = Counter(min(n[0], MUTAWAATIR_FROM) for n in narrow.values())
    print(f'narrowest point over {len(narrow)} rows ({time.time() - started:.0f} s): '
          + ' '.join(f'{k}{"+" if k == MUTAWAATIR_FROM else ""}={v}' for k, v in sorted(names_by_count.items())))
    over = Counter(min(n[3], 5) for n in narrow.values() if n[0])
    ends = sum(1 for n in narrow.values() if n[0] and n[1])
    print('   counted over narrations: ' + ' '.join(f'{k}{"+" if k == 5 else ""}={v}' for k, v in sorted(over.items()))
          + f'; ends given for {ends}, a narrowest point named for {sum(1 for n in narrow.values() if n[4])}')
    pointing = len(pointing_rows)
    if '--narrowest' in sys.argv:
        shelves = {}
        targets = sys.argv[sys.argv.index('--narrowest') + 1:]
        if not targets:
            top = sorted((key for key in shelf_list), key=lambda k: -narrow[k][0])[:40]
            targets = [f'{s}:{i}' for s, i in top]
        for target in targets:
            slug, number = target.split(':')
            key = (slug, int(number))
            item = shelves.setdefault(slug, Hadith(slug)).find_id(key[1])
            print(f'   narrowest {narrow.get(key, ("-",))[0]!s:>3} (top {narrow.get(key, (0, "-"))[1]}, bottom {narrow.get(key, (0, 0, "-"))[2]}, over {narrow.get(key, (0, 0, 0, "-"))[3]}, cut {narrow.get(key, (0, 0, 0, 0, []))[4]}), {counts.get(key, "-")!s:>3} chains  {target}  '
                  + ((item.text or item.arabic[-80:])[:90].replace(chr(10), ' ') if item else ''))
        return
    spread = Counter(min(counts[key], 40) // 5 * 5 for key in shelf_list)
    print(f'most chains: {len(shelf_list)} hadiths with {MIN_RANKED} chains or more on the shelf\'s list ('
          + ' '.join(f'{k}+={v}' for k, v in sorted(spread.items())) + f'), {pointing} rows only point at another; by book: '
          + ' '.join(f'{slug}={len(books[slug])}' for slug in SLUGS))
    if '--ranking' in sys.argv:
        shelves = {}
        for slug, id_in_book in shelf_list[:int(sys.argv[sys.argv.index('--ranking') + 1])]:
            item = shelves.setdefault(slug, Hadith(slug)).find_id(id_in_book)
            tree_id, narrations, in_books = index[(slug, id_in_book)]
            print(f'   {counts[(slug, id_in_book)]:3} chains, {narrations:3} narrations, {in_books:2} books  {slug}:{id_in_book}  '
                  + (item.text or item.arabic[-80:])[:90].replace('\n', ' '))
        return
    if '--inspect' in sys.argv:
        for target in sys.argv[sys.argv.index('--inspect') + 1:]:
            slug, number = target.split(':')
            found = index.get((slug, int(number)))
            if not found:
                print(f'{target}: no tree')
                continue
            tree_id, narrations, in_books = found
            print(f'== {target}: tree {tree_id}, {narrations} narrations in {in_books} books, {roots[tree_id - 1].leaves} roads, '
                  f'{counts[(slug, int(number))]} chains')
            for line in outline(roots[tree_id - 1], names):
                depth, _, rest = line.partition(':')
                print('   ' + '  ' * int(depth) + rest)
        return
    if '--stats' in sys.argv:
        return
    values = row_values(index, counts, narrow, chain_rows)
    raw = write_pack(index, trees, counts, shelf_list, books, values)
    print(f'{OUT.relative_to(ROOT)}: {len(index)} rows, {len(trees)} trees, {raw} -> {OUT.stat().st_size} bytes, '
          f'read back and verified')
    write_samples(index, roots, names, counts, shelf_list, books, values)
    print(f'{SAMPLES.relative_to(ROOT)} written ({time.time() - started:.0f} s)')


if __name__ == '__main__':
    main()
