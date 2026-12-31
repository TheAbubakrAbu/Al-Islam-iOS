// iCloud Backup is Al-Islam's alone: this file compiles only where `HAS_ICLOUD_BACKUP` is defined
// (Al-Islam's project settings). The companion apps never receive it (sync-manifests).
#if HAS_ICLOUD_BACKUP
import Foundation

/// What an iCloud backup carries, key by key (Docs/Engineering/iCloud Sync Guide.md, section 5a).
///
/// A backup is an explicit list and never "whatever is in UserDefaults": restoring a device-only
/// key onto another phone (a migration flag, the armed-notification signature, a cached location)
/// breaks things quietly, the adhan schedule first among them. Every saved key in the sources is
/// therefore in exactly one class:
///
/// - **content**: `Settings.contentStorageKeys`, the list a keep-content reset preserves. Restored by
///   Replace and by Merge, each under a rule in `CloudMergeRules`.
/// - **preference**: `preferenceKeys` and `appGroupPreferenceKeys`. Restored by Replace only; a Merge
///   leaves this device's settings alone.
/// - **device-only**: `deviceOnlyKeys` and `deviceOnlyPrefixes`. Never backed up.
///
/// `Scripts/check_cloud_manifest.py` fails when a key named in the sources is in no list, and the
/// DEBUG launch argument `-cloudKeyAudit` does the same against the live defaults domain (for keys
/// built from strings). Nothing here names an app type, so the file compiles in the sibling apps,
/// where a key for a feature they lack is simply never present.
///
/// Three of the lists are not kept here at all (guide, section 12): the content list is the reset's
/// (`Settings.contentStorageKeys`), the app-group keys are the `backedUp` rows of the table the reset
/// and the watch sync read (`Settings.appGroupPreferences`), and every key the watch syncs
/// (`Settings.watchSyncedAppStorageKeys`) is a preference by construction.
enum CloudManifest {
    static var contentKeys: [String] { Settings.contentStorageKeys }

    /// Standard-defaults preferences: appearance, reading, prayer, notification and share options,
    /// the About You answers, and the small "how I left this screen" choices. The hand-kept list
    /// below plus whatever the watch syncs, so a key added to the watch sync is backed up without
    /// a second edit here (and the script fails if the watch list ever names a content key).
    static let preferenceKeys: [String] = {
        var seen = Set(listedPreferenceKeys)
        var keys = listedPreferenceKeys
        for key in Settings.watchSyncedAppStorageKeys where seen.insert(key).inserted { keys.append(key) }
        // The per-screen Advanced Settings switches, built by interpolation (`AdvancedScreen.storageKey`),
        // so no list could name them all and the source scan never saw eight of the ten (Quality Guide T4).
        for key in Settings.AdvancedScreen.allCases.map(\.storageKey) where seen.insert(key).inserted { keys.append(key) }
        return keys
    }()

