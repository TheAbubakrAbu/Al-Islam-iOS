# Pictures everywhere: the list

Started 2026-12-30. Abu's words: "More charts diagrams stats graphics artworks everywhere we go view by view tab by tab", "making it easy and readable for humans", "for each graphics and artwork maybe put an actual graphic or artwork too at the top similar to duas", "mention solstice and whatnot and things related to that in adhan stats".

**The test for every line:** a picture stays only if someone understands the page faster with it. It stands in place of a long paragraph or a table of numbers, never as one more thing on a full page. Same look everywhere, Dark Mode, large text, other languages, every chart answers a finger, cards side by side one height, and no page opens slower.

**How to read it:** `[ ]` to do, `[x]` done and looked at on the simulator, `[~]` written but not yet looked at, `[-]` left alone, with the reason. Page, file, what it has now, then the picture.

**Not ours:** the qiraat pages, the Prayer Tracker's opening, Settings, and `IslamArticles.json.deflate` belong to other chats. Ask before writing to the article file.

## 0. A painted scene at the top of every page of numbers and drawings

The card at the top (`ResourceHero`) takes `.scene("name")`: the painting across its top with the page's name and headline on it, as on the dua pages. New paintings are in `iPhone/Islam/Figures/PageScenes.swift`.

- [x] The card itself (`.scene`), the paintings a page opens on (`SceneSection`), and 13 new paintings: sunRoad, sundial, moonRow, solstice, seasons, beads, studyDesk, summit, mapTable, homestead, lampRow, reedPen, journalSill. A wide cut can be moved up or down (`ArticleScenes.cut`)
- [x] Adhan Stats: Today sunRoad, Prayers sundial, Seasons solstice, Calendar moonRow; The Year in Prayer Times: seasons
- [x] Quran Stats: Mushaf openMushaf, Surahs writing, Ayahs reedPen, Revelation hira
- [x] Hadith Stats: Books library, Hadiths studyDesk, Chains lampRow, Narrators road; each book's Stats: library
- [x] Islam Stats: Overview masjidGate, Articles majlis, Duas dawn, Pictures mapTable
- [x] Your Stats: Days summit, Time sunRoad, Prayer prayerHall, Quran openMushaf, Hadith library, Islam masjidGate
- [x] Letters in the Quran: reedPen; Your Practice: summit; Grammar: studyDesk; Quran Words: nightWell
- [x] Tajweed: mihrab; Your Tajweed: lanterns
- [x] Duas: dawn; Dhikr: morningWindow; TasbeeH: beads; Names: nightSky (nothing beside a Name); Prayer: prayerMat; Journal: journalSill
- [x] Calendar in pictures: moonRow; Zakaah: coins; Inheritance: homestead; Atlas: mapTable
- [x] The Faith picture pages: stories ark, companions oldMakkah, preservation writing, hadith science lampRow, pillars masjidGate, guides ablution, sunnahs datesAndWater, proving forkRoads, domino dominoes, religions temple, Quran miracles galaxies, prophets' miracles moonSplit, prophecies skyline
- [x] Hadith topics: a painting for each topic's tile, and across its page
- [x] About a tab: its painting on the card (its articles keep their symbols: a column of small paintings beside them was louder than the titles)

## 1. Adhan

