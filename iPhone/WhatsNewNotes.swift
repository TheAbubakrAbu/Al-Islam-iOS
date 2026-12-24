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
                detail: String(localized: "The app now comes in Multicolor: the Adhan tab is gold, Quran green, Hadith blue, and Islam gold and green. Each prayer also has the color of its time of day. Prefer one color everywhere? Pick it under Appearance in Settings, where Multicolor is too. Custom Colors there can also put Al-Islam’s yellow and green glow on every tab.", comment: "What's New")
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
                detail: String(localized: "Where you left off now comes first, then the last surah and ayah you listened to, then the Ayah of the Day. Tap one and it opens up in place, with small buttons to open it, play it and more; the Hadith tab’s summary works the same way. The sort is a button beside Surahs that shows whether it is ascending or descending, so more surahs fit on the screen. A star marks only your favorites; hold a surah to add one. Today and Random Surah are in the ⋯ menu, and earlier ayahs are in History.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-calmer-reader",
                symbol: "text.book.closed.fill",
                tint: SettingsTint.quran,
                title: String(localized: "More Room to Read the Quran", comment: "What's New"),
                detail: String(localized: "The list and the pages now look the same, with room for more of the Quran. Search is a button at the top, beside Settings. At the bottom, between the Legend and play, are the page and the juz, each with a small ring that fills as you read; tap one to jump, in the list too, and the qiraah joins them when you read another one. The name at the top also says what it means, how many ayahs it has, and whether it came down in Makkah or Madinah. To keep the search at the bottom instead, tap the name, then Reading Options.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-menu-play",
                symbol: "play.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Play from an Ayah’s Menu", comment: "What's New"),
                detail: String(localized: "Every ayah’s menu now has Play This, Range and By Word side by side, whether you tap its ⋯ or hold it in a list. In the reader, More Actions has the rest of the ways to play, and a double tap on an ayah still plays it.", comment: "What's New")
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
                detail: String(localized: "The countdown on the Adhan tab now has a button in its corner that switches between Horizon and Dial. Dial puts the time left inside a ring of the day’s sky: turn it to look ahead, and let go to come back to now. Horizon, Dial and None are also side by side in the ⋯ menu. Clouds, rain and snow now move over the countdown alone, so nothing falls behind your prayer times. With Weather on, the countdown also shows UV, humidity, wind or the chance of rain where there is room.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-time-format",
                symbol: "clock",
                tint: SettingsTint.prayer,
                title: String(localized: "12 or 24 Hours, With or Without AM and PM", comment: "What's New"),
                detail: String(localized: "Times follow your iPhone until you choose otherwise under Time Format in Prayer Settings. The app, its notifications, widgets and Apple Watch all change together. Compact Rows now says AM and PM and keeps a traveler’s prayers on one line, Simple Grid has larger times, and Two Columns fills the left side first.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-one-spelling",
                symbol: "character.book.closed.fill",
                tint: SettingsTint.islam,
                title: String(localized: "One Way to Write Arabic in English", comment: "What's New"),
                detail: String(localized: "Arabic words in English now show exactly which letters they have: ṣ, ḥ, ṭ and ʿ are not s, h, t and nothing, and ā, ī and ū are long. Sūrahs, duʿāʾs, articles and the 99 Names all follow it, and the prayers keep their everyday names, like Dhuhr and Isha. Search still finds a word however you type it: saheeh, sahih or ṣaḥīḥ.", comment: "What's New")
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
                id: "4.7.0-letter-spellings",
                symbol: "textformat.abc",
                tint: SettingsTint.islam,
                title: String(localized: "Every Way a Letter Is Written", comment: "What's New"),
                detail: String(localized: "Open any letter of the Arabic alphabet and Ways to Write It shows the spelling this app uses beside the everyday one, the one in academic books and the one people text. Where the spelling misleads, the page says so: ظ is written like a z, but its sound is a heavy th. The switches that write out the tanween and the shaddah are now beside the forms they change.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-transliteration",
                symbol: "text.word.spacing",
                tint: SettingsTint.quran,
                title: String(localized: "A New Transliteration of the Quran", comment: "What's New"),
                detail: String(localized: "The English letters under each āyah are now made from the Arabic itself, one word for each Arabic word, so they match the word cards. Duʿāʾs, titles, names and hadith chapter headings also show their vowel marks in Arabic, and the Arabic of every duʿāʾ was checked against the hadith books.", comment: "What's New")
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
                detail: String(localized: "A surah’s words and letters now read the same on its facts, in Quran Stats, in Your Stats and on Letters in the Quran: 77,430 words and 322,604 letters in all. Each tajweed rule has one count on the wheel, in the course and on How Often Each Rule Comes, which now says what each color covers. The picture of how large each hadith book is matches the Hadith tab, and hadith grades count the same in charts and on badges, whichever grader you follow. Where two counts are both right, such as Abu Hurayrah’s 10,277 across every book here and the 5,374 usually quoted from one, the page gives both and says why.", comment: "What's New")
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
                detail: String(localized: "Prayer Notifications now opens with today: each prayer’s reminder, its adhan and its “Did you pray?”, at their real times, changing as you change the settings under them. Tap a prayer’s symbol to turn it on or off, or tap Hide if you would rather not see it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-recitation-in-background",
                symbol: "headphones",
                tint: SettingsTint.quran,
                title: String(localized: "Steadier Listening", comment: "What's New"),
                detail: String(localized: "Open the Quran in page mode, start a recitation, then lock your phone or switch apps: the app no longer keeps preparing pages in the background, which could close it in the first minutes. Preparing them also takes far less memory.", comment: "What's New")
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
                detail: String(localized: "The Rakah Counter was rebuilt on iPhone and Apple Watch. On iPhone, sujood close together count as one rakah, so one missed sujood no longer throws off the count, and the edges of the screen glow while it sees you over it. On Apple Watch it reads more wrists correctly and names the posture it sees. When either cannot count, it says so and lets you count by hand, and the iPhone can share what it read if a prayer comes out wrong. When the count and the time match a prayer, it asks whether to mark it in your Prayer Tracker.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-flight-by-itself",
                symbol: "airplane",
                tint: SettingsTint.prayer,
                title: String(localized: "Flight Mode Turns Itself On", comment: "What's New"),
                detail: String(localized: "Once your phone can tell you are in the air, Flight Mode turns on by itself, with Traveling Mode, and asks whether to keep it. It works out which airport you left and when, keeps the arrival time up to date, and tells you when you have landed. At an airport it only asks, on a card on the Adhan tab.", comment: "What's New")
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
                detail: String(localized: "Your widgets no longer go blank and come back again and again. The Current & Next Prayer widget on the Lock Screen was the cause, and it is fixed. The round Current Prayer Time widget now shows the whole name of the prayer.", comment: "What's New")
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
                detail: String(localized: "On the Adhan tab of your Apple Watch, the countdown keeps clear of the sun and the moon, every prayer has space around its name, and a small AM or PM follows each time if your clock shows it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-qibla-compass",
                symbol: "location.north.line.fill",
                tint: SettingsTint.prayer,
                title: String(localized: "A New Qiblah Compass", comment: "What's New"),
                detail: String(localized: "The compass is redrawn at every size, with the Kaaba on the dial and an arc that shows how far there is to turn. It stays still while it tells you to move away from metal or magnets. In a moving car, where an iPhone’s compass can stop following the phone, the needle keeps turning with you and the compass says it is unreliable until you stop. Touch and hold the one beside your city on the Adhan tab, or tap a Qiblah tile in At a Glance, to see it full screen.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-sky-drag",
                symbol: "sun.max",
                tint: SettingsTint.prayer,
                title: String(localized: "Move the Sky Any Way You Like", comment: "What's New"),
                detail: String(localized: "On the full-screen sky, drag anywhere, in any direction, to move through the day and the night, and tap the eye for only the sky. On the Adhan tab you can take hold of the sun or the moon itself. The Earth now turns evenly with your finger, as the Moon does.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-ayah-sheet",
                symbol: "play.circle.fill",
                tint: SettingsTint.quran,
                title: String(localized: "A Tidier Ayah Sheet", comment: "What's New"),
                detail: String(localized: "Hold an ayah and everything for listening is in one place: play it, play from it, repeat it, choose a range or hear it word by word, with your reciter named underneath. The icons below now line up, and holding a hadith looks the same way. Its Arabic now shows in the font you chose.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-article-pictures",
                symbol: "map.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Pictures, Maps and Charts in Every Article", comment: "What's New"),
                detail: String(localized: "The prophets, the Companions, the Quran’s preservation, the science of hadith, the pillars, the guides and the sunnahs now open with a painted scene and explain themselves with real maps, family trees, timelines and steps. Touch a place on a map to read what happened there. Each of the seven also has an In Pictures page that draws the whole subject, and tapping a part of it opens its article.", comment: "What's New")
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
                detail: String(localized: "With Weather on, tap the weather for the next 24 hours of temperature, rain, wind and UV, with each prayer marked on the chart.", comment: "What's New")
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
                detail: String(localized: "Surah Info now draws the surah from its first ayah to its last, with a colored block for each passage, so you can see how its themes change. Tap a passage to open it. Under it, the topics that name the most of its ayahs are marked where they fall, and a tap opens the topic. The same strip is in the theme legend over a surah’s passages, and when you hold an ayah, a pin on it shows where that ayah falls.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-planner-road",
                symbol: "chart.line.uptrend.xyaxis",
                tint: SettingsTint.quran,
                title: String(localized: "Your Plan at a Glance", comment: "What's New"),
                detail: String(localized: "The Quran Planner draws the way to your finish date, says how far ahead or behind you are, and fills in each page as you read or revise it.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-travel-drawn",
                symbol: "airplane.departure",
                tint: SettingsTint.prayer,
                title: String(localized: "Traveling and Flying, in Pictures", comment: "What's New"),
                detail: String(localized: "How Traveling Mode Works shows how far you are from home and which prayers are shortened or joined. How Flight Mode Works draws why the sun sets later from a plane, how fast the day passes flying east or west, and where you can pray.", comment: "What's New")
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
                detail: String(localized: "Settings has a Storage page: what the app takes on your device, each reciter you downloaded and how much room they use, and buttons to remove them or clear streamed audio. Removing a reciter now gives back all of the space, and so do the ones you removed before.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-dua-scenes-grades",
                symbol: "hands.sparkles.fill",
                tint: SettingsTint.islam,
                title: String(localized: "Every Dua Has a Scene and a Grade", comment: "What's New"),
                detail: String(localized: "Duas now open on a painted picture of where they are said: a sunrise, a front door, the road, a sickbed. In Hisn al-Muslim every dua from a hadith now shows how sound it is, by the grader you chose, and nearly all open that hadith in the Hadith tab. How many times to say each one is corrected, and the source notes are tidied up.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tajweed-drawn",
                symbol: "waveform",
                tint: SettingsTint.islam,
                title: String(localized: "Tajweed You Can See", comment: "What's New"),
                detail: String(localized: "The Tajweed Foundations pages now draw their rules: count out each madd, see what your lips do, look at the sound of qalqalah, and see how each kind of stop leaves the meaning. The numbers are counted from the Quran itself.", comment: "What's New")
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
                detail: String(localized: "Make a Wallpaper now has painted scenes: the Kaaba, al-Aqsa, a still lake, a town at dusk. On a phone the scene shows through a window under your clock. Pick one of 24, choose the colors around it, and add an ayah if you like.", comment: "What's New")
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
                id: "4.7.0-grammar-translated",
                symbol: "globe",
                tint: SettingsTint.islam,
                title: String(localized: "The Grammar Course in 15 Languages", comment: "What's New"),
                detail: String(localized: "Every lesson, quiz and picture of the Arabic Grammar course now reads in all 15 of the app's languages, with each part of a sentence still colored by its job. Many other screens that were still in English are translated too.", comment: "What's New")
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
                detail: String(localized: "Scholars often grade the same hadith differently. The app now goes by al-Albani, and by the next grader where he gave no grade, so every label, filter and chart agrees. Choose another scholar, or all of them, under Hadith Grades in Hadith Settings. Tap a grade to see what each one said.", comment: "What's New")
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
                detail: String(localized: "Duhaa is now shown as the optional prayer it is, with its time, how many rakahs it has and why to pray it. The sunnah prayers, Witr and Tahajjud are explained beside it, and their guides, with those to Taraweeh and Eid, now say where the schools differ. With optional times on, Compact Rows centers its second line under the first. A prayer’s card now lists its rakahs in the order you pray them: the sunnah before, the fard, then the sunnah after.", comment: "What's New")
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
                detail: String(localized: "The text of the twelve riwayat still marked beta was read against the printed mushafs once more, and about two thousand words were corrected. Most had lost a shaddah, a long vowel, or the small dot that marks a softened hamzah.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-legend-rules",
                symbol: "list.bullet.rectangle",
                tint: SettingsTint.quran,
                title: String(localized: "Every Tajweed Rule in the Legend", comment: "What's New"),
                detail: String(localized: "The legend shows every color on one screen, each with its own letters beside its name, in Hafs and in the other riwayahs. The book button shows every rule there is, two to a row in its group, each on a word of the Quran in its colors. Tap one for a clear example and what to do, and Show More for the rest. A heavy ikhfaa now colors the heavy letter too, so you can see what makes it heavy.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-legend-signs-themes",
                symbol: "signpost.right",
                tint: SettingsTint.quran,
                title: String(localized: "Signs and Themes, Clearer", comment: "What's New"),
                detail: String(localized: "Each stop sign is shown large beside a word it stands on, with how many times it comes in the Quran, and where, for the rare ones. Themes opens on the surah you are reading. The three pages of the legend now look alike, and the pause sign over Allah’s name keeps its own color.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-why-this-rule",
                symbol: "questionmark.bubble",
                tint: SettingsTint.quran,
                title: String(localized: "Why a Rule Applies", comment: "What's New"),
                detail: String(localized: "Tap a word to see the reason behind the tricky ones: a madd that looks connected but is really two words, a raa that turns light when you stop on it, or the strongest qalqalah, on a doubled letter.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-tap-to-explain",
                symbol: "info.circle",
                tint: SettingsTint.quran,
                title: String(localized: "Tap a Rule or a Stop Sign", comment: "What's New"),
                detail: String(localized: "Tap a tajweed rule or a stop sign on the card of a word, or a sign on the road in the Tajweed course, and a small card explains it. From there you can open all the tajweed rules, all the stop signs, or the lesson that teaches it.", comment: "What's New")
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
                title: String(localized: "The Surah’s Name Opens Everything", comment: "What's New"),
                detail: String(localized: "Tap the surah’s name at the top of the reader for All Surahs, Surah Info and Select, and right under them List, Pages or Printed PDF, which now switch every time you tap them. Test Mode and the star are there too, and Reading Options, in the same menu, holds the text sizes, a page’s language and the PDF’s lighting. Where and when a surah was revealed is in Surah Info.", comment: "What's New")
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
                id: "4.7.0-page-stays-folded",
                symbol: "rectangle.compress.vertical",
                tint: SettingsTint.quran,
                title: String(localized: "Your Page Stays Folded", comment: "What's New"),
                detail: String(localized: "Fold the bars in the Quran’s page view and they stay folded the next time you open it, until you unfold them.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-madd-lengths",
                symbol: "waveform",
                tint: SettingsTint.quran,
                title: String(localized: "How Long Each Madd Is Held", comment: "What's New"),
                detail: String(localized: "The tajweed legend now gives the length of every madd in counts, for the riwayah you read. Compare Qiraat and the card of a word say how long each reader holds it. The hamza on a laam alif is explained again, in your tajweed colors.", comment: "What's New")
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
                detail: String(localized: "The play button in the Quran now always offers the surah you last listened to, by name. In the reader its menu is one plain list, with nothing tucked away under Other Options.", comment: "What's New")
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
                detail: String(localized: "Search for الصلاة, الزكاة, الحياة or الليل as they are written today and every ayah is listed, though the mushaf spells them its own way. Without leaves those ayahs out too. Type an Arabic word and choose, right above the ayahs, what to list: Word is the word you typed, and Root is every word from its root, so الميزان also finds الوزن and العلم finds يعلمون, each lit in its ayah. Words that only share a few letters with yours are left out.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-steady-search",
                symbol: "magnifyingglass",
                tint: SettingsTint.quran,
                title: String(localized: "A Steadier Search", comment: "What's New"),
                detail: String(localized: "Searching no longer blinks to black or jumps around as you type, and the results always begin at the first one. Tap a result inside a surah or a hadith chapter and it opens right there; cancel a search inside a surah and you are back where you were reading.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-simple-four-ways",
                symbol: "square.grid.2x2",
                tint: SettingsTint.quran,
                title: String(localized: "How a Word Changes as You Read", comment: "What's New"),
                detail: String(localized: "Tap a word and open Simple: it shows the word as the mushaf writes it and written simply, on its own, read into the next word, and stopped on. So khayrun becomes khayrul before lakum, and khayr when you stop. The end of an ayah is read into the next one, and it tells you whether the mushaf says to stop there. Anything that comes out the same is shown once. Tap a color’s name or a stop sign to learn it, or turn the tajweed colors off right there.", comment: "What's New")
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
                detail: String(localized: "A few letters of the Quran wore the wrong tajweed color or none. The silent alif of words like شَيۡـٔٗا is now marked as silent, the small noon of نُـۨجِي shows that it is hidden, and the long vowel inside لِيَسُـُٔواْ shows its own color instead of one color over the whole word.", comment: "What's New")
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
                detail: String(localized: "Searching in page mode has one switch for where to look: Page, Surah or Quran, each showing how many matches it holds. The arrows step through them from the page you are on and turn the pages for you. Word or Root is there too, and in the search inside a surah, and it now sits at the top of the Quran tab's results and of Search Filters, with Word as the default.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-search-filters",
                symbol: "slider.horizontal.3",
                tint: SettingsTint.quran,
                title: String(localized: "Search Filters at a Glance", comment: "What's New"),
                detail: String(localized: "The Search Filters sheet in the Quran, Hadith and Islam tabs is one short page now. Each filter is a single row that shows what it is set to, and the long lists, such as the surahs, the books and the gradings, open on a page of their own. Nothing was taken away.", comment: "What's New")
            ),
            WhatsNewItem(
                id: "4.7.0-cleaner-arabic",
                symbol: "character.book.closed",
                tint: SettingsTint.islam,
                title: String(localized: "Arabic That Reads Cleanly", comment: "What's New"),
                detail: String(localized: "Duas no longer stretch their letters out of shape, so every yaa keeps its dots in place. Each juz in the Quran list is named once, on one line: tap the name to switch between Arabic and English letters. In the grammar course, a sentence's parts move to a second line instead of being cut short.", comment: "What's New")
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
