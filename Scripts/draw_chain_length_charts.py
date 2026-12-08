#!/usr/bin/env python3
"""Draw the charts in "Docs/Hadith/Chain Lengths and Known Misreadings.md" from the shipped
HadithIsnadTrees.qpk, read the way the app reads it (a row's own-length value: length x 4, + 2 when
the road is whole to a Companion, + 1 when it names the Prophet). Needs matplotlib.

    python3 Scripts/draw_chain_length_charts.py

Rerun after build_isnad_trees.py. Chart 4 compares two fixed measurements taken 2026-12-06 on one chains pack, before and after the
three fixes; it does not follow later rebuilds.
"""
import json, struct, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'Scripts'))
import build_hadith_chains as chains
import build_similar_hadiths as similar
from build_isnad_trees import SLUGS
PACK = ROOT / 'Resources/Data/Hadith/HadithIsnadTrees.qpk'
eager, blocks, fields = chains.read_container(PACK)
pos = 4; listed = {}
for slug in SLUGS:
    n = struct.unpack_from('<I', eager, pos)[0]; pos += 4 + n
    listed[slug] = struct.unpack_from('<I', eager, pos)[0]; pos += 4
by_book = {}; chains_hist = {}; narrow = {}
for b, slug in enumerate(SLUGS):
    if slug == 'hisn_almuslim': continue
    for id_in_book, payload in chains.rows_of(blocks[b], listed[slug]):
        at, read = 0, []
        while at < len(payload):
            v, at = similar.read_varint(payload, at); read.append(v)
        own = read[8]; length, whole, raised = own >> 2, bool(own & 2), bool(own & 1)
        if raised and whole and length > 0:
            by_book.setdefault(slug, {}).setdefault(length, 0)
            by_book[slug][length] += 1
        nw = read[4]
        if nw:
            k = 'ghareeb' if nw == 1 else 'azeez' if nw == 2 else 'mashhoor' if nw < 10 else 'mutawaatir'
            narrow[k] = narrow.get(k, 0) + 1
D = {'by_book': {s: {str(k): v for k, v in d.items()} for s, d in by_book.items()}}

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

OUT = str(ROOT / 'Docs/Hadith/charts') + '/'
INK, INK2, GRID, AXIS = '#191919', '#666666', '#e7e7e7', '#c2c2c2'
BLUE, MUTED = '#257de0', '#b6d5f8'
RAMP = ['#84b9f3', '#519ced', '#257de0', '#1b64be', '#0f4a96']
plt.rcParams.update({'font.family': 'Helvetica Neue', 'font.size': 11, 'text.color': INK,
                     'axes.labelcolor': INK2, 'xtick.color': INK2, 'ytick.color': INK2,
                     'axes.edgecolor': AXIS, 'figure.dpi': 100, 'savefig.dpi': 200})

def frame(ax, grid='y'):
    for side in ('top', 'right', 'left'):
        ax.spines[side].set_visible(False)
    ax.spines['bottom'].set_color(AXIS)
    ax.tick_params(length=0)
    if grid:
        ax.grid(axis=grid, color=GRID, linewidth=0.8)
        ax.set_axisbelow(True)

TITLES = {'malik': 'Muwatta Malik', 'ahmed': 'Musnad Ahmad', 'thulathiyyat': 'Thulathiyyat Ahmad',
          'darimi': 'Sunan ad-Darimi', 'bukhari': 'Sahih al-Bukhari', 'aladab_almufrad': 'al-Adab al-Mufrad',
          'muslim': 'Sahih Muslim', 'ibnmajah': 'Sunan Ibn Majah', 'abudawud': 'Sunan Abi Dawud',
          'tirmidhi': "Jami' at-Tirmidhi", 'shamail_muhammadiyah': "ash-Shama'il", 'nasai': "Sunan an-Nasa'i"}
