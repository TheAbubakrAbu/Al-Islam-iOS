# Al-Islam | Islamic Pillars

**Apple Ecosystem App**: available on iPhone, iPad, Mac, and Apple Watch

Explore Islam with **Al-Islam**! Perfect for converts & all Muslims, featuring Traveling Mode & Beginner Quran Mode. Dive deeper, anywhere, anytime.

[![App Store version](https://img.shields.io/itunes/v/6449729655?label=App%20Store&logo=apple&logoColor=white&color=0D96F6)](https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655) ![Congressional App Challenge 2023 winner](https://img.shields.io/badge/Congressional%20App%20Challenge-2023%20Winner-C9A227) ![iPhone, iPad, Mac and Apple Watch](https://img.shields.io/badge/iPhone%20%C2%B7%20iPad%20%C2%B7%20Mac%20%C2%B7%20Apple%20Watch-000000?logo=apple&logoColor=white) ![SwiftUI](https://img.shields.io/badge/SwiftUI-F05138?logo=swift&logoColor=white) [![License: MIT](https://img.shields.io/github/license/TheAbubakrAbu/Al-Islam-iOS?color=97CA00)](LICENSE)

Created by **Abubakr Elmallah**, who was a **17-year-old** high school student when this app was published on the App Store on **July 26, 2023**.

🏆 **Winner of the Congressional App Challenge 2023: Best Original Idea**  
I received a **Certificate of Congressional Recognition** from U.S. Representative **Young Kim** for my work on Al-Islam, which I began after completing my AP and IB exams. The app was recognized for its originality and impact, especially for its **Arabic Beginner Mode** and **Traveling Mode** designed to support new Muslims and Arabic learners.

[**Download Al-Islam on the App Store here**](https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655?platform=iphone)

<a href="https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655?platform=iphone">
  <img src="Logo.jpg" alt="Logo" width="120" style="border-radius:10px;"/>
</a>

### 📂 The Al-Islamic Apps

Five repositories: three apps, and the two engines they are built on. Everything is free, offline-first, and open source.

**Apps**

- [**Al-Islam | Islamic Pillars**](https://github.com/TheAbubakrAbu/Al-Islam-iOS): *this repository*. Prayer times, the Quran, hadith, tafsir, and the Islamic essentials in one app
- [**Al-Adhan | Prayer Times**](https://github.com/TheAbubakrAbu/Al-Adhan-iOS): prayer times, adhan notifications, and the Qibla
- [**Al-Quran | Beginner Quran**](https://github.com/TheAbubakrAbu/Al-Quran-iOS): the Quran for beginners and Arabic learners

**Engines**: the data layers behind these apps, extracted so anyone can build on them in any language

- [**Hadith JSON Engine**](https://github.com/TheAbubakrAbu/Hadith-JSON-Engine): 78,318 hadiths across 20 collections, repaired, graded, cited, and packed. Al-Islam's Hadith tab ships its packs
- [**Quran Tajweed Engine**](https://github.com/TheAbubakrAbu/Quran-Tajweed-Engine): 6,236 ayahs with pre-computed tajweed, qiraat, and recitations

**Where the raw JSON lives.** This app ships compressed packs (`Resources/Data/`), not source
JSON. The uncompressed sources those packs are built from live in the engines, and the build
scripts in `Scripts/` read them from checkouts that sit next to this one
(`../Quran-Tajweed-Engine/sources/`, `../Hadith-JSON-Engine/db/`):

- Quran text, "About this Surah", the 99 Names, the qiraah overlays, the beta riwayat and their
  extraction pipeline: [`sources/`](https://github.com/TheAbubakrAbu/Quran-Tajweed-Engine/tree/main/sources)
- All 78,318 hadiths across 20 collections, as plain JSON: [`db/`](https://github.com/TheAbubakrAbu/Hadith-JSON-Engine/tree/main/db)

## Overview
Al-Islam is a simply designed and feature-rich app that helps Muslims strengthen their faith and seamlessly practice Islam. Whether you’re a lifelong believer, a new convert, or simply exploring Islam, this app provides everything you need, from accurate prayer times and a prayer tracker to the complete Quran, the major Hadith collections, tafsir, on-device AI search, and essential Islamic tools.

## Unique Features
- **On-Device AI Search**: Search by meaning, not just keywords: "patience in hardship" finds ayahs about sabr even when neither word appears. It works across the whole app: the Quran and Hadith, inside the very surah or hadith chapter you are reading, the 99 Names, duas, adhkar, the Arabic alphabet, and even Settings ("make text bigger" finds the font controls). Built entirely with Apple's on-device language frameworks: private, offline, and free. On devices with Apple Intelligence, **Ask AI** answers questions in a few sentences drawn only from the ayahs and hadiths it cites right below the answer, and it never gives religious rulings.
- **Prayer Tracker**: Mark each prayer with a tap right on the Adhan tab, and watch your streaks, perfect days, and totals grow in History & Insights, a calendar heatmap by day, week, month, and year. Travel-aware and Friday-aware (Jumuah counts as Dhuhr, combined traveling prayers count as both), with a menstruation and postpartum pause that keeps exempt days from ever breaking a streak.
- **Traveling Mode**: Automatically activates when traveling or can be manually enabled, and syncs between iPhone and Apple Watch. Adjust settings like prayer calculations, Hanafi madhab, and prayer offsets.
- **Nagging Mode**: Never miss a prayer! Receive notifications at a chosen start time before each prayer, then reminders every 15 minutes, with final alerts at 10 and 5 minutes remaining. Answer "Yes, I prayed it" right from the notification to mark the prayer tracker and stop the remaining reminders.
- **Arabic Beginner Mode**: Spaces out Arabic letters to help beginners recognize them more easily while learning to read the Quran.
- **Unique Ayah Sharing**: Share Quranic verses as text or images effortlessly, or select multiple ayahs at once to share, copy, bookmark, or annotate together.
- **Siri Shortcuts**: Play any surah by name or number, play a random surah, resume your last listened surah, or ask "When is Maghrib?", in English and Arabic.

## Comprehensive Prayer Times
- Accurate prayer times for any location, calculated privately on-device, with a full calculation method catalogue browsable by region.
- A living sky over your prayer times: the sun rides its true arc, stars come out at night, and the moon shows its real astronomical phase. Drag across the day to preview any moment, and pick your own sky colors for every prayer.
- An At a Glance board: Qibla direction, distance to Makkah, daylight, fasting window, moon, time zone, and more.
- Qibla compass with built-in direction finder.
- Prayer notifications with pre-alerts and your choice of adhan sounds.
- View and plan daily and future prayer times.
- A full widget gallery: every prayer widget comes in a standard look and a Sky twin painted with the current prayer's own gradient, plus a Solar Arc widget with the sun on its true path, a Moon Phase widget showing tonight's real moon, and a large Day & Night board carrying both with the whole day's prayers.
- A Rakaah Guide right under the prayer times: every prayer's fard count with its primary (mu'akkadah) and secondary sunnahs, including Jumuah's masjid/home difference, and each prayer's own detail shows the same counts.

## The Complete Quran
- View by Surah or Juz, with Juz displaying the starting ayah.
- Read as a scrolling ayah list or as a mushaf, page by page.
- Read in Arabic, English transliteration (Library of Congress letters), and translation (Saheeh International and Clear Quran).
- Color-coded tajweed with a built-in reference for the rules.
- Tap any word to see what that word means on its own: all 77,629 words of the Quran, bundled and offline, with the word lit in place while its card is up.
- Tafsir for any ayah (Ibn Kathir, Maarif Ul Quran, and Tazkirul Quran in English, plus Ibn Kathir, al-Tabari, and as-Sa'di in Arabic), fetched once and saved for offline reading, with an option to download all tafsirs.
- Compare the qiraat (readings) and English translations side by side.
- Select multiple ayahs to share, copy, bookmark, note, or switch to beginner mode all at once.
- Bookmark, favorite, add notes, and track last read/listened ayah with recent history.
- Quran Planner: start at any surah or page, pick a finish date (or a daily pace), and see each day as its surahs and pages on a map of the whole Quran; it redistributes by itself when you miss a day, with streaks and a weekly chart, built on khatm progress, so reading in the app advances the plan by itself.
- Powerful Quran search by keyword, meaning (on-device AI), ayah (e.g., `5:27`), page, or Juz, reachable from anywhere you are reading.
- Remove tashkeel (diacritics) for cleaner reading.
- Listen to recitations from over 60 reciters and qiraat, with full-Surah and verse-by-verse playback, offline downloads, and offline ayah timings for many reciters so single ayahs play in the reciter's own voice.
- Random Surah mode for discovery.

## Hadith Collections
- All of the major Hadith books in one place: the Nine Books (Sahih al-Bukhari, Sahih Muslim, Sunan an-Nasa'i, Sunan Abi Dawud, Jami` at-Tirmidhi, Sunan Ibn Majah, Muwatta Malik, Sunan ad-Darimi, and Musnad Ahmad), the forty-Hadith collections (Nawawi's Forty, Hadith Qudsi, and Shah Waliullah's Forty), and other classics (Riyad as-Salihin, Mishkat al-Masabih, Bulugh al-Maram, Al-Adab Al-Mufrad, and Shama'il Muhammadiyah).
- Browse by collection and chapter, in Arabic with English translation and narrator chains, as a list or page by page.
- A Hadith of the Day, bookmarks, favorites, and reference lookups like "Bukhari 5" or "Muslim 8a", using the standard sunnah.com numbering, including variant letters.
- Search within any book, or across every book at once, by keyword or by meaning (on-device AI) across the Arabic and English text.
- Every collection is built into the app in a compact format: nothing to download, and everything works fully offline.
- Copy or share any Hadith with its full reference.

## Islamic Calendar and Event Notifications
- Hijri date displayed in Arabic and English.
- Islamic calendar with events like Ramadan and Eid.
- Adjustable Hijri date offset.
- Notifications for key Islamic dates.

## Essential Islamic Tools
- Masjid Locator and Halal Food Locator for finding mosques and halal food nearby.
- Common adhkar (remembrances) and duas (supplications), each authenticated with its exact source, with Listen buttons that read the Arabic aloud.
- Tasbih counter for dhikr tracking.
- 99 Names of Allah with meanings and explanations.
- Hijri calendar converter.
- Islamic wallpapers for inspiration.

## Perfect for Converts and Beginners
- Learn the Five Pillars of Islam and Six Pillars of Faith.
- Understand Islamic beliefs, the Prophet Muhammad (pbuh), and key teachings.

## Learn the Arabic Alphabet Easily
- View Arabic letters, special letters, and numbers.
- Learn letter forms, diacritics, and Quranic stopping signs for better recitation.
- Take the Reading Test: 21 tiers in the order a qaa'idah teaches reading, from single letters and short vowels through sukoon, shaddah, and the marks of the mushaf, to words printed with no tashkeel at all. Each tier tests reading, spelling, and listening, with Beginner Mode's letter-by-letter spacing as the hint, and every word is taken from the Quran's own text.

## Fully Customizable and User-Friendly
- Customize Quran text size, Arabic fonts, accent colors, sky colors, and prayer settings.
- Choose the tab the app opens on: Adhan, Quran, Hadith, or Islam.
- Settings organized into dedicated Adhan, Quran, and Hadith screens, with a settings search that jumps straight to any option, and understands meaning, so "make text bigger" finds the font controls.
- Widgets and Apple Watch support for quick prayer time access, including full-surah recitation on the watch.
- Simple and clean interface for effortless navigation.

## 100% Free, Ad-Free, and Privacy-Focused
- No ads, fees, or subscriptions.
- Your data never leaves your device, ensuring complete privacy and security.

## A Note on Intent

This project is offered as *sadaqah jariyah*, a contribution for the benefit of the Muslim community and anyone building tools to read, learn, and listen to the Quran. If it helps you, please keep the chain of attribution intact and consider contributing improvements back.

## License

This project is licensed under the [MIT License](LICENSE). Feel free to use, modify, and distribute the code, but please provide attribution.

One file has its own license: `Resources/Data/Quran/LanesLexicon.lxk`, the text of Lane's *Arabic-English Lexicon*, is shared under [CC BY-SA 3.0 US](https://creativecommons.org/licenses/by-sa/3.0/us/). Text provided by Perseus Digital Library, with funding from The U.S. Department of Education and The Max Planck Society.

## Feedback

I would love to hear your thoughts and suggestions! Feel free to open an issue or contact me.

## Acknowledgements

Special thanks to all contributors and the Muslim community for their support and feedback.

## Contact

For feedback, feature requests, or questions, feel free to reach out:
- **Email**: contact@abubakrelmallah.com
- **Website**: [abubakrelmallah.com](https://abubakrelmallah.wordpress.com/)
- **LinkedIn**: [linkedin.com/abubakr](https://www.linkedin.com/in/abubakr-elmallah-416a0b273/)

Created by **Abubakr Elmallah**
