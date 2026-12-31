# Search Pages (custom product pages)

Extra versions of the App Store page, each shown to people who search for certain words. The main page stays as it
is for everyone else. **Drafts from 2026-12-30: nothing here has been created in App Store Connect.**

## What they can and cannot do

A page is shown in search only where the app itself appears. On 2026-12-30 Al-Islam was missing from the first 200 results
for adhan, salah, qibla, dua, hadith, tafsir and ramadan (see `Keywords.md`). So for now these pages will bring few new
people from search. **Their real use is as links:** each page has its own address. The Ramadan page goes in a Ramadan post,
the Quran page to a hifz class. About half of the downloads already come from links in other apps.

## Rules

- **A page can only use words from the keyword field of the latest approved version** (Apple's help, read
  2026-12-30). So a word has to stay in `Keywords.md` for a page to use it, even when the subtitle already has it.
- **One word, one page.** Someone who searches it sees that page instead of the main one.
- Pages are reviewed on their own, without an app update. Up to 70 pages.
- **Every picture must show the app people can download**, so these wait for 4.7.0: do not send them before it is live.
- Promotional text: at most 170 characters. No em dashes.
- **Not every hadith has English:** ad-Darimi has none and Musnad Ahmad only 1,359 of 27,529. Say it of the Six Books, never
  of the Nine.
- The link opens that tab for people who already have the app (iOS 18 and later).

## 1. Prayer times and Qiblah

- **Search words:** adhan, salah, qibla (and iqamah, once 4.7.0 is approved)
- **Opens:** `alislam://open?tab=adhan`
- **Pictures:** Every prayer, on time / Never miss the iqamah / See the Qiblah in your room

```
Prayer times worked out on your device, iqamah times for your own mosque, a Qiblah compass, and a tracker for every prayer. Free, with no ads and no account.
```

**157 / 170 characters.**

## 2. Read and memorize the Quran

- **Search words:** tafsir, hifz (and khatm and qiraat, once 4.7.0 is approved)
- **Opens:** `alislam://open?tab=quran`
- **Pictures:** Read it like the mushaf / Tap a word, learn it / Keep what you memorize

```
Read the Quran as a mushaf or a list, with colored tajweed, tafsir, over 60 reciters, and a planner for your khatm and your revision. Free, with no ads.
```

**152 / 170 characters.**

## 3. Hadith

- **Search words:** hadith, bukhari
- **Opens:** `alislam://open?tab=hadith`
- **Pictures:** All of Bukhari, offline / Arabic and English together / Know how strong it is

```
The Six Books in Arabic and English, eleven more collections beside them, chains of narrators, and grades. Built in, offline, free, and with no ads.
```

**148 / 170 characters.**

## 4. Ramadan

- **Search words:** ramadan
- **Opens:** `alislam://open?tab=adhan`
- **Pictures:** Every fast, kept and counted / Finish the Quran this Ramadan / A reminder the evening before

```
Suhoor and iftar times, a Fasting Tracker that counts the days left to make up, and a plan to finish the Quran this Ramadan. Free, with no ads.
```

**143 / 170 characters.**

## 5. Dua and dhikr

- **Search words:** dua, dhikr
- **Opens:** `alislam://open?islam=commonDuas`
- **Pictures:** A dua for every moment / Dhikr, with its source / Count without losing track

```
All 132 chapters of Hisn al-Muslim, daily adhkar with their sources and audio, and a tasbih that keeps your count. Free, with no ads and no account.
```

**148 / 170 characters.**

## Before sending

- [ ] 4.7.0 is live.
- [ ] Take all 15 pictures again from the finished 4.7.0 build, status bar at 9:41 with full bars. The drafts mix times and
  signal bars.
- [ ] Prayer 1: a clean Adhan tab (the draft is scrolled to the tracker). Prayer 3: the Qiblah line in a real room, from a real iPhone.
- [ ] iPad pictures.
- [ ] Try each link on a phone.
- [x] The owner likes the look (2026-12-30).
- [ ] The owner has seen the final pictures and said yes to sending them.