# The compiler's year of death (AH), the order the by-book charts read in.
DIED = {'malik': 179, 'ahmed': 241, 'thulathiyyat': 241, 'darimi': 255, 'bukhari': 256, 'aladab_almufrad': 256,
        'muslim': 261, 'ibnmajah': 273, 'abudawud': 275, 'tirmidhi': 279, 'shamail_muhammadiyah': 279, 'nasai': 303}

total = {}
for book in D['by_book'].values():
    for length, count in book.items():
        total[int(length)] = total.get(int(length), 0) + count
lengths = sorted(total)

# 1. The whole shelf, by length.
fig, ax = plt.subplots(figsize=(8, 3.6))
bars = ax.bar([str(l) for l in lengths], [total[l] for l in lengths], color=BLUE, width=0.62)
for bar, l in zip(bars, lengths):
    ax.annotate(f'{total[l]:,}', (bar.get_x() + bar.get_width() / 2, bar.get_height()), xytext=(0, 4),
                textcoords='offset points', ha='center', fontsize=10, color=INK)
frame(ax)
ax.set_ylim(0, max(total.values()) * 1.13)
ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f'{int(v):,}'))
ax.set_xlabel('Narrators between the compiler and the Prophet ﷺ'.replace(' ﷺ', ''))
ax.set_title(f'Whole chains on the shelf, by length ({sum(total.values()):,} hadiths)', loc='left', fontsize=13, pad=12)
fig.tight_layout(); fig.savefig(OUT + '1-chain-lengths.png'); plt.close(fig)

# 2. Each book's chains split by length, oldest compiler first.
order = sorted(D['by_book'], key=lambda s: (DIED[s], -sum(D['by_book'][s].values())))
classes = [('3', lambda l: l == 3), ('4', lambda l: l == 4), ('5', lambda l: l == 5), ('6', lambda l: l == 6),
           ('7 or more', lambda l: l >= 7)]
fig, ax = plt.subplots(figsize=(8.4, 5.4))
for row, slug in enumerate(order):
    book = {int(k): v for k, v in D['by_book'][slug].items()}
    n = sum(book.values()); left = 0
    for (name, test), color in zip(classes, RAMP):
        share = sum(c for l, c in book.items() if test(l)) / n * 100
        if share:
            ax.barh(row, share - 0.4, left=left + 0.2, color=color, height=0.66)
        left += share
    ax.text(101.5, row, f'{n:,}', va='center', fontsize=9, color=INK2)
ax.set_yticks(range(len(order)))
ax.set_yticklabels([f'{TITLES[s]}  ({DIED[s]})' for s in order])
ax.invert_yaxis(); ax.set_xlim(0, 108)
ax.set_xticks([0, 25, 50, 75, 100]); ax.set_xticklabels(['0%', '25%', '50%', '75%', '100%'])
frame(ax, grid='x')
handles = [plt.Rectangle((0, 0), 1, 1, color=c) for c in RAMP]
ax.legend(handles, [f'{name} narrators' for name, _ in classes], ncol=5, frameon=False, fontsize=9,
          loc='upper left', bbox_to_anchor=(0, 1.08), handlelength=1, columnspacing=1.2)
ax.set_title("Each book's whole chains by length, compiler's death year (AH) beside the title", loc='left', fontsize=13, pad=30)
fig.tight_layout(); fig.savefig(OUT + '2-lengths-by-book.png'); plt.close(fig)

# 3. Average length, oldest compiler first: a dot per book on one row each.
fig, ax = plt.subplots(figsize=(8, 4.6))
for row, slug in enumerate(order):
    book = {int(k): v for k, v in D['by_book'][slug].items()}
    n = sum(book.values()); mean = sum(l * c for l, c in book.items()) / n
    ax.plot([2.8, mean], [row, row], color=GRID, linewidth=1.4, zorder=1)
    ax.scatter(mean, row, s=70, color=BLUE, edgecolor='white', linewidth=2, zorder=3)
    ax.annotate(f'{mean:.2f}', (mean, row), xytext=(9, 0), textcoords='offset points', va='center', fontsize=9, color=INK)
