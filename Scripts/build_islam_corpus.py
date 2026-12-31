#!/usr/bin/env python3
"""Build the Islam-tab article corpus the Ask AI chat retrieves from.

The Pillars, Beliefs and How-to articles are written as SwiftUI views with their
prose inline - there is no data layer to search. This walks those view files and
lifts the prose back out: one record per article view, its sections in the order
the screen shows them, so the chat can hand the model the app's OWN wording
instead of whatever the model half-remembers.

    ./Scripts/build_islam_corpus.py            # write the pack
    ./Scripts/build_islam_corpus.py --print    # dump what it found, write nothing

Quran quotes in the articles are REFERENCES (`ScriptureQuote(quran: "2:255")`,
`.ayah("2:255")`, since 2026-09-16), not copies of the ayah: the screen renders
them from the app's own Quran text, and this builder resolves them the same way
(Quran-Tajweed-Engine/sources/Quran.json, Saheeh International) so the corpus
carries the words the reader sees. Hadith quotes are references too
(`ScriptureQuote(hadith: "muslim:16d", cite: ..., arabic: 35...53, english: 8...38)`,
`.hadith(...)`): the row of the bundled .hpk and token ranges into it, resolved
here through Scripts/hadith_spans.py; a side the shelf does not have in the
article's words is carried literally (`text:`, `arabicText:`). A reference the
app cannot render fails the build. Only the words of scholars, and hadith from
books the app does not bundle, are still literal `ScriptureQuote(text:)`.

Output: Resources/Data/Islam/IslamArticles.json.deflate (raw deflate, the same
wrapping the loose Quran payloads used before the xz swap - IslamArticles.swift
inflates it with one `compression_decode_buffer` call, so no app needs the
solidpack reader to read it).
"""
import json
import re
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hadith_spans import row as shelf_row, token_count, words as shelf_words  # noqa: E402
import article_zones  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SOURCES = [
    ROOT / "iPhone/Islam/Beliefs/PillarsView.swift",
    ROOT / "iPhone/Islam/Beliefs/PillarViews.swift",
    ROOT / "iPhone/Islam/Proofs/ProphetViews.swift",
    ROOT / "iPhone/Islam/Beliefs/BeliefsViews.swift",
    ROOT / "iPhone/Islam/Fiqh/HowToGuides.swift",
    ROOT / "iPhone/Islam/Beliefs/AqeedahViews.swift",
    ROOT / "iPhone/Islam/Beliefs/SalafiyyahViews.swift",
    ROOT / "iPhone/Islam/Beliefs/ScholarsViews.swift",
    ROOT / "iPhone/Islam/Beliefs/AnswersViews.swift",
    ROOT / "iPhone/Islam/Qiraat/RiwayatDifferencesView.swift",
    ROOT / "iPhone/Islam/Content/HadithSciencesViews.swift",
    ROOT / "iPhone/Islam/Proofs/ProvingIslamChapters.swift",
    # The six reading libraries (2026-11-24): Stories of the Prophets; Sahabah, Ahlul Bayt & Salaf; Refuting
    # Religions; Preservation of the Quran; Science of Hadith; the Domino Process.
    ROOT / "iPhone/Islam/Library/StoriesOfTheProphets.swift",
    ROOT / "iPhone/Islam/Library/SahabahAndSalaf.swift",
    ROOT / "iPhone/Islam/Library/RefutingReligions.swift",
    ROOT / "iPhone/Islam/Library/PreservationOfTheQuran.swift",
    ROOT / "iPhone/Islam/Library/ScienceOfHadith.swift",
    ROOT / "iPhone/Islam/Library/DominoProcess.swift",
]
# Tajweed Foundations (2026-11-23, Abu: "support sharing articles for tajweed foundations ... and also
# support ai summary"): the reference's pages are read too, so the Ask AI chat can answer from them and
# each page can be summarized. They are INTERFACE text, translated, so every literal is wrapped in
# `String(localized: "...")`; `tajweed_body` peels that wrapper before the regexes read the page, and
# reads the tajweed kit's own cards (TAJWEED_* below). Kept apart from SOURCES because the verifier's
# catalog checks (search tag, sources section, literal quotes) are about the catalog articles.
TAJWEED_SOURCES = [
    ROOT / "iPhone/Islam/Tajweed/TajweedFoundations.swift",
    ROOT / "iPhone/Islam/Tajweed/TajweedTopics.swift",
]
# Pages of the app's own reached from an article, not catalog articles (2026-11-28, Abu: "Double check this for
# everything"): the Qiraat guide's Riwayah Statistics. Read like the tajweed pages (interface text, peeled of
# `String(localized:)`), with the page's own rows (`page_hits`), and routed by the view's name in
# `IslamArticles.destination(for:)`, so a passage the Ask AI chat cites opens the page itself. The guide's imam
# and narrator pages are one view each over QiraatProfiles.swift's data, so they are built from that data
# (`qiraat_profile_articles`), one article per profile.
PAGE_SOURCES = [
    ROOT / "iPhone/Islam/Qiraat/QiraatTextAnalysis.swift",
]
OUT = ROOT / "Resources/Data/Islam/IslamArticles.json.deflate"
# The articles written twice (2026-11-25, iPhone/Islam/Content/ArticleLength.swift): how long each version takes
# to read, for the switch at the top of the page. Generated with the pack, from the same marks.
LENGTHS_OUT = ROOT / "iPhone/Islam/Content/ArticleLengths.swift"
# Words a minute, read with the quotes; a version is never under a minute.
READING_SPEED = 220
# A view-based page's diagrams and key terms as blocks (2026-11-29, iPhone/Islam/Content/ArticleDiagrams.swift):
# what its Diagrams version draws. Generated with the pack; iPhone target only.
VISUALS_OUT = ROOT / "iPhone/Islam/Content/ArticleVisuals.swift"

# A Swift string literal: "..." with backslash escapes, or a """...""" block.
STR = r'"""(?:.*?)"""|"(?:[^"\\\n]|\\.)*"'

STRUCT_RE = re.compile(r"^struct (\w+): View \{", re.M)
# `Text("...")`, `Text(verbatim: "...")` and `Text(articleMarkdown: "...")` are the same prose: the
# article files spell plain literals verbatim and markdown ones through the parse cache (Performance
# Guide, Phase 6 step 2), so the corpus reads all three.
# The data-backed articles (step 3) spell the same prose as `ArticleSection("HEADING", [` with
# `.text("...")`, `.markdown("...")` and `.quote(text: "...")` blocks; read those too.
TEXT_ARG = r"(?:verbatim:\s*|articleMarkdown:\s*)?"
SECTION_RE = re.compile(r"(?:Section\(header:\s*(?:ArticleHeader\(|Text\(" + TEXT_ARG + r")|ArticleSection\()(" + STR + r")[),]", re.S)
# The design kit (iPhone/Islam/Content/ArticleDesign.swift, 2026-09-29) draws a lead, a step, a bullet and a
# closing paragraph as cards; each takes the paragraph as the `Text` it replaced did, so the corpus
# reads them as prose: `ArticleLead("...")`, `ArticleStep("1. ...")`, `ArticleBullet(verbatim: "...")`,
# `ArticleClosing(articleMarkdown: "...")`, and the data blocks `.lead(`, `.step(`, `.bullet(`. A plain
# paragraph is `ArticleParagraph(verbatim: "...")` / `ArticleParagraph(articleMarkdown: "...")` since
# 2026-10-19 (the drag-selectable form of the `Text` rows the pages were written with).
# `ArticleArabic(verbatim: "...")` (2026-10-26) is the Arabic of the adhan, the iqamah, the takbir and the
# shahadah, set in the Islam tab's face; it carries the same words the `Text` rows it replaced did.
TEXT_RE = re.compile(r"(?:(?<![\w.])(?:Text|ArticleParagraph|ArticleLead|ArticleStep|ArticleBullet|ArticleClosing|ArticleArabic)\(" + TEXT_ARG
                     + r"|(?<!\w)\.(?:text|markdown|lead|step|bullet)\()(" + STR + r")\)", re.S)
# The kit's other cards, read into sentences: a callout ("Title. Body"), a term card ("Term (Arabic):
# meaning"), stat tiles ("value label"), a chain ("name, detail"), a checklist ("Title: item item"),
# the two sides of a comparison ("label: caption"), and the scale of hadith grades.
CALLOUT_RE = re.compile(r"(?:(?<![\w.])ArticleCallout\(|(?<!\w)\.callout\()\s*(" + STR + r")\s*,\s*title:\s*(" + STR + r")", re.S)
TERM_RE = re.compile(r"(?:(?<![\w.])ArticleTermCard\(|(?<!\w)\.term\()\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR
                     + r")\s*,\s*meaning:\s*(" + STR + r")\s*\)", re.S)
STAT_RE = re.compile(r"ArticleStat\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*\)", re.S)
CHAIN_LINK_RE = re.compile(r"ArticleChainLink\(\s*(" + STR + r")(?:\s*,\s*(" + STR + r"))?\s*\)", re.S)
CHAIN_CAPTION_RE = re.compile(r"(?:(?<![\w.])ArticleChainDiagram\(|(?<!\w)\.chain\()\s*\[.*?\]\s*,\s*caption:\s*(" + STR + r")", re.S)
# A chain of transmission drawn as the isnad diagram (iPhone/Islam/Content/IsnadDiagram.swift, 2026-10-27):
# `.isnad("caption", .bukhariFirst)` in a data-backed article, `ArticleIsnadCard("caption", isnad: ...)` in
# a view-based one. The caption names the chain's people in order, so it is the chain's text here. Since
# 2026-11-28 the diagram's own words follow it (`isnad_text`): its title, and each person with the line under
# the name ("of Madinah, d. 120 AH"), which the caption leaves out; the names' Arabic goes to the search-only
# Arabic. A chain built at run time (`hafsReading`, from the Qiraat guide) keeps to its caption.
ISNAD_RE = re.compile(r"(?:(?<![\w.])ArticleIsnadCard\(|(?<!\w)\.isnad\()\s*(" + STR + r")\s*,\s*(?:isnad:\s*)?\.(\w+)", re.S)
ISNAD_DIAGRAMS = ROOT / "iPhone/Islam/Content/IsnadDiagram.swift"
CHECKLIST_RE = re.compile(r"(?:(?<![\w.])ArticleChecklist\(|(?<!\w)\.checklist\()\s*\[(.*?)\]\s*,\s*title:\s*(" + STR + r")", re.S)
# The scholars pages (iPhone/Islam/Beliefs/ScholarsViews.swift): a scholar's entry ("Name (Arabic), dates:
# description"), each book on a shelf ("Title (Arabic), “English”, by X: note"), and a shelf's own title
# where it names whose books they are (2026-11-28, Abu: "mention all their books in Arabic transliteration
# and English"). Until then the entries were not read at all, so a search for a scholar found nothing.
SCHOLAR_RE = re.compile(r"(?<![\w.])ScholarEntry\(name:\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*meta:\s*("
                        + STR + r")\s*,\s*description:\s*(" + STR + r")", re.S)
BOOK_RE = re.compile(r"(?<![\w.])ScholarBook\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*\.\w+"
                     r"(?:\s*,\s*by:\s*(" + STR + r"))?(?:\s*,\s*note:\s*(" + STR + r"))?\s*\)", re.S)
SHELF_TITLE_RE = re.compile(r"ScholarBookshelf\(\[(?:[^\]\"]|" + STR + r")*\]\s*,\s*title:\s*(" + STR + r")\s*\)", re.S)
# One word in the canonical readings (`.readings("1:4", 0, rasm: "ملك")`, QiraatReadingsCard): read from the
# same Qiraat table the card draws, each reading's meaning and its readers; the Arabic words go to the
# search-only Arabic. A card given the shared skeleton (`rasm:`) closes on the line it draws under it.
# A view-based page writes the card itself: `QiraatReadingsCard(reference: "1:4", index: 0, rasm: "ملك")`.
READINGS_RE = re.compile(r'(?:(?<!\w)\.readings\(|(?<![\w.])QiraatReadingsCard\(\s*reference:)\s*"(\d+):(\d+)"\s*,\s*(?:index:\s*)?(\d+)'
                         r'(?:\s*,\s*rasm:\s*"([^"]*)")?')
# Rows a page draws with a view of its own instead of the kit's cards (2026-11-28, Abu: "Double check this for
# everything"). None was read until then, so the corpus had no list of the 25 prophets, no four imams on the
# madhaahib page, no MuqaTTa'aat table, no thirty juz by name and no imams or riwaayaat on the ten Qiraat page.
# An imam's entry (`imamEntry(number:name:arabic:meta:description:)`) reads as it is drawn ("1. Name, Arabic"
# over its school, city and dates, then the description); a prophet's row (`ProphetLinkRow(name:arabic:sentTo:)`)
# is his name, his Arabic and the line under it.
IMAM_RE = re.compile(r"(?<![\w.])imamEntry\(\s*number:\s*(\d+)\s*,\s*name:\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR
                     + r")\s*,\s*meta:\s*(" + STR + r")\s*,\s*description:\s*(" + STR + r")\s*\)", re.S)
PROPHET_ROW_RE = re.compile(r"(?<![\w.])ProphetLinkRow\(\s*name:\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*sentTo:\s*("
                            + STR + r")\s*\)", re.S)
# The MuqaTTa'aat table is data in its view, drawn where the page says `ForEach(rows)`: the rows read there, in
# the array's order (the screen's), and their Arabic goes to the search-only Arabic.
MUQATTAAT_ROW_RE = re.compile(r"(?<![\w.])MuqattaatRow\(\s*number:\s*(\d+)\s*,\s*surah:\s*(" + STR + r")\s*,\s*order:\s*(\d+)\s*,"
                              r"\s*letters:\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*completeAyah:\s*(" + STR + r")\s*\)", re.S)
ROWS_LOOP_RE = re.compile(r"ForEach\(rows\)")
# The Juz page's list is the Quran model's own table (`ForEach(QuranData.juzList)`), read from that table.
JUZ_LOOP_RE = re.compile(r"ForEach\(QuranData\.juzList\)")
JUZ_RE = re.compile(r"Juz\(id:\s*(\d+),\s*nameArabic:\s*(" + STR + r"),\s*nameTransliteration:\s*(" + STR + r")", re.S)
QURAN_DATA = ROOT / "iPhone/Quran/Models/QuranData.swift"
# The ten Qiraat page lists the imams, then their riwaayaat, from QiraatProfiles.swift
# (`ForEach(QiraatProfiles.masters(in: QiraatProfiles.sevenIDs))`, a narrators loop inside it for the
# riwaayaat): each row is read as `QiraatProfileRow` draws it, the name, the Arabic, the city and death year,
# and the first sentence of where it is recited today.
QIRAAT_ROWS_RE = re.compile(r"ForEach\(QiraatProfiles\.masters\(in: QiraatProfiles\.(seven|three)IDs\)\)\s*\{\s*master in\s*"
                            r"(ForEach\(QiraatProfiles\.narrators)?")