- [x] **Seasons, a new part of Adhan Stats** (`Calendar/DayAndNightView.swift`): the longest and the shortest day where you are, how far off they are, the day's length through the year, the sun's high road and low road, and what they do to each prayer and to a fast
- [x] Which Days to Fast (`Fasting/FastingPages.swift:66`): 13 paragraphs. The Hijri year as a grid, each day coloured: fast, best, forbidden **Now:** every day of the Hijri year on one map, coloured by its ruling, today outlined; the rulings under it
- [x] City Prayer Times, comparing (`Location/PrayerMapView.swift:7`): two columns of numbers. Two days on one line of hours **Now:** each prayer as two dots on one run of hours (`DataPairRowChart`), the difference under the finger
- [x] The three mosques in 3D (`AR/HolySitePage.swift:15`): a list of parts. Numbered dots on the picture matching the list **Now:** numbers on the picture, the same numbers beside the names
- [x] An opened prayer row (`Prayers/PrayerList.swift:1834`): the window as a sentence. A bar of the window with now on it, the night in thirds **Now:** the day from Fajr to Fajr with this prayer's stretch lit; under Asr, the post and its shadow at today's scale
- [-] Hajj map (`AR/HajjGuide.swift:30`): a small map beside each day **Now:** the numbers on the picture show each place; the days name them
- [-] New Crescent in AR (`AR/ARExperienceView.swift:841`): a bar per evening **Now:** a camera view, no room for a chart
- [x] Missed prayers, the rulings (`Prayers/QadaViews.swift:454`): a fork with two ways; history as dots; Set Up as days × prayers **Now:** the fork, with the views in the page's own order
- [x] How Flight Mode Works (`Location/FlightModeView.swift:692`): one flight as a line of time **Now:** done 2027-01-01: the flight as four stops, when each time ends, and the Qiblah from a seat, beside its three older drawings
- [x] Fasting Tracker (`Fasting/FastingViews.swift:71`): today's fast as a bar from Fajr to Maghrib **Now:** the fast as one bar from Fajr to Maghrib with what is left, and the year's fasts on the map
- [x] Weather (`Sky/WeatherDetailSheet.swift:13`): scales for the numbers **Now:** UV, humidity, cloud and rain each on a scale, the daylight as a bar
- [-] Hijri Calendar (`Calendar/CalendarView.swift:27`): the year wheel at the top **Now:** the wheel is on the page already; it opens at the next date, on purpose
- [x] Iqamah (`Iqamah/IqamahPages.swift:105`): adhan to iqamah as a line **Now:** today's adhan to iqamah as a bar with the reminder on it
- [x] Traveling explained (`Location/TravelingModeExplainer.swift:113`) **Now:** done 2027-01-01: the bells of a day at home and on a journey, and shortening beside combining, with its two older drawings
- [x] How Long Is a Flight? (`Location/FlightLengthView.swift`, 2027-01-01): the Earth laid flat round an airport with rings of hours, the globe between two, and that flight beside the closest and the farthest
- [x] Adhan Stats, Prayers (`Calendar/FivePrayersRing.swift`, 2027-01-01): the five prayers round the reader's own day, and the bars under it in the same colors
- [x] The three masjids (`holyThree`, 2027-01-01): how far each is from the others, on the map
- [x] Where the Learn More on a page's card lands (2027-01-01): Zakah, Inheritance, Names of Allah, Hijri dates, Duas and Dhikr each had only words there
- [x] The AR page (`AR/ARHubPage.swift:28`): drawn tiles **Now:** a painting for each view
- [-] Rakaah Guide, Qiblah, Sky, Moon, maps, Prayer Calendar, reminders: pictures already, or working screens

## 2. Quran

- [x] Planner, setting up (`Reader/QuranPlannerView.swift:606`, `:835`): paragraphs. The road of the plan, moving as the date or the amount changes
- [x] Word of the Day (`Words/WordOfDay.swift:219`): three numbers. Where it falls across the 114 surahs, and the Makki and Madani bar
- [x] Every Day of the Plan (`Reader/PlannerTodayView.swift:328`): up to 90 rows of text. A calendar
- [x] Word card, Root (`Models/WordGrammar.swift:814`): where the root falls, its sibling words as bars
- [x] Similar Ayahs (`Search/SimilarAyahs.swift:349`): the map of where they part, in view instead of behind a row
- [x] Repeated Phrases (`Search/Mutashabihat.swift:496`): a small strip of the 114 surahs on each
- [-] Browse by Theme (`Themes/QuranThemes.swift:478`): bars for the domains. Left: 18 bars stood taller than the first theme, and each header already has its count
- [x] Tafsir of the Whole Surah (`Sheets/TafsirSheets.swift:1219`): one block for each group of ayahs
- [x] Word card, Tajweed (`Words/WordByWord.swift:5147`): a bead for each count
- [x] Khatm Complete (`Reader/QuranPlannerView.swift:1553`): the days it took
- [x] Custom Range (`Sheets/CustomRangeSheet.swift:40`): the range lit on the surah
- [-] The tab, Quran Stats, Surah Stats, the hold sheet, the Legend, the running plan: full, or pictured already

## 3. Hadith

- [x] Kinds of Hadith (`Views/HadithIsnadTreeView.swift:1487`): five footers. The drawing Stats already has
- [x] How it reached us, drawn first (`Views/HadithActionsSheet.swift:16`, `HadithResolvedList.swift:1444`)
- [x] Browse by Topic (`Models/HadithTopics.swift:237`): 21 rows of words. Painted tiles
- [x] Narrators (`Views/HadithNarratorViews.swift:728`): number chips. Bars of the generations that filter the list
- [x] Encyclopedia (`Views/HadeethEncView.swift:747`): a paragraph. A card and bars of its topics
- [-] A narrator (`:112`): his place in the chain. The river of his teachers and students already draws it
- [x] A book's card (`Views/HadithBookView.swift:366`): its grades as a bar
- [x] Narrators & Chains: a drawn plate on each door, the road painting on its card. `[-]` Same Chain, Similar Hadiths, Most Chains: lists with at most a sentence above them, nothing for a picture to stand in for
- [-] The tab, Hadith Stats, Book Stats, chapters, chain, tree, explanations: full, or reading

