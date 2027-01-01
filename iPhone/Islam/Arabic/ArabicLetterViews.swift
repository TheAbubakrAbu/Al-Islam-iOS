import SwiftUI

struct TashkeelLettersView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Two mark chips across at the accessibility text sizes (three is the family-aligned default).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let shaddahMark = arabicShaddahMark

    /// Every mark the per-letter detail shows - the short vowels, the long vowels, the tanween, the madd
    /// forms, the dagger alif and the miniatures, both sukoons, and the shaddah. This screen is the same table
    /// read the other way round, so it must not be a subset of it.
    ///
    /// The two sukoons are the exception: they're the same mark in two scripts (the plain one and the Uthmani
    /// one), so they share a single chip and the script is chosen below the grid - two tiles for one idea left
    /// the grid with an odd tile hanging off the end.
    private var marks: [Tashkeel] {
        tashkeels.filter { $0.english != Self.quranicSukoonName }
    }

    // Names in the mark table (`Tashkeel.english`), as are the ones in `markFamilies` and
    // `TashkeelDetailSheet.maqsurahMarks`: keys, never shown as they are, so they keep the table's own
    // spelling. In the diacritics they matched nothing, and the marks fell under OTHER with no sukoon
    // in the every-mark rows (2026-12-29; `ArabicSpellingPagesTests` holds them to the table).
    static let plainSukoonName = "Sukuun 1"
    static let quranicSukoonName = "Sukuun 2"

    /// Baa is the carrier in the chips. A harakah drawn on a bare tatweel (ـَ) is a floating stroke that reads
    /// as nothing; on a real letter it reads as the syllable it is.
    private static let carrierLetter = "ب"

    /// What a mark can actually be placed on: the letters, plus the standalone hamza.
    ///
    /// Alif is excluded. It never carries a harakah of its own - it's the long vowel that a *previous* letter's
    /// fatha lengthens (or a seat for a hamza), so "أَلِف with a damma" isn't a thing that occurs.
    private var letters: [LetterData] {
        standardArabicLetters.filter { $0.letter != "ا" }
            + otherArabicLetters.filter { $0.letter == "ء" }
    }

    @State private var selectedMarkName = "Fatha"
    /// Which vowel rides on the shaddah, or nil for the bare doubling. Only used while Shaddah is selected.
    @State private var shaddahVowelName: String?
    /// Which sukoon is drawn: the plain one, or the Uthmani one a mushaf prints. The ONE "Use Quranic
    /// Sukoon" setting the letter pages, the Reading Test and Settings share. This screen used to keep a
    /// private choice that started on Normal every visit, so the setting never reached it (and the
    /// written-out shaddah lines below, which did follow the setting, could disagree with the chip).
    private var useQuranicSukoon: Bool { islamSettings.quranicSukoonInLetterPractice }
    @State private var detailLetter: LetterData?

    /// The one row being taught right now. Shared with the per-letter practice tables, so exactly one
    /// thing anywhere is ever selected - and only the selection carries a play button.
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    /// The letter page's two switches (`ArabicWriteOut`), both here because this page shows both marks
    /// together: on, every tanween (or every shaddah) on it is written out beneath itself, in the letter
    /// tiles, the every-mark rows and the shaddah sheet.
    @AppStorage(ArabicWriteOut.tanweenKey) private var tanweenStored = ArabicWriteOut.oldChoice
    @AppStorage(ArabicWriteOut.shaddahKey) private var shaddahStored = ArabicWriteOut.oldChoice
    private var writeOutTanween: Bool { tanweenStored || ArabicWriteOut.forcedOn }
    private var writeOutShaddah: Bool { shaddahStored || ArabicWriteOut.forcedOn }

    /// A letter's own chevron choice for its every-mark row, over the switch. A letter missing here
    /// follows the switch.
    @State private var allMarksOverrides: [Int: Bool] = [:]

    /// The same for the vowels of the shaddah detail sheet.
    @State private var detailVowelOverrides: [String: Bool] = [:]

    /// The mark actually drawn. For the sukoon that's whichever script is chosen below the grid; for everything
    /// else it's simply the chip you picked.
    private var selectedMark: Tashkeel? {
        if isSukoon, useQuranicSukoon {
            return tashkeels.first { $0.english == Self.quranicSukoonName }
        }
        return marks.first { $0.english == selectedMarkName }
    }

    private var isShaddah: Bool { selectedMarkName == "Shaddah" }
    private var isSukoon: Bool { selectedMarkName == Self.plainSukoonName }

    private var shaddahVowels: [Tashkeel] {
        ["Fatha", "Kasra", "Damma"].compactMap { name in tashkeels.first { $0.english == name } }
    }

    private var useQuranicFont: Bool { settings.useFontArabic }

    /// "Sukuun 1" / "Sukuun 2" are how the mark table distinguishes the two scripts; to the reader they are both
    /// just the sukoon, and the script is a choice made below the grid. `english` is the table's key, so
    /// it is shown through the catalog.
    private func displayName(_ mark: Tashkeel) -> String {
        (mark.english == Self.plainSukoonName || mark.english == Self.quranicSukoonName)
            ? String(localized: "Sukoon") : mark.english.localizedDisplay
    }

    /// The hamza has no consonant sound of its own in the table, so it gets the glottal stop.
    private func baseSound(_ letter: LetterData) -> String {
        letter.sound.isEmpty ? "ʾ" : letter.sound
    }

    private func glyph(_ letter: LetterData) -> String {
        guard let mark = selectedMark else { return letter.letter }
        if isShaddah {
            let vowel = shaddahVowelName.flatMap { name in shaddahVowels.first { $0.english == name } }
            return letter.letter + Self.shaddahMark + (vowel?.tashkeelMark ?? "")
        }
        return withMaqsurah(letter.letter + mark.tashkeelMark, letter: letter.letter, mark: mark)
    }

    /// The "an" tanween's two spellings side by side, the alif's first (on the right); any other mark as it is.
    private func withMaqsurah(_ glyph: String, letter: String, mark: Tashkeel) -> String {
        guard let second = tanweenOnMaqsurah(letter: letter, tanweenName: mark.english) else { return glyph }
        return glyph + "\u{2002}" + second
    }

    /// How the marked letter is read: "ba", "bun", "b" (sukoon), "bb" (shaddah), "bba" (shaddah + fatha).
    private func reading(_ letter: LetterData) -> String {
        let sound = baseSound(letter)
        guard let mark = selectedMark else { return sound }

        if isShaddah {
            let vowel = shaddahVowelName.flatMap { name in shaddahVowels.first { $0.english == name } }
            return sound + sound + (vowel?.transliteration ?? "")
        }
        // A sukoon carries no vowel, so the letter is just its own consonant sound.
        return sound + mark.transliteration
    }

    /// The chip's specimen: the mark drawn on baa.
    private func carrierGlyph(_ mark: Tashkeel) -> String {
        withMaqsurah(Self.carrierLetter + mark.tashkeelMark, letter: Self.carrierLetter, mark: mark)
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            Group {
                markPickerSection
                lettersSection
                // Every mark on one letter is that letter's own page on the watch: twenty-nine rows of it
                // here were ten more screens.
                #if os(iOS)
                allMarksSection
                #endif
                tanweenWordsSection
                defaultTashkeelSection
                #if os(iOS)
                historySection
                #endif
            }
            .themedListRowBackground()

        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicAlphabet")
        .navigationTitle("Tashkeel")
        .onDisappear {
            ArabicSpeech.shared.stop()
            ArabicPracticeSelection.shared.clear()
        }
        #if DEBUG
        // "-tashkeelScrollTo tanweenWords": the section below the fold into a screenshot (the page
        // cannot be scrolled from a script). A target ending in "End" is a row brought up from the
        // bottom ("historyEnd": the foot of the stages card, above its door).
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let idx = arguments.firstIndex(of: "-tashkeelScrollTo"), arguments.indices.contains(idx + 1) {
                let target = arguments[idx + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation { proxy.scrollTo("tashkeelSection_" + target, anchor: target.hasSuffix("End") ? .bottom : .top) }
                }
            }
        }
        #endif
        #if os(iOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            // The size slider stays: watching the letters grow IS the control. The face picker moved to
            // Settings -> Islam Settings -> Arabic Text, where the one setting lives once
            // (Abu, 2026-09-19).
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                ArabicSizeSlider()
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
        }
        .sheet(item: $detailLetter) { letter in
            SheetNavigationContainer {
                shaddahDetail(for: letter)
            }
            // Read, not acted in: half a screen cut its explanation short (Design Grammar, section 6).
            .smallMediumSheetPresentation(startLarge: true)
        }
        .pageBarHidesEnglish()
        .pageBarShare(.arabicTopic("tashkeel"))
        #endif
        }
    }

    /// The marks in the families they are taught in, three to a family so each fills one row of chips.
    ///
    /// They used to be one flat grid of twenty-three, four across: no order a learner could read, names
    /// shrunk to fit a quarter of the width ("Alif MaqSuurah Madd"), and a last row one tile short (Abu,
    /// 2026-09-20: make the page look better). Anything the table gains later and no family claims still
    /// shows, under "Other", so a new mark can never silently vanish from this screen.
    static let markFamilies: [(title: String, names: [String])] = [
        (String(localized: "Short vowels"), ["Fatha", "Kasra", "Damma"]),
        (String(localized: "Long vowels"), ["Alif", "Yaa", "Waaw"]),
        (String(localized: "Tanween"), ["Fathatayn", "Kasratayn", "Dammatayn"]),
        (String(localized: "Small vowel letters"), ["Dagger Alif", "Miniature Yaa", "Miniature Waaw"]),
        (String(localized: "Madd"), ["Alif Madd", "Yaa Madd", "Waaw Madd"]),
        (String(localized: "Small madd"), ["Small Alif Madd", "Small Yaa Madd", "Small Waaw Madd"]),
        (String(localized: "Alif maqSoorah"), ["Alif MaqSuurah", "Alif MaqSuurah 2", "Alif MaqSuurah Madd"]),
        (String(localized: "Sukoon and shaddah"), [plainSukoonName, "Shaddah"]),
    ]

    private var groupedMarks: [(title: String, marks: [Tashkeel])] {
        let all = marks
        var groups = Self.markFamilies.map { family in
            (title: family.title, marks: family.names.compactMap { name in all.first { $0.english == name } })
        }
        let claimed = Set(Self.markFamilies.flatMap(\.names))
        let unclaimed = all.filter { !claimed.contains($0.english) }
        if !unclaimed.isEmpty { groups.append((title: String(localized: "Other"), marks: unclaimed)) }
        return groups.filter { !$0.marks.isEmpty }
    }

    /// The mark whose detail sheet is open, from the specimen card's info button.
    @State private var infoMark: Tashkeel?

    private var baaLetter: LetterData? { standardArabicLetters.first { $0.letter == Self.carrierLetter } }

    /// The chosen mark, large, on the carrier letter, with what it is called and how long it is held:
    /// the page opens on what you picked instead of on a wall of chips.
    @ViewBuilder
    private var specimenCard: some View {
        if let mark = selectedMark {
            let vowel = isShaddah ? shaddahVowelName.flatMap { name in shaddahVowels.first { $0.english == name } } : nil
            let spoken = Self.carrierLetter + mark.tashkeelMark + (vowel?.tashkeelMark ?? "")
            let glyph = withMaqsurah(spoken, letter: Self.carrierLetter, mark: mark)
            let reading = isShaddah ? "bb" + (vowel?.transliteration ?? "") : "b" + mark.transliteration

            #if os(watchOS)
            HStack(alignment: .center, spacing: 8) {
                Text(glyph)
                    .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 32, relativeTo: .largeTitle) : .title)
                    .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(width: WatchScreen.isNarrow ? 46 : 54, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(settings.accentColor.color.opacity(0.16))
                    )

                VStack(alignment: .leading, spacing: 0) {
                    Text(displayName(mark) + (vowel.map { " + \($0.english.localizedDisplay)" } ?? ""))
                        .font(.caption2.weight(.semibold))

                    Text(mark.arabic)
                        .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 14, relativeTo: .footnote) : .footnote)
                        .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                        .foregroundColor(.secondary)

                    if !settings.hideEnglishInArabicLetters {
                        Text("Reads \u{201C}\(reading)\u{201D}")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

                PracticeListenButton(text: spoken)
            }
            .padding(.vertical, 2)
            #else
            HStack(alignment: .center, spacing: 14) {
                Text(glyph)
                    .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 46, relativeTo: .largeTitle) : .largeTitle)
                    .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(minWidth: 76)
                    .padding(.vertical, useQuranicFont ? 0 : 8)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(settings.accentColor.color.opacity(0.10))
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(displayName(mark) + (vowel.map { " + \($0.english.localizedDisplay)" } ?? ""))
                        .font(.headline)

                    Text(mark.arabic)
                        .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 18, relativeTo: .body) : .body)
                        .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                        .foregroundColor(.secondary)

                    if !settings.hideEnglishInArabicLetters {
                        Text(mark.length.map { String(localized: "Reads \u{201C}\(reading)\u{201D}, \($0.localizedDisplay)") }
                             ?? String(localized: "Reads \u{201C}\(reading)\u{201D}"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let length = mark.length {
                        Text(length.localizedDisplay)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer(minLength: 4)

                VStack(spacing: 8) {
                    PracticeListenButton(text: spoken)

                    Button {
                        settings.hapticFeedback()
                        infoMark = mark
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.title3)
                            .foregroundColor(settings.accentColor.color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("About \(displayName(mark))")
                }
            }
            .padding(.vertical, 4)
            .rowSeparatorFromLeadingEdge()
            .sheet(item: $infoMark) { mark in
                if let baa = baaLetter {
                    TashkeelDetailSheet(
                        tashkeel: mark,
                        letterData: baa,
                        reading: "b" + mark.transliteration,
                        useQuranicFontForLetter: useQuranicFont
                    )
                    // Half a screen showed the mark and its name, and none of what the sheet explains.
                    .smallMediumSheetPresentation(startLarge: true)
                }
            }
            #endif
        }
    }

    private var markPickerSection: some View {
        Section {
            specimenCard

            VStack(alignment: .leading, spacing: WatchMetric.pick(12, watch: 6)) {
                ForEach(groupedMarks, id: \.title) { group in
                    VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 3)) {
                        Text(group.title.localizedUppercase)
                            .font(WatchMetric.pick(Font.caption2.weight(.semibold), watch: Font.footnote))
                            .foregroundColor(.secondary)

                        // Three fixed columns, not an adaptive grid: every family lines up under the
                        // one above it, and a name gets a third of the row instead of a quarter.
                        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                        // height on each self-sizing pass, which iOS 26 traps on. Right to left, as the
                        // rows of every mark below read: fatha on the right, then kasra, then damma.
                        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 3, spacing: WatchMetric.pick(8, watch: 4), rightToLeft: true) {
                            ForEach(group.marks, id: \.english) { mark in
                                markChip(mark)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 4)

            if isShaddah {
                // A bare shaddah is only ever half the story - these are the readings it actually appears with.
                Picker("Shaddah vowel", selection: $shaddahVowelName) {
                    Text("Shaddah").tag(String?.none)
                    ForEach(shaddahVowels, id: \.english) { vowel in
                        Text(verbatim: "+ \(vowel.english.localizedDisplay)").tag(String?.some(vowel.english))
                    }
                }
                #if !os(watchOS)
                .pickerStyle(.segmented)
                #endif
            }

            if isSukoon {
                // Same mark, two scripts: the plain sukoon, and the Uthmani one a printed mushaf uses.
                // A plain binding (the picker rule): the segmented indicator animates itself.
                Picker("Sukoon script", selection: $islamSettings.quranicSukoonInLetterPractice) {
                    Text("Normal").tag(false)
                    Text("Quranic").tag(true)
                }
                #if !os(watchOS)
                .pickerStyle(.segmented)
                #endif
            }

            // The letter page's two switches, the same settings (Abu, 2026-12-09, apart since 2026-12-23).
            Toggle("Write Out Tanween", isOn: Binding(
                get: { writeOutTanween },
                set: { newValue in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        tanweenStored = newValue
                        allMarksOverrides = [:]
                    }
                }
            ))
            .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
            .tint(settings.accentColor.color)

            Toggle("Write Out Shaddah", isOn: Binding(
                get: { writeOutShaddah },
                set: { newValue in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        shaddahStored = newValue
                        allMarksOverrides = [:]
                        detailVowelOverrides = [:]
                    }
                }
            ))
            .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
            .tint(settings.accentColor.color)
        } header: {
            Text("HARAKAH")
        } footer: {
            #if os(iOS)
            Text("Pick a mark to see it on every letter below.")
            #endif
        }
    }

    private func markChip(_ mark: Tashkeel) -> some View {
        let isSelected = mark.english == selectedMarkName
        // The sukoon chip previews whichever script is currently chosen, so the tile matches the letters below.
        let previewMark = (mark.english == Self.plainSukoonName && useQuranicSukoon)
            ? (tashkeels.first { $0.english == Self.quranicSukoonName } ?? mark)
            : mark

        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                selectedMarkName = mark.english
                if mark.english != "Shaddah" { shaddahVowelName = nil }
            }
        } label: {
            VStack(spacing: 1) {
                // Drawn on baa, not on a bare tatweel: a floating stroke isn't recognizable, "بَ" is.
                Text(carrierGlyph(previewMark))
                    .font(useQuranicFont ? settings.scalableIslamArabicFont(base: WatchMetric.pick(24, watch: 20), relativeTo: .title2) : .title2)
                    .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(isSelected ? settings.accentColor.color : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: WatchMetric.pick(32, watch: 28))
                    .fixedSize(horizontal: false, vertical: true)

                Text(displayName(mark))
                    .font(WatchMetric.pick(Font.caption2, watch: Font.footnote))
                    .multilineTextAlignment(.center)
                    // A line for each word, so "Alif MaqSuurah 2" keeps the 2 that tells it from its neighbor.
                    .wrapOnPhone(watchLines: displayName(mark).split(separator: " ").count, watchScale: 0.65)
                    .foregroundColor(isSelected ? settings.accentColor.color : .secondary)
            }
            // A row's chips one height, whichever name takes two lines.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, WatchMetric.pick(5, watch: 3))
            .padding(.horizontal, 2)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(settings.accentColor.color.opacity(isSelected ? 0.18 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isSelected ? settings.accentColor.color : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var lettersSection: some View {
        Section(selectedMark.map { String(localized: "LETTERS WITH \(displayName($0).localizedUppercase)") } ?? String(localized: "LETTERS")) {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. Right to left, the alphabet's own order:
            // baa on the right, then taa, then thaa (Abu, 2026-11-30).
            // Wider tiles for the "an" tanween, which shows its two spellings in each.
            SummaryTileGrid(adaptiveMinimum: selectedMarkName == "Fathatayn" ? WatchMetric.pick(92, watch: 62) : WatchMetric.pick(60, watch: 42),
                            spacing: WatchMetric.pick(6, watch: 4), rightToLeft: true) {
                ForEach(letters) { letter in
                    letterTile(letter)
                }
            }
            .padding(.vertical, 2)
            #if DEBUG
            // "-tashkeelScrollTo letters" (see `body`).
            .id("tashkeelSection_letters")
            #endif
        }
    }

    /// The grid read the other way round, all at once: one row per letter carrying every core mark side by
    /// side - the short vowels, the sukoon, the three tanween, and beneath them the shaddah with each vowel.
    /// The grid above answers "one mark on every letter"; this answers "every mark on one letter" without
    /// touching the picker. The long vowels and madd forms stay in the grid only - ten glyphs to a line is
    /// already the limit of legible.
    static let allMarksCoreNames = ["Fatha", "Kasra", "Damma", plainSukoonName, "Fathatayn", "Kasratayn", "Dammatayn"]

    /// بَ بِ بُ بْ بًا بًى بٍ بٌ - written fatha-first, so under right-to-left rendering the fatha lands on the
    /// right, the order the marks are taught in. Em-spaced like the letter forms, so the groups stay separate.
    private func allMarksLine(_ letter: LetterData) -> String {
        Self.allMarksCoreNames
            // The sukoon in the script the setting picks, like the written-out shaddah line beneath.
            .map { $0 == Self.plainSukoonName && useQuranicSukoon ? Self.quranicSukoonName : $0 }
            .compactMap { name in tashkeels.first { $0.english == name } }
            .map { withMaqsurah(letter.letter + $0.tashkeelMark, letter: letter.letter, mark: $0) }
            .joined(separator: "\u{2002}")
    }

    /// بَّ بِّ بُّ - the shaddah carrying each short vowel, the second line of each row.
    private func allMarksShaddahLine(_ letter: LetterData) -> String {
        ["\u{064E}", "\u{0650}", "\u{064F}"]
            .map { letter.letter + Self.shaddahMark + $0 }
            .joined(separator: "\u{2002}")
    }

    /// The three tanween of the first line written out with the nuun each hides, in the fatha, kasra,
    /// damma order, so each sits under the short vowel it is built on, as the shaddah line does.
    private func allMarksTanweenExpandedLine(_ letter: LetterData) -> String {
        ["Fathatayn", "Kasratayn", "Dammatayn"]
            .compactMap { tanweenWrittenOut(letter: letter.letter, tanweenName: $0) }
            .joined(separator: "\u{2002}")
    }

    /// The same shaddah line written out as what a shaddah IS: the letter with sukoon, then the letter
    /// carrying the vowel. The sukoon is whichever script the letter practice is set to.
    private func allMarksShaddahExpandedLine(_ letter: LetterData) -> String {
        ["\u{064E}", "\u{0650}", "\u{064F}"]
            .map { shaddahWrittenOut(letter: letter.letter, vowel: $0) }
            .joined(separator: "\u{2002}")
    }

    private var allMarksSection: some View {
        Section {
            ForEach(letters) { letter in
                allMarksRow(letter)
            }
        } header: {
            Text("EVERY MARK ON EVERY LETTER")
        } footer: {
            Text("Read each row right to left: fatha, kasra, damma, sukoon, then the three tanween, and beneath them the shaddah carrying each vowel. The \"an\" tanween is written with its silent alif, as it appears at the end of words. Tap a row to select it: the selected row offers play, and a chevron that writes the tanween out beneath with the nuun they hide, and the shaddah line as the two letters it stands for. Write Out Tanween and Write Out Shaddah, above, do it for every row.")
        }
    }

    /// The three tanween on a whole word, each beside the noon it hides (Abu, 2026-11-08: "when it says
    /// كتابٌ say this is really pronounced كتابُنْ"). The chevron on a letter's tanween row writes ONE
    /// letter out; this is the same lesson on a word, with the sukoon the practice is set to.
    private var tanweenWordsSection: some View {
        Section {
            ForEach(TanweenWord.all + [.onMaqsurah]) { word in
                TanweenWordRow(word: word, sukoon: LetterPracticeSukoon.mark(quranic: useQuranicSukoon),
                               face: useQuranicFont ? .reader : .plain)
            }
        } header: {
            Text("TANWEEN WRITTEN OUT").id("tashkeelSection_tanweenWords")
        } footer: {
            #if os(iOS)
            VStack(alignment: .leading, spacing: 6) {
                Text("A tanween is a short vowel followed by a noon with sukoon: said, never written. The \"an\" tanween's alif is only a seat for the mark, sounded only when you stop on the word. Before hamzatul waSl that hidden noon is what joins the words: see the Hamzatul WaSl page.")
                Text("The last row ends in alif maqṣūrah (ى), which is no seat: it is the word’s own last letter, so the word is written the same in every case. Reading on it is hudan; at a stop it is hudā.")
            }
            #endif
        }
    }

    /// Default Tashkeel, reached from here since 2026-09-22 (Abu: "merge letters with tashkeel with
    /// default tashkeel"): the same subject from the other side, the marks a reader supplies when a
    /// word is printed with none. One Explore tile opens the pair; the article keeps its own page
    /// because it is prose and this screen is a table.
    private var defaultTashkeelSection: some View {
        Section {
            NavigationLink {
                LazyDestination {
                    DefaultTashkeelView()
                }
            } label: {
                ArabicTopicLinkLabel(
                    specimen: "\u{0628}\u{064A}",
                    title: String(localized: "Default Tashkeel"),
                    caption: String(localized: "The marks you assume when a word is printed with none"),
                    preview: "با \u{2190} بَا    بي \u{2190} بِي    بو \u{2190} بُو",
                    face: .dotted
                )
            }
        } header: {
            Text("WHEN NO MARKS ARE PRINTED")
        }
    }

    #if os(iOS)
    /// Where these marks came from (Abu, 2026-12-06: "add arabic dots and tashkeel origins ... how and when they
    /// were added and what they looked like", then "put part of it in arabic"): the Preservation article's
    /// stages card, and a door to that article for the whole story.
    private var historySection: some View {
        Section {
            // Translated here, unlike in the article (`ScriptStagesCard.translated`).
            ScriptStagesCard(translated: true)
            ArticleDoorRow(door: .article("PreservationScriptView"))
                .id("tashkeelSection_historyEnd")
        } header: {
            Text("WHERE THESE MARKS CAME FROM").id("tashkeelSection_history")
        } footer: {
            Text("None of these marks were in the first copies of the Quran. Scholars added them over the next century and a half to record how it was already recited, and the muSHaf still keeps its letters as Uthman’s scribes wrote them.")
        }
    }
    #endif

    private func allMarksRow(_ letter: LetterData) -> some View {
        let id = "allMarks:\(letter.id)"
        let isSelected = selection.isSelected(id)
        // The switches write every row out, each its own lines. A row's own chevron opens or folds both
        // kinds at once, and its choice only SHOWS on the selected row (the chevron lives on the
        // selection, so a deselected row falls back to the switches and is never stuck open with no
        // control to close it). The choice is remembered, so re-selecting the letter brings it back.
        let ownChoice = isSelected ? allMarksOverrides[letter.id] : nil
        let tanweenOut = ownChoice ?? writeOutTanween
        let shaddahOut = ownChoice ?? writeOutShaddah
        let isExpanded = tanweenOut || shaddahOut

        return HStack(alignment: .center, spacing: 10) {
            // A FIXED leading slot (user rule: selecting must never resize the letters - the controls
            // used to be INSERTED here, and the width they took scaled the whole Arabic line down).
            // Unselected it carries the reading; selected, the chevron and play stack into the same
            // slot - so the Arabic keeps its exact size either way.
            Group {
                if isSelected {
                    VStack(spacing: 5) {
                        ShaddahExpandButton(isExpanded: isExpanded, writes: .both) {
                            allMarksOverrides[letter.id] = !isExpanded
                        }

                        PracticeListenButton(text: allMarksLine(letter))
                    }
                } else if !settings.hideEnglishInArabicLetters {
                    Text(letter.transliteration)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(width: 34)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 0) {
                // The chevron ADDS each written-out spelling beneath the line it explains: the tanween
                // with their nuun under the first line, the doubled letters under the shaddah line.
                // The marks and their written-out forms read together (user rule), instead of the old
                // in-place swap that hid what the expansion was explaining.
                Text(allMarksLine(letter))
                    .opensBelow(tanweenOut, spacing: 0, alignment: .trailing) { Text(allMarksTanweenExpandedLine(letter)) }
                Text(allMarksShaddahLine(letter))
                    .opensBelow(shaddahOut, spacing: 0, alignment: .trailing) { Text(allMarksShaddahExpandedLine(letter)) }
            }
            .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 20, relativeTo: .title3) : .title3)
            .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        // The wash reaches the row's full height and width (user rule): it is the row's own cell.
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -6)
        .onTapGesture {
            settings.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected
            ? String(localized: "\(letter.displayName) with every mark, selected")
            : String(localized: "\(letter.displayName) with every mark"))
    }

    /// Sized to the glyph, not to the Quranic face's (very tall) line box - but it grows with the size slider,
    /// or the letters would be pinned at whatever fits 34pt no matter where the slider sat.
    private var glyphBoxHeight: CGFloat {
        let steps = Settings.arabicLetterSizeSteps
        let index = min(max(settings.arabicLetterSizeIndex, 0), steps)
        return 34 + CGFloat(index) * 7
    }

    /// A tile's glyph written out, with its mark's switch on: a tanween with its nuun, a shaddah as the
    /// letter with sukoon and the letter carrying the vowel. Nil for every other mark, or with the switch off.
    private func writtenOutGlyph(_ letter: LetterData) -> String? {
        guard isShaddah ? writeOutShaddah : writeOutTanween, let mark = selectedMark else { return nil }
        if isShaddah {
            let vowel = shaddahVowelName.flatMap { name in shaddahVowels.first { $0.english == name } }
            return shaddahWrittenOut(letter: letter.letter, vowel: vowel?.tashkeelMark ?? "")
        }
        return tanweenWrittenOut(letter: letter.letter, tanweenName: mark.english)
    }

    private func tileGlyph(_ text: String) -> some View {
        Text(text)
            .font(useQuranicFont ? settings.scalableIslamArabicFont(base: WatchMetric.pick(28, watch: 22), relativeTo: .title) : .title)
            .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(height: WatchMetric.pick(glyphBoxHeight, watch: 30))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func letterTile(_ letter: LetterData) -> some View {
        VStack(spacing: 2) {
            tileGlyph(glyph(letter))

            // Beneath the mark, never in its place (user rule), the same as the tables' chevrons.
            if let written = writtenOutGlyph(letter) {
                tileGlyph(written)
            }

            // The reading is the answer to the marked glyph above it, so it obeys the same Hide English flag
            // the per-letter tables do - this screen used to show it regardless, which made the toggle look
            // broken when you arrived here with it already on.
            if !settings.hideEnglishInArabicLetters {
                Text(reading(letter))
                    .font(WatchMetric.pick(Font.caption2, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .wrapOnPhone(watchScale: 0.6)
            }
        }
        // A row's tiles one height, whichever reading takes two lines.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, WatchMetric.pick(5, watch: 1))
        .contentShape(Rectangle())
        // Only the shaddah tiles are actionable (they open the three readings), so only they are filled.
        .contentSurface(clear: !isShaddah, rectangle: true, inRow: true)
        #if os(iOS)
        .onTapGesture {
            guard isShaddah else { return }
            settings.hapticFeedback()
            detailLetter = letter
        }
        #endif
    }

    #if os(iOS)
    /// The three readings a shaddah actually takes, for one letter.
    private func shaddahDetail(for letter: LetterData) -> some View {
        let sound = baseSound(letter)

        return List {
            Group {
                Section {
                    ForEach(shaddahVowels, id: \.english) { vowel in
                        let isExpanded = detailVowelOverrides[vowel.english] ?? writeOutShaddah

                        HStack {
                            // The same chevron the hamza practice table carries: it writes the doubling
                            // out instead of only describing it in the footer.
                            ShaddahExpandButton(isExpanded: isExpanded) {
                                detailVowelOverrides[vowel.english] = !isExpanded
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Shaddah + \(vowel.english.localizedDisplay)")
                                    .font(.subheadline.weight(.semibold))

                                // The mark's NAME stays (it's what the row is about); only the reading -
                                // the answer - follows Hide English, as in `TashkeelDetailSheet`.
                                if !settings.hideEnglishInArabicLetters {
                                    Text(isExpanded
                                         ? sound + "-" + sound + vowel.transliteration
                                         : sound + sound + vowel.transliteration)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }

                            Spacer()

                            // The chevron ADDS the written-out spelling beneath the shaddah form - both
                            // read together (user rule), never an in-place swap.
                            Text(letter.letter + Self.shaddahMark + vowel.tashkeelMark)
                            .opensBelow(isExpanded, spacing: 0, alignment: .trailing) {
                                Text(shaddahWrittenOut(letter: letter.letter, vowel: vowel.tashkeelMark))
                            }
                            .font(useQuranicFont ? settings.scalableIslamArabicFont(base: 30, relativeTo: .title) : .title)
                            .arabicFontDesign(custom: useQuranicFont && settings.islamUsesCustomArabicFace)
                            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("\(letter.displayName.localizedUppercase) WITH ShAddAh")
                } footer: {
                    Text("A shaddah doubles the letter: the first is silent (sukoon) and the second carries the vowel. It never appears at the start of a word. Press the chevron to see the doubling written out beneath: the letter with sukoon, then the letter with its vowel.")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(AppLanguage.isArabicScript ? letter.name : letter.transliteration)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    settings.hapticFeedback()
                    detailLetter = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                }
                .tint(settings.accentColor.color)
            }
        }
    }
    #endif
}

/// The parts a letter's page is in.
enum LetterPart {
    case writing, words, marks, sound

    var title: String {
        switch self {
        case .writing: return String(localized: "How It Is Written")
        case .words: return String(localized: "In Words")
        case .marks: return String(localized: "With Every Mark")
        case .sound: return String(localized: "How It Sounds")
        }
    }
}

/// A section's header on the letter page, under its part's name where the section opens one. The wrist
/// keeps the plain header: its page is the same parts in the same order, with no room for a second line.
struct LetterPartHeader: View {
    let part: LetterPart?
    let title: String

    var body: some View {
        #if os(iOS)
        if let part {
            VStack(alignment: .leading, spacing: 10) {
                Text(part.title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(.primary)
                    .textCase(nil)
                    .accessibilityAddTraits(.isHeader)

                Text(title)
            }
            .padding(.top, 14)
        } else {
            Text(title)
        }
        #else
        Text(title)
        #endif
    }
}

struct LetterSectionHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let letterData: LetterData

    /// The watch's letter card has no line to spare for the letter's place, so its header says it.
    private var title: String {
        #if os(watchOS)
        if let position = ArabicLetterPage.position(of: letterData) { return position }
        #endif
        return String(localized: "LETTER")
    }

    var body: some View {
        SectionHeaderLine(title) {
            Image(systemName: settings.isLetterFavorite(letterData: letterData) ? "star.fill" : "star")
                .foregroundColor(settings.accentColor.color)
                .confirmPulse(.letter(letterData.letter), isOn: settings.isLetterFavorite(letterData: letterData), color: settings.accentColor.color)
                .onTapGesture {
                    settings.hapticFeedback()
                    settings.toggleLetterFavoriteOrConfirm(letterData: letterData)
                }
                .accessibilityLabel(settings.isLetterFavorite(letterData: letterData) ? String(localized: "Unfavorite Letter") : String(localized: "Favorite Letter"))
                .accessibilityRemoveTraits(.isImage)
                .accessibilityAddTraits(.isButton)
        }
    }
}

/// A letter's page. The letter it shows is STATE, so the bottom bar's previous and next buttons step
/// through the alphabet in place (Abu, 2026-09-20): pushing a new page per letter would stack up to
/// twenty-eight screens behind the back button.
struct ArabicLetterView: View {
    @State private var current: LetterData

    init(letterData: LetterData) {
        _current = State(initialValue: letterData)
    }

    /// The run of letters this one is stepped through: the 28, the special letters, or the non-Arabic
    /// ones. Stepping never crosses from one run into the next.
    private var run: [LetterData] {
        [standardArabicLetters, otherArabicLetters, nonArabicArabicScriptLetters]
            .first { $0.contains { $0.id == current.id } } ?? []
    }

    private func neighbour(_ offset: Int) -> LetterData? {
        guard let index = run.firstIndex(where: { $0.id == current.id }),
              run.indices.contains(index + offset) else { return nil }
        return run[index + offset]
    }

    var body: some View {
        ArabicLetterPage(
            letterData: current,
            previous: neighbour(-1),
            next: neighbour(1),
            open: { letter in
                ArabicSpeech.shared.stop()
                RecitedWord.stop()
                ArabicPracticeSelection.shared.clear()
                withAnimation(.easeInOut(duration: 0.2)) { current = letter }
            }
        )
        // A new identity per letter: the list starts back at the top and no row keeps the last
        // letter's expanded or selected state.
        .id(current.id)
        .transition(.opacity)
        // A letter links to its families and each family links to its letters. The id is what keeps
        // that from becoming a corridor: the tile for a letter already open above is greyed.
        .openScreen(.arabicLetter, id: current.letter)
    }
}

struct ArabicLetterPage: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The letter whose Share Letter sheet is up, from the bar's share button.
    @State private var sharingLetter: LetterData?
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let letterData: LetterData
    /// The letters either side of this one in its run, and how the bottom bar steps to them.
    var previous: LetterData? = nil
    var next: LetterData? = nil
    var open: (LetterData) -> Void = { _ in }

    /// Each table's own switch (`ArabicWriteOut`): every tanween of the harakaat table, and every
    /// shaddah of the hamza table, written out beneath itself, not one row at a time.
    @AppStorage(ArabicWriteOut.tanweenKey) private var tanweenStored = ArabicWriteOut.oldChoice
    @AppStorage(ArabicWriteOut.shaddahKey) private var shaddahStored = ArabicWriteOut.oldChoice
    private var writeOutTanween: Bool { tanweenStored || ArabicWriteOut.forcedOn }
    private var writeOutShaddah: Bool { shaddahStored || ArabicWriteOut.forcedOn }

    private var useQuranicFontForLetter: Bool {
        settings.useFontArabic && !letterData.isNonArabicScriptLetter
    }

    /// One of the five bounce letters (قطب جد) - the letter page names the rule right where a learner
    /// meets the letter (user rule).
    private var isQalqalahLetter: Bool {
        letterData.letter.count == 1 && TajweedRules.qalqalahLetters.contains(letterData.letter.first!)
    }

    /// Whether this page shows any English readings the eye toggle can hide - the harakaat/hamza practice
    /// tables, the non-Arabic vowel row, or the taa marbuuTah worked examples. Letters without them (the
    /// hamza forms) have nothing for the toggle to do, so it isn't offered and the name label ignores the flag.
    private var hasHideableEnglish: Bool {
        letterData.showTashkeel || letterData.isNonArabicScriptLetter || isTaaMarbuta || isAlifMaqsurah
    }

    private var isTaaMarbuta: Bool {
        letterData.letter == "ة"
    }

    private var isAlifMaqsurah: Bool {
        letterData.letter == "ى"
    }

    /// The WITH ALIF, YAA AND WAAW section, top to bottom.
    private var vowelLetterRows: [VowelCombinationRow.Partner] { [.alif, .yaa, .waaw, .unmarked] }

    /// `forms` is ordered [final, medial, initial]; these name them in that order.
    private static let formNames = [String(localized: "End"), String(localized: "Middle"), String(localized: "Start")]

    /// The same three positions as VoiceOver says them, whole phrases in the same order.
    private static let formAccessibilityNames = [
        String(localized: "End of a word"), String(localized: "Middle of a word"), String(localized: "Start of a word"),
    ]

    /// The six letters that never join the letter after them.
    private static let nonConnectors: Set<String> = ["ا", "د", "ذ", "ر", "ز", "و"]

    /// The special letters that never join forward either: a hamza on an alif or a waaw seat, the
    /// alif madd, the waaw madd, and the raa-shaped zhe.
    private static let nonConnectingSpecials: Set<String> = ["أ", "إ", "ؤ", "آ", "وٓ", "ژ"]

    /// What the three tiles cannot say on their own: which letters never join forward, which only
    /// ever begin or end a word, and the one that joins nothing at all. Nil for a letter that joins
    /// on both sides, where the tiles say it all.
    private var formsFooter: String? {
        let name = letterData.transliteration
        switch letterData.letter {
        case "\u{0621}":
            return String(localized: "Hamza on its own sits on the line and joins nothing: neither the letter before it nor the one after. On a seat (\u{0623} \u{0625} \u{0626} \u{0624}) it joins the way that seat does.")
        case "\u{0629}":
            return String(localized: "Taa marbuuTah only ever ends a word: joined to the letter before it (\u{0640}\u{0629}), or standing alone after a letter that does not join (\u{0629}). It never joins a letter after it.")
        case "\u{0649}":
            return String(localized: "Alif maqSoorah only ever ends a word: joined to the letter before it (\u{0640}\u{0649}), or standing alone after a letter that does not join (\u{0649}). It never joins a letter after it.")
        case "\u{0671}":
            return String(localized: "Hamzatul waSl only ever begins a word, and like every alif it never joins the letter after it.")
        case "\u{0644} \u{0627} - \u{0644}\u{0627}":
            return String(localized: "The laam joins from before and the alif closes the shape, so nothing joins after a laam alif.")
        default:
            if Self.nonConnectors.contains(letterData.letter) || Self.nonConnectingSpecials.contains(letterData.letter) {
                return String(localized: "\(name) never joins the letter after it, so the letter that follows always starts fresh.")
            }
            return nil
        }
    }

    /// Whether the English that ANSWERS the glyph (its name, its sound) is showing. It goes with the
    /// rest of the English when the reader is practising from the Arabic alone, on the pages that have
    /// readings to hide at all.
    private var showsReadings: Bool {
        !settings.hideEnglishInArabicLetters || !hasHideableEnglish
    }

    /// The letter the tajweed tables are read by, nil for a letter with no profile of its own.
    private var profileLetter: String? { LetterTraits.profileLetter(for: letterData) }

    /// The letter at a glance, as chips under the hero: its weight, where it is made, and whatever
    /// sets it apart. The TAJWEED PROFILE further down says each of these in full.
    private var quickFacts: [(text: String, systemImage: String, tint: Color?)] {
        Self.quickFacts(for: letterData)
    }

    /// The same chips for any letter: the Share Letter card says them too (`LetterShareSheet`).
    static func quickFacts(for letterData: LetterData) -> [(text: String, systemImage: String, tint: Color?)] {
        guard let letter = LetterTraits.profileLetter(for: letterData) else { return [] }
        var facts: [(text: String, systemImage: String, tint: Color?)] = []
        if let weight = LetterTraits.family(of: letter, on: .weight) {
            facts.append((weight.displayMeaning, weight.systemImage, weight.legendColor))
        }
        if let zone = LetterTraits.makharij(of: letter).last.flatMap({ LetterTraits.family(id: $0.zoneID) }) {
            facts.append((zone.displayMeaning, "mouth", nil))
        }
        // Named in Arabic as well as English: "Ease" alone says nothing, "Leen (Ease)" is the term
        // the reader will meet again further down the page and in every tajweed book.
        for family in LetterTraits.families(of: .special) where family.contains(letter) {
            facts.append((family.title, family.systemImage, family.legendColor))
        }
        if let lam = LetterTraits.family(of: letter, on: .lamOfAl) {
            // The family is named for its letters ("Sun Letters"); the chip names this one.
            let single = lam == LetterTraits.sunLetters ? String(localized: "Sun Letter") : String(localized: "Moon Letter")
            facts.append((single, lam.systemImage, nil))
        }
        if LetterTraits.maddLetters.contains(letter) {
            facts.append((String(localized: "Long Vowel"), LetterTraits.maddLetters.systemImage, nil))
        }
        if LetterTraits.family(of: letter, on: .openers) != nil {
            facts.append((String(localized: "Opening Letter"), "book", nil))
        }
        return facts
    }

    #if !os(watchOS)
    /// One end of the bottom bar: steps to the letter before or after this one, in place. It keeps
    /// its slot when there is no such letter, so the slider between the two never changes width.
    private func stepButton(to letter: LetterData?, systemImage: String, label: String) -> some View {
        PageStepButton(step: .init(label: letter.map { "\(label), \($0.transliteration)" } ?? label,
                                   go: letter.map { letter in { open(letter) } }),
                       systemImage: systemImage, side: ArabicSizeSlider.height)
    }
    #endif

    /// "LETTER 10 OF 28" for one of the 28, nil for the rest.
    private var letterPosition: String? { Self.position(of: letterData) }

    static func position(of letterData: LetterData) -> String? {
        guard let index = standardArabicLetters.firstIndex(where: { $0.id == letterData.id }) else { return nil }
        let place = "\(index + 1)".localizedDigits
        let total = "\(standardArabicLetters.count)".localizedDigits
        return String(localized: "LETTER \(place) OF \(total)")
    }

    #if os(watchOS)
    /// The phone's card at the wrist's width: the letter in its tile, its two names and its sound beside
    /// it, and the button that says it. Every line may shrink, never wrap letter by letter.
    private var letterHero: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(letterData.letter)
                .font(useQuranicFontForLetter
                      ? settings.scalableIslamArabicFont(base: 34, relativeTo: .largeTitle)
                      : .title)
                .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .padding(.horizontal, 4)
                .frame(width: WatchScreen.isNarrow ? 48 : 58, height: WatchScreen.isNarrow ? 52 : 62)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(settings.accentColor.color.opacity(0.16))
                )

            VStack(alignment: .leading, spacing: 0) {
                if showsReadings {
                    Text(letterData.transliteration)
                        .font(letterData.transliteration.contains(" ") ? .footnote.weight(.bold) : .caption.weight(.bold))
                        .lineLimit(letterData.transliteration.contains(" ") ? 2 : 1)
                        .minimumScaleFactor(0.7)
                }

                Text(letterData.name)
                    .font(useQuranicFontForLetter
                          ? settings.scalableIslamArabicFont(base: 16, relativeTo: .caption)
                          : .caption)
                    .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                if showsReadings, !letterData.sound.isEmpty {
                    Text("Sound: \u{201C}\(letterData.sound)\u{201D}")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Says the letter's NAME: a bare consonant is not something a voice can say on its own.
            PracticeListenButton(text: letterData.name, foreign: nonArabicLetterSounds[letterData.letter]?.name)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    /// The phone's bottom bar steps through the alphabet; here its two buttons close the page, each
    /// naming the letter it opens.
    @ViewBuilder
    private var stepSection: some View {
        if previous != nil || next != nil {
            Section {
                SummaryTileGrid(columns: 2) {
                    stepTile(to: previous, title: String(localized: "Previous"), label: String(localized: "Previous letter"))
                    stepTile(to: next, title: String(localized: "Next"), label: String(localized: "Next letter"))
                }
                .watchBareRow()
            }
        }
    }

    private func stepTile(to letter: LetterData?, title: String, label: String) -> some View {
        Button {
            guard let letter else { return }
            settings.hapticFeedback()
            open(letter)
        } label: {
            WatchTile(title: title, detail: letter?.transliteration ?? "\u{2013}", tint: settings.accentColor.color,
                      trailing: letter?.letter)
        }
        .buttonStyle(.plain)
        .opacity(letter == nil ? 0.4 : 1)
        .disabled(letter == nil)
        .accessibilityLabel(letter.map { "\(label), \($0.transliteration)" } ?? label)
    }
    #else
    /// The top of the page: the letter large in a tinted tile, its name in both scripts beside it, and
    /// a button that says the name. The Tashkeel table's specimen card, for a letter.
    private var letterHero: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(letterData.letter)
                .font(
                    useQuranicFontForLetter
                        ? settings.scalableIslamArabicFont(base: 46, relativeTo: .largeTitle)
                        : .largeTitle
                )
                .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .frame(minWidth: 80, minHeight: 80)
                .padding(.vertical, useQuranicFontForLetter ? 0 : 8)
                .padding(.horizontal, 6)
                // A wash that deepens toward the corner and a hairline edge: the letter's tile, not a
                // flat swatch.
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(LinearGradient(
                            colors: [settings.accentColor.color.opacity(0.20), settings.accentColor.color.opacity(0.06)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(settings.accentColor.color.opacity(0.25), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 3) {
                // Where it falls in the alphabet ("LETTER 10 OF 28"); the special and non-Arabic
                // letters are not counted in that run, so they show none.
                if let position = letterPosition {
                    Text(position)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                }

                // The transliteration is the ANSWER to the glyph beside it, so it goes with the rest of
                // the English when the reader is practising from the Arabic alone.
                if showsReadings {
                    Text(letterData.transliteration)
                        .font(.title3.weight(.bold))
                }

                Text(letterData.name)
                    .font(
                        useQuranicFontForLetter
                            ? settings.scalableIslamArabicFont(base: 22, relativeTo: .title3)
                            : .title3
                    )
                    .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                if showsReadings, !letterData.sound.isEmpty {
                    Text("Sound: \u{201C}\(letterData.sound)\u{201D}")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // How often it is written (Abu, 2026-12-29: "Lowkey mention how many times each letter is
                // mentioned in general"). Letters in the Quran has the whole table.
                if showsReadings, let quranCount {
                    Text(quranCount)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if QuranLetterCounts.table.contains(where: { $0.letter == letterData.letter }) {
                        LetterCountStrip(letter: letterData.letter)
                    }
                }
            }

            Spacer(minLength: 4)

            // Says the letter's NAME: a bare consonant is not something a voice can say on its own.
            PracticeListenButton(text: letterData.name, foreign: nonArabicLetterSounds[letterData.letter]?.name)
        }
        .padding(.vertical, 4)
        .rowSeparatorFromLeadingEdge()
        .accessibilityElement(children: .contain)
    }
    #endif

    #if os(iOS)
    /// How many times the Hafs text writes the letter, with the shapes counted in it. Nil for a letter the Quran
    /// has none of (the non-Arabic ones, and \u{0622}, which it writes as two).
    private var quranCount: String? {
        if letterData.letter == "\u{0621}" {
            return String(localized: "\(HamzaCount.alone) times in the Quran by itself, \(HamzaCount.total) in all its shapes")
        }
        if let count = QuranLetterCounts.special[letterData.letter] {
            return String(localized: "\(count) times in the Quran")
        }
        guard let count = QuranLetterCounts.table.first(where: { $0.letter == letterData.letter })?.count else { return nil }
        // Isolated from the sentence, so the shapes keep their order in either direction.
        let folded = QuranLetterCounts.foldedShapes[letterData.letter].map { "\u{2068}\($0)\u{2069}" }
        return folded.map { String(localized: "\(count) times in the Quran, with \($0)") }
            ?? String(localized: "\(count) times in the Quran")
    }
    #endif

    /// The "it is always this" sentence for a letter whose weight never changes, phrased exactly like the one
    /// waaw and yaa already carry. `nil` for `.conditional` / `.followsPrevious`, which are never "always"
    /// anything and always supply their own rule.
    private static func alwaysWeightRule(for weight: LetterWeight, letterData: LetterData) -> String? {
        let name = letterData.transliteration
        switch weight {
        case .light:
            return String(localized: "\(name) is always pronounced as a light letter, in every position.")
        case .heavy:
            let always = String(localized: "\(name) is always pronounced as a heavy letter, in every position. It is one of the letters of isti'la (elevation).")
            return heavyUnderKasra[letterData.letter].map { "\(always) \($0)" } ?? always
        case .conditional, .followsPrevious:
            return nil
        }
    }

    /// How each heavy letter fares under a kasra (Abu, 2026-11-29: "some letters are lighter when there is
    /// a kasra"): every one is at its lightest there, the three that only raise the tongue lightest of all.
    private static let heavyUnderKasra: [String: String] = [
        "ق": String(localized: "Under a kasra (قِيلَ) it is at its lightest, and with غ and خ the lightest heavy sound there is: lighter, never light."),
        "غ": String(localized: "Under a kasra (غِيضَ) it is at its lightest, and with ق and خ the lightest heavy sound there is: lighter, never light."),
        "خ": String(localized: "Under a kasra (خِيفَةٗ) it is at its lightest, and with ق and غ the lightest heavy sound there is: lighter, never light."),
        "ص": String(localized: "It clamps the tongue too, so it stays clearly heavy even under a kasra (صِرَٰطَ)."),
        "ض": String(localized: "It clamps the tongue too, so it stays clearly heavy even under a kasra (ضِيزَىٰٓ)."),
        "ط": String(localized: "It clamps the tongue too, the heaviest letter of all, so it stays clearly heavy even under a kasra (طِبۡتُمۡ)."),
        "ظ": String(localized: "It clamps the tongue too, so it stays clearly heavy even under a kasra (ظِلّٗا)."),
    ]

    /// The letter's family on the Heavy or Light axis ("Depends on Context", "Heaviest", ...): the same
    /// family the alphabet groups it under and the chip at the top names.
    private var weightFamily: LetterFamily? {
        profileLetter.flatMap { LetterTraits.family(of: $0, on: .weight) }
    }

    /// The chips' tint, so the card and the chip above it read as one.
    private var weightTint: Color {
        weightFamily?.legendColor ?? settings.accentColor.color
    }

    /// The card that opens LIGHT / HEAVY PRONUNCIATION: the family's icon and Arabic name beside what
    /// the letter is, where it sits between light and heaviest, then the rule in a sentence.
    private func weightSummary(_ weight: LetterWeight) -> some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(12, watch: 4)) {
            HStack(alignment: .center, spacing: WatchMetric.pick(12, watch: 7)) {
                Image(systemName: weightFamily?.systemImage ?? "scalemass")
                    .font(WatchMetric.pick(Font.title3.weight(.semibold), watch: Font.footnote.weight(.semibold)))
                    .foregroundColor(weightTint)
                    .frame(width: WatchMetric.pick(44, watch: 26), height: WatchMetric.pick(44, watch: 26))
                    .background(
                        RoundedRectangle(cornerRadius: WatchMetric.pick(12, watch: 7), style: .continuous)
                            .fill(weightTint.opacity(0.14))
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    // The letter itself is described, so the masculine adjective (mufakhkham /
                    // muraqqaq) is what applies - not the feminine noun for the act (tafkhim's
                    // "mufakhkhamah").
                    Text(weight == .heavy ? String(localized: "Heavy letter (Mufakhkham)")
                        : weight == .light ? String(localized: "Light letter (Muraqqaq)")
                        : weight == .conditional ? String(localized: "Conditional letter")
                        : String(localized: "Follows previous letter"))
                        .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.semibold)))

                    if let family = weightFamily {
                        Text(family.arabic)
                            .islamArabicFace(base: 15, relativeTo: .subheadline)
                            .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote))
                            .foregroundColor(weightTint)
                    }
                }
            }

            #if os(iOS)
            LetterWeightScale(lit: weightScaleSteps(weight), caption: weightFamily?.displayMeaning ?? "")

            weightDiagram(weight)
            #endif

            // A plain light/heavy letter carries no rule of its own, and used to show nothing
            // here at all - which made the two letters that DO spell it out (waaw and yaa:
            // "pronounced as a light letter in all positions") look special. They aren't; they
            // were simply the only ones that said so. Every unconditional letter now says it, in
            // the same words.
            // `weightRule` is English data (the search and its semantic corpus read it).
            if !weightRuleIsDrawn,
               let rule = letterData.weightRule?.localizedDisplay ?? Self.alwaysWeightRule(for: weight, letterData: letterData) {
                // Laam's rule names Allah ("Heavy only in the Name of Allah...").
                Text.islamText(rule, highlightAllah: settings.highlightAllahNamesIslam)
                    .font(.prose)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, WatchMetric.pick(6, watch: 2))
    }

    /// The three letters whose weight is a decision (raa, laam, alif) draw it as a tree on the phone
    /// (`WeightRuleTree`, Abu, 2026-12-06: "i love those diagrams ... add more and more in arabic"), and
    /// the tree says everything the rule's paragraph did, so the paragraph steps aside there.
    private var weightRuleIsDrawn: Bool {
        #if os(iOS)
        return ["ر", "ل", "ا"].contains(profileLetter ?? "")
        #else
        return false
        #endif
    }

    #if os(iOS)
    /// The letter's weight drawn: the decision for raa, laam and alif, how heavy a heavy letter sounds
    /// under each mark, and for a light letter where it stands in the alphabet.
    @ViewBuilder
    private func weightDiagram(_ weight: LetterWeight) -> some View {
        switch profileLetter {
        case "ر", "ل", "ا": WeightRuleTree(letter: profileLetter ?? "")
        default:
            if weight == .heavy, let letter = profileLetter {
                TafkheemRanksDiagram(letter: letter)
            } else if weight == .light {
                LetterMapDiagram(.weights, current: letterData.letter)
            }
        }
    }

    /// The steps of Light, Heavy, Heaviest this letter can take: raa and laam either of the first two,
    /// alif any (it copies the letter before), ق غ خ heavy, the four that clamp heaviest.
    private func weightScaleSteps(_ weight: LetterWeight) -> Set<Int> {
        switch weight {
        case .light: return [0]
        case .conditional: return [0, 1]
        case .followsPrevious: return [0, 1, 2]
        case .heavy:
            return profileLetter.map { LetterWeightExamples.clampedLetters.contains($0) } == true ? [2] : [1]
        }
    }
    #endif

    /// The course lesson for this letter's weight: the raa's and the Name's have their own.
    private var weightLesson: (id: String, title: String) {
        switch profileLetter {
        case "ر": return ("ra-tafkheem-tarqeeq", String(localized: "The Raa, Case by Case"))
        case "ل": return ("lafz-al-jalalah", String(localized: "The Lam of the Name of Allah"))
        default: return ("heavy-light-letters", String(localized: "Heavy and Light"))
        }
    }

    #if os(iOS)
    /// The Quran words that show the letter's weight, a section per case (`LetterWeightExamples`).
    @ViewBuilder
    private var weightExampleSections: some View {
        if let profileLetter {
            ForEach(LetterWeightExamples.groups(for: profileLetter), id: \.group) { entry in
                Section {
                    ForEach(entry.examples, id: \.self) { example in
                        LetterWeightExampleRow(example: example)
                    }
                } header: {
                    Text(entry.group.title)
                } footer: {
                    Text(entry.group.footer(for: profileLetter))
                }
                #if DEBUG
                // "-scrollToWeightGroup <Group rawValue>" brings one case to the top, e.g. raaHeavyAfterKasrah.
                .id("weightGroup_" + entry.group.rawValue)
                #endif
            }
        }
    }
    #endif

    private var nonArabicBaseSound: String {
        switch letterData.letter {
        case "پ": return "p"
        case "چ": return "ch"
        case "ڤ": return "v"
        case "گ": return "g"
        case "ڭ": return "ng"
        case "ژ": return "zh"
        case "ٹ": return "ṭ"
        case "ڈ": return "ḍ"
        case "ڑ": return "ṛ"
        default: return letterData.sound
        }
    }

    /// Whether a non-Arabic letter carries a short vowel of its own. Three of Urdu's do not: ں only makes the
    /// vowel before it nasal, ھ only adds breath to the letter before it, and ے is itself a vowel.
    private var nonArabicLetterTakesVowels: Bool {
        !["ں", "ھ", "ے"].contains(letterData.letter)
    }

    var body: some View {
        #if DEBUG && os(iOS)
        ScrollViewReader { proxy in
            letterList
                // "-scrollToVowelPairs": the WITH YAA AND WAAW section sits well below the fold and a
                // simulator screenshot cannot scroll, so this is how it gets verified headlessly.
                // "-scrollToHarakaat" and "-scrollToHamza" bring up the two tables and their write-out switches.
                // "-scrollToMakhraj" does the same for the makhraj pictures in the tajweed profile, and
                // "-scrollToMakhrajCharts" for the Makhaarij page's pictures under them.
                .onAppear {
                    let arguments = ProcessInfo.processInfo.arguments
                    let target = arguments.contains("-scrollToVowelPairs") ? "vowelPairs"
                        : arguments.contains("-scrollToHarakaat") ? "harakaatSection"
                        : arguments.contains("-scrollToHamza") ? "withHamzaSection"
                        : arguments.contains("-scrollToWeight") ? "weightSection"
                        : arguments.contains("-scrollToRules") ? "rulesSection"
                        : arguments.contains("-scrollToSpellings") ? "spellingsSection"
                        : arguments.contains("-scrollToMakhrajCharts") ? "makhrajCharts"
                        : arguments.contains("-scrollToMakhraj") ? "makhrajPictures" : nil
                    let groupTarget = arguments.firstIndex(of: "-scrollToWeightGroup")
                        .flatMap { arguments.indices.contains($0 + 1) ? "weightGroup_" + arguments[$0 + 1] : nil }
                    guard let target = groupTarget ?? target else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        withAnimation { proxy.scrollTo(target, anchor: .top) }
                    }
                }
        }
        #else
        letterList
        #endif
    }

    /// The letter, its name and its sound, said by a reciter; and for a letter outside the twenty-eight, what it is.
    @ViewBuilder
    private var letterSections: some View {
        Section(header: LetterSectionHeader(letterData: letterData)) {
            letterHero

            // What it sounds like in English, right under the letter and beside its weight (Abu,
            // 2026-09-20: it sat at the bottom of the page, under the vowel-letter table, where
            // nobody meeting the letter for the first time would look). It answers the glyph above
            // it just as the transliteration does, so it goes with the rest of the English.
            if let englishSound = letterData.englishSound, showsReadings {
                Label {
                    Text(englishSound.localizedDisplay)
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "ear")
                        .foregroundColor(settings.accentColor.color)
                }
                .padding(.vertical, 2)
            }

            // What it is not, where its spelling says otherwise (ẓ is no z).
            if let caution = LetterCaution.of(letterData.letter), showsReadings {
                LetterCautionRow(caution: caution)
            }

            #if os(iOS)
            if !quickFacts.isEmpty {
                FlowLayoutView(spacing: 6) {
                    ForEach(quickFacts, id: \.text) { fact in
                        // An HStack, not a Label: inside the flow layout a Label drew its icon
                        // and dropped its title.
                        HStack(spacing: 4) {
                            Image(systemName: fact.systemImage)
                                .font(.caption2.weight(.semibold))

                            Text(fact.text)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                        }
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .foregroundColor(fact.tint ?? settings.accentColor.color)
                        .background(Capsule().fill((fact.tint ?? settings.accentColor.color).opacity(0.12)))
                    }
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
            #endif
        }

        // The letter from a reciter, with each mark, before anything is said about it.
        #if os(iOS) && HAS_QURAN
        let recitedWords = LetterRecitedWord.words(for: letterData.letter)
        if !recitedWords.isEmpty {
            LetterRecitedSection(letter: letterData.letter, name: letterData.transliteration, words: recitedWords,
                                 hideEnglish: settings.hideEnglishInArabicLetters)
        }
        #endif

        if letterData.letter != "ي" { purposeSections }
        foreignWordSection

        if letterData.letter == "آ" {
            // A note beside the Quran's rule, so a callout card titled with the old header's words
            // (2026-10-03).
            Section {
                ArticleCallout(paragraphs: [
                    String(localized: "In modern Arabic outside of the Quran, Alif Madd usually does not mean a 4, 5, or 6 count Tajweed elongation by itself. It normally represents ءا, so آ is a shortened spelling of ءا."),
                    String(localized: "For example, قُرۡءَان is how it is spelled in the Quran, while outside the Quran it is commonly shortened to قُرآن. Likewise, ءَامِين is commonly written آمِين."),
                ], title: String(localized: "Outside of the Quran"), systemImage: "info.circle.fill")
                .articleCardRow()
            }
        }
    }

    /// Its shape at the start, in the middle and at the end of a word.
    @ViewBuilder
    private var formsSection: some View {
        Section {
            // `forms` is ordered [final, medial, initial], so laid out left-to-right the initial form
            // lands on the right - the correct right-to-left reading order for Arabic. Each is named,
            // because three unlabelled shapes left a beginner guessing which was which. Pinned left to
            // right, so a right-to-left interface does not mirror the order back to start-on-the-left.
            HStack(alignment: .top, spacing: WatchMetric.pick(8, watch: 4)) {
                ForEach(letterData.writtenFormIndices, id: \.self) { index in
                    VStack(spacing: WatchMetric.pick(4, watch: 0)) {
                        Text(letterData.forms[index])
                            .font(
                                useQuranicFontForLetter
                                    ? settings.scalableIslamArabicFont(base: WatchMetric.pick(28, watch: 22), relativeTo: .title)
                                    : .title2
                            )
                            .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)

                        Text(Self.formNames[index])
                            .font(WatchMetric.pick(Font.caption2.weight(.semibold), watch: Font.footnote))
                            .foregroundColor(.secondary)
                    }
                    // One height for the three, though a wide form shrinks to fit at the large sizes.
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, useQuranicFontForLetter ? 2 : 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(settings.accentColor.color.opacity(0.08))
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.formAccessibilityNames[index])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .leftToRight)
            .padding(.vertical, WatchMetric.pick(4, watch: 0))
            .watchBareRow()

            #if os(iOS)
            // Each of those shapes, written with a finger. Its own List row (one link per row).
            if LetterStrokes.letters.contains(letterData.letter) {
                NavigationLink(destination: LazyDestination { LetterTracingView(letter: letterData.letter) }) {
                    Label("Trace This Letter", systemImage: "hand.draw")
                        .font(.prose)
                        .foregroundColor(settings.accentColor.color)
                }
            }
            #endif
        } header: {
            LetterPartHeader(part: .writing, title: String(localized: "DIFFERENT FORMS"))
        } footer: {
            if let formsFooter {
                Text(formsFooter)
            }
        }
    }

    /// How it is spelled in English letters.
    @ViewBuilder
    private var spellingsSections: some View {
        // The letter's Latin spellings, with the rest of the English that answers the glyph.
        if showsReadings, let spellings = LetterSpellings.of(letterData.letter) {
            LetterSpellingsSection(spellings: spellings)
                .id("spellingsSection")
        }
    }

    /// The laam alif with a hamza on or under it.
    @ViewBuilder
    private var laamAlifSections: some View {
        if letterData.letter == "ل ا - لا" {
            // Shared with `LaamAlifShapesView`, the ligature's own topic page (2026-09-22).
            LaamAlifHamzaSections()
        }
    }

    /// What a special or a non-Arabic letter is for, and yaa's one line, which is about how its end is written.
    @ViewBuilder
    private var purposeSections: some View {
        if (!letterData.showTashkeel && letterData.letter != "ا")
            || letterData.letter == "ي" {
            Section(header: Text(letterData.isNonArabicScriptLetter ? String(localized: "WHERE IT IS USED") : String(localized: "PURPOSE"))) {
                purposeSection(for: letterData)

                // Yaa's purpose line is the dotless final yaa, which is exactly where it is
                // mistaken for alif maqSoorah. Its own List row (one link per row).
                if letterData.letter == "ي" {
                    MaqsurahOrYaaLink()
                }
            }
        }
    }

    /// A word that has the letter, in a language that writes it, said aloud.
    @ViewBuilder
    private var foreignWordSection: some View {
        if let word = nonArabicLetterSounds[letterData.letter]?.word {
            Section {
                ArabicExampleRow(arabic: word.sound.shown, transliteration: word.transliteration,
                                 note: String(localized: "\(word.meaning), in \(word.language)"), foreign: word.sound)
            } header: {
                Text("IN A WORD")
            } footer: {
                Text("Tap it, then press play. The device\u{2019}s Arabic voice has no such sound, so the voice of a language that has it says this letter.")
            }
        }
    }

    /// Alif, waaw and yaa as vowels.
    @ViewBuilder
    private var vowelRoleSections: some View {
        if ["ا", "و", "ي"].contains(letterData.letter) {
            // Alif is NOT one of the letters with two roles. Waaw and yaa really do switch between vowel and
            // consonant; alif is a vowel every single time it appears. The consonant people mistake it for is
            // the hamzah that sits on it.
            let isAlif = letterData.letter == "ا"

            // The opening line is the section's article lead and the "- **Waw**" lines are article
            // bullets (2026-10-03); the madd paragraphs stay prose.
            Section(header: LetterPartHeader(part: .words, title: isAlif ? String(localized: "ALIF IS ALWAYS A VOWEL") : String(localized: "SPECIAL ROLE OF VOWEL LETTERS"))) {
                if isAlif {
                    ArticleLead(String(localized: "Alif is always a vowel letter. Unlike Waw and Yaa, it never acts as a consonant."), eyebrow: String(localized: "IN SHORT"))

                    ArticleBullet(String(localized: "- **Alif (ا)**: The long vowel \"aa\", used after a letter with a fatha. For example, كِتَاب (kitaab, book)."))

                    Text("Do not confuse Alif with Hamza on Alif (أ or إ). The hamzah is the consonant there; the alif is only its seat.")
                        .font(.prose)
                } else {
                    ArticleLead(String(localized: "Two letters (Waw and Yaa) have a dual role, acting as a vowel in some words and a consonant in others:"), eyebrow: String(localized: "IN SHORT"))
                }

                if letterData.letter == "و" {
                    ArticleBullet(String(localized: "- **Waw (و)**: As a **vowel** it is the long \"uu\" (also written \"oo\", and shortened to \"u\"), used after a letter with a damma, like in رَسُول (rasool, messenger). As a **consonant** it makes the \"w\" sound, like in وَقَفَ (waqafa, stood)."))
                }

                if letterData.letter == "ي" {
                    ArticleBullet(String(localized: "- **Yaa (ي)**: As a **vowel** it is the long \"ee\" (also written \"ii\", and shortened to \"i\"), used after a letter with a kasra, like in كِتَابِي (kitaabi, my book). As a **consonant** it makes the \"y\" sound, like in يَد (yad, hand)."))
                }

                Text("When these letters have no tashkeel, or have sukoon, and the letter before them has the matching harakah, they are treated as Madd Tabee (مَدّ طَبِيعِيّ), or natural Madd: Alif after fatha, Waw after damma, and Yaa after kasra. This is held for 2 harakaat (2 counts).")
                    .font(.prose)

                Text("When the madd is longer than 2 counts, the mushaf tells you so: a squiggly line (ٓ) is written above the letter. That mark is the sign of one of the special mudood (مُدُود), such as Madd Muttassil, Madd Munfasil, or Madd Laazim, held for 4, 5, or 6 counts instead of 2. Without the squiggle, the madd stays at its natural 2 counts.")
                    .font(.prose)

                // The chapter's map of every madd, which leads on to each one.
                TajweedLessonLink(lessonID: "mudood-chart") {
                    Label("Learn the Madd Rules", systemImage: "book")
                        .font(.prose)
                        .foregroundColor(settings.accentColor.color)
                }

                // The alif is a hamzah's seat, and the waaw is the letter that turns into others.
                if isAlif { HamzaSeatsLink() }
                if letterData.letter == "و" { WaawChangesLink() }
            }

            #if os(iOS)
            // Each rule that makes this letter a vowel or a consonant, with a Quran word that follows
            // it, then the Vowel Letters page and this letter's practice (Abu, 2026-10-28: "Put it in
            // alif waaw and yaa").
            VowelRoleSection(letter: letterData.letter, showsLinks: true)
            #endif
        }
    }

    /// The endings that are practised in words of their own.
    @ViewBuilder
    private var wordEndingSections: some View {
        if isTaaMarbuta {
            taaMarbutaPracticeSections
        }

        if letterData.letter == "\u{0647}" {
            taaMarbutahOrHaaSection
        }

        if isAlifMaqsurah {
            alifMaqsurahPracticeSections
        }
    }

    /// The two tables of marks.
    @ViewBuilder
    private var harakaatSections: some View {
        if letterData.showTashkeel {
            Section {
                // This table's switch, for its tanween row; the shaddah rows of WITH HAMZA have their
                // own in that section (Abu, 2026-12-23: "shaddah only applies to the second one (with
                // Hamza) and tanween only applies to the first one for toggles"). Each row's chevron
                // still folds its own row.
                Toggle("Write Out Tanween", isOn: Binding(
                    get: { writeOutTanween },
                    set: { newValue in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { tanweenStored = newValue }
                    }
                ))
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                .tint(settings.accentColor.color)

                // ONE list row holding every triplet - the same shape as the Hamza section below. Each
                // triplet used to be its own row, so all seven paid the list's row insets and minimum row
                // height on top of their own 14pt padding, which is where the wasted height came from.
                VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 4)) {
                    let chunks = tashkeels.chunked(into: 3)
                    ForEach(chunks.indices, id: \.self) { idx in
                        #if os(iOS)
                        if idx > 0 {
                            Divider().padding(.trailing, -100)
                        }
                        #endif

                        TashkeelRow(
                            writeOutTanween: writeOutTanween,
                            letterData: letterData,
                            tashkeels: chunks[idx],
                            useQuranicFontForLetter: useQuranicFontForLetter
                        )
                    }
                }
                .padding(.top, 6)
            } header: {
                LetterPartHeader(part: .marks, title: String(localized: "DIFFERENT HARAKAAT (VOWELS)"))
                    #if DEBUG
                    .id("harakaatSection")
                    #endif
            } footer: {
                // The wrist keeps the table: what a mark is sits behind its info button.
                #if os(iOS)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tap a mark to select it, then press play to hear it or the info button to read about it. A tanween is a short vowel followed by a nuun that is said but never written: select one and press the chevron to see the row written out beneath, so \(letterData.letter + "\u{064C}") is read \(letterData.letter + "\u{064F}\u{0646}" + LetterPracticeSukoon.mark). The alif written after the \u{201C}an\u{201D} tanween is only a seat, sounded only when you stop on the word.")
                    Text("A word that ends in alif maqṣūrah (ى) takes the same \u{201C}an\u{201D} with no alif added, so it is shown in both spellings.")
                }
                #endif
            }

            Section {
                // The three shaddah rows of this table, all at once (`ArabicWriteOut`).
                Toggle("Write Out Shaddah", isOn: Binding(
                    get: { writeOutShaddah },
                    set: { newValue in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { shaddahStored = newValue }
                    }
                ))
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                .tint(settings.accentColor.color)

                // Same mark, two scripts - the plain sukoon and the Uthmani one the mushaf prints
                // (the Tashkeel screen's "Sukoon script" choice, persisted here). It also writes the
                // sukoon in the expanded shaddah rows below.
                Toggle("Use Quranic Sukoon", isOn: Binding(
                    get: { settings.quranicSukoonInLetterPractice },
                    set: { newValue in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { settings.quranicSukoonInLetterPractice = newValue }
                    }
                ))
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                .tint(settings.accentColor.color)

                HamzaPracticeRow(
                    writeOutAll: writeOutShaddah,
                    letterData: letterData,
                    useQuranicFontForLetter: useQuranicFontForLetter
                )
            } header: {
                Text("WITH HAMZA")
                    #if DEBUG
                    .id("withHamzaSection")
                    #endif
            } footer: {
                #if os(iOS)
                Text("Tap a syllable to select it, then press play to hear it. The last three rows carry a shaddah: select one and press the chevron to see each syllable written out beneath as the two letters the shaddah stands for: the letter with sukoon, then the letter with the tashkeel.")
                #endif
            }
        }
    }

    /// The letter before a vowel letter.
    @ViewBuilder
    private var vowelPairSections: some View {
        // With Alif, Yaa and Waw: the combinations a reader meets constantly and that the harakaat
        // table above cannot show, because each needs TWO letters (Abu, 2026-09-19). Long vowels
        // (dhaa, dhii, dhuu) and diphthongs (dhay, dhaw) are where a letter's sound actually lands
        // in a word, and the pairs are laid out so the contrast is visible: same letter, different
        // mark, different result. Alif leads because it is the simple case (one reading, always),
        // and the unmarked row closes with the same three long vowels as plain text writes them.
        if letterData.showTashkeel, !letterData.isNonArabicScriptLetter {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(vowelLetterRows.enumerated()), id: \.offset) { index, partner in
                        #if os(iOS)
                        if index > 0 {
                            Divider().padding(.trailing, -100)
                        }
                        #endif

                        VowelCombinationRow(
                            letterData: letterData,
                            partner: partner,
                            useQuranicFontForLetter: useQuranicFontForLetter
                        )
                    }
                }
                .padding(.top, 6)

                // Its own List row: a link inside the practice row above would fire on every tap
                // in that row (the one-link-per-row rule).
                NavigationLink(destination: LazyDestination { DefaultTashkeelView() }) {
                    Label("What Is Default Tashkeel?", systemImage: "book")
                        .font(.prose)
                        .foregroundColor(settings.accentColor.color)
                }
            } header: {
                Text("WITH ALIF, YAA AND WAAW")
            } footer: {
                #if os(iOS)
                Text("A long vowel stretches one sound for 2 counts. A diphthong is two vowel sounds glided together inside a single syllable: the mouth starts on one vowel and slides into the next without a break, like the \u{201C}ay\u{201D} in \u{201C}day\u{201D} or the \u{201C}ow\u{201D} in \u{201C}cow\u{201D}. Arabic has two, both opening on a fatha: \u{201C}ay\u{201D} (fatha, then yaa with sukoon) and \u{201C}aw\u{201D} (fatha, then waaw with sukoon). Tajweed calls that yaa and waaw the leen (soft) letters. Tap a syllable to select it, then press play to hear it.")
                #endif
            }
            #if DEBUG
            .id("vowelPairs")
            #endif
        }
    }

    /// A non-Arabic letter with the three short vowels.
    @ViewBuilder
    private var nonArabicMarksSection: some View {
        if letterData.isNonArabicScriptLetter, nonArabicLetterTakesVowels {
            Section(header: LetterPartHeader(part: .marks, title: String(localized: "SOUND WITH HARAKAAT"))) {
                NonArabicVowelPracticeRow(
                    letterData: letterData,
                    baseSound: nonArabicBaseSound,
                    useQuranicFontForLetter: useQuranicFontForLetter
                )
            }
        }
    }

    /// Light or heavy, with the words that show it.
    @ViewBuilder
    private var weightSections: some View {
        if let weight = letterData.weight {
            Section(header: LetterPartHeader(part: .sound, title: String(localized: "LIGHT / HEAVY PRONUNCIATION"))) {
                weightSummary(weight)

                #if os(iOS)
                // Its own List row (one link per row): the course lesson that goes through it case by case.
                TajweedLessonLink(lessonID: weightLesson.id) {
                    Label(weightLesson.title, systemImage: "book")
                        .font(.prose)
                        .foregroundColor(settings.accentColor.color)
                }
                #endif
            }
            #if DEBUG
            .id("weightSection")
            #endif

            #if os(iOS)
            // The letter's weight in Quran words, right under the rule they show (Abu, 2026-12-05).
            weightExampleSections
            #endif
        }
    }

    /// The bounce, on the five letters that have it.
    @ViewBuilder
    private var qalqalahSection: some View {
        // The five qalqalah letters carry their bounce wherever they appear - name the rule on the
        // letter's own page (user rule), with the glyph in the exact color the Quran reader paints
        // qalqalah so the two surfaces teach each other.
        if isQalqalahLetter {
            Section(header: Text("QALQALAH (BOUNCE LETTER)")) {
                #if os(watchOS)
                Text("\(letterData.transliteration.shownMarks) is one of the five qalqalah letters (قُطۡبُ جَدٍّ: ق ط ب ج د). When it carries a sukoon, or you stop on it, it is pronounced with a short, crisp bounce: a quick echo of the letter, never a flat stop. The Quran reader colors it this way when tajweed colors are on.")
                    .font(.prose)
                    .fixedSize(horizontal: false, vertical: true)

                // Its own row (one link per row), the letter in the rule's colour across from its name.
                TajweedLessonLink(lessonID: "qalqalah") {
                    HStack(spacing: 6) {
                        Text("Learn the Qalqalah Rule")
                            .font(.caption2)
                            .foregroundColor(settings.accentColor.color)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(letterData.letter + LetterPracticeSukoon.mark)
                            .font(useQuranicFontForLetter
                                  ? settings.scalableIslamArabicFont(base: 24, relativeTo: .title3)
                                  : .title3)
                            .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                            .foregroundColor(TajweedLegendCategory.qalqalah.color)
                            .frame(height: 24)
                    }
                }
                #else
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 12) {
                        Text("\(letterData.transliteration.shownMarks) is one of the five qalqalah letters (قُطۡبُ جَدٍّ: ق ط ب ج د). When it carries a sukoon, or you stop on it, it is pronounced with a short, crisp bounce: a quick echo of the letter, never a flat stop. The Quran reader colors it this way when tajweed colors are on.")
                            .font(.prose)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 8)

                        Text(letterData.letter + LetterPracticeSukoon.mark)
                            .font(useQuranicFontForLetter
                                  ? settings.scalableIslamArabicFont(base: 34, relativeTo: .largeTitle)
                                  : .largeTitle)
                            .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                            .foregroundColor(TajweedLegendCategory.qalqalah.color)
                    }

                    TajweedLessonLink(lessonID: "qalqalah") {
                        Label("Learn the Qalqalah Rule", systemImage: "book")
                            .font(.prose)
                            .foregroundColor(settings.accentColor.color)
                    }
                }
                #endif
            }
        }
    }

    /// Where it is made, its qualities, the rules it triggers and the letters it is mistaken for.
    @ViewBuilder
    private var tajweedProfileSections: some View {
        // Where the letter is made, the qualities it is said with, the rules it triggers and the
        // letters it is mistaken for: the Tajweed Foundations material, on the letter it is about
        // (Abu, 2026-09-20). Below the practice tables, because reading the letter comes first.
        if let profileLetter {
            LetterTajweedProfile(letter: profileLetter, letterData: letterData,
                                 part: letterData.weight == nil ? .sound : nil)
        }
    }

    /// The page in five parts, each opening on its name (Abu, 2026-12-29: "for Arabic letter view a lot of things
    /// are unordered and messy and split up"): the letter itself, how it is written, the letter in words, the
    /// letter with every mark, and how it sounds. Until then its weight stood between the letter and its
    /// shapes, its tajweed came in two places, and what a special letter is for was the last thing on its page.
    /// A letter that has nothing for a part leaves it out.
    private var letterList: some View {
        List {
            Group {
                letterSections

                // How it is written.
                formsSection
                spellingsSections
                laamAlifSections
                if letterData.letter == "ي" { purposeSections }

                // In words.
                vowelRoleSections
                #if os(iOS)
                quranWordsSection
                #endif
                wordEndingSections

                // With every mark.
                harakaatSections
                vowelPairSections
                nonArabicMarksSection

                // How it sounds.
                weightSections
                qalqalahSection
                tajweedProfileSections

            #if os(watchOS)
            stepSection

            // A setting, so it closes the page. Hidden for the non-Arabic letters: they aren't in the Quranic
            // faces, so the pick changes nothing.
            if !letterData.isNonArabicScriptLetter {
                arabicFontPickerSection
            }
            #endif
            }
            .themedListRowBackground()
        }
        #if !os(watchOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            // The size slider stays: on a screen built around one big glyph, resizing it IS the task. The
            // face picker moved to Settings -> Islam Settings -> Arabic Text (Abu, 2026-09-19); the watch
            // keeps its own in-list section, having no Settings page to move it to.
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                HStack(spacing: 8) {
                    stepButton(to: previous, systemImage: "chevron.backward", label: String(localized: "Previous letter"))

                    ArabicSizeSlider()

                    stepButton(to: next, systemImage: "chevron.forward", label: String(localized: "Next letter"))
                }
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here (the iOS branch
        // styles before its bottom bar; the 2026-10-07 reorder had dropped the watch's call).
        .applyConditionalListStyle()
        #endif
        .islamPageBar()
        .navigationTitle(letterData.letter)
        .onDisappear {
            ArabicSpeech.shared.stop()
            RecitedWord.stop()
            ArabicPracticeSelection.shared.clear()
        }
        #if os(iOS)
        // Every reading on this screen (the transliteration above, the harakaat table, the hamza and
        // non-Arabic practice rows) is spelled out in English - this hides them all so the letter can be
        // practised from the Arabic alone. Same flag as the Tashkeel table's. Offered only on
        // pages that actually have readings to hide.
        .pageBarHidesEnglish(hasHideableEnglish)
        // Share Letter: the card, the text, or the link that opens this page (ShareLetter.swift).
        .pageBarShare(PageShare(link: .letter(letterData.id), title: letterData.transliteration),
                      action: { sharingLetter = letterData })
        .sheet(item: $sharingLetter) { letter in
            LetterShareSheet(letter: letter)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
    }

    #if os(iOS)
    /// The letter inside real words, straight after its three forms: one word with it at the start,
    /// one in the middle and one at the end, each cut from the Reading Test's verified bank
    /// (`LetterWordExamples`), with the letter tinted where it sits. The rows follow the sukoon
    /// choice and the Hide English flag like every other practice row.
    ///
    /// Yaa and waaw get it twice (Abu, 2026-10-24): once as the consonant, at the start, in the middle
    /// and at the end, and once as the long vowel, in the middle and at the end only, because a word
    /// never opens on a vowel letter. One mixed set left the reader guessing which sound each tinted
    /// letter made.
    @ViewBuilder
    private var quranWordsSection: some View {
        let name = letterData.transliteration
        if LetterWordExamples.hasTwoRoles(letterData.letter) {
            let isYaa = letterData.letter == "ي"
            wordExamplesSection(
                LetterWordExamples.examples(for: letterData.letter, role: .consonant),
                header: String(localized: "SEE IT IN WORDS: CONSONANT"),
                footer: isYaa
                    ? String(localized: "\(name) as a consonant, the \u{201C}y\u{201D} of \u{201C}yes\u{201D}: it carries its own vowel. At the start, in the middle and at the end of a word, tinted where it sits. Tap a word to select it, then press play to hear it.")
                    : String(localized: "\(name) as a consonant, the \u{201C}w\u{201D} of \u{201C}water\u{201D}: it carries its own vowel. At the start, in the middle and at the end of a word, tinted where it sits. Tap a word to select it, then press play to hear it.")
            )
            wordExamplesSection(
                LetterWordExamples.examples(for: letterData.letter, role: .vowel),
                header: String(localized: "SEE IT IN WORDS: VOWEL"),
                footer: isYaa
                    ? String(localized: "\(name) as the long vowel \u{201C}ee\u{201D}: no mark of its own, after a kasra, it stretches that kasra to 2 counts. A word never begins with a vowel letter, so it is only ever in the middle or at the end.")
                    : String(localized: "\(name) as the long vowel \u{201C}oo\u{201D}: no mark of its own, after a damma, it stretches that damma to 2 counts. A word never begins with a vowel letter, so it is only ever in the middle or at the end.")
            )
        } else {
            let examples = LetterWordExamples.examples(for: letterData.letter)
            wordExamplesSection(
                examples,
                header: String(localized: "SEE IT IN WORDS"),
                footer: examples.count == 3
                    ? String(localized: "\(name) in three words from the Quran: at the start, in the middle and at the end of a word, tinted where it sits. Tap a word to select it, then press play to hear it.")
                    : String(localized: "\(name) in words from the Quran, tinted where it sits. Tap a word to select it, then press play to hear it."),
                opensPart: letterData.letter != "ا"
            )
        }
    }

    @ViewBuilder
    private func wordExamplesSection(_ examples: [LetterWordExamples.Example], header: String, footer: String,
                                     opensPart: Bool = false) -> some View {
        if !examples.isEmpty {
            Section {
                ForEach(examples, id: \.position) { example in
                    ArabicExampleRow(
                        arabic: ReadingTestText.display(example.item.arabic, mushafMarks: settings.quranicSukoonInLetterPractice),
                        transliteration: example.item.reading,
                        note: Self.wordNote(example),
                        highlightLetter: letterData.letter,
                        highlightIndex: example.letterIndex,
                        recited: RecitedPlace(example.item)
                    )
                }
            } header: {
                LetterPartHeader(part: opensPart ? .words : nil, title: header)
            } footer: {
                Text(footer)
            }
        }
    }

    /// Whole sentences, so a translation orders the position, the gloss and the reference itself.
    private static func wordNote(_ example: LetterWordExamples.Example) -> String {
        let position = example.position.title
        let gloss = example.item.gloss.flatMap { $0.isEmpty ? nil : $0 }
        let reference = example.item.reference.flatMap { $0.isEmpty ? nil : $0.localizedDigits }
        switch (gloss, reference) {
        case let (gloss?, reference?):
            return String(localized: "\(position): \u{201C}\(gloss)\u{201D} (Quran \(reference))")
        case let (gloss?, nil):
            return String(localized: "\(position): \u{201C}\(gloss)\u{201D}")
        case let (nil, reference?):
            return String(localized: "\(position) (Quran \(reference))")
        case (nil, nil):
            return position
        }
    }
    #endif

    /// The taa marbuuTah page's worked examples, in the same section grammar as WITH HAMZA above: real words,
    /// practised three ways. First stopping on the ة (it closes to a soft "h"), then continuing through it
    /// (it opens to a full "t"), then unknotting it entirely - the dual and the sound feminine plural turn
    /// the ة into an open ت.
    @ViewBuilder
    private var taaMarbutaPracticeSections: some View {
        Section {
            ArabicExampleRow(
                arabic: "ٱلۡجَنَّة",
                transliteration: "al-jannah",
                note: String(localized: "Paradise")
            )
            ArabicExampleRow(
                arabic: "رَحۡمَة",
                transliteration: "raḥmah",
                note: String(localized: "Mercy")
            )
            ArabicExampleRow(
                arabic: "صَلَاة",
                transliteration: "ṣalāh",
                note: String(localized: "Prayer")
            )
            ArabicExampleRow(
                arabic: "مَدۡرَسَة",
                transliteration: "madrasah",
                note: String(localized: "School")
            )
        } header: {
            Text("STOPPING ON IT: SOUNDS LIKE HAA")
        } footer: {
            Text("Stop on a word ending in ة and it closes into a soft \"h\", exactly like a haa.")
        }

        Section {
            ArabicExampleRow(
                arabic: "رَحۡمَةُ ٱللَّهِ",
                transliteration: "raḥmatu llāhi",
                note: String(localized: "The mercy of Allah")
            )
            ArabicExampleRow(
                arabic: "سُورَةُ ٱلۡبَقَرَة",
                transliteration: "sūratu l-baqarah",
                note: String(localized: "Surah al-Baqarah: the first ة is read \"t\", and the last is stopped on as \"h\"")
            )
            ArabicExampleRow(
                arabic: "مَدِينَةُ ٱلنَّبِيِّ",
                transliteration: "madīnatu n-nabiyy",
                note: String(localized: "The city of the Prophet")
            )
        } header: {
            Text("CONTINUING THROUGH: SOUNDS LIKE TAA")
        } footer: {
            Text("Keep reading into the next word and the ة is pronounced as a full \"t\".")
        }

        Section {
            ArabicExampleRow(
                arabic: "مُسۡلِمَة \u{2190} مُسۡلِمَتَانِ",
                transliteration: "muslimah \u{2192} muslimatān(i)",
                note: String(localized: "One Muslim woman \u{2192} two: the ة opens into ت")
            )
            ArabicExampleRow(
                arabic: "مُسۡلِمَات",
                transliteration: "muslimāt",
                note: String(localized: "Muslim women: ـات replaces the ة")
            )
            ArabicExampleRow(
                arabic: "شَجَرَة \u{2190} شَجَرَتَانِ",
                transliteration: "shajarah \u{2192} shajaratān(i)",
                note: String(localized: "One tree \u{2192} two trees")
            )
            ArabicExampleRow(
                arabic: "صَلَاة \u{2190} صَلَوَات",
                transliteration: "ṣalāh \u{2192} ṣalawāt",
                note: String(localized: "Prayer \u{2192} prayers: this plural brings out a waaw")
            )
        } header: {
            Text("UNKNOTTING INTO AN OPEN TAA")
        } footer: {
            Text("In the dual (ـتَانِ) and the sound feminine plural (ـات) the knot opens: the ة becomes a regular ت.")
        }

        taaMarbutahOrHaaSection
    }

    /// ة against ه (Abu, 2026-12-25: "Difference between taa marbutah and haa"): they are one shape but for
    /// the dots, and one sound at a stop, so the page says what does tell them apart. On both letters' pages.
    /// The three Quran rows are the Hafs text's own bytes; the third is the taa the mushaf writes open, which
    /// Hafs stops on as a "t".
    @ViewBuilder
    private var taaMarbutahOrHaaSection: some View {
        Section {
            ArabicExampleRow(arabic: "\u{0645}\u{0650}\u{0646} \u{0631}\u{0651}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0629}\u{0650} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}", transliteration: "min raḥmati llāhi",
                             note: String(localized: "Of the mercy of Allah (39:53): reading on, the ة is a \u{201C}t\u{201D}"),
                             highlightLetter: "\u{0629}",
                             recited: RecitedPlace(surah: 39, ayah: 53, words: "\u{0645}\u{0650}\u{0646} \u{0631}\u{0651}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0629}\u{0650} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"))
            ArabicExampleRow(arabic: "\u{0648}\u{064E}\u{062C}\u{06E1}\u{0647}\u{064F} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}", transliteration: "wajhu llāhi",
                             note: String(localized: "The Face of Allah (2:115): a hāʾ, an \u{201C}h\u{201D} reading on and at a stop"),
                             highlightLetter: "\u{0647}",
                             recited: RecitedPlace(surah: 2, ayah: 115, words: "\u{0648}\u{064E}\u{062C}\u{06E1}\u{0647}\u{064F} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"))
            ArabicExampleRow(arabic: "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{062A}\u{064E} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}", transliteration: "raḥmata llāhi",
                             note: String(localized: "The mercy of Allah (2:218): the same word with its tāʾ written open, so a stop on it is a \u{201C}t\u{201D}"),
                             highlightLetter: "\u{062A}",
                             recited: RecitedPlace(surah: 2, ayah: 218, words: "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{062A}\u{064E} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"))

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **The dots**: ة carries the two dots of a tāʾ; a hāʾ (ه) has none."))
                ArticleBullet(String(localized: "- **Reading on**: ة is said \u{201C}t\u{201D}; a hāʾ is still \u{201C}h\u{201D}."))
                ArticleBullet(String(localized: "- **At a stop**: both close into a soft \u{201C}h\u{201D}, which is why the ear cannot tell them apart there."))
                ArticleBullet(String(localized: "- **Where they sit**: ة only ever ends a noun, after a fatḥah or a long \u{201C}ā\u{201D}. A hāʾ is an ordinary letter anywhere in a word, and at the end it is often \u{201C}him\u{201D} or \u{201C}his\u{201D}, as in لَهُ and كِتَابُهُ."))
            }
            .font(.prose)

            Text("Not sure which one a word ends in? Read on into another word, or make it two: if a \u{201C}t\u{201D} comes out, it is ة. So رَحۡمَة gives رَحۡمَتَانِ, and وَجۡه gives وَجۡهَانِ.")
                .font(.prose)
        } header: {
            Text("TĀʾ MARBŪṬAH OR HĀʾ")
        } footer: {
            Text("The muṣḥaf writes this tāʾ open in some places, as in the third row: there the stop is a \u{201C}t\u{201D}, as written. Outside the Quran, some print and handwriting leave the dots off ة; the word is read the same.")
        }
    }

    /// The alif maqSoorah page's worked examples, in the taa marbuuTah sections' grammar: first the
    /// Quran's dagger-alif spellings (the small alif above the ى IS the long "aa"), then the pairs that
    /// teach how to tell a final ى-shape apart from a dotless yaa - in the mushaf both are written
    /// without dots, so the vowel BEFORE the letter is what decides it.
    @ViewBuilder
    private var alifMaqsurahPracticeSections: some View {
        Section {
            ArabicExampleRow(
                arabic: "عَلَىٰ",
                transliteration: "ʿalā",
                note: String(localized: "Upon: the dagger alif above the ى writes the long \"aa\"")
            )
            ArabicExampleRow(
                arabic: "إِلَىٰ",
                transliteration: "ilā",
                note: String(localized: "To / toward")
            )
            ArabicExampleRow(
                arabic: "مُوسَىٰ",
                transliteration: "mūsā",
                note: String(localized: "Musa (Moses): names ending in the \"aa\" sound use it too")
            )
            // Right under مُوسَىٰ on purpose: the same name without its dagger alif (Abu, 2026-11-16).
            // Byte-exact from 2:53.
            ArabicExampleRow(
                arabic: "\u{0645}\u{064F}\u{0648}\u{0633}\u{064E}\u{0649} \u{0671}\u{0644}\u{06E1}\u{0643}\u{0650}\u{062A}\u{064E}\u{0670}\u{0628}\u{064E}",
                transliteration: "mūsā l-kitāba",
                note: String(localized: "Musa the Scripture (2:53): no dagger alif, because the next word opens with hamzatul waSl and the \"aa\" is not said when you read on")
            )
            ArabicExampleRow(
                arabic: "هُدٗى",
                transliteration: "hudan",
                note: String(localized: "Guidance: with tanween the maqsurah still looks the same")
            )
        } header: {
            Text("WITH THE DAGGER ALIF")
        } footer: {
            Text("In the Quran the alif maqSoorah very often carries a small dagger alif (ىٰ). That tiny mark IS the alif: it writes the 2-count \"aa\" the letter stands for. So it is left off exactly where the \"aa\" is not said: before a word that opens with hamzatul waSl, where the long vowel would run into a sukoon, and after a tanween (هُدٗى).")
        }

        Section {
            ArabicExampleRow(
                arabic: "ٱهۡتَدَىٰ",
                transliteration: "ihtadā",
                note: String(localized: "FATHA before it \u{2192} alif maqSoorah, read \"aa\"")
            )
            ArabicExampleRow(
                arabic: "فِي",
                transliteration: "fī",
                note: String(localized: "KASRA before it \u{2192} a yaa, read \"ee\", dotless in the mushaf")
            )
            ArabicExampleRow(
                arabic: "ٱلَّذِي",
                transliteration: "alladhī",
                note: String(localized: "Kasra before \u{2192} yaa again, even though it looks identical")
            )

            MaqsurahOrYaaLink()
        } header: {
            Text("MAQSOORAH OR YAA? THE VOWEL BEFORE TELLS YOU")
        } footer: {
            Text("The mushaf writes the final yaa without dots too, so the SHAPE cannot tell you which letter it is. Read the vowel before it: after a fatha (or under a dagger alif) it is alif maqSoorah and sounds \"aa\"; after a kasra it is yaa and sounds \"ee\". Outside the Quran, modern print dots the yaa (ي) and leaves the maqsurah bare (ى), so there the dots decide.")
        }
    }

    @ViewBuilder
    private var arabicFontPickerSection: some View {
        Section {
            arabicFontPicker
        } header: {
            Text("ARABIC FONT")
        }
    }

    @ViewBuilder
    private var arabicFontPicker: some View {
        #if os(watchOS)
        // The watch keeps the simple two-way choice; the richer three-way face picker is a phone thing.
        Picker("Arabic Font", selection: $quranDisplay.useFontArabic) {
            Text("Quranic Font").tag(true)
            Text("Basic Font").tag(false)
        }
        .onChange(of: settings.useFontArabic) { _ in settings.hapticFeedback() }
        #else
        IslamArabicFontPicker()
            // A content surface since 2026-11-22, so no glass here. `interactive: false` stays for the one
            // place a surface is glass (the Adhan tab's sky): interactive Liquid Glass steals per-segment taps
            // on real iOS 26 hardware.
            .contentSurface(interactive: false)
        #endif
    }

    /// Each letter's first paragraph is its article lead, and a list of forms or cases is article bullets
    /// in one row (2026-10-03). Yaa's one line stays prose: its page already opened on a lead in SPECIAL
    /// ROLE OF VOWEL LETTERS above.
    @ViewBuilder
    private func purposeSection(for data: LetterData) -> some View {
        if data.isNonArabicScriptLetter {
            Group {
                // Which languages, by name - "non-Arabic languages" told the reader nothing (user rule).
                if let origin = nonArabicLetterOrigins[data.letter] {
                    ArticleLead(String(localized: "Used in \(origin.languages.localizedDisplay), for \(origin.sound.localizedDisplay)."),
                                eyebrow: String(localized: "IN SHORT"))
                    Text("It is not one of the 28 Arabic letters: those languages added it to the Arabic script for a sound Arabic lacks, so it never appears in the Quran.")
                } else {
                    ArticleLead(String(localized: "This letter is used in non-Arabic languages that use Arabic script."), eyebrow: String(localized: "IN SHORT"))
                    Text("It is not one of the 28 standard Arabic alphabet letters.")
                }
            }
            .font(.prose)
        } else {
            switch data.letter {
            case "ي":
                Text("In the Uthmaani script of the Quran, when 'yaa' is written at the end of a word (or by itself), it is usually written without the two dots underneath.")
                    .font(.prose)
            case "ة":
                Group {
                    ArticleLead(String(localized: "\"Taa marbuuTah\" means \"tied/knotted taa.\" It is written as a haa (ه) with the two dots of taa (ت) above it, and it is used to indicate the feminine gender in Arabic."), eyebrow: String(localized: "IN SHORT"))
                    Text("It is typically added to the end of a noun to show that the noun is feminine. For example, the Arabic word for teacher is \"مُعَلِّم\" (mu'allim) for a male and \"مُعَلِّمَة\" (mu'allimah) for a female.")
                    Text("Its pronunciation depends on whether you stop or keep going: if you continue reading past the word, it is pronounced as a taa (\"t\"), as in \"مُعَلِّمَةُ ٱلۡفَصۡلِ\" (mu'allimatul-faSl). If you stop on the word, it is pronounced as a haa (\"h\"), as in \"mu'allimah.\"")
                    Text("When a singular feminine word is made plural, the taa marbuuTah is unknotted: it is removed and an alif and a regular taa (ـات) are added in its place. For example, \"مُعَلِّمَة\" (mu'allimah) becomes \"مُعَلِّمَات\" (mu'allimaat).")
                    Text("If the feminine word ends in a hamza instead, like \"سَمَآء\" (samaa', sky), the plural is formed by adding a waaw, then an alif and a taa: \"سَمَآء\" becomes \"سَمَاوَات\" (samaawaat).")
                }
                .font(.prose)
            case "ٱ":
                Group {
                    ArticleLead(String(localized: "The term \"hamzatul waSl\" translates to \"connecting hamza\" or \"hamza of connection.\""), eyebrow: String(localized: "IN SHORT"))
                    Text("Hamzatul waSl is always written as an Alif (ا) and is pronounced only if it begins a word at the start of speech. When the word follows another in a sentence, the hamzatul waSl is not pronounced, creating a smooth connection between words.")
                    Text("If a word starts with hamzatul waSl, its pronunciation depends on the third letter of the word. For verbs: if the third letter has a damma, pronounce it with a damma (أُ); if it has a kasra or fatha, pronounce it with a kasra (إِ).")
                    Text("In the Quran, there are seven nouns that start with hamzatul waSl. These nouns always begin with a kasra when pronounced in isolation.")
                    Text("Hamzatul waSl is usually not written with diacritics, but in learner texts or the Quran, it may be marked with a small ص above the Alif, indicating waSl.")
                    Text("Some muṣḥafs, those of Warsh and Qālūn among them, mark it with a dot instead, and where the dot sits is the vowel to start on: above for \u{201C}a\u{201D}, below for \u{201C}i\u{201D}, in front for \u{201C}u\u{201D}.")
                    // The Hamzatul WaSl page's own paragraph (one catalog key for both, 2026-11-23).
                    Text(String(localized: "Outside the Quran it is generally written as a plain alif, ا, with no mark: the hadith in this app write امْرِئٍ (a man) and الْأَعْمَالُ (the deeds) this way. It is still easy to spot. An alif is a long vowel, and no word can begin on a vowel, so a plain alif can never really start a word: when one does, it is hamzatul waSl. A hamza that is always said is written أ or إ.").shownProseTashkeel)
                    // The whole of it, with the drills, on its own page (2026-10-27).
                    HamzatulWaslLink()
                }
                .font(.prose)
            default:
                if ["ء", "أ", "إ", "ئ", "ؤ"].contains(data.letter) {
                    Group {
                        ArticleLead(String(localized: "Hamzah is one sound, written six ways. What it sits on depends on its place in the word and on the vowels beside it."), eyebrow: String(localized: "IN SHORT"))
                        VStack(alignment: .leading, spacing: 6) {
                            ArticleBullet(String(localized: "- **At the start**: always an alif. Above it (أ) for a fatḥah or a ḍammah, under it (إ) for a kasrah."))
                            ArticleBullet(String(localized: "- **In the middle**: the stronger of two vowels, its own and the one before it. A kasrah gives ئ, then a ḍammah ؤ, then a fatḥah أ."))
                            ArticleBullet(String(localized: "- **At the end**: the vowel before it alone. After a sukūn or a long vowel it stands by itself, ء."))
                        }
                        // Why, with every way counted and the words that show it (2026-12-29).
                        HamzaSeatsLink()
                    }
                    .font(.prose)
                } else if ["آ", "يٓ", "وٓ"].contains(data.letter) {
                    Group {
                        ArticleLead(String(localized: "The wavy line above a vowel letter is called \"Madd.\" In Arabic, Madd (مَدّ) means stretching or elongation. In Quranic recitation, it marks a measured elongation, not just a decorative spelling mark."), eyebrow: String(localized: "IN SHORT"))
                        Text("In the Quran, this Madd can fall under 3 main long-Madd cases from Tajweed: Madd Muttassil, Madd Munfasil, and Madd Laazim.")
                        VStack(alignment: .leading, spacing: 6) {
                            ArticleBullet(String(localized: "Madd Muttassil (مَدّ مُتَّصِل) means \"connected Madd.\" Muttassil means connected because the Madd letter is followed by a hamzah in the same word, so it is lengthened 4 or 5 counts."))
                            ArticleBullet(String(localized: "Madd Munfasil (مَدّ مُنفَصِل) means \"separated Madd.\" Munfasil means separated because the Madd letter comes at the end of one word and the next word begins with hamzah, so it may be read 2, 4, or 5 counts depending on the recitation style."))
                            ArticleBullet(String(localized: "Madd Laazim (مَدّ لَازِم) means \"necessary Madd.\" Laazim means necessary or required because the Madd letter is followed by a permanent sukoon or shaddah, so it is lengthened 6 counts."))
                        }
                        Text("These are special mudood (مُدُود), the plural of Madd. They happen when natural Madd is no longer just 2 counts because hamzah, sukoon, or shaddah changes the rule.")
                    }
                    .font(.prose)
                } else if data.letter == "ى" {
                    Group {
                        ArticleLead(String(localized: "Alif maqSoorah is an alif written in the SHAPE of a dotless yaa (ى). It only ever appears at the end of a word, and it is pronounced exactly like a regular alif, a 2-count \"aa\"."), eyebrow: String(localized: "IN SHORT"))
                        Text("In the Quran it usually carries a small dagger alif above it (ىٰ), as in عَلَىٰ and مُوسَىٰ. That tiny mark IS the alif sound, written small. The examples below practise it.")
                        Text("Telling it apart from yaa: the mushaf writes the final yaa without dots too, so the shape alone cannot decide. Read the vowel before the letter: a fatha before it means alif maqSoorah (\"aa\", as in ٱهۡتَدَىٰ); a kasra before it means yaa (\"ee\", as in فِي and ٱلَّذِي).")
                    }
                    .font(.prose)
                } else if data.letter == "ل ا - لا" {
                    // The case used to check "laa", which is not this letter's transliteration - so the
                    // PURPOSE section rendered empty for the one ligature letter (user report).
                    Group {
                        ArticleLead(String(localized: "When laam (ل) is followed by alif (ا), the two must be written as one joined shape: لا. It is the only compulsory ligature in Arabic script (writing them side by side unjoined is considered incorrect), which is why it is taught alongside the alphabet."), eyebrow: String(localized: "IN SHORT"))
                        Text("The sound does not change: read it simply as laam, then the long alif. Order matters, though: the definite article ٱل is alif then laam, so no ligature forms there.")
                        Text.islamText(String(localized: "You meet it constantly in the Quran, most familiarly as the word of negation لَا (\"no\" / \"not\") and in لَآ إِلَٰهَ إِلَّا ٱللَّهُ."),
                                       highlightAllah: settings.highlightAllahNamesIslam)
                    }
                    .font(.prose)
                }
            }
        }
    }
}