QIRAAT_PROFILES = ROOT / "iPhone/Islam/Qiraat/QiraatProfiles.swift"
QIRAAT_ISNAD = ROOT / "iPhone/Quran/Qiraat/QiraatIsnad.swift"
# The Riwayah Statistics page's own rows: a term and its line (`bullet("Identical", "...")`), a book and what it
# is (`reference("an-Nashr ...", "...")`), and its three tables, data in `QiraatTextAnalysis` read where the page
# loops over them.
PAGE_PAIR_RE = re.compile(r"(?<![\w.])(?:bullet|reference)\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*\)", re.S)
PAGE_TABLE_RE = re.compile(r"ForEach\((?:Array\()?QiraatTextAnalysis\.(countingTraditions|rows|pairs)\b")
RIWAYAH_NAMES = ROOT / "iPhone/Settings/Model/SettingsQuran.swift"
SIDE_RE = re.compile(r"ArticleVersus\.Side\(\s*(" + STR + r")(?:\s*,\s*arabic:\s*(" + STR + r"))?\s*,\s*caption:\s*(" + STR + r")\s*\)", re.S)
# The tajweed pages (TAJWEED_SOURCES) only. Their interface text is `String(localized: "...")`, peeled to
# the bare literal first (`tajweed_body`), so the regexes above read their headings, paragraphs, steps,
# checklists, callouts and term cards as they read any article. These read the tajweed kit's own cards
# (iPhone/Islam/Tajweed/TajweedFoundations.swift) and the two kit calls the articles spell differently:
# a lead with an eyebrow ("IN SHORT"), a callout of several paragraphs, and a comparison's sides written
# `.init(...)`. A word card is its title, its note and each word's READING and note; the Arabic word
# itself, and a line of the Quran set on its own card, stay out of the text (the caption under that line is
# read). Apple's on-device model refuses a prompt heavy with Arabic, and the reading says how the word sounds.
# Since 2026-11-28 that Arabic goes to the search-only Arabic instead, as a quote card's does, so a word typed
# in Arabic finds the page that teaches it. A letter strip's title is read with or without its note.
LOCALIZED_RE = re.compile(r"String\(localized:\s*(" + STR + r")\s*\)", re.S)
TAJWEED_LEAD_RE = re.compile(r"(?<![\w.])ArticleLead\(\s*(" + STR + r")\s*,\s*eyebrow:", re.S)
TAJWEED_CALLOUT_RE = re.compile(r"(?<![\w.])ArticleCallout\(\s*paragraphs:\s*\[(.*?)\]\s*,\s*title:\s*(" + STR + r")", re.S)
TAJWEED_SIDE_RE = re.compile(r"(?<!\w)\.init\(\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*caption:\s*(" + STR + r")\s*\)", re.S)
TAJWEED_KEY_RE = re.compile(r"(?<![\w.])TajweedKeyLine\(\s*(" + STR + r")", re.S)
TAJWEED_CARD_RE = re.compile(r"(?<![\w.])TajweedWordCard\(\s*(?:(" + STR + r")\s*,\s*)?(?:note:\s*(" + STR + r")\s*,\s*)?words:\s*\[", re.S)
TAJWEED_WORD_RE = re.compile(r"(?<![\w.])TajweedWord\(\s*(" + STR + r")\s*,\s*(" + STR + r")(?:\s*,\s*note:\s*(" + STR + r"))?\s*\)", re.S)
TAJWEED_LINE_RE = re.compile(r"(?<![\w.])TajweedArabicLine\(\s*(" + STR + r")(?:\s*,\s*title:\s*(" + STR + r"))?(?:\s*,\s*caption:\s*(" + STR + r"))?", re.S)
TAJWEED_FIX_RE = re.compile(r"(?<![\w.])TajweedFix\(\s*wrong:\s*(" + STR + r")\s*,\s*right:\s*(" + STR + r")\s*\)", re.S)
TAJWEED_STRIP_RE = re.compile(r"(?<![\w.])TajweedLetterStrip\(\s*(" + STR + r")(?:\s*,\s*note:\s*(" + STR + r"))?", re.S)
# A card title that only labels its example ("Example") says nothing on its own.
TAJWEED_PLAIN_TITLES = {"Example", "Examples"}
# A letter strip titled only "Letters" names nothing without its tiles, which are drawn from LetterTraits.
TAJWEED_PLAIN_STRIPS = TAJWEED_PLAIN_TITLES | {"Letter", "Letters"}
LADDER_RE = re.compile(r"HadithGradeLadder\(\)|(?<!\w)\.gradeLadder\b")
# The classes of report by how many carried it (`HadithCountLadder`, its own card since 2026-11-22).
COUNT_LADDER_RE = re.compile(r"HadithCountLadder\(\)|(?<!\w)\.countLadder\b")
# Where the dots and the vowel signs came from (2026-12-06, ScriptHistoryDiagrams.swift): one phrase of 9:3 at
# each stage of the writing (`ScriptStagesCard`, `.scriptStages`) and the outlines letters shared before the
# dots (`LetterShapesCard`, `.letterShapes`). Their words are the `ScriptStage(` and `LetterShape(` tables there.
SCRIPT_HISTORY = ROOT / "iPhone/Islam/Arabic/ScriptHistoryDiagrams.swift"
SCRIPT_STAGES_RE = re.compile(r"ScriptStagesCard\(\)|(?<!\w)\.scriptStages\b")
LETTER_SHAPES_RE = re.compile(r"LetterShapesCard\(\)|(?<!\w)\.letterShapes\b")
SCRIPT_STAGE_ROW_RE = re.compile(r"(?<![\w.])ScriptStage\(\s*\.\w+\s*,\s*when:\s*(" + STR + r")\s*,\s*who:\s*(" + STR
                                 + r")\s*,\s*change:\s*(" + STR + r")\s*\)", re.S)
LETTER_SHAPE_ROW_RE = re.compile(r"(?<![\w.])LetterShape\(\s*(" + STR + r")\s*,\s*letters:\s*(" + STR + r")\s*,\s*names:\s*("
                                 + STR + r")\s*\)", re.S)

# A video row (`ArticleVideoLink`, ArticleDesign.swift): its title and the caption under it ("Arabic 101, on
# YouTube"; the channel defaults to Arabic 101, empty reads "YouTube"), and a picture opened full screen
# (`.focusableImage(name, title:, subtitle:)`): the title and subtitle its viewer shows. Both stayed out
# until 2026-11-29 (Abu, quoting the list of what search still skipped: "video link titles, full-screen
# image captions, and the headers at the top of the index screens"); the index headers are the
# resources' own search words (`IslamDestination.searchKeywords`), since an index screen is no article.
VIDEO_RE = re.compile(r"(?<!\w)ArticleVideoLink\(\s*title:\s*(" + STR + r")\s*,\s*url:\s*(?:" + STR
                      + r")(?:\s*,\s*channel:\s*(" + STR + r"))?", re.S)
FOCUS_IMAGE_RE = re.compile(r"\.focusableImage\(\s*(?:" + STR + r")\s*,\s*title:\s*(" + STR + r")(?:\s*,\s*subtitle:\s*("
                            + STR + r"))?", re.S)
# The riwayat page's cards (RiwayatDifferencesView.swift): each spelling ("Warsh (يُومِنُونَ): note"), each
# bar of the tilt chart, and the at-a-glance table, read from its `RiwayahTraits.all` literals.
SPELLING_CARD_RE = re.compile(r"RiwayahSpellingCard\(\s*title:\s*(" + STR + r")", re.S)
SPELLING_RE = re.compile(r"RiwayahSpelling\(\s*(" + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*note:\s*(" + STR + r")\s*\)", re.S)
BAR_CHART_RE = re.compile(r"RiwayahBarChart\(\s*title:\s*(" + STR + r")", re.S)
BAR_RE = re.compile(r"RiwayahBar\(\s*(" + STR + r")\s*,\s*filled:\s*(\d+)\s*,\s*hollow:\s*(\d+)\s*\)", re.S)
TRAITS_TABLE_RE = re.compile(r"RiwayahTraitsTable\(\)")
TRAITS_RE = re.compile(r"RiwayahTraits\(name:\s*(" + STR + r"),\s*from:\s*(" + STR + r"),\s*tag:\s*[\w.]+,\s*hamzah:\s*(" + STR
                       + r"),\s*wasl:\s*(" + STR + r"),\s*dots:\s*(" + STR + r"),\s*silah:\s*(" + STR + r"),\s*madd:\s*(" + STR + r")\)", re.S)
RIWAYAT_PAGE = Path(__file__).resolve().parent.parent / "iPhone/Islam/Qiraat/RiwayatDifferencesView.swift"
# `.facts("musa")` / `.mentions("musa")` in a data-backed article, `ProphetFactsSection(prophet: "musa")` /
# `ProphetMentionsSection(prophet: "musa")` in a view-based one (2026-11-24).
PROPHET_BLOCK_RE = re.compile(r'(?<!\w)\.(facts|mentions)\(\s*"([a-z]+)"\s*\)|Prophet(Facts|Mentions)Section\(\s*prophet:\s*"([a-z]+)"\s*\)')
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_prophet_facts as prophet_facts  # noqa: E402
PROPHET_MENTIONS = prophet_facts.mentions()
DESIGN_KIT = Path(__file__).resolve().parent.parent / "iPhone/Islam/Content/ArticleDesign.swift"
# The diagrams of 2026-11-29 (iPhone/Islam/Content/ArticleDiagrams.swift), each written two ways with the same
# arguments: a block of a data-backed article (`.root("salah")`) and the card a view-based page draws
# (`ArticleRootCard("salah")`). A word's origin is read from its entry in ArticleWordRoots.swift; a table as its
# title and then each row ("Fajr (Time: before sunrise; Rak‘ah: 2)."); a tree as its trunk and then each branch;
# a timeline as its title and then each moment ("610 CE: The first revelation. In the cave of Hiraa.").
ROOT_RE = re.compile(r'(?:(?<![\w.])ArticleRootCard\(|(?<!\w)\.root\()\s*"(\w+)"\s*\)')
TABLE_RE = re.compile(r"(?:(?<![\w.])ArticleTableCard\(|(?<!\w)\.table\()")
TREE_RE = re.compile(r"(?:(?<![\w.])ArticleTreeCard\(|(?<!\w)\.tree\()\s*(" + STR + r")(?:\s*,\s*arabic:\s*(" + STR
                     + r"))?(?:\s*,\s*note:\s*(" + STR + r"))?\s*,\s*branches:", re.S)
BRANCH_RE = re.compile(r"(?<![\w.])ArticleBranch\(\s*(" + STR + r")(?:\s*,\s*arabic:\s*(" + STR + r"))?(?:\s*,\s*(" + STR + r"))?\s*\)", re.S)
TIMELINE_RE = re.compile(r"(?:(?<![\w.])ArticleTimelineCard\(|(?<!\w)\.timeline\()")
MOMENT_RE = re.compile(r"(?<![\w.])ArticleMoment\(\s*(" + STR + r")\s*,\s*(" + STR + r")(?:\s*,\s*(" + STR + r"))?\s*\)", re.S)
WORD_ROOTS = ROOT / "iPhone/Islam/Content/ArticleWordRoots.swift"
ROOT_ENTRY_RE = re.compile(r'(?<![\w.])ArticleWordRoot\(\s*"(\w+)"\s*,\s*word:\s*(' + STR + r")\s*,\s*arabic:\s*(" + STR + r")\s*,\s*root:\s*("
                           + STR + r")\s*,\s*latin:\s*(" + STR + r")\s*,\s*means:\s*(" + STR + r")\s*,\s*language:\s*(" + STR
                           + r")\s*,\s*islam:\s*(" + STR + r")", re.S)
ROOT_RELATIVE_RE = re.compile(r"\.init\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + STR + r")\s*\)", re.S)
# What the Diagrams version of a page keeps: its diagrams and its key terms (`ArticleBlock.isVisual` in
# ArticleLength.swift keeps the same list). By block case, and by the card a view-based page draws for it.
VISUAL_CASES = ["term", "root", "stats", "chain", "timeline", "table", "tree", "isnad", "checklist", "versus",
                "gradeLadder", "countLadder", "readings", "facts", "scriptStages", "letterShapes",
                "qiraatJourney", "sevenAndSeven", "ahrufStair", "qiraatWithinAhruf", "sevenKinds", "qiraatMeaning",
                "figure", "holySite"]
VISUAL_VIEWS = {"ArticleTermCard": "term", "ArticleRootCard": "root", "ArticleStatGrid": "stats", "ArticleChainDiagram": "chain",
                "ArticleTimelineCard": "timeline", "ArticleTableCard": "table", "ArticleTreeCard": "tree", "ArticleIsnadCard": "isnad",
                "ArticleChecklist": "checklist", "ArticleVersus": "versus", "HadithGradeLadder": "gradeLadder",
                "HadithCountLadder": "countLadder", "ProphetFactsSection": "facts", "ScriptStagesCard": "scriptStages",
                "LetterShapesCard": "letterShapes", "QiraatReadingsCard": "readings",
                # How the ten readings came to us (2026-12-08, QiraatHistoryDiagrams.swift): drawings of what
                # the paragraphs beside them say, so they add no words of their own to the corpus.
                "QiraatJourneyCard": "qiraatJourney", "SevenAndSevenCard": "sevenAndSeven",
                "AhrufStairCard": "ahrufStair",
                "QiraatWithinAhrufCard": "qiraatWithinAhruf",
                "QiraatSevenKindsCard": "sevenKinds", "QiraatMeaningCard": "qiraatMeaning",
                # The pictures, maps and charts of Figures/ (2026-12-21): no words of their own either.
                "ArticleFigureCard": "figure",
                # A 3D model's picture, which opens it (2026-12-29).
                "HolySiteCard": "holySite"}
VISUAL_CASE_RE = re.compile(r"(?<!\w)\.(" + "|".join(VISUAL_CASES) + r")\b(?=\(|[\s,)\]])")
VISUAL_VIEW_RE = re.compile(r"(?<![\w.])(" + "|".join(VISUAL_VIEWS) + r")\(")
# The words a card's arguments may hold besides its literals: the kit's own types and argument labels. Anything
# else is a value the page works out as it runs, which a generated table cannot carry.
VISUAL_WORDS = {"ArticleStat", "ArticleChainLink", "ArticleVersus", "Side", "ArticleBranch", "ArticleMoment", "arabic", "caption",
                "title", "icon", "systemImage", "meaning", "quranic", "true", "false", "nil", "columns", "rows", "note", "isnad",
                "branches", "prophet", "reference", "index", "rasm", "correct"}
# The page's opening card, plain or with its key term in bold (`ArticleLead(articleMarkdown:)`, the how-to
# guides' spelling: missed at first, so 24 guides opened their Diagrams version with no summary).
LEAD_RE = re.compile(r"(?<![\w.])ArticleLead\(\s*(?:verbatim:\s*|articleMarkdown:\s*)?(" + STR + r")\s*\)", re.S)
# Headings as a contents list shows them: sentence capitals, the small words small, and the tab's
# transliteration (Scripts/transliteration_marks.py), which ALL-CAPS headings cannot show.
CONTENTS_SMALL = {"a", "an", "and", "as", "at", "but", "by", "for", "from", "in", "into", "nor", "of", "on", "or", "the", "to",
                  "with", "vs", "ibn", "bint"}