ax.set_yticks(range(len(order)))
ax.set_yticklabels([f'{TITLES[s]}  ({DIED[s]})' for s in order])
ax.invert_yaxis(); ax.set_xlim(2.8, 6.3)
frame(ax, grid='x')
ax.set_xlabel('Average narrators in a whole chain')
ax.set_title("Later compilers, longer chains (compiler's death year, AH)", loc='left', fontsize=13, pad=12)
fig.tight_layout(); fig.savefig(OUT + '3-length-by-era.png'); plt.close(fig)

# 4. The long end before and after the 2026-12-06 fixes.
before = {3: 1052, 4: 11113, 5: 23065, 6: 13015, 7: 3005, 8: 392, 9: 51, 10: 18, 11: 2}
# Both sides measured on the same chains pack (2026-12-06, before the 17:00 chains rebuild), so the bars
# show the three fixes alone and nothing else that changed.
after = {3: 1053, 4: 11113, 5: 23070, 6: 13019, 7: 3007, 8: 391, 9: 49, 10: 9, 11: 0}
fig, ax = plt.subplots(figsize=(8, 3.4))
tail = [7, 8, 9, 10, 11]
x = range(len(tail)); w = 0.36
b1 = ax.bar([i - w / 2 for i in x], [before[l] for l in tail], width=w - 0.04, color=MUTED, label='Before the fixes')
b2 = ax.bar([i + w / 2 for i in x], [after[l] for l in tail], width=w - 0.04, color=BLUE, label='After')
for bars in (b1, b2):
    for bar in bars:
        ax.annotate(f'{int(bar.get_height()):,}', (bar.get_x() + bar.get_width() / 2, bar.get_height()), xytext=(0, 3),
                    textcoords='offset points', ha='center', fontsize=9, color=INK)
ax.annotate('0', (4 + w / 2, 1), xytext=(0, 3), textcoords='offset points', ha='center', fontsize=9, color=INK)
ax.set_yscale('log'); ax.set_ylim(0.8, 8000)
ax.set_xticks(list(x)); ax.set_xticklabels([str(l) for l in tail])
ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f'{int(v):,}' if v >= 1 else ''))
frame(ax)
ax.set_xlabel('Narrators in the chain (log scale: the counts run from thousands to one)')
ax.legend(frameon=False, loc='upper right')
ax.set_title('The long end, before and after the three fixes', loc='left', fontsize=13, pad=12)
fig.tight_layout(); fig.savefig(OUT + '4-long-end-fixes.png'); plt.close(fig)