/// Finds one of the alphabet's letters inside a marked word: the base letter together with the marks
/// it carries. The key is a `LetterData.letter`: a single letter, a madd letter with its sign
/// (\u{064A}\u{0653}), the precomposed alif madd, or the laam alif composite ("\u{0644} \u{0627} - \u{0644}\u{0627}").
enum ArabicLetterMatch {
    /// The key as the mushaf text spells it: the alif madd as an alif carrying the madd sign, the
    /// laam alif as the two letters.
    private static func scalars(of letter: String) -> [Unicode.Scalar] {
        switch letter {
        case "\u{0622}": return ["\u{0627}", "\u{0653}"]
        case "\u{0644} \u{0627} - \u{0644}\u{0627}", "\u{0644}\u{0627}": return ["\u{0644}", "\u{0627}"]
        default: return Array(letter.unicodeScalars)
        }
    }

    /// True when the joining group `character` (a letter with its marks) is `letter`.
    private static func matches(_ key: [Unicode.Scalar], _ character: Substring.UnicodeScalarView) -> Bool {
        let scalars = Array(character)
        guard let base = key.first, scalars.first == base else { return false }
        // A madd letter's sign must be among the marks; a plain key matches the bare letter and any
        // marks on it.
        return key.dropFirst().allSatisfy { scalars.contains($0) }
    }