CONTENTS_UPPER = {"ce", "bce", "ah", "bh", "ai", "ii", "iii", "iv", "dna", "uk"}
# The article, alone or after "wa" (and): al-, ar-, as- ... wal-, was- ...
ARTICLE_PREFIX_RE = re.compile(r"^((?:w)?a(?:l|r|s|sh|t|th|d|dh|z|n|ṣ|ḍ|ṭ|ẓ))-(?=\w)")
QUOTE_RE = re.compile(r"(?:ScriptureQuote|(?<!\w)\.quote)\(\s*text:\s*(" + STR + r")", re.S)
# The same card's Arabic (`arabic:` after the text). It goes to the section's SEARCH-ONLY Arabic
# (`"arabic"` in the pack, 2026-11-24, Abu: "Searching up Arabic or for verses and Hadiths in Islam
# shows nothing"), never to `text`: the Ask AI chat reads `text`, and Apple's on-device model refuses a
# prompt heavy with Arabic.
QUOTE_ARABIC_RE = re.compile(r"(?:ScriptureQuote|(?<!\w)\.quote)\(\s*text:\s*(?:" + STR + r")\s*,\s*arabic:\s*(" + STR + r")", re.S)
# The 10 Qiraat article's "Companions behind each Qiraah" cards (2026-09-26): each reading is
# `lineageRow("Nafi", companions: ["Umar ibn al-Khattab", ...], note: "...")`, drawn as chips, so
# the prose the ten paragraphs used to carry is rebuilt here as one sentence per reading.
LINEAGE_RE = re.compile(r"lineageRow\(\s*(" + STR + r")\s*,\s*companions:\s*\[(.*?)\](?:\s*,\s*note:\s*(" + STR + r"))?\s*\)", re.S)
# A Quran quote by REFERENCE: `ScriptureQuote(quran: "2:255", words: 3...9)` / `.ayah("2:255")`.
# The article carries no copy of the ayah; the app renders it from its own Quran text, and so
# does this corpus (Saheeh International, the app's default translation), so a reference here is
# the same words the screen shows. `words` narrows the screen's emphasis, not the corpus text.
QURAN_RE = re.compile(r"(?:ScriptureQuote\(\s*quran:|(?<!\w)\.ayah\()\s*(" + STR + r")(?:\s*,\s*words:\s*(\d+)\s*\.\.\.\s*(\d+))?", re.S)
# A guide's dua row (`GuideDuaRow(DuaItem(hadith: ..., cite: ..., arabic: ..., english: ...,
# transliteration: ..., note: ...))`) quotes the shelf the same way. Its transliteration and note are the
# row's own; they were left out until 2026-11-28, when a search for the words of the istikhaarah dua as the
# reader says them ("astakheeruka") found nothing. The row draws the transliteration above the translation
# and the note after it in parentheses (`DuaItem.resolved`), and they read so here.
HADITH_RE = re.compile(r"(?:ScriptureQuote\(\s*hadith:|(?<!\w)\.hadith\(|DuaItem\(\s*hadith:)\s*(" + STR + r")\s*,\s*cite:\s*(" + STR
                       + r")((?:\s*,\s*(?:arabic|english|text|arabicText|transliteration|note):\s*(?:" + STR + r"|\d+\s*\.\.\.\s*\d+|\[[^\]]*\]))*)\s*\)", re.S)
HADITH_ARG_RE = re.compile(r"(arabic|english|text|arabicText|transliteration|note):\s*(" + STR + r"|\d+\s*\.\.\.\s*\d+|\[[^\]]*\])", re.S)
RANGE_RE = re.compile(r"(\d+)\s*\.\.\.\s*(\d+)")
# An article's title may be wrapped in `AppLanguage.article(...)`, which keeps it English inside the Arabic
# interface while the articles stay untranslated. Or it carries a catalog key of its own beside the English,
# `String(localized: "prophet.idris", defaultValue: "Idris")` (the prophet is spelled apart from the qiraat
# narrator of the same name in Turkish): the default value is the title. Until 2026-11-22 that spelling was
# not read, so the next rebuild of the pack would have dropped Idris and Ishaq from it without a word.
TITLE_RE = re.compile(r"\.navigationTitle\((?:AppLanguage\.article\(|String\(localized:\s*(?:" + STR
                      + r")\s*,\s*defaultValue:\s*)?(" + STR + r")\)?\)", re.S)
QURAN_JSON = ROOT.parent / "Quran-Tajweed-Engine/sources/Quran.json"
REFERENCE_RE = re.compile(r"^(\d+):(\d+)(?:-(\d+))?((?:,\s*\d+(?:-\d+)?)*)$")

_quran_cache = None


def quran_ayahs():
    """This app's Quran, keyed (surah, ayah)."""
    global _quran_cache
    if _quran_cache is None:
        quran = json.loads(QURAN_JSON.read_text(encoding="utf-8"))
        _quran_cache = {(s["id"], a["id"]): a for s in quran for a in s["ayahs"]}
    return _quran_cache


def parse_reference(reference: str):
    """"2:255" / "52:35-36" / "2:43, 110" -> (surah, [ayah, ...]) in order, or None when malformed
    or outside this app's Quran."""
    m = REFERENCE_RE.match(reference.strip())
    if not m:
        return None
    surah = int(m.group(1))
    runs = [(int(m.group(2)), int(m.group(3) or m.group(2)))]
    for lo, hi in re.findall(r"(\d+)(?:-(\d+))?", m.group(4) or ""):
        runs.append((int(lo), int(hi or lo)))
    ayahs = quran_ayahs()
    numbers = []
    for lo, hi in runs:
        if lo > hi:
            return None
        numbers += list(range(lo, hi + 1))
    if not numbers or any((surah, n) not in ayahs for n in numbers):
        return None
    return surah, numbers


def quran_quote(reference: str, words=None) -> str:
    """The quote as the screen shows it: the cited ayahs' translation and the citation. Fails the
    build, loudly, on a reference the app cannot render (a dead quote must never ship)."""
    parsed = parse_reference(reference)
    if parsed is None:
        raise SystemExit(f"ERROR: Quran reference {reference!r} is not an ayah of this app")
    surah, numbers = parsed
    ayahs = quran_ayahs()
    if words is not None:
        tokens = sum(len(ayahs[(surah, n)]["textArabic"].split()) for n in numbers)
        if not 0 <= words[0] <= words[1] < tokens:
            raise SystemExit(f"ERROR: Quran reference {reference!r}: words {words} outside its {tokens} tokens")
    english = " ".join(ayahs[(surah, n)]["textEnglishSaheeh"].strip() for n in numbers)
    return f"“{english}” (Quran {reference.strip()})"


def quran_arabic(reference: str) -> str:
    """The cited ayahs' Arabic (the app's Uthmani text), for the section's search-only Arabic. The whole
    ayah, even when `words` narrows the card: a reader may search any part of it."""
    parsed = parse_reference(reference)
    if parsed is None:
        return ""
    surah, numbers = parsed
    ayahs = quran_ayahs()
    return " ".join(ayahs[(surah, n)]["textArabic"].strip() for n in numbers)


def hadith_arabic(args: dict) -> str:
    """The hadith card's Arabic: the referenced words of the row's Arabic, or the literal
    `arabicText`, or nothing when the card shows none."""
    if args["arabicText"]:
        return args["arabicText"]
    if args["arabic"] is None:
        return ""
    slug, _, citation = args["link"].partition(":")
    item = shelf_row(slug, citation) if slug and citation else None
    if item is None:
        return ""
    return shelf_words(item.arabic, [args["arabic"]])


def quran_references():
    """Every Quran reference in the article files: (file, line, reference, words or None)."""
    found = []
    for path in SOURCES:
        src = path.read_text()
        for m in QURAN_RE.finditer(src):
            words = (int(m.group(2)), int(m.group(3))) if m.group(2) else None
            found.append((path.name, src.count("\n", 0, m.start()) + 1, unquote(m.group(1)), words))
    return found

def parse_hadith(link_literal: str, cite_literal: str, args_src: str) -> dict:
    """The arguments of one `ScriptureQuote(hadith:)` / `.hadith(` call, as values."""
    args = {"link": unquote(link_literal), "cite": unquote(cite_literal), "arabic": None, "english": [],
            "text": None, "arabicText": None, "transliteration": None, "note": None}
    for name, value in HADITH_ARG_RE.findall(args_src):
        if name in ("text", "arabicText", "transliteration", "note"):
            args[name] = unquote(value)
        elif name == "arabic":
            args["arabic"] = tuple(int(x) for x in RANGE_RE.match(value).groups())
        else:
            args["english"] = [(int(a), int(b)) for a, b in RANGE_RE.findall(value)]
    return args


def hadith_quote(args: dict) -> str:
    """The quote as the screen shows it: the referenced words of the row's translation (or the
    literal `text`) and the citation. Fails the build, loudly, on a row the shelf does not have or a
    range outside it (a dead quote must never ship)."""
    link = args["link"]
    slug, _, citation = link.partition(":")
    item = shelf_row(slug, citation) if slug and citation else None
    if item is None:
        raise SystemExit(f"ERROR: hadith reference {link!r} is not a row of this app's shelf")
    if args["arabic"] is not None:
        first, last = args["arabic"]
        count = token_count(item.arabic)
        if not 0 <= first <= last < count:
            raise SystemExit(f"ERROR: hadith reference {link!r}: arabic {args['arabic']} outside its {count} tokens")
    count = token_count(item.text)
    for first, last in args["english"]:
        if not 0 <= first <= last < count:
            raise SystemExit(f"ERROR: hadith reference {link!r}: english {(first, last)} outside its {count} tokens")
    if args["english"]:
        english = f"\u201c{shelf_words(item.text, args['english'])}\u201d"
    else:
        english = args["text"] or ""
    if args.get("note") and english:
        english += f" ({args['note']})"
    return f"{english} ({args['cite']})".strip()


def hadith_references():
    """Every hadith reference in the article files: (file, line, parsed arguments)."""
    found = []
    for path in SOURCES:
        src = path.read_text()
        for m in HADITH_RE.finditer(src):
            found.append((path.name, src.count("\n", 0, m.start()) + 1, parse_hadith(m.group(1), m.group(2), m.group(3))))
    return found


# Views that are chrome, not an article: the index screens and the shared pieces.
SKIP_VIEWS = {"GuidesView", "PillarsView", "TajweedFoundationsView", "DebugArticleLink", "ScriptureQuote", "GuideSourcesSection", "ArticleSourcesSection", "ArticleSource",
              "IslamArticleIndexSections",
              # The ten imams and twenty narrators as a list (2026-11-30): rows that open their pages, read already.
              "QiraatReadersView"}


def unquote(literal: str) -> str:
    """Swift literal -> its text. Markdown emphasis is dropped: the model reads prose."""
    if literal.startswith('"""'):
        body = literal[3:-3]
        lines = [l for l in body.split("\n")]
        while lines and not lines[0].strip():
            lines.pop(0)
        while lines and not lines[-1].strip():
            lines.pop()
        indent = min((len(l) - len(l.lstrip()) for l in lines if l.strip()), default=0)
        text = "\n".join(l[indent:] for l in lines)
    else:
        text = literal[1:-1]
    out, i = [], 0
    while i < len(text):
        c = text[i]
        if c == "\\" and i + 1 < len(text):
            nxt = text[i + 1]
            if nxt == "u" and text[i + 2 : i + 3] == "{":
                end = text.index("}", i)
                out.append(chr(int(text[i + 3 : end], 16)))
                i = end + 1
                continue
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\", "'": "'", "0": "\0"}.get(nxt, nxt))
            i += 2
            continue
        out.append(c)
        i += 1
    text = "".join(out)
    text = text.replace("**", "").replace("’", "'")
    return re.sub(r"[ \t]+", " ", text).strip()


_ladder_cache = None


def _read_ladders():
    """The two cards' words, read from `HadithGrade.verdicts` and `HadithGrade.byNumber` in
    ArticleDesign.swift (the one copy of those definitions): (the scale of grades in its two verdicts,
    the classes by how many carried a report). Since 2026-11-28 the scale is two sides, accepted and
    rejected, each holding its grades, and each grade its kinds and a note."""
    global _ladder_cache
    if _ladder_cache is None:
        src = DESIGN_KIT.read_text(encoding="utf-8")
        table = src[src.index("static let verdicts"):]
        table = table[:table.index("static let all")]
        verdict_re = re.compile(r"HadithVerdict\(name:\s*(" + STR + r"),\s*term:\s*(" + STR + r"),\s*arabic:\s*(" + STR
                                + r"),\s*ruling:\s*(" + STR + r")", re.S)
        grade_re = re.compile(r"HadithGrade\(name:\s*(" + STR + r"),\s*arabic:\s*(" + STR + r"),\s*english:\s*(" + STR
                              + r"),\s*definition:\s*(" + STR + r"),\s*kinds:\s*\[(.*?)\],\s*note:\s*(" + STR + r")", re.S)
        kind_re = re.compile(r"HadithGradeKind\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + STR + r")\s*\)", re.S)
        marks = sorted([(m.start(), "v", m) for m in verdict_re.finditer(table)]
                       + [(m.start(), "g", m) for m in grade_re.finditer(table)], key=lambda t: t[0])
        sides, grades = [], 0
        for _, kind, m in marks:
            if kind == "v":
                name, term, arabic, ruling = (unquote(x) for x in m.groups())
                sides.append([f"{name} ({term}, {arabic}): {ruling}."])
            else:
                if not sides:
                    raise SystemExit("ERROR: a hadith grade before any verdict in ArticleDesign.swift")
                grades += 1
                n, a, e, d, kinds, note = m.groups()
                kinds_text = " ".join(f"{unquote(k)} ({unquote(ka)}): {unquote(km)}." for k, ka, km in kind_re.findall(kinds))
                sides[-1].append(f"{unquote(n)} ({unquote(a)}), {unquote(e)}: {unquote(d)} {kinds_text} {unquote(note)}")
        footnote = re.search(r"static let scaleFootnote = (" + STR + r")", src)
        count_note = re.search(r"static let countFootnote = (" + STR + r")", src)
        block = src[src.index("static let byNumber"):]
        block = block[:block.index("]\n")]
        numbers = re.findall(r"\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + STR + r")\s*\)", block, re.S)
        if len(sides) != 2 or grades != 4 or not numbers or not footnote or not count_note:
            raise SystemExit("ERROR: could not read the hadith grade scale from ArticleDesign.swift")
        scale = "Every report ends in one of two verdicts: accepted or rejected. " + " ".join(" ".join(side) for side in sides) \
            + " " + unquote(footnote.group(1))
        counted = [f"{unquote(n)} ({unquote(a)}): {unquote(m)}." for n, a, m in numbers]
        _ladder_cache = (scale, "Counted at the narrowest point of the chain: " + " ".join(counted) + " "
                         + unquote(count_note.group(1)))
    return _ladder_cache


QIRAAT_VARIANTS = ROOT / "Resources/Data/Quran/QiraatVariants.json.xz"
_qiraat_cache = None
# The Ten in their classical order, spelled as the articles spell them (QiraatReadingsCard in
# ArticleDesign.swift keeps the same table).
QIRAAT_READERS = {7: "Naafi‘", 8: "Ibn Kathir", 9: "Abu Amr", 1: "Ibn Aamir", 5: "Aasim", 2: "Hamzah",
                  4: "al-Kisaa’i", 6: "Abu Ja‘far", 10: "Ya‘qub", 3: "Khalaf"}
