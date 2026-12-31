# App Store Keywords (ASO)

Keyword research and the App Store Connect **Keywords** field for **Al-Islam | Islamic Pillars**.
Keep this in sync whenever a major feature ships (e.g. Hadith, Tafsir).

---

## How the keyword field works

- **100 characters**, comma-separated, entered in App Store Connect (Keywords field, per localization).
- **No spaces after commas**: every space wastes a character. Use `quran,tafsir`, never `quran, tafsir`.
- **Never repeat** words already in the app **name** or **subtitle**: Apple already indexes those. So do **not** spend keyword characters on: `al`, `islam`, `islamic`, `pillars`, or anything in the current subtitle.
- **Apple auto-combines** single keywords into phrases, so `prayer,times` already ranks for "prayer times." Don't waste characters on multi-word phrases like `prayer times`.
- **Apple stems** singular/plural and common variants, so pick one form (`surah`, not `surah,surahs`).
- **Alternate spellings matter**: many terms have several common transliterations (`quran`/`koran`, `adhan`/`azan`, `salah`/`salat`/`namaz`, `masjid`/`mosque`, `dhikr`/`zikr`). These are distinct search terms, so it's worth spending characters on the high-value ones.
- The keyword field is **not** shown to users; it is purely for ranking. The name, subtitle, and description do the human-facing work.

---

## For 4.7.0 (the owner said yes on 2026-12-30)

```
tafsir,hadith,hifz,bukhari,tracker,salah,adhan,qibla,dua,dhikr,ramadan,khatm,qiraat,iqamah,hijri
```

**96 / 100 characters.** Out: `quran` and `prayer` (the subtitle already has both), `namaz` and `muslim`. In: `khatm`, `qiraat`,
`iqamah` and `hijri`.

**Why.** On 2026-12-30 each word was looked up with Apple's public search service, up to 200 results a word. That is
close to the App Store's own order but not the same, and Apple shows no figures for how often a word is searched.

| Word | Al-Islam's place, US | UK | Ratings of the first app, US |
|---|---|---|---|
| islamic | 51 | 171 | 3,328 |
| bukhari | 104 | 83 | 2,270 |
| hifz | 189 | not checked | 11,457 |
| adhan, namaz, qibla, dua, hadith, tafsir, ramadan | not in the list | not in the list | 1,207 to 51,849 |
| salah | not in the list | not in the list | 32 (the third has 603,520) |
| muslim | not in the list | not in the list | 603,520 |
| prayer tracker | not in the list | not in the list | 66 |
| quran, prayer times, dhikr | not in the list | not checked | 34,617; 603,484; 12,993 |
| iqamah | not in the list | not checked | 3 |
| khatm | not in the list | not checked | 24 |
| qiraat | not in the list | not checked | 1 |
| hijri calendar | not in the list | not checked | 8 |

The big words mostly belong to apps with thousands of ratings. The four new ones have small apps in front, and Al-Islam
does each of them well. Few people may search them, so this is a small step, not a jump. Look the words up again a
month after 4.7.0 and keep what moved.

---

## Live keyword field (4.6.9 and 4.6.10)

```
quran,tafsir,hadith,hifz,bukhari,prayer,tracker,salah,adhan,namaz,qibla,dua,dhikr,ramadan,muslim
```

**96 / 100 characters.** Covers the app's five biggest search surfaces (Quran, Tafsir, Hadith, prayer/adhan/tracker, and the everyday-tools terms) while avoiding the name/subtitle words. (4.6.0: `tracker` replaced `masjid`; `prayer` + `tracker` auto-combine to rank for "prayer tracker," the new headline feature, while the Masjid Locator remains a secondary feature covered by the description.) (4.6.5: `hifz` replaced `sunnah`. Test Mode and the Revision plan make memorization a real feature, and `hifz` is the term students of the Quran search; `hadith` and `bukhari` still carry the Sunnah intent.)

### Why each term

| Keyword | Reason |
|---|---|
| `quran` | Core term; also auto-combines with others (e.g. `quran` + `arabic`). Covers the largest single audience. |
| `tafsir` | New in this release; Ibn Kathir, al-Tabari, as-Sa'di, Maarif, Tazkirul. Low-competition, high-intent. |
| `hadith` | New Hadith tab; also stems toward "hadiths." |
| `hifz` | New in 4.6.5 (Test Mode and the Revision plan); memorization intent, the term students of the Quran search most. |
| `bukhari` | The single most-searched Hadith collection name; stands in for the whole Nine Books. |
| `prayer` | Auto-combines to "prayer times," "prayer app." Highest-volume prayer term in English. |
| `tracker` | New in 4.6.0 (Prayer Tracker); auto-combines with `prayer` for "prayer tracker", a high-intent, fast-growing search. |
| `salah` | The Arabic-transliteration prayer term; distinct search from "prayer." |
| `adhan` | The call to prayer; the app's Adhan tab and notification sounds. |
| `namaz` | Urdu/Persian/Turkish word for prayer, with a large South-Asian and Turkish audience. |
| `qibla` | Qibla compass feature; high-intent, moderate competition. |
| `dua` | Dua collections; very high volume, stems toward "duas." |
| `dhikr` | Adhkar + Tasbih counter. |
| `ramadan` | Seasonal spike; worth holding year-round for the ranking runway before Ramadan. |
| `muslim` | Broad audience term; also the name of a major Hadith collection (Sahih Muslim). |