    private static let laamAlif: [Unicode.Scalar] = ["\u{0644}", "\u{0627}"]

    /// Whether the letters (as `ReadingTestText.letters` splits them) at `index` spell the key.
    private static func matches(_ key: [Unicode.Scalar], in letters: [String], at index: Int) -> Bool {
        guard letters.indices.contains(index) else { return false }
        let isLaamAlif = key == laamAlif
        guard matches(isLaamAlif ? [key[0]] : key, letters[index][...].unicodeScalars) else { return false }
        // The laam alif: the alif must follow the laam.
        guard isLaamAlif else { return true }
        return letters.indices.contains(index + 1) && letters[index + 1].unicodeScalars.first == "\u{0627}"
    }

    /// The position of the letter in `letters` (a word split into its letters with their marks).
    static func firstIndex(of letter: String, in letters: [String]) -> Int? {
        indices(of: letter, in: letters).first
    }

    /// Every position of the letter in `letters`, first to last.
    static func indices(of letter: String, in letters: [String]) -> [Int] {
        let key = scalars(of: letter)
        return letters.indices.filter { matches(key, in: letters, at: $0) }
    }

    /// A small waaw or yaa (U+06E5, U+06E6) is a character of its own but belongs to the letter
    /// before it, as `ReadingTestText.letters` counts.
    private static func isSmallVowelLetter(_ text: String) -> Bool {
        guard let first = text.unicodeScalars.first else { return false }
        return first == "\u{06E5}" || first == "\u{06E6}"
    }

