// What's New: the notes. The screen, and when it appears, live in WhatsNew.swift.
//
// Abu, 2026-12-09: "always add what's new when you first open, make it automatic though and make sure
// you deal with it every time".
//
// THE STANDING RULE, for every round of work on this app:
// - Every change a reader can see gets a line here IN THE SAME ROUND it is made: a new screen, a new
//   setting, a redesign, a feature that behaves differently. Internal work (performance, refactors,
//   tests, scripts, data rebuilds nobody can see) gets none.
// - Lines go into the release whose version is the project's MARKETING_VERSION. While that version is
//   unreleased, keep adding to it (and rewrite its lines as the feature changes). When the version is
//   raised, start a new release at the top. Never edit a release that has already shipped.
// - Newest release first. 4 to 10 items a release: merge small things into one line, lead with what
//   matters most to a reader, and leave out anything not finished or behind a DEBUG switch.
// - A title in Title Case, a few words. A detail of one or two plain sentences that say what the reader
//   can now do and where to find it. No internal names, no em dashes.
// - The words are catalog keys (`String(localized:)`, comment "What's New"): they are translated with the
//   release's translation round, like every other new string.
// - The symbol must exist in SF Symbols 4 (iOS 16, the deployment target), or the chip draws empty there.
#if os(iOS)
import SwiftUI

enum WhatsNewCatalog {
    /// Every release with notes, newest first.
    static let releases: [WhatsNewRelease] = [
        WhatsNewRelease(version: "4.6.8", items: [
            WhatsNewItem(
                id: "4.6.8-one-row",
                symbol: "rectangle.split.3x1",
                tint: SettingsTint.prayer,
                title: String(localized: "Prayer Times in One Row", comment: "What's New"),
                detail: String(localized: "Choose One Row from the ⋯ menu's Prayer Times Layout to see every prayer side by side. At a Glance now shows when the last third of the night begins, the rakahs of the prayer under way, and when the sun lines up with the Qiblah. In the Quran tab, the juz you are in floats at the top of the surah list.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-qada",
                symbol: "clock.arrow.circlepath",
                tint: SettingsTint.prayer,
                title: String(localized: "Make Up Missed Prayers", comment: "What's New"),
                detail: String(localized: "Keep count of the prayers you owe and log each one you make up, right from the Prayer Tracker. What the scholars say about qada comes with it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-grammar",
                symbol: "books.vertical.fill",
                tint: .teal,
                title: String(localized: "Arabic Grammar, in Full", comment: "What's New"),
                detail: String(localized: "Arabic Grammar is now a 32-page reference in seven parts, from the word and the noun to verb forms, with Nahw and Sarf explained through ayahs of the Quran. Grammar in Numbers counts every ending, tense and verb form in the Quran, and new sections cover the jobs of maa, the ways to say not, and the scholars who first wrote grammar down.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-alphabet",
                symbol: "textformat.ar",
                tint: .green,
                title: String(localized: "A Clearer Alphabet", comment: "What's New"),
                detail: String(localized: "The Arabic Alphabet switches between Letters and Learn, shows Quran examples of heavy and light reading, and gathers the special rules on one page. Laam Alif now shows when its alif is only a seat for a hamza and when it adds a long aa, how the shape sits in a word, and its exceptions. A new switch writes shaddah and tanween out in full, and the examples follow your chosen Arabic font. The two Makhaarij charts, blank since the last update, are back on every letter page and in Tajweed.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-reading-notes",
                symbol: "text.magnifyingglass",
                tint: .mint,
                title: String(localized: "Calmer Ayah and Word Sheets", comment: "What's New"),
                detail: String(localized: "Hold an ayah for square buttons, full-width Copy and Share, and tidy pills in place of the grid, with its other qiraat and themes laid out to match. Double tap a word for its grammar, why each tajweed rule falls on it, and a letter-by-letter walk through it that greys out all but one letter at a time, with every laam alif split into the sounds it makes. Its Simple tab writes the word the way it is read, kept going and stopped on, and sounds it out a beat at a time; comparing riwayat explains every change in a word.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-tajweed-legend",
                symbol: "paintpalette.fill",
                tint: .red,
                title: String(localized: "A Tajweed Legend That Teaches", comment: "What's New"),
                detail: String(localized: "Tap a color to see the letters it affects and each kind of the rule by name, noon and meem side by side, with short examples. Uthmani can also draw the dots under a word's last yaa.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-charts",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.hadith,
                title: String(localized: "Charts Across the App", comment: "What's New"),
                detail: String(localized: "See Hadith in Numbers, Quran in Numbers, a whole year of prayer times from the calendar, and charts for zakah and inheritance.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-diagrams",
                symbol: "point.3.connected.trianglepath.dotted",
                tint: .orange,
                title: String(localized: "New Diagrams", comment: "What's New"),
                detail: String(localized: "Prophecies, miracles and Sunnahs have a diagram view with over a thousand cards, and the Ten Qiraat page draws how the readings reached us.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-resources",
                symbol: "square.grid.2x2.fill",
                tint: .indigo,
                title: String(localized: "Resources in One Place", comment: "What's New"),
                detail: String(localized: "Each tab's resources now open from one Resources page, grouped by topic.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-widgets",
                symbol: "apps.iphone",
                tint: .cyan,
                title: String(localized: "Widgets, Explained", comment: "What's New"),
                detail: String(localized: "Settings has a new Widgets page showing how to add each widget and what changes them. Lock Screen widgets fit their text better, Current & Next shows both prayers with their times, and the Hijri calendar is redesigned.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-isha",
                symbol: "moon.zzz.fill",
                tint: .purple,
                title: String(localized: "Isha's End and Travel, Explained", comment: "What's New"),
                detail: String(localized: "When notifications say when each prayer ends, choose whether Isha ends at midnight or at Fajr. Traveling Mode and Flight Mode now have a Learn More under their prayer times that explains how each one works.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-sources",
                symbol: "quote.bubble.fill",
                tint: SettingsTint.credits,
                title: String(localized: "Quotes With Their Sources", comment: "What's New"),
                detail: String(localized: "Scholars' quotes now carry a numbered source, and hadith chains were proofread again, with chains that continue one another joined into one.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-placeholders",
                symbol: "wand.and.stars",
                tint: .pink,
                title: String(localized: "Clearer Pages, Even With Large Text", comment: "What's New"),
                detail: String(localized: "A search with no results, an empty list or a page still loading now shows a symbol of what belongs there, and quiz answers turn green when right and red when wrong. With large text, names and captions move to a second line or shrink together instead of one of them being cut off.", comment: "What's New")
            ),
        ]),
    ]
}
#endif