QIRAAT_TRANSMITTERS = {1: "Hafs", 2: "Shu‘bah", 3: "Qaaloon", 4: "Warsh", 5: "al-Bazzi", 6: "Qunbul", 7: "ad-Doori",
                       8: "as-Soosi", 9: "Hishaam", 10: "Ibn Dhakwaan", 11: "Khalaf", 12: "Khallaad", 13: "ad-Doori",
                       14: "Abu al-Haarith", 15: "Ibn Wardaan", 16: "Ibn Jammaaz", 17: "Ruways", 18: "RawH",
                       19: "Ishaq", 20: "Idris"}


def readings_text(surah: int, ayah: int, index: int, rasm=None):
    """The sentence a reading card stands for, and its Arabic words. Fails the build on a card that
    names a difference the table does not have (a dead card must never ship)."""
    global _qiraat_cache
    if _qiraat_cache is None:
        import lzma
        _qiraat_cache = json.loads(lzma.open(QIRAAT_VARIANTS).read())
    junctures = _qiraat_cache["ayahs"].get(f"{surah}:{ayah}", [])
    if not 0 <= index < len(junctures):
        raise SystemExit(f"ERROR: .readings(\"{surah}:{ayah}\", {index}): the Qiraat table has {len(junctures)} there")
    parts, words = [], []
    transmitters = _qiraat_cache["transmitters"]
    for reading in junctures[index]["readings"]:
        who = [QIRAAT_READERS[r] for r in QIRAAT_READERS if r in reading["rd"]]
        for t in reading["tm"]:
            imam = QIRAAT_READERS.get(transmitters[str(t)]["r"], "")
            who.append(f"{QIRAAT_TRANSMITTERS[t]} from {imam}")
        parts.append(f"{reading['en'].strip()}, read by {', '.join(who)}")
        words.append(reading["t"])
    text = f"The readings of this word in Quran {surah}:{ayah}: " + "; ".join(parts) + "."
    if rasm:
        # `QiraatReadingsCardBody.skeleton`'s line, worded for the count it draws.
        carries = "both" if len(junctures[index]["readings"]) == 2 else "every one"
        text += f" Without its dots and vowels, as Uthman's copies were written, it carries {carries}."
        words.append(rasm)
    return text, " ".join(words)


def grade_ladder_text() -> str:
    """The scale of hadith grades as `HadithGradeLadder` draws it."""
    return _read_ladders()[0]


def count_ladder_text() -> str:
    """The classes of report by how many carried it, as `HadithCountLadder` draws them."""
    return _read_ladders()[1]


_script_history_cache = None


def script_history_texts():
    """The two script-history cards' words, read from their tables in ScriptHistoryDiagrams.swift: (the stages
    card's prose, its Arabic, the shapes card's prose, its Arabic)."""
    global _script_history_cache
    if _script_history_cache is None:
        src = SCRIPT_HISTORY.read_text(encoding="utf-8")
        titles = [unquote(t) for t in re.findall(r"static let title = (" + STR + r")", src)]
        notes = [unquote(t) for t in re.findall(r"static let note = (" + STR + r")", src)]
        stages = SCRIPT_STAGE_ROW_RE.findall(src)
        shapes = LETTER_SHAPE_ROW_RE.findall(src)
        hafs = re.search(r"static let hafs = (" + STR + r")", src)
        if len(titles) != 2 or len(notes) != 2 or len(stages) != 5 or len(shapes) < 5 or not hafs:
            raise SystemExit(f"ERROR: {SCRIPT_HISTORY.name}: expected 2 titles, 2 notes, 5 ScriptStage rows, the "
                             f"LetterShape rows and the hafs phrase; found {len(titles)}, {len(notes)}, {len(stages)}, "
                             f"{len(shapes)}, {bool(hafs)}")
        stages_text = (f"{titles[0]}: " + " ".join(f"{unquote(w)}, {unquote(who)}: {unquote(c)}" for w, who, c in stages)
                       + f" {notes[0]}")
        shapes_text = (f"{titles[1]}: " + "; ".join(f"{unquote(s)} stood for {unquote(n)} ({unquote(l)})" for s, l, n in shapes)
                       + f". {notes[1]}")
        _script_history_cache = (stages_text, unquote(hafs.group(1)), shapes_text, " ".join(unquote(l) for _, l, _ in shapes))
    return _script_history_cache


_traits_cache = None


def riwayah_traits_text() -> str:
    """The riwayat page's at-a-glance table as sentences, from `RiwayahTraits.all`."""
    global _traits_cache
    if _traits_cache is None:
        rows = TRAITS_RE.findall(RIWAYAT_PAGE.read_text(encoding="utf-8"))
        if len(rows) != 20:
            raise SystemExit(f"ERROR: expected 20 RiwayahTraits rows, found {len(rows)}")
        _traits_cache = " ".join(
            f"{unquote(n)} {unquote(f)}: hamzah {unquote(h)}; hamzat al-wasl {unquote(w)}; tilt {unquote(d)}; "
            f"silah {unquote(si)}; separated madd {unquote(m)}." for n, f, h, w, d, si, m in rows)
    return _traits_cache


_isnad_cache = {}


def isnad_text(case: str):
    """An `ArticleIsnad` diagram's own words, read from its definition in IsnadDiagram.swift: ("Title
    (subtitle): LAYER: name, detail; name, detail. LAYER: ...", the names' Arabic), or None for a chain the
    file builds at run time."""
    if case not in _isnad_cache:
        src = ISNAD_DIAGRAMS.read_text(encoding="utf-8")
        start = re.search(r"static let " + case + r" = ArticleIsnad\(", src)
        if not start:
            _isnad_cache[case] = None
            return None
        block = src[start.end() - 1:article_zones.closing(src, start.end() - 1)]
        prophet = re.search(r"static let prophet = IsnadNode\(name:\s*(" + STR + r"),\s*arabic:\s*(" + STR + r"),\s*detail:\s*(" + STR + r")", src)
        # In the order the diagram draws them: a layer's title (`layer("THE COMPANION", ...)`,
        # `IsnadLayer(title: "", ...)`), its people (`node(...)`, `IsnadNode(...)`, the shared `prophet`), the
        # fan that closes a chain too wide to draw, and where the chain divides into lines side by side
        # (`IsnadBranch`), which the text says, so the second line's first man is not read as the first's student.
        part_re = re.compile(r"(?<![\w.])(?:layer\(|IsnadLayer\(title:)\s*(" + STR + r")(\s*,\s*prophet\b)?"
                             r"|(?<![\w.])node\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,"
                             r"|IsnadNode\(name:\s*(" + STR + r"),\s*arabic:\s*(" + STR + r")(?:,\s*detail:\s*(" + STR + r"))?"
                             r"|IsnadFan\([^)]*caption:\s*(" + STR + r")|(IsnadBranch)\(", re.S)
        layers, arabic = [], []

        def person(name, ar, detail):
            name, detail = unquote(name), unquote(detail) if detail else ""
            layers[-1][1].append(f"{name}, {detail}" if detail else name)
            if unquote(ar):
                arabic.append(unquote(ar))

        for m in part_re.finditer(block):
            if m.group(10):
                layers.append([None, None])
            elif m.group(1):
                layers.append([unquote(m.group(1)), []])
                if m.group(2):
                    person(*prophet.groups())
            elif m.group(9):
                layers.append(["", [unquote(m.group(9))]])
            elif layers:
                person(*((m.group(3), m.group(4), m.group(5)) if m.group(3) else (m.group(6), m.group(7), m.group(8))))
        title = re.search(r"title:\s*(" + STR + r"),\s*subtitle:\s*(" + STR + r")", block, re.S)
        chain = layers_text(layers)
        if not title or not chain:
            raise SystemExit(f"ERROR: could not read the isnad diagram .{case} from IsnadDiagram.swift")
        _isnad_cache[case] = (f"{unquote(title.group(1))} ({unquote(title.group(2))}): " + chain, " ".join(arabic))
    return _isnad_cache[case]


def layers_text(layers) -> str:
    """An isnad diagram's layers as sentences: [[title, ["name, detail", ...]], ...], top to bottom, with
    [None, None] where the chain divides into lines side by side ("One line, HIS STUDENT: ...")."""
    lines, lead, branches = [], "", 0
    for name, people in layers:
        if people is None:
            branches += 1
            lead = ("One line" if branches == 1 else "The other line" if branches == 2 else f"Line {branches}") + ", "
        elif people:
            lines.append(lead + (f"{name}: " + "; ".join(people) if name else "; ".join(people)))
            lead = ""
    return ". ".join(lines) + "." if lines else ""


_bar_notes_cache = None


def bar_chart_notes():
    """The tilt chart's legend and its footnote, which `RiwayahBarChart` draws itself under every title:
    ("Filled dot: imalah; Hollow ring: ...", "Counted in the app's texts; ...")."""
    global _bar_notes_cache
    if _bar_notes_cache is None:
        src = RIWAYAT_PAGE.read_text(encoding="utf-8")
        chart = src[src.index("struct RiwayahBarChart: View"):]
        chart = chart[:chart.index("\nstruct ")]
        legends = [unquote(x) for x in re.findall(r"legend\(filled:\s*\w+,\s*(" + STR + r")\)", chart, re.S)]
        footnotes = [unquote(x) for x in re.findall(r"Text\((" + STR + r")\)", chart, re.S)]
        if len(legends) != 2 or len(footnotes) != 1:
            raise SystemExit("ERROR: could not read the RiwayahBarChart legend and footnote")
        _bar_notes_cache = ("; ".join(legends), footnotes[0])
    return _bar_notes_cache


_juz_cache = None


def juz_names():
    """The thirty juz as the Juz page lists them, from `QuranData.juzList`: [(number, name, Arabic)]."""
    global _juz_cache
    if _juz_cache is None:
        src = QURAN_DATA.read_text(encoding="utf-8")
        table = src[src.index("static let juzList"):]
        _juz_cache = [(int(n), unquote(t), unquote(a)) for n, a, t in JUZ_RE.findall(table)[:30]]
        if [n for n, _, _ in _juz_cache] != list(range(1, 31)):
            raise SystemExit("ERROR: could not read the thirty juz from QuranData.swift")
    return _juz_cache


_qiraat_profiles_cache = None


def _masked(text: str) -> str:
    """`text` with every string literal's contents blanked (offsets kept), so a search for an argument label
    never lands inside the prose."""
    return re.sub(STR, lambda m: '"' + " " * (len(m.group(0)) - 2) + '"', text, flags=re.S)


def _calls(src: str, name: str):
    """The argument text of every `name(...)` call in `src`."""
    for m in re.finditer(r"(?<![\w.])" + name + r"\(", src):
        yield src[m.end():article_zones.closing(src, m.end() - 1) - 1]


def _swift_args(call: str, names: dict):
    """One call's labeled arguments as values: a literal unquoted, a `Settings.Riwayah` name resolved, a number
    as an int, nil as None, and a list of literals (`[...]`) as a list."""
    masked, args = _masked(call), {}
    labels = list(re.finditer(r"(?:^|,)\s*(\w+):\s*", masked))
    for i, m in enumerate(labels):
        raw = call[m.end():labels[i + 1].start() if i + 1 < len(labels) else len(call)].strip().rstrip(",").strip()
        if raw.startswith("["):
            args[m.group(1)] = [unquote(x) for x in re.findall(STR, raw, re.S)]
        elif raw.startswith('"'):
            args[m.group(1)] = unquote(raw)
        elif raw == "nil":
            args[m.group(1)] = None
        elif raw.isdigit():
            args[m.group(1)] = int(raw)
        elif raw.startswith("Settings.Riwayah."):
            args[m.group(1)] = names[raw.split(".")[-1]]
        else:
            args[m.group(1)] = raw
    return args


def _qiraat_profiles():
    """QiraatProfiles.swift as its pages and the ten Qiraat page's rows read it: (the seven ids, the three ids,
    the imams by id, the narrators in the file's order, the page notes). `Settings.Riwayah` names come from
    SettingsQuran.swift. An imam is {"key", "arabic", "fullName", "city", "bornAH", "diedAH", "diedCE", "summary",
    "paragraphs", "hallmarks", "companions", "today"}; a narrator the same without "companions" (his "diedCE" a
    string, "796–97" where the AH year spans two), with "tag", "name" and "master"."""
    global _qiraat_profiles_cache
    if _qiraat_profiles_cache is None:
        names = {k: unquote(v) for k, v in re.findall(r"static let (\w+) = (" + STR + r")\n", RIWAYAH_NAMES.read_text(encoding="utf-8"))}
        keys = {v: k for k, v in reversed(list(names.items()))}
        src = tajweed_body(QIRAAT_PROFILES.read_text(encoding="utf-8"))
        notes = {k: unquote(v) for k, v in re.findall(r"static let (specialistsNote|sharedTextExplanation|sharedTextShortNote|pageShowsOnlyPart)"
                                                      r" = (" + STR + r")", src, re.S)}
        specialists = notes["specialistsNote"]

        def regions(name):
            block = src[src.index(f"static let {name}"):]
            block = block[:block.index("]\n")]
            found = {}
            for key, value in re.findall(r"Settings\.Riwayah\.(\w+):\s*((?:" + STR + r")?(?:\s*\+\s*)?(?:specialistsNote)?)", block, re.S):
                # `"Historically Makkah. " + specialistsNote`: the literal's own trailing space is the join.
                parts = [unquote(p) for p in re.findall(STR, value, re.S)] + ([specialists] if "specialistsNote" in value else [])
                found[names[key]] = " ".join(parts)
            return found

        def ids(name):
            block = src[src.index("= [", src.index(f"static let {name}")):]
            return [names[k] for k in re.findall(r"Settings\.Riwayah\.(\w+)", block[:block.index("]")])]

        masters = {}
        for call in _calls(src, "QiraahMasterProfile"):
            if "id:" not in call:
                continue
            args = _swift_args(call, names)
            args["key"] = keys[args["id"]]
            masters[args.pop("id")] = args
        narrators = []
        for call in _calls(src, "RiwayahNarratorProfile"):
            if "id:" not in call:
                continue
            args = _swift_args(call, names)
            args["key"], args["tag"], args["master"] = keys[args["id"]], args.pop("id"), args.pop("masterID")
            narrators.append(args)
        master_regions, narrator_regions = regions("masterRegions"), regions("narratorRegions")
        for m in masters:
            masters[m]["today"] = master_regions.get(m, specialists)
        for n in narrators:
            n["today"] = narrator_regions.get(n["tag"], specialists)
        seven, three = ids("sevenIDs"), ids("threeIDs")
        shared = ids("sharedTextRiwayat") if "static let sharedTextRiwayat: Set<String> = [" in src else []
        notes["shared"] = shared
        people = list(masters.values()) + narrators
        if (len(masters) != 10 or len(narrators) != 20 or len(seven) != 7 or len(three) != 3 or len(notes) != 5 or len(shared) != 2
                or not all(x.get("paragraphs") and x.get("hallmarks") and x.get("summary") and x.get("fullName") for x in people)):
            raise SystemExit(f"ERROR: read {len(masters)} imams and {len(narrators)} narrators from QiraatProfiles.swift, not 10 and 20 "
                             "with their pages")
        _qiraat_profiles_cache = (seven, three, masters, narrators, notes)
    return _qiraat_profiles_cache