    /// Where the letter occurs in `word`, with the marks it carries (and, for the laam alif, the
    /// alif): the occurrence at `letterIndex` when one is given and it is the letter, otherwise the
    /// first. Nil when the word does not contain it.
    static func range(of letter: String, in word: String, letterIndex: Int? = nil) -> Range<String.Index>? {
        let key = scalars(of: letter)
        var groups: [(range: Range<String.Index>, text: String)] = []
        var index = word.startIndex
        while index < word.endIndex {
            let next = word.index(after: index)
            groups.append((index..<next, String(word[index])))
            index = next
        }
        let letters = groups.map(\.text)
        let chosen: Int? = letterIndex.flatMap { wanted in
            let starts = groups.indices.filter { $0 == 0 || !isSmallVowelLetter(groups[$0].text) }
            guard starts.indices.contains(wanted), matches(key, in: letters, at: starts[wanted]) else { return nil }
            return starts[wanted]
        }
        guard let at = chosen ?? letters.indices.first(where: { matches(key, in: letters, at: $0) }) else { return nil }
        let end = key == laamAlif && groups.indices.contains(at + 1) ? groups[at + 1].range.upperBound : groups[at].range.upperBound
        return groups[at].range.lowerBound..<end
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0 ..< Swift.min($0 + size, count)])
        }
    }
}

// MARK: - Practice tables: selection, playback, and the shaddah written out

/// Which single cell or row of the Arabic practice tables is being taught right now.
///
/// The tables used to SPEAK on tap, which meant a teacher could not point at a combination without the
/// device blurting it out. Now a tap only SELECTS - the selection is drawn with the accent wash the
/// Tashkeel screen's chosen mark chip carries - and the play button appears on (and speaks for) the
/// selected one alone. Tapping the selection again clears it.
///
/// One shared object rather than per-table state: the selection is exactly one thing per screen, and the
/// tables are separate views (three `TashkeelRow` chunks, the hamza table, the example rows) that would
/// otherwise each keep their own.
@MainActor
final class ArabicPracticeSelection: ObservableObject {
    static let shared = ArabicPracticeSelection()

    private init() {}

    @Published private(set) var selectedID: String?

    func isSelected(_ id: String) -> Bool { selectedID == id }

    /// Selects `id`, or clears it when it is already the selection. Deselecting also stops whatever the
    /// old selection was saying - the play button that started it is gone.
    func toggle(_ id: String) {
        if selectedID == id {
            selectedID = nil
            ArabicSpeech.shared.stop()
        } else {
            selectedID = id
        }
    }

    /// Leaving a screen drops the selection, so arriving back never shows a stale highlight.
    func clear() {
        guard selectedID != nil else { return }
        selectedID = nil
        ArabicSpeech.shared.stop()
    }
}

extension View {
    /// The one "this is the combination being taught" treatment on the Arabic screens: the accent wash
    /// over the cell's whole slot in its table. The insets reach the slot's edges (half the gap to the
    /// next cell, the dividers above and below) without moving the text when the selection changes.
    ///
    /// Until 2026-10-10 it was a chip inset inside its slot with a 1.5 pt accent hairline around it;
    /// every other marked row in the app fills its row, so this fills its slot (Abu: "fix those").
    /// `topInset` overrides `vInset` above a cell with a caption close over it.
    func arabicPracticeSelection(
        _ isSelected: Bool,
        cornerRadius: CGFloat = 12,
        hInset: CGFloat = 0,
        vInset: CGFloat = 0,
        topInset: CGFloat? = nil
    ) -> some View {
        modifier(ArabicPracticeSelectionWash(isSelected: isSelected, cornerRadius: cornerRadius, hInset: hInset,
                                             vInset: vInset, topInset: topInset))
    }

    /// The same selection on a row that IS a whole List row (an example word, a letter with every
    /// mark): the selection's fill over the entire row (`rowWash`), the way every other marked row in
    /// the app reads. The cells inside a table row fill their slot instead. The watch keeps the wash
    /// behind the text, inset by `hInset` and `vInset`.
    func arabicPracticeRowSelection(_ isSelected: Bool, hInset: CGFloat, vInset: CGFloat) -> some View {
        modifier(ArabicPracticeRowSelection(isSelected: isSelected, hInset: hInset, vInset: vInset))
    }
}

/// See `arabicPracticeRowSelection`.
private struct ArabicPracticeRowSelection: ViewModifier {
    @Environment(\.appearance) private var appearance

    let isSelected: Bool
    let hInset: CGFloat
    let vInset: CGFloat

    func body(content: Content) -> some View {
        #if os(iOS)
        content.rowWash(isSelected ? appearance.accent.opacity(0.18) : nil)
        #else
        content.arabicPracticeSelection(isSelected, hInset: hInset, vInset: vInset)
        #endif
    }
}

/// See `arabicPracticeSelection`. A modifier, so the accent comes off the environment and follows an
/// accent change live (it was a bare `Settings.shared` read that nothing observed).
private struct ArabicPracticeSelectionWash: ViewModifier {
    @Environment(\.appearance) private var appearance

    let isSelected: Bool
    let cornerRadius: CGFloat
    let hInset: CGFloat
    let vInset: CGFloat
    let topInset: CGFloat?

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(appearance.accent.opacity(isSelected ? 0.18 : 0))
                .padding(.horizontal, hInset)
                .padding(.top, topInset ?? vInset)
                .padding(.bottom, vInset)
        )
    }
}

/// The play control that appears on the SELECTED practice cell or row - the Adhkar screen's Listen/Stop
/// button shrunk to fit a table. It renders nothing when the device has no Arabic voice; the selection
/// highlight still works, because pointing at a combination is most of what it is for.
struct PracticeListenButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared

    let text: String
    /// Set where `text` is quoted from the Quran: the reciter says it then, not the phone's voice
    /// (LetterRecitation.swift). Phone only; the watch keeps its voice.
    var recited: RecitedPlace? = nil
    /// Set where `text` is a sound Arabic does not have: the voice of a language that has it says it.
    var foreign: ForeignSound? = nil

    @ViewBuilder
    var body: some View {
        #if os(iOS) && HAS_QURAN
        if let recited {
            RecitedListenButton(text: text, place: recited)
        } else {
            voiceButton
        }
        #else
        voiceButton
        #endif
    }

    @ViewBuilder
    private var voiceButton: some View {
        if foreign.map(speech.canSay) ?? speech.isAvailable {
            let isSpeaking = speech.currentText == foreign?.shown ?? text
            PracticeListenLabel(isPlaying: isSpeaking) {
                settings.hapticFeedback()
                RecitedWord.stop()
                if isSpeaking {
                    speech.stop()
                } else if let foreign {
                    speech.speak(foreign)
                } else {
                    speech.speak(text)
                }
            }
        }
    }
}

/// Stops a word the reciter is saying, for a page that is leaving or a voice about to speak. A whole ayah
/// playing word by word is the reader's, and goes on.
enum RecitedWord {
    @MainActor
    static func stop() {
        #if os(iOS) && HAS_QURAN
        if WordClipPlayer.shared.current?.position != nil { WordClipPlayer.shared.stop() }
        #endif
    }
}

/// The practice rows' small round Listen button, whoever is speaking.
struct PracticeListenLabel: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let isPlaying: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isPlaying ? "stop.fill" : "speaker.wave.2.fill")
                .font(.caption.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .conditionalGlassEffect(circle: true)
        }
        .buttonStyle(.plain)
        // The tables render right-to-left; the button is an icon, and must not be mirrored with them.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(isPlaying ? String(localized: "Stop") : String(localized: "Hear it"))
    }
}

/// The chevron that writes a shaddah out as the two letters it stands for, in the app's expand/collapse
/// idiom (`SectionPillHeader`'s accent chevron-in-a-circle).
struct ShaddahExpandButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let isExpanded: Bool
    /// What the chevron writes out: the same control serves the tanween row of the harakaat table, and
    /// the Tashkeel page's every-mark rows, which write out both.
    var writes: Expansion = .shaddah
    let toggle: () -> Void

    enum Expansion { case shaddah, tanween, both }

    var body: some View {
        Button {
            settings.hapticFeedback()
            RowGrowth.toggle(toggle)
        } label: {
            Image(systemName: isExpanded ? "chevron.down.circle" : "chevron.up.circle")
                .font(.footnote.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
                .conditionalGlassEffect(circle: true)
        }
        .buttonStyle(.plain)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        switch (writes, isExpanded) {
        case (.shaddah, true): return String(localized: "Write the shaddah back as one letter")
        case (.shaddah, false): return String(localized: "Write the shaddah out as two letters")
        case (.tanween, true): return String(localized: "Write the tanween back as one mark")
        case (.tanween, false): return String(localized: "Write the tanween out with its nuun")
        case (.both, true): return String(localized: "Write the shaddah and tanween back as marks")
        case (.both, false): return String(localized: "Write out the shaddah and tanween")
        }
    }
}

/// The one place the practice screens decide which sukoon they draw: the plain U+0652, or the Uthmani
/// U+06E1 a printed mushaf uses, per `settings.quranicSukoonInLetterPractice` (the "Use Quranic Sukoon"
/// toggle in the WITH HAMZA section). The shaddah expansions write a sukoon, so they answer to it too.
enum LetterPracticeSukoon {
    static var mark: String { mark(quranic: Settings.shared.quranicSukoonInLetterPractice) }

    /// The mark for a snapshotted choice. A row that observes nothing must draw from the value its
    /// parent handed it: `mark` reads `Settings.shared` live, and a row whose fields all compare equal
    /// never runs its body again, so "Use Quranic Sukoon" left the hamza table on the old mark.
    static func mark(quranic: Bool) -> String { quranic ? "\u{06E1}" : "\u{0652}" }
}

/// "Write Out Tanween" and "Write Out Shaddah" on the letter page and the Tashkeel page (Abu,
/// 2026-12-09: "Shaddah and tanween have an option in Arabic letter view to expand and unexpand so if
/// أبَّ it instead gets written as أبْبَ and instead of بٌ it gets written as بُنْ"). On, every tanween
/// (or shaddah) of its table is written out beneath itself at once, the way each row's chevron already
/// did one row at a time: the chevrons keep working, and one can still fold its own row back.
///
/// One switch until 2026-12-23, though the letter page's harakaat table only has tanween to write out
/// and its hamza table only shaddah. The two pages share both choices.
enum ArabicWriteOut {
    static let tanweenKey = "arabicWriteOutTanween"
    static let shaddahKey = "arabicWriteOutShaddah"

    /// What the single switch was left on, where each of the two starts.
    static var oldChoice: Bool { UserDefaults.standard.bool(forKey: "arabicWriteOutShaddahTanween") }

    /// DEBUG "-arabicWriteOut": the switch on for a screenshot, without saving it.
    static var forcedOn: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-arabicWriteOut")
        #else
        false
        #endif
    }
}

/// Whether an Arabic face draws every letter's dots, so an unmarked specimen whose whole point is a
/// final or lone ي (the ي of بي, the ي beside ى) can be set in it instead of the system font. Abu,
/// 2026-12-09: "Let's not use basic font if using uthmani/indopak/others in Arabic alphabet and other
/// places especially now that we have yaa as a letter with two dots in a font unless showing what the
/// phone normally shows".
///
/// The app's Uthmani (the prose twin, `UthmaniProse.ttf`), IndoPak and Kufi all dot a final ي, so
/// those specimens follow the reader's face. Three faces do not, and those specimens keep the system
/// font: the Hafs mushaf face, which writes a final ya bare the way the mushaf
/// does; every Hijazi face, which has no dots at all; and the system font itself, which needs no
/// switch.
func arabicFaceDrawsEveryDot(_ fontName: String) -> Bool {
    fontName != Settings.systemArabicFontName
        && !(Settings.isHafsUthmaniFontName(fontName) && !Settings.hasLastYaaDots(fontName))
        && !Settings.isHijaziFontName(fontName)
}

/// The shaddah, U+0651.
let arabicShaddahMark = "\u{0651}"

/// A shaddah is a DOUBLED letter, so `بَّ` is really `بْ` + `بَ`: the letter with sukoon, then the same
/// letter carrying the vowel. This rewrites one such syllable that way, and it is the single definition
/// every expand button on these screens uses.
///
/// - Parameters:
///   - prefix: whatever is written before the doubled letter (the hamza seat, or nothing).
///   - letter: the doubled letter.
///   - vowel: the harakah riding on the shaddah - the one the SECOND copy carries.
///   - suffix: whatever follows (the madd letter of a long ending, or nothing).
///   - sukoon: the sukoon to write; a row that snapshots the setting passes its own.
func shaddahWrittenOut(prefix: String = "", letter: String, vowel: String, suffix: String = "",
                       sukoon: String = LetterPracticeSukoon.mark) -> String {
    prefix + letter + sukoon + letter + vowel + suffix
}

/// The "an" tanween's second spelling, on a word that ends in alif maqsurah: baa with it, then ى, beside baa
/// with it, then an alif (Abu, 2026-12-29: "I thought I told you for بًا also add بًى for all Arabic
/// letters"). The two are said alike, so the tables show them side by side and speak one. Nil for every other
/// mark, and for the lone hamza, which has neither letter after it.
func tanweenOnMaqsurah(letter: String, tanweenName: String) -> String? {
    guard tanweenName == "Fathatayn", letter != "\u{0621}" else { return nil }
    return letter + "\u{064B}\u{0649}"
}

/// A tanween is a short vowel followed by a nuun with sukoon that is SAID but never written: `بٌ` is
/// read exactly as `بُنْ`. This writes one out that way (Abu, 2026-10-28: "turns bun into baa damma
/// with nuun sukoon"), the tanween's counterpart of `shaddahWrittenOut`. Nil for any other mark.
///
/// The "an" tanween drops the alif it is written with: that alif is only a seat, silent until you
/// stop on the word.
func tanweenWrittenOut(letter: String, tanweenName: String, sukoon: String = LetterPracticeSukoon.mark) -> String? {
    let vowel: String
    switch tanweenName {
    case "Fathatayn": vowel = "\u{064E}"
    case "Kasratayn": vowel = "\u{0650}"
    case "Dammatayn": vowel = "\u{064F}"
    default: return nil
    }
    return letter + vowel + "\u{0646}" + sukoon
}

/// A whole word carrying each tanween, beside the noon it hides: كِتَابٌ is really said كِتَابُنۡ (Abu,
/// 2026-11-08: "when it says كتابٌ say this is really pronounced كتابُنْ"). `tanweenWrittenOut` writes
/// one LETTER out on the tables; these say the same thing on a word, the way a reader meets it: on
/// the Tashkeel page, on the hamzatul waSl page (where that noon is what joins), and in the Reading
/// Test's Tanween tier. A teaching word, not a Quran spelling (the mushaf writes كِتَٰبٌ with a dagger).
struct TanweenWord: Identifiable {
    /// The mark's catalogue name ("Fathatayn", "Kasratayn", "Dammatayn").
    let tanweenName: String
    /// The word as it is written, the "an" one with its seat alif.
    let word: String
    /// The short vowel the tanween doubles.
    let vowel: String
    /// Read with the noon, the way the readings spell it.
    let reading: String
    /// The ending as the alphabet names it: "-an", "-in", "-un".
    let ending: String
    /// The word without its tanween, which the written-out form is built on: كِتَاب for the three teaching words.
    var base: String = TanweenWord.stem

    /// The word itself: two of them carry the same tanween (كِتَابًا and هُدًى).
    var id: String { word }

    private static let stem = "\u{0643}\u{0650}\u{062A}\u{064E}\u{0627}\u{0628}"

    /// The word with its tanween written out: the vowel, then a noon carrying `sukoon` (the "an"
    /// tanween's alif, only a seat, is gone).
    func writtenOut(sukoon: String = LetterPracticeSukoon.mark) -> String {
        base + vowel + "\u{0646}" + sukoon
    }

    /// هُدًى, guidance: the "an" tanween before an alif maqSoorah (Abu, 2026-12-25: "u know how we have tanween
    /// then alif also add alif maqsuurah"). This ى is no seat added for the mark, as the alif of كِتَابًا is: it
    /// is the word's own last letter (hudā), so the word looks the same in every case. Reading on it is hudan,
    /// the ى unread; at a stop the tanween drops and the ى is the long ā again.
    static let onMaqsurah = TanweenWord(tanweenName: "Fathatayn", word: "\u{0647}\u{064F}\u{062F}\u{064B}\u{0649}",
                                        vowel: "\u{064E}", reading: "hudan", ending: "-an",
                                        base: "\u{0647}\u{064F}\u{062F}")

