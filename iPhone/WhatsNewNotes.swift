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
                id: "4.6.9-earth-at-a-glance",
                symbol: "globe.americas",
                tint: SettingsTint.prayer,
                title: String(localized: "The Earth at a Glance", comment: "What's New"),
                detail: String(localized: "At a Glance on the Adhan tab now opens with a globe showing where you are, the shortest way to Makkah, and where it is night right now. Tap it to turn the Earth with your finger and pinch to zoom in. Every tile there also has a small arrow now, since each one opens something.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-qibla-full-screen",
                symbol: "location.north.line.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "The Qiblah Compass, Full Screen", comment: "What's New"),
                detail: String(localized: "Touch and hold the compass beside your city on the Adhan tab and choose View Fullscreen to see it full screen, with a bigger needle and your Qiblah and distance to Makkah under it. The Qiblah tiles in At a Glance open it too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-settings-essentials",
                symbol: "gearshape",
                tint: SettingsTint.appearance,
                title: String(localized: "Simpler Settings", comment: "What's New"),
                detail: String(localized: "Every settings page now opens with its essentials, such as the reciter, the calculation method or the text size, which you can change right there. Every setting has a short description, and the rarer ones wait behind a More Options row, so each page is far shorter. Each page's tutorial, tips and quick answers sit together in one Help & Tips row at the bottom, About the Scripts shows every Arabic font with its history, and the main Settings page is half as long. The Widgets page is a quarter as long, with every widget described behind All Widgets, and buttons that do something, like Refresh Widgets or Back Up Now, now look the same on every page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-settings-previews",
                symbol: "eye",
                tint: SettingsTint.quran,
                title: String(localized: "See a Setting Before You Change It", comment: "What's New"),
                detail: String(localized: "The Arabic text settings now show what they do: Dots Under the Last Yaa, Hide Tashkeel, Hide Dots, Beginner Mode, Tajweed Colors, Highlight Allah and English Ayah Numbers each show the same words off and on, in your own font and size. You choose Hamzat al-Wasl, the Hijazi marks and the Uthmani script by tapping the word as each choice writes it, and the prayer notification settings show a Maghrib notification as it will read.", comment: "What's New")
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
                id: "4.6.9-quran-sort-row",
                symbol: "arrow.up.arrow.down",
                tint: SettingsTint.quran,
                title: String(localized: "Sort From the Bottom Row", comment: "What's New"),
                detail: String(localized: "The Quran tab's sort is the row at the bottom of the screen, in Simple Mode too, so it is no longer repeated in the ⋯ menu.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-tidier-pages",
                symbol: "rectangle.compress.vertical",
                tint: SettingsTint.islam,
                title: String(localized: "Tidier Pages", comment: "What's New"),
                detail: String(localized: "The cards at the top of the libraries are shorter, with no Show More button, and the 99 Names page opens with the name Allah above the names. Need a Hand? leaves a tab's top row once you have opened it; it stays in the ⋯ menu, and that tab's settings bring the button back.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-islam-resources-alike",
                symbol: "square.grid.2x2",
                tint: SettingsTint.islam,
                title: String(localized: "Every Resource Built Alike", comment: "What's New"),
                detail: String(localized: "Every resource on the Islam tab is now laid out the same way: its sections carry a symbol and a count, every library lists its pages alike (numbered where it is read in order), and one Also in the App section at the foot leads to the pages on the same subject. The libraries, the Arabic Alphabet and the 99 Names have Share beside their search bar, Quran Words and the Tajweed Course show where to start or continue under their card, and the Masjid Locator no longer says nothing was found under a list of matches.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-word-study-qiraat-root",
                symbol: "character.book.closed",
                tint: SettingsTint.quran,
                title: String(localized: "Clearer Word Study", comment: "What's New"),
                detail: String(localized: "Double-tap a word and open Root to see its pattern (wazn): آخِرَة is on فَاعِلَة, the root letters in color and the added ones plain, with a note when a root letter changed or dropped out. Root also says why a word has no root, such as a particle or a pronoun, and writes a root's hamza as a hamza. In Qiraat, each reading names its qiraat with the same pills as the Qiraat Explorer, and a switch shows only the real differences or every spelling; the Explorer has that switch on its page now.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-tanween-shapes",
                symbol: "character.textbox",
                tint: SettingsTint.islam,
                title: String(localized: "Stacked and Staggered Tanween", comment: "What's New"),
                detail: String(localized: "A new page in the Arabic Alphabet explains the two ways the Madinah mushaf writes a tanween: stacked when its noon is said clearly, staggered when it merges into the next word or hides before it, and with a small meem before a baa. A word's study card now names its tanween's shape and what the next letter does to it, even at the end of an ayah, says how many counts each rule is held, and lists the tajweed rules on each word with tajweed colors off too.", comment: "What's New")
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
                detail: String(localized: "A hadith's ⋯ menu now matches an ayah's: See Explanation, then Study Hadith for the tree of narrators, similar hadiths and Sunnah.com. An explanation is titled with its hadith, as a tafsir is with its ayah. Search headers, History dates and the Today screen read the same for the Quran and the Hadith, and the Chain of Narrators setting now shows even with Arabic turned off.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-rows",
                symbol: "rectangle.stack",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadiths Laid Out Like Ayahs", comment: "What's New"),
                detail: String(localized: "A hadith's note now sits above its text in a card, as an ayah's does, and shows in Compact too. A bookmarked hadith keeps its last-read mark, and a hadith being read aloud is highlighted like a reciting ayah. Similar hadiths and the other lists of hadiths now show the whole hadith, with its ⋯ menu, swipes and note.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-swipes",
                symbol: "hand.draw",
                tint: SettingsTint.quran,
                title: String(localized: "Swipe Ayahs and Hadiths", comment: "What's New"),
                detail: String(localized: "Swipe an ayah or a hadith to the right to bookmark it, or to the left to share or copy it, and a hadith in your bookmarks on the Hadith tab swipes left the same way. While you search a chapter of hadiths, a full swipe to the right scrolls down to that hadith, as it does for an ayah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-search",
                symbol: "magnifyingglass",
                tint: SettingsTint.hadith,
                title: String(localized: "Search the Hadith Like the Quran", comment: "What's New"),
                detail: String(localized: "The Hadith search now has Without, to leave a word out, and a Bookmarks filter, which the magnifier on the Bookmarks header also opens, with its filters in the same order as the Quran's. Ask AI comes first in every search, a surah's and a book's too, once you type three letters, never for a bare reference, and when no hadith has your words side by side, Search for All Words finds them apart.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-tabs",
                symbol: "square.split.2x1",
                tint: SettingsTint.quran,
                title: String(localized: "Quran and Hadith Tabs Alike", comment: "What's New"),
                detail: String(localized: "Your Summary on the Quran tab can be folded, or turned off in Quran Settings, as on the Hadith tab. Hadith bookmarks are listed in book order, hadith grids show four across in landscape and one at the largest text sizes, and History groups what you read by day, with the time. Daily Cards Turn Over at Fajr and Hide Tashkeel and Signs are now in Hadith Settings too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-saved-items",
                symbol: "star",
                tint: SettingsTint.hadith,
                title: String(localized: "Edit Your Hadith Bookmarks", comment: "What's New"),
                detail: String(localized: "Hadith Settings now has Favorites and Bookmarks, as Quran Settings does, to remove favorite books, favorite chapters and bookmarked hadiths in one place. Delete All on either page now asks before it empties a list.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-highlights",
                symbol: "highlighter",
                tint: SettingsTint.hadith,
                title: String(localized: "Highlight Hadiths", comment: "What's New"),
                detail: String(localized: "Highlight a hadith in one of six colors from its ⋯ menu, or several at once from Select Hadiths, as you can an ayah. Highlighting a hadith bookmarks it, and its bookmark wears the color on the Hadith tab.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hold-a-hadith",
                symbol: "hand.tap",
                tint: SettingsTint.hadith,
                title: String(localized: "Hold a Hadith for Everything", comment: "What's New"),
                detail: String(localized: "Holding a hadith now opens a sheet with all it offers, as holding an ayah does: bookmark, note, listen, copy, share and highlight, then its explanation, chain, tree and similar hadiths. The ⋯ button keeps its quick menu.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hold-an-ayah",
                symbol: "hand.tap",
                tint: SettingsTint.quran,
                title: String(localized: "A Clearer Ayah Sheet", comment: "What's New"),
                detail: String(localized: "Holding an ayah now puts a play menu and a ⋯ menu at the top of its sheet, for every way to play it and everything else it offers. The Play square is now Play This, and the highlight colors sit on clear glass until you pick one. Other Qiraat names each reading's qiraat with the same pills as the Qiraat Explorer, and Themes shows the passage, its places and its topics the same way for an ayah and for a double-tapped word.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-surah-info-from-ayah",
                symbol: "info.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Surah Info From Any Ayah", comment: "What's New"),
                detail: String(localized: "Surah Info is now in an ayah's sheet and its ⋯ menu, so you can read about the surah without leaving the ayah. Choose Reciter opens full height and shows the reciter you have chosen under its title, and Minshawi's two recordings now say under their names which year each was recorded.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-word-by-word-beginner",
                symbol: "textformat.abc",
                tint: SettingsTint.quran,
                title: String(localized: "Word by Word in Beginner Mode", comment: "What's New"),
                detail: String(localized: "Word by Word, tapping a word for its card, and the highlight that follows the recited word now work with Beginner Mode on, with each word's meaning under its spaced-out letters.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-widgets",
                symbol: "square.grid.2x2",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadith Widgets", comment: "What's New"),
                detail: String(localized: "Hadith of the Day, Last Read Hadith and Chosen Hadith join the ayah widgets on the Home Screen and the Lock Screen. Chosen Hadith shows a bookmark you pick, takes turns through a list of them, or picks one at random.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-siri",
                symbol: "waveform",
                tint: SettingsTint.hadith,
                title: String(localized: "Ask Siri for a Hadith", comment: "What's New"),
                detail: String(localized: "Ask Siri for the Hadith of the Day. The Shortcuts app can also open a hadith by its number, a random hadith, or the one you last read.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-reminders",
                symbol: "bell",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadith Reminders", comment: "What's New"),
                detail: String(localized: "Your own reminders can now open the Hadith of the Day, where you left off, or any collection or hadith, and a new nudge brings you back to the hadith you were reading.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-select-hadiths",
                symbol: "checklist",
                tint: SettingsTint.hadith,
                title: String(localized: "Share Several Hadiths on One Card", comment: "What's New"),
                detail: String(localized: "When you select hadiths, Share now puts them all on one card (as text past 10), and Note adds one note to all of them. Copy Hadith copies what Share last made, the card or the text, as Copy Ayah does. Select Text for a hadith now offers the Arabic font and Hide Tashkeel.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-chapter-headings",
                symbol: "text.book.closed",
                tint: SettingsTint.hadith,
                title: String(localized: "The Compilers' Chapter Headings", comment: "What's New"),
                detail: String(localized: "Nine books now show their compilers' own chapter headings above the hadiths they gather, such as al-Bukhari's \"How the Divine Revelation Started\", centered in Arabic and English. Where al-Bukhari opens a chapter with a verse or a saying, Show More reveals it, and the chapters a book leaves untitled show no heading at all. Searching a book finds its headings too, and Show Chapter Headings in Hadith Settings, under Reading View, turns them off. A book's chapter list now gives each chapter's hadiths as \"8-58 • 51 Hadiths\".", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-arabic-grading",
                symbol: "checkmark.seal",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadith Grading in Arabic", comment: "What's New"),
                detail: String(localized: "A hadith's grading can now appear in Arabic too, above the English grade, with each scholar's verdict in the source's own Arabic words where it gives them. It is off until you turn on Show Grading in Arabic in Hadith Settings, under Arabic Text, and a hadith shared with its Arabic then includes it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-labels-rechecked",
                symbol: "arrow.up.to.line",
                tint: SettingsTint.hadith,
                title: String(localized: "Marfoo‘, Mawqoof and MaqToo‘ Rechecked", comment: "What's New"),
                detail: String(localized: "The labels that say whose words a hadith ends with were read again. A narration its narrator says he raised to the Prophet ﷺ is now Marfoo‘, the sayings of Ka'b al-Ahbar are no longer counted as a Companion's, and a narration that only points to another one, or that reports what a Companion did, is left without a label.", comment: "What's New")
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
                id: "4.6.9-hisn-chapters",
                symbol: "book.closed",
                tint: SettingsTint.islam,
                title: String(localized: "Hisn al-Muslim Reads Like a Hadith Book", comment: "What's New"),
                detail: String(localized: "Each chapter of Hisn al-Muslim now gives every dua a card of its own, numbered as the book numbers it, with how many times to say it and its recitation inside the card. The chapter shows its Arabic title and number, and Previous and Next take you to the chapters on either side. The other dua collections give each dua its own card too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-range-chapter-links",
                symbol: "link",
                tint: SettingsTint.quran,
                title: String(localized: "Links to Several Ayahs and to Chapters", comment: "What's New"),
                detail: String(localized: "Share a run of ayahs picked with Select Ayahs and its link now opens the reader with all of them selected, not just the first. Share Chapter in a hadith book sends a link that opens that chapter, and Copy holds either its link or its text.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-ask-ai-libraries",
                symbol: "sparkles",
                tint: SettingsTint.islam,
                title: String(localized: "Ask AI Reads More of the App", comment: "What's New"),
                detail: String(localized: "Ask AI now answers from the Sunnahs, Prophecies and Miracles libraries, the Tajweed Course and Arabic Grammar lessons, the letters and pages of the Arabic Alphabet, the Dhikr & Remembrances list and the Hadith Encyclopedia's explanations. Tap one of its sources to open that page.", comment: "What's New")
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
                detail: String(localized: "Arabic Grammar is now a course of 35 short lessons in 8 chapters, in the order you need them. Each lesson explains the idea first, names every term in English and Arabic, shows each part of a Quran ayah in its own color with its job under it, and asks one question after each step. Your progress is saved, and Continue takes you to your next lesson. Grammar Terms lists every term by chapter, each opening the lesson that teaches it.", comment: "What's New")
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