def qiraat_rows(group: str, riwayaat: bool):
    """The rows of one list on the ten Qiraat page, as (sentences, Arabic): the seven or the three imams, or
    the riwaayaat of each. A row's note is the first sentence of where it is recited today, as
    `QiraatProfiles.recitedTodayShort` cuts it."""
    seven, three, masters, narrators, _ = _qiraat_profiles()
    order = seven if group == "seven" else three
    rows, arabic = [], []
    for master_id in order:
        master = masters[master_id]
        if not riwayaat:
            ordinal = (seven + three).index(master_id) + 1
            rows.append(f"{ordinal}. {master_id} ({master['arabic']}), {master['city']}, {_english_years(master)}: "
                        f"{master['today'].split('.')[0]}.")
            arabic.append(master["arabic"])
            continue
        for n in narrators:
            if n["master"] == master_id:
                rows.append(f"{n['name']} an {re.sub(r'^Abu ', 'Abi ', master_id)} ({n['arabic']}), {n['city']}, {_english_years(n)}: {n['today'].split('.')[0]}.")
                arabic.append(n["arabic"])
    return rows, " ".join(arabic)


_qiraat_chains_cache = None


def _qiraat_chains():
    """The Qiraat guide's chains (QiraatIsnad.swift): (the Prophet, the Companions by case, each imam's
    (teachers, companion cases), each narrator's (links, students), the chain section's footer). A person is
    (name, Arabic, detail)."""
    global _qiraat_chains_cache
    if _qiraat_chains_cache is None:
        names = {k: unquote(v) for k, v in re.findall(r"static let (\w+) = (" + STR + r")\n", RIWAYAH_NAMES.read_text(encoding="utf-8"))}
        src = tajweed_body(QIRAAT_ISNAD.read_text(encoding="utf-8"))
        # A date is written through QiraatIsnad's helpers (2026-11-30, CE beside AH): `died(130, "748")`,
        # `diedAbout(70, "689")`, `diedText("170 / 148", "786–87 / 765–66")`, read here as the words they make.
        lit = r"(?:" + STR + r")"
        date = (r"(?:" + lit + r"|died\(\s*\d+\s*,\s*" + lit + r"\s*\)|diedAbout\(\s*\d+\s*,\s*" + lit
                + r"\s*\)|diedText\(\s*" + lit + r"\s*,\s*" + lit + r"\s*\))")
        person = r"\(\s*(" + STR + r")\s*,\s*(" + STR + r")\s*,\s*(" + date + r")\s*\)"
        node = r"IsnadNode\(name:\s*(" + STR + r"),\s*arabic:\s*(" + STR + r"),\s*detail:\s*(" + date + r")"

        def words(x):
            call = re.match(r"(died|diedAbout|diedText)\(\s*(\d+|" + STR + r")\s*,\s*(" + STR + r")\s*\)$", x.strip(), re.S)
            if not call:
                return unquote(x)
            ah, ce = unquote(call.group(2)) if call.group(2).startswith('"') else call.group(2), unquote(call.group(3))
            return f"d. c. {ah} AH (c. {ce} CE)" if call.group(1) == "diedAbout" else f"d. {ah} AH ({ce} CE)"

        unq = lambda found: [tuple(words(x) for x in t) for t in found]
        prophet = unq([re.search(r"static let prophet = " + node, src).groups()])[0]
        companions = {case: unq([t])[0] for case, *t in re.findall(r"case \.(\w+): return " + node, src)}

        def table(name, kind):
            block = src[src.index(f"static let {name}"):]
            block = block[:article_zones.closing(block, block.index("= [") + 2)]
            for m in re.finditer(r"Settings\.Riwayah\.(\w+):\s*" + kind + r"\(", block):
                yield names[m.group(1)], block[m.end():article_zones.closing(block, m.end() - 1) - 1]

        imams = {key: (unq(re.findall(r"successor" + person, call)), re.findall(r"\.(\w+)", call[call.index("companions:"):]))
                 for key, call in table("imamChains", "ImamChain")}
        narrators = {key: (unq(re.findall(r"link" + person, call[:call.index("students:")])),
                           unq(re.findall(r"student" + person, call[call.index("students:"):])))
                     for key, call in table("narratorChains", "NarratorChain")}
        section = src[src.index("struct QiraatIsnadSection: View"):]
        footer = re.search(r"\} footer: \{\s*Text\((" + STR + r")\)", section[:section.index("\nstruct ")], re.S)
        if len(imams) != 10 or len(narrators) != 20 or not footer or any(c not in companions for _, cs in imams.values() for c in cs):
            raise SystemExit("ERROR: could not read the ten chains and the twenty roads from QiraatIsnad.swift")
        _qiraat_chains_cache = (prophet, companions, imams, narrators, unquote(footer.group(1)))
    return _qiraat_chains_cache


def _qiraat_sentence(master_id: str, highlight=None) -> str:
    """How the reading reached its narrators, as `QiraatIsnad.sentence(master:highlighting:)` words it: the
    page's own narrator first."""
    _, _, _, narrators, _ = _qiraat_profiles()
    roads = _qiraat_chains()[3]
    ns = [n for n in narrators if n["master"] == master_id]
    if highlight is not None:
        ns.sort(key=lambda n: n["tag"] != highlight)
    links = [[name for name, _, _ in roads[n["tag"]][0]] for n in ns]

    def path(names):
        return names[0] if len(names) == 1 else f"{', '.join(names[:-1])} and then {names[-1]}"

    above = f" Above {master_id} the chain is one, running through his teachers to the Companions and to the Prophet ﷺ."
    both = " and ".join(n["name"] for n in ns)
    if len(ns) == 2 and links[0] == links[1]:
        if not links[0]:
            return f"Both of its narrators, {both}, read on {master_id} himself." + above
        return f"Neither of its narrators met {master_id}: {both} both received the reading through {path(links[0])}." + above
    ways = [f"{n['name']} read on {master_id} himself" if not names else f"{n['name']} did not meet him, and received it through {path(names)}"
            for n, names in zip(ns, links)]
    return f"The reading of {master_id} reached its two narrators by two roads: {'; '.join(ways)}." + above


def _qiraat_chain(master_id: str):
    """The chain diagram of one reading, as `QiraatIsnad.chain(master:)` lays it out, as (sentences, its
    people's Arabic): the Prophet ﷺ, the Companions, the imam's teachers and the imam, then each narrator's
    line (the links between him and the imam, top down, himself, his students)."""
    _, _, masters, narrators, _ = _qiraat_profiles()
    prophet, companions, imams, roads, _ = _qiraat_chains()
    master = masters[master_id]
    teachers, cases = imams[master_id]
    people = lambda nodes: [f"{name}, {detail}" if detail else name for name, _, detail in nodes]
    layers = [["THE PROPHET ﷺ", people([prophet])], ["THE COMPANIONS", people(companions[c] for c in cases)]]
    arabic = [prophet[1]] + [companions[c][1] for c in cases] + [t[1] for t in teachers] + [master["arabic"]]
    if teachers:
        layers.append(["THE IMAM'S TEACHERS", people(teachers)])
    layers.append(["THE IMAM", [f"{master_id}, {master['city']} · {_lifespan(master)}"]])
    for n in (n for n in narrators if n["master"] == master_id):
        links, students = roads[n["tag"]]
        layers.append([None, None])
        if links:
            layers.append(["THE LINK" if len(links) == 1 else "THE LINKS", people(reversed(links))])
        layers.append(["THE NARRATOR", [f"{n['name']}, {n['city']} · {_lifespan(n)}"]])
        if students:
            layers.append(["HIS STUDENTS", people(students)])
        arabic += [x[1] for x in links] + [n["arabic"]] + [x[1] for x in students]
    return layers_text(layers), " ".join(arabic)


def _english_years(profile) -> str:
    """`QiraatProfiles.englishYears`: both years, or the death alone where no birth is recorded."""
    if profile["bornAH"] is None:
        return f"died {profile['diedAH']} AH"
    return f"{'c. ' if 'bornAbout' in profile else ''}{profile['bornAH']}\u2013{profile['diedAH']} AH"


def _years(profile) -> str:
    """`QiraatProfiles.years`, in English."""
    return re.sub(r"^died", "d.", _english_years(profile))


def _lifespan(profile) -> str:
    """`QiraatProfiles.lifespan`, in English."""
    ce = f"{profile['diedCE']} CE"
    return f"{_years(profile)} ({ce})" if profile["bornAH"] is None else f"{_years(profile)} (d. {ce})"


def _page_id(prefix: str, key: str) -> str:
    """A profile page's article id, from its `Settings.Riwayah` name: nafiTeacher -> QiraahMasterNafiView,
    hafsTag -> RiwayahNarratorHafsView. IslamArticles.swift routes the same ids."""
    key = re.sub(r"(Teacher|Tag)$", "", key)
    return f"{prefix}{key[0].upper()}{key[1:]}View"


def qiraat_profile_articles():
    """The Qiraat guide's ten imam pages and twenty narrator pages (`QiraahMasterDetailView`,
    `RiwayahNarratorDetailView` in QiraatProfiles.swift), each as the iPhone draws it: the hero, the biography,
    what stands out, the chain to the Prophet ﷺ, where it is recited today, and the riwaayaat or the reading on
    either side. Titled as the pages are (the imam's id, the narrator's name). Left out: the share button, the
    FURTHER READING credit, and a narrator's count of his differences from Hafs, which the page counts from the
    twenty texts as it opens."""
    seven, three, masters, narrators, notes = _qiraat_profiles()
    footer = _qiraat_chains()[4]
    found = []

    def page(article_id, title, sections):
        found.append({"id": article_id, "title": title, "sections": [
            {"heading": heading, "text": "\n".join(lines), **({"arabic": " ".join(arabic)} if arabic else {})}
            for heading, lines, arabic in sections if lines]})

    for master_id in seven + three:
        m = masters[master_id]
        its = [n for n in narrators if n["master"] == master_id]
        chain, chain_arabic = _qiraat_chain(master_id)
        rows = [f"{n['name']} ({n['arabic']}), {n['city']} · {_years(n)}." for n in its]
        if len(its) == 2 and all(n["tag"] in notes["shared"] for n in its):
            rows.append(notes["sharedTextShortNote"])
        page(_page_id("QiraahMaster", m["key"]), master_id, [
            ("", ["THE IMAM · ONE OF THE TEN", f"{m['fullName']} ({m['arabic']})", f"{m['city']} · {_lifespan(m)}", m["summary"]], [m["arabic"]]),
            ("BIOGRAPHY", m["paragraphs"], []),
            ("WHAT STANDS OUT IN THIS READING", [f"• {h}" for h in m["hallmarks"]] + [notes["pageShowsOnlyPart"]], []),
            ("RECITED TODAY", [m["today"]], []),
            ("THE CHAIN TO THE PROPHET ﷺ", [m["companions"] + " " + _qiraat_sentence(master_id), chain, footer], [chain_arabic]),
            ("ITS TWO RIWAYAT", rows, [n["arabic"] for n in its]),
        ])
    for master_id in seven + three:
        m = masters[master_id]
        for n in (n for n in narrators if n["master"] == master_id):
            chain, chain_arabic = _qiraat_chain(master_id)
            sections = [
                ("", [f"THE NARRATOR · RIWAYAH OF {master_id.upper()}", f"{n['fullName']} ({n['arabic']})",
                      f"{n['city']} · {_lifespan(n)}", n["summary"]], [n["arabic"]]),
                ("BIOGRAPHY", n["paragraphs"], []),
            ]
            if n["tag"] in notes["shared"]:
                partner = next(x for x in narrators if x["tag"] in notes["shared"] and x["tag"] != n["tag"])
                sections.append((f"THE SAME TEXT AS {partner['name'].upper()}", [notes["sharedTextExplanation"]], []))
            sections += [
                ("WHAT STANDS OUT IN THIS RIWAYAH", [f"• {h}" for h in n["hallmarks"]] + [notes["pageShowsOnlyPart"]], []),
                ("THE CHAIN TO THE PROPHET ﷺ", [_qiraat_sentence(master_id, n["tag"]), chain, footer], [chain_arabic]),
                ("RECITED TODAY", [n["today"]], []),
                ("THE READING IT NARRATES", [f"{master_id} ({m['arabic']}), {m['city']} · {_years(m)}."], [m["arabic"]]),
            ]
            page(_page_id("RiwayahNarrator", n["key"]), n["name"], sections)
    return found


def page_hits(src: str, body: str):
    """The Riwayah Statistics page's own rows (PAGE_PAIR_RE, PAGE_TABLE_RE), as (position, "computed", line):
    its tables from `QiraatTextAnalysis` in the file, each row as the page draws it."""
    hits = []
    for m in PAGE_PAIR_RE.finditer(body):
        hits.append((m.start(1), "computed", f"{unquote(m.group(1))}: {unquote(m.group(2))}"))
    data = src[src.index("enum QiraatTextAnalysis"):src.index("struct QiraatTextAnalysisView")]
    words = int(re.search(r"static let hafsWords = ([\d_]+)", data).group(1).replace("_", ""))
    for m in PAGE_TABLE_RE.finditer(body):
        block = data[data.index(f"static let {m.group(1)}"):]
        block = block[:article_zones.closing(block, block.index("= [") + 2)]
        if m.group(1) == "countingTraditions":
            rows = [f"{unquote(n)} {c}: {unquote(who)}." for n, c, who in
                    re.findall(r"\(\s*(" + STR + r")\s*,\s*(\d+)\s*,\s*(" + STR + r")\s*\)", block, re.S)]
        else:
            rows = []
            for call in _calls(block, r"\.init"):
                a = _swift_args(call, {})
                if m.group(1) == "rows":
                    rows.append(f"{a['narrator']} {100 * a['alike'] / words:.2f}%: {a['imam']} · {a['ayahs']} ayahs · {a['words']} words; "
                                f"alike {a['alike']} · by rule {a['byRule']} · another form {a['otherForm']}.")
                else:
                    rows.append(f"{a['imam']} {float(a['percent']):.2f}%: {a['narrators']}; alike {a['alike']} · "
                                f"another form {a['otherForm']}.")
        if not rows:
            raise SystemExit(f"ERROR: could not read QiraatTextAnalysis.{m.group(1)}")
        hits += [(m.start(), "computed", row) for row in rows]
    return hits


def tajweed_body(src: str) -> str:
    """A tajweed file with every `String(localized: "...")` peeled to its literal, so the article
    regexes read it as they read the English-only article files."""
    return LOCALIZED_RE.sub(lambda m: m.group(1), src)


def _closing_bracket(text: str, start: int) -> int:
    """The index of the `]` closing the `[` at `start`, stepping over string literals."""
    depth, i = 0, start
    while i < len(text):
        c = text[i]
        if c == '"':
            m = re.compile(STR, re.S).match(text, i)
            i = m.end() if m else i + 1
            continue
        if c == "[":
            depth += 1
        elif c == "]":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(text)


def _reading(literal: str, note_literal) -> str:
    """One word of a card: its reading, and its note in brackets."""
    reading = unquote(literal)
    note = unquote(note_literal) if note_literal else ""
    return f"{reading} ({note})" if note else reading