    /// In the alphabet's one vowel order, an, in, un (Abu, 2026-12-09: "let's be consistent everywhere").
    static let all: [TanweenWord] = [
        TanweenWord(tanweenName: "Fathatayn", word: stem + "\u{064B}\u{0627}", vowel: "\u{064E}", reading: "kitāban", ending: "-an"),
        TanweenWord(tanweenName: "Kasratayn", word: stem + "\u{064D}", vowel: "\u{0650}", reading: "kitābin", ending: "-in"),
        TanweenWord(tanweenName: "Dammatayn", word: stem + "\u{064C}", vowel: "\u{064F}", reading: "kitābun", ending: "-un"),
    ]
}

/// One `TanweenWord` as a row: the reading and the mark's name on the leading side, and on the
/// trailing side the word, an equals sign, and the word written out with its noon, right to left
/// like the script. Tap to select; the selected row offers play.
struct TanweenWordRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): the page observes the slices and rebuilds the rows.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let word: TanweenWord
    /// The sukoon the written-out noon carries: the page's own hand, or the practice setting.
    var sukoon: String = LetterPracticeSukoon.mark
    var face: ArabicTopicLinkLabel.Face = .reader

    private func arabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        switch face {
        case .uthmani: return Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
        case .reader where appearance.useFontArabic: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .dotted where dottedUsesReaderFace: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .reader, .plain, .dotted: return .system(style)
        }
    }

    private var dottedUsesReaderFace: Bool {
        appearance.useFontArabic && arabicFaceDrawsEveryDot(appearance.islamArabicFontName)
    }

    private var usesCustomFace: Bool {
        switch face {
        case .uthmani: return true
        case .reader: return appearance.useFontArabic && appearance.islamUsesCustomArabicFace
        case .plain: return false
        case .dotted: return dottedUsesReaderFace && appearance.islamUsesCustomArabicFace
        }
    }

    var body: some View {
        let id = "tanweenWord:" + word.id
        let isSelected = selection.isSelected(id)

        return HStack(alignment: .center, spacing: 12) {
            if !hideEnglish {
                VStack(alignment: .leading, spacing: 2) {
                    Text(marked: word.reading)
                        .font(.subheadline.weight(.semibold))

                    Text("\(word.tanweenName.localizedDisplay): \(word.ending)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                Text(word.word)
                    .font(arabicFont(base: 24, relativeTo: .title2))

                Text(verbatim: "=")
                    .font(.title3)
                    .foregroundColor(.secondary)

                Text(word.writtenOut(sukoon: sukoon))
                    .font(arabicFont(base: 24, relativeTo: .title2))
                    .foregroundColor(appearance.accent)
            }
            .arabicFontDesign(custom: usesCustomFace)
            .arabicLetterTypeFloor(steps: letterSizeSteps)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // Right to left, like the script: the word on the right, its spelling-out on the left.
            .environment(\.layoutDirection, .rightToLeft)
        }
        .opensBeside(isSelected, spacing: 12) { PracticeListenButton(text: word.word) }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "\(word.reading), \(word.tanweenName.localizedDisplay)"))
    }
}