    static let listedPreferenceKeys: [String] = [
        "THEfontArabic", "THEkeepAyahSheetOpen", "acceptedBetaQiraatNotice", "adhanAutoPlayInApp", "adhanNotificationSound", "adhanOverridesSilentMode",
        "adhanSoundAsr", "adhanSoundDhuhr", "adhanSoundFajr", "adhanSoundIsha", "adhanSoundMaghrib",
        "alIslamGlow", "alertToneSound", "arSkyShowsStars", "arSkyShowsYear", "arabicAlphabetPane", "arabicFilterMode", "arabicLetterSizeIndex",
        "arabicShelfAxisPlace", "arabicShelfAxisQualities", "arabicShelfAxisRules", "arabicWriteOutShaddah", "arabicWriteOutShaddahTanween",
        "arabicWriteOutTanween", "askAIEngine", "askAIScope",
        "automaticKhatmCompletion", "ayahPreviewCardScale", "ayahSheetKeepsScreenOn", "beginnerMode", "betaQiraatEnabled",
        "calculationAutomatic", "classicLook", "classicLookInLowPower", "cleanArabicText",
        "colorSchemeString", "confirmedMinshawiAyahFallbackReciterIDs", "copyAyahArabic",
        "copyAyahEnglishMustafa", "copyAyahEnglishSaheeh", "copyAyahOtherTranslation", "copyAyahTransliteration", "customFajrAngle",
        "customIshaAngle", "customRangeRepeatForever", "customRangeRepeatPerAyah", "customRangeRepeatSection",
        "customRangeSelectionMode", "dailyRolloverAtFajr", "dateConverterDirection", "dateNotifications", "dateNotificationsDayBefore",
        "defaultView", "displayQiraah", "englishFontSize", "extraReminders", "faraidShowWider",
        "fontArabicSize", "gridModeIslamRaw", "gridModeSettingsRaw",
        "hadithArabicFontSize", "hadithBeginnerMode", "hadithChainFirst", "hadithChainHidden", "hadithChainOneLine", "hadithChapterSearchCompact", "hadithEnglishFontSize", "hadithGrader", "hadithGridMode", "hadithSearchFilterPreferences",
        "hadithSearchHelpCollapsed", "hadithSearchHelpRemoved", "hapticOn", "helpDoorsCollapsed", "helpDoorsHidden",
        "hideEnglishInArabicLetters", "hideHadithDots", "hideHadithTashkeel", "hideIslamTashkeel", "highlightAllahNames",
        "highlightAllahNamesHadith", "highlightAllahNamesIslam", "highlightPlayingWords", "hijriCalendarDisplayMode",
        "islamArabicFontFace", "islamArabicSizeIndex", "islamArticleLength", "islamArticleLengthNoAsk", "islamGroupResources", "islamSearchFilterPreferences", "juzHeaderShowsTransliteration", "keepAyahSheetOpenOnPlay", "keepScreenOn", "khatmGroupByJuz", "launchTab", "launchTabChosen", "letterCombinationsGrouping", "letterCombinationsLevel", "liquidGlassEverywhere",
        "mushafFitPage", "mushafHafsPDFEdition", "mushafPDFAppearance", "mushafPageLanguage",
        "mushafTwoPageSpread", "naggingAsr", "naggingAyahInLastCall", "naggingDeadlineStarts",
        "naggingDhuhr", "naggingDuha", "naggingFajr", "naggingFollowUpMinutes", "naggingInterval",
        "naggingIsha", "naggingIslamicMidnight", "naggingLastCalls", "naggingLastThird",
        "naggingLoudLastCall", "naggingMaghrib", "naggingMode",
        "naggingPerDeadlineStart", "naggingSound", "naggingStartOffset", "naggingSunrise", "namesOrder", "nextIncludesOptionalPrayers", "notificationAsr",
        "notificationDhuhr", "notificationDuha", "notificationFajr", "notificationIsha",
        "notificationIslamicMidnight", "notificationLastThird", "notificationMaghrib", "notificationPreviewHidden", "notificationSunrise", "notificationsEnabled",
        "nowPlayingExpanded", "offsetAsr", "offsetDhuhr", "offsetFajr", "offsetIsha", "offsetMaghrib",
        "offsetSunrise", "prayerDisplayModeV2", "prayerNotificationEndTimes", "prayerNotificationEnglishNames", "prayerNotificationIshaEndsAtFajr",
        "prayerTimesMapShowCityTime", "prayerTimesMapShowDuha", "prayerTimesMapShowIslamicMidnight",
        "prayerTimesMapShowLastThird", "prayerTrackerInsightsRange", "preNotificationAsr", "preNotificationDhuhr", "preNotificationDuha",
        "preNotificationFajr", "preNotificationIsha", "preNotificationIslamicMidnight",
        "preNotificationLastThird", "preNotificationMaghrib", "preNotificationSunrise",
        "qiraahCompareHideDots", "qiraahCompareHideTashkeel", "qiraahCompareShowMadds", "qiraahCompareShowRules", "qiraahCompareShowSites", "qiraahCompareShowTajweed", "qiraahDuelATag",
        "qiraahDuelBTag", "qiraahDuelMode", "qiraahSmartComparison",
        "qiraatExplorerDuelA", "qiraatExplorerDuelB", "qiraatExplorerEveryDifference",
        "qiraatExplorerFontSize", "qiraatExplorerIntroSeen", "qiraatExplorerLetters", "qiraatExplorerMadds",
        "qiraatExplorerMode", "qiraatExplorerOnlyDifferences", "qiraatExplorerPlace", "qiraatExplorerRiwayah", "qiraatExplorerRules",
        "qiraatPlacePickerScope", "qiraatReadingsByQiraah",
        "quran.surahInfo.arabic", "quran.surahInfo.source", "quran.tafsir.author", "quranArabicScriptStyle", "quranBackground", "quranGridMode",
        "quranPageMode", "plannerGroup", "quranPlannerReminderEnabled", "quranPlannerReminderMinutes",
        "quranSearchFilterPreferences", "quranSearchHelpCollapsed", "quranSearchHelpRemoved", "quranSortDirection", "quranSortMode",
        "quranSurahSearchCompact",
        "quranTranslationLanguage",
        "quranTestModeEndsOnLeave", "quranTestModeHides", "quranTestModeReveals", "quranTestModeRevealsRecited", "quranWaslSign",
        "oneArabicFont", "ownIslamArabicFontFace", "quotesShowTajweed", "quranicMadd", "quranicSukoon", "quranicSukoonInLetterPractice", "readerLegendPage", "recitationSpeed", "reciteType", "reciter", "reciterId",
        "removeArabicDots", "westernAyahNumbers", "riwayahPickerSort", "riwayahReadingRulesFullColor", "riwayahTajweedHiddenRules", "saveLastListenedAyah", "saveLastListenedSurah",
        "saveLastReadAyah", "searchFilterBarEveryButton", "searchForSurahs", "searchOpensOnAIResults",
        "shareArabicFont", "shareAyahBackdrop",
        "shareAyahLastActionMode", "shareDuaArabic", "shareDuaBackdrop", "shareDuaFontFace", "shareDuaHideTashkeel",
        "shareDuaLastActionMode", "shareDuaSource", "shareDuaTranslation", "shareDuaTransliteration",
        "shareHadithArabic", "shareHadithBackdrop", "shareHadithChain",
        "shareHadithChainLayout", "shareHadithChapter", "shareHadithCompiler", "shareHadithEnglish",
        "shareHadithFontFace", "shareHadithFullTitle",
        "shareHadithHideTashkeel", "shareHadithIncludeNote", "shareHadithLastActionMode",
        "shareHadithReference", "shareHadithRelated", "shareHadithTags",
        "shareIncludeRiwayah", "shareLetterBackdrop", "shareLetterFacts", "shareLetterFontFace", "shareLetterForms",
        "shareLetterGlyph", "shareLetterLastActionMode", "shareLetterName", "shareLetterSound",
        "shareNameArabic", "shareNameBackdrop", "shareNameDescription",
        "shareNameFirstFound", "shareNameFontFace", "shareNameLastActionMode", "shareNameOtherNames",
        "shareNameTranslation", "shareNameTransliteration", "shareShowAyahInformation",
        "sharePageArabic", "sharePageBackdrop", "sharePageLastActionMode", "sharePageLink", "sharePageSource",
        "sharePageWhole", "sharePageWords", "shareShowSurahInformation",
        "shareWordAyah", "shareWordBackdrop", "shareWordGrammar", "shareWordLastActionMode", "shareWordMeaning",
        "shareWordReference", "shareWordRoot", "shareWordTajweed", "shareWordTransliteration", "shortAdhanAsr", "shortAdhanDhuhr", "shortAdhanFajr", "shortAdhanIsha",
        "shortAdhanMaghrib", "showAccentGlow", "showArabicText", "showAyahOfTheDay", "showBookmarks",
        "showDescription", "showDuha", "showEnglishMustafa", "showEnglishSaheeh", "showFavoriteLetters",
        "showFavoriteNames", "showFavorites", "showFullSurahRow", "showHadithArabic", "showHadithArabicGrade", "showHadithBookmarks", "showHadithChainCounts", "showHadithChapterHeadings",
        "showHadithEnglish", "showHadithFavoriteBooks", "showHadithOfTheDay", "showIslamFavorites", "showIslamicMidnight",
        "showJumpRail", "showJuzRail", "showLastThird", "showMuqattaatHelper", "showOtherQiraatReciters", "showPageJuzDividers",
        "showPrayerInfo", "showRevelationNumber", "showRiwayahReadingRules", "showSimilarAyahCounts", "showSkyScene", "showSkyView", "showTasbihStats", "showTajweedBareNuunMeem", "showTajweedColors",
        "showTajweedGeneralGhunnah", "showTajweedHamzatWaslSilent", "showTajweedIdghamBiGhunnahHeavy",
        "showTajweedIdghamBilaGhunnah", "showTajweedIkhfaa", "showTajweedIqlab", "showTajweedLamShamsiyah",
        "showTajweedMadd246", "showTajweedMaddConnected", "showTajweedMaddNatural2",
        "showTajweedMaddNaturalMiniature", "showTajweedMaddNecessary6", "showTajweedMaddSeparated",
        "showTajweedQalqalah", "showTajweedSukoonJazm", "showTajweedTafkhim", "showTranslationFootnotes", "showTransliteration",
        "transliterationSizeStep", "saheehSizeStep", "clearQuranSizeStep",
        "showWordOfTheDay", "skyCountdownStyle", "skyFillsAdhanTab", "skyGradients", "skySceneStyle", "skyShowsWeather",
        "startHereHidden",
        "startHereVisited", "storiesOfTheProphetsListing", "sunnahReminders", "switchHijriDateAtMaghrib", "tabSectionChoices", "tabSectionsCollapsed",
        "tajweedCompareGrouping",
        "tajweedCustomColors", "tasbihFreeCycle", "rakahCounterTarget", "rakahCounterTaps", "qadaGoalPerDay", "fastingRemindWeekly", "fastingRemindWhiteDays", "fastingRemindShawwal", "fastingRemindMakeUp", "fastingRemindBeforeFajr", "iqamahEnabled", "iqamahTimes", "iqamahNotification", "iqamahNotificationLead", "adhanCounter", "trackerCongregationEnabled", "trackerSunnahEnabled", "flightAutomatic", "travelAutomatic",
        "travelingShowFullPrayers", "usageRecording", "useFontArabic", "userBackground", "weatherDayChart", "wordByWordInline",
        "wordByWordInlineTranslation", "wordByWordInlineTransliteration", "wordByWordMeanings",
        "wordSimpleLettersApart", "wordSimpleMerged", "wordSimplePrintMarks", "wordSimpleShaddah", "wordSimpleSilent", "wordSimpleSmallLetters",
        "wordSimpleTajweed", "wordSimpleTanween", "wordSimpleWasl", "wordStudyLastTab", "youInNumbersRange",
        "zakahNisabBasis", "zakahYearBasis",
    ]

