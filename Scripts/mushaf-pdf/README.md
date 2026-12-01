# Hafs printed-mushaf facsimile

`Resources/Mushaf PDFs/01-asim-hafs.pdf.xz` is generated here, not downloaded. Every ornate Hafs
mushaf PDF available online stores its text as outlines (the Complex's own 1441 AH Illustrator
pages, the "True PDF" Madinah editions), which packs to 80 MB or more; the one font-based source,
the Islamweb volume, is set on an 11-line page with Islamweb's own chrome. So the app typesets its
own: the app's KFGQPC text in the app's Uthmani face, on the Madinah Mushaf's 15-line page layout,
inside a vector teal-and-gold frame. Packed: 1.3 MB.

- `fetch_lines.py <dir>`: pulls each page's words with their printed line numbers from the public
  Quran.com API (the Madinah 1421 AH layout, the same page and line division as the KFGQPC print).
- `build_layout.py <dir> Quran.json layout.json`: turns that into 15 lines per page (ayah lines,
  surah banners, basmalahs; a banner that opens the next page's text sits on the previous page's
  last line, as in the print), aligns the API's words to the app's own tokens by letter skeleton
  (two-token words such as "بَعۡدَ مَا", one-token pairs such as "لَّوۡمَا"), and audits that every token
  is placed exactly once and in order. `layout.json.xz` is the checked-in result.
- `mushafgen.swift`: CoreText + CGPDFContext. Per line, the exact-fit size is clamped to 92-110% of
  the mushaf-wide nominal (the 25th percentile of exact fits) and the rest is word-space justified;
  the last line of a surah and the opening spread are centered. Ayah numbers are the Uthmani face's
  own digit ornaments. The frame, cartouches, banners and medallions are CoreGraphics paths; the
  labels are Amiri (OFL, `fonts/`).
- `build.sh`: the whole chain, ending in the packed `.pdf.xz`.
- `sync_pack_pages.py`: makes the app's page numbers follow this PDF (see "The app follows these
  pages" below).

## One departure from the print: no line opens with an ayah number

The Madinah print opens 566 lines with the number of the ayah that closed the line above. This PDF
does not (2026-11-30: "Never let an ayah number be the first thing on the next line"):
`keepNumbersWithWords` in `mushafgen.swift` moves each such number back up beside its word, and
the line above is set a little smaller, the way any long line is (533 of them). Where that would
set the line under 86% of the nominal size, the ayah's last word comes down with its number
instead (33 of them). Every other word stays on the print's own line, and no line ends up set
smaller than the tightest line the print's breaks already produce.

## The app follows these pages

`layout.json.xz` is also where the app's page numbers come from: `sync_pack_pages.py` writes each
ayah's page, and each surah's page range, from it into `Resources/Data/Quran/quran.qpk`
(`--apply`), and `Scripts/build_surah_page_lengths.py` measures the surah lengths on the same
lines. Before 2026-11-30 the pack carried the 1441 AH print's pages, which put 56 ayahs on the
neighbouring page (5:77, 5:83, 5:90, 6:131, parts of ar-Rahman and most of juz 30). The pack is
built from the engine's `Quran.json`; `sync_pack_pages.py --engine` writes the same numbers there,
and until that is run a pack rebuilt from the engine would bring the old pages back.
`MushafPageOrderTests` pins all 604 page openings.

The reader (`MushafPDFReader.swift`) keys this edition's content window to the whole page and
extracts the `.pdf.xz` into a cache folder stamped with the bundled file's size, so replacing the
file never serves a previous build's extraction.

## The two Hafs editions

Hafs alone has more than one printed edition bundled; the page menu's Edition picker (shown under
Appearance when the printed mushaf is on screen for Hafs) lists the ones the build carries, and
`Settings.mushafHafsPDFEdition` remembers the choice (`MushafHafsPDFEdition` in Globals.swift).

| Edition | File | What it is | Size |
| --- | --- | --- | --- |
| Al-Islam (default) | `01-asim-hafs.pdf.xz` | generated here (above) | 1.3 MB |
| Islamweb | `01-asim-hafs-islamweb.pdf.xz` | the Islamweb Hafs volume the app shipped up to 4.6.5 (11 lines a page, KFGQPC HQPB glyphs) | 0.8 MB |

The reader falls back to the default when a chosen edition's file is missing. A third edition, the
King Fahd Complex's blue Madinah print as republished by islamic1articles.home.blog, was built and
dropped on 2026-10-20: those PDFs are 96 dpi JPEG scans (one image a page, 98 MB in all), and even
re-cut to the frame and re-encoded as JPEG 2000 they came to 32 MB against a 3 MB ceiling. A
scanned mushaf cannot get near that; only a font-based file can, and none exists for the ornate
Madinah print.