struct TashkeelRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): this row observes nothing, so the parent hands
    /// it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    /// The nuun a tanween is written out with carries the practice sukoon.
    var quranicSukoon: Bool = Settings.shared.quranicSukoonInLetterPractice
    /// The page's "Write Out Tanween" switch (`ArabicWriteOut`), handed in like the fields above: a row
    /// that read it live would never redraw when it flipped.
    var writeOutTanween: Bool = false
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let letterData: LetterData
    let tashkeels: [Tashkeel]
    let useQuranicFontForLetter: Bool

    /// The mark whose detail sheet is open. A tap no longer opens it (nor speaks): a tap SELECTS the cell,
    /// and the selected cell offers the two buttons - hear it, and what the mark is.
    @State private var selectedTashkeel: Tashkeel?

    /// The tanween row written out with its nuun (Abu, 2026-10-28), the way the hamza table's shaddah
    /// rows write the doubling out, and the shaddah cell written out as its two letters. The table's
    /// switch sets the tanween row; this is a row's own chevron over it, nil when it follows the switch.
    /// The chevron's choice SHOWS only while one of the row's cells is selected, so a deselected row
    /// always falls back to the switch and is never stuck open with no chevron to close it;
    /// re-selecting restores the choice.
    @State private var expandOverride: Bool?

    private var sukoon: String { LetterPracticeSukoon.mark(quranic: quranicSukoon) }

    /// The cell written out: a tanween with its nuun, the bare shaddah as the letter with sukoon and
    /// the letter again. Nil for every other mark.
    private func writtenOut(_ tk: Tashkeel) -> String? {
        if tk.english == "Shaddah" {
            return shaddahWrittenOut(letter: letterData.letter, vowel: "", sukoon: sukoon)
        }
        return tanweenWrittenOut(letter: letterData.letter, tanweenName: tk.english, sukoon: sukoon)
    }

    /// The tanween row, or the row holding the shaddah: something in it can be written out.
    private var writesSomethingOut: Bool {
        tashkeels.contains { writtenOut($0) != nil }
    }

    private var writes: ShaddahExpandButton.Expansion {
        tashkeels.contains { $0.english == "Shaddah" } ? .shaddah : .tanween
    }

    private var isExpanded: Bool {
        guard writesSomethingOut else { return false }
        // The switch says tanween, so the lone shaddah's row opens by its own chevron only.
        let switchedOn = writeOutTanween && writes == .tanween
        return rowHasSelection ? (expandOverride ?? switchedOn) : switchedOn
    }

    /// One glyph line of a cell. The written-out line uses it too, and so does the hidden stand-in a
    /// cell with nothing to write out holds, so the row's glyphs stay on one line.
    private func glyphText(_ text: String) -> some View {
        Text(text)
            .font(
                useQuranicFontForLetter
                    ? appearance.islamArabicFont(base: WatchMetric.pick(28, watch: 24), relativeTo: .title)
                    : .title
            )
            .arabicFontDesign(custom: useQuranicFontForLetter && appearance.islamUsesCustomArabicFace)
            .arabicLetterTypeFloor(steps: letterSizeSteps)
            .frame(maxWidth: .infinity)
            .padding(.vertical, useQuranicFontForLetter ? 0 : 8)
    }

    /// The cell's mark: the "an" tanween in its two spellings, the alif's on the right, one over the other
    /// where the column is too narrow for both at the reader's size.
    @ViewBuilder
    private func glyphs(_ tk: Tashkeel, glyph: String) -> some View {
        if let second = tanweenOnMaqsurah(letter: letterData.letter, tanweenName: tk.english) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: WatchMetric.pick(10, watch: 4)) {
                    glyphText(glyph).fixedSize(horizontal: true, vertical: false)
                    glyphText(second).fixedSize(horizontal: true, vertical: false)
                }
                VStack(spacing: 0) {
                    glyphText(glyph)
                    glyphText(second)
                }
            }
        } else {
            glyphText(glyph)
        }
    }

    private var baseSound: String {
        letterData.sound
    }

    /// How the letter is READ with this mark - the only caption a row needs. Naming the mark ("Miniature Waaw",
    /// "Sukuun 2") told the reader nothing about the sound and made every cell three lines tall. The name is in
    /// the detail sheet instead, where there is room for it.
    private func reading(_ tk: Tashkeel) -> String {
        if !tk.transliteration.isEmpty { return baseSound + tk.transliteration }
        if tk.english == "Shaddah" { return baseSound + baseSound }
        return baseSound   // the sukoons: the bare consonant
    }

    private func cellID(_ tk: Tashkeel) -> String {
        "tashkīl:\(letterData.letter):\(tk.english)"
    }

    /// True when any cell of this row is selected: the row then reserves the action slot in EVERY
    /// cell, so the one selection cannot make its cell taller or wider than its neighbours.
    private var rowHasSelection: Bool {
        tashkeels.contains { selection.isSelected(cellID($0)) }
    }

    private var cells: some View {
        // Deliberately the SAME layout as `HamzaPracticeRow.practiceTriplet`: reading above, glyph below, 20pt
        // between columns, and no fixed glyph box - the letter is free to grow with the size slider, and the
        // spacing is the one that already reads well on the Hamza section.
        HStack(alignment: .top, spacing: arabicPracticeColumnGap) {
            // The table doesn't divide evenly into threes, so the last row is short. Its placeholders come
            // FIRST, which under right-to-left puts them on the right - leaving the real entry in the column it
            // continues from (the Uthmani sukoon lands directly beneath the plain one).
            if tashkeels.count < 3 {
                ForEach(0..<(3 - tashkeels.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                }
            }

            ForEach(tashkeels, id: \.english) { tk in
                let glyph = letterData.letter + tk.tashkeelMark
                let id = cellID(tk)
                let isSelected = selection.isSelected(id)

                VStack(spacing: WatchMetric.pick(4, watch: -2)) {
                    if !hideEnglish {
                        Text(reading(tk))
                            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    // The chevron (or the page's switch) ADDS the written-out form beneath the mark,
                    // never swaps it: the tanween and its nuun read together, the same rule as the
                    // shaddah rows. The sukoons beside the shaddah have nothing to write out and hold
                    // an invisible line instead, so the row stays level.
                    glyphs(tk, glyph: glyph)
                        .opensBelow(isExpanded, spacing: WatchMetric.pick(4, watch: -2), alignment: .center) {
                            if let written = writtenOut(tk) {
                                glyphText(written)
                            } else {
                                glyphText(glyph).hidden()
                            }
                        }

                    // The selection's two actions: hear it, and read what the mark is. Tapping used to do
                    // both at once, unasked; now nothing happens until one of these is pressed. The slot
                    // is reserved for the WHOLE row once any cell is selected, and only the selected cell
                    // shows its buttons: selecting a cell used to grow that cell alone, which pushed its
                    // glyph off the row's baseline and shrank the neighbours' readings. Now the row grows
                    // by one 28pt band and nothing reflows (Abu, 2026-10-22). The tanween row's band, and
                    // the shaddah's, also carries the chevron that writes the row out.
                        #if os(iOS)
                        .opensBelow(rowHasSelection, spacing: 4, alignment: .center) {
                            HStack(spacing: writesSomethingOut ? 4 : 6) { actions(for: tk, glyph: glyph) }
                                .frame(height: 28)
                                .opacity(isSelected ? 1 : 0)
                                .allowsHitTesting(isSelected)
                        }
                        #endif
                }
                // Equal thirds whatever a cell holds, so no cell's content sets the column widths.
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .arabicPracticeSelection(isSelected, cornerRadius: 10, hInset: arabicPracticeWashInset, vInset: WatchMetric.pick(-10, watch: -2))
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    RowGrowth.toggle { selection.toggle(id) }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(isSelected
                    ? String(localized: "\(tk.english.localizedDisplay), read \(reading(tk)), selected")
                    : String(localized: "\(tk.english.localizedDisplay), read \(reading(tk))"))
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// What the selected mark offers: the write-out where it has one, its sound, and what it is.
    @ViewBuilder
    private func actions(for tk: Tashkeel, glyph: String) -> some View {
        if writesSomethingOut {
            ShaddahExpandButton(isExpanded: isExpanded, writes: writes) {
                expandOverride = !isExpanded
            }
        }

        PracticeListenButton(text: glyph)

        Button {
            Settings.shared.hapticFeedback()
            selectedTashkeel = tk
        } label: {
            Image(systemName: "info.circle")
                .font(.caption.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .contentSurface(circle: true, inRow: true)
        }
        .buttonStyle(.plain)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel("About \(tk.english.localizedDisplay)")
    }

    var body: some View {
        VStack(spacing: 4) {
            cells

            #if os(watchOS)
            if let tk = tashkeels.first(where: { selection.isSelected(cellID($0)) }) {
                WatchPracticeBand { actions(for: tk, glyph: letterData.letter + tk.tashkeelMark) }
            }
            #endif
        }
        // Flipping the page's switch sets every row afresh, this one's chevron choice included.
        .onChange(of: writeOutTanween) { _ in expandOverride = nil }
        .sheet(item: $selectedTashkeel) { tk in
            TashkeelDetailSheet(
                tashkeel: tk,
                letterData: letterData,
                reading: reading(tk),
                useQuranicFontForLetter: useQuranicFontForLetter
            )
            #if os(iOS)
            .smallMediumSheetPresentation(startLarge: true)
            #endif
        }
    }
}

/// One letter combined with a vowel letter (Alif, Yaa or Waw), as the readings each pairing produces.
///
/// The harakaat table above shows a letter with ONE mark. This shows what happens when the letter is
/// followed by a vowel letter, which is where most of its real appearances in the Quran land, and
/// which needs two letters to write (Abu, 2026-09-19, with ذِي / ذَي / ذُي and ذُو / ذَوْ / ذِوْ as
/// the worked examples).
///
/// The three readings per partner are always the same shape, so the contrast is the lesson:
///   - kasrah + Yaa  -> the LONG "ee"  (ذِي, dhī)
///   - fathah + Yaa  -> the DIPHTHONG "ay" (ذَي, dhay)
///   - dammah + Yaa  -> a short u gliding into y (ذُي, dhuy)
/// and the matching three for Waw. The middle one of each set is the one readers get wrong, because
/// a fathah before a vowel letter does NOT lengthen; it glides.
///
/// Alif is the odd one out (Abu, 2026-09-20): the letter before it can only ever carry a fatha, so it
/// has ONE reading, and the two columns the other rows fill with alternatives carry that rule instead.
/// `.unmarked` closes the section with the same three long vowels written the way most Arabic is, with
/// no tashkeel at all, where the reader supplies the matching mark.
struct VowelCombinationRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation, the `TashkeelRow` rule: this row observes nothing, so the parent
    /// hands it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    /// The sukoon script is one of those fields. It used to be read straight off `Settings.shared`
    /// inside `body`, which nothing invalidates: flipping "Use Quranic Sukoon" redrew the hamza table
    /// and left these rows on the old mark until the page was reopened (Abu, 2026-09-20).
    var quranicSukoon: Bool = Settings.shared.quranicSukoonInLetterPractice
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    private static let columnSpacing: CGFloat = arabicPracticeColumnGap

    /// One cell: the mark on the BASE letter, the vowel letter after it, whether that letter carries a
    /// sukoon, the reading, and what it is. `written` is false for the unmarked set, which DRAWS the
    /// bare pair and still SPEAKS the marked one.
    struct Combination {
        let mark: String
        let partner: String
        let partnerSukoon: Bool
        let suffix: String
        let kind: String
        var written = true
    }

    /// Which vowel letter the row pairs with.
    enum Partner {
        case alif
        case yaa
        case waaw
        case unmarked

        private static let alifLetter = "\u{0627}"
        private static let yaaLetter = "\u{064A}"
        private static let waawLetter = "\u{0648}"
        private static let fatha = "\u{064E}"
        private static let kasra = "\u{0650}"
        private static let damma = "\u{064F}"

        var title: String {
            switch self {
            case .alif: return String(localized: "With Alif (\u{0627})")
            case .yaa: return String(localized: "With Yaa (\u{064A})")
            case .waaw: return String(localized: "With Waaw (\u{0648})")
            case .unmarked: return String(localized: "Written Without Tashkeel")
            }
        }

        /// The rule printed beneath the cells. It is an explanation, not a reading, so like the
        /// section footers it stays when the English readings are hidden.
        var note: String? {
            switch self {
            case .alif:
                return String(localized: "The letter before an alif always carries a fatha, so this pair has only one reading: the long \u{201C}aa\u{201D}, held for 2 counts.")
            case .unmarked:
                return String(localized: "Most Arabic outside the Quran is written with no tashkeel. When you meet a bare pair like these, assume the mark that matches the vowel letter: a fatha before alif (always), a kasra before yaa, and a damma before waaw. That matching mark is the default tashkeel.")
            case .yaa, .waaw:
                return nil
            }
        }

        /// The combinations, innermost first.
        ///
        /// The long vowel is written with a bare partner (كِتَابِي) and the diphthong with an explicit
        /// sukoon (ذَوْ), which is how the mushaf writes them and how the app's own Quran text reads.
        var combinations: [Combination] {
            switch self {
            case .alif:
                return [
                    Combination(mark: Self.fatha, partner: Self.alifLetter, partnerSukoon: false, suffix: "\u{0101}", kind: String(localized: "long \u{201C}aa\u{201D}")),
                ]
            case .yaa:
                return [
                    Combination(mark: Self.kasra, partner: Self.yaaLetter, partnerSukoon: false, suffix: "\u{012B}", kind: String(localized: "long \u{201C}ee\u{201D}")),
                    Combination(mark: Self.fatha, partner: Self.yaaLetter, partnerSukoon: true, suffix: "ay", kind: String(localized: "glides, like \u{201C}day\u{201D}")),
                    Combination(mark: Self.damma, partner: Self.yaaLetter, partnerSukoon: true, suffix: "uy", kind: String(localized: "short u into y")),
                ]
            case .waaw:
                return [
                    Combination(mark: Self.damma, partner: Self.waawLetter, partnerSukoon: false, suffix: "\u{016B}", kind: String(localized: "long \u{201C}oo\u{201D}")),
                    Combination(mark: Self.fatha, partner: Self.waawLetter, partnerSukoon: true, suffix: "aw", kind: String(localized: "glides, like \u{201C}cow\u{201D}")),
                    Combination(mark: Self.kasra, partner: Self.waawLetter, partnerSukoon: true, suffix: "iw", kind: String(localized: "short i into w")),
                ]
            case .unmarked:
                return [
                    Combination(mark: Self.fatha, partner: Self.alifLetter, partnerSukoon: false, suffix: "\u{0101}", kind: String(localized: "fatha, always"), written: false),
                    Combination(mark: Self.kasra, partner: Self.yaaLetter, partnerSukoon: false, suffix: "\u{012B}", kind: String(localized: "assume a kasra"), written: false),
                    Combination(mark: Self.damma, partner: Self.waawLetter, partnerSukoon: false, suffix: "\u{016B}", kind: String(localized: "assume a damma"), written: false),
                ]
            }
        }
    }

    let letterData: LetterData
    let partner: Partner
    let useQuranicFontForLetter: Bool

    /// The sukoon the reader has chosen to practise with: the plain one, or the Uthmani one the
    /// mushaf prints. The same setting the Hamza rows and the shaddah expansions answer to.
    private var sukoon: String { quranicSukoon ? "\u{06E1}" : "\u{0652}" }

    private func cellID(_ combo: Combination) -> String {
        "vowelpair:\(letterData.letter):\(combo.partner):\(combo.written ? "" : "bare:")\(combo.suffix)"
    }

    /// True when any cell of this row is selected: the row then reserves the listen button's slot in
    /// EVERY cell, so the one selection cannot make its cell taller or wider than its neighbours.
    private var rowHasSelection: Bool {
        partner.combinations.contains { selection.isSelected(cellID($0)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(partner.title)
                .font(WatchMetric.pick(Font.caption.weight(.semibold), watch: Font.footnote.weight(.semibold)))
                .foregroundColor(appearance.accent)

            // Same layout as `TashkeelRow`: reading above, glyph below, 20pt between columns, and no
            // fixed glyph box, so the letters grow with the size slider.
            HStack(alignment: WatchMetric.pick(VerticalAlignment.center, watch: .top), spacing: Self.columnSpacing) {
                let combinations = partner.combinations

                ForEach(combinations, id: \.suffix) { combo in
                    cell(combo)
                }

                // The Alif row has ONE reading. Two empty columns keep its cell in the column the
                // rows beneath start in; they are plain views, never a measurement. The row used to
                // measure itself with a GeometryReader and hand the cell a fixed third of that width,
                // and on iOS 26 the measurement and the frame it set fed each other: the page hung in
                // a layout loop the moment this section scrolled into view (2026-09-27).
                if combinations.count == 1 {
                    ForEach(0..<2, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity)

            // The watch leaves the bare pairs' note to the Default Tashkeel page, one row under it.
            if let note = partner.note, WatchMetric.pick(true, watch: partner != .unmarked) {
                noteText(note)
            }
        }
    }

    private func noteText(_ note: String) -> some View {
        Text(note)
            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func cell(_ combo: Combination) -> some View {
        // What is SPOKEN is always the fully marked pair: a bare pair handed to the voice is read
        // however the voice guesses, which is the very ambiguity the unmarked row is about.
        let marked = letterData.letter + combo.mark
            + combo.partner + (combo.partnerSukoon ? sukoon : "")
        let glyph = combo.written ? marked : letterData.letter + combo.partner
        let reading = letterData.sound + combo.suffix
        // The bare pairs follow the reader's face only when it dots a final yaa (the phone's Uthmani,
        // IndoPak, Kufi; Abu, 2026-12-09: "Let's not use basic font if using uthmani/indopak/others").
        // Under the mushaf face (the watch's Uthmani) and Hijazi they stay in the system face: those
        // draw a final yaa WITHOUT its dots, and an unmarked, undotted بى is exactly how alif
        // maqSoorah is written, so the cell would teach "bee" over a shape that reads "baa".
        let usesArabicFace = useQuranicFontForLetter
            && (combo.written || arabicFaceDrawsEveryDot(appearance.islamArabicFontName))
        let id = cellID(combo)
        let isSelected = selection.isSelected(id)

        return VStack(spacing: WatchMetric.pick(4, watch: -2)) {
            if !hideEnglish {
                Text(marked: reading)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Text(glyph)
                .font(
                    usesArabicFace
                        ? appearance.islamArabicFont(base: WatchMetric.pick(28, watch: 24), relativeTo: .title)
                        : WatchMetric.pick(Font.title, watch: Font.title3)
                )
                .arabicFontDesign(custom: usesArabicFace && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .frame(maxWidth: .infinity)
                .padding(.vertical, usesArabicFace ? 0 : 8)

            if !hideEnglish {
                Text(combo.kind)
                    .font(WatchMetric.pick(Font.caption2, watch: Font.footnote))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(WatchMetric.pick(2, watch: 3))
                    .minimumScaleFactor(WatchMetric.pick(1, watch: 0.8))
            }

            // The listen button's slot is reserved for the WHOLE row once any cell is selected, and
            // only the selected cell shows the button: selecting a cell used to grow that cell alone,
            // which pushed its glyph off the row's baseline and shrank the neighbours' readings. Now
            // the row grows by one 28pt band and nothing reflows (Abu, 2026-10-22).
            if rowHasSelection {
                PracticeListenButton(text: marked)
                    .frame(height: 28)
                    .opacity(isSelected ? 1 : 0)
                    .allowsHitTesting(isSelected)
            }
        }
        // Equal thirds whatever a cell holds, so no cell's content sets the column widths.
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .arabicPracticeSelection(isSelected, cornerRadius: 10, hInset: arabicPracticeWashInset, vInset: WatchMetric.pick(-10, watch: -2), topInset: -4)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected
            ? String(localized: "\(reading), \(combo.kind), selected")
            : String(localized: "\(reading), \(combo.kind)"))
    }
}

/// What a tashkeel mark actually is: its name, the root that name comes from, how long it is held, and what your
/// mouth has to do to make it. Opened from the info button on the selected mark.
struct TashkeelDetailSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    let tashkeel: Tashkeel
    let letterData: LetterData
    let reading: String
    let useQuranicFontForLetter: Bool

    private var spokenText: String { letterData.letter + tashkeel.tashkeelMark }

    /// The marks whose sheet links to `MaqsurahOrYaaView`: the alif sagheerah (dagger alif) and its
    /// madd form, and the three ways alif maqSoorah is written.
    static let maqsurahMarks: Set<String> = [
        "Dagger Alif", "Small Alif Madd", "Alif MaqSuurah", "Alif MaqSuurah 2", "Alif MaqSuurah Madd",
    ]

    var body: some View {
        NavigationView {
            List {
                Section {
                    VStack(spacing: 12) {
                        Text(spokenText)
                            .font(
                                useQuranicFontForLetter
                                    ? settings.scalableIslamArabicFont(base: 64, relativeTo: .largeTitle)
                                    : .system(size: 64)
                            )
                            .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                            .frame(maxWidth: .infinity)

                        if !settings.hideEnglishInArabicLetters {
                            Text(marked: reading)
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.secondary)
                        }

                        // Through the gate: this sheet does not observe the speech engine, and the voice
                        // resolves in the background (see `ArabicVoiceAvailability`).
                        ArabicVoiceGate {
                            Button {
                                settings.hapticFeedback()
                                ArabicSpeech.shared.speak(spokenText)
                            } label: {
                                Label("Hear It", systemImage: "speaker.wave.2.fill")
                            }
                            .buttonStyle(.accentChip)
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section(header: Text("THE MARK")) {
                    HStack {
                        Text("Name")
                        Spacer()
                        Text(tashkeel.english.localizedDisplay)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text("Arabic")
                        Spacer()
                        Text(tashkeel.arabic)
                            .font(
                                useQuranicFontForLetter
                                    ? settings.scalableIslamArabicFont(base: 20, relativeTo: .body)
                                    : .body
                            )
                            .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                            .foregroundColor(.secondary)
                    }

                    if let length = tashkeel.length {
                        HStack {
                            Text("Length")
                            Spacer()
                            Text(length.localizedDisplay)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // A tanween written out with the nuun it is read with: the same lesson as the chevron on
                // the letter page's tanween row, for a reader who opened the mark from the Tashkeel table.
                if let written = tanweenWrittenOut(letter: letterData.letter, tanweenName: tashkeel.english) {
                    Section {
                        // Right to left like the script: the tanween first, on the right, then its spelling.
                        HStack(spacing: 14) {
                            Text(spokenText)
                            Text(verbatim: "=")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text(written)
                        }
                        .font(
                            useQuranicFontForLetter
                                ? settings.scalableIslamArabicFont(base: 34, relativeTo: .largeTitle)
                                : .largeTitle
                        )
                        .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                        .environment(\.layoutDirection, .rightToLeft)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)

                        Text(tashkeel.english == "Fathatayn"
                             ? String(localized: "A tanween is the short vowel followed by a nuun with sukoon: said, but never written. The alif after this one is only a seat, sounded only when you stop on the word.")
                             : String(localized: "A tanween is the short vowel followed by a nuun with sukoon: said, but never written."))
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    } header: {
                        Text("WRITTEN OUT")
                    }
                }

                // The "an" tanween's two last letters (Abu, 2026-12-25: "we have tanween then alif also add alif
                // maqsuurah also explain somewhere why sometimes its an alif maqsuurah"): the alif that is only
                // its seat, and the alif maqSoorah that belongs to the word. The page tells why a word ends in ى.
                if tashkeel.english == "Fathatayn" {
                    Section {
                        TanweenWordRow(word: TanweenWord.all[0], face: useQuranicFontForLetter ? .reader : .plain)
                        TanweenWordRow(word: .onMaqsurah, face: useQuranicFontForLetter ? .reader : .plain)
                        MaqsurahOrYaaLink()
                    } header: {
                        Text("BEFORE ALIF, OR ALIF MAQṢŪRAH")
                    } footer: {
                        Text("Most words take a plain alif after this tanwīn: it is added with the mark, and is not a letter of the word. A word that already ends in alif maqṣūrah (ى) keeps its own letter instead. The page says why some words end in ى and others in ا.")
                    }
                }

                if let root = tashkeel.root, let rootMeaning = tashkeel.rootMeaning {
                    Section(header: Text("WHERE THE NAME COMES FROM")) {
                        HStack {
                            Text("Root")
                            Spacer()
                            Text(root)
                                .font(
                                    useQuranicFontForLetter
                                        ? settings.scalableIslamArabicFont(base: 20, relativeTo: .body)
                                        : .body
                                )
                                .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                                .foregroundColor(settings.accentColor.color)
                        }

                        Text(rootMeaning.localizedDisplay)
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                }

                if let howTo = tashkeel.howTo {
                    Section(header: Text("HOW TO SAY IT")) {
                        Text(howTo.localizedDisplay)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // The alif sagheerah is the mark that turns a dotless yaa shape into alif maqSoorah
                // (Abu, 2026-10-24: "include it in alif sagheera"), so its sheet, its madd twin's and
                // the three maqSoorah marks' all lead to the page that tells the two letters apart.
                // The sheet has its own navigation stack, so the page pushes inside it.
                if Self.maqsurahMarks.contains(tashkeel.english) {
                    Section {
                        MaqsurahOrYaaLink()
                    } header: {
                        Text("ALIF MAQSOORAH OR YAA")
                    } footer: {
                        Text("A small alif over a dotless yaa shape (\u{0649}\u{0670}) marks alif maqSoorah. The page shows its three spellings beside the final yaa, with practice.")
                    }
                }
            }
            .applyConditionalListStyle()
            .navigationTitle(tashkeel.english.localizedDisplay)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            #endif
        }
        .navigationViewStyle(.stack)
    }
}

struct HamzaPracticeRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): this row observes nothing, so the parent hands
    /// it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    /// The section's own "Use Quranic Sukoon" toggle. Snapshotted like the two above: the row used to
    /// read the setting live inside `body`, and since none of its fields changed when the toggle
    /// flipped, SwiftUI never ran that body again (Abu, 2026-10-28: "Use Quranic sukoon doesnt change").
    var quranicSukoon: Bool = Settings.shared.quranicSukoonInLetterPractice
    /// The section's "Write Out Shaddah" switch (`ArabicWriteOut`), handed in like the fields above for
    /// the same reason.
    var writeOutAll: Bool = false
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let letterData: LetterData
    let useQuranicFontForLetter: Bool

    /// A shaddah row's own chevron choice over the page's switch, by row index; a row missing here
    /// follows the switch.
    @State private var expandOverrides: [Int: Bool] = [:]

    /// The sukoon written onto the closing consonant of each closed syllable (with sukoon, not bare):
    /// these rows teach "hamza + vowel + stopped letter", and without the sukoon the final letter reads
    /// as unmarked. Plain U+0652 by default; the section's toggle swaps in the Uthmani U+06E1 the mushaf
    /// prints - and that same choice writes the sukoon in the expanded shaddahs below.
    private var sukoon: String { LetterPracticeSukoon.mark(quranic: quranicSukoon) }

    // Every piece these tables are built from, spelled out by code point. A combining mark is invisible
    // in source and easy to reorder by accident; this is teaching material, so the sequences are explicit.
    private static let hamzaSeatFatha = "\u{0623}\u{064E}"   // أَ - hamza on alif with fatha
    private static let hamzaSeatKasra = "\u{0625}\u{0650}"   // إِ - hamza under alif with kasra
    private static let hamzaSeatDamma = "\u{0623}\u{064F}"   // أُ - hamza on alif with damma
    private static let bareHamzaFatha = "\u{0621}\u{064E}"   // ءَ - the standalone hamza with fatha
    private static let alif = "\u{0627}"
    private static let yaa = "\u{064A}"
    private static let waaw = "\u{0648}"
    private static let fatha = "\u{064E}"
    private static let kasra = "\u{0650}"
    private static let damma = "\u{064F}"

    /// One cell of a practice triplet: what is written, how it reads, and - on the shaddah cells only -
    /// the same syllable spelled out as the doubled letter a shaddah actually is.
    private struct Syllable {
        let latin: String
        let arabic: String
        var expandedLatin: String? = nil
        var expandedArabic: String? = nil
    }

    /// The long ending each shaddah row runs through: the harakah, the madd letter it is written with, and
    /// how the pair reads. Fatha + alif, kasra + yaa, damma + waaw - the order every table here uses.
    private static let longEndings: [(vowel: String, madd: String, latin: String)] = [
        (fatha, alif, "ā"),
        (kasra, yaa, "ī"),
        (damma, waaw, "ū")
    ]

    private var hamzaShortSyllables: [Syllable] {
        let s = letterData.sound
        let l = letterData.letter + sukoon
        return [
            Syllable(latin: "a" + s, arabic: Self.hamzaSeatFatha + l),
            Syllable(latin: "i" + s, arabic: Self.hamzaSeatKasra + l),
            Syllable(latin: "u" + s, arabic: Self.hamzaSeatDamma + l)
        ]
    }

    private var hamzaLongSyllablesBasic: [Syllable] {
        let s = letterData.sound
        let l = letterData.letter + sukoon
        return [
            Syllable(latin: "ā" + s, arabic: Self.bareHamzaFatha + Self.alif + l),
            Syllable(latin: "ī" + s, arabic: Self.hamzaSeatKasra + Self.yaa + l),
            Syllable(latin: "ū" + s, arabic: Self.hamzaSeatDamma + Self.waaw + l)
        ]
    }

    private var hamzaLongSyllables: [Syllable] {
        let s = letterData.sound
        let l = letterData.letter
        return [
            Syllable(latin: "a" + s + "ā", arabic: Self.hamzaSeatFatha + l + Self.fatha + Self.alif),
            Syllable(latin: "a" + s + "ī", arabic: Self.hamzaSeatFatha + l + Self.kasra + Self.yaa),
            Syllable(latin: "a" + s + "ū", arabic: Self.hamzaSeatFatha + l + Self.damma + Self.waaw)
        ]
    }

    /// One shaddah row: the hamza seat, then this letter doubled by a shaddah carrying each long ending.
    ///
    /// Collapsed, it is written the way a mushaf writes it - hamza, letter, shaddah, vowel, madd letter.
    /// Expanded, it is written the way it is READ, which is what the shaddah has meant all along: the
    /// letter with sukoon, then the same letter with the tashkeel. Same seat, same letter, same ending;
    /// only the shaddah is unpacked.
    private func shaddahTriplet(seat: String, seatLatin: String) -> [Syllable] {
        let s = letterData.sound
        let l = letterData.letter
        return Self.longEndings.map { ending in
            Syllable(
                latin: seatLatin + s + s + ending.latin,
                arabic: seat + l + arabicShaddahMark + ending.vowel + ending.madd,
                // The hyphen stands where the sukoon does: it marks where the first letter stops.
                expandedLatin: seatLatin + s + "-" + s + ending.latin,
                expandedArabic: shaddahWrittenOut(
                    prefix: seat,
                    letter: l,
                    vowel: ending.vowel,
                    suffix: ending.madd,
                    sukoon: sukoon
                )
            )
        }
    }

    private var rows: [[Syllable]] {
        [
            hamzaShortSyllables,
            hamzaLongSyllablesBasic,
            hamzaLongSyllables,
            shaddahTriplet(seat: Self.hamzaSeatFatha, seatLatin: "a"),
            shaddahTriplet(seat: Self.hamzaSeatKasra, seatLatin: "i"),
            shaddahTriplet(seat: Self.hamzaSeatDamma, seatLatin: "u")
        ]
    }

    /// The glyph lines of a cell. Fixed to their own height: a scale-to-fit line also shrinks to fit
    /// the HEIGHT it is offered, and the selected cell's taller stack made the list offer the row a
    /// height its glyph then shrank into (Abu, 2026-10-28: "with hamza ... shrinks it"). Width may
    /// still scale a long syllable down at the top slider steps.
    private func glyphLine(_ text: String) -> some View {
        Text(text)
            .font(
                useQuranicFontForLetter
                    ? appearance.islamArabicFont(base: WatchMetric.pick(28, watch: 24), relativeTo: .title)
                    : .title
            )
            .arabicFontDesign(custom: useQuranicFontForLetter && appearance.islamUsesCustomArabicFace)
            .arabicLetterTypeFloor(steps: letterSizeSteps)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, useQuranicFontForLetter ? 0 : 8)
    }

    /// A reading over (or under) a glyph, held to its own height for the same reason as `glyphLine`:
    /// the selected row's readings were shrinking with it.
    private func latinLine(_ text: String) -> some View {
        Text(text)
            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
            .foregroundColor(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// One row of three syllables, laid out exactly like `TashkeelRow` (the harakaat table above it):
    /// equal thirds, the reading over the glyph, and the selection's band reserved across the WHOLE row
    /// once any of its cells is selected, so selecting never moves or shrinks a neighbour. The shaddah
    /// rows' chevron rides in the selected cell's band beside play. It used to sit in a leading column
    /// "reserved" by an empty `Group` with a frame, which SwiftUI drops: the column only existed while
    /// the chevron did, and its arrival pushed the row's three cells sideways.
    private func practiceLine(_ syllables: [Syllable], index: Int) -> some View {
        let hasShaddah = syllables.contains { $0.expandedArabic != nil }
        let rowSelected = syllables.contains { selection.isSelected("hamza:" + $0.arabic) }
        // The page's switch writes every shaddah row out. A row's chevron choice SHOWS only while the
        // row is selected, so a deselected row falls back to the switch and is never stuck open with
        // no chevron to close it; the choice is remembered, so re-selecting restores it.
        let isExpanded = hasShaddah && (rowSelected ? (expandOverrides[index] ?? writeOutAll) : writeOutAll)

        return HStack(spacing: arabicPracticeColumnGap) {
            ForEach(syllables, id: \.latin) { syllable in
                // Keyed on the COLLAPSED spelling, so expanding a row never drops its selection.
                let id = "hamza:" + syllable.arabic
                let isSelected = selection.isSelected(id)

                VStack(spacing: WatchMetric.pick(4, watch: -2)) {
                    if !hideEnglish {
                        latinLine(syllable.latin)
                    }

                    // The chevron ADDS the written-out spelling beneath the shaddah form (user rule:
                    // the normal shaddah and its sukoon decomposition read together), instead of the
                    // old in-place swap that hid the very form the expansion explains.
                    glyphLine(syllable.arabic)
                        .opensBelow(isExpanded ? syllable.expandedArabic : nil, spacing: WatchMetric.pick(4, watch: -2), alignment: .center) { expandedArabic in
                            glyphLine(expandedArabic)

                            if !hideEnglish, let expandedLatin = syllable.expandedLatin {
                                latinLine(expandedLatin)
                            }
                        }

                    // The play button belongs to the selection alone - a tap anywhere else only selects.
                        #if os(iOS)
                        .opensBelow(rowSelected, spacing: 4, alignment: .center) {
                            HStack(spacing: 6) {
                                if hasShaddah {
                                    ShaddahExpandButton(isExpanded: isExpanded) {
                                        expandOverrides[index] = !isExpanded
                                    }
                                }

                                PracticeListenButton(text: syllable.arabic)
                            }
                            .frame(height: 28)
                            .opacity(isSelected ? 1 : 0)
                            .allowsHitTesting(isSelected)
                        }
                        #endif
                }
                // Equal thirds whatever a cell holds, so the wash fills the cell's whole slot.
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .arabicPracticeSelection(isSelected, cornerRadius: 10, hInset: arabicPracticeWashInset, vInset: WatchMetric.pick(-10, watch: -2))
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    RowGrowth.toggle { selection.toggle(id) }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(isSelected ? String(localized: "\(syllable.latin), selected") : syllable.latin)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 4)) {
            ForEach(rows.indices, id: \.self) { idx in
                #if os(iOS)
                if idx > 0 {
                    Divider().padding(.trailing, -100)
                }
                #endif

                practiceLine(rows[idx], index: idx)

                #if os(watchOS)
                if let syllable = rows[idx].first(where: { selection.isSelected("hamza:" + $0.arabic) }) {
                    WatchPracticeBand {
                        if syllable.expandedArabic != nil {
                            let isExpanded = expandOverrides[idx] ?? writeOutAll
                            ShaddahExpandButton(isExpanded: isExpanded) {
                                expandOverrides[idx] = !isExpanded
                            }
                        }

                        PracticeListenButton(text: syllable.arabic)
                    }
                }
                #endif
            }
        }
        .padding(.top, 6)
        // Flipping the page's switch sets every row afresh, the chevron choices included.
        .onChange(of: writeOutAll) { _ in expandOverrides = [:] }
    }
}

struct NonArabicVowelPracticeRow: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let letterData: LetterData
    let baseSound: String
    let useQuranicFontForLetter: Bool

    /// a → i → u, the order every other table on this screen uses (and the order the vowels are taught in). This
    /// row used to run a → u → i, which was the odd one out.
    private var syllables: [(latin: String, arabic: String, sound: ForeignSound?)] {
        let sounds = nonArabicLetterSounds[letterData.letter]?.vowels ?? []
        return [("a", "\u{064E}"), ("i", "\u{0650}"), ("u", "\u{064F}")].enumerated().map { index, vowel in
            (baseSound + vowel.0, letterData.letter + vowel.1, sounds.indices.contains(index) ? sounds[index] : nil)
        }
    }

    var body: some View {
        // Arabic reads right-to-left, so the syllable columns run right-to-left (first one on the right).
        HStack(spacing: arabicPracticeColumnGap) {
            ForEach(syllables, id: \.latin) { syllable in
                let id = "nonArabic:" + syllable.arabic
                let isSelected = selection.isSelected(id)

                VStack(spacing: 4) {
                    if !settings.hideEnglishInArabicLetters {
                        Text(marked: syllable.latin)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Text(syllable.arabic)
                        .font(
                            useQuranicFontForLetter
                                ? settings.scalableIslamArabicFont(base: 28, relativeTo: .title)
                                : .title
                        )
                        .arabicFontDesign(custom: useQuranicFontForLetter && settings.islamUsesCustomArabicFace)
                        .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, useQuranicFontForLetter ? 0 : 8)
                        // Tapping selects; only the selected syllable carries (and answers to) a play button.
                        .opensBelow(isSelected, spacing: 4, alignment: .center) { PracticeListenButton(text: syllable.arabic, foreign: syllable.sound) }
                }
                .contentShape(Rectangle())
                .arabicPracticeSelection(isSelected, cornerRadius: 10, hInset: arabicPracticeWashInset, vInset: WatchMetric.pick(-10, watch: -2))
                .onTapGesture {
                    settings.hapticFeedback()
                    RowGrowth.toggle { selection.toggle(id) }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(isSelected ? String(localized: "\(syllable.latin), selected") : syllable.latin)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// The gap between a practice table's three columns, and how far a selected cell's wash reaches into it.
private let arabicPracticeColumnGap: CGFloat = WatchMetric.pick(20, watch: 4)
private let arabicPracticeWashInset: CGFloat = WatchMetric.pick(-10, watch: 0)

#if os(watchOS)
/// What a selected practice cell can do, on one line under its row. The phone puts the buttons in the
/// cell itself; a third of a watch face is narrower than two of them.
private struct WatchPracticeBand<Actions: View>: View {
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(spacing: 14) { actions() }
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
    }
}
#endif

/// One worked example: the Arabic large on the trailing side in the app's Arabic font settings, the
/// transliteration and a one-line English note leading - the shaddah detail rows' shape, shared by the
/// taa marbuuTah teaching sections and the Basic Grammar screen. Tap to SELECT the row - the play button
/// appears on the selection alone - and the English obeys the same Hide English flag every other practice
/// table does.
struct ArabicExampleRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): this row observes nothing, so the parent hands
    /// it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let arabic: String
    let transliteration: String
    let note: String
    /// A face to draw the Arabic in whatever the reader's setting: the Baa on Haa page hands its
    /// Quran words the mushaf's own Uthmani face, because the stack is what they demonstrate and
    /// Kufi and the system face write the pair side by side (2026-09-22).
    var fontName: String? = nil
    /// One of the alphabet's letters to tint in the accent where it first occurs in `arabic`, so a
    /// letter page's SEE IT IN WORDS rows show WHERE the letter sits in the word. The tint is a
    /// colour run inside one attributed string, so the joining is untouched.
    var highlightLetter: String? = nil
    /// Which occurrence of `highlightLetter` to tint, as a letter index into the word (a yaa or waaw
    /// can appear twice, once in each of its roles). Nil tints the first.
    var highlightIndex: Int? = nil
    /// The words already in the reader's tajweed colors (`TajweedRuleExampleRow`), drawn instead of
    /// `arabic` once the paint lands.
    var painted: AttributedString? = nil
    /// Where the words are quoted from, when they are the Quran's: the reciter says them.
    var recited: RecitedPlace? = nil
    /// A word of another language, with a letter Arabic does not have: the system's face draws it, the only one with
    /// the letter, and a voice of a language that has the sound says it.
    var foreign: ForeignSound? = nil

    private var useQuranicFont: Bool { useFontArabic && foreign == nil }

    private var arabicText: Text {
        if let painted { return Text(painted) }
        if let highlightLetter,
           let range = ArabicLetterMatch.range(of: highlightLetter, in: arabic, letterIndex: highlightIndex) {
            var attributed = AttributedString(arabic)
            if let start = AttributedString.Index(range.lowerBound, within: attributed),
               let end = AttributedString.Index(range.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = appearance.accent
                return Text(attributed)
            }
        }
        return Text.islamText(arabic, highlightAllah: appearance.highlightAllahIslam)
    }

    #if os(watchOS)
    /// The word on a line of its own, its button beside it once selected, and the English under it at the
    /// row's full width: side by side, each had half a watch face.
    private func row(isSelected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 6) {
                arabicText
                    .font(fontName.map { Font.arabic($0, size: 20, relativeTo: .title3) }
                          ?? (useQuranicFont ? appearance.islamArabicFont(base: 20, relativeTo: .title3) : .title3))
                    .arabicFontDesign(custom: fontName != nil || (useQuranicFont && appearance.islamUsesCustomArabicFace))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .opensBeside(isSelected, spacing: 6) { PracticeListenButton(text: arabic, recited: recited, foreign: foreign) }

            if !hideEnglish {
                Text(transliteration)
                    .font(.caption2.weight(.semibold))

                Text.islamText(note, highlightAllah: appearance.highlightAllahIslam)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    #else
    private func row(isSelected: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if !hideEnglish {
                VStack(alignment: .leading, spacing: 2) {
                    Text(transliteration)
                        .font(.subheadline.weight(.semibold))

                    // Islam Settings' Highlight Allah, off the appearance snapshot this row already
                    // reads (so it needs no captured field of its own).
                    Text.islamText(note, highlightAllah: appearance.highlightAllahIslam)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            arabicText
                .font(fontName.map { Font.arabic($0, size: 24, relativeTo: .title2) }
                      ?? (useQuranicFont ? appearance.islamArabicFont(base: 24, relativeTo: .title2) : .title2))
                .arabicFontDesign(custom: fontName != nil || (useQuranicFont && appearance.islamUsesCustomArabicFace))
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
        }
        .opensBeside(isSelected, spacing: 12) { PracticeListenButton(text: arabic, recited: recited, foreign: foreign) }
    }
    #endif

    var body: some View {
        let id = "example:" + arabic
        let isSelected = selection.isSelected(id)

        return row(isSelected: isSelected)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected
            ? String(localized: "\(transliteration), \(note), selected")
            : String(localized: "\(transliteration), \(note)"))
    }
}

struct ArabicLetterRow: View, Equatable {

    /// The size the row reads at before the slider's floor: the badge grows from it with the letter.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let sizeIndex: Int
    let letterData: LetterData
    let isFavorite: Bool
    let accentColor: AccentColor
    /// The `.custom` accent resolves `.color` through this hex, so an edit to it must fail `==` -
    /// comparing only the enum case left rows on the old tint (the `ReciterRow` fix, applied here).
    let customAccentHex: String
    let useFontArabic: Bool
    let fontArabic: String
    let searchQuery: String
    /// "Scroll To Letter": clears the search and scrolls the alphabet to this letter's own row. Set
    /// only on search-result rows; excluded from `==` (a closure - the row's content decides a redraw).
    let onScrollTo: (() -> Void)?

    init(
        letterData: LetterData,
        isFavorite: Bool? = nil,
        accentColor: AccentColor = Settings.shared.accentColor,
        useFontArabic: Bool = Settings.shared.useFontArabic,
        fontArabic: String = Settings.shared.nonQuranArabicFontName,
        searchQuery: String = "",
        onScrollTo: (() -> Void)? = nil
    ) {
        self.onScrollTo = onScrollTo
        self.letterData = letterData
        self.isFavorite = isFavorite ?? Settings.shared.isLetterFavorite(letterData: letterData)
        self.accentColor = accentColor
        self.customAccentHex = Settings.shared.customAccentColorHex
        self.useFontArabic = useFontArabic
        self.fontArabic = fontArabic
        self.searchQuery = searchQuery
        // Snapshotted so `==` sees the size slider: the body applies it as `arabicLetterTypeFloor(steps:)`,
        // and an Equatable view must not ignore state that changes its rendering.
        self.sizeIndex = Settings.shared.arabicLetterSizeIndex
    }

    /// The three Arabic `Text`s below all render in a bundled face under exactly this condition, so it is also the
    /// condition for opting them out of the app-wide rounded design.
    private var usesCustomArabicFace: Bool {
        useFontArabic && !letterData.isNonArabicScriptLetter && fontArabic != Settings.systemArabicFontName
    }

    var body: some View {
        // A letter can also match on its hidden `name` / weight keywords / rule, so only guarantee a
        // highlight on a displayed field (transliteration or the letter glyph) when that field itself
        // contains the query - otherwise leave it un-highlighted rather than force-color an unrelated field.
        let query = searchQuery.foldedForLatinSearch
        let matchedTransliteration = !query.isEmpty
            && letterData.transliteration.foldedForLatinSearch.containsAny(of: LatinSpelling.alternatives(of: query))
        let matchedLetter = !query.isEmpty && letterData.letter.contains(searchQuery.trimmingCharacters(in: .whitespaces))
        return NavigationLink(destination: LazyDestination { ArabicLetterView(letterData: letterData) }) {
            // The row carries what the grid tile carries - the letter, its Arabic name, its transliteration and
            // its three joined forms - instead of a transliteration marooned at one edge and a glyph at the
            // other. The letter leads in the glass badge the Quran and 99 Names rows put their NUMBER in; here
            // there is no number, so the letter itself takes that place - clear when it's an ordinary letter,
            // tinted in the accent when it's a favorite, so favorites are visible while scrolling.
            HStack(spacing: 12) {
                HighlightedSnippet(
                    // The badge is a GLYPH slot: laam alif's full "ل ا - لا" spelling doesn't fit a
                    // 42pt pill at any legible scale (user report: it gets cut off), so the badge shows
                    // the ligature itself and the composite stays in the title and the detail page.
                    source: letterData.letter.components(separatedBy: " - ").last ?? letterData.letter,
                    term: searchQuery,
                    font: (useFontArabic && !letterData.isNonArabicScriptLetter)
                        ? Font.arabic(fontArabic, size: 24, relativeTo: .title2)
                        : .title2,
                    accent: accentColor.color,
                    fg: accentColor.color,
                    guaranteeMatch: matchedLetter
                )
                .arabicFontDesign(custom: usesCustomArabicFace)
                .arabicLetterTypeFloor(steps: sizeIndex)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // The badge grows with the letter: at a fixed 42 by 38 the letter was squeezed back to the
                // same size at every slider position (Abu, 2026-12-20).
                .arabicLetterBadgeFrame(steps: sizeIndex, base: dynamicTypeSize)
                .contentSurface(
                    clear: !isFavorite,
                    rectangle: true,
                    useColor: isFavorite ? 0.25 : nil,
                    customTint: isFavorite ? accentColor.color : nil,
                    inRow: true
                )
                // Tapping the badge favorites the letter, the way tapping the Quran's glass number pill bookmarks
                // an ayah. It has to outrank the row's own tap, or the NavigationLink swallows it and pushes the
                // letter instead; the rest of the row still navigates.
                .contentShape(Rectangle())
                .highPriorityGesture(
                    TapGesture().onEnded {
                        Settings.shared.hapticFeedback()
                        Settings.shared.toggleLetterFavoriteOrConfirm(letterData: letterData)
                    }
                )
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(isFavorite ? String(localized: "Unfavorite \(letterData.transliteration)")
                                               : String(localized: "Favorite \(letterData.transliteration)"))

                VStack(alignment: .leading, spacing: 1) {
                    Text(letterData.name)
                        .font(
                            (useFontArabic && !letterData.isNonArabicScriptLetter)
                                ? Font.arabic(fontArabic, size: 16, relativeTo: .subheadline)
                                : .subheadline
                        )
                        .arabicFontDesign(custom: usesCustomArabicFace)
                        .arabicLetterTypeFloor(steps: sizeIndex)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    HighlightedSnippet(
                        source: letterData.transliteration,
                        term: searchQuery,
                        font: .caption,
                        accent: accentColor.color,
                        fg: .secondary,
                        guaranteeMatch: matchedTransliteration
                    )
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                // `forms` is [final, medial, initial]; reversed so this RTL-rendered text puts the initial form
                // on the right, matching the detail view.
                Text(letterData.writtenForms.reversed().joined(separator: "\u{2002}"))
                    .font(
                        (useFontArabic && !letterData.isNonArabicScriptLetter)
                            ? Font.arabic(fontArabic, size: 13, relativeTo: .caption)
                            : .caption
                    )
                    .arabicFontDesign(custom: usesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: sizeIndex)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.vertical, 2)
        }
        #if os(iOS)
        .swipeActions(edge: .leading) {
            // On a search result: clears the search, scrolls to the letter's own row.
            if let onScrollTo { ScrollDownButton(action: onScrollTo) }
            favButton()
        }
        .swipeActions(edge: .trailing) { favButton() }
        // The grid tile offers these same items through `gridTileMenu` (press and hold); the tile's
        // corner star stays as the one-tap favorite.
        .contextMenu {
            arabicLetterContextItems(letterData, isFavorite: isFavorite)

            if let onScrollTo {
                Divider()

                Button {
                    Settings.shared.hapticFeedback()
                    onScrollTo()
                } label: {
                    Label("Scroll To Letter", systemImage: "arrow.down.circle")
                }
            }
        }
        #endif
    }

    @ViewBuilder
    private func favButton() -> some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) {
                Settings.shared.toggleLetterFavoriteOrConfirm(letterData: letterData)
            }
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
        }
        .tint(accentColor.color)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.letterData == rhs.letterData &&
        lhs.isFavorite == rhs.isFavorite &&
        lhs.accentColor == rhs.accentColor &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.useFontArabic == rhs.useFontArabic &&
        lhs.fontArabic == rhs.fontArabic &&
        lhs.searchQuery == rhs.searchQuery &&
        lhs.sizeIndex == rhs.sizeIndex
    }
}

/// The Western digit in a badge on the left, the Arabic name and its transliteration in the middle, the Arabic
/// numeral large on the right - the same left-to-right reading order as a letter row, instead of the three
/// loose columns it used to be.
struct ArabicNumberRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): this row observes nothing, so the parent hands
    /// it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var useFontArabic: Bool = Settings.shared.useFontArabic
    let numberData: (number: String, name: String, transliteration: String, englishNumber: String)

    /// The Hafs face draws Arabic-Indic digits as the mushaf's ornamental ayah medallions, a numeral
    /// the size of a dot inside a ring, so under that face the numeral alone is set in the system
    /// face; the name beside it keeps the reader's hand (2026-09-27).
    private var numeralUsesArabicFace: Bool { useFontArabic && !appearance.islamArabicFontName.hasPrefix(Settings.hafsFontNamePrefix) }

    var body: some View {
        HStack(spacing: 12) {
            Text(numberData.englishNumber)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundColor(.secondary)
                .frame(minWidth: 26)
                .padding(.vertical, 3)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(appearance.accent.opacity(0.12))
                )
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            VStack(alignment: .leading, spacing: 1) {
                Text(numberData.name)
                    .font(
                        useFontArabic
                            ? appearance.islamArabicFont(base: 17, relativeTo: .subheadline)
                            : .subheadline
                    )
                    .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: letterSizeSteps)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                // The reading wraps at a large text size rather than shrinking (Abu, 2026-12-10).
                Text(numberData.transliteration)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .wrapOnPhone(watchScale: 0.6)
            }

            Spacer(minLength: 4)

            Text(numberData.number)
                .font(
                    numeralUsesArabicFace
                        ? appearance.islamArabicFont(base: 26, relativeTo: .title2)
                        : .title2
                )
                .arabicFontDesign(custom: numeralUsesArabicFace && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        // Negative: the Arabic numeral's line box is taller than the glyph (the Quranic faces leave room for
        // tashkeel above it), so the row already carries more height than it looks like it does.
        .padding(.vertical, -2)
        #if os(iOS)
        // Tapping a number blows it up full screen, exactly like a letter or a name.
        .contentShape(Rectangle())
        .onTapGesture {
            Settings.shared.hapticFeedback()
            FocusOverlayPresenter.shared.present(.number(numberData))
        }
        // The grid tile offers these same items through `gridTileMenu` (press and hold).
        .contextMenu { arabicNumberContextItems(numberData) }
        #endif
    }
}

#if os(iOS)
/// The number as a tile, mirroring `ArabicLetterGridTile` so the grid mode covers the whole screen and not
/// just the letters. Press-and-hold opens the same menu the row carries - see `gridTileMenu` for why this
/// is a `Menu` with a `primaryAction` rather than a `contextMenu`.
struct ArabicNumberGridTile: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): this row observes nothing, so the parent hands
    /// it every Settings field its body reads and rebuilds it when one changes.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var useFontArabic: Bool = Settings.shared.useFontArabic
    let numberData: (number: String, name: String, transliteration: String, englishNumber: String)

    /// See `ArabicNumberRow.numeralUsesArabicFace`: no ayah medallions for a numeral.
    private var numeralUsesArabicFace: Bool { useFontArabic && !appearance.islamArabicFontName.hasPrefix(Settings.hafsFontNamePrefix) }

    var body: some View {
        GridTileMenu {
            Settings.shared.hapticFeedback()
            FocusOverlayPresenter.shared.present(.number(numberData))
        } menu: {
            arabicNumberContextItems(numberData)
        } label: {
            VStack(spacing: 3) {
                // Fixed box for the same reason as the letter tiles: the Arabic face's line box is much taller
                // than the glyph, and the difference is dead space.
                Text(numberData.number)
                    .font(
                        numeralUsesArabicFace
                            ? appearance.islamArabicFont(base: 30, relativeTo: .title)
                            : .title
                    )
                    .arabicFontDesign(custom: numeralUsesArabicFace && appearance.islamUsesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: letterSizeSteps)
                    .foregroundColor(appearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: 34)
                    .fixedSize(horizontal: false, vertical: true)

                Text(numberData.englishNumber)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundColor(.primary)

                // The letter tiles' floor, for the same reason: "thamaaniyah" at a large text size.
                Text(numberData.transliteration)
                    .font(.caption2)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
            }
            // As tall as its row: a name that shrinks to fit is shorter than its neighbours'.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .contentSurface(clear: true, rectangle: true, inRow: true)
        }
    }
}
#endif

/// One of the mushaf's printed stop and pause signs: the sign as the Hafs print draws it, its name, and
/// what it asks of the reciter (`meaning`; 2026-11-01, the reader Legend's Signs page and a tapped tile
/// show it). `all` is the one catalogue every signs grid and the Legend draw from. Since 2026-11-17 it
/// also carries what the Legend's tiles and cards show: the gist, the Arabic name and a place in the
/// Hafs text where the sign is printed.
struct StopSignInfo: Identifiable {
    /// The same in every language (the title is translated): the Legend's open card goes by it.
    let key: String
    let title: String
    let symbol: String
    var meaning: String = ""
    /// What it asks in a few words, under the title on the Legend's tile.
    var gist: String = ""
    /// Its name in Arabic and that name's transliteration, on the Legend's card.
    var arabicName: String? = nil
    var transliteration: String? = nil
    /// The sign's scalars as the Hafs text writes it (the small high marks, ۞, ۩): the example paints
    /// the word that carries one. U+06D9 (لا) and U+06DD (۝) never occur in the app's Hafs text; their
    /// examples add the sign to the cut words (`Example.addsMark`, `Example.endsWithNumber`).
    var marks: Set<UInt32> = []
    /// How many times the app's Hafs text prints it (`StopSignTests` counts them); a pair of triplets is
    /// one time, and the small seen counts only where it is a pause.
    var count: Int = 0
    /// Every ayah it stands in, for a sign printed fewer than five times.
    var places: [Place] = []
    /// What else the same mark says, where it has a second use.
    var also: String? = nil
    /// Why its count is zero, for a sign the app's text prints nowhere: said on its card, under what it asks
    /// (Abu, 2026-12-29: "Why is laa stoping sign not have how many times it is in the Quran").
    var absence: String? = nil
    /// Where the Hafs mushaf prints it. Every sign has one since 2026-11-18 (Abu: "give examples for each").
    var example: Example? = nil
    /// More places, so the sign is seen in more than one sentence (Abu, 2026-12-22: "give multiple examples");
    /// for a sign printed fewer than five times, the rest of them.
    var more: [Example] = []
    var examples: [Example] { [example].compactMap { $0 } + more }

    struct Place: Hashable {
        let surah: Int
        let ayah: Int
    }

    /// A place the sign is printed. The WORDS are always cut by token from the app's own Hafs text
    /// (never typed here); only a sign that text does not carry is added to them.
    struct Example: Identifiable {
        let surah: Int
        let ayah: Int
        var id: String { "\(surah):\(ayah)" }
        /// Token indices in the ayah's Hafs text (`WordTokens`).
        let words: ClosedRange<Int>
        /// Why the sign sits there, when that is the lesson.
        var note: String? = nil
        /// A sign the app's text does not print, set on this token of the ayah, where the prints that
        /// use the sign set it. For لا (U+06D9), which the text has nowhere; the note says so.
        var addsMark: (word: Int, scalar: UInt32)? = nil
        /// Ends the words with the ayah's number, which the Quran face draws as the end-of-ayah ring
        /// (the text has no U+06DD: the readers draw the ring from the number too).
        var endsWithNumber = false
    }

    var id: String { key }

    /// From "stop" to "read on", then the pauses, then the marks that are not stops at all. The three
    /// middle examples are all from Ayat al-Kursi, the ayah most people know by heart.
    static let all: [StopSignInfo] = [
        StopSignInfo(key: "mandatory", title: String(localized: "Mandatory Stop"), symbol: "مـ",
                     meaning: String(localized: "Stop here. Joining this word to the next would change or confuse the meaning."),
                     gist: String(localized: "Stop here"),
                     arabicName: "الوَقفُ اللَّازِم", transliteration: "Waqf Lāzim", marks: [0x06D8], count: 21,
                     example: Example(surah: 36, ayah: 76, words: 0...4,
                                      note: String(localized: "Read on without stopping, and “Indeed, We know” would sound like part of what they say.")),
                     more: [Example(surah: 6, ayah: 36, words: 1...6,
                                    note: String(localized: "“Only those who hear respond.” Read on without stopping, and the dead would seem to respond with them."))]),
        StopSignInfo(key: "preferred", title: String(localized: "Preferred Stop"), symbol: "قلى",
                     meaning: String(localized: "Stopping is better than continuing, though both are allowed."),
                     gist: String(localized: "Better to stop"),
                     arabicName: "الوَقفُ أَولَى", transliteration: "Al-Waqf Awlā", marks: [0x06D7], count: 511,
                     example: Example(surah: 2, ayah: 255, words: 16...22),
                     more: [Example(surah: 2, ayah: 276, words: 0...5)]),
        StopSignInfo(key: "permissible", title: String(localized: "Permissible Stop"), symbol: "ج",
                     meaning: String(localized: "Stop or continue as you like; both are equally fine."),
                     gist: String(localized: "Stop or read on"),
                     arabicName: "الوَقفُ الجَائِز", transliteration: "Waqf Jāʾiz", marks: [0x06DA], count: 2_083,
                     example: Example(surah: 2, ayah: 255, words: 5...9),
                     more: [Example(surah: 2, ayah: 45, words: 0...3)]),
        StopSignInfo(key: "preferContinue", title: String(localized: "Prefer Continue"), symbol: "صلى",
                     meaning: String(localized: "Continuing is better than stopping, though stopping is allowed."),
                     gist: String(localized: "Better to read on"),
                     arabicName: "الوَصلُ أَولَى", transliteration: "Al-Waṣl Awlā", marks: [0x06D6], count: 1_651,
                     example: Example(surah: 2, ayah: 255, words: 26...33),
                     more: [Example(surah: 2, ayah: 5, words: 0...5)]),
        StopSignInfo(key: "mustContinue", title: String(localized: "Must Continue"), symbol: "لا",
                     meaning: String(localized: "Do not stop here. If you run out of breath, go back a word or two and join the words again."),
                     gist: String(localized: "Do not stop here"),
                     arabicName: "الوَقفُ المَمنُوع", transliteration: "Waqf Mamnūʿ", marks: [0x06D9],
                     absence: String(localized: "It has no count because the Madinah mushaf, whose text this app shows, no longer prints the لا sign. Its older print and many other mushafs do."),
                     // The place the Madinah mushaf's own guide to its signs gives for لا.
                     example: Example(surah: 16, ayah: 32, words: 0...6,
                                      note: String(localized: "The angels take them while saying “Peace be upon you”, so the reciter reads on. The sign is shown here where the prints that use it set it."),
                                      addsMark: (word: 3, scalar: 0x06D9))),
        StopSignInfo(key: "stopAtOne", title: String(localized: "Stop at One"), symbol: "∴ ∴",
                     meaning: String(localized: "Two triplets close together: stop at one of them or the other, never at both. You may also read on through both without stopping."),
                     gist: String(localized: "One or neither"),
                     arabicName: "تَعَانُقُ الوَقف", transliteration: "Taʿānuq al-Waqf", marks: [0x06DB],
                     count: 3, places: [Place(surah: 2, ayah: 2), Place(surah: 5, ayah: 26), Place(surah: 5, ayah: 41)],
                     example: Example(surah: 2, ayah: 2, words: 0...6,
                                      note: String(localized: "Stop after rayb or after feeh, never at both. Either way the meaning is whole: “no doubt; in it is guidance”, or “no doubt in it; a guidance for those conscious of Allah”.")),
                     more: [Example(surah: 5, ayah: 26, words: 0...6), Example(surah: 5, ayah: 41, words: 14...20)]),
        StopSignInfo(key: "shortPause", title: String(localized: "Short Pause"), symbol: "س",
                     meaning: String(localized: "Hold the sound for a moment without taking a breath, then continue. Hafs has four: 18:1, 36:52, 75:27 and 83:14."),
                     gist: String(localized: "Pause, no breath"),
                     arabicName: "السَّكت", transliteration: "Sakt", marks: [0x06DC],
                     count: 4, places: [Place(surah: 18, ayah: 1), Place(surah: 36, ayah: 52), Place(surah: 75, ayah: 27), Place(surah: 83, ayah: 14)],
                     also: String(localized: "At the end of 69:28 the same small س means pause or merge, either one. Over a ص it is not a pause: in 2:245 and 7:69 the ص is read as a س, and in 52:37 it may be read either way."),
                     example: Example(surah: 75, ayah: 27, words: 0...2,
                                      note: String(localized: "Without the pause the noon would merge into the raa, and man raaq would run together as one word.")),
                     more: [Example(surah: 18, ayah: 1, words: 7...10), Example(surah: 36, ayah: 52, words: 2...6),
                            Example(surah: 83, ayah: 14, words: 0...4)]),
        StopSignInfo(key: "ayahEnd", title: String(localized: "Ayah End"), symbol: "۝",
                     meaning: String(localized: "The number closes the ayah. Stopping here is always allowed, and the Prophet ﷺ recited ayah by ayah."),
                     gist: String(localized: "Fine to stop"),
                     // The Quran face draws an Arabic-Indic number as the ring, so the digits are its marks too.
                     arabicName: "رَأسُ الآيَة", transliteration: "Raʾs al-Āyah", marks: Set([UInt32(0x06DD)] + Array(UInt32(0x0660)...UInt32(0x0669))),
                     count: 6_236,
                     example: Example(surah: 112, ayah: 1, words: 0...3,
                                      note: String(localized: "The ring holds the number of the ayah it closes."),
                                      endsWithNumber: true),
                     more: [Example(surah: 112, ayah: 2, words: 0...1, endsWithNumber: true)]),
        StopSignInfo(key: "sujood", title: String(localized: "Make Sujood"), symbol: "۩",
                     meaning: String(localized: "A prostration of recitation is recommended here, for the reciter and anyone listening: stop, prostrate once, then carry on."),
                     gist: String(localized: "Prostrate once"),
                     arabicName: "سَجدَةُ التِّلَاوَة", transliteration: "Sajdat at-Tilāwah", marks: [0x06E9], count: 15,
                     example: Example(surah: 96, ayah: 19, words: 0...4),
                     more: [Example(surah: 53, ayah: 62, words: 0...2)]),
        StopSignInfo(key: "hizb", title: String(localized: "Hizb Marker"), symbol: "۞",
                     meaning: String(localized: "Marks a quarter of a hizb (half a juz). A place marker for memorizing and reviewing, not a stop sign."),
                     gist: String(localized: "Not a stop"),
                     arabicName: "رُبعُ الحِزب", transliteration: "Rubʿ al-Ḥizb", marks: [0x06DE], count: 199,
                     example: Example(surah: 2, ayah: 142, words: 0...4,
                                      note: String(localized: "The second juz begins here.")),
                     more: [Example(surah: 15, ayah: 49, words: 0...6)])
    ]
}

struct StopInfoRow: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let symbol: String
    let color: Color
    /// What the sign asks of the reciter. With one, a tap opens the tile to it and a second tap closes it
    /// again (Abu, 2026-11-01: "stopping signs, when I click on it").
    var meaning: String? = nil

    @State private var showsMeaning = false

    var body: some View {
        if let meaning {
            Button {
                Settings.shared.hapticFeedback()
                RowGrowth.toggle { showsMeaning.toggle() }
            } label: {
                tile(meaning: meaning, isOpen: showsMeaning)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(showsMeaning ? "Hides what the sign means" : "Shows what the sign means")
        } else {
            tile(meaning: nil, isOpen: false)
        }
    }

    private func tile(meaning: String?, isOpen: Bool) -> some View {
        Group {
            HStack(spacing: WatchMetric.pick(10, watch: 7)) {
                // These are mushaf glyphs (۩ ۞ قلى ج صلى ...), not UI text - they belong in the Quranic face, and
                // read wrong in SF Rounded.
                Text(symbol)
                    .font(
                        appearance.islamUsesCustomArabicFace
                            ? Font.arabic(appearance.islamArabicFontName, size: WatchMetric.pick(20, watch: 15), relativeTo: .headline)
                            : .headline.weight(.semibold)
                    )
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundStyle(color)
                    // The watch's chip is narrower than صلى: it drew "..." for the sign.
                    .lineLimit(1)
                    .minimumScaleFactor(WatchMetric.pick(1, watch: 0.4))
                    .frame(width: WatchMetric.pick(42, watch: 26), height: WatchMetric.pick(42, watch: 26))
                    .background(color.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: WatchMetric.pick(12, watch: 7), style: .continuous))

                Text(title)
                    .font(WatchMetric.pick(Font.caption.weight(.medium), watch: Font.caption2))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                if meaning != nil {
                    Image(systemName: "chevron.down")
                        .font(WatchMetric.pick(Font.caption2.weight(.semibold), watch: Font.system(size: 10, weight: .semibold)))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
            }
            .opensBelow(isOpen, spacing: WatchMetric.pick(8, watch: 4)) {
                Text(meaning ?? "")
                    .font(WatchMetric.pick(Font.caption2, watch: Font.footnote))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        #if os(iOS)
        .padding(10)
        // As tall as its row, so a tile opened to its meaning leaves no shorter one beside it.
        .frame(maxWidth: .infinity, minHeight: 62, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        #endif
    }
}

/// The mushaf's signs wherever a page teaches them: the Arabic Alphabet's QURAN SIGNS, the tajweed
/// guide, the waqf lesson and article.
///
/// On the phone they are the reader Legend's Signs page (Abu, 2026-11-30: "Make Quran signs in Arabic
/// alphabet look like stop signs in Quran the exact same"): its two groups, its tiles with the sign
/// large in the Quran face over its name and gist, and its card on a tap (`QuranSignsGrid`). Then,
/// on its own row, the Legend's door to the waqf lesson, where the page is not that lesson already.
/// They used to be small chips that opened in place, with an outside "View More" link.
struct QuranSignsSectionContent: View {
    let accentColor: Color
    /// The door to the waqf lesson under the tiles; off on the lesson and the article themselves.
    var includeLearnMoreLink: Bool = true

    #if os(iOS)
    var body: some View {
        // Two rows in a List: the link never shares a row with the tiles' buttons.
        QuranSignsGrid(accent: accentColor)

        if includeLearnMoreLink {
            QuranSignsLearnLink(accent: accentColor)
        }
    }
    #else
    /// A row a sign, opening in place to what it asks of the reciter. Two tiles across left no room for a
    /// sign's name beside its glyph and its chevron.
    var body: some View {
        ForEach(StopSignInfo.all) { sign in
            StopInfoRow(title: sign.title, symbol: sign.symbol, color: accentColor, meaning: sign.meaning)
        }
    }
    #endif
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: true) {
        ArabicView()
    }
}

#if os(iOS)
/// The long-press menu for a single letter, used by `ArabicLetterRow`. A free function rather than a method so
/// the number row beside it can follow the same shape without inheriting the row's state.
///
/// Shared by `ArabicLetterRow` and, through `gridTileMenu`, by `ArabicLetterGridTile`: one menu, both modes.
@ViewBuilder
func arabicLetterContextItems(_ letterData: LetterData, isFavorite: Bool) -> some View {
    let settings = Settings.shared

    MenuRow(String(localized: "Letter Actions")) {
        MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star", isOn: isFavorite) {
            withAnimation(.easeInOut) { settings.toggleLetterFavoriteOrConfirm(letterData: letterData) }
        }
        // The Share Letter sheet: the card, the text or the link to the letter's page (ShareLetter.swift).
        MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
            LetterSharePresenter.shared.present(letterData)
        }
        MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right") {
            FocusOverlayPresenter.shared.present(.letter(letterData))
        }
    }

    // The four copies, two to a row so each keeps its whole name (one Copy submenu until 2026-12-22).
    MenuRow {
        MenuRowButton(String(localized: "Copy Letter"), systemImage: "character.ar", columns: 2) {
            AppClipboard.copy(letterData.letter)
        }
        MenuRowButton(String(localized: "Copy Arabic Name"), systemImage: "doc.on.doc", columns: 2) {
            AppClipboard.copy(letterData.name)
        }
    }
    MenuRow {
        MenuRowButton(String(localized: "Copy Transliteration"), systemImage: "character.textbox", columns: 2) {
            AppClipboard.copy(letterData.transliteration)
        }
        // `forms` is [final, medial, initial]; reversed so the copied text reads initial-first, the way the
        // row and the detail screen show them.
        MenuRowButton(String(localized: "Copy Forms"), systemImage: "textformat.size.ar", columns: 2) {
            AppClipboard.copy(letterData.writtenForms.reversed().joined(separator: " "))
        }
    }
}

/// The same menu for an Arabic numeral, so the numbers in the alphabet's list answer to a long press like the
/// letters above them do. Numbers have no favorite state, so it's fullscreen / share / copy only.
@ViewBuilder
func arabicNumberContextItems(
    _ numberData: (number: String, name: String, transliteration: String, englishNumber: String)
) -> some View {
    let settings = Settings.shared

    MenuRow(String(localized: "Number Actions")) {
        MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up", columns: 2) {
            AppLinkShare.share(FocusItem.number(numberData).pageShare)
        }
        MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right", columns: 2) {
            FocusOverlayPresenter.shared.present(.number(numberData))
        }
    }

    // The three copies in one row, as the letters' menu has its four in two.
    MenuRow {
        MenuRowButton(String(localized: "Copy Numeral"), systemImage: "number") { AppClipboard.copy(numberData.number) }
        MenuRowButton(String(localized: "Copy Arabic Name"), systemImage: "doc.on.doc") { AppClipboard.copy(numberData.name) }
        MenuRowButton(String(localized: "Copy Transliteration"), systemImage: "character.textbox") {
            AppClipboard.copy(numberData.transliteration)
        }
    }
}

/// A letter as a tile, mirroring `NameGridTile` on the 99 Names screen. Tapping opens the letter's detail -
/// the same primary action the list row has.
struct ArabicLetterGridTile: View, Equatable {

    let letterData: LetterData
    let isFavorite: Bool
    let accentColor: AccentColor
    let useFontArabic: Bool
    let fontArabic: String
    /// Snapshot of the size slider, folded into `==` because the body scales with it.
    var sizeIndex: Int = Settings.shared.arabicLetterSizeIndex
    /// The `.custom` accent resolves `.color` through this hex, so an edit to it must fail `==` -
    /// comparing only the enum case left tiles on the old tint (the `ReciterRow` fix, applied here).
    var customAccentHex: String = Settings.shared.customAccentColorHex

    /// `onTap` is deliberately not compared (closures cannot be) - it is stable per call site, and every
    /// input that changes what the tile DRAWS is compared, so skipping the body on equality is safe.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.letterData == rhs.letterData &&
        lhs.isFavorite == rhs.isFavorite &&
        lhs.accentColor == rhs.accentColor &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.useFontArabic == rhs.useFontArabic &&
        lhs.fontArabic == rhs.fontArabic &&
        lhs.sizeIndex == rhs.sizeIndex
    }

    /// Letters from other scripts (پ, چ, ژ) aren't in the Quranic font, so they fall back to the system one.
    private var glyphFont: Font {
        useFontArabic && !letterData.isNonArabicScriptLetter
            ? Font.arabic(fontArabic, size: 30, relativeTo: .title)
            : .title
    }

    /// Whether `glyphFont` (and the forms line below it) resolve to a bundled face, and so must opt out of the
    /// app-wide rounded design.
    private var usesCustomArabicFace: Bool {
        useFontArabic && !letterData.isNonArabicScriptLetter && fontArabic != Settings.systemArabicFontName
    }

    /// The tile reports the tap instead of carrying its own `NavigationLink`. A per-tile link - even a hidden
    /// one behind the tile - pushes *every* letter at once, because the whole `LazyVGrid` is a single `List`
    /// row and one tap activates every link inside that row. `ArabicView` owns one link for the grid.
    let onTap: () -> Void

    var body: some View {
        GridTileMenu {
            Settings.shared.hapticFeedback()
            onTap()
        } menu: {
            arabicLetterContextItems(letterData, isFavorite: isFavorite)
        } label: {
            tile
        }
        // OUTSIDE the menu's label, deliberately: inside, the star's own 30 pt tap target competes
        // with the long press that opens the menu (see `GridTileMenu`).
        .gridFavoriteStar(
            isFavorite: isFavorite,
            accent: accentColor.color,
            accessibilityName: letterData.transliteration,
            showsOutline: false
        ) {
            Settings.shared.toggleLetterFavoriteOrConfirm(letterData: letterData)
        }
    }

    /// Sized to the glyph rather than to the Quranic face's (very tall) line box - but it grows with the size
    /// slider, or the letter would be pinned at whatever fits 34pt no matter where the slider sat.
    private var glyphBoxHeight: CGFloat {
        let steps = Settings.arabicLetterSizeSteps
        let index = min(max(sizeIndex, 0), steps)
        return 34 + CGFloat(index) * 7
    }

    /// The forms line's slot, which grows with the size slider the way the glyph's box does. A text
    /// that may shrink to fit shrinks to fit its HEIGHT too, so held at 18 pt the forms came out the
    /// same size at every slider step. (They used to grow only by overflowing a slot their old 0.5
    /// floor could not shrink them into, which is also what ran them past the tile's width and its
    /// bottom edge.) Now the slot sets the largest the line may be and the tile's width does the rest.
    private var formsBoxHeight: CGFloat {
        let steps = Settings.arabicLetterSizeSteps
        let index = min(max(sizeIndex, 0), steps)
        return 18 + CGFloat(index) * 1.5
    }

    private var tile: some View {
        Group {
            VStack(spacing: 3) {
                // One line each, and that line always FITS (Abu, 2026-09-20). The size slider raises
                // these through a Dynamic Type floor while the tile's width stays a quarter of the
                // screen, so at the top steps the old floors (0.6 / 0.5 / 0.5) ran out and the text
                // truncated instead: "...ل ا" for laam alif's seven-character spelling, "...ـى" for
                // the forms with spaces in them. Those lines need well under half size at the top
                // step, and Larger Text or an iPad's type boost asks for more, so the floors sit far
                // below it. A floor only bounds how far a line MAY shrink; the ones that already fit
                // are untouched.
                Text(letterData.letter)
                    .font(glyphFont)
                    .arabicFontDesign(custom: usesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: sizeIndex)
                    .foregroundColor(accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.25)
                    .frame(height: glyphBoxHeight)
                    .fixedSize(horizontal: false, vertical: true)

                Text(letterData.transliteration)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)

                // Em spaces, not a plain space: the initial/medial/final forms of a letter run together
                // otherwise, and they read as one word. One `Text` (rather than an `HStack`) so all three
                // forms shrink by the same factor when the tile is tight. `forms` is [final, medial, initial];
                // reversed here so this RTL-rendered `Text` places the initial form on the right, matching the
                // per-letter detail view's left-to-right layout.
                Text(letterData.writtenForms.reversed().joined(separator: "\u{2002}"))
                    .font(useFontArabic && !letterData.isNonArabicScriptLetter
                          ? Font.arabic(fontArabic, size: 12, relativeTo: .caption2)
                          : .caption2)
                    .arabicFontDesign(custom: usesCustomArabicFace)
                    .arabicLetterTypeFloor(steps: sizeIndex)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(1)
                    .minimumScaleFactor(0.2)
                    .frame(height: formsBoxHeight)
            }
            // As tall as its row: a name that shrinks to fit is shorter than its neighbours'.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            // Clear unless it's a favorite - same as the 99 Names and surah grids.
            .contentSurface(
                clear: !isFavorite,
                rectangle: true,
                useColor: isFavorite ? 0.25 : nil,
                customTint: isFavorite ? accentColor.color : nil,
                inRow: true
            )
        }
    }
}
#endif

/// The Arabic Alphabet size slider, applied to one Arabic `Text`: a Dynamic-Type floor `steps` sizes above
/// the size the text would otherwise read at. It reads the environment rather than assuming a base, so one
/// slider position grows the Arabic by the same number of steps on an iPhone at the default text size, on
/// an iPad or Mac after `regularIdiomTypeBoost`, and on a device with Larger Text on. The old fixed table
/// of floors was a no-op on every position at or below the size already in force - the whole slider, on an
/// iPad with Larger Text at the table's top (see `Settings.arabicLetterTypeSize(steps:above:)`).
private struct ArabicLetterTypeFloor: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let steps: Int

    func body(content: Content) -> some View {
        content.dynamicTypeSize(Settings.arabicLetterTypeSize(steps: steps, above: dynamicTypeSize)...)
    }
}

extension View {
    func arabicLetterTypeFloor(steps: Int) -> some View {
        modifier(ArabicLetterTypeFloor(steps: steps))
    }

    /// The glass badge a letter row leads with (42 by 38 at `.large`), grown by as much as the slider grows
    /// the letter inside it over `base`, so the letter has room to get larger (`Settings.arabicLetterScale`).
    func arabicLetterBadgeFrame(steps: Int, base: DynamicTypeSize) -> some View {
        let scale = max(1, Settings.arabicLetterScale(steps: steps, above: base))
        return frame(width: (42 * scale).rounded(), height: (38 * scale).rounded())
    }

    /// Starts the List row separator under this row at the row's leading edge. A List aligns the
    /// separator to the row's first TEXT, so under a centered specimen or a tile-led card the line
    /// started part-way across the row and read as a broken rule.
    /// The guide does not exist on watchOS, whose lists draw no separators to align.
    @ViewBuilder
    func rowSeparatorFromLeadingEdge() -> some View {
        #if os(watchOS)
        self
        #else
        if #available(iOS 16.0, *) {
            alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        } else {
            self
        }
        #endif
    }
}

// MARK: - The article on a hamza

/// What the alif of a laam alif is doing when it carries a hamza: only its seat (ٱلۡأَرۡضِ, ٱلۡإِنسَٰنَ) or,
/// written أٓ, a hamza AND a long alif (ٱلۡأٓخِرَةِ), each word cut where it is read: ٱلۡ + أَ + رۡضِ
/// against ٱلۡ + ءَا + خِرَةِ (Abu, 2026-12-10: "write it what it means ... الأرض is الـ أ رض While الأخرة is
/// ال ءا خرة"). Then why the mushaf writes ءَا that way after a laam, and only there. Lives on the laam
/// alif letter page and on `LaamAlifShapesView` (Abu, 2026-09-22: "add Ala and Alaa from laam alif").
///
/// Before 2026-12-10 these were two sections, AL + HAMZA WITH FATHAH and AL + ALIF MAdd, each drawing the
/// bare shape large (2026-09-20) with a sentence: they showed that the pair differ by a mark but not what
/// the mark does to the alif. The spellings are escaped from the Hafs text, never typed.
///
/// The words are in the reader's tajweed colors, read from their own ayahs, and the text never calls أٓ a
/// madd sign: it is drawn cut into ءَا, where no such sign stands (Abu, 2026-12-20: "it says madd sign but we
/// removed it so no more madd sign. Also give it tajweed coloring too").
struct LaamAlifHamzaSections: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The words in their tajweed colors, once painted; plain until then.
    @State private var painted: [String: AttributedString] = [:]

    /// A word, cut into what is read before the alif, the alif's own sound and the rest.
    private struct Split: Identifiable {
        var id: String { word }
        let word: String
        let pieces: [String]
        let readings: [String]
        /// The piece the card is about.
        let lit: Int
        let isLong: Bool
        let title: String
        let symbol: String
        let citation: String
        let detail: String
        /// Where the word is in the Quran, for its Letter by Letter sheet.
        let surah: Int
        let ayah: Int
    }

    #if DEBUG
    /// The first row's List identity, for the "-laamAlifScrollTo seat" launch argument.
    static var firstRowID: String { splits[0].id }
    #endif

    private static let splits: [Split] = [
        Split(word: "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}",
              pieces: ["\u{0671}\u{0644}\u{06E1}", "\u{0623}\u{064E}", "\u{0631}\u{06E1}\u{0636}\u{0650}"],
              readings: ["al", "\u{02BE}a", "rḍi"], lit: 1, isLong: false,
              title: String(localized: "The Alif Is Only a Seat"),
              symbol: "chair",
              citation: String(localized: "al-arDi, the earth (2:11)"),
              detail: String(localized: "The hamza sits on the alif, and the alif does nothing else. Read the hamza with its fatha, a short ʾa: one count, and the alif adds no length."),
              surah: 2, ayah: 11),
        Split(word: "\u{0671}\u{0644}\u{06E1}\u{0623}\u{0653}\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650}",
              pieces: ["\u{0671}\u{0644}\u{06E1}", "\u{0621}\u{064E}\u{0627}", "\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650}"],
              readings: ["al", "\u{02BE}ā", "khirati"], lit: 1, isLong: true,
              title: String(localized: "A Hamza, Then a Long Alif"),
              symbol: "arrow.left.and.right",
              citation: String(localized: "al-aakhirati, the Hereafter (2:102)"),
              detail: String(localized: "After a laam the mushaf writes two letters on the one alif: a hamza with a fatha and then a long alif, ءَا. Read ʾaa, two counts. A hamza before its long vowel is madd badal."),
              surah: 2, ayah: 102),
        Split(word: "\u{0671}\u{0644}\u{06E1}\u{0625}\u{0650}\u{0646}\u{0633}\u{064E}\u{0670}\u{0646}\u{064E}",
              pieces: ["\u{0671}\u{0644}\u{06E1}", "\u{0625}\u{0650}", "\u{0646}\u{0633}\u{064E}\u{0670}\u{0646}\u{064E}"],
              readings: ["al", "\u{02BE}i", "nsāna"], lit: 1, isLong: false,
              title: String(localized: "A Seat, With the Hamza Below"),
              symbol: "chair",
              citation: String(localized: "al-insaana, man (10:12)"),
              detail: String(localized: "The hamza and its kasra sit under the alif. The alif is a seat again: a short ʾi, one count."),
              surah: 10, ayah: 12),
    ]

    private var accent: Color { settings.accentColor.color }
    /// The color of a two-count madd: the long alif of ءَا, and everything on the page about it.
    private var maddColor: Color { TajweedLegendCategory.maddNatural.color }

    private func arabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        settings.useFontArabic ? settings.scalableIslamArabicFont(base: base, relativeTo: style) : .system(style)
    }

    /// Paints one word as the reader paints it in its ayah, off the main thread. Every rule shows, one hidden
    /// in the reader too: here the color is the lesson. All but the silent joining alif, since the word is
    /// read on its own here, and starting on it that alif is said ("al").
    @MainActor
    private func paint(_ word: String, surah: Int, ayah: Int) async {
        guard painted[word] == nil else { return }
        await QuranData.shared.waitUntilLoaded()
        let styled = await Task.detached(priority: .userInitiated) { () -> AttributedString? in
            guard let verse = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return nil }
            let text = verse.rawArabicText(surahId: surah, qiraahOverride: "")
            let words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            guard let index = words.firstIndex(of: word) else { return nil }
            return TajweedStore.legendExamples.phraseText(
                surah: surah, ayah: ayah, text: text, first: index, last: index,
                categories: TajweedLegendCategory.allCases.filter { $0 != .hamzatWaslSilent }
            )
        }.value
        guard let styled else { return }
        painted[word] = styled
    }

    /// One piece of a split word in its colors: the rest of the word as it is painted whole, and of ءَا the
    /// hamza plain and the madd's color on the alif alone (Abu, 2026-12-13: "don't color the Hamza only the Alif").
    private func piece(_ index: Int, of split: Split) -> Text {
        let piece = split.pieces[index]
        if index == split.lit, split.isLong, let alif = piece.last {
            return Text(verbatim: String(piece.dropLast())) + Text(verbatim: String(alif)).foregroundColor(maddColor)
        }
        guard index == split.pieces.count - 1, let whole = painted[split.word].map({ NSAttributedString($0) }),
              whole.string.hasSuffix(piece) else { return Text(verbatim: piece) }
        let length = (piece as NSString).length
        return Text(AttributedString(whole.attributedSubstring(from: NSRange(location: whole.length - length, length: length))))
    }

    var body: some View {
        Group {
            Section {
                ForEach(Self.splits) { split in
                    splitRow(split)
                }
            } header: {
                SectionIconHeader(String(localized: "A SEAT, OR A SECOND LETTER?"), icon: "chair")
            } footer: {
                Text("Look at the alif. A hamza with a vowel, أَ or إِ: the alif is only its seat. Written أٓ after a laam: a hamza, then a long alif, ءَا.")
            }

            // آ has two meanings (Abu, 2026-12-12: "آ means something else in the Quran and outside
            // of the Quran. In Quran it means four five or six counts outside of Quran it means ءا. So like
            // قرءان even though written as قرآن").
            Section {
                #if os(watchOS)
                // One under the other: half a watch's width is a word a line.
                VStack(spacing: 6) { maddTiles }
                    .watchBareRow()
                    .id("madd")
                #else
                HStack(alignment: .top, spacing: 10) { maddTiles }
                    // Both tiles as tall as the taller, whichever note runs longer.
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
                    .id("madd")
                #endif

                ArticleCallout(
                    paragraphs: [
                        String(localized: "After a laam the mushaf uses the second meaning. A laam alif has room for only one alif, so the hamza and the long alif after it share it: ٱلۡأٓخِرَةِ is read ٱلۡءَاخِرَةِ, two counts (madd badal), like a natural madd."),
                        String(localized: "Everywhere else the mushaf writes the pair out, a hamza on the line and then the alif: ءَامَنُواْ\u{200E} (2:9), ٱلۡقُرۡءَانُ\u{200E} (2:185). All 277 of the Quran's أٓ come straight after a laam: ٱلۡأٓخِرَةِ, لَأٓيَٰتٖ, لِأٓدَمَ."),
                    ],
                    title: String(localized: "Which One After a Laam"),
                    systemImage: "questionmark.circle")
            } header: {
                SectionIconHeader(String(localized: "THE TWO MEANINGS OF آ"), icon: "arrow.left.and.right")
            }
        }
    }

    /// ٱلضَّآلِّينَ (1:7), a long vowel before a shaddah: six counts.
    private static let dualleen = "\u{0671}\u{0644}\u{0636}\u{0651}\u{064E}\u{0627}\u{0653}\u{0644}\u{0651}\u{0650}\u{064A}\u{0646}\u{064E}"

    @ViewBuilder
    private var maddTiles: some View {
        maddTile(painted[Self.dualleen].map { Text($0) } ?? Text(verbatim: Self.dualleen),
                 title: String(localized: "In the Quran"),
                 note: String(localized: "Over a long vowel: hold it longer, four, five or six counts."),
                 tint: TajweedLegendCategory.maddNecessary.color)
            .task { await paint(Self.dualleen, surah: 1, ayah: 7) }
        maddTile(Text(verbatim: "\u{0642}\u{064F}\u{0631}\u{0622}\u{0646} = \u{0642}\u{064F}\u{0631}\u{0621}\u{064E}")
                    + Text(verbatim: "\u{0627}").foregroundColor(maddColor)
                    + Text(verbatim: "\u{0646}"),
                 title: String(localized: "Outside the Quran"),
                 note: String(localized: "Short for ءا, a hamza and then a long alif: قرآن is read قرءان."),
                 tint: maddColor)
    }

    /// One meaning of آ: an example in its tajweed colors, where it applies, what it asks for.
    private func maddTile(_ arabic: Text, title: String, note: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            arabic
                .font(arabicFont(base: WatchMetric.pick(30, watch: 22), relativeTo: .title))
                .arabicFontDesign(custom: settings.useFontArabic && settings.islamUsesCustomArabicFace)
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: WatchMetric.pick(46, watch: 34))
            Text(title)
                .font(WatchMetric.pick(Font.footnote, watch: .caption2).weight(.semibold))
                .multilineTextAlignment(.center)
            Text(note)
                .font(WatchMetric.pick(Font.caption2, watch: .footnote))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(0.10)))
        .accessibilityElement(children: .combine)
    }

    /// The word, then the word cut where it is read, the alif's piece in a tinted box, each piece's sound
    /// under it. The letters wear their tajweed colors; the box says which piece the card is about.
    private func splitRow(_ split: Split) -> some View {
        let tint = split.isLong ? maddColor : accent
        let length = split.isLong ? String(localized: "2 COUNTS") : String(localized: "1 COUNT")
        return VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 4)) {
            #if os(watchOS)
            // The length under the title: a capsule beside it broke "1 COUNT" inside the word.
            VStack(alignment: .leading, spacing: 0) {
                Text(split.title)
                    .font(.caption2.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(length)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            #else
            HStack(spacing: 10) {
                AccentIconChip(systemImage: split.symbol, tint: tint, size: 26)
                    .accessibilityHidden(true)
                Text(split.title)
                    .font(.subheadline.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(length)
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ChipShape(.caption2).fill(tint.opacity(0.14)))
            }
            #endif

            (painted[split.word].map { Text($0) } ?? Text(verbatim: split.word))
                .font(arabicFont(base: WatchMetric.pick(44, watch: 30), relativeTo: .largeTitle))
                .arabicFontDesign(custom: settings.useFontArabic && settings.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)

            HStack(alignment: .top, spacing: 6) {
                ForEach(split.pieces.indices, id: \.self) { index in
                    if index > 0 {
                        Text("+")
                            .font(WatchMetric.pick(Font.subheadline, watch: .footnote).weight(.semibold))
                            .foregroundColor(.secondary)
                            .frame(minHeight: WatchMetric.pick(46, watch: 34))
                            .accessibilityHidden(true)
                    }
                    VStack(spacing: 3) {
                        piece(index, of: split)
                            .font(arabicFont(base: WatchMetric.pick(28, watch: 20), relativeTo: .title))
                            .arabicFontDesign(custom: settings.useFontArabic && settings.islamUsesCustomArabicFace)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, WatchMetric.pick(10, watch: 7))
                            .frame(minHeight: WatchMetric.pick(46, watch: 34))
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(index == split.lit ? tint.opacity(0.16) : Color.primary.opacity(0.06)))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(index == split.lit ? tint.opacity(0.55) : .clear, lineWidth: 1))
                        if !settings.hideEnglishInArabicLetters {
                            Text(split.readings[index])
                                .font(WatchMetric.pick(Font.caption, watch: .footnote).weight(.semibold))
                                .foregroundColor(index == split.lit ? tint : .secondary)
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
            // Right to left, as the word is read.
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity)

            Text(split.detail)
                .font(WatchMetric.pick(Font.subheadline, watch: .caption2))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .center, spacing: 8) {
                Text(split.citation)
                    .font(WatchMetric.pick(Font.caption, watch: .footnote))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                #if os(iOS)
                // The word itself, a letter at a time, on a sheet (Abu, 2026-12-12: "I like the letter by
                // letter thing see if there's anywhere else we can add that").
                QuranWordLettersButton(surah: split.surah, ayah: split.ayah, word: split.word)
                #endif
            }
        }
        .padding(.vertical, WatchMetric.pick(6, watch: 2))
        // the divider starts at the text, not at the Letter by Letter button's label
        .rowSeparatorFromLeadingEdge()
        .accessibilityElement(children: .contain)
        .task { await paint(split.word, surah: split.surah, ayah: split.ayah) }
    }
}