---

## Alternate fields to A/B test

Swap these in when a term underperforms in App Analytics (Search sources) or seasonally.

**Learning / convert focus** (lean into Beginner Mode + Arabic):
```
quran,tafsir,hadith,arabic,tajweed,learn,convert,prayer,salah,adhan,qibla,dua,dhikr,ramadan,muslim
```

**Recitation / audio focus** (lean into the 60+ reciters):
```
quran,tafsir,hadith,reciter,recitation,mp3,audio,prayer,salah,adhan,qibla,dua,tasbih,ramadan,muslim
```

**Ramadan season push** (weeks before Ramadan):
```
quran,tafsir,hadith,ramadan,fasting,iftar,suhoor,eid,prayer,salah,adhan,qibla,dua,dhikr,muslim
```

---

## Full keyword research (by theme)

Ranked roughly by value to this app. Bold = currently in the primary field.

### Quran
**quran**, **tafsir**, **hifz**, koran, mushaf, surah, ayah, juz, tajweed, transliteration, translation, saheeh, recitation, reciter, quran audio, quran offline, beginner quran

### Hadith / Sunnah (new)
**hadith**, sunnah, **bukhari**, muslim (Sahih Muslim), nawawi, tirmidhi, riyad, hadith qudsi, narrations, prophet, muhammad

### Prayer
**prayer**, **tracker**, **salah**, **adhan**, **namaz**, **qibla**, salat, salaat, azan, athan, iqama, prayer times, prayer reminder, prayer tracker, fajr, dhuhr, asr, maghrib, isha

### Places
masjid, mosque, kaaba, mecca, madinah, halal, halal food

### Daily worship / tools
**dua**, **dhikr**, **ramadan**, tasbih, zikr, adhkar, supplication, misbaha, tasbeeh, fasting, iftar, suhoor, eid, hijri, calendar

### AI features (4.6.0)
ai (very short, only worth testing in an alternate field; AI Search and Ask AI are described in the description, which is not a ranking input, so `ai` competes on its own)

### Identity / audience
**muslim**, deen, iman, faith, sunni, worship, allah, revert, convert

### Arabic learning
arabic, alphabet, letters, harakat, tashkeel, learn arabic

> Terms deliberately **excluded** from the keyword field because they're in the app name/subtitle or category: al, islam, islamic, pillars.

---

## Localization (other App Store storefronts)

Each localization has its **own** 100-character keyword field. High-value additions per market:

- **Arabic (ar)**: قرآن, تفسير, حديث, صحيح البخاري, صلاة, أذان, قبلة, مسجد, دعاء, ذكر, تسبيح, رمضان, مصحف, تجويد, ختمة
- **Urdu / Pakistan, India**: `namaz` is essential (already primary); also `qurban`, `roza`, `ramzan`.
- **Turkish (tr)**: `namaz`, `ezan`, `kuran`, `kible`, `oruc`, `dua`, `zikir`.
- **Indonesian / Malay (id, ms)**: `sholat`, `adzan`, `quran`, `kiblat`, `doa`, `dzikir`, `puasa`, `tafsir`, `hadits`.
- **French (fr)**: `coran`, `priere`, `salat`, `adhan`, `qibla`, `mosquee`, `doua`, `ramadan`, `tafsir`, `hadith`.

Keep the transliteration variants that match how each region actually types; that is where most of the incremental installs come from.

---

## Companion metadata (for reference)

The keyword field is one of three ranking inputs. The others, already written elsewhere, should stay keyword-rich:

- **App name / subtitle**: carry "Islam," "Islamic," "Pillars," "Quran," "Prayer" so the keyword field doesn't have to.
- **Description**: see `App Store Description.md`; leads with Quran, Hadith, tafsir, prayer times.
- **Promotional text**: see `Promotional Text.md`; updated per release, does not affect ranking but drives conversion.

---

## Maintenance checklist

When a major feature ships:
1. Add its highest-intent term to the primary field (trim the weakest current term to stay ≤ 100 chars).
2. Add the feature to `App Store Description.md` and `Promotional Text.md`.
3. Add any new data-source attribution to `CREDITS.md` and the in-app Credits view.
4. After release, watch **App Analytics → Sources → Search** and rotate underperforming keywords using the alternates above.