# 5 and 6. The two misreadings that remain, as the app reads them and as the text says.
def chain_diagram(path, title, left_title, left, right_title, right_columns, joins_at, note):
    fig, ax = plt.subplots(figsize=(9, 7.6 if len(left) < 8 else 9.6))
    ax.set_xlim(0, 100); ax.set_ylim(0, 100); ax.axis('off')
    ax.set_title(title, loc='left', fontsize=13, pad=8)
    def box(x, y, text, strong=False, wrong=False):
        face = '#fdecec' if wrong else ('#e6f0fc' if strong else '#f4f4f4')
        edge = '#ec4647' if wrong else (BLUE if strong else AXIS)
        ax.add_patch(FancyBboxPatch((x - 13, y - 2.6), 26, 5.2, boxstyle='round,pad=0.3,rounding_size=1.4',
                                    facecolor=face, edgecolor=edge, linewidth=1.2))
        ax.text(x, y, text, ha='center', va='center', fontsize=9.5)
    def arrow(x1, y1, x2, y2):
        ax.annotate('', (x2, y2 + 3.2), (x1, y1 - 3.2), arrowprops=dict(arrowstyle='-|>', color=INK2, lw=1))
    ax.text(18, 95, left_title, ha='center', fontsize=10.5, color=INK, weight='bold')
    step = 88 / (len(left) + 1)
    ys = [91 - step * (i + 0.6) for i in range(len(left))]
    for i, (text, wrong) in enumerate(left):
        box(18, ys[i], text, strong=i == 0 or i == len(left) - 1, wrong=wrong)
        if i: arrow(18, ys[i - 1], 18, ys[i])
    ax.text(70, 95, right_title, ha='center', fontsize=10.5, color=INK, weight='bold')
    shared, columns = right_columns
    ys = [91 - step * (i + 0.6) for i in range(len(shared))]
    for i, text in enumerate(shared):
        box(70, ys[i], text, strong=i == 0)
        if i: arrow(70, ys[i - 1], 70, ys[i])
    top_y = ys[-1]
    for cx, column in zip((55, 85) if len(columns) == 2 else (70,), columns):
        prev_x, prev_y = 70, top_y
        for j, text in enumerate(column):
            y = top_y - step * (j + 1)
            box(cx, y, text, strong=j == len(column) - 1)
            ax.annotate('', (cx, y + 3.2), (prev_x, prev_y - 3.2), arrowprops=dict(arrowstyle='-|>', color=INK2, lw=1))
            prev_x, prev_y = cx, y
    ax.text(0, 1, note, fontsize=9, color=INK2, wrap=True, va='bottom')
    fig.savefig(path, bbox_inches='tight'); plt.close(fig)

chain_diagram(OUT + '5-nasai-4630.png', "an-Nasa'i 4630: two chains read as one",
              'How the app reads it: 10', [
                  ('The Prophet ﷺ'.replace(' ﷺ', ''), False), ('Samurah', False), ('al-Hasan al-Basri', False), ('Qatadah', False),
                  ("Sa'id ibn Abi 'Arubah", False), ('al-Hasan ibn Salih', False), ("'Ubaydullah ibn Musa", False),
                  ('Ahmad ibn Fadalah', True), ("Shu'bah", True), ("Yahya ibn Sa'id", False), ("'Amr ibn 'Ali", False),
                  ("an-Nasa'i", False)],
              'What the text says: two chains meeting at Qatadah',
              (['The Prophet', 'Samurah', 'al-Hasan al-Basri', 'Qatadah'],
               [["Shu'bah", "Yahya ibn Sa'id (+2)", "'Amr ibn 'Ali", "an-Nasa'i: 6"],
                ["Sa'id ibn Abi 'Arubah", 'al-Hasan ibn Salih', "'Ubaydullah ibn Musa", 'Ahmad ibn Fadalah', "an-Nasa'i: 7"]]),
              3, "Red: where the reading goes wrong. \"wa akhbarani Ahmad ibn Fadalah\" (and Ahmad ibn Fadalah told me) is an-Nasa'i starting his second chain, "
                 "but the parser hung it under Shu'bah. No name repeats, so the repeat rule cannot see it.")

chain_diagram(OUT + '6-ahmad-13242.png', 'Musnad Ahmad 13242: a side remark read as a chain',
              'How the app reads it: 3', [
                  ('The Prophet', False), ("Abu Sa'id al-Khudri", False), ('Anas ibn Malik', True), ('Abu al-Mughirah', True),
                  ('Ahmad', False)],
              'What the text says',
              (['The Prophet', "Anas and Abu Sa'id"], [['Qatadah', "al-Awza'i", 'Abu al-Mughirah', 'Ahmad: 4']]),
              1, "\"wa qad haddathanahu Abu al-Mughirah 'an Anas 'an Abi Sa'id\" is Ahmad's note on how his teacher once worded the top of the chain; "
                 "the two names in between (al-Awza'i, Qatadah) are understood, not dropped. Abu al-Mughirah (d. 212) never met Anas (d. about 93).")
print('done')
