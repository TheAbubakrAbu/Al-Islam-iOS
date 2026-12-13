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
// - Newest release first. No fixed number of items (Abu, 2026-12-12: "Doesn't have to hold max of
//   10"): still merge small related things into one line, lead with what matters most to a reader,
//   and leave out anything not finished or behind a DEBUG switch.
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
        WhatsNewRelease(version: "4.6.9", items: [
            WhatsNewItem(
                id: "4.6.9-flight-mode",
                symbol: "airplane",
                tint: SettingsTint.prayer,
                title: String(localized: "A Simpler Flight Mode, With a Globe", comment: "What's New"),
                detail: String(localized: "Flight Mode is one simple card that works with both airports, one, or none: turn it on and your phone's GPS follows the plane. In the air a globe shows where you are, with your speed, altitude and position, and it needs no signal. Flights over the Arctic get estimated prayer times, and the airport reminder waits until you have been there half an hour.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-page-spacing",
                symbol: "text.justify",
                tint: SettingsTint.quran,
                title: String(localized: "Evenly Spaced Quran Pages", comment: "What's New"),
                detail: String(localized: "In the Quran's page view, the few ayahs that end or begin a surah on a page no longer have their words spread far apart. A page of short surahs now reaches the top and bottom like every other page, with its lines spread evenly down it. A highlighted ayah now sits in a rounded shape with even room above and below its words and a little room past its number, and a bookmark's small mark sits centered over the number.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-pages-at-once",
                symbol: "book",
                tint: SettingsTint.quran,
                title: String(localized: "Pages That Appear at Once", comment: "What's New"),
                detail: String(localized: "In the Quran's page view, a page is always there when you reach it: after typing a page number, turning quickly through many pages, or folding the bars. The loading symbol that sometimes flashed in its place is gone, and a typed page number now turns the page the way the wheel does.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-folded-page-wheel",
                symbol: "number",
                tint: SettingsTint.quran,
                title: String(localized: "Page Wheel on a Folded Page", comment: "What's New"),
                detail: String(localized: "With the bars folded in the Quran's page view, Go to Page in the top strip now opens the page wheel, with its keyboard for typing a page number. A folded page also sits evenly between the bars, so the marks over its first line are no longer cut off.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-compact-rows",
                symbol: "rectangle.split.3x1",
                tint: SettingsTint.prayer,
                title: String(localized: "Every Prayer at Once", comment: "What's New"),
                detail: String(localized: "The Compact Rows prayer layout keeps up to six prayers on one line. With optional times on, they share two even lines, five over four, instead of leaving one alone at the bottom.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-widget-optional",
                symbol: "timer",
                tint: SettingsTint.prayer,
                title: String(localized: "Optional Prayers on Widgets", comment: "What's New"),
                detail: String(localized: "Widgets and Apple Watch complications now count down to the optional prayers you turn on, such as Duha or the last third of the night. You can turn this off on the Widgets page in Settings.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-adhan-scroll-banner",
                symbol: "sun.max",
                tint: SettingsTint.prayer,
                title: String(localized: "Scroll Past the Countdown", comment: "What's New"),
                detail: String(localized: "Swiping up or down on the prayer countdown now scrolls the Adhan tab; drag sideways to move the sun through the day. The banner shown while an adhan plays slides in and out smoothly, and tapping Play changes it in place.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-now-playing-folded",
                symbol: "play.rectangle",
                tint: SettingsTint.quran,
                title: String(localized: "Now Playing on a Folded Page", comment: "What's New"),
                detail: String(localized: "Folding the Quran's page view down to the page alone now keeps the Now Playing bar while a recitation plays, so you can pause or move between ayahs without unfolding.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-tidier-pages",
                symbol: "rectangle.compress.vertical",
                tint: SettingsTint.islam,
                title: String(localized: "Tidier Pages", comment: "What's New"),
                detail: String(localized: "The cards at the top of the libraries are shorter, with no Show More button, and the 99 Names page opens with the name Allah above the names. Need a Hand? leaves a tab's top row once you have opened it; it stays in the ⋯ menu, and that tab's settings bring the button back.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-word-study-qiraat-root",
                symbol: "character.book.closed",
                tint: SettingsTint.quran,
                title: String(localized: "Clearer Word Study", comment: "What's New"),
                detail: String(localized: "Double-tap a word and open Root to see its pattern (wazn): آخِرَة is on فَاعِلَة, the root letters in color and the added ones plain, with a note when a root letter changed or dropped out. Root also says why a word has no root, such as a particle or a pronoun, and writes a root's hamza as a hamza. In Qiraat, each reading names its qiraat with the same pills as the Qiraat Explorer, and a switch shows only the real differences or every spelling; the Explorer has that switch on its page now.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-letter-combinations",
                symbol: "textformat.size.ar",
                tint: SettingsTint.islam,
                title: String(localized: "Letter Combinations", comment: "What's New"),
                detail: String(localized: "A new warm-up at the top of Tongue Twisters: rows of look-alike letters joined like a word, a mark on each, so only the dots and marks tell you how to read them. Start with vowels only, then add the sukoon, then every mark. Tap Reading to check yourself, and shuffle for new rows.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-pause-signs",
                symbol: "text.book.closed",
                tint: SettingsTint.islam,
                title: String(localized: "Where the Pause Signs Came From", comment: "What's New"),
                detail: String(localized: "Dots, Vowels and the Uthmaani Script, in Preservation of the Quran, now tells how the small letters that mark where to pause came about, with a table of what each one tells the reciter.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-sunnah-com",
                symbol: "safari",
                tint: SettingsTint.hadith,
                title: String(localized: "Open a Hadith on Sunnah.com", comment: "What's New"),
                detail: String(localized: "Study Hadith in a hadith's menu can open the same hadith on Sunnah.com, for every book Sunnah.com carries.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-menus",
                symbol: "list.bullet",
                tint: SettingsTint.hadith,
                title: String(localized: "Matching Quran and Hadith Menus", comment: "What's New"),
                detail: String(localized: "A hadith's ⋯ menu now matches an ayah's: See Explanation, then Study Hadith for the tree of narrators, similar hadiths and Sunnah.com, and both menus open with the reference. Search headers and the Today screen use the same words for the Quran and the Hadith, and the Chain of Narrators setting now shows even with Arabic turned off.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-arabic-grading",
                symbol: "checkmark.seal",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadith Grading in Arabic", comment: "What's New"),
                detail: String(localized: "When a hadith's Arabic is showing, its grading now appears in Arabic too, above the English grade, with each scholar's verdict in the source's own Arabic words where it gives them. Sharing a hadith with its Arabic includes it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-narrator-full-names",
                symbol: "person.text.rectangle",
                tint: SettingsTint.hadith,
                title: String(localized: "Narrators by Their Full Names", comment: "What's New"),
                detail: String(localized: "Narrators in a hadith's chain and on their own pages are now shown by their full names, such as Shu'bah ibn al-Hajjaj and Malik ibn Anas, where a single name stood before. Many more narrations are counted on the right narrator's page, narrators who share a name are told apart by a fuller one, and many a narrator the chain calls only \"his father\" now has his name beside it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hide-ayah-of-the-day",
                symbol: "eye.slash",
                tint: SettingsTint.quran,
                title: String(localized: "Hide the Ayah of the Day", comment: "What's New"),
                detail: String(localized: "Hold the Ayah of the Day on the Quran tab to hide it for today, turn it off, bookmark it or shuffle it, as you already could with the Hadith of the Day.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-prompts-from-buttons",
                symbol: "hand.tap",
                tint: SettingsTint.islam,
                title: String(localized: "Questions From Where You Tap", comment: "What's New"),
                detail: String(localized: "A question that asks you to confirm now opens from the button you tapped, not the middle of the screen, and Go to Page in the Quran's page view is a small card at its button. The translator's name under an ayah follows your English text size, a step smaller, and the Masjid Locator's location button floats on the map.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-share-duas",
                symbol: "square.and.arrow.up",
                tint: SettingsTint.islam,
                title: String(localized: "Share Duas, Dhikr and More", comment: "What's New"),
                detail: String(localized: "Hold a dua, a dhikr or a letter of the Arabic Alphabet and tap Share to send it as a picture, as text, or as a link that opens it in the app. Every page of the Arabic Alphabet shares its link too. Hijri dates, Zakah and Inheritance results, wallpapers, Quran Words, your Reading Test score and a place in the Qiraat Explorer can be shared as well, and more of Arabic Practice and the Arabic Alphabet now reads in your language.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-faster-opening-ipad-mac",
                symbol: "bolt",
                tint: SettingsTint.islam,
                title: String(localized: "Faster Opening on iPad and Mac", comment: "What's New"),
                detail: String(localized: "On iPad and Mac the app opens sooner. The right-hand side of the Quran, Hadith, Islam and Settings tabs is now prepared when you first open each tab, not while the app is starting.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-grammar-course",
                symbol: "graduationcap",
                tint: SettingsTint.islam,
                title: String(localized: "Arabic Grammar, Step by Step", comment: "What's New"),
                detail: String(localized: "Arabic Grammar is now a course of 35 short lessons in 8 chapters, in the order you need them. Each lesson explains the idea first, names every term in English and Arabic, shows each part of a Quran ayah in its own color with its job under it, and asks one question after each step. Your progress is saved, Continue takes you to your next lesson, and Ask AI at the top of the course answers from its lessons.", comment: "What's New")
            ),
        ]),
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
                detail: String(localized: "The Arabic Alphabet switches between Letters and Learn, shows Quran examples of heavy and light reading, and gathers the special rules on one page. Laam Alif now shows when its alif is only a seat for a hamza and when it adds a long aa, what the madd sign means in the Quran and outside it, how the shape sits in a word, and its exceptions, each example ready to open letter by letter. A new switch writes shaddah and tanween out in full, and the examples follow your chosen Arabic font. The two Makhaarij charts, blank since the last update, are back on every letter page and in Tajweed.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.8-reading-notes",
                symbol: "text.magnifyingglass",
                tint: .mint,
                title: String(localized: "Calmer Ayah and Word Sheets", comment: "What's New"),
                detail: String(localized: "Hold an ayah for square buttons, full-width Copy and Share, and tidy pills in place of the grid, with its other qiraat and themes laid out to match. Double tap a word for its grammar and why each tajweed rule falls on it. At the top of its Tajweed tab, tap Start or any letter to walk through the word one letter at a time, the rest greyed out, with every laam alif split into the sounds it makes. Its Simple tab writes the word the way it is read, kept going and stopped on, and sounds it out a beat at a time. A connecting alif you start on is written as the hamza you say, أَ, إِ or أُ. The Qiraat tab opens without a wait, and comparing riwayat explains every change in a word. Beginner Mode writes أٓ as the ءا it stands for, coloring only the alif.", comment: "What's New")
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
