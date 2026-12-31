# App Store Description

The **Description** field in App Store Connect: up to **4,000 characters**, shown on the product page
under the screenshots. Changing it requires a new build (unlike Promotional Text).

## Guidelines

- **Hard cap 4,000 characters**: everything below the `## Description` heading ships (the `**n /
  4,000**` tally line does not). Verify before submitting:
  `awk '/^## Description$/{f=1;next} f' "Docs/App Store/App Store Description.md" | grep -v '^\*\*' | wc -m`
- **Aim for ~3,800** so a new feature can be added later without a rewrite.
- Only the first ~3 lines show before "more", so the opening paragraph has to sell the app alone.
- **One line per bullet.** Cut "Fully", "complete", "at once", and any clause after a dash that
  restates the first half. Name the feature, say what it does, stop.
- Keep the ALL-CAPS section headers; they are the only structure the store renders.
- Proper nouns earn their length (Bukhari, Ibn Kathir, as-Sa'di, Riyad as-Salihin): they are what
  people search for. Generic adjectives do not.
- Plain text only: no markdown, emoji, or links.
- Written for 4.7.0 (2026-12-30); 4.6.9 and 4.6.10 carry the text before it. CarPlay stays out until Apple
  grants the entitlement: it is in Simulator builds only.
- Keep in sync with `Keywords.md`, `Promotional Text.md`, and `Whats New.md` whenever a feature ships.

## Description

Al-Islam is your complete companion for practicing Islam, whether you are a lifelong believer, a new Muslim, or exploring the faith. The Quran, the major Hadith collections, tafsir, prayer times, and trackers for your prayers, fasting, and khatm in one simple app: completely free, ad free, and private.

THE COMPLETE QURAN
- Read by Surah, Juz, or page, as a scrolling list or a mushaf, with two pages side by side in landscape.
- Arabic, transliteration, and translation side by side, with color coded tajweed in colors you can choose.
- The meaning in 63 languages, and seven English translations, with the translators' footnotes a tap away.
- Tafsir for any ayah: Ibn Kathir, Maarif Ul Quran, and Tazkirul Quran in English, plus Ibn Kathir, al-Tabari, and as-Sa'di in Arabic.
- Word Study: tap any word twice for its meaning, grammar, root, and every place it appears.
- Over 60 reciters, with downloads by surah, Repeat Forever, and Play From Ayah.
- Hafs and nineteen more riwayat of the Ten Qiraat, compared side by side.

MEMORIZE AND REVISE
- Quran Planner: pick a finish date for your khatm and see exactly what to read today, or revise juz by juz.
- Test Mode hides the text until you tap, so you can recite from memory.

THE MAJOR HADITH COLLECTIONS
- The Nine Books (Bukhari, Muslim, an-Nasa'i, Abu Dawud, at-Tirmidhi, Ibn Majah, Muwatta Malik, ad-Darimi, Musnad Ahmad), the forty-hadith collections, and classics like Riyad as-Salihin.
- More than 77,000 hadiths in Arabic, over 47,000 of them in English too, built in and offline.
- Chains of narrators, grades by the scholar you choose, and lookups like "Bukhari 5".

PRAYER TIMES, QIBLAH, AND RAMADAN
- Accurate prayer times calculated on your device, from your location or a city you pick.
- Fasting Tracker: mark the days you fast, count the ones left to make up, and get a reminder the evening before.
- Prayer Tracker with streaks, perfect days, and a calendar heatmap.
- Iqamah times for your own mosque, adhan sounds, pre alerts, and Nagging Mode, which reminds you until you pray.
- A Qiblah compass, and a line across your floor toward Makkah in AR.
- Traveling Mode and Flight Mode, and a living sky with a 3D moon at its true phase.
- Widgets, Control Center controls, a Ramadan Live Activity, and Apple Watch.

ON-DEVICE AI
- Search the Quran and Hadith by meaning: "patience in hardship" finds ayahs about sabr.
- Ask AI answers with the verses and hadiths behind it, never with a religious ruling of its own.

DAILY WORSHIP AND LEARNING
- The ayah, hadith, dua, and Name of the day, Sunnah Reminders, a tasbih counter, and a journal.
- Adhkar, Hisn al-Muslim, and dua collections with sources, grades, and audio.
- The Kaaba, the Prophet's Mosque, and Al-Aqsa in 3D, and a 3D map of the Hajj, day by day.
- Trace and hear the Arabic letters, then learn tajweed and grammar in full courses with practice tests.
- The 99 Names, How-To Guides, the Pillars, Zakah and inheritance calculators, the Hijri calendar, and Masjid and Halal Food locators.

MADE YOUR WAY
- 15 languages: English, Arabic, Urdu, Indonesian, Malay, Turkish, French, Bangla, Russian, Hindi, German, Spanish, Malayalam, Tamil, and Dutch.
- A color for every tab or one color everywhere, plus text sizes, Arabic fonts, and sky colors.
- One iCloud backup that keeps your iPhone, iPad, and Mac the same.
- iPhone, iPad, Mac, and Apple Watch, plus Islamic stickers for iMessage.

FREE, AD FREE, AND PRIVATE
Al-Islam is completely free. No ads, no accounts, no subscriptions, and no tracking: nothing you do is collected or shared.

Whether you seek prayer times, the Quran, the Hadith of the Prophet Muhammad (peace be upon him), or a deeper understanding of Islam, download Al-Islam today.

**3,734 / 4,000 characters.**