def tajweed_hits(body: str):
    """The tajweed kit's cards on one page, as (position, "computed", sentence), and their Arabic as
    (position, "arabic", words)."""
    hits = []
    inside_cards = []
    for m in TAJWEED_CARD_RE.finditer(body):
        end = _closing_bracket(body, m.end() - 1)
        inside_cards.append((m.end(), end))
        words = [_reading(w.group(2), w.group(3)) for w in TAJWEED_WORD_RE.finditer(body, m.end(), end)]
        title = unquote(m.group(1)) if m.group(1) else ""
        note = unquote(m.group(2)) if m.group(2) else ""
        label = title if title and title not in TAJWEED_PLAIN_TITLES else ""
        if note:
            label = f"{label} ({note})" if label else note
        if words:
            joined = "; ".join(words)
            hits.append((m.start(), "computed", f"{label}: {joined}." if label else f"{joined}."))
        elif label:
            hits.append((m.start(), "computed", f"{label}."))
    for m in TAJWEED_WORD_RE.finditer(body):
        hits.append((m.start(), "arabic", unquote(m.group(1))))
        if not any(lo <= m.start() < hi for lo, hi in inside_cards):
            hits.append((m.start(), "computed", _reading(m.group(2), m.group(3)) + "."))
    for m in TAJWEED_LEAD_RE.finditer(body):
        hits.append((m.start(1), "text", m.group(1)))
    for m in TAJWEED_KEY_RE.finditer(body):
        hits.append((m.start(1), "text", m.group(1)))
    for m in TAJWEED_LINE_RE.finditer(body):
        hits.append((m.start(), "arabic", unquote(m.group(1))))
        title = unquote(m.group(2)) if m.group(2) else ""
        caption = unquote(m.group(3)) if m.group(3) else ""
        if caption:
            hits.append((m.start(), "computed",
                         f"{title}: {caption}" if title and title not in TAJWEED_PLAIN_TITLES else caption))
    for m in TAJWEED_FIX_RE.finditer(body):
        hits.append((m.start(1), "computed", f"Instead of {unquote(m.group(1))}, do this: {unquote(m.group(2))}"))
    for m in TAJWEED_STRIP_RE.finditer(body):
        title = unquote(m.group(1))
        if m.group(2):
            hits.append((m.start(1), "computed", f"{title}: {unquote(m.group(2))}"))
        elif title not in TAJWEED_PLAIN_STRIPS:
            hits.append((m.start(1), "computed", f"{title.rstrip(':')}."))
    for m in TAJWEED_CALLOUT_RE.finditer(body):
        paragraphs = " ".join(unquote(p) for p in re.findall(STR, m.group(1), re.S))
        hits.append((m.start(), "computed", f"{unquote(m.group(2))}. {paragraphs}"))
    for m in TAJWEED_SIDE_RE.finditer(body):
        hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}): {unquote(m.group(3))}"))
    return hits


_word_roots_cache = None


def word_roots():
    """ArticleWordRoots.swift's entries by key: {"word", "arabic", "root", "latin", "means", "language", "islam",
    "family": [(word, Arabic, meaning)]}."""
    global _word_roots_cache
    if _word_roots_cache is None:
        # Without its comments, which spell the call out as an example.
        src = re.sub(r"^\s*//[^\n]*", "", WORD_ROOTS.read_text(encoding="utf-8"), flags=re.M)
        found = {}
        for m in ROOT_ENTRY_RE.finditer(src):
            call = src[src.index("(", m.start()):article_zones.closing(src, src.index("(", m.start()))]
            key, *values = m.groups()
            entry = dict(zip(("word", "arabic", "root", "latin", "means", "language", "islam"), (unquote(v) for v in values)))
            entry["family"] = [tuple(unquote(x) for x in r) for r in ROOT_RELATIVE_RE.findall(call)]
            if key in found:
                raise SystemExit(f"ERROR: ArticleWordRoots.swift has two entries for {key!r}")
            found[key] = entry
        if len(found) < 20 or len(found) != len(re.findall(r"(?<![\w.])ArticleWordRoot\(\s*\"", src)):
            raise SystemExit(f"ERROR: read {len(found)} entries from ArticleWordRoots.swift, not every one it has")
        _word_roots_cache = found
    return _word_roots_cache


def word_root_text(key: str):
    """A word-origin card as (sentences, its Arabic). Fails the build on a key the table does not have (a dead
    card must never ship)."""
    entry = word_roots().get(key)
    if entry is None:
        raise SystemExit(f"ERROR: .root(\"{key}\"): ArticleWordRoots.swift has no such entry")
    text = (f"{entry['word']} ({entry['arabic']}) comes from the root {entry['root']} ({entry['latin']}): "
            f"{entry['means'].rstrip('.')}. In the language: {entry['language']} In Islam: {entry['islam']}")
    if entry["family"]:
        text += " From the same root: " + "; ".join(f"{w} ({a}), {m}" for w, a, m in entry["family"]) + "."
    return text, " ".join([entry["arabic"]] + [a for _, a, _ in entry["family"]])


def _labelled(call: str, label: str):
    """Where the argument `label:` of one call begins (just past the colon), outside its string literals, or -1."""
    m = re.search(r"(?:^|,)\s*" + label + r":\s*", _masked(call))
    return m.end() if m else -1


def table_text(call: str) -> list:
    """A table card's arguments as sentences: its title, then each row, the first cell naming it."""
    title = re.match(r"\s*(" + STR + r")", call, re.S)
    at_columns, at_rows, at_note = _labelled(call, "columns"), _labelled(call, "rows"), _labelled(call, "note")
    if not title or at_columns < 0 or at_rows < 0:
        raise SystemExit(f"ERROR: a table card without a title, columns and rows: {call[:80]!r}")
    columns = [unquote(x) for x in re.findall(STR, call[at_columns:_closing_bracket(call, at_columns) + 1], re.S)]
    block = call[at_rows:_closing_bracket(call, at_rows) + 1]
    rows, i = [], 1
    while True:
        start = block.find("[", i)
        if start == -1:
            break
        end = _closing_bracket(block, start)
        rows.append([unquote(x) for x in re.findall(STR, block[start:end + 1], re.S)])
        i = end + 1
    if not columns or not rows or any(len(r) != len(columns) for r in rows):
        raise SystemExit(f"ERROR: table {unquote(title.group(1))!r}: every row needs {len(columns)} cells")
    lines = [f"{unquote(title.group(1)).rstrip(':')}:"]
    for row in rows:
        rest = "; ".join(f"{columns[i]}: {cell}" for i, cell in enumerate(row) if i and cell)
        lines.append(f"{row[0]} ({rest})." if rest else f"{row[0]}.")
    if at_note >= 0:
        note = re.match(r"(" + STR + r")", call[at_note:], re.S)
        if note:
            lines.append(unquote(note.group(1)))
    return lines


def contents_title(heading: str) -> str:
    """A section heading as the contents show it: "NUMBER OF UNITS (RAKʿAH)" -> "Number of Units (Rakʿah)",
    "TAWḤĪD AR-RUBŪBIYYAH" -> "Tawḥīd ar-Rubūbiyyah"."""
    import transliteration_marks

    def capital(word):
        for i, c in enumerate(word):
            if c.isalpha() and c not in "ʿʾ":
                return word[:i] + c.upper() + word[i + 1:]
        return word

    def compound(word):
        # "self-effort" -> "Self-Effort", "word-by-word" -> "Word-by-Word".
        parts = word.split("-")
        return "-".join(p if i and p in CONTENTS_SMALL else capital(p) for i, p in enumerate(parts))

    words = heading.split()
    out = []
    for i, word in enumerate(words):
        low = word.lower()
        core = low.strip("()[]“”\"',.:;!?")
        prefix = ARTICLE_PREFIX_RE.match(core)
        if core in CONTENTS_UPPER:
            out.append(word.upper())
        elif i and i < len(words) - 1 and core in CONTENTS_SMALL and not out[-1].endswith((":", ".", "?")):
            out.append(low)
        elif prefix:
            # The Arabic article stays small inside a heading and its word takes the capital.
            at = low.index(core)
            out.append(low[:at] + (prefix.group(1) if i else prefix.group(1).capitalize()) + "-" + capital(low[at + prefix.end():]))
        else:
            out.append(compound(low))
    return transliteration_marks.mark(" ".join(out))


def view_block(case: str, args: str):
    """One card of a view-based page as the block that draws the same card (`ArticleTermCard(a)` -> `.term(a)`),
    or None for a card whose arguments are not all literals."""
    masked = _masked(args)
    if any(w not in VISUAL_WORDS for w in re.findall(r"(?<![\w.])[A-Za-z_]\w*", masked)):
        return None
    if case in ("gradeLadder", "countLadder", "scriptStages", "letterShapes", "qiraatJourney", "sevenAndSeven",
                "ahrufStair", "qiraatWithinAhruf", "sevenKinds", "qiraatMeaning"):
        return f".{case}"
    if case in ("facts", "figure", "holySite"):
        key = re.search(STR, args, re.S)
        return f".{case}({key.group(0)})" if key else None

    def relabel(old, new):
        nonlocal args, masked
        m = re.search(r"(?<![\w.])" + old + r":\s*", masked)
        if m:
            args = args[:m.start()] + new + args[m.end():]
            masked = _masked(args)

    if case == "checklist":
        relabel("systemImage", "icon: ")
    if case == "isnad":
        relabel("isnad", "")
    if case == "readings":
        # `QiraatReadingsCard(reference: "1:4", index: 0, rasm: "ملك")` is `.readings("1:4", 0, rasm: "ملك")`.
        relabel("reference", "")
        relabel("index", "")
    return f".{case}({args.strip()})"


# The rows a page draws besides its prose and its cards (Abu, 2026-11-30: "For the diagrams picker also show other
# links like for ten qiraat the ten chains is fire that and all other links and explore and YouTube videos should be
# shown. So I want everything shown that's not a huge wall of text"): video links, doors to other pages and
# screens, links to the web, pictures. A data-backed page's are its `.door` blocks (`ArticleBlock.showsInDiagrams`);
# a view-based page's are copied whole into its Diagrams version (`link_block`) when they name nothing of the
# page's own. Not counted as cards.
LINK_VIEW_RE = re.compile(r"(?<![\w.])(ArticleVideoLink|ArticleDoorRow|OpenScreenLink|NavigationLink|WebLink|Link|Image)\(")
DOOR_CASE_RE = re.compile(r"(?<![\w.])\.door\(")
# Words a copied row may hold that are not the page's own: Swift's, and the one name `ArticleCopiedRow` hands it.
LINK_SWIFT_WORDS = {"in", "if", "else", "true", "false", "nil", "let", "var", "some", "return", "appearance"}


def link_extent(body: str, m) -> int:
    """The end of the whole row a link call begins: the call, its trailing closures (`label:` too) and the
    modifiers chained after it, with the `#if` lines among the modifiers."""
    i = article_zones.closing(body, m.end() - 1)
    depth = 0
    while True:
        k = i + len(re.match(r"\s*", body[i:]).group(0))
        if body.startswith("{", k):
            i = article_zones.closing(body, k)
            continue
        label = re.match(r"(label|content):\s*\{", body[k:])
        if label:
            i = article_zones.closing(body, k + label.end() - 1)
            continue
        modifier = re.match(r"\.\w+", body[k:])
        if modifier:
            p = k + modifier.end()
            if body.startswith("(", p):
                p = article_zones.closing(body, p)
            q = p + len(re.match(r"[ \t]*", body[p:]).group(0))
            if body.startswith("{", q):
                p = article_zones.closing(body, q)
            i = p
            continue
        directive = re.match(r"#(if|elseif|else|endif)\b[^\n]*", body[k:])
        if directive:
            word = directive.group(1)
            after = k + directive.end()
            following = body[after + len(re.match(r"\s*", body[after:]).group(0)):]
            if word == "if" and following.startswith("."):
                depth += 1
            elif word in ("else", "elseif") and depth:
                pass
            elif word == "endif" and depth:
                depth -= 1
            else:
                break
            i = after
            continue
        break
    if depth:
        return -1
    return i


def link_conditions(body: str, start: int):
    """The `#if` conditions a row at `start` stands under, as the lines that open them in the generated file
    (whose own `#if os(iOS)` is every row's), or None for a row the iPhone never draws."""
    stack = []
    for line in body[:start].split("\n"):
        word = line.strip()
        if word.startswith("#if "):
            stack.append([word[4:].strip(), False])
        elif word.startswith("#elseif"):
            if stack:
                stack[-1] = ["?", False]
        elif word == "#else" and stack:
            stack[-1][1] = True
        elif word.startswith("#endif") and stack:
            stack.pop()
    lines = []
    for condition, negated in stack:
        if condition == "?":
            return None
        ios = condition.replace(" ", "") in ("os(iOS)",)
        watch = "os(watchOS)" in condition.replace(" ", "")
        if (ios and negated) or (watch and not negated) or condition.replace(" ", "") == "!os(iOS)":
            return None
        if ios or watch:
            continue
        lines.append(f"#if !({condition})" if negated else f"#if {condition}")
    return lines


FOREACH_RE = re.compile(r"(?<![\w.])ForEach\(")
_masked_bodies = {}


def under_condition(body: str, pos: int) -> bool:
    """Whether the row at `pos` stands inside an `if` (or `else`, `switch`, `guard`) of the page's: copied without
    it, the row would show where the page does not draw it (the Tajweed course row only when its lessons ship)."""
    masked = _masked_bodies.get(id(body))
    if masked is None or len(masked) != len(body):
        masked = _masked_bodies[id(body)] = _masked(body)
    depth, i = 0, pos - 1
    while i >= 0:
        c = masked[i]
        if c == "}":
            depth += 1
        elif c == "{":
            if depth == 0:
                line = masked[masked.rfind("\n", 0, i) + 1:i]
                return re.search(r"(?:^|[\s}])(?:if|else|switch|guard|case)\b", line) is not None
            depth -= 1
        i -= 1
    return False


def free_names(code: str) -> set:
    """The names `code` uses that are neither Swift's, a member (`.id`), a type nor an argument label: a page's own
    values and helpers, which a generated list cannot reach. Read in string interpolations too."""
    masked = _masked(code)
    plain = "\n".join(l for l in masked.split("\n") if not l.strip().startswith("#"))
    plain += "\n" + "\n".join(re.findall(r"\\\((.*?)\)", code))
    return {w.group(1) for w in re.finditer(r"(?<![\w.#\\])([a-z_]\w*)\b(?!\s*:)", plain)} - LINK_SWIFT_WORDS


def foreach_block(body: str, m, bound=()):
    """(end, Swift expression of [ArticleBlock]) for a `ForEach` of links at `m` (the Qiraat page's imams and
    narrators): one `.row` a link, as the loop runs. The expression is None when the loop draws anything but
    one link (or another such loop), or names something of the page's own."""
    close = article_zones.closing(body, m.end() - 1)
    collection = body[m.end():close - 1].strip()
    k = close + len(re.match(r"\s*", body[close:]).group(0))
    if not body.startswith("{", k):
        return -1, None
    end = article_zones.closing(body, k)
    inner = body[k + 1:end - 1]
    param = re.match(r"\s*(\w+)\s+in\b", inner)
    if not param or "$" in collection or free_names(collection) - set(bound):
        return end, None
    name = param.group(1)
    rest = inner[param.end():].strip()
    nested = FOREACH_RE.match(rest)
    if nested:
        sub_end, sub = foreach_block(rest, nested, bound + (name,))
        if sub is None or rest[sub_end:].strip():
            return end, None
        return end, f"({collection}).flatMap {{ {name} in\n    {sub}\n}}"
    link = LINK_VIEW_RE.match(rest)
    if not link or link.group(1) in ("Image", "ArticleDoorRow"):
        return end, None
    link_end = link_extent(rest, link)
    if link_end < 0 or rest[link_end:].strip():
        return end, None
    code = rest[:link_end]
    if "$" in _masked(code) or free_names(code) - set(bound) - {name}:
        return end, None
    lines = code.split("\n")
    indent = min((len(l) - len(l.lstrip()) for l in lines[1:] if l.strip()), default=0)
    lines = [lines[0]] + [l[indent:] if l.strip() else "" for l in lines[1:]]
    return end, (f"({collection}).map {{ {name} in\n    ArticleBlock.row {{\n        AnyView(ArticleCopiedRow {{ appearance in\n"
                 + "\n".join("            " + l if l else "" for l in lines) + "\n        })\n    }\n}")