#if os(iOS)
// MARK: - Heavy and light, in the Quran's own words

/// One Quran word (or two) that shows a letter's weight: the raa's cases, the laam and the Name of Allah,
/// the alif following its neighbour, a heavy letter at its fullest and under a kasra, a light letter
/// beside a heavy one (Abu, 2026-12-05: "Give examples of laam light and heavy and raa light and heavy
/// and Allah's name"). Every spelling was cut from the Hafs text by reference with a script, never typed,
/// and `LetterWeightExampleTests` holds each `verdict` to the engine's own `letterWeights`.
struct LetterWeightExample: Hashable {
    enum Group: String, CaseIterable {
        case raaHeavy, raaLight, raaHeavyAfterKasrah, raaStop, laamLight, allahHeavy, allahLight, alifFollows, heavyRange, lightBeside

        var title: String {
            switch self {
            case .raaHeavy: return String(localized: "HEAVY RAA")
            case .raaLight: return String(localized: "LIGHT RAA")
            case .raaHeavyAfterKasrah: return String(localized: "HEAVY, EVEN AFTER A KASRAH")
            case .raaStop: return String(localized: "RAA WHEN YOU STOP ON IT")
            case .laamLight: return String(localized: "LIGHT LAAM")
            case .allahHeavy: return String(localized: "ALLAH'S NAME: HEAVY LAAM")
            case .allahLight: return String(localized: "ALLAH'S NAME: LIGHT LAAM")
            case .alifFollows: return String(localized: "ALIF FOLLOWS THE LETTER BEFORE")
            case .heavyRange: return String(localized: "HOW HEAVY")
            case .lightBeside: return String(localized: "LIGHT BESIDE A HEAVY LETTER")
            }
        }