    /// Preferences that live ONLY in the app group (the widgets read them there): the `backedUp`
    /// rows of `Settings.appGroupPreferences` (all but `travelingMode`, which is location-derived).
    /// Captured only when chosen (`Settings.explicitlySetKeys`), written to the group store on a
    /// Replace, then assigned through their setters (`Settings.storedContentWasReplaced`).
    static let appGroupPreferenceKeys: [String] = Settings.appGroupPreferences.filter(\.backedUp).map(\.key)

    /// The Documents files that are the user's. Carried as opaque bytes: the journal is written by
    /// a plain `JSONEncoder` and most of the app by `Settings.encoder`, and a backup that never
    /// decodes either cannot damage either date format.
    static var files: [String] { Settings.contentDocumentFiles }

    /// Never backed up: `Settings.deviceOnlyStorageKeys` and `deviceOnlyStoragePrefixes`. Kept in
    /// Settings.swift, like the content list, because a keep-content reset spares them too and that
    /// file compiles in the sibling apps, where this one does not (Quality Guide G10).
    static var deviceOnlyKeys: [String] { Settings.deviceOnlyStorageKeys }

    /// Whole families that are device-only: the watch sync's bookkeeping, and the backup's own.
    static var deviceOnlyPrefixes: [String] { Settings.deviceOnlyStoragePrefixes }

    // MARK: Lookups

    static let contentKeySet = Set(Settings.contentStorageKeys)
    static let preferenceKeySet = Set(preferenceKeys)
    static let deviceOnlyKeySet = Set(deviceOnlyKeys)

    /// Whether any list names the key. Apple's own keys in the domain (`Apple…`, `NS…`, `com.apple.…`,
    /// `AK…`, `PK…`, `WebKit…`, `INNext…`) are not the app's to classify.
    static func isClassified(_ key: String) -> Bool {
        contentKeySet.contains(key) || preferenceKeySet.contains(key) || deviceOnlyKeySet.contains(key)
            || appGroupPreferenceKeys.contains(key)
            || deviceOnlyPrefixes.contains(where: key.hasPrefix)
            // A rescued blob that did not decode ("<key>.corrupt"): this device's, never backed up.
            || key.hasSuffix(UserDataRescue.rescueSuffix)
    }

    static func isSystemKey(_ key: String) -> Bool {
        ["Apple", "NS", "com.apple.", "AK", "PK", "WebKit", "INNext", "MSV", "MultiPath", "METAL", "CK", "UIKit"]
            .contains(where: key.hasPrefix)
    }
}
#endif