def link_block(body: str, m):
    """(end, block) for the link row at `m`: `.door(...)` for an `ArticleDoorRow`, else `.row { ... }` holding the
    page's own code. The block is None for a row that names something of the page's own (a loop's value, a
    helper of the page), which a generated list cannot reach; the end is -1 for one that is not a row."""
    name = m.group(1)
    after = body[m.end():m.end() + 40]
    if name == "NavigationLink" and not after.lstrip().startswith("destination:"):
        return -1, None
    if name in ("Link", "WebLink") and not after.lstrip().startswith("destination:"):
        return -1, None
    end = link_extent(body, m)
    if end < 0:
        return -1, None
    code = body[m.start():end]
    if name == "Image" and ".focusableImage(" not in code:
        return -1, None
    if "$" in _masked(code) or free_names(code) or under_condition(body, m.start()):
        return end, None
    conditions = link_conditions(body, m.start())
    if conditions is None:
        return end, None
    if name == "ArticleDoorRow":
        door = re.match(r"ArticleDoorRow\(\s*door:\s*(.*)\)\s*$", code, re.S)
        if door and not conditions:
            return end, f".door({door.group(1).strip()})"
    lines = code.split("\n")
    indent = min((len(l) - len(l.lstrip()) for l in lines[1:] if l.strip()), default=0)
    lines = [lines[0]] + [l[indent:] if l.strip() else "" for l in lines[1:]]
    inner = conditions + lines + ["#endif"] * len(conditions)
    # The type spelled out: a section of twenty-five implied `.row { }` took the type checker past its limit.
    return end, "ArticleBlock.row {\n    AnyView(ArticleCopiedRow { appearance in\n" + "\n".join("        " + l if l else "" for l in inner) + "\n    })\n}"


def articles():
    found = []
    for path in SOURCES + TAJWEED_SOURCES + PAGE_SOURCES:
        found += file_articles(path, tajweed=path not in SOURCES)
    return found + qiraat_profile_articles()


def file_articles(path, tajweed=False):
    """The articles of one source file, each {"id", "title", "sections"}; an article written twice also
    carries "_minutes" (short, long) and "_words" (short, long) for the tools (popped before the pack).
    `tajweed`: a file of interface text (TAJWEED_SOURCES, PAGE_SOURCES), read peeled of `String(localized:)`."""
    import transliteration_marks
    found = []
    if True:
        src = tajweed_body(path.read_text()) if tajweed else path.read_text()
        bounds = [(m.group(1), m.start()) for m in STRUCT_RE.finditer(src)]
        bounds.append(("", len(src)))
        for (name, start), (_, end) in zip(bounds, bounds[1:]):
            if name in SKIP_VIEWS:
                continue
            body = src[start:end]
            title = TITLE_RE.search(body)
            if not title:
                continue  # no navigation title: not a page the reader can land on
            # One ordered pass so section headings, prose and quotes keep the screen's order.
            hits = []
            for regex, kind in ((SECTION_RE, "heading"), (QUOTE_RE, "quote"), (TEXT_RE, "text")):
                for m in regex.finditer(body):
                    hits.append((m.start(1), kind, m.group(1)))
            for m in QURAN_RE.finditer(body):
                words = (int(m.group(2)), int(m.group(3))) if m.group(2) else None
                hits.append((m.start(1), "ayah", (m.group(1), words)))
                hits.append((m.start(1), "arabic", quran_arabic(unquote(m.group(1)))))
            for m in HADITH_RE.finditer(body):
                args = parse_hadith(m.group(1), m.group(2), m.group(3))
                if args["transliteration"]:
                    # A dua row's transliteration, above its translation ("computed" sorts before "hadith").
                    hits.append((m.start(1), "computed", args["transliteration"]))
                hits.append((m.start(1), "hadith", (m.group(1), args)))
                hits.append((m.start(1), "arabic", hadith_arabic(args)))
            for m in QUOTE_ARABIC_RE.finditer(body):
                hits.append((m.start(), "arabic", unquote(m.group(1))))
            for m in LINEAGE_RE.finditer(body):
                names = [unquote(n) for n in re.findall(STR, m.group(2))]
                sentence = f"{unquote(m.group(1))}: transmitted from {', '.join(names)}."
                if m.group(3):
                    sentence += f" {unquote(m.group(3))}."
                hits.append((m.start(1), "computed", sentence))
            # The design kit's cards (see the regexes above).
            for m in CALLOUT_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(2))}. {unquote(m.group(1))}"))
            for m in TERM_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}): {unquote(m.group(3))}"))
            for m in STAT_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} {unquote(m.group(2))}."))
            for m in CHAIN_CAPTION_RE.finditer(body):
                hits.append((m.start(), "computed", f"{unquote(m.group(1))}:"))
            for m in CHAIN_LINK_RE.finditer(body):
                detail = f", {unquote(m.group(2))}" if m.group(2) and unquote(m.group(2)) else ""
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}{detail}."))
            for m in ISNAD_RE.finditer(body):
                hits.append((m.start(1), "computed", unquote(m.group(1))))
                diagram = isnad_text(m.group(2))
                if diagram:
                    hits.append((m.start(1), "computed", diagram[0]))
                    hits.append((m.start(1), "arabic", diagram[1]))
            for m in CHECKLIST_RE.finditer(body):
                items = [unquote(item) for item in re.findall(STR, m.group(1))]
                hits.append((m.start(), "computed", f"{unquote(m.group(2)).rstrip(':')}: " + " ".join(items)))
            for m in SIDE_RE.finditer(body):
                arabic = f" ({unquote(m.group(2))})" if m.group(2) else ""
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}{arabic}: {unquote(m.group(3))}"))
            for m in SCHOLAR_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}), {unquote(m.group(3))}: {unquote(m.group(4))}"))
            for m in BOOK_RE.finditer(body):
                by = f", by {unquote(m.group(4))}" if m.group(4) else ""
                note = f": {unquote(m.group(5))}" if m.group(5) else "."
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}), “{unquote(m.group(3))}”{by}{note}"))
            for m in SHELF_TITLE_RE.finditer(body):
                # A titled shelf ("THE FOUR IMAMS’ BOOKS"): the title reads before its books.
                hits.append((m.start(), "computed", unquote(m.group(1)).capitalize() + ":"))
            for m in READINGS_RE.finditer(body):
                text, arabic = readings_text(int(m.group(1)), int(m.group(2)), int(m.group(3)), m.group(4))
                hits.append((m.start(), "computed", text))
                hits.append((m.start(), "arabic", arabic))
            # The rows pages draw with views of their own (see IMAM_RE and the regexes after it).
            for m in IMAM_RE.finditer(body):
                number, imam, arabic, meta, description = m.groups()
                hits.append((m.start(1), "computed", f"{number}. {unquote(imam)}, {unquote(arabic)}. {unquote(meta)}: {unquote(description)}"))
            for m in PROPHET_ROW_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}): {unquote(m.group(3))}."))
            loop = ROWS_LOOP_RE.search(body)
            for m in MUQATTAAT_ROW_RE.finditer(body):
                number, surah, order, letters, arabic, complete = m.groups()
                at = loop.start() if loop else m.start()
                hits.append((at, "computed", f"{number}. {unquote(surah)} (Surah {order}): {unquote(letters)}. Complete ayah: {unquote(complete)}."))
                hits.append((at, "arabic", unquote(arabic)))
            for m in JUZ_LOOP_RE.finditer(body):
                names = juz_names()
                hits.append((m.start(), "computed", "The thirty Juz by name: " + "; ".join(f"{n}. {t}" for n, t, _ in names) + "."))
                hits.append((m.start(), "arabic", " ".join(a for _, _, a in names)))
            for m in QIRAAT_ROWS_RE.finditer(body):
                rows, arabic = qiraat_rows(m.group(1), riwayaat=bool(m.group(2)))
                for row in rows:
                    hits.append((m.start(), "computed", row))
                hits.append((m.start(), "arabic", arabic))
            for m in VIDEO_RE.finditer(body):
                channel = unquote(m.group(2)) if m.group(2) else "Arabic 101"
                where = f"{channel}, on YouTube" if channel else "YouTube"
                hits.append((m.start(1), "computed", f"Video: {unquote(m.group(1))} ({where})."))
            pictures = set()  # two pictures of one title (the two Makhaarij charts) read once
            for m in FOCUS_IMAGE_RE.finditer(body):
                subtitle = f": {unquote(m.group(2))}" if m.group(2) else ""
                line = f"Image: {unquote(m.group(1))}{subtitle}."
                if line not in pictures:
                    pictures.add(line)
                    hits.append((m.start(1), "computed", line))
            for m in LADDER_RE.finditer(body):
                hits.append((m.start(), "computed", grade_ladder_text()))
            for m in COUNT_LADDER_RE.finditer(body):
                hits.append((m.start(), "computed", count_ladder_text()))
            for m in SCRIPT_STAGES_RE.finditer(body):
                text, arabic = script_history_texts()[:2]
                hits.append((m.start(), "computed", text))
                hits.append((m.start(), "arabic", arabic))
            for m in LETTER_SHAPES_RE.finditer(body):
                text, arabic = script_history_texts()[2:]
                hits.append((m.start(), "computed", text))
                hits.append((m.start(), "arabic", arabic))
            for m in SPELLING_CARD_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}:"))
            for m in SPELLING_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({unquote(m.group(2))}): {unquote(m.group(3))}."))
            for m in BAR_CHART_RE.finditer(body):
                # The chart's own legend reads with its title, and its footnote after its last bar.
                legend, footnote = bar_chart_notes()
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))} ({legend}):"))
                hits.append((article_zones.closing(body, body.index("(", m.start())) - 1, "computed", footnote))
            for m in BAR_RE.finditer(body):
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}: {m.group(2)} filled dots, {m.group(3)} hollow rings."))
            for m in TRAITS_TABLE_RE.finditer(body):
                hits.append((m.start(), "computed", riwayah_traits_text()))
            # A prophet's facts card and the ayahs that name him (2026-11-24), generated by
            # build_prophet_facts.py: the same words the cards show. The view-based Pillars pages draw
            # each as a section of its own, so those carry their heading too.
            for m in PROPHET_BLOCK_RE.finditer(body):
                kind, key = m.group(1) or m.group(3), m.group(2) or m.group(4)
                if m.group(3):
                    heading = "AT A GLANCE" if kind == "Facts" else "NAMED IN THE QURAN"
                    hits.append((m.start(), "heading", '"' + heading + '"'))
                text = prophet_facts.facts_text(key, PROPHET_MENTIONS) if kind.lower() == "facts" else prophet_facts.mentions_text(key, PROPHET_MENTIONS)
                hits.append((m.start() + 1, "computed", text))
            # The diagrams of 2026-11-29 (see ROOT_RE and the regexes after it).
            for m in ROOT_RE.finditer(body):
                text, arabic = word_root_text(m.group(1))
                hits.append((m.start() + 1, "computed", text))
                hits.append((m.start() + 1, "arabic", arabic))
            for m in TABLE_RE.finditer(body):
                call = body[m.end():article_zones.closing(body, m.end() - 1) - 1]
                for line in table_text(call):
                    hits.append((m.start() + 1, "computed", line))
            for m in TREE_RE.finditer(body):
                arabic = f" ({unquote(m.group(2))})" if m.group(2) else ""
                note = f" {unquote(m.group(3))}" if m.group(3) else ""
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}{arabic}:{note}"))
            for m in BRANCH_RE.finditer(body):
                arabic = f" ({unquote(m.group(2))})" if m.group(2) else ""
                note = f": {unquote(m.group(3))}" if m.group(3) and unquote(m.group(3)) else ""
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}{arabic}{note}".rstrip(".") + "."))
            for m in TIMELINE_RE.finditer(body):
                call = body[m.end():article_zones.closing(body, m.end() - 1) - 1]
                at_title = _labelled(call, "title")
                card_title = re.match(r"(" + STR + r")", call[at_title:], re.S) if at_title >= 0 else None
                if card_title:
                    hits.append((m.start() + 1, "computed", f"{unquote(card_title.group(1)).rstrip(':')}:"))
            for m in MOMENT_RE.finditer(body):
                detail = f" {unquote(m.group(3))}" if m.group(3) and unquote(m.group(3)) else ""
                hits.append((m.start(1), "computed", f"{unquote(m.group(1))}: {unquote(m.group(2)).rstrip('.')}.{detail}"))
            if tajweed:
                hits += tajweed_hits(body)
            else:
                # The page's diagrams and key terms, for its contents, its count and its Diagrams version: each
                # card where it stands, as the block that draws it (a view-based page's) or by its case alone.
                for m in VISUAL_VIEW_RE.finditer(body):
                    case = VISUAL_VIEWS[m.group(1)]
                    args = body[m.end():article_zones.closing(body, m.end() - 1) - 1]
                    hits.append((m.start(), "visual", (case, view_block(case, args), True)))
                for m in VISUAL_CASE_RE.finditer(body):
                    hits.append((m.start(), "visual", (m.group(1), None, False)))
                for m in LEAD_RE.finditer(body):
                    hits.append((m.start(), "visual", ("lead", f".lead({m.group(1)})", True)))
                # Its links (`link_block`): a row inside another row (a picture in a door's label) goes with it,
                # and a loop of links (`foreach_block`) is spliced in as it runs, a row a link.
                taken_until, loops = -1, []
                for m in FOREACH_RE.finditer(body):
                    if m.start() < taken_until:
                        continue
                    end, splice = foreach_block(body, m)
                    if splice is not None and link_conditions(body, m.start()) == [] and not under_condition(body, m.start()):
                        taken_until = end
                        loops.append((m.start(), end))
                        hits.append((m.start(), "visual", ("link", "@splice " + splice, True)))
                taken_until = -1
                for m in LINK_VIEW_RE.finditer(body):
                    if m.start() < taken_until or any(start <= m.start() < end for start, end in loops):
                        continue
                    end, block = link_block(body, m)
                    if end < 0:
                        continue
                    taken_until = end
                    hits.append((m.start(), "visual", ("link", block, True)))
                for m in DOOR_CASE_RE.finditer(body):
                    hits.append((m.start(), "visual", ("link", None, False)))
            if path in PAGE_SOURCES:
                hits += page_hits(src, body)
            # A picture's words reach the page through the catalog, which marks them; here they are joined into
            # sentences no catalog key matches, so they are marked as they are joined. (The interface-text pages
            # are marked line by line in `mark_interface_text`, which keeps their keys.)
            if not tajweed:
                hits = [(at, kind, transliteration_marks.mark(line) if kind == "computed" else line)
                        for at, kind, line in hits]
            # A section header IS a Text(...), so it matches twice - keep the heading, drop the twin.
            headings = {pos for pos, kind, _ in hits if kind == "heading"}
            hits = [h for h in hits if not (h[1] == "text" and h[0] in headings)]
            hits.sort(key=lambda h: (h[0], h[1]))
            # The two versions (article_zones.py). The pack carries the LONG version: what both show, and
            # what only the long one shows as parts of their own (`"only": "long"`), so a search hit there
            # opens the page in full. What only the short version shows is a retelling of the long one and
            # is left out of the pack; it is only counted, for the short version's reading time.
            marks = article_zones.zones(body)
            words = {"short": 0, "long": 0}
            sections, heading, parts = [], None, {}
            # The page's contents: every heading a jump can land on (an `ArticleHeader`, a data section), with
            # the versions that show it and whether it holds a diagram. And its cards, under their headings.
            anchored = {m.start(1) for m in SECTION_RE.finditer(body)
                        if "ArticleHeader(" in m.group(0) or m.group(0).startswith("ArticleSection(")}
            contents, listed, cards, card_count = {}, None, [], 0

            def part(only):
                nonlocal heading, parts
                if heading is None:
                    heading = ""
                if only not in parts:
                    parts[only] = {"heading": heading, "text": [], "arabic": [], "only": only}
                    sections.append(parts[only])
                return parts[only]

            for pos, kind, literal in hits:
                only = article_zones.zone_at(marks, pos)
                if kind == "visual":
                    case, block, is_view = literal
                    # A view-based page's card that cannot be carried as a block is not in its Diagrams version.
                    if only != "short" and heading is not None and not (is_view and block is None):
                        if case == "link":
                            # A link shows in the Diagrams version (and lists its section there) without
                            # being counted among the cards.
                            if listed is not None:
                                listed["visual"] = True
                        elif case != "lead":
                            card_count += 1
                            if listed is not None:
                                listed["visual"] = True
                        elif heading != "SUMMARY" or any(c[1] == "lead" for c in cards):
                            continue  # the one lead card is SUMMARY's
                        cards.append((heading, case, block))
                    continue
                if kind == "heading" and pos in anchored:
                    listed = contents.setdefault(unquote(literal), {"zones": set(), "long": False, "short": False, "visual": False})
                    listed["zones"].add(only)
                elif kind == "heading":
                    listed = None
                elif kind != "arabic" and listed is not None:
                    listed["long" if only != "short" else "short"] = True
                    if only is None:
                        listed["short"] = True
                if kind == "arabic":
                    if literal and only != "short":
                        part(only)["arabic"].append(literal)
                    continue
                if kind == "ayah":
                    literal, ayah_words = literal
                    value = quran_quote(unquote(literal), ayah_words)
                elif kind == "hadith":
                    literal, args = literal
                    value = hadith_quote(args)
                elif kind == "computed":
                    value, literal = literal, ""
                else:
                    value = unquote(literal)
                if not value or "\\(" in literal:
                    continue
                if kind == "heading":
                    if only == "short":
                        continue
                    heading, parts = value, {}
                    part(only)
                    continue
                count = len(value.split())
                if only != "short":
                    words["long"] += count
                if only != "long":
                    words["short"] += count
                if only == "short":
                    continue
                part(only)["text"].append(value)
            title_text = unquote(title.group(1))
            body_sections = [
                {"heading": s["heading"], "text": "\n".join(s["text"]),
                 **({"arabic": "\n".join(s["arabic"])} if s["arabic"] else {}),
                 **({"only": s["only"]} if s["only"] else {})}
                for s in sections
                if s["text"] and s["heading"] != title_text
            ]
            if not body_sections:
                continue
            article = {"id": name, "title": title_text, "sections": body_sections}
            article["_title"] = title.group(1)        # as the page writes it: it may be a key of the catalog
            if marks:
                article["_minutes"] = tuple(max(1, round(words[v] / READING_SPEED)) for v in ("short", "long"))
                article["_words"] = (words["short"], words["long"])
            if not tajweed and path in SOURCES:
                rows = []
                for text, entry in contents.items():
                    if text == title_text:
                        continue
                    filled = entry["long"] or entry["short"]
                    in_long = any(z != "short" for z in entry["zones"]) and (entry["long"] or not filled)
                    in_short = any(z != "long" for z in entry["zones"]) and (entry["short"] or not filled)
                    flags = ("L" if in_long else "") + ("S" if in_short else "") + ("V" if entry["visual"] else "")
                    if flags:
                        rows.append((flags, text, contents_title(text)))
                article["_contents"] = rows
                article["_visuals"] = card_count
                # A page that draws its sections from data leaves its prose out itself; a page of views is
                # swapped for this list, so its count is the list's.
                if "ArticleSectionsView(" not in body:
                    drawn = [c for c in cards if c[2] is not None]
                    article["_visuals"] = sum(1 for c in drawn if c[1] not in ("lead", "link"))
                    if article["_visuals"]:
                        article["_cards"] = drawn
            found.append(article)
    return found