        var systemImage: String {
            switch self {
            case .raaHeavy, .raaHeavyAfterKasrah, .allahHeavy: return "scalemass.fill"
            case .raaLight, .laamLight, .allahLight, .lightBeside: return "scalemass"
            case .raaStop: return "pause.circle"
            case .alifFollows: return "arrow.left"
            case .heavyRange: return "dial.medium"
            }
        }

        /// What every example under the header shares, said once.
        func footer(for letter: String) -> String {
            switch self {
            case .raaHeavy:
                return String(localized: "Heavy when the raa carries a fathah or a dammah, or when its sukoon follows one. Heavy letters are colored as the Quran reader colors them.")
            case .raaLight:
                return String(localized: "Light when the raa carries a kasrah, or when its sukoon follows an original kasrah.")
            case .raaHeavyAfterKasrah:
                // Al-Jazariyyah: the raa after a kasrah is light "unless a letter of elevation follows it, or
                // the kasrah is not original". These two rows are the "unless" (Abu, 2026-12-06, read them as
                // mistakes: "the raa should not be heavy in all these examples"), so they get a header that
                // says so instead of sitting among the plain heavy ones.
                return String(localized: "A kasrah before a raa with sukoon makes it light only when the kasrah is the word's own and no heavy letter follows the raa in the same word. Here one of the two fails, so the raa stays heavy.")
            case .raaStop:
                return String(localized: "A stop takes the raa's own vowel away, so the vowel before it decides: after a fathah or a dammah it is heavy, after a kasrah or a long ee it is light.")
            case .laamLight:
                return String(localized: "Every laam is light, whatever its vowel and whoever its neighbours, outside the Name of Allah.")
            case .allahHeavy:
                return String(localized: "After a fathah or a dammah, and when you start on the Name, its laam is heavy: a full, deep \u{201C}Allaah\u{201D}.")
            case .allahLight:
                return String(localized: "After a kasrah its laam is light, as in the basmalah.")
            case .alifFollows:
                return String(localized: "Alif has no weight of its own: it is heavy after a heavy letter and light after a light one.")
            case .heavyRange:
                return LetterWeightExamples.clampedLetters.contains(letter)
                    ? String(localized: "Its vowel sets how full it sounds: fullest with a fathah, lightest under a kasrah. It clamps the tongue as well, so even under a kasrah it stays clearly heavy.")
                    : String(localized: "Its vowel sets how full it sounds: fullest with a fathah, lightest under a kasrah. It only raises the tongue, so under a kasrah it is the lightest heavy sound there is: lighter, never light.")
            case .lightBeside:
                return String(localized: "A heavy neighbour tempts the tongue to thicken this letter too. Keep it low and thin, and let only the heavy letter rise.")
            }
        }
    }

    let group: Group
    /// The words exactly as the Hafs text spells them.
    let text: String
    let surah: Int
    let ayah: Int
    /// How the words read, in the app's transliteration.
    let reading: String
    /// The letter the example is about.
    let target: Character
    /// Which of `target`'s letters in `text` it is (0 is the first): the Name's laam is the second ل of
    /// ٱللَّه, and the third of ٱلۡحَمۡدُ لِلَّهِ.
    var occurrence: Int = 0
    /// What the letter is here. The engine is asked again on screen; the tests keep the two equal.
    let verdict: TajweedLetterWeight.Kind
    /// Why, in a few words.
    let note: String

    var citation: String {
        let reference = "\(surah):\(ayah)".localizedDigits
        return String(localized: "Quran \(reference)")
    }

    /// The target letter's place in `text` (UTF-16, as `TajweedLetterWeight.offset` counts it) and the
    /// letter with its marks, read off `text`'s own grapheme clusters, the units the engine walks.
    static func target(_ target: Character, occurrence: Int, in text: String) -> (offset: Int, letter: String)? {
        let scalar = target.unicodeScalars.first
        var offset = 0
        var seen = 0
        for character in text {
            defer { offset += character.utf16.count }
            guard character.unicodeScalars.first == scalar else { continue }
            if seen == occurrence {
                return (offset, QuranFragmentPaint.withoutPauseMarks(String(character)))
            }
            seen += 1
        }
        return nil
    }
}

enum LetterWeightExamples {
    /// The four that clamp the tongue (itbaq): the heaviest of the seven.
    static let clampedLetters: Set<String> = ["ص", "ض", "ط", "ظ"]

    /// By `LetterTraits.profileLetter`: the 28 and the hamza.
    static let byLetter: [String: [LetterWeightExample]] = [
        "ر": [
            .init(group: .raaHeavy, text: "رَبِّ", surah: 1, ayah: 2, reading: "rabbi", target: "ر", verdict: .heavy,
                  note: String(localized: "Fathah on the raa")),
            .init(group: .raaHeavy, text: "رُزِقُواْ", surah: 2, ayah: 25, reading: "ruziqū", target: "ر", verdict: .heavy,
                  note: String(localized: "Dammah on the raa")),
            .init(group: .raaHeavy, text: "ٱلۡقُرۡءَانُ", surah: 2, ayah: 185, reading: "al-qurʾānu", target: "ر", verdict: .heavy,
                  note: String(localized: "Sukoon, after a dammah")),
            .init(group: .raaLight, text: "رِجَالٞ", surah: 24, ayah: 37, reading: "rijālun", target: "ر", verdict: .light,
                  note: String(localized: "Kasrah on the raa")),
            .init(group: .raaLight, text: "فِرۡعَوۡنَ", surah: 2, ayah: 49, reading: "firʿawna", target: "ر", verdict: .light,
                  note: String(localized: "Sukoon, after a kasrah")),
            .init(group: .raaHeavyAfterKasrah, text: "ٱرۡجِعِيٓ", surah: 89, ayah: 28, reading: "irjiʿī", target: "ر", verdict: .heavy,
                  note: String(localized: "The kasrah is hamzatul waSl's, there only to start the word")),
            // Reading on, the kasrah IS heard right before the raa, and it still does not count (2026-12-07).
            .init(group: .raaHeavyAfterKasrah, text: "أَمِ ٱرۡتَابُوٓاْ", surah: 24, ayah: 50, reading: "amir-tābū", target: "ر", verdict: .heavy,
                  note: String(localized: "Read on: the meem's kasrah is only there to keep two sukoons apart")),
            .init(group: .raaHeavyAfterKasrah, text: "قِرۡطَاسٖ", surah: 6, ayah: 7, reading: "qirṭāsin", target: "ر", verdict: .heavy,
                  note: String(localized: "The heavy Taa right after it keeps it heavy")),
            .init(group: .raaStop, text: "ٱلۡقَدۡرِ", surah: 97, ayah: 1, reading: "al-qadr", target: "ر", verdict: .heavy,
                  note: String(localized: "Stopped on: the last vowel before it is a fathah")),
            .init(group: .raaStop, text: "خَبِيرٞ", surah: 2, ayah: 234, reading: "khabīr", target: "ر", verdict: .light,
                  note: String(localized: "Stopped on, after a long ee")),
        ],
        "ل": [
            .init(group: .laamLight, text: "قُلۡ", surah: 112, ayah: 1, reading: "qul", target: "ل", verdict: .light,
                  note: String(localized: "Light, even with a sukoon after a dammah")),
            .init(group: .laamLight, text: "خَلَقَ", surah: 2, ayah: 29, reading: "khalaqa", target: "ل", verdict: .light,
                  note: String(localized: "Light, between the heavy khaa and qaaf")),
            .init(group: .allahHeavy, text: "خَتَمَ ٱللَّهُ", surah: 2, ayah: 7, reading: "khatama-llāhu", target: "ل", occurrence: 1, verdict: .heavy,
                  note: String(localized: "After a fathah")),
            .init(group: .allahHeavy, text: "رَّسُولُ ٱللَّهِۚ", surah: 48, ayah: 29, reading: "rasūlu-llāhi", target: "ل", occurrence: 2, verdict: .heavy,
                  note: String(localized: "After a dammah")),
            .init(group: .allahHeavy, text: "ٱللَّهُ", surah: 2, ayah: 255, reading: "Allāhu", target: "ل", occurrence: 1, verdict: .heavy,
                  note: String(localized: "Starting on the Name")),
            .init(group: .allahLight, text: "بِسۡمِ ٱللَّهِ", surah: 1, ayah: 1, reading: "bismi-llāhi", target: "ل", occurrence: 1, verdict: .light,
                  note: String(localized: "After a kasrah")),
            .init(group: .allahLight, text: "ٱلۡحَمۡدُ لِلَّهِ", surah: 1, ayah: 2, reading: "al-ḥamdu li-llāhi", target: "ل", occurrence: 2, verdict: .light,
                  note: String(localized: "After the kasrah of the laam before it")),
        ],
        "ا": [
            .init(group: .alifFollows, text: "قَالَ", surah: 2, ayah: 30, reading: "qāla", target: "ا", verdict: .heavy,
                  note: String(localized: "After the heavy qaaf")),
            .init(group: .alifFollows, text: "ٱلنَّاسِ", surah: 114, ayah: 1, reading: "an-nās", target: "ا", verdict: .light,
                  note: String(localized: "After the light noon")),
        ],
        "ق": [
            .init(group: .heavyRange, text: "قَالَ", surah: 2, ayah: 30, reading: "qāla", target: "ق", verdict: .heavy,
                  note: String(localized: "Fathah and alif: at its fullest")),
            .init(group: .heavyRange, text: "قِيلَ", surah: 2, ayah: 11, reading: "qīla", target: "ق", verdict: .heavyLightest,
                  note: String(localized: "Kasrah: at its lightest, still heavy")),
        ],
        "ص": [
            .init(group: .heavyRange, text: "صَبَرُواْ", surah: 13, ayah: 22, reading: "ṣabarū", target: "ص", verdict: .heavy,
                  note: String(localized: "Fathah: full")),
            .init(group: .heavyRange, text: "صِرَٰطَ", surah: 1, ayah: 7, reading: "ṣirāṭa", target: "ص", verdict: .heavyLighter,
                  note: String(localized: "Kasrah: a little lighter, still clearly heavy")),
        ],
        "ض": [
            .init(group: .heavyRange, text: "ضَرَبَ", surah: 14, ayah: 24, reading: "Ḍaraba", target: "ض", verdict: .heavy,
                  note: String(localized: "Fathah: full")),
            .init(group: .heavyRange, text: "ضِيزَىٰٓ", surah: 53, ayah: 22, reading: "ḍīzā", target: "ض", verdict: .heavyLighter,
                  note: String(localized: "Kasrah: a little lighter, still clearly heavy")),
        ],
        "ط": [
            .init(group: .heavyRange, text: "طَالُوتَ", surah: 2, ayah: 247, reading: "ṭālūta", target: "ط", verdict: .heavy,
                  note: String(localized: "Fathah and alif: at its fullest")),
            .init(group: .heavyRange, text: "طِبۡتُمۡ", surah: 39, ayah: 73, reading: "Ṭibtum", target: "ط", verdict: .heavyLighter,
                  note: String(localized: "Kasrah: a little lighter, still clearly heavy")),
        ],
        "ظ": [
            .init(group: .heavyRange, text: "ظَلَمُوٓاْ", surah: 2, ayah: 165, reading: "ẓalamū", target: "ظ", verdict: .heavy,
                  note: String(localized: "Fathah: full")),
            .init(group: .heavyRange, text: "ظِلّٗا", surah: 4, ayah: 57, reading: "Ẓillan", target: "ظ", verdict: .heavyLighter,
                  note: String(localized: "Kasrah: a little lighter, still clearly heavy")),
        ],
        "غ": [
            .init(group: .heavyRange, text: "غَفُورٞ", surah: 2, ayah: 173, reading: "ghafūrun", target: "غ", verdict: .heavy,
                  note: String(localized: "Fathah: full")),
            .init(group: .heavyRange, text: "وَغِيضَ", surah: 11, ayah: 44, reading: "wa-ghīḍa", target: "غ", verdict: .heavyLightest,
                  note: String(localized: "Kasrah: at its lightest, still heavy")),
        ],
        "خ": [
            .init(group: .heavyRange, text: "خَلَقَ", surah: 2, ayah: 29, reading: "khalaqa", target: "خ", verdict: .heavy,
                  note: String(localized: "Fathah: full")),
            .init(group: .heavyRange, text: "خِيفَةٗ", surah: 20, ayah: 67, reading: "khīfatan", target: "خ", verdict: .heavyLightest,
                  note: String(localized: "Kasrah: at its lightest, still heavy")),
        ],
        "ء": [
            .init(group: .lightBeside, text: "أَصۡحَٰبُ", surah: 2, ayah: 39, reading: "aṣ-ḥābu", target: "أ", verdict: .light,
                  note: String(localized: "Light hamzah, before the heavy saad")),
        ],
        "ب": [
            .init(group: .lightBeside, text: "قَبۡلِكَ", surah: 2, ayah: 4, reading: "qablika", target: "ب", verdict: .light,
                  note: String(localized: "Light, after the heavy qaaf")),
        ],
        "ت": [
            .init(group: .lightBeside, text: "ٱلۡمُتَّقِينَ", surah: 2, ayah: 180, reading: "al-muttaqīna", target: "ت", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "ث": [
            .init(group: .lightBeside, text: "مِثۡقَالَ", surah: 4, ayah: 40, reading: "mithqāla", target: "ث", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "ج": [
            .init(group: .lightBeside, text: "نَضِجَتۡ", surah: 4, ayah: 56, reading: "naḍijat", target: "ج", verdict: .light,
                  note: String(localized: "Light, after the heavy daad")),
        ],
        "ح": [
            .init(group: .lightBeside, text: "ٱلۡحَقُّ", surah: 2, ayah: 26, reading: "al-Ḥaqqu", target: "ح", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "د": [
            .init(group: .lightBeside, text: "قَدۡ", surah: 2, ayah: 60, reading: "qad", target: "د", verdict: .light,
                  note: String(localized: "Light, after the heavy qaaf")),
        ],
        "ذ": [
            .init(group: .lightBeside, text: "أَخَذَ", surah: 3, ayah: 81, reading: "akhadha", target: "ذ", verdict: .light,
                  note: String(localized: "Light, after the heavy khaa")),
        ],
        "ز": [
            .init(group: .lightBeside, text: "رِزۡقٗا", surah: 2, ayah: 22, reading: "rizqan", target: "ز", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "س": [
            .init(group: .lightBeside, text: "يَبۡسُطُ", surah: 13, ayah: 26, reading: "yabsuṭu", target: "س", verdict: .light,
                  note: String(localized: "Light, before the heavy Taa")),
        ],
        "ش": [
            .init(group: .lightBeside, text: "يَخۡشَىٰ", surah: 20, ayah: 3, reading: "yakhshā", target: "ش", verdict: .light,
                  note: String(localized: "Light, after the heavy khaa")),
        ],
        "ع": [
            .init(group: .lightBeside, text: "عَظِيمٞ", surah: 2, ayah: 7, reading: "ʿaẓīmun", target: "ع", verdict: .light,
                  note: String(localized: "Light, before the heavy Zaa")),
        ],
        "ف": [
            .init(group: .lightBeside, text: "فَقَالَ", surah: 2, ayah: 31, reading: "faqāla", target: "ف", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "ك": [
            .init(group: .lightBeside, text: "خَلَقَكُمۡ", surah: 2, ayah: 21, reading: "khalaqakum", target: "ك", verdict: .light,
                  note: String(localized: "Light, after the heavy qaaf")),
        ],
        "م": [
            .init(group: .lightBeside, text: "ٱلۡمَصِيرُ", surah: 2, ayah: 126, reading: "al-maṣīru", target: "م", verdict: .light,
                  note: String(localized: "Light, before the heavy saad")),
        ],
        "ن": [
            .init(group: .lightBeside, text: "ٱلشَّيۡطَٰنُ", surah: 2, ayah: 36, reading: "ash-shayṭānu", target: "ن", verdict: .light,
                  note: String(localized: "Light, after the heavy Taa")),
        ],
        "ه": [
            .init(group: .lightBeside, text: "فَوۡقَهُمۡ", surah: 2, ayah: 212, reading: "fawqahum", target: "ه", verdict: .light,
                  note: String(localized: "Light, after the heavy qaaf")),
        ],
        "و": [
            .init(group: .lightBeside, text: "وَقَالَ", surah: 2, ayah: 118, reading: "wa-qāla", target: "و", verdict: .light,
                  note: String(localized: "Light, before the heavy qaaf")),
        ],
        "ي": [
            .init(group: .lightBeside, text: "خَيۡرٞ", surah: 2, ayah: 54, reading: "khayrun", target: "ي", verdict: .light,
                  note: String(localized: "Light, after the heavy khaa")),
        ],
    ]

    /// A letter's examples under their headers, in the order they were written.
    /// A raa with a sukoon right after hamzatul waSl, for the Hamzatul WaSl page (Abu, 2026-12-07, after
    /// reading ٱرۡجِعِيٓ's raa light because you start the word on "i": "YO WHAT THE HECK HOW DID I NOT KNOW
    /// THAT okay can u add that somewhere in arabic too"). Started on, the kasrah is the hamza's; read on,
    /// it only keeps two sukoons apart. Cut from the Hafs text like every example here.
    static let afterHamzatulWasl: [LetterWeightExample] = [
        .init(group: .raaHeavyAfterKasrah, text: "ٱرۡجِعِيٓ", surah: 89, ayah: 28, reading: "irjiʿī", target: "ر", verdict: .heavy,
              note: String(localized: "Return: you start on \u{201C}i\u{201D}, and the raa is still heavy")),
        .init(group: .raaHeavyAfterKasrah, text: "ٱرۡكَعُواْ", surah: 22, ayah: 77, reading: "irkaʿū", target: "ر", verdict: .heavy,
              note: String(localized: "Bow: you start on \u{201C}i\u{201D}, and the raa is still heavy")),
        .init(group: .raaHeavyAfterKasrah, text: "ٱرۡكَبُواْ", surah: 11, ayah: 41, reading: "irkabū", target: "ر", verdict: .heavy,
              note: String(localized: "Embark: you start on \u{201C}i\u{201D}, and the raa is still heavy")),
        .init(group: .raaHeavyAfterKasrah, text: "أَمِ ٱرۡتَابُوٓاْ", surah: 24, ayah: 50, reading: "amir-tābū", target: "ر", verdict: .heavy,
              note: String(localized: "Read on: the meem's kasrah is only there to keep two sukoons apart")),
    ]

    static func groups(for letter: String) -> [(group: LetterWeightExample.Group, examples: [LetterWeightExample])] {
        var order: [LetterWeightExample.Group] = []
        var rows: [LetterWeightExample.Group: [LetterWeightExample]] = [:]
        for example in byLetter[letter] ?? [] {
            if rows[example.group] == nil { order.append(example.group) }
            rows[example.group, default: []].append(example)
        }
        return order.map { ($0, rows[$0] ?? []) }
    }
}

/// A few words of the Quran in the reader's tajweed colors: the WHOLE ayah is painted (so a rule that
/// reads across the words around them, or a stop at the ayah's end, comes out exactly as the reader
/// paints it), then the words are cut out of it. Cutting a fragment and painting it alone would make
/// its last letter a stop.
enum QuranFragmentPaint {
    struct Result: Equatable {
        /// The words with ONE rule's letters in that rule's color (`TajweedStore.exampleText`), nil
        /// when the ayah has none of them.
        let styled: AttributedString?
        /// The engine's weight for each heavy letter, raa and laam of the Name inside the words.
        let weights: [TajweedLetterWeight]
        /// The words as the shipped text spells them, from which `weights`' offsets count.
        let raw: String
    }

    /// The Hafs ayah's raw text and where `text` sits in it, matched word for word.
    static func locate(_ text: String, surah: Int, ayah: Int) -> (raw: String, range: NSRange)? {
        guard let verse = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return nil }
        let raw = verse.rawArabicText(surahId: surah, qiraahOverride: "")
        let ranges = WordTokens.ranges(in: raw)
        let ns = raw as NSString
        let tokens = ranges.map { ns.substring(with: $0) }
        let wanted = WordTokens.tokens(in: text)
        guard !wanted.isEmpty, tokens.count >= wanted.count else { return nil }
        for start in 0...(tokens.count - wanted.count) where Array(tokens[start ..< start + wanted.count]) == wanted {
            let first = ranges[start]
            let last = ranges[start + wanted.count - 1]
            return (raw, NSRange(location: first.location, length: NSMaxRange(last) - first.location))
        }
        return nil
    }

    /// Off the main thread: the paint is pure and its caches are `NSCache`s (the readers' `paintOffMain`).
    static func paint(_ text: String, surah: Int, ayah: Int, category: TajweedLegendCategory?) async -> Result? {
        await QuranData.shared.waitUntilLoaded()
        return await Task.detached(priority: .userInitiated) { () -> Result? in
            guard let (raw, range) = locate(text, surah: surah, ayah: ayah) else { return nil }
            let words = (raw as NSString).substring(with: range)
            var styled: AttributedString?
            // `legendExamples` sees every rule, so a rule hidden in the reader still shows here: on a
            // letter's page the color IS the lesson.
            if let category,
               let whole = TajweedStore.legendExamples.exampleText(surah: surah, ayah: ayah, text: raw, category: category) {
                let cut = NSMutableAttributedString(attributedString: NSAttributedString(whole).attributedSubstring(from: range))
                removePauseMarks(cut)
                styled = AttributedString(cut)
            }
            let weights = TajweedStore.shared.letterWeights(text: raw, wordRange: range)
            return Result(styled: styled, weights: weights, raw: words)
        }.value
    }

    /// The small pause signs (U+06D6 to U+06DC) belong to the ayah, not to the words: cut out of it
    /// they only read as stray marks.
    static func isPauseMark(_ scalar: Unicode.Scalar) -> Bool {
        (0x06D6...0x06DC).contains(scalar.value)
    }

    static func withoutPauseMarks(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !isPauseMark($0) }))
    }

    private static func removePauseMarks(_ attributed: NSMutableAttributedString) {
        let units = Array(attributed.string.utf16)
        for index in units.indices.reversed() {
            if let scalar = Unicode.Scalar(UInt32(units[index])), isPauseMark(scalar) {
                attributed.deleteCharacters(in: NSRange(location: index, length: 1))
            }
        }
    }
}

extension TajweedLetterWeight.Kind {
    /// The same words `TajweedLetterWeight.title` uses (one catalog key each).
    var title: String {
        switch self {
        case .heavy: return String(localized: "Heavy")
        case .heavyLighter: return String(localized: "Heavy, a little lighter")
        case .heavyLightest: return String(localized: "Heavy, at its lightest")
        case .light: return String(localized: "Light")
        }
    }

    var isHeavy: Bool { self != .light }
}

/// One example of a letter's weight: how it reads and why, the verdict on the letter with the letter
/// itself in the reader's face, and the words in the reader's heavy-letter color. Tap to select it,
/// then play, like every practice row on the page. The listen button's slot is always there, so
/// selecting never moves or shrinks the Arabic (the practice tables' rule).
struct LetterWeightExampleRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule), like `ArabicExampleRow`.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let example: LetterWeightExample
    @State private var painted: QuranFragmentPaint.Result?

    private var id: String { "weight:\(example.surah):\(example.ayah):" + example.text }

    /// The engine's word on the letter when it gives one (heavy letters, raa, the Name's laam); the
    /// table's own otherwise (an ordinary laam, an alif, a light letter, which the engine never lists).
    private var resolved: (kind: TajweedLetterWeight.Kind, letter: String) {
        let source = painted?.raw ?? example.text
        let target = LetterWeightExample.target(example.target, occurrence: example.occurrence, in: source)
        if let target, let weight = painted?.weights.first(where: { $0.offset == target.offset }) {
            return (weight.kind, weight.letter)
        }
        return (example.verdict, target?.letter ?? String(example.target))
    }

    private var arabic: Text {
        if let styled = painted?.styled { return Text(styled) }
        return Text(QuranFragmentPaint.withoutPauseMarks(example.text))
    }

    var body: some View {
        let isSelected = selection.isSelected(id)
        let verdict = resolved
        let tint = verdict.kind.isHeavy ? TajweedLegendCategory.tafkhim.color : Color.secondary

        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                if !hideEnglish {
                    Text(marked: example.reading)
                        .font(.subheadline.weight(.semibold))
                        .leftToRightContent(true)
                }

                Text(example.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    HStack(spacing: 5) {
                        Text(verdict.letter)
                            .font(appearance.quranArabicFont(size: 17, relativeTo: .subheadline))
                            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                            .lineLimit(1)
                            .fixedSize()

                        Text(verdict.kind.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .foregroundColor(tint)
                    .background(Capsule().fill(tint.opacity(0.14)))

                    Text(example.citation)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            PracticeListenButton(text: example.text, recited: RecitedPlace(surah: example.surah, ayah: example.ayah, words: example.text))
                .opacity(isSelected ? 1 : 0)
                .allowsHitTesting(isSelected)
                .accessibilityHidden(!isSelected)
                .frame(width: 28)

            arabic
                .font(appearance.quranArabicFont(size: 28, relativeTo: .title2))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .environment(\.layoutDirection, .leftToRight)
                .layoutPriority(1)
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "\(example.reading), \(verdict.kind.title): \(example.note), \(example.citation)"))
        .task(id: id) {
            let example = example
            let result = await QuranFragmentPaint.paint(example.text, surah: example.surah, ayah: example.ayah, category: .tafkhim)
            guard !Task.isCancelled else { return }
            painted = result
        }
    }
}

/// The letter's weight at a glance: a three-step scale (Light, Heavy, Heaviest) with the steps this
/// letter can take lit, and the family's short name under it.
struct LetterWeightScale: View {
    let lit: Set<Int>
    let caption: String

    private static let steps = [String(localized: "Light"), String(localized: "Heavy"), String(localized: "Heaviest")]

    private func color(_ step: Int) -> Color {
        step == 0 ? Color.secondary : TajweedLegendCategory.tafkhim.color.opacity(step == 1 ? 0.7 : 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Top: the bars stay level when a step's name takes two lines.
            HStack(alignment: .top, spacing: 4) {
                ForEach(Self.steps.indices, id: \.self) { step in
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(lit.contains(step) ? color(step) : Color.secondary.opacity(0.15))
                            .frame(height: 6)

                        // The three names are equals: they wrap, never shrink one by one (Abu, 2026-12-10).
                        Text(Self.steps[step])
                            .font(.caption2.weight(lit.contains(step) ? .semibold : .regular))
                            .foregroundColor(lit.contains(step) ? .primary : .secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            Text(caption)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Weight: \(caption)"))
    }
}

/// An example of a rule the letter triggers, in that rule's color as the reader paints it (Abu,
/// 2026-12-05: "Use tajweed ... for the tajweed stuff"): the plain row until the paint lands.
struct TajweedRuleExampleRow: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    let example: LetterRuleExample
    let category: TajweedLegendCategory?
    @State private var painted: AttributedString?

    var body: some View {
        ArabicExampleRow(arabic: QuranFragmentPaint.withoutPauseMarks(example.text), transliteration: String(localized: "Example"),
                         note: example.citation, fontName: appearance.quranDisplayFace, painted: painted,
                         recited: RecitedPlace(surah: example.surah, ayah: example.ayah, words: example.text))
            .task(id: "\(example.surah):\(example.ayah):\(example.text)|\(category?.rawValue ?? "")") {
                guard let category else { return }
                let example = example
                let result = await QuranFragmentPaint.paint(example.text, surah: example.surah, ayah: example.ayah, category: category)
                guard !Task.isCancelled else { return }
                painted = result?.styled
            }
    }
}
#endif
