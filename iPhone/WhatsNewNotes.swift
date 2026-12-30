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
// - The symbol must exist in SF Symbols 4 (iOS 16, the deployment target), or have a stand-in in `NewerSymbol`,
//   which the chip draws in its place there. Without either, the chip draws empty.
#if os(iOS)
import SwiftUI

enum WhatsNewCatalog {
    /// Every release with notes, newest first.
    static let releases: [WhatsNewRelease] = [
        WhatsNewRelease(version: "4.7.0", items: [
            WhatsNewItem(
                id: "4.7.0-multicolor",
                symbol: "paintpalette.fill",
                tint: SettingsTint.appearance,
                title: String(localized: "A Color for Every Tab", comment: "What's New"),
                detail: String(localized: "The app now comes in Multicolor: the Adhan tab is gold, Quran green, Hadith blue, and Islam red. Each prayer also has the color of its time of day. Prefer one color everywhere? Pick it under Appearance in Settings, where Multicolor is too. In Multicolor the app also opens in yellow and green, and the glow at the top of each tab is always that tab’s own color.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-devices-agree",
                symbol: "ipad.and.iphone",
                tint: SettingsTint.credits,
                title: String(localized: "The Same on Every Device", comment: "What's New"),
                detail: String(localized: "Your iPhone, iPad and Mac can now share one iCloud backup. Open iCloud in Settings and tap Use the Same as My iPhone: what is on both is put together, nothing is lost, and from then on your bookmarks, prayers, khatm, journal and settings stay the same. Text sizes, notifications and location stay with each device. Family on the same Apple Account can keep theirs separate.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-welcome",
                symbol: "hand.wave.fill",
                tint: SettingsTint.appearance,
                title: String(localized: "A New Welcome", comment: "What's New"),
                detail: String(localized: "A few quick pages with live pictures set up the app the way you like it: your color, the sky, list or pages, the Arabic font and your translation. The last page shows a few things to try, such as Word Study and Flight Mode. To walk through it yourself, open Tutorials in Settings and tap Show the Welcome Again.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-app-icon",
                symbol: "app.fill",
                tint: SettingsTint.brand,
                title: String(localized: "A New App Icon", comment: "What's New"),
                detail: String(localized: "Al-Islam has a new icon, drawn fresh for Liquid Glass: the Kaaba, the Quran and the minarets, on the gold and green you know. On iOS 26 and later it follows your Home Screen's dark, tinted and clear looks, and your Apple Watch has it too. The launch screen, the Credits page and the stickers show the new icons as well.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ar",
                symbol: "arkit",
                tint: SettingsTint.prayer,
                title: String(localized: "The Qiblah and the Sky in AR", comment: "What's New"),
                detail: String(localized: "Tap AR under your city on the Adhan tab. Qiblah in AR draws a line on your floor that runs to Makkah, and lays a prayer mat along it. Sky in AR shows where the sun stands at each prayer today and where the moon is, plays the day through, lays the longest and the shortest day of the year beside it, stands a stick on the floor to watch its shadow reach Asr, and after dark names the bright stars by the Arabic names most of them still carry. Both work without the camera too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-crescent",
                symbol: "moon.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Where to Look for the New Crescent", comment: "What's New"),
                detail: String(localized: "New Crescent in AR points to where the next new moon will stand after sunset, how long it stays up, and whether it can be seen from where you are. Open it with the AR button under your city, or on the full-screen moon.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-3d",
                symbol: "cube",
                tint: SettingsTint.islam,
                title: String(localized: "The Three Mosques in 3D", comment: "What's New"),
                detail: String(localized: "Kaaba in 3D, Prophet's Mosque in 3D and Al-Aqsa in 3D are new on the Islam tab, and behind the AR button on the Adhan and Islam tabs. Turn each one over, tap a name to read about that place, and stand it on a table or across the floor of your room. The Kaaba also stands at its true size. The pages about the three mosques in Pillars & Beliefs show them too, in place of the old paintings.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hajj-map",
                symbol: "map",
                tint: SettingsTint.islam,
                title: String(localized: "A Map of the Hajj in 3D", comment: "What's New"),
                detail: String(localized: "Hajj Map in 3D, on the Islam tab, is the real ground from Makkah to Mina, Muzdalifah and Arafah. Go through the days and see the way walked on each, tap a place to read about it, or lay the map on your table. It is on the Hajj page and in How to Hajj too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-pillar-tools",
                symbol: "checklist",
                tint: SettingsTint.islam,
                title: String(localized: "Pillars That Open Their Tools", comment: "What's New"),
                detail: String(localized: "The page about each pillar now opens what you need for it: the Rakah Counter from Salah, the Zakah Calculator from Zakah, the Fasting Tracker from Sawm, and the step by step guides to praying, giving Zakah, fasting, the Hajj and the Umrah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-fasting-tracker",
                symbol: "moon.stars.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Fasting Tracker", comment: "What's New"),
                detail: String(localized: "Mark the days you fast, in Ramadan and through the year, and keep count of the days you still have to make up. It shows which fasts are coming, like the white days and Arafah, and can remind you the evening before. Find it in Prayer Settings, under Sky and Trackers, and beside your Prayer Tracker on the Adhan tab.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-iqamah",
                symbol: "person.3.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Iqamah Times and a Counter", comment: "What's New"),
                detail: String(localized: "Enter when each prayer begins at your mosque and get a reminder before it. After the adhan, the Adhan tab counts down to the iqamah, or up from the adhan if you prefer. Find it under Notifications, Iqamah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-mishary-adhan",
                symbol: "speaker.wave.2.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Mishary Alafasy’s Adhan", comment: "What's New"),
                detail: String(localized: "Mishary Alafasy’s call to prayer is now among the adhans you can choose, under Notifications, Adhan Sound. To hear only its opening takbir at a prayer, open that prayer under Prayer Notifications and turn on Short Adhan.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-choose-city",
                symbol: "mappin.and.ellipse",
                tint: SettingsTint.prayer,
                title: String(localized: "Prayer Times Without Your Location", comment: "What's New"),
                detail: String(localized: "You can keep location off and still see prayer times: tap Choose a City on the Adhan tab and pick yours on the map. Change it there, or under City for Prayer Times in Prayer Settings.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-download-surah",
                symbol: "icloud.and.arrow.down",
                tint: SettingsTint.quran,
                title: String(localized: "Download One Surah", comment: "What's New"),
                detail: String(localized: "Listening offline no longer takes a whole reciter. In the reciter list, tap the cloud beside a name, then Choose Surahs, and download only the ones you want. You can remove them one at a time as well.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-stickers",
                symbol: "face.smiling",
                tint: SettingsTint.brand,
                title: String(localized: "New Stickers", comment: "What's New"),
                detail: String(localized: "Sixteen new stickers for iMessage, in Arabic calligraphy: Assalamu Alaikum on a doorway, Alhamdulillah on a sun, Ramadan Mubarak on a lantern, and quick replies like “Praying, call you after”. The three mosques and the flag of Palestine are there too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-adhan",
                symbol: "sparkles",
                tint: SettingsTint.prayer,
                title: String(localized: "A Calmer Adhan Tab", comment: "What's New"),
                detail: String(localized: "Your city, the Hijri date and the Qiblah now share one row, so your prayer times sit higher. At a Glance opens from a row of its own, the calendar beside Prayer Times shows any other day, and the Prayer Tracker joins the tab once you mark a prayer.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-quran",
                symbol: "book.fill",
                tint: SettingsTint.quran,
                title: String(localized: "A Calmer Quran Tab", comment: "What's New"),
                detail: String(localized: "Where you left off now comes first, then the last surah and ayah you listened to, then the Ayah of the Day. Tap one to open it, tap its play button to hear it, or hold it for the rest. The Hadith tab’s summary works the same way. The sort is a button beside Surahs that shows whether it is ascending or descending, so more surahs fit on the screen, and its menu can show each surah’s place in the order of revelation. A star marks only your favorites; hold a surah to add one. Random Surah and Random Ayah are in the ⋯ menu, List and Pages switch at once there, and earlier ayahs are in History.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-reader",
                symbol: "text.book.closed.fill",
                tint: SettingsTint.quran,
                title: String(localized: "More Room to Read the Quran", comment: "What's New"),
                detail: String(localized: "The list and the pages now look the same, with room for more of the Quran. At the bottom, between search and play, are the page and the juz, each with a small ring that fills as you read; tap one to jump, in the list too, and the qiraah joins them when you read another one. The name at the top always says what it means, how many ayahs it has, and whether it came down in Makkah or Madinah. Search looks in the page, the surah or the whole Quran in both, and shows how many matches each one has. Tap the line where a page or a juz begins to see where you are in both, and what its colors mean. The previous and next surah are there before the first ayah too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-khatm",
                symbol: "flag.checkered",
                tint: SettingsTint.quran,
                title: String(localized: "Your Khatm, Redesigned", comment: "What's New"),
                detail: String(localized: "Sort the surahs by Khatm and one card shows how much of the Quran you have read, where to read next, and all thirty juz filling as you go; tap a juz to read on in it. Every surah has a ring that fills as you read it, in the list and in the tiles. Hold a surah to mark it as read. Your pages, words and letters are under Khatm Details.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-juz-lists",
                symbol: "square.grid.3x3.fill",
                tint: SettingsTint.quran,
                title: String(localized: "Clearer Juz Lists", comment: "What's New"),
                detail: String(localized: "In the juz lists, a flag marks where each juz starts and ends, such as “Juz 2 starts at ayah 142.” In Simple Juz, juz 2 and juz 5 now show the surah they begin inside, where they stood empty, and a random surah is found in every juz.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-hadith",
                symbol: "books.vertical.fill",
                tint: SettingsTint.hadith,
                title: String(localized: "A Calmer Hadith Tab", comment: "What's New"),
                detail: String(localized: "The Hadith tab now matches the Quran tab. Each hadith leads with its grade, and the line beside it, like “24 chains · 7 books”, opens everything known about it. Prefer shorter cards? Turn on One-Line Chains in Hadith Settings. The chapter under the title is easier to read, and tapping it opens Choose Chapter. Chapters are tiles or a list, whichever the books are. The previous and next chapter are at both ends of a chapter. Every chapter of Sunan ad-Darimi now has an English name. A star marks only your favorites; hold a book or a chapter to add one. Random Hadith and Today are in the ⋯ menu.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-islam",
                symbol: "moon.stars.fill",
                tint: SettingsTint.islam,
                title: String(localized: "A Calmer Islam Tab", comment: "What's New"),
                detail: String(localized: "The Islam tab now matches the Quran and Hadith tabs, and a star marks only your favorites: hold a tile to add one. Tiles or a list is one choice for the whole tab, in its ⋯ menu. The Tasbih Counter shrinks to a slim bar as you scroll, still ready to count.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-islam-bars",
                symbol: "rectangle.bottomthird.inset.filled",
                tint: SettingsTint.islam,
                title: String(localized: "The Same Bars on Every Page", comment: "What's New"),
                detail: String(localized: "Every page of the Islam tab has one ⋯ at the top right, always in the same order: Share, Ask AI, Hide English, Show as Slides and Islam Settings. A long title is now shown whole. Search is at the bottom, and lessons have the previous and next one there too. As in the Quran and the hadiths, a thin bar at the top shows how far you have read.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-one-share",
                symbol: "square.and.arrow.up",
                tint: SettingsTint.appearance,
                title: String(localized: "One Way to Share", comment: "What's New"),
                detail: String(localized: "Share now opens the same screen everywhere: for an ayah or a hadith, and now also for an article, a lesson, a surah, a tafsir, a hadith chapter, a Zakah result or today’s date. Choose a picture, text or a link, pick its look, tick what goes with it, then copy or send it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-islam-sort",
                symbol: "arrow.up.arrow.down",
                tint: SettingsTint.islam,
                title: String(localized: "Sort the Letters and the 99 Names", comment: "What's New"),
                detail: String(localized: "The Arabic Alphabet’s sort is back, beside the letters’ title. The 99 Names have one too: by number, alphabetical, or by theme.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-settings",
                symbol: "paintpalette",
                tint: SettingsTint.appearance,
                title: String(localized: "A Calmer Settings Tab", comment: "What's New"),
                detail: String(localized: "Appearance is easier to read: themes, then colors with all twelve in view, then Custom Colors, Look and Feel and Language. On the Settings tab, Notifications has a card and a color of its own, and everything about the app itself is on one card at the end: Storage, permissions, reviews and Reset All Settings. Credits is a short first page now, with a page for each kind of source that says what it is, whose it is and its license. Each tip is one sentence, with the rest behind Show More. Your Progress keeps your prayer streak with your prayers and names your activity streak.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-compare-step",
                symbol: "arrow.left.arrow.right",
                tint: SettingsTint.quran,
                title: String(localized: "Compare Ayah After Ayah", comment: "What's New"),
                detail: String(localized: "While you compare qiraat or translations, the arrows at the bottom take you to the previous and the next ayah, so there is no need to close and start again.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-menu-play",
                symbol: "play.circle",
                tint: SettingsTint.quran,
                title: String(localized: "An Ayah’s Two Buttons", comment: "What's New"),
                detail: String(localized: "In the list reader, the play button beside an ayah now holds every way to play it: the reciter and Repeat Ayah, then Play From Ayah, to the end of the page, the surah, the juz or the whole Quran, and at the bottom Play This, By Word and Range. The ⋯ next to it is for everything else, with the highlight colors, Add Note, See Tafsir and Study Ayah. Hold an ayah in the Quran tab and one menu has both. A double tap on an ayah still plays it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-share-word",
                symbol: "square.and.arrow.up",
                tint: SettingsTint.quran,
                title: String(localized: "Share a Word", comment: "What's New"),
                detail: String(localized: "Double-tap a word in the Quran and tap Share to send it as a picture, as text or as a link. You choose what goes with it: the transliteration, the meaning, the tajweed, the root, the grammar, the whole ayah and where it is from.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-scroll-down",
                symbol: "arrow.down.to.line",
                tint: SettingsTint.appearance,
                title: String(localized: "From a Search to Its Place", comment: "What's New"),
                detail: String(localized: "Swipe a search result to the right, or hold it, and Scroll Down closes the search and takes you to it in the full list. It worked for ayahs and hadiths; now it works for surahs, hadith books and chapters, duas, the 99 Names, Quran themes, tajweed pages, the Arabic letters and more.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ask-ai-themes",
                symbol: "text.magnifyingglass",
                tint: SettingsTint.islam,
                title: String(localized: "Ask AI Answers by Theme", comment: "What's New"),
                detail: String(localized: "Ask about a subject, such as mercy, or a person, or a battle, and Ask AI answers in short sections, each with the verses and hadiths it rests on in their own words. The answers to 364 subjects were written with AI and checked against their sources ahead of time. Where scholars differ they follow the view explained on IslamQA, with a link to it. Go Deeper shows more, and Browse the Theme opens everything on it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-sky-background",
                symbol: "sunset.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "The Sky Behind Your Prayer Times", comment: "What's New"),
                detail: String(localized: "The sky now fills the whole Adhan tab in deeper, truer colors, lit from where the sun is: on one side at sunrise, overhead at noon and on the other at sunset. The cards take their color from it, and the prayer times sit in compact rows. Prefer it the way it was? In Prayer Settings, turn off Sky Fills the Screen under Sky, or choose another look under Layout.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-day-dial",
                symbol: "sun.max.circle",
                tint: SettingsTint.sky,
                title: String(localized: "The Whole Day Around Your Countdown", comment: "What's New"),
                detail: String(localized: "The countdown on the Adhan tab now has a button in its corner that switches between Horizon and Dial. Dial puts the time left inside a ring of the day’s sky: turn it to look ahead, and let go to come back to now. Horizon, Dial and None are also side by side in the ⋯ menu. Clouds, rain and snow now move over the countdown alone, so nothing falls behind your prayer times. With Weather on, the countdown also shows the UV index by day; tap it for everything else.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-time-format",
                symbol: "clock",
                tint: SettingsTint.prayer,
                title: String(localized: "12 or 24 Hours, With or Without AM and PM", comment: "What's New"),
                detail: String(localized: "Times follow your iPhone until you choose otherwise under Time Format in Prayer Settings. The app, its notifications, widgets and Apple Watch all change together. The Compact layout now says AM and PM and keeps a traveler’s prayers on one line, Grid has larger times, and Columns fills the left side first.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-one-spelling",
                symbol: "character.book.closed.fill",
                tint: SettingsTint.islam,
                title: String(localized: "One Way to Write Arabic in English", comment: "What's New"),
                detail: String(localized: "Arabic words in English now show exactly which letters they have: ṣ, ḥ, ṭ and ʿ are not s, h, t and nothing, and ā, ī and ū are long. Sūrahs, duʿāʾs, articles, the 99 Names, and now the hadiths and their chapters all follow it, and the prayers keep their everyday names, like Dhuhr and Isha. Every hadith book now spells a name the same way too: always Abū Hurayrah, never Abu Huraira. The other languages follow it too, and thousands of typing slips are corrected in the hadiths, the English tafsīrs and the introductions to the sūrahs, such as a capital in the middle of a word, two words run together, a misspelt name, or a paragraph said twice. More than 2,000 questions in Ibn Kathir's tafsīr, printed without their question marks, have them back. The Arabic quoted in the Maarif Ul Quran tafsīr, where many letters showed as white dots, now reads as it should. Search still finds a word however you type it: with the marks, without them, as saheeh for ṣaḥīḥ, or as Huraira for Hurayrah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tashkeel-and-marks",
                symbol: "character.textbox",
                tint: SettingsTint.appearance,
                title: String(localized: "Tashkeel and Marks, On or Off", comment: "What's New"),
                detail: String(localized: "Two switches, in Settings under Tashkeel and Marks. One takes the vowel marks off the Arabic everywhere, or only in the Quran, the hadiths or the duas. The other takes the dots and lines off the English, so names read the everyday way. Lessons on Arabic and tajweed keep their marks.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-quranic-writing",
                symbol: "text.quote",
                tint: SettingsTint.hadith,
                title: String(localized: "Arabic Written as in the Quran", comment: "What's New"),
                detail: String(localized: "The hadiths, duas and articles now write the sukoon and the long hamza the way the Quran does. Turn off either one in Settings, under Tashkeel and Marks. The punctuation is tidied up too, in the Arabic and in the English hadiths. A vowel mark typed on the wrong letter is moved to its own.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-arabic-search",
                symbol: "magnifyingglass",
                tint: SettingsTint.hadith,
                title: String(localized: "Arabic Searches Find More Hadiths", comment: "What's New"),
                detail: String(localized: "Some hadith books type the letter yaa without its dots, and a search passed those words by. Now رَضِيَ اللَّهُ finds more than twice as many hadiths, and a yaa typed with or without its dots finds both. On the page, it has its dots too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tafsir-ayahs",
                symbol: "text.book.closed",
                tint: SettingsTint.quran,
                title: String(localized: "Ayahs in the Tafsirs, as in the Mushaf", comment: "What's New"),
                detail: String(localized: "When a tafsir or the Hadith Encyclopedia quotes the Quran, the words are now spelled the way the mushaf spells them, and set in color: about 110,000 quotes. A quote from another qiraah stays as it was written. The editors' notes inside the Arabic Ibn Kathir and al-Tabari are now small numbers: tap one to read it, or tap Footnotes under the passage to open them all. Searching a tafsir finds a word however you type it, so الصَّلَاة also finds ٱلصَّلَوٰة.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-footnotes",
                symbol: "note.text",
                tint: SettingsTint.quran,
                title: String(localized: "Footnotes", comment: "What's New"),
                detail: String(localized: "The translators’ own notes on Saheeh International and the Clear Quran. Tap a small number in the text to read its note right there, or tap Footnotes under the ayah, which says how many there are, to open them all. The numbers in the other languages’ translations open their notes too. Turn them off in Quran Settings, under English Text. The Clear Quran now also reads word for word as the printed book does. Notes that used to run on inside a hadith, as in Mishkat al-Masabih and Bulugh al-Maram, now wait behind the same button.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-prayer-names",
                symbol: "pencil",
                tint: SettingsTint.prayer,
                title: String(localized: "Prayer Names Your Way", comment: "What's New"),
                detail: String(localized: "Custom Prayer Names, in Prayer Settings, is a simpler page: tap a prayer and type what you call it. Turn on Transliteration Marks there to see Ẓuhr, ʿAṣr and ʿIshāʾ. Your names now show in every layout of the prayer times, the grids included.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-settings-pictures",
                symbol: "slider.horizontal.3",
                tint: SettingsTint.appearance,
                title: String(localized: "Settings You Can See", comment: "What's New"),
                detail: String(localized: "More settings show what they do before you change them: the color themes, each Arabic font, the two Quran translations, Test Mode, Traveling Mode and what each tab shows. Manual Offsets shows today’s time for each prayer as you move it, and Prayer Calculation shows today’s Asr both ways.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-home-city",
                symbol: "house.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Your Home City on the Map", comment: "What's New"),
                detail: String(localized: "Traveling Mode, in Prayer Settings, now shows your home city on a map with a ring around it. Past the ring, 48 mi (77 km) from home, you are traveling. Search for the city you live in, or use the one you are in now.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-trace-letters",
                symbol: "hand.draw",
                tint: SettingsTint.islam,
                title: String(localized: "Trace the Letters", comment: "What's New"),
                detail: String(localized: "Learn to write Arabic with your finger. Every letter opens large, on its own or as it looks at the start, middle or end of a word, with a dot where the pen begins. Show Me writes it for you, and Hide Letter lets you try from memory. It is in Arabic Practice and on every letter’s page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-letters-recited",
                symbol: "waveform",
                tint: SettingsTint.islam,
                title: String(localized: "Hear Each Letter Recited", comment: "What's New"),
                detail: String(localized: "Every letter’s page now has words of the Quran read by a reciter, one for each vowel, for the sukoon and for the shaddah. The Quran words in the Arabic lessons play from the recitation too, in place of the computer voice. You need the internet the first time you hear one.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-letter-spellings",
                symbol: "textformat.abc",
                tint: SettingsTint.islam,
                title: String(localized: "Every Way a Letter Is Written", comment: "What's New"),
                detail: String(localized: "Open any letter of the Arabic alphabet and Ways to Write It shows the spelling this app uses beside the everyday one, the one in academic books and the one people text. Where the spelling misleads, the page says so: ظ is written like a z, but its sound is a heavy th. The switches that write out the tanween and the shaddah are now beside the forms they change.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-small-letters",
                symbol: "textformat.superscript",
                tint: SettingsTint.islam,
                title: String(localized: "The Small Letters of the Mushaf", comment: "What's New"),
                detail: String(localized: "A new page on the Learn side of the Arabic Alphabet gathers the little letters written on other letters: the small alif, wāw, yāʾ and nūn that are read, the small sīn on a ṣād and the one word Hafs reads either way, and the hamza with no seat. It also says which letter each mark began as.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-alphabet-answers",
                symbol: "questionmark.circle",
                tint: SettingsTint.islam,
                title: String(localized: "More Answers in the Arabic Alphabet", comment: "What's New"),
                detail: String(localized: "Why a word ends in ى and not ا, how to tell ة from ه, and why a start needs a vowel while a stop needs a sukūn each have a section now, on the pages for alif maqṣūrah, tāʾ marbūṭah and hamzat al-waṣl. The tanween of the fatḥah is shown before an alif maqṣūrah too, on every letter, and six Urdu letters join the Non-Arabic Letters.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hamzah-seats",
                symbol: "chair.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Why the Hamzah Sits Where It Does", comment: "What's New"),
                detail: String(localized: "A new page on the Learn side of the Arabic Alphabet explains why a hamzah is written on an alif, a wāw, a yāʾ or nothing, with how often the Quran writes each. Another shows why a wāw becomes a yāʾ or an alif, as in qaffaynā and ṣalāh. The page on the connecting alif says what a dot in place of its ṣād tells you: the vowel to start on.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-letter-pages",
                symbol: "character.book.closed",
                tint: SettingsTint.islam,
                title: String(localized: "Clearer Letter Pages", comment: "What's New"),
                detail: String(localized: "Each letter’s page is now in order: how it is written, its words, the letter with every mark, and how it sounds, with how many times the Quran writes it at the top. The non-Arabic letters can be heard, each in a voice of a language that has it. The kasrah under a yāʾ no longer touches its dots.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-qiraah-anywhere",
                symbol: "character.book.closed.fill",
                tint: SettingsTint.quran,
                title: String(localized: "Change the Qiraah While You Read", comment: "What's New"),
                detail: String(localized: "With Show Riwayah / Qiraah on, the qiraah now stands at the bottom of the reader in Hafs too, so you can read in another at any time. You pick it on one card: the ten readers, each with his city and his two narrators, one tap away. What This Adds, under that switch in Quran settings, lists every place in the app the qiraat appear. The readers are named as pills in more of those places: tap one to meet the imam.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-legend-qiraat",
                symbol: "paintpalette.fill",
                tint: SettingsTint.quran,
                title: String(localized: "The Legend Explains Every Qiraah", comment: "What's New"),
                detail: String(localized: "Reading in a riwayah other than Hafs, the Legend now names it at the top, and each of its rules says what Hafs does in the same place. Its Own Ways, for every riwayah and for Hafs too, lists what no color can show: the basmalah between two surahs, how it stops, and the few words Hafs reads against his own rules, like his four short pauses and his one tilted vowel. Turning the colors on and off is faster too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-bare-letters",
                symbol: "character.magnify",
                tint: SettingsTint.quran,
                title: String(localized: "Do the Readings Fit the First Copies?", comment: "What's New"),
                detail: String(localized: "The Bare Letters takes the dots and the vowel signs away and lays all twenty riwayat on the copies Uthman sent to the cities: the 44 places where one copy has a letter or a small word another does not, which city had which, and how the scholars explained it. Open it from The 10 Qiraat. Riwayah Statistics is counted anew by how each word is said, and every word read another way has its English.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-surah-qiraat",
                symbol: "chart.bar.fill",
                tint: SettingsTint.quran,
                title: String(localized: "A Surah’s Numbers, a Tap Away", comment: "What's New"),
                detail: String(localized: "About this Surah is shorter: its numbers moved to Surah Stats, with a new picture of its length beside the other 113. With the qiraat on, Qiraah Stats shows the same surah in all twenty riwayat: how each counts its ayahs, how many words change and in what way, and every place the ten part.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-readings-one-view",
                symbol: "point.3.connected.trianglepath.dotted",
                tint: SettingsTint.quran,
                title: String(localized: "One Picture for Every Reading", comment: "What's New"),
                detail: String(localized: "Hold an ayah, double-tap a word, compare, or open the Qiraat Explorer: a word read more than one way is now drawn the same everywhere. The twenty riwayat run as threads that part at the word and meet again, with a card for each reading. On the sheet of an ayah you hold, they come last, after its themes. Real Differences now counts what you would hear, so مُومِنُونَ beside مُؤۡمِنُونَ is one, and leaves out how a print writes its letters. Where a riwayah ends an ayah sooner than Hafs, both are now compared whole. An ayah no riwayah reads another way now says so, its rules and madds are on every one of these pages, and the two riwayat you compare are the same two on all of them. How many there are of anything, here and across the app, stands in a small pill.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-rules-of-the-ten",
                symbol: "slider.horizontal.3",
                tint: SettingsTint.quran,
                title: String(localized: "Who Does What With Each Word", comment: "What's New"),
                detail: String(localized: "An ayah's other rules are now listed the way its madds are: a hamzah eased or moved, a vowel that leans, a meem joined, letters merged, a light raa or a heavy laam, a breath held. Each has its words, and the readers who do it. Find them in the Qiraat Explorer, when you compare an ayah and when you double-tap a word. The Rules of the Ten, in The 10 Qiraat, goes through all eighteen.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-who-differs-most",
                symbol: "arrow.left.and.right",
                tint: SettingsTint.quran,
                title: String(localized: "Which Qiraah Differs Most", comment: "What's New"),
                detail: String(localized: "Who Differs Most shows how far every riwayah stands from Hafs or from the one you are reading, who has the most readings no one else shares, and how often the meaning changes: in 673 of the 1,636 places. It opens from The 10 Qiraat, the Qiraat Explorer and Riwayah Statistics, and Surah Info answers it for each surah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hamzah-stops",
                symbol: "pause.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Why Khalaf Seems to Drop a Hamzah", comment: "What's New"),
                detail: String(localized: "The narrators of Hamzah sound a hamzah while they read on, as the page writes it, and ease it where they stop, which is what a recording has at the end of every ayah. The app now says so beside their words and their recordings, and Who Eases a Hamzah goes through all twenty riwayat. The articles on the seven ahruf and the ten qiraat have new examples and pictures.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-riwayah-numbers",
                symbol: "number.circle",
                tint: SettingsTint.quran,
                title: String(localized: "The Right Ayah in Every Riwayah", comment: "What's New"),
                detail: String(localized: "The riwayat do not all number a surah’s ayahs alike: Ayat al-Kursi is 2:255 in Hafs, and in Warsh it is 2:253 and 2:254. In whichever riwayah you read, shared links, themes, tafsir, the translation, reminders, your widgets, CarPlay, your history, the Names of Allah, the sources Ask AI cites, the passages a search finds and the ayah lit while it is recited now all meet on the same ayah. A search on screen follows the riwayah when you change it, and several ayahs shared together name the riwayah they are in. Switch riwayah, on this device or on another of yours, and your bookmarks, notes and highlights stay on their words, and so does the place where you left off. With Show Arabic off, saved ayahs and the cards on the Quran tab still show their text under another riwayah. A marked ayah and the ayahs you selected stay on the same words when you switch riwayah, and the place shown at the top stays with what is on screen. Pages set in a translation or the transliteration print each ayah’s own meaning under another riwayah, the tafsir of a whole surah sits over the ayahs it explains, an AI summary reads the verse in its title, and Translation Comparison counts and steps through every ayah. Turning on the beta text takes effect at once.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-shares-whole",
                symbol: "square.and.arrow.up.fill",
                tint: SettingsTint.quran,
                title: String(localized: "Shares That Say It All", comment: "What's New"),
                detail: String(localized: "Share or copy an ayah that is two in another riwayah, or one made of two, and all of its Arabic and all of its translation go together. An ayah, a hadith or one of the 99 Names never goes out without its words, whatever you turned off last time.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-notes-ask",
                symbol: "note.text",
                tint: SettingsTint.quran,
                title: String(localized: "Your Notes Are Safe", comment: "What's New"),
                detail: String(localized: "Write one note for many ayahs at once, and it asks before it takes the place of notes you already wrote. Add Note bookmarks the ayah only when you save, so looking and leaving changes nothing, and the title no longer covers the first words you write. A note you are still writing stays open when the sheet is pulled down. A note is yours alone: copying an ayah or a hadith leaves it out, and sharing adds it only when you turn on Note.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-transliteration",
                symbol: "text.word.spacing",
                tint: SettingsTint.quran,
                title: String(localized: "A New Transliteration of the Quran", comment: "What's New"),
                detail: String(localized: "The English letters under each āyah are now made from the Arabic itself, one word for each Arabic word, so they match the word cards. Duʿāʾs, titles, names and hadith chapter headings also show their vowel marks in Arabic, and the Arabic of every duʿāʾ was checked against the hadith books. With Allah’s name in red, only His name is colored now, not a longer word with the same letters in it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hadith-vowels",
                symbol: "text.book.closed.fill",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadiths With Their Vowels", comment: "What's New"),
                detail: String(localized: "The Arabic of Riyāḍ aṣ-Ṣāliḥīn now has its vowel marks, so you can read it aloud. The blessings on the Prophet ﷺ and his Companions, and the words other hadith books left bare, have theirs too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-stats",
                symbol: "checkmark.seal.fill",
                tint: SettingsTint.appearance,
                title: String(localized: "Your Progress on Every Tab", comment: "What's New"),
                detail: String(localized: "In Numbers is now called Stats. Open it from the top of the Adhan, Quran, Hadith or Islam tab and it begins with you: your progress there, the badge you earned last and the two you are closest to. Tap a badge to see what it asks for, or View All for the rest of your progress and achievements. Buttons at the top split each page into parts, such as Today, Prayers and Calendar in Adhan Stats, and the next part is a tap away at the end. Tap the title to switch to any other Stats page. Islam Stats also counts the articles and the duas, and keeps every resource’s pictures in one place.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-counts-open-lists",
                symbol: "list.bullet.rectangle",
                tint: SettingsTint.quran,
                title: String(localized: "See What a Count Counts", comment: "What's New"),
                detail: String(localized: "In Qiraat Stats, tap a count to read every place behind it, surah by surah, with each reading and who reads it: the words read two, three or more ways, the places one imam or one narrator reads alone, where any two narrators part, and the surahs counted differently. Every Place in a List opens them all, now from the Qiraat Explorer too, where a tap takes you to that place. Who reads each word was checked against the printed mushafs, and about sixty places were corrected. Where only riwayat with beta text read a word differently, the Qiraat Explorer now says who they are. Quran Stats lists its Makki and Madani surahs and opens a surah from its charts, on every tab. Hadith Stats opens a narrator from any bar and the agreed-upon and qudsi hadiths from their pictures. Quran Words opens a word from its most-common chart, and Letters in the Quran opens each surah that ends every ayah on one letter.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hijri-pictures-adhan",
                symbol: "moonphase.waxing.crescent",
                tint: SettingsTint.prayer,
                title: String(localized: "The Hijri Calendar, Drawn", comment: "What's New"),
                detail: String(localized: "The Hijri Calendar on the Adhan tab now draws the month you are looking at as its moons, on the day you pick, and the year as a wheel with its sacred months and marked days. Adhan Stats has both, with Ramadan walking back through the seasons. Each opens The Calendar in Pictures, and all of it follows your Hijri adjustment and the Maghrib setting.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-numbers-agree",
                symbol: "equal.circle",
                tint: SettingsTint.appearance,
                title: String(localized: "Numbers That Agree", comment: "What's New"),
                detail: String(localized: "A surah’s words and letters now read the same on its facts, in Quran Stats, in Your Stats and on Letters in the Quran: 77,430 words and 322,604 letters in all. Each tajweed rule has one count on the wheel, in the course and on How Often Each Rule Comes, which now says what each color covers. The picture of how large each hadith book is matches the Hadith tab, and hadith grades count the same in charts and on badges, whichever grader you follow. Where two counts are both right, such as Abu Hurayrah’s 10,277 across every book here and the 5,374 usually quoted from one, the page gives both and says why. A very long number pasted into the Zakah Calculator or Qada Prayers no longer closes the app. A hadith you come back to counts once in Your Stats, and a chapter’s heading names the same hadith numbers as its tile. “Hadiths opened” agrees with the By Book chart under it, The tasbih’s day and streak turn at Fajr like the Dhikr ring, or at midnight if that is your choice, and the Read ring’s goal matches Today’s target. The Tafsir sheet names the ayahs a passage really covers, where a passage running into the next surah used to name the wrong ones. Under another riwayah, the lists of surahs and juz and an ayah you share count its ayahs the way that riwayah does, so a juz opens where it really begins, and the distance to Makkah is the same on the compass and in At a Glance. One of anything reads as one: 1 book, not 1 books.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-nagging-in-prayer-notifications",
                symbol: "exclamationmark.bubble",
                tint: SettingsTint.prayer,
                title: String(localized: "Nagging Mode Made Simple", comment: "What's New"),
                detail: String(localized: "Nagging Mode is now part of Prayer Notifications. One switch and one start time cover all five prayers, and each prayer’s own page has its notification, its reminder and its nagging together. Turning Nagging Mode on no longer changes your other notifications.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-notifications-today",
                symbol: "bell.badge",
                tint: SettingsTint.prayer,
                title: String(localized: "See Every Notification You Will Get", comment: "What's New"),
                detail: String(localized: "Prayer Notifications now opens with today: each prayer’s reminder, its adhan and its “Did you pray?”, at their real times, changing as you change the settings under them. Tap a prayer’s symbol to turn it on or off, or tap Hide if you would rather not see it. Allow notifications later, in iOS Settings, and they are set as soon as you come back, even if the app was closed; and on the night the clocks change, each one still comes at its own moment. Answer “Yes” on a prayer’s notification and the rest of its reminders stop at once, and your Qada count follows. A reminder to go back to your reading no longer comes down over the page you are reading, and a reminder you switched off stays off. In the welcome, turning Prayer-time notifications on now turns them on.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-recitation-in-background",
                symbol: "headphones",
                tint: SettingsTint.quran,
                title: String(localized: "Steadier Listening", comment: "What's New"),
                detail: String(localized: "Open the Quran in page mode, start a recitation, then lock your phone or switch apps: the app no longer keeps preparing pages in the background, which could close it in the first minutes. Preparing them also takes far less memory. Double-tapping a word now only opens its card; it no longer starts the recitation too. In page mode, a range on repeat that covers several surahs turns back to its first page when it starts over, and a surah queued behind itself starts from its beginning.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-one-voice",
                symbol: "speaker.wave.2.fill",
                tint: SettingsTint.quran,
                title: String(localized: "One Voice at a Time", comment: "What's New"),
                detail: String(localized: "Start a recitation, a dua or a passage read aloud, and whatever was playing before it stops, so two voices never talk over each other. When a call ends an adhan, the recitation it had paused comes back after the call. After a short clip, such as a word or a dua, the music or podcast of another app plays on, and a word with no internet is spoken by your device's own voice. When a reciter did not record a surah, listening goes on to the next one they have. A Download All carries on if the app is closed. A recitation started while an adhan is sounding plays on with the phone silenced or locked, and on Apple Watch, Pause and then Play picks it up again from where it stopped, on a surah’s own page too. A grammar example or a listening question stops speaking when you leave its page. Next and Back skip a surah the reciter did not record too, and with Random Reciter a range you repeat keeps one voice.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-pause-until-fajr",
                symbol: "bell.slash",
                tint: SettingsTint.prayer,
                title: String(localized: "Pauses End at Fajr", comment: "What's New"),
                detail: String(localized: "Pause your prayer notifications late at night and they come back at the next Fajr, instead of staying quiet all the next day. A pause now holds in Traveling Mode and Flight Mode too, and the charts of your day follow you when you travel or change how your prayer times are worked out.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-rakah-counter",
                symbol: "figure.mind.and.body",
                tint: SettingsTint.prayer,
                title: String(localized: "A Rakah Counter That Says What It Sees", comment: "What's New"),
                detail: String(localized: "The Rakah Counter was rebuilt on iPhone and Apple Watch. On iPhone, sujood close together count as one rakah, so one missed sujood no longer throws off the count, and the edges of the screen glow while it sees you over it. On Apple Watch it reads more wrists correctly and names the posture it sees. When either cannot count, it says so and lets you count by hand, and the iPhone can share what it read if a prayer comes out wrong. When the count and the time match a prayer, it asks whether to mark it in your Prayer Tracker. On Apple Watch, a count you forget to end stops by itself after half an hour without movement.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-flight-by-itself",
                symbol: "airplane",
                tint: SettingsTint.prayer,
                title: String(localized: "Flight Mode Turns Itself On", comment: "What's New"),
                detail: String(localized: "Once your phone can tell you are in the air, Flight Mode turns on by itself, with Traveling Mode, and asks whether to keep it. It works out which airport you left and when, keeps the arrival time up to date, and tells you when you have landed. At an airport it only asks, on a card on the Adhan tab.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-journey-cards",
                symbol: "suitcase.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Traveling and Flight Cards", comment: "What's New"),
                detail: String(localized: "Traveling Mode and Flight Mode now share one card on the Adhan tab, under the countdown, with your way from home drawn on it: the farther you are, the closer to home its 48 mi line stands. Traveling now has a suitcase and flying a plane, everywhere in the app. Far from home or at an airport it asks, even with the automatic switches off, and you can change your home city right there. With those off, nothing turns on by itself and no notification is sent. When Traveling Mode, Flight Mode or the calculation method does change by itself, a small card at your city asks whether to keep it, only on the Adhan tab, and waits there until you answer. In the air, the tab now has a countdown to the next prayer too. Prayer Settings can hide either card. A new trip starts with the shortened prayers again, on a Friday the joined Dhuhr and Asr row lists both times, and the card about a new calculation method names the method you had at home.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calendar-and-streak",
                symbol: "calendar.badge.clock",
                tint: SettingsTint.prayer,
                title: String(localized: "The Right Day in Every Calendar", comment: "What's New"),
                detail: String(localized: "With a Hijri date adjustment, every day of the Hijri Calendar now sits under its own weekday. Your prayer streak holds until Fajr, while last night’s Isha can still be marked, and clearing a day in the tracker updates your Qada count too, as does marking a prayer missed again. The 27th night of Ramadan says Tonight on its own evening, and reading after midnight no longer silences the next evening’s reminder. If your iPhone uses the Hijri or the Persian calendar, the charts of your stats and your prayers name their months correctly, a streak longer than 400 days keeps counting, and a number typed in Arabic or Persian digits is understood in a hadith reminder and in a surah’s search. Your longest streak can no longer go down, Qada counted from a date no longer adds a prayer you marked missed in those days a second time, and Ask AI gives a city on another date its own day’s prayer times. Leave the app open across Fajr and the Hadith of the Day and the Today page turn with the day. After midnight the 27th night still says Tonight until Fajr, and each of the last ten nights keeps its own number. Prayer history opens on the day still open for marking, and a prayer that comes in while you are scrolled down the Adhan tab can be marked at once. The Dua of the Day changes with the day while the Dua page is open.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-city-keeps-name",
                symbol: "location.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "Your City, Even With No Signal", comment: "What's New"),
                detail: String(localized: "Open the app at home in airplane mode and it still names your city instead of showing its coordinates. Traveling Mode stays on when your flight lands before your phone finds where it is, and it is checked again as soon as you choose another home city.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-flight-on-board",
                symbol: "globe.americas.fill",
                tint: SettingsTint.sky,
                title: String(localized: "More to Do on Board", comment: "What's New"),
                detail: String(localized: "Tap the flight’s globe to open it full screen, then turn it and zoom in with your fingers. Pause Flight Mode and resume it later, or start with only the airport you left from. At a Glance and the Qiblah compass now stay with you in the air, the sun has a graph of its own there, and your prayer reminders follow the plane too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-widgets-stay",
                symbol: "apps.iphone",
                tint: SettingsTint.prayer,
                title: String(localized: "Widgets Stay on Screen", comment: "What's New"),
                detail: String(localized: "Your widgets no longer go blank and come back again and again. The Current & Next Prayer widget on the Lock Screen was the cause, and it is fixed. The round Current Prayer Time widget now shows the whole name of the prayer, and Islamic Midnight is written as Midnight on every widget, so it fits. The Ayah of the Day widget turns to the app’s own ayah each day for a week, even if you do not open the app. The Prayer Tracker widget keeps a pause for as long as it lasts, shows a prayer you marked from a notification right away, and keeps your streak right between midnight and Fajr.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-current-next-two-widgets",
                symbol: "lock.iphone",
                tint: SettingsTint.prayer,
                title: String(localized: "Current & Next, Two Ways", comment: "What's New"),
                detail: String(localized: "The Current & Next Prayer widget on the Lock Screen looks the way it used to, with the time left beside the prayer, what comes next and your city. The newer look, both prayers with their times, is now a widget of its own: Current & Next Times.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-watch-room",
                symbol: "applewatch",
                tint: SettingsTint.prayer,
                title: String(localized: "More Room on Apple Watch", comment: "What's New"),
                detail: String(localized: "On the Adhan tab of your Apple Watch, the countdown keeps clear of the sun and the moon, every prayer has space around its name, and a small AM or PM follows each time if your clock shows it. The sun you were moving lets go however your touch ends, and two switches that did nothing on the Watch are gone from its Quran settings. The Arabic Font you pick on the Watch stays picked, and no longer changes the font on your iPhone. A surah playing on the Watch keeps its place when the app closes, settings changed on the Watch reach the iPhone sooner, and installing or removing the iPhone app hands the adhan notifications over at once. Choosing a reciter whose riwayah the Watch cannot show no longer turns the Quran on your iPhone back to Hafs, and what you choose there for your prayer notifications now counts.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-qibla-compass",
                symbol: "location.north.line.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "A New Qiblah Compass", comment: "What's New"),
                detail: String(localized: "The compass is redrawn at every size, with the Kaaba on the dial and an arc that shows how far there is to turn. It stays still while it tells you to move away from metal or magnets. In a moving car, where an iPhone’s compass can stop following the phone, the needle keeps turning with you and the compass says it is unreliable until you stop: at every size, out loud with VoiceOver, and also when the phone lies still. Touch and hold the one beside your city on the Adhan tab, or tap a Qiblah tile in At a Glance, to see it full screen.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-sky-drag",
                symbol: "sun.max",
                tint: SettingsTint.prayer,
                title: String(localized: "Move the Sky Any Way You Like", comment: "What's New"),
                detail: String(localized: "On the full-screen sky, drag anywhere, in any direction, to move through the day and the night, and tap the eye for only the sky. Under the top of the sun’s arc it now says how high the sun really gets, since that is rarely straight overhead. On the Adhan tab you can take hold of the sun or the moon itself. The Earth now turns evenly with your finger, as the Moon does.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-sheet",
                symbol: "play.circle.fill",
                tint: SettingsTint.quran,
                title: String(localized: "One Sheet for Ayahs and Hadiths", comment: "What's New"),
                detail: String(localized: "Hold an ayah or a hadith and the same sheet opens: playing first, then Bookmark, Note, Copy and Share, with everything else lined up under them. A number shows how much is behind a button, like similar ayahs, repeated phrases, or a hadith’s narrators and chains.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-article-pictures",
                symbol: "map.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Pictures, Maps and Charts in Every Article", comment: "What's New"),
                detail: String(localized: "The prophets, the Companions, the Quran’s preservation, the science of hadith, the pillars, the guides and the sunnahs now open with a painted scene and explain themselves with real maps, family trees, timelines and steps. Touch a place on a map to read what happened there. Each of the seven also has an In Pictures page that draws the whole subject, and tapping a part of it opens its article. Sources that led to a missing page, or to an article on something else, now open the right one.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-proof-pictures",
                symbol: "signpost.right.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Proofs & Dawah, Drawn", comment: "What's New"),
                detail: String(localized: "Proving Islam, the Domino Process, Refuting Religions, both miracle libraries and the prophecies now open every page with a painted scene, and draw their maps, timelines and numbers. Each has an In Pictures page of its own: push over the seven dominoes, follow the signs of the Quran from the galaxies to the sea floor, or see how long each prophecy took to come true.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-more-diagrams",
                symbol: "arrow.triangle.branch",
                tint: SettingsTint.islam,
                title: String(localized: "Hundreds More Diagrams", comment: "What's New"),
                detail: String(localized: "Every article now explains itself with more pictures. Answer a few questions to reach a ruling, see what two faiths share, find where a chain of hadith breaks, or slide a finger along the 114 surahs to see where the Quran names Musa. There are plans of the Prophet’s masjid and al-Aqsa, the two dawns, and the first crescent of the month.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-share-any-chart",
                symbol: "square.and.arrow.up",
                tint: SettingsTint.appearance,
                title: String(localized: "Share Any Chart", comment: "What's New"),
                detail: String(localized: "Every chart, diagram and table now has a small share button beside its title. It sends the chart as a picture, just as you have it on screen, with its title and its note.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-methods-drawn",
                symbol: "sun.haze.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "See Your Fajr and Isha", comment: "What's New"),
                detail: String(localized: "Prayer Calculation now draws how far below the horizon the sun is when your Fajr and Isha begin, and the times each method gives where you are today. Choose another method and watch both move.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-weather-hours",
                symbol: "cloud.sun.rain.fill",
                tint: SettingsTint.sky,
                title: String(localized: "Weather Through Your Day", comment: "What's New"),
                detail: String(localized: "With Weather on, tap the weather for the next 24 hours of temperature, rain, wind and UV, with each prayer marked on the chart. Change city and the weather follows at once, in the app and on your widgets, and Refresh tries again a few seconds after a failed try.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-spread-charts",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.quran,
                title: String(localized: "Where a Word Falls in the Quran", comment: "What's New"),
                detail: String(localized: "The page of a root and the page of a theme open with a chart of the 114 surahs: tap one to go to its ayahs. A hadith topic shows how many it has from each book, and a tap takes you to them.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-surah-themes",
                symbol: "rectangle.split.3x1.fill",
                tint: SettingsTint.quran,
                title: String(localized: "A Surah’s Themes at a Glance", comment: "What's New"),
                detail: String(localized: "Surah Info now draws the surah from its first ayah to its last, with a colored block for each passage, so you can see how its themes change. Tap a passage to open it. Under it, the topics that name the most of its ayahs are marked where they fall, and a tap opens the topic. A topic filed under several names, like Lut and Lot, is now shown once, with the ayahs of all of them. The same strip is in the theme legend over a surah’s passages, and when you hold an ayah, a pin on it shows where that ayah falls, over a picture of where else in the surah its topics come up.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-planner-today",
                symbol: "calendar.badge.clock",
                tint: SettingsTint.quran,
                title: String(localized: "Today’s Reading, by Name", comment: "What's New"),
                detail: String(localized: "The Quran Planner now lists exactly what to read today, for a khatm or a revision, and stops at the end of a surah or a page. Tap a circle to check off a surah, a page or a juz; tap the rest of the row to read it. The daily reminder names the surahs and pages, has a Mark as Done button, and stays quiet once you have finished. Today’s part is on the Quran tab too, and Every Day of the Plan shows the rest. After days away, it catches up a little at a time.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-planner-surahs",
                symbol: "checklist",
                tint: SettingsTint.quran,
                title: String(localized: "Choose What You Revise, Juz by Juz", comment: "What's New"),
                detail: String(localized: "The Quran Planner lists every surah under its juz. Tap a juz to take all of it, then tap any surah you want to leave out: all of Juz 30 except An-Naba, for example. Marked something as revised by mistake? Tap its circle again, or Undo. What You Have Revised lists every mark, so you can take any of it back. What You Have Read does the same for your khatm.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-surah-frame",
                symbol: "book.closed.fill",
                tint: SettingsTint.quran,
                title: String(localized: "Each Surah Opens in Its Frame", comment: "What's New"),
                detail: String(localized: "In Pages, a surah now begins as it does in the printed mushaf: its name in the frame, its number on one side, its ayah count on the other, and the basmalah in a soft panel joined to it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-larger-letters",
                symbol: "textformat.size.larger",
                tint: SettingsTint.quran,
                title: String(localized: "Larger Letters in Pages", comment: "What's New"),
                detail: String(localized: "The Arabic in Pages is now a little larger, and larger still when you tap the page to hide the bars.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-opens-smoothly",
                symbol: "list.bullet.indent",
                tint: SettingsTint.appearance,
                title: String(localized: "Lists That Open Smoothly", comment: "What's New"),
                detail: String(localized: "Whatever opens inside a list, on every tab, now unrolls in one motion and the rows under it move with it: footnotes, an Arabic letter you tap, a grammar question’s answer, About This Book, the prayer information and more.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-planner-road",
                symbol: "chart.line.uptrend.xyaxis",
                tint: SettingsTint.quran,
                title: String(localized: "Your Plan at a Glance", comment: "What's New"),
                detail: String(localized: "The Quran Planner draws the way to your finish date, says how far ahead or behind you are, and fills in each page as you read or revise it. While a plan is running, ayahs marked as you read count in any order you read them, on the pages as well as in the list. A page counts once you have rested on it, not one you leave straight away, and with Automatically Mark Ayahs off, the mark to tap shows in every order. A finished khatm keeps the number of days it took, the Pace tile agrees with the picture beside it, a day you read is kept when you cross time zones, and a plan started with every ayah already marked asks to start the marks over first. Under another riwayah, Edit Khatm Progress says why it is empty. A plan past its finish date keeps its picture inside the chart, Adjust Goal no longer saves the old date again, and giving a late revision cycle more days counts them from today. Opening a surah at an ayah no longer counts its first ayahs as read.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-travel-drawn",
                symbol: "airplane.departure",
                tint: SettingsTint.prayer,
                title: String(localized: "Traveling and Flying, in Pictures", comment: "What's New"),
                detail: String(localized: "How Traveling Mode Works shows how far you are from home, more to scale, and which prayers are shortened or joined. How Flight Mode Works draws why the sun sets later from a plane, how fast the day passes flying east or west, and where you can pray.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-medals",
                symbol: "medal.fill",
                tint: SettingsTint.appearance,
                title: String(localized: "Medals for Your Achievements", comment: "What's New"),
                detail: String(localized: "Each family of achievements now has a medal of its own shape and color. Tutorial and tip cards show a small phone with the place they are about marked on it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-storage",
                symbol: "internaldrive",
                tint: SettingsTint.credits,
                title: String(localized: "See What Takes Space", comment: "What's New"),
                detail: String(localized: "Settings has a Storage page: what the app takes on your device, each reciter you downloaded and how much room they use, and buttons to remove them or clear streamed audio. Removing a reciter now asks first and gives back all of the space, and so do the ones you removed before. Stop a download halfway and the surahs you have stay; the same button brings the rest later. A surah whose download breaks off carries on from where it stopped, a download says so at once when your device is out of room, and its progress counts the surahs of that download.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-fuller-restore",
                symbol: "arrow.clockwise.icloud",
                tint: SettingsTint.credits,
                title: String(localized: "Restores and Resets, Done Right", comment: "What's New"),
                detail: String(localized: "Restore a backup on a new phone and your planner reminder, your glow and your grids come back with it. After Erase Everything, the choices you make next stay as you made them, and Reset Settings keeps the language you chose. Reset Settings also keeps your progress in the tests and sets the search filters back at once, a restore reaches the hadith widgets, and Erase Everything ends a flight under way and deletes your downloaded recitations too, showing you their size first. The Inheritance Calculator asks before it resets. The Prayer Times button in Control Center now follows your city and your settings.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-taps-land",
                symbol: "hand.tap.fill",
                tint: SettingsTint.notifications,
                title: String(localized: "Taps Land in the Right Place", comment: "What's New"),
                detail: String(localized: "Tap a dua reminder and its list opens, the Quran Planner’s reminder opens the Quran tab, and Calculation Method Updated opens the Adhan tab. A second link into the same library opens its own page, a control or a quick action first closes the page in its way, and a Name of Allah opened from a card no longer opens again later. The Travel shelf in the Fortress of the Muslim opens its own duas. A dua that Ask AI cites opens at that dua. On iPad, a page opened from a shared link no longer comes back over the next page you choose, and widening the window keeps the surah or chapter you were reading in front. While selecting ayahs, a tap on an ayah’s note selects the ayah, and Scroll To from the Islam tab’s search reaches a resource lower down the grid.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-settings-hold",
                symbol: "switch.2",
                tint: SettingsTint.appearance,
                title: String(localized: "Settings That Hold Everywhere", comment: "What's New"),
                detail: String(localized: "With Show Arabic off, the Arabic pages keep their tajweed colors and the settings for them stay open to you. Your Custom Prayer Names reach nagging, the sky’s adhan button and Siri. With Haptic Feedback off, the compass is still too, and turning AM and PM off reaches the last places that ignored it. Highlight Words off takes effect in the middle of a surah, the Arabic numbers follow the letter size you choose, and Keep Sheet Open works in your bookmarks and search results. Copy always gives an ayah in its everyday spelling.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ten-years",
                symbol: "calendar",
                tint: SettingsTint.prayer,
                title: String(localized: "Ten Years of Prayers", comment: "What's New"),
                detail: String(localized: "The Prayer Tracker now keeps ten years of what you mark; it used to keep five. If you set so many reminders of your own that iPhone cannot hold them all, your prayers come first and the page tells you so. CarPlay lists the ayahs you bookmarked last.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ask-ai-keeps",
                symbol: "text.bubble",
                tint: SettingsTint.islam,
                title: String(localized: "Ask AI Keeps Your Question", comment: "What's New"),
                detail: String(localized: "Stop an answer before it begins and your question goes back to where you typed it, ready to change. Opened from an article or a search, it looks through everything, whichever library you chose last time. On a flight, asking for prayer times gives the flight’s own times, not those of the city you left.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-voiceover",
                symbol: "ear",
                tint: SettingsTint.credits,
                title: String(localized: "Better With VoiceOver", comment: "What's New"),
                detail: String(localized: "VoiceOver now reaches pause, next and previous on the player, offers the actions of every ayah on a page, and says what each swipe action does. It stays on the welcome, or on a card you opened, until you close it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-asks-first",
                symbol: "hand.raised",
                tint: SettingsTint.appearance,
                title: String(localized: "Asks Before It Removes", comment: "What's New"),
                detail: String(localized: "Swiping away a bookmark that has a note now asks first. So does resetting one surah’s khatm progress, ending a plan you finished, deleting a reminder of your own, and taking a city, a reciter, a riwayah or a translation out of your favorites. The question is a small card where you tapped, no longer an alert in the middle of the screen.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-widget-taps",
                symbol: "hand.tap",
                tint: SettingsTint.prayer,
                title: String(localized: "Tap a Widget, Land on Its Page", comment: "What's New"),
                detail: String(localized: "A tap on any prayer widget, or on the Ramadan countdown, opens your prayer times. The Name of Allah widget opens the name it shows, and the ayah you chose for a widget opens at that very ayah in every riwayah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-filters-together",
                symbol: "line.3.horizontal.decrease.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Filters That Work Together", comment: "What's New"),
                detail: String(localized: "Bookmarks with Makki, Madani or a juz lists only those bookmarks, and in the Hadith tab only the ones from the books you chose. A search for a reciter your settings are hiding offers to show the hidden ones, and the Hadith Encyclopedia lists every match instead of the first 60.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-small-things",
                symbol: "checkmark.circle.fill",
                tint: SettingsTint.credits,
                title: String(localized: "Small Things Set Right", comment: "What's New"),
                detail: String(localized: "Downloaded Only lists the reciters of other riwayat you downloaded. The Your Progress tile in Settings follows a prayer you just marked, and Read Each Hadith In shows the choice in use. The Inheritance Calculator waits for an heir before it shows its notes, the Rakahs tile stays through the morning with the optional times on, a double tap in the welcome no longer skips a page, and the Journal’s days follow the time zone you are in. The Rakah Counter opens on the prayer whose time it is, even when that prayer came in while you were on another tab. A guided dua session starts each dua at the count Hisn al-Muslim gives, such as three or seven times. With a distance chosen, the Masjid and Halal locators still find places in another city you look up. The gold, silver and investments you typed into the Zakah Calculator in an older version are back in the total. In the Hijri calendar, a night such as Laylat al-Qadr is marked on the evening it begins. After a flight the Hijri date is the one where you landed, the Prayer Tracker and the Journal go to the new day when it begins, and a Quran theme you lit keeps its color. And one of something now reads as one: 1 day, 1 lesson, 1 page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-offline-says-so",
                symbol: "wifi.slash",
                tint: SettingsTint.appearance,
                title: String(localized: "Offline Says So", comment: "What's New"),
                detail: String(localized: "Without a connection, the Masjid Locator and the city search now say so and offer Try Again, where they used to say nothing was found. The translations of an ayah have Try Again too, and a picture that did not load on a Quran miracle’s page loads with a tap. A dua’s recitation that cannot load says so, and saving a wallpaper to Photos says whether it worked. Without a connection, City Prayer Times still uses the method of the city’s own region, and a summary that stops part way now says so. With location turned off, the compass and the Masjid Locator say that too and take you to iOS Settings, and a word or a reading that needs the internet no longer stays silent.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-place-kept",
                symbol: "bookmark.fill",
                tint: SettingsTint.quran,
                title: String(localized: "Your Reading Place Is Kept", comment: "What's New"),
                detail: String(localized: "Leave a surah with a search still typed, and Last Read keeps the ayah you were reading. When you go on to another surah, the place you left goes into History. While a whole surah plays, the playing bar bookmarks only an ayah it knows, and words lit by a search no longer follow you into the next surah. In the Hadith tab, the Continue Reading bar measures a book in its own order, the hadith you reached just before leaving the app is kept, and on iPad a book opens on the place you left. In the Quran list, Next, Previous and Choose Surah now keep the place you are leaving, coming back from another tab no longer jumps to an earlier ayah, and a surah opened with the shuffle button stays that surah. Switching to pages while searching opens the page you were reading, not the first match.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-journal-asks",
                symbol: "square.and.pencil",
                tint: SettingsTint.islam,
                title: String(localized: "Your Journal Asks First", comment: "What's New"),
                detail: String(localized: "Close a journal entry with words you have not saved, and it asks before they are lost. If the app is closed while you are still writing, the entry is there when you come back to the Journal. The Dua of the Day now goes through every dua before one comes back, and moving to another dua ends the voice of the last. Writing kept this way is no longer lost by opening another entry first.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-long-hadith-lists",
                symbol: "list.bullet.rectangle",
                tint: SettingsTint.hadith,
                title: String(localized: "Long Hadith Lists, No Freezing", comment: "What's New"),
                detail: String(localized: "Put a long list By Grade, like the hadiths with the most chains, and it stays smooth while it sorts. Searching a narrator’s narrations, or every ayah of a root, keeps up with your typing. In Ask AI, a new question starts a chat of its own, and a chat from your History remembers the city it was about. Opening Ask AI on a source no longer replaces the chat you came from, and Try Again never loses your question.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-dua-scenes-grades",
                symbol: "hands.sparkles.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Every Dua Has a Scene and a Grade", comment: "What's New"),
                detail: String(localized: "Duas now open on a painted picture of where they are said: a sunrise, a front door, the road, a sickbed. In Hisn al-Muslim every dua from a hadith now shows how sound it is, by the grader you chose, and nearly all open that hadith in the Hadith tab. How many times to say each one is corrected, and the source notes are tidied up.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-foundations-course-practice",
                symbol: "square.grid.3x3.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Foundations, Course and Practice", comment: "What's New"),
                detail: String(localized: "Arabic grammar and tajweed now each come in three parts on the Islam tab. Foundations explains every idea on one page, with a picture and a few ayahs. The Course teaches them in order. Practice only asks: a scored test for every chapter, and a drill for each skill. Grammar Foundations and Grammar Practice are new, and Arabic Grammar is now called Grammar Course.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-word-drills",
                symbol: "checklist",
                tint: SettingsTint.islam,
                title: String(localized: "Five New Grammar Drills", comment: "What's New"),
                detail: String(localized: "Grammar Practice now asks about one word of the Quran at a time: is it a noun, a verb or a harf; masculine or feminine; one, two or many; which case it is in; and what changed its ending, like inna, kāna or a harf before it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-numbers",
                symbol: "number",
                tint: SettingsTint.islam,
                title: String(localized: "Arabic Numbers Past Ten", comment: "What's New"),
                detail: String(localized: "The Arabic Numbers page now goes on to eleven, twelve, the tens, a hundred and a thousand, shows how a number is written and said, and reads seven of them from the Quran. Grammar Foundations has a new page, Numbers, on what a number does to the word it counts, and Gender and Number now says what masculine and feminine mean for a thing.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-lesson-slides",
                symbol: "play.rectangle.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Show a Page as Slides", comment: "What's New"),
                detail: String(localized: "Teaching someone? On any page of Tajweed Foundations or Grammar Foundations, tap the slides button at the top to fill the screen with one picture or ayah at a time, in larger type.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tajweed-drawn",
                symbol: "waveform",
                tint: SettingsTint.islam,
                title: String(localized: "Tajweed You Can See", comment: "What's New"),
                detail: String(localized: "The Tajweed Foundations pages now draw their rules: count out each madd, see what your lips do, look at the sound of qalqalah, and see how each kind of stop leaves the meaning. The numbers are counted from the Quran itself. The Madd page now counts a madd lāzim out letter by letter, and every example adds a Read As line that spells it the simple way.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-atlas",
                symbol: "map.circle.fill",
                tint: SettingsTint.islam,
                title: String(localized: "The Atlas", comment: "What's New"),
                detail: String(localized: "Every place on the articles’ maps is now on one map. Tap Makkah, Damascus or Bukhara to see the pages it is in. Find it in Islam Stats under Pictures, where you can also see how sound the hadiths in the articles and duas are.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-painted-wallpapers",
                symbol: "photo.artframe",
                tint: SettingsTint.islam,
                title: String(localized: "Painted Wallpapers", comment: "What's New"),
                detail: String(localized: "Make a Wallpaper now has painted scenes: the Kaaba, al-Aqsa, a still lake, a town at dusk. On a phone the scene shows through a window under your clock. Pick one of 24, choose the colors around it, and add an ayah if you like. Saved shows only for the size you saved.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-start-here",
                symbol: "flag.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Start Here Is a Path", comment: "What's New"),
                detail: String(localized: "If you are new to Islam, the Start Here guide on the Islam tab is now one short path: the steps you have opened are checked, the next one stands out, and the rest wait below it. The Reading Test, the Tajweed Test and Quran Words draw their tiers the same way.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tap-to-close",
                symbol: "hand.tap",
                tint: SettingsTint.appearance,
                title: String(localized: "Tap Outside to Close", comment: "What's New"),
                detail: String(localized: "The Earth, the Moon, the Qiblah compass and the sky now close with a tap anywhere on the background, as a Name of Allah or a letter does, so you no longer have to reach for the X.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-grammar-pictures",
                symbol: "graduationcap",
                tint: SettingsTint.islam,
                title: String(localized: "Grammar Pictures You Can Touch", comment: "What's New"),
                detail: String(localized: "In the Arabic Grammar course, hang the signs of a verb under their bar, try any word against the eight signs to tell a noun, a verb and a harf apart, and see how one root gives both ar-Rahman and ar-Raheem.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-five-verbs",
                symbol: "tablecells",
                tint: SettingsTint.islam,
                title: String(localized: "The Five Verbs, and More on Nouns", comment: "What's New"),
                detail: String(localized: "The Grammar Course has a new lesson, The Five Verbs: why some verbs end in a noon, and when it drops. The noun lessons now cover every job of ة, words like shajar and shajarah (trees and one tree), why ideas like knowledge take al, and which Companions’ names take tanween, with tables to compare at a glance.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-where-they-part",
                symbol: "arrow.triangle.branch",
                tint: SettingsTint.quran,
                title: String(localized: "See Where Similar Ayahs Part", comment: "What's New"),
                detail: String(localized: "Memorizing? Open Similar Ayahs from an ayah. The words an ayah has that yours does not are now colored in every ayah of the list. When the same words go on differently in other ayahs, tap Where They Part for a small map of what comes next in each, so you know where to slow down. Tap a line to find that ayah in the list. The ayah’s other repeated phrases are under Mutashabihat.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-grammar-translated",
                symbol: "globe",
                tint: SettingsTint.islam,
                title: String(localized: "The Grammar Course in 15 Languages", comment: "What's New"),
                detail: String(localized: "Every lesson, quiz and picture of the Arabic Grammar course now reads in all 15 of the app's languages, with each part of a sentence still colored by its job. Many other screens that were still in English are translated too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-fairer-tests",
                symbol: "checkmark.seal",
                tint: SettingsTint.islam,
                title: String(localized: "Fairer Tests", comment: "What's New"),
                detail: String(localized: "In the Tajweed, Reading and Quran Words tests, a question no longer has two right answers, and a review never asks one word twice. A fast double tap no longer scores one answer twice, and reading every tier in Find My Level moves you to the top of the ladder.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-sound-alike-letters",
                symbol: "textformat.size.ar",
                tint: SettingsTint.islam,
                title: String(localized: "Letters That Sound Alike", comment: "What's New"),
                detail: String(localized: "Letter Combinations, at the top of Tongue Twisters, now has two sets. Choose Look Alike for letters that share a shape, or Sound Alike for letters that are close in sound, such as the two kinds of H and the five that bounce.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-level-chains",
                symbol: "arrow.triangle.branch",
                tint: SettingsTint.hadith,
                title: String(localized: "Split Chains Stay Level", comment: "What's New"),
                detail: String(localized: "Where a hadith's chain splits in two, both sides now stay level, so each generation stands beside the same one across from it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hadith-grader",
                symbol: "checkmark.seal",
                tint: SettingsTint.hadith,
                title: String(localized: "Choose Who Grades the Hadiths", comment: "What's New"),
                detail: String(localized: "Scholars often grade the same hadith differently. The app now goes by al-Albānī, and by the next grader where he gave no grade, so every label, filter and chart agrees. When you search, a grade you pick narrows your bookmarks too. Choose another scholar, or all of them, under Hadith Grades in Hadith Settings. Tap a grade to see what each one said. Tap the grade line under a hadith or a dua to learn what their words mean, such as li-ghayrihi, isnād or mawqūf.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-grades-chart",
                symbol: "chart.bar.fill",
                tint: SettingsTint.hadith,
                title: String(localized: "How Each Book Is Graded", comment: "What's New"),
                detail: String(localized: "The chart of how much of each book is sahih, hasan or weak is now on the Hadith tab under the books, and first in Hadith Stats, with the percentages on the bars. Tap a part to open those hadiths. Below it, every book now stands on one shelf, as thick as its hadiths: tap one to open it. Other counts in Hadith Stats show their percentages too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-exact-letters",
                symbol: "equal",
                tint: SettingsTint.quran,
                title: String(localized: "Search Letter for Letter", comment: "What's New"),
                detail: String(localized: "A new Exact Letters button is first in the filters of the Quran, Hadith and Islam searches. Turn it on and every letter counts as you typed it: أن no longer brings ان, and ة no longer brings ه.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-asr-shadow",
                symbol: "sun.max.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "When Asr Begins, and Why It Differs", comment: "What's New"),
                detail: String(localized: "Adhan Stats now draws the shadow of Asr at one length and at two, with the time of each today, who holds each view and the hadiths they rest on.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-duhaa-optional",
                symbol: "sun.horizon",
                tint: SettingsTint.prayer,
                title: String(localized: "Duhaa and the Optional Prayers", comment: "What's New"),
                detail: String(localized: "Duhaa is now shown as the optional prayer it is, with its time, how many rakahs it has and why to pray it. The sunnah prayers, Witr and Tahajjud are explained beside it, and their guides, with those to Taraweeh and Eid, now say where the schools differ. With optional times on, the Compact layout centers its second line under the first. A prayer’s card now lists its rakahs in the order you pray them: the sunnah before, the fard, then the sunnah after.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-charts-follow",
                symbol: "hand.draw",
                tint: SettingsTint.appearance,
                title: String(localized: "Charts That Follow Your Finger", comment: "What's New"),
                detail: String(localized: "The day as a clock and the other round pictures now turn smoothly from anywhere on their ring and stay where you leave them, with a button back to now. What a chart says no longer hides under your finger.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-qiraat-script",
                symbol: "arrow.triangle.merge",
                tint: SettingsTint.quran,
                title: String(localized: "Where They Part and Meet, in Two Scripts", comment: "What's New"),
                detail: String(localized: "In the Qiraat Explorer, each word is written as the first copies had it and, under it, the same bare letters in the script you read today. Open in Quran now sits right under the ayah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-riwayah-text-checked",
                symbol: "checkmark.seal",
                tint: SettingsTint.quran,
                title: String(localized: "The Newer Riwayat, Read Against Print Again", comment: "What's New"),
                detail: String(localized: "The text of the twelve riwayat still marked beta was read against the printed mushafs once more, and about 3,750 words were corrected. Most had lost a shaddah, a long vowel, or the small dot that marks a softened hamzah, and some were two words run together or one word cut in two. Words like قِيلَ now show the small round dot the page prints over their first letter where the reader begins its kasrah with the lips rounded (ishmam), in the seven riwayat that read it so. In Ibn Wardan, Ibn Jammaz, Ruways and Rawh, the must-stop sign and the paired three dots now show where the page has them; before, they showed as the ordinary pause sign. The seven older riwayat were checked the same way, against the printed pages and the publisher's own newer edition, and about 380 places in them were corrected. More than half of those were signs that piled up into a smudge, like the hamzah of شَيۡـٔٗا in Warsh and Qalun, and they draw cleanly now. The colors that mark where a riwayah differs from Hafs follow the corrected words. Every riwayah also shows the small circle over a letter that is written and not read, like the alef of قَالُواْ, the way the printed page does; before, only Hafs showed it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-legend-rules",
                symbol: "list.bullet.rectangle",
                tint: SettingsTint.quran,
                title: String(localized: "Every Tajweed Rule in the Legend", comment: "What's New"),
                detail: String(localized: "The legend shows every color on one screen, each with its own letters beside its name, in Hafs and in the other riwayahs. The book button shows every rule there is, two to a row in its group, each on a word of the Quran in its colors. Tap one for a clear example and what to do, and Show More for the rest. A heavy ikhfaa now colors the heavy letter too, so you can see what makes it heavy. A Highlight Allah switch at the top sets His name in red everywhere in the app at once. The tile for the madds made by a stop now names Madd Līn too, and its card says that Hafs has it, at a stop.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-legend-signs-themes",
                symbol: "signpost.right",
                tint: SettingsTint.quran,
                title: String(localized: "Signs and Themes, Clearer", comment: "What's New"),
                detail: String(localized: "Each stop sign is shown large beside a word it stands on, with how many times it comes in the Quran, and where, for the rare ones. The لا sign has no count, and its card now says why: the print of the mushaf this app follows does not use it. Themes opens on the surah you are reading. The three pages of the legend now look alike, each tile takes the color of its rule, sign or theme, and the pause sign over Allah’s name keeps its own color.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-why-this-rule",
                symbol: "questionmark.bubble",
                tint: SettingsTint.quran,
                title: String(localized: "Why a Rule Applies", comment: "What's New"),
                detail: String(localized: "Tap a word to see the reason behind the tricky ones: a madd that looks connected but is really two words, a raa that turns light when you stop on it, or the strongest qalqalah, on a doubled letter. The card of Allah’s name now says that its first laam is written and not read, and a word’s reading notes now come right under its rules.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-word-under-finger",
                symbol: "hand.point.up.left",
                tint: SettingsTint.quran,
                title: String(localized: "Read a Word With Your Finger", comment: "What's New"),
                detail: String(localized: "On the Tajweed page of a word’s card, the word now stands large in its colors. Slide a finger over it, as you would over a chart, and each letter names itself and the tajweed rules on it. Tap a letter to go through the word from there, and with Letter by Letter open the same slide moves from letter to letter. Each letter’s step now says how the letter sounds, in the words of its own page in the Arabic Alphabet, and a tap on the letter opens that page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-word-stays-in-sight",
                symbol: "pin",
                tint: SettingsTint.quran,
                title: String(localized: "The Word Stays in Sight", comment: "What's New"),
                detail: String(localized: "Scroll down the card of a word and a small copy of the word stays at the top, with its meaning, Listen and Share, and an arrow at each end for the word before and the word after. Tap the small word to go back up.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-simple-letters",
                symbol: "textformat.abc.dottedunderline",
                tint: SettingsTint.quran,
                title: String(localized: "Simple, a Letter at a Time", comment: "What's New"),
                detail: String(localized: "The Simple page of a word’s card can now put a space between the letters, as Arabic Beginner Mode does: turn on Letters Apart under How Simple. It follows Beginner Mode until you change it there. The page also has its own Letter by Letter, over the simple word: each letter’s shape, its sound, where it is said and its marks.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tap-to-explain",
                symbol: "info.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Tap a Rule or a Stop Sign", comment: "What's New"),
                detail: String(localized: "Tap a tajweed rule or a stop sign on the card of a word, or a sign on the road in the Tajweed course, and a small card explains it. It opens on the first tap, and a tap on another rule puts that rule’s card in its place. On a word, the card leads with the exact kind the word is, such as Madd al-Farq, and says which rule it is a kind of. From there you can open all the tajweed rules, all the stop signs, or the lesson that teaches it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-stats-any-city",
                symbol: "mappin.and.ellipse",
                tint: SettingsTint.prayer,
                title: String(localized: "Adhan Stats for Any City", comment: "What's New"),
                detail: String(localized: "Under Place in Adhan Stats, choose Makkah, one of your cities or anywhere on the map to see its day and its year on its own clock. Compare With sets a second city beside it: two suns, both sets of prayer times and how long each fast is.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-same-font",
                symbol: "textformat",
                tint: SettingsTint.quran,
                title: String(localized: "One Arabic Font Everywhere", comment: "What's New"),
                detail: String(localized: "With Same Font Everywhere on, under Arabic Text in Quran, Hadith or Islam Settings, all the Arabic in the app follows your Quran font. Turn it off to keep a font for each. Quran quotes in articles now show your tajweed colors too, with a switch under Arabic Text in Islam Settings.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-say-allaa",
                symbol: "speaker.wave.2",
                tint: SettingsTint.islam,
                title: String(localized: "Say Allaa, Not An Laa", comment: "What's New"),
                detail: String(localized: "The Adhan and Iqamah guides now show how to say the testimony of faith: the noon joins the laam, so it is “allaa”, and they explain why “an laa” is incorrect. The duas that carry the same words are spelled the way they are said.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-settings-headings",
                symbol: "list.bullet",
                tint: SettingsTint.appearance,
                title: String(localized: "Settings Named for What They Hold", comment: "What's New"),
                detail: String(localized: "The settings pages no longer have a section called More. Each group now says what is in it, such as Listening and Practice or Sky and Tracker.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-makkah-madinah-signs",
                symbol: "building.columns",
                tint: SettingsTint.quran,
                title: String(localized: "New Makkah and Madinah Signs", comment: "What's New"),
                detail: String(localized: "Surahs revealed in Makkah and Madinah now wear a clean drawing of the Kaaba in its black kiswah, or of the Prophet’s Green Dome, each in its real colors. Choose Surah no longer shows a scroll bar beside the side numbers, and searching the whole Quran from the page view opens smoothly.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-reading-menu",
                symbol: "book",
                tint: SettingsTint.quran,
                title: String(localized: "Reading Options, One Tap Away", comment: "What's New"),
                detail: String(localized: "The book beside Settings at the top of the reader opens how the Quran looks: List, Pages or Printed PDF, the text sizes, a page’s language, the PDF’s lighting, and the background, from light and dark to gray and sepia. The background you pick there is only for the Quran, so the rest of the app keeps its own; that one is in Appearance. The surah’s name beside them opens Choose Surah, Select Ayahs, buttons to the surah and juz before and after (and in the list, the page), Favorite Surah, Surah Info and Test Mode. Where and when a surah was revealed is in Surah Info.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-player",
                symbol: "play.circle",
                tint: SettingsTint.quran,
                title: String(localized: "A Player That Folds Away", comment: "What's New"),
                detail: String(localized: "The Now Playing bar opens with all its controls. Tap the arrow at its corner to fold it to one line, which keeps play and pause and how far along it is; tap the name to open it again. The X that stops it is there either way. When you play an ayah or a surah, the player says Loading at once, in a sheet too, and an ayah’s Play This button says it as well and then becomes Stop.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-heard-search",
                symbol: "ear",
                tint: SettingsTint.quran,
                title: String(localized: "Search the Quran the Way You Hear It", comment: "What's New"),
                detail: String(localized: "Search in the reader finds Arabic words typed the way they are recited, without the letters that joining drops: نبأ بني finds نبأ ابني. While the whole Quran is still being searched, a small loading mark stands where the count will be, and the X closes the search smoothly.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-menu-rows",
                symbol: "ellipsis.circle",
                tint: SettingsTint.appearance,
                title: String(localized: "Menus at a Glance", comment: "What's New"),
                detail: String(localized: "Menus across the app now put choices side by side, each under its own picture, with the one you have on lit: a tab as a list or a grid, the prayer times’ layout, a page’s language and Arabic fonts, each under its own letter. The Quran’s twelve sorts stand in four named groups. Hold an ayah or a hadith, and Bookmark, Copy and Share come first, with the highlight colors right under them.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-reciter-words",
                symbol: "headphones",
                tint: SettingsTint.quran,
                title: String(localized: "Reciters in Plain Words", comment: "What's New"),
                detail: String(localized: "The list of reciters no longer needs a color key. A reciter who has full surahs only, whose single ayahs play in Murattal, or who has not recorded all 114 surahs says so under the name; everyone else plays it all in their own voice. The Murattal reciters are always in their groups under one heading, and Muhammad Al-Minshawi’s other recording is marked Alternate.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-madd-lengths",
                symbol: "waveform",
                tint: SettingsTint.quran,
                title: String(localized: "How Long Each Madd Is Held", comment: "What's New"),
                detail: String(localized: "The tajweed legend now gives the length of every madd in counts, for the riwayah you read. Compare Qiraat and the card of a word say how long each reader holds it. The hamza on a laam alif is explained again, in your tajweed colors.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-opening-letters",
                symbol: "timer",
                tint: SettingsTint.quran,
                title: String(localized: "The Opening Letters, Counted Out", comment: "What's New"),
                detail: String(localized: "On a surah that opens with letters, like Alif Lām Mīm, Actual Pronunciation now gives each letter a line of its own: how many counts it is held, and how it runs into the next. All the long ones are colored as the six-count madd they are; the mīm used to be colored as a short one. Opening and closing it no longer makes the page jump: the box unrolls in place.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-riwayah-reading-rules",
                symbol: "paintbrush",
                tint: SettingsTint.quran,
                title: String(localized: "Reading Rules in the Other Riwayat (Beta)", comment: "What's New"),
                detail: String(localized: "A riwayah other than Hafs is colored where its printed mushaf colors it, which is where it differs. You can now add the rules of reading as well: every madd, ghunnah and qalqalah, the heavy letters, and the letters that are written and not read, in the colors of Hafs and read from that riwayah’s own spelling. They are drawn softer, so the mushaf’s own colors still stand out, and Full Color shows them at full strength. It is off until you turn on Reading Rules in the tajweed legend, and each rule can still be hidden on its own. Tap a word to see which rules it has. These colors are in beta: they are worked out from the spelling instead of taken from a print, so they may have mistakes.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-reset-screen",
                symbol: "arrow.counterclockwise",
                tint: SettingsTint.appearance,
                title: String(localized: "A Clearer Reset", comment: "What's New"),
                detail: String(localized: "Reset All Settings, at the foot of the Settings tab, now opens a page that shows what each choice keeps and what it deletes before you decide.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-last-listened",
                symbol: "play.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Play Last Listened, Always There", comment: "What's New"),
                detail: String(localized: "The play button in the Quran now always offers the surah you last listened to, by name. In the reader its menu is one plain list, with nothing tucked away under Other Options, and a page about one surah offers that surah only. It picks up where you left off, even if you went on to another surah or ayah without pausing.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-journal-favorites",
                symbol: "star.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Favorites in Your Journal", comment: "What's New"),
                detail: String(localized: "Pinned entries in the Journal are called Favorites now, with the same star as everywhere else in the app. Everything you pinned is still there, above the rest.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-quran-search-spelling",
                symbol: "text.magnifyingglass",
                tint: SettingsTint.quran,
                title: String(localized: "A Sharper Quran Search", comment: "What's New"),
                detail: String(localized: "Search for الصلاة, الزكاة, الحياة or الليل as they are written today and every ayah is listed, though the mushaf spells them its own way. Without leaves those ayahs out too. Type an Arabic word and choose, right above the ayahs, what to list: Word is the word you typed, and Root is every word from its root, so الميزان also finds الوزن and العلم finds يعلمون, each lit in its ayah. Words that only share a few letters with yours are left out. Type a hamza, as in ءالله, and only the words that have it there are lit. Write a place in words, like surah 2 ayah 255, and it goes straight there.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-steady-search",
                symbol: "magnifyingglass",
                tint: SettingsTint.quran,
                title: String(localized: "A Steadier Search", comment: "What's New"),
                detail: String(localized: "Searching no longer blinks to black or jumps around as you type, and the results always begin at the first one. Tap a result inside a surah or a hadith chapter and it opens right there; cancel a search inside a surah and you are back where you were reading. With Ayahs switched off in Search Filters, the search no longer waits on “Preparing ayah search” without end. “juz -1” opens the last juz, and a page or juz that does not exist says so. With two pages open side by side, Find on Page reaches the matches on both. On the Islam tab, a result found in words only the full article has opens the full article, a dua found in Hisn al-Muslim opens at that dua with every match listed, and the first letter typed in Miracles of the Quran no longer flashes an empty page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-simple-four-ways",
                symbol: "square.grid.2x2",
                tint: SettingsTint.quran,
                title: String(localized: "How a Word Changes as You Read", comment: "What's New"),
                detail: String(localized: "Tap a word and open Simple: it shows the word as the mushaf writes it and written simply, on its own, read into the next word, and stopped on. So khayrun becomes khayrul before lakum, and khayr when you stop, spelled with the same marks as everywhere else. A word before a connecting alif is shown with the word after it, because the two are read as one and that alif is not said. The end of an ayah is read into the next one, and it tells you whether the mushaf says to stop there. Anything that comes out the same is shown once, and the letters Simple writes differently or leaves out are underlined in both spellings, here and on the Read As line of the tajweed lessons. Tap a color’s name or a stop sign to learn it, or turn the tajweed colors off right there.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-meaning-in-translation",
                symbol: "character.magnify",
                tint: SettingsTint.quran,
                title: String(localized: "Find the Word in the Translation", comment: "What's New"),
                detail: String(localized: "Wherever a word of the Quran is highlighted, the English that translates it now lights up too: as it is recited, when you double tap it, on the pages in English, and in a root’s ayahs, the Word of the Day, Similar Ayahs, Repeated Phrases and the words the qiraat read differently. It works in Saheeh International and The Clear Quran.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-exact-tajweed-colors",
                symbol: "paintpalette",
                tint: SettingsTint.quran,
                title: String(localized: "More Exact Tajweed Colors", comment: "What's New"),
                detail: String(localized: "A few letters of the Quran wore the wrong tajweed color or none. The silent alif of words like شَيۡـٔٗا is now marked as silent, the small noon of نُـۨجِي shows that it is hidden, and the long vowel inside لِيَسُـُٔواْ shows its own color instead of one color over the whole word. In ٱللَّهۡوِ and ٱللَّهَبِ, which only look like the name of Allah, the first laam is now gray: it is not said. In ٱلۡأٓخِرَةِ and words like it, gold now colors the long alif alone and not the laam beside it, in every riwayah and every Quran font. The ط of بَسَطتَ and the three words like it is no longer gray, as in the printed tajweed mushaf: it is half read, and its card says so. At the end of an ayah, the shaddah of a doubled bouncing letter, as in وَتَبَّ, takes the color with its letter.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-signs-in-every-font",
                symbol: "character.textbox",
                tint: SettingsTint.quran,
                title: String(localized: "Every Sign Right in Every Quran Font", comment: "What's New"),
                detail: String(localized: "In the Indopak, Hijazi, Kufi and Basic fonts, words like هُدٗى, غَفُورٞ and عَظِيمٖ could show another mark than their tanween. They now show the right one, and so does an ayah you copy or share to another app. In every font, marks now stand clear of each other and over their own letter, also in the other riwayat, the hadiths and the duas: the kasra under a yaa no longer runs into its dots. With Hide Dots on, every letter shows its vowel again. Home Screen widgets now use the Arabic font you chose, Kufi and Hijazi included.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-duas-in-arabic",
                symbol: "text.magnifyingglass",
                tint: SettingsTint.islam,
                title: String(localized: "Find a Dua by Its Words", comment: "What's New"),
                detail: String(localized: "Search on the Islam tab now finds the duas themselves, by their Arabic, how they sound or what they mean, and opens the page on the one you tap. Arabic can be typed without its vowel marks, on the Dua and Dhikr pages too. The ayahs in Hisn al-Muslim, such as Ayat al-Kursi and the last three surahs, are now written exactly as they are in the mushaf.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-opens-where-left",
                symbol: "clock.arrow.circlepath",
                tint: SettingsTint.quran,
                title: String(localized: "Opens Where You Left It", comment: "What's New"),
                detail: String(localized: "Double tap a word in the Quran and its card opens on the tab you used last, such as Tajweed or Grammar. The Hijri Date Converter, the Prayer Tracker’s Insights and Your Stats come back the way you left them too. iCloud Backup now carries these and more of your choices to a new phone.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-page-find-scope",
                symbol: "doc.text.magnifyingglass",
                tint: SettingsTint.quran,
                title: String(localized: "Search the Page, the Surah or the Quran", comment: "What's New"),
                detail: String(localized: "Searching in page mode has one switch for where to look: Page, Surah or Quran, each showing how many matches it holds. The arrows step through them, while you type too, in the list and on the pages, and turn the pages for you. Word or Root is there too, and in the search inside a surah, and it now sits at the top of the Quran tab's results and of Search Filters, with Word as the default.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-search-filters",
                symbol: "slider.horizontal.3",
                tint: SettingsTint.quran,
                title: String(localized: "Search Filters at a Glance", comment: "What's New"),
                detail: String(localized: "The Search Filters sheet in the Quran, Hadith and Islam tabs is one short page now. Each filter is a single row that shows what it is set to, and the long lists, such as the surahs, the books and the gradings, open on a page of their own. Nothing was taken away.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-quran-spelling",
                symbol: "text.book.closed",
                tint: SettingsTint.quran,
                title: String(localized: "Spelled as the Quran Spells It", comment: "What's New"),
                detail: String(localized: "Words of the Quran now keep the mushaf’s own spelling outside the reader too: in the names of Surah Ali Imran and the juz, the differences between the qiraat, the tajweed lessons and the dictionary form on a word’s card. A letter with no vowel wears the mushaf’s own sukoon there, and the small circle is kept for letters that are not said. In Abu Amr’s reading of 63:10, the small waw of وَأَكُـۥنَ now stands where the printed copy has it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-cleaner-arabic",
                symbol: "character.book.closed",
                tint: SettingsTint.islam,
                title: String(localized: "Arabic That Reads Cleanly", comment: "What's New"),
                detail: String(localized: "Duas no longer stretch their letters out of shape, so every yaa keeps its dots in place. Each juz in the Quran list is named once, on one line: tap the name to switch between Arabic and English letters. In the grammar course, a sentence's parts move to a second line instead of being cut short.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-arabic-in-english",
                symbol: "text.alignleft",
                tint: SettingsTint.islam,
                title: String(localized: "Even Lines Around Arabic", comment: "What's New"),
                detail: String(localized: "Where an article or a tafsir quotes Arabic inside the English, the lines around it now keep the same spacing as the rest of the page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-side-by-side",
                symbol: "rectangle.split.2x1",
                tint: SettingsTint.islam,
                title: String(localized: "Color Marks Only What Is Right", comment: "What's New"),
                detail: String(localized: "When an article sets two things side by side, such as the two wordings of the Shahaadah, both look the same. Only when one is right and the other wrong, like a sound hadith beside a weak one, is the right one in color.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-hadith-letters",
                symbol: "textformat",
                tint: SettingsTint.hadith,
                title: String(localized: "Beginner Mode and Hide Dots for Hadith", comment: "What's New"),
                detail: String(localized: "The Quran's letter switches now work in the hadith books too. In Hadith Settings, under Arabic Text, Arabic Beginner Mode spaces out the letters of every narration, and Hide Dots draws them without their dots.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-islam-arabic-size",
                symbol: "textformat.size",
                tint: SettingsTint.islam,
                title: String(localized: "A Size for the Arabic of Duas and Dhikr", comment: "What's New"),
                detail: String(localized: "Islam Settings, under Arabic Text, now sets how large the Arabic of the duas, the dhikr, the tasbih and the 99 Names reads. The Text Size that enlarged the whole Islam tab is gone: the tab follows your phone's text size. The Arabic Alphabet's size slider now grows the letters along its whole length.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-names-full-screen",
                symbol: "arrow.up.left.and.arrow.down.right",
                tint: SettingsTint.islam,
                title: String(localized: "A Clearer 99 Names Full Screen", comment: "What's New"),
                detail: String(localized: "Tap a Name of Allah and it now stands on a card of its own, as large as the screen allows, with its meaning beside it, then its description and the names it is also called by. View First Found names the ayah it opens.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-true-previews",
                symbol: "eye",
                tint: SettingsTint.quran,
                title: String(localized: "Previews That Match Your Reading", comment: "What's New"),
                detail: String(localized: "The Off and On pictures in Quran and Hadith Settings now show the Arabic as you read it: turn on Hide Dots and every other preview loses its dots too, with your tajweed colors and Beginner Mode as you set them. The Sky and the page and juz divider pictures now look like the real screens, and Test Mode's page shows that the surah's name at the top of the reader turns it on and off.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-your-stats-ready",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.appearance,
                title: String(localized: "Stats Pages Open Ready", comment: "What's New"),
                detail: String(localized: "Every Stats page and every In Pictures page, like Duas in Pictures, now opens with its pictures already in place, and switching from one Stats page to another lands on the whole page instead of one that fills in a moment later.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-learn-more",
                symbol: "chevron.down.circle.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Learn More, From the Top", comment: "What's New"),
                detail: String(localized: "The 99 Names, Dhikr, Duas, the Hijri Date Converter, the Zakah Calculator and the Inheritance Calculator now have a Learn More button in their top card. It takes you straight down to the explanation at the end of the page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-large-text-right-to-left",
                symbol: "textformat.size",
                tint: SettingsTint.appearance,
                title: String(localized: "Tidier in Large Text and in Arabic", comment: "What's New"),
                detail: String(localized: "At the largest text sizes, the card with your city and the Qiblah and the buttons to the next surah or chapter keep their words whole. In Arabic and Urdu, the arrows to a masjid point the right way, the welcome pages slide the right way, and a picture you zoom follows your finger. A saved Ayah of the Day in Urdu reads from the right, the plane on a flight’s card sits on its own line, the dhikr ring starts at the top and the bars of your age in Hijri years start from the right. At the largest text sizes, the Hijri Calendar’s day numbers and a dua’s capsules keep their words whole. VoiceOver names the tasbih’s buttons and the stop button. With a large iPhone text size, the A buttons and Larger English Text work again, in the Quran and in the hadith books. In Arabic and Urdu, the dates under the moon’s month line stand at the right ends.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-icons-older-ios",
                symbol: "iphone",
                tint: SettingsTint.appearance,
                title: String(localized: "No More Missing Icons", comment: "What's New"),
                detail: String(localized: "The stories of Zakariyya, Yahya, Maryam and Isa showed an empty space where their icon belongs, and so did Fajr, Today, the duas and a few other places on iOS 16, and Arabic Text in Settings on iOS 17. Every one of them now has its icon.", comment: "What's New")
            ),
        ]),
        WhatsNewRelease(version: "4.6.9", items: [
            WhatsNewItem(
                id: "4.6.9-other-languages",
                symbol: "globe",
                tint: SettingsTint.quran,
                title: String(localized: "The Quran in 63 Languages", comment: "What's New"),
                detail: String(localized: "Read the meaning of the Quran in your own language: under the Arabic, in page mode, in search, in your widgets and when you share an ayah, with the translator named and any footnotes a tap away. If the app is in your language, the Quran tab offers it to you the first time you open it, and you can choose any language in Quran Settings. The text is fetched once and stays on your phone, so it works offline after that.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-english-translations",
                symbol: "character.book.closed.fill",
                tint: SettingsTint.quran,
                title: String(localized: "More English Translations", comment: "What's New"),
                detail: String(localized: "Read Hilali & Khan, Yusuf Ali, Pickthall, Rowwad or Mubarakpuri beside the two translations already in the app. Choose one under English Text in Quran Settings and it stays on your phone. The same page now says what Saheeh International and the Clear Quran are each best at, and why they are worth reading together.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-translation-audio",
                symbol: "person.wave.2",
                tint: SettingsTint.quran,
                title: String(localized: "Hear the Meaning After Each Ayah", comment: "What's New"),
                detail: String(localized: "At the top of the Reciters page, choose a language for Translation Audio. Each ayah is recited in Arabic and then its meaning is read to you in that language, or you can listen to the meaning alone. There are 19 languages, with repeats, ranges and skips working as they always have. It streams, so it needs a connection.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-you-in-numbers",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.appearance,
                title: String(localized: "You in Numbers", comment: "What's New"),
                detail: String(localized: "Your own days in the app, drawn. Open it from Settings to see your year in squares and by the moon, your days against the sky, your prayers as a star, a wheel and a row of moons, your way through the mushaf, the Companions behind the hadiths you read, your dhikr as beads and a river, and the milestones behind you. It sets this month beside the last, and shows what goes with a Fajr on time. Tap any day to see all of it. From now on the app counts your time, reading, listening and what you open for it, only on your device, and you can turn that off or erase it under What Is Recorded.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-islam-in-pictures",
                symbol: "chart.pie.fill",
                tint: SettingsTint.islam,
                title: String(localized: "The Islam Tab in Pictures", comment: "What's New"),
                detail: String(localized: "Arabic & Tajweed, Worship & Remembrance and the Tools are drawn now, behind an In Pictures row on each page. See how often every letter comes in the Quran and where in the mouth it is said, the Quran's words as a night sky, a wheel of tajweed rules, the Names of Allah that close an ayah together, the hours when a dua is answered, the shape of a prayer from its first takbeer, and your own dhikr, practice and journal. Touch any picture to read it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-calculators-in-pictures",
                symbol: "divide.circle.fill",
                tint: SettingsTint.islam,
                title: String(localized: "A Family Tree That Divides", comment: "What's New"),
                detail: String(localized: "In the Inheritance Calculator, tap a relative on a family tree and watch the estate divide again, with the ayah behind each share. The Zakah Calculator shows one part in forty, how large the nisab is and what a herd owes. The Hijri Date Converter shows the month's moons, how Ramadan walks back through the seasons, and how old you are by the moon.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-wallpaper-maker",
                symbol: "photo.on.rectangle.angled",
                tint: SettingsTint.islam,
                title: String(localized: "Make Your Own Wallpaper", comment: "What's New"),
                detail: String(localized: "At the top of Islamic Wallpapers, choose one of seven patterns and eight sets of colors, add words from the Quran or a dhikr if you like, and save it at the full size of your phone's screen or a computer's.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-around-you",
                symbol: "scope",
                tint: SettingsTint.islam,
                title: String(localized: "Masjids and Halal Food Around You", comment: "What's New"),
                detail: String(localized: "In the Masjid Locator and the Halal Food Locator, the round button above the results shows every place by its direction and distance from you, with how many steps the walk is. Hair salons and barbers no longer appear among the masjids.", comment: "What's New")
            ),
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
                title: String(localized: "The Earth and Moon at a Glance", comment: "What's New"),
                detail: String(localized: "At a Glance on the Adhan tab is simpler, with fewer tiles and shorter words, and opens with the Earth and the Moon side by side. The Earth shows your city, your home when you are away, the shortest way to Makkah and how far it is, and where it is night right now. Tap it and the place you touch stays under your finger as you turn it, pinch to zoom in where your fingers are, and see which way your phone is pointing. Tap the Moon to see tonight's moon up close.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-qibla-full-screen",
                symbol: "location.north.line.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "The Qiblah Compass, Full Screen", comment: "What's New"),
                detail: String(localized: "Touch and hold the compass beside your city on the Adhan tab to see it full screen, with a bigger needle and your Qiblah and distance to Makkah under it. The Qiblah tiles in At a Glance open it too.", comment: "What's New")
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
                detail: String(localized: "Settings that change how something looks now show you, off and on, before you choose. The six prayer layouts, the skyline, the sky, the glow, Liquid Glass, side numbers, page dividers, article length and the place of the hadith chain are small pictures in your own colors. Text settings such as Hide Tashkeel, Beginner Mode, Tajweed Colors and Highlight Allah show the same words both ways, in your own font and size, and the prayer notification settings show a Maghrib notification as it will read.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-home-screen-menu",
                symbol: "square.grid.2x2",
                tint: SettingsTint.appearance,
                title: String(localized: "Hold the App Icon", comment: "What's New"),
                detail: String(localized: "Touch and hold Al-Islam on your Home Screen to go straight to the ayah you were reading, the Qiblah, the Tasbih Counter or a search of the Quran. The Qiblah button in Control Center now opens the compass every time, too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-undo-and-hold",
                symbol: "arrow.uturn.backward",
                tint: SettingsTint.appearance,
                title: String(localized: "Undo, and Safer Erasing", comment: "What's New"),
                detail: String(localized: "Delete a note on an ayah or a hadith, a saved reflection or an Ask AI conversation and an Undo waits at the top of the screen for a few seconds. The big erases, such as Erase Everything or resetting your khatm, now ask you to press and hold until a ring closes, and letting go early changes nothing. Resetting your khatm used to happen at one tap, and Extra beside it could set it off.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-pulse",
                symbol: "checkmark.circle",
                tint: SettingsTint.appearance,
                title: String(localized: "See and Feel That It Worked", comment: "What's New"),
                detail: String(localized: "Bookmark an ayah, favorite a surah or a hadith, or mark a prayer and its icon gives one small pulse, with a tap you can feel. Copying anything, anywhere in the app, now says Copied.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-apple-watch",
                symbol: "applewatch",
                tint: SettingsTint.appearance,
                title: String(localized: "Apple Watch, Redesigned", comment: "What's New"),
                detail: String(localized: "Every page on Apple Watch is smaller, clearer and needs far less scrolling, on the small watches and the large ones. The Adhan tab opens with the sky, the countdown and today's prayers together. Duas show their Arabic and meaning again, and tapping a bookmark, a favorite surah or a letter of the alphabet opens its page. Long lists of articles and lessons fold into groups, and Settings is one short list whose pages fit the screen. The dots that mark the tabs no longer sit on top of what you read, and Arabic on the watch follows the Arabic font you chose on your iPhone.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-big-screens",
                symbol: "ipad.landscape",
                tint: SettingsTint.appearance,
                title: String(localized: "Made for iPad and Mac", comment: "What's New"),
                detail: String(localized: "The app now uses the whole screen. The Adhan tab shows your prayer times beside your tracker and At a Glance, the lists at the side are wider, and text keeps a comfortable width for reading. Articles, pages and search results open beside the list instead of covering it, the Islam tab has its search at the side, and English text in the Quran can be set larger. Make a window narrow or wide and it keeps your surah, hadith or page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-keyboard-menus",
                symbol: "keyboard",
                tint: SettingsTint.appearance,
                title: String(localized: "Keyboard Shortcuts on iPad and Mac", comment: "What's New"),
                detail: String(localized: "Press Command and 1 to 5 to change tabs, Command-F to search, Command-Plus and Command-Minus to change the text size, and Space to play or pause the recitation. They are all in the menu bar too.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-page-spacing",
                symbol: "text.justify",
                tint: SettingsTint.quran,
                title: String(localized: "Evenly Spaced Quran Pages", comment: "What's New"),
                detail: String(localized: "In the Quran's page view, the few ayahs that end or begin a surah on a page no longer have their words spread far apart. A page of short surahs now reaches the top and bottom like every other page, with its lines spread evenly down it. A highlighted ayah now sits in a rounded shape with even room above and below its words and a little room past its number, and a bookmark's small mark sits centered over the number.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-arabic-font-everywhere",
                symbol: "character.book.closed",
                tint: SettingsTint.quran,
                title: String(localized: "Your Arabic Font, Everywhere", comment: "What's New"),
                detail: String(localized: "All Arabic around the Quran and the hadiths is now in the Arabic font you chose in Settings: tafsir, narrators and grades, reciters and riwayat, the tajweed rules, and the words quoted in articles and lessons. Lines with Arabic in them are evenly spaced, and a lesson's Arabic name moves under its title when the two do not fit on one line.", comment: "What's New")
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
                title: String(localized: "Every Prayer on One Line", comment: "What's New"),
                detail: String(localized: "Prayer times now start in Compact Rows, with up to six prayers on one line, and with optional times on they share two even lines. Tap a prayer for a cleaner card with its name, what it means, and its rakahs side by side. The other layouts are still in the ⋯ menu.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-pause-for-today",
                symbol: "moon.zzz",
                tint: SettingsTint.prayer,
                title: String(localized: "Pause Notifications for Today", comment: "What's New"),
                detail: String(localized: "Touch and hold a prayer's bell, or open the ⋯ menu on the Adhan tab, to pause nagging, the reminders before a prayer, or every prayer notification until the next Fajr. Prayer notifications have Pause for Today and Notification Settings buttons too, and a line under the prayer times shows what is paused, with Resume.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-chart-scrub",
                symbol: "chart.xyaxis.line",
                tint: SettingsTint.appearance,
                title: String(localized: "Touch a Chart to Read It", comment: "What's New"),
                detail: String(localized: "Slide your finger across any chart in the app, from the year of prayer times to Hadith and Quran in Numbers, to see the exact value under it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-day-and-night",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.prayer,
                title: String(localized: "The Day in Numbers", comment: "What's New"),
                detail: String(localized: "Open In Numbers from the top of the Adhan tab, from the full-screen sky, or from Daylight, Fasting, Night or Last Third in At a Glance. It shows the day as a clock in the sky's own colors, how high the sun is with each prayer where it falls, how the day and the night divide, how long each prayer's time lasts, how a shadow grows until Asr, and the sun's path across your sky with the Qiblah. In the Moon view, slide along the month's light to move through the days, and the Rakaah Guide now draws each prayer's rakahs as blocks with their count.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-full-sky",
                symbol: "arrow.up.left.and.arrow.down.right",
                tint: SettingsTint.prayer,
                title: String(localized: "The Sky, Full Screen", comment: "What's New"),
                detail: String(localized: "Tap the sky on the Adhan tab and it fills the screen. Drag across it to move the sun, or at night the moon, along its path past every prayer, up to a day back or ahead. It stays where you leave it until you tap Back to Now. Tap once for only the sky, tap the moon to see it up close, and open In Numbers for the charts.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-prettier-sky",
                symbol: "sun.haze",
                tint: SettingsTint.prayer,
                title: String(localized: "A Prettier Sky", comment: "What's New"),
                detail: String(localized: "The sky on the Adhan tab now glows around the sun, with rays of light and lit clouds at dawn and sunset and soft dunes behind the skyline. By day clouds drift past, the pyramids and the mosque cast shadows that are long in the morning, short at Dhuhr and long again by Asr, and a plane crosses now and then. After sunset the mosque's lamps come on, and at night you see the Milky Way, stars that move as the hours pass, and a shooting star now and then. Drag the sun to watch it all go by: you feel a tap at each prayer, and a ring marks the next one. Rings also spread from the minaret while the adhan plays in the app. In Arabic and Urdu the sun now follows your finger. Fajr, Sunrise, Asr and Maghrib have richer colors, on the sky widgets too, and Sky Fills the Screen fades from blue through rose to dusk. If you chose your own Sky Colors, they stay as they are.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-quran-in-pictures",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.quran,
                title: String(localized: "The Quran in Pictures", comment: "What's New"),
                detail: String(localized: "Open In Numbers from the top of the Quran tab. It draws the whole mushaf as a wheel you can turn with a finger, explains what a manzil, juz and hizb are, and shows the seven manzils as a week's reading, every page as a mosaic, where the middle falls, the surahs on a spiral in the order they came down, how the 114 surahs open, the basmalah, every ayah's length, the letters that open 29 surahs, the 15 places of prostration, and the ayahs said again word for word. Tap a surah, page or ayah there to open it. A surah's info now shows where it stands in the mushaf, in the week's reading and in the order of revelation, and its ayah lengths chart draws full columns.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-qiraat-in-pictures",
                symbol: "point.3.connected.trianglepath.dotted",
                tint: SettingsTint.quran,
                title: String(localized: "The Qiraat in Pictures", comment: "What's New"),
                detail: String(localized: "Open Qiraat in Numbers from the 10 Qiraat article, or from the end of The Quran in Numbers. It draws the ten imams and their twenty narrators as a flower, the years they lived, the Companions behind them, the cities they taught in and where each is recited today, every place they part and what changes there, who reads with whom as a sky of stars, how each tilts and lengthens a vowel, and where each ends its ayahs. Slide a finger across a picture to read it, and tap to open what it shows. Each imam's and narrator's page now shows who reads closest to him.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-madds-of-the-ten",
                symbol: "waveform.path",
                tint: SettingsTint.quran,
                title: String(localized: "The Madds of the Ten", comment: "What's New"),
                detail: String(localized: "Open The Madds of the Ten from the 10 Qiraat article to see how many counts each reader holds a long vowel: the joined, the separated and the necessary madd, and Warsh's own two. It explains when Warsh stretches a long vowel after a hamzah, where he keeps it at two, and where a stronger madd takes over, with the words from the Quran. Each imam's and narrator's page shows his own counts, and the Qiraat Explorer lists the madds of every ayah and how long each reader holds them.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-qiraat-explorer-drawn",
                symbol: "point.topleft.down.to.point.bottomright.curvepath",
                tint: SettingsTint.quran,
                title: String(localized: "The Qiraat Explorer, Drawn", comment: "What's New"),
                detail: String(localized: "Every ayah in the Qiraat Explorer now opens with its riwayat drawn as threads that run together and part where a word is read another way. Letter by Letter sets the readings of a word in columns, down to the vowel. Further down, find another place from the ayahs of the surah, the 114 surahs or the kind of change, and Compare Two shows how often the two agree and where their chains meet. Real Differences now has 647 ayahs it had missed, such as 2:10, and leaves out 509 where a word is only tilted (imalah) or spelled another way. A changed word before a pause sign keeps its color.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-in-pictures",
                symbol: "chart.bar.xaxis",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadith in Pictures", comment: "What's New"),
                detail: String(localized: "Open In Numbers from the top of the Hadith tab. Its four parts, Books, Hadiths, Chains and Narrators, draw every book as a spine on one shelf, where the compilers came from, which books share hadiths, how books are graded, how long hadiths are and the longest stories among them, the roads most hadiths travelled from teacher to student, and every narrator in rings by generation. Each book has an In Numbers page of its own too, on its card. Tap anything drawn there to open it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-narrator-streams",
                symbol: "person.3.sequence",
                tint: SettingsTint.hadith,
                title: String(localized: "Teachers and Students of Every Narrator", comment: "What's New"),
                detail: String(localized: "A narrator's page now draws who they heard hadiths from and who they passed them on to, each as a stream as wide as the narrations it carried. Tap a name to read the narrations between the two or to open that narrator's page.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-hadith-chain-or-text",
                symbol: "link",
                tint: SettingsTint.hadith,
                title: String(localized: "Search the Chain or the Text", comment: "What's New"),
                detail: String(localized: "A hadith search can look in the chain of narrators only, or in the hadith's words only: tap Chain and Text at the start of the filters over the results. It works in the Hadith tab, inside a book and inside a chapter, in Arabic and in English. A hadith opened from a search also lands with its chapter heading already above it, with no slide afterwards.", comment: "What's New")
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
                detail: String(localized: "The cards at the top of the libraries are shorter, with no Show More button, and a hadith book's Show More opens its story, its name and how long its chains are in one tidy column. The 99 Names page opens with the name Allah above the names. Need a Hand? leaves a tab's top row once you have opened it; it stays in the ⋯ menu, and that tab's settings bring the button back. Cards side by side are now always the same height, from a grammar lesson's new words to the Arabic letters and the qiraat charts. Over a search's results, the count of hadiths and books, or of ayahs and surahs, always stands at the end of the heading's line. Moving to the next surah or hadith chapter, or opening an ayah or a hadith, now leaves a little space under the bar at the top.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-side-numbers",
                symbol: "list.number",
                tint: SettingsTint.appearance,
                title: String(localized: "Numbers Down the Side", comment: "What's New"),
                detail: String(localized: "Long lists, like a surah's ayahs, a book's chapters and a chapter's hadiths, now show small numbers down the right edge to jump straight to a place, with a thin bar at the top showing how far down you are. Turn them off with Show Side Numbers in Appearance settings.", comment: "What's New")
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
                id: "4.6.9-dua-cards",
                symbol: "hands.sparkles",
                tint: SettingsTint.islam,
                title: String(localized: "Prettier Duas and Dhikr", comment: "What's New"),
                detail: String(localized: "Every dua and dhikr is laid out like an ayah now: where it comes from and a play button on top, the Arabic large and easy to read on the right, then how to say it and what it means. Each dhikr has a card of its own, and the Dua of the Day matches.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-arabic-practice",
                symbol: "checklist",
                tint: SettingsTint.islam,
                title: String(localized: "A Clearer Arabic Practice", comment: "What's New"),
                detail: String(localized: "Arabic Practice gives each drill a row of its own with its Arabic large beside it. The steps of the Reading Test climb across the top and light up as you pass them, and the page tells you which one to take next.", comment: "What's New")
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
                id: "4.6.9-opening-basmalah",
                symbol: "character.book.closed.fill.ar",
                tint: SettingsTint.quran,
                title: String(localized: "The Basmalah in Every Riwayah", comment: "What's New"),
                detail: String(localized: "In Warsh, Qalun and the other riwayat that do not number the basmalah, the line above a surah showed the words that follow it in al-Fatihah. It is the basmalah again.", comment: "What's New")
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
                id: "4.6.9-compact",
                symbol: "rectangle.compress.vertical",
                tint: SettingsTint.hadith,
                title: String(localized: "A Cleaner Compact View", comment: "What's New"),
                detail: String(localized: "Compact now shows just the ayah or the hadith, with its chain and similar ayahs a tap away in the ⋯ menu. Search inside a surah or a hadith chapter with Compact on, and the matches are short rows in one list, as they are when you search the whole Quran or all the hadiths. Turning Compact on or off keeps your place, and hadith search results now have larger text.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.6.9-matching-rows",
                symbol: "rectangle.stack",
                tint: SettingsTint.hadith,
                title: String(localized: "Hadiths Laid Out Like Ayahs", comment: "What's New"),
                detail: String(localized: "A hadith's note now sits above its text in a card, as an ayah's does, and shows in Compact too. A bookmarked hadith keeps its last-read mark, and a hadith being read aloud is highlighted like a reciting ayah. Similar hadiths and the other lists of hadiths now show the whole hadith, with its ⋯ menu, swipes and note. The labels under a hadith's number, such as Sahih and Agreed upon, are smaller, so its words start sooner.", comment: "What's New")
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
                id: "4.6.9-choose-surah-grid",
                symbol: "square.grid.2x2",
                tint: SettingsTint.quran,
                title: String(localized: "Choose Surah as a Grid", comment: "What's New"),
                detail: String(localized: "Choose Surah now shows a grid or a list, whichever the Quran tab is set to. It opens on the surah you are reading, in any sort order. The juz numbers down the side also work again when the Quran tab is a list sorted by juz.", comment: "What's New")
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
                detail: String(localized: "Nine books now show their compilers' own chapter headings above the hadiths they gather, such as al-Bukhari's \"How the Divine Revelation Started\", set between two thin lines, like the page and juz dividers in a surah, with the English under the Arabic. Where al-Bukhari opens a chapter with a verse or a saying, Show More reveals it, and the chapters a book leaves untitled show no heading at all. Searching a book finds its headings too, and Show Chapter Headings in Hadith Settings, under Reading View, turns them off. Long chapter names are never cut short now: the bar at the top of a chapter, the chapter list and the Previous and Next buttons all show the full name, with the Arabic name under it. A book's chapter list now gives each chapter's hadiths as \"8-58 • 51 Hadiths\".", comment: "What's New")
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