## 4. Islam

- [x] Tajweed Course (`Tajweed/TajweedLessons.swift:22`): 57 of 58 lessons have no picture. Give each the drawing Foundations already has
- [x] Grammar lessons with no figure (`Arabic/GrammarLessonKit.swift:13`): 17
- [x] Hamzah Seats (`Arabic/HamzaSeatsView.swift:16`): 20 rows. Pick two vowels, the seat lights up
- [x] Zakaat al-FiTr (`Fiqh/ZakatAlFitrView.swift:13`): a sack for each person, and when to give
- [x] Inheritance (`Fiqh/InheritanceView.swift:594`): the family tree beside the answer
- [x] Rakah Counter (`Dua/RakahCounterPhoneView.swift:718`): where the phone goes, when it counts
- [x] Waqf (`Tajweed/TajweedTopics.swift:1673`): what is written, what is said
- [x] Vowel Letters (`Arabic/VowelLettersView.swift:12`): five questions as a tree
- [x] Hijri Converter (`DateView.swift:3`): that night's moon, both months on one ruler
- [x] Results and placement (`Content/StudyKit.swift:1063`): a ring with the pass line, a dot for each question
- [x] Zakaah's other rates (`Fiqh/ZakahView.swift:670`): four bars
- [x] Small Letters, When a Wāw Changes, Two Kinds of Tanween, Hamzatul WaSl, MaqSoorah or Yaa
- [x] Quran Words (`Arabic/QuranWordsViews.swift:24`, `:416`): the tier's slice of the whole Quran
- [-] A Name's page (`Names/NamesDepth.swift:191`): five ayahs at most, chosen by hand, so there is nothing to count, and nothing is drawn beside a Name
- [x] Today (`Daily/DailyHub.swift:31`): the day with now on it, under a painting of the hour it is

## 5. Articles

- [x] The Sunnah pages (`Fiqh/SunnahContent.swift`): each of the 129 has its own scene and caption (49 paintings), and 21 have a figure, 12 of them new, seven in place of a table or a timeline. The other 108 already say it in a line, or the nearest figure rests on a hadith the page does not carry
- [x] Yūsuf (`Library/StoriesOfTheProphets.swift:4616`): the dream, the fourteen years, and the three shirts, all in Short
- [x] The other bare stories in Short: Sulaymān, Mūsā and Pharaoh, Nūḥ, LūT, Hūd. `[-]` Ādam: what is told there is unseen
- [x] ʿUmar: when the revelation agreed with him
- [x] More scenes, so 19 articles do not share one library. The Sunnah pages alone now draw on 49
- [-] The pages on the madhhab and Salafiyyah: the "Islam articles" chat wrote them
- [x] The Prophet's ﷺ family (`Figures/FiguresMorePeople.swift`): that chat wrote the pages, the family tree and the dots of who had children are drawn here, names only

## 6. Shared and personal pages

- [x] Ask AI, how it works (`Helpers/AskAI/AskAIChat.swift:322`): six paragraphs as one road **Now:** named stops on one line
- [x] An Ask AI theme's page (`AskAIThemePage.swift:12`): its ayahs across the surahs **Now:** the surahs its ayahs come from
- [-] Your Progress (`Settings/Profile/ProfileView.swift:405`): five cards of number rows **Now:** Your Stats, one tap away, draws the same numbers
- [x] About a tab (`Settings/Pages/TabAbout.swift:166`) **Now:** a painting on its card
- [-] About the app and Credits (`CreditsView.swift`): Settings belongs to another chat, ask first. Left to that chat

## Rules found on the way

- Theme and topic counts are the library's own indexing, not how often the Quran speaks of a thing: the caption says so.
- Numbers are counted from the app's data, never typed.
- At the largest text a picture's own words grow too, or step out of it: the months of the fasting year stand over their days there, and the words of a painted card stand under the painting.
- A picture drawn by hand turns itself in a right-to-left language: the names at the right, the first day beside them.
- A catalog key can belong to another word: "Hamzah" is the reciter (حمزة), the letter is "Hamza".
- No person, animal, prophet, angel or Companion, nothing unseen, nothing beside a Name of Allah.

## Where the work stands

See the ticks above. Scratch tools live in the job's own folder and may be gone after a restart; the ones that stay are in the memory folder's `typecheck/` and in `Scripts/qa/README.md`.