def write_lengths(items) -> None:
    """ArticleLengths.swift: the reading time of each version of every article written twice, every article's
    contents and its count of diagrams; and ArticleVisuals.swift, the view-based pages' cards."""
    LENGTHS_OUT.write_text(lengths_text(items))
    VISUALS_OUT.write_text(visuals_text(items))


def swift_literal(text: str) -> str:
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def visuals_text(items) -> str:
    """What ArticleVisuals.swift holds for `items`: each view-based page's lead card and its diagrams and key
    terms, as the blocks that draw them, under the headings they stand under in the full article."""
    pages = [a for a in sorted(items, key=lambda a: a["id"]) if a.get("_cards")]
    names = {a["id"]: a["id"][0].lower() + a["id"][1:] for a in pages}
    out = ["// Generated by Scripts/build_islam_corpus.py from the view-based articles' cards (ArticleDiagrams.swift). Do not edit.",
           "", "#if os(iOS)", "import SwiftUI", "",
           "/// The Diagrams version of each view-based article: its lead card, its diagrams and key terms, and its",
           "/// links, videos and pictures, under the headings they stand under in the full article (`ArticleVisualsPage`).",
           "enum ArticleVisuals {",
           "    static func sections(for article: String) -> [ArticleSection]? {",
           "        switch article {"]
    out += [f'        case "{a["id"]}": return {names[a["id"]]}' for a in pages]
    out += ["        default: return nil", "        }", "    }", "",
            "    /// Each of those pages' navigation titles as the page writes it, a key of the catalog or the title itself:",
            "    /// the list that stands in for the page draws it with `englishDisplay`.",
            "    static let titles: [String: String] = ["]
    out += [f'        "{a["id"]}": {a["_title"]},' for a in pages]
    out += ["    ]"]
    for a in pages:
        out += ["", f"    private static let {names[a['id']]}: [ArticleSection] = ["]
        order = []
        for heading, _, _ in a["_cards"]:
            if heading not in order:
                order.append(heading)
        def write(block, pad):
            lines = block.split("\n")
            # A card written over several lines keeps its own shape, set in from here.
            indent = min((len(l) - len(l.lstrip()) for l in lines[1:] if l.strip()), default=0)
            out.append(pad + lines[0])
            out.extend(pad + l[indent:] if l.strip() else "" for l in lines[1:])

        for heading in order:
            blocks = [block for h, _, block in a["_cards"] if h == heading]
            if not any(b.startswith("@splice ") for b in blocks):
                out.append(f"        ArticleSection({swift_literal(heading)}, [")
                for block in blocks:
                    write(block, "            ")
                    out[-1] += ","
                out.append("        ]),")
                continue
            # A loop of links runs as the page does (`ArticleVisuals.blocks`): the blocks around it in lists.
            out.append(f"        ArticleSection({swift_literal(heading)}, ArticleVisuals.blocks(")
            parts, group = [], []
            for block in blocks:
                if block.startswith("@splice "):
                    if group:
                        parts.append(group)
                    parts.append(block[len("@splice "):])
                    group = []
                else:
                    group.append(block)
            if group:
                parts.append(group)
            for n, part in enumerate(parts):
                if isinstance(part, list):
                    out.append("            [")
                    for block in part:
                        write(block, "                ")
                        out[-1] += ","
                    out.append("            ]")
                else:
                    write(part, "            ")
                if n < len(parts) - 1:
                    out[-1] += ","
            out.append("        )),")
        out.append("    ]")
    out += ["}", "#endif", ""]
    return "\n".join(out)


def lengths_text(items) -> str:
    """What ArticleLengths.swift holds for `items` (verify_islam_corpus.py compares it with the file)."""
    rows = [f'        "{a["id"]}": Minutes(short: {a["_minutes"][0]}, long: {a["_minutes"][1]}),'
            for a in sorted(items, key=lambda a: a["id"]) if "_minutes" in a]
    table = "[\n" + "\n".join(rows) + "\n    ]" if rows else "[:]"
    listed = sorted((a for a in items if a.get("_contents")), key=lambda a: a["id"])
    contents = [f'        "{a["id"]}": ' + swift_literal("\n".join("|".join(row) for row in a["_contents"])) + ","
                for a in listed]
    contents_table = "[\n" + "\n".join(contents) + "\n    ]" if contents else "[:]"
    counts = [f'        "{a["id"]}": {a["_visuals"]},' for a in sorted(items, key=lambda a: a["id"]) if a.get("_visuals")]
    counts_table = "[\n" + "\n".join(counts) + "\n    ]" if counts else "[:]"
    return (
        "// Generated by Scripts/build_islam_corpus.py from the articles' marks (ArticleLength.swift). Do not edit.\n\n"
        "enum ArticleLengths {\n"
        "    /// Minutes each version takes to read.\n"
        "    struct Minutes: Equatable, Sendable {\n"
        "        let short: Int\n"
        "        let long: Int\n"
        "    }\n\n"
        "    /// The articles written twice, by catalog id: the pages that draw the switch.\n"
        f"    static let minutes: [String: Minutes] = {table}\n\n"
        "    /// Each article's sections in the page's order, one a line, \"LSV|HEADING|Title\": the versions that\n"
        "    /// show it (Long, Short), whether it holds a diagram or a key term (V), the heading a jump lands on,\n"
        "    /// and the heading as the contents show it (`ArticleContents`).\n"
        f"    static let contents: [String: String] = {contents_table}\n\n"
        "    /// How many diagrams and key terms each article has: the cards its Diagrams version shows.\n"
        f"    static let visuals: [String: Int] = {counts_table}\n"
        "}\n")


def write_figure_homes():
    """iPhone/Islam/Figures/FigureHomes.swift: the pages each figure of `ArticleFigures` stands in, read off
    the sources, so the Atlas (every place on every article's map) can say which pages a place is on. A page
    is an article's view, or a prophecy, a prophet's miracle, a miracle of the Quran or a sunnah by `PicturePage`'s ids."""
    named = re.compile(r'(?:\.figure|ArticleFigureCard)\("(\w+)"\)')
    homes = {}
    for path in sorted((ROOT / "iPhone/Islam").rglob("*.swift")):
        if path.parent.name == "Figures" or path.name == "ArticleVisuals.swift":
            continue
        prefix = {"PropheciesContent.swift": "Prophecy-", "ProphetMiraclesContent.swift": "ProphetMiracle-",
                  "MiracleCards.swift": "Miracle-", "SunnahContent.swift": ""}.get(path.name)
        page = None
        for line in path.read_text(encoding="utf-8").split("\n"):
            if prefix == "Miracle-":
                # Several articles to a line, each with its own list.
                for slug, blocks in re.findall(r'"([a-z0-9_-]+)": \[(.*?)\]', line):
                    for key in named.findall(blocks):
                        if prefix + slug not in homes.setdefault(key, []):
                            homes[key].append(prefix + slug)
                continue
            elif prefix is not None:
                start = re.match(r'\s*\.init\(id: "([^"]+)"', line)
            else:
                start = re.match(r"struct (\w+): View", line)
            if start:
                page = (prefix or "") + start.group(1)
            for key in named.findall(line):
                if page and page not in homes.setdefault(key, []):
                    homes[key].append(page)
    rows = "".join(f'        "{key}": [{", ".join(chr(34) + p + chr(34) for p in homes[key])}],\n' for key in sorted(homes))
    out = ROOT / "iPhone/Islam/Figures/FigureHomes.swift"
    out.write_text("// Generated by Scripts/build_islam_corpus.py from the articles' sources. Do not edit.\n\n#if os(iOS)\n"
                   "/// The pages each figure stands in, by `PicturePage`'s ids: what a place on the Atlas opens.\n"
                   "enum FigureHomes {\n    static let pages: [String: [String]] = [\n" + rows + "    ]\n}\n#endif\n", encoding="utf-8")
    print(f"{out.relative_to(ROOT)}: {len(homes)} figures in {len({p for v in homes.values() for p in v})} pages")


def mark_interface_text(items):
    """The pages written as interface text (TAJWEED_SOURCES, PAGE_SOURCES, the qiraat profiles) keep plain
    catalog keys in their source and show the catalog's English, which carries the transliteration's marks. The
    pack holds what the page shows, and beside it the keys (`titleKey`, `headingKey`, `textKey`) that
    `IslamArticle.translatedForSearch` looks the page up by in the other languages."""
    import transliteration_marks as marks
    catalog = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    english = {}
    for key, entry in catalog.items():
        value = entry.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value")
        if value:
            english.setdefault(key.replace("\u2019", "'"), value)
    interface = {a["id"] for path in TAJWEED_SOURCES + PAGE_SOURCES for a in file_articles(path, tajweed=True)}
    interface |= {a["id"] for a in qiraat_profile_articles()}

    def shown(line, own):
        value = english.get(line.replace("\u2019", "'"))
        return value if value is not None else marks.mark(line) if own else line

    changed = 0
    for article in items:
        own = article["id"] in interface
        title = shown(article["title"], own)
        if title != article["title"]:
            if own:
                article["titleKey"] = article["title"]
            article["title"] = title
        for section in article["sections"]:
            heading = shown(section["heading"], own) if section["heading"] else ""
            text = "\n".join(shown(line, own).replace("\u2019", "'") for line in section["text"].split("\n"))
            for name, value in (("heading", heading), ("text", text)):
                if value != section[name]:
                    changed += 1
                    if own:
                        section[name + "Key"] = section[name]
                    section[name] = value
    print(f"{changed} headings and texts read as the pages show them, {len(interface)} pages of interface text")


def main():
    write_figure_homes()
    if "--homes" in sys.argv:
        return
    items = articles()
    if "--print" in sys.argv:
        for a in items:
            chars = sum(len(s["text"]) for s in a["sections"])
            print(f'{a["id"]:28s} {a["title"][:42]:44s} {len(a["sections"])} sections, {chars} chars')
        print(f"\n{len(items)} articles, {sum(sum(len(s['text']) for s in a['sections']) for a in items)} chars")
        return
    write_lengths(items)
    for a in items:
        for key in ("_minutes", "_words", "_contents", "_visuals", "_cards", "_title"):
            a.pop(key, None)
    mark_interface_text(items)
    payload = json.dumps({"version": 1, "articles": items}, ensure_ascii=False).encode()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    # Raw deflate, no zlib header: what `compression_decode_buffer(COMPRESSION_ZLIB)` reads.
    packer = zlib.compressobj(9, zlib.DEFLATED, -zlib.MAX_WBITS)
    OUT.write_bytes(packer.compress(payload) + packer.flush())
    print(f"{OUT.relative_to(ROOT)}: {len(items)} articles, {len(payload)} -> {OUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
