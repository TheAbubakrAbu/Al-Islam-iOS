import SwiftUI

// The Quran's meaning in another language (2026-12-15): which one is shown with the Arabic. Built like
// `PrayerCalculationListView`, the same shape of problem: a long list of names, one of them chosen.
//
// A row is a LANGUAGE, not a translation: 13 languages have more than one, and 85 rows of translators' names is
// a list nobody reads. Choosing a language takes its first translation; the card of the chosen one, at the top,
// is where the translator is changed, and where QuranEnc's terms are met (publisher, source and version named).
//
// English is the other way round (2026-12-16): two translations are in the app already, so its page
// (`EnglishTranslationsView`, behind English Text) lists translators, each with a line about it.

/// "Other Languages": the translation shown with the Arabic besides the two English ones the app ships.
struct TranslationLanguagesView: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var store = QuranTranslationStore.shared

    @State private var searchText = ""

    /// The chosen one in another language: an English one belongs to English Text.
    private var chosen: QuranTranslation? { read.flatMap { $0.isEnglish ? nil : $0 } }
    private var read: QuranTranslation? { QuranTranslation.find(quranDisplay.quranTranslationID) }

    private var query: String { Self.folded(searchText) }

    private static func folded(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The languages with a text, by their name in the interface's language, each with everything it is found
    /// by, folded: its names ("Urdu", "اردو", "الأردية") and its translators'. Made once, so a letter typed is
    /// 64 comparisons and no folding. English is among them as a door to its own page, for whoever looks here
    /// (the watch has no page to open it on from here).
    private static let directory: [(language: QuranLanguage, found: String)] = listed
        .compactMap { language -> (language: QuranLanguage, name: String, found: String)? in
            let translators = language == .english
                ? QuranTranslation.english.map(\.translator) + ["Saheeh International", "Clear Quran (Mustafa Khattab)"]
                : QuranTranslation.inLanguage(language.code).map(\.translator)
            guard !translators.isEmpty else { return nil }
            let name = language.displayName
            return (language, name, ([name, language.englishName, language.ownName] + translators).map(folded).joined(separator: "\n"))
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        .map { ($0.language, $0.found) }

    private static var listed: [QuranLanguage] {
        #if os(iOS)
        return QuranLanguage.all + [.english]
        #else
        return QuranLanguage.all
        #endif
    }

    private static let languages = directory.map(\.language)

    /// Each name made once: a row asked the system for it twice on every pass (2026-12-26).
    private static let names = Dictionary(languages.map { ($0.code, $0.displayName) }, uniquingKeysWith: { first, _ in first })

    var body: some View {
        List {
            Group {
                if query.isEmpty {
                    if let chosen {
                        chosenSections(chosen)
                    } else {
                        if let read, read.isEnglish { englishSection(read) }
                        if let suggested = QuranTranslation.suggested {
                            Section(header: Text("SUGGESTED").phoneHeader()) {
                                languageRow(suggested.languageInfo)
                            }
                        }
                    }

                    Section {
                        ForEach(Self.languages) { languageRow($0) }
                    } header: {
                        Text("ALL LANGUAGES")
                    } footer: {
                        TranslationFetchNote()
                    }
                } else {
                    let query = query
                    let found = Self.directory.filter { $0.found.contains(query) }.map(\.language)
                    if found.isEmpty {
                        EmptyStateView("No languages matched your search.", symbol: "magnifyingglass", size: .page)
                    } else {
                        Section(header: Text("SEARCH RESULTS")) {
                            ForEach(found) { languageRow($0) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(SettingsQuranPage.otherLanguages.title)
        #if os(iOS)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search languages"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #else
        .searchable(text: $searchText, prompt: Text("Search"))
        #endif
    }

    // MARK: The chosen one

    @ViewBuilder
    private func chosenSections(_ chosen: QuranTranslation) -> some View {
        Section {
            languageRow(chosen.languageInfo)

            if QuranTranslation.inLanguage(chosen.language).count > 1 { translatorRow(chosen) }

            SettingsToggle(String(localized: "Show English"), caption: String(localized: "Keep the English above the translation."),
                           isOn: $quranDisplay.showsAnyEnglish)

            RemoveTranslationButton()
        } header: {
            Text("YOUR TRANSLATION").phoneHeader()
        } footer: {
            TranslationSourceNote(translation: chosen, version: store.text(for: chosen.id)?.version,
                                  isHidden: !settings.isHafsDisplay)
        }

        #if os(iOS)
        if store.text(for: chosen.id) != nil {
            Section(header: Text("PREVIEW")) { QuranReadingPreview() }
        }
        #endif
    }

    /// The other translators of the same language.
    private func translatorRow(_ chosen: QuranTranslation) -> some View {
        Picker(selection: Binding(get: { chosen.id }, set: { id in
            guard id != chosen.id else { return }
            settings.hapticFeedback()
            store.choose(QuranTranslation.find(id))
        })) {
            ForEach(QuranTranslation.inLanguage(chosen.language)) { Text($0.translator).tag($0.id) }
        } label: {
            Text("Translator")
                .font(WatchMetric.pick(Font.body, watch: Font.caption2))
        }
        #if os(iOS)
        .pickerStyle(.menu)
        #endif
        .tint(settings.accentColor.color)
    }

    // MARK: Rows

    @ViewBuilder
    private func languageRow(_ language: QuranLanguage) -> some View {
        #if os(iOS)
        if language == .english {
            englishDoor
        } else {
            translationRow(language)
        }
        #else
        translationRow(language)
        #endif
    }

    private func translationRow(_ language: QuranLanguage) -> some View {
        let isChosen = chosen?.language == language.code
        let phase = isChosen ? chosen.flatMap { store.phases[$0.id] } : nil

        let name = Self.names[language.code] ?? language.displayName
        return TranslationChoiceRow(title: name,
                                    caption: language.ownName == name ? nil : language.ownName,
                                    isChosen: isChosen, phase: phase) {
            if isChosen {
                // Only a fetch that failed has anything to do again.
                if let chosen, case .failed = phase { store.fetch(chosen) }
            } else {
                withAnimation(.easeInOut) {
                    searchText = ""
                    store.choose(QuranTranslation.inLanguage(language.code).first)
                }
            }
        }
    }

    /// A fetched English one is said at the top, where the choice is made: under the list it was 64 rows away.
    /// The watch gets the phone's choice and has no English page to open, so the row and its removal are here.
    private func englishSection(_ english: QuranTranslation) -> some View {
        Section {
            #if os(iOS)
            englishDoor
            #else
            TranslationChoiceRow(title: QuranLanguage.english.displayName, caption: english.translator,
                                 isChosen: true, phase: store.phases[english.id]) {
                if case .failed = store.phases[english.id] { store.fetch(english) }
            }
            RemoveTranslationButton()
            #endif
        } header: {
            Text("YOUR TRANSLATION").phoneHeader()
        } footer: {
            TranslationReplacedNote(replaced: english)
        }
    }

    #if os(iOS)
    /// English opens English Text: its first translations are switches, not something to fetch.
    private var englishDoor: some View {
        NavigationLink(destination: LazyDestination { SettingsQuranView(standalonePage: .englishText) }) {
            VStack(alignment: .leading, spacing: 2) {
                Text(QuranLanguage.english.displayName)
                SettingsCaption(QuranTranslation.englishSummary(chosen: read))
            }
        }
    }
    #endif
}

// MARK: - English

/// "More English Translations": one to read beside, or instead of, Saheeh International and the Clear Quran
/// (Abu, 2026-12-16: "Add other English translations too that people can download online"). The same one place as
/// another language's: choosing here lets go of that one.
struct EnglishTranslationsView: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var store = QuranTranslationStore.shared

    var body: some View {
        let read = QuranTranslation.find(quranDisplay.quranTranslationID)
        let chosen = read.flatMap { $0.isEnglish ? $0 : nil }

        List {
            Group {
                Section {
                    ForEach(QuranTranslation.english) { row($0, isChosen: $0 == chosen) }
                } header: {
                    Text("ENGLISH TRANSLATIONS").phoneHeader()
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Saheeh International and the Clear Quran, already in the app, are the two recommended. One of these can be read beside them.")
                        if let read, !read.isEnglish { TranslationReplacedNote(replaced: read) }
                        TranslationFetchNote()
                    }
                }

                if let chosen {
                    let text = store.text(for: chosen.id)
                    Section {
                        RemoveTranslationButton()
                    } footer: {
                        TranslationSourceNote(translation: chosen, version: text?.version, isHidden: !settings.isHafsDisplay)
                    }

                    #if os(iOS)
                    if text != nil {
                        Section(header: Text("PREVIEW")) { QuranReadingPreview() }
                    }
                    #endif
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(SettingsQuranPage.englishTranslations.title)
    }

    private func row(_ translation: QuranTranslation, isChosen: Bool) -> some View {
        let phase = isChosen ? store.phases[translation.id] : nil
        return TranslationChoiceRow(title: translation.translator, caption: translation.about, isChosen: isChosen, phase: phase) {
            if !isChosen {
                withAnimation(.easeInOut) { store.choose(translation) }
            } else if case .failed = phase {
                store.fetch(translation)
            }
        }
    }
}

extension QuranTranslation {
    /// What an English one is like, for a reader choosing between them.
    var about: String? {
        switch id {
        case "english_hilali_khan": return String(localized: "Explains as it goes, in brackets and footnotes.")
        case "en.yusufali": return String(localized: "A classic of the 1930s, in older, poetic English.")
        case "en.pickthall": return String(localized: "A classic of 1930, in older, formal English.")
        case "english_rwwad": return String(localized: "Recent, in modern English with many footnotes.")
        case "en.mubarakpuri": return String(localized: "The wording used in the English Tafsir Ibn Kathir.")
        default: return nil
        }
    }

    /// The line under a door to the English ones: the one being read, or two of the names behind it.
    static func englishSummary(chosen: QuranTranslation?) -> String {
        if let chosen, chosen.isEnglish { return chosen.translator }
        return String(localized: "Yusuf Ali, Hilali & Khan, and more")
    }
}

// MARK: - What the two pages share

/// One translation to choose, or one language of them: its name, a line about it or what its fetch is doing,
/// and the mark of the chosen one.
private struct TranslationChoiceRow: View {
    let title: String
    let caption: String?
    let isChosen: Bool
    let phase: QuranTranslationStore.Phase?
    let choose: () -> Void

    @Environment(\.appearance) private var appearance

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            choose()
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: WatchMetric.pick(2, watch: 0)) {
                    Text(title)
                        .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                        .foregroundColor(isChosen ? appearance.accent : .primary)
                    switch phase {
                    case .fetching: SettingsCaption(String(localized: "Fetching the text..."))
                    case .failed(let why): SettingsCaption(why)
                    case nil: if let caption { SettingsCaption(caption) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if phase == .fetching {
                    ProgressView()
                } else if isChosen {
                    Image(systemName: "checkmark")
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))
                        .foregroundColor(appearance.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct RemoveTranslationButton: View {
    var body: some View {
        Button(role: .destructive) {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { QuranTranslationStore.shared.choose(nil) }
        } label: {
            Text("Remove Translation")
                .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                .foregroundColor(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
    }
}

/// Whose words they are, where they come from and which version is on the device: what QuranEnc's terms ask to
/// be named.
private struct TranslationSourceNote: View {
    let translation: QuranTranslation
    let version: String?
    /// Another riwayah is on screen, whose ayahs are numbered otherwise.
    let isHidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Al Quran Cloud gives its texts no version.
            if let version, !version.isEmpty {
                Text("\(translation.translator.shownMarks). Source: \(translation.source.name), version \(version).")
            } else {
                Text("\(translation.translator.shownMarks). Source: \(translation.source.name).")
            }
            if isHidden {
                Text("Translations follow the ayah numbers of Hafs an Asim, so they are hidden while another riwayah is on screen.")
            }
        }
    }
}

private struct TranslationFetchNote: View {
    var body: some View {
        Text("A translation is fetched when you choose it and kept on this device, so it reads offline from then on. The texts come from QuranEnc.com and Al Quran Cloud and are shown exactly as published.")
    }
}

/// One fetched translation at a time, whichever page it was chosen on: said before it goes.
private struct TranslationReplacedNote: View {
    let replaced: QuranTranslation

    var body: some View {
        Text("Choosing one here takes the place of \(replaced.displayName).")
    }
}

extension View {
    /// Asks a reader who had the app before the Quran came in their language whether to read it so
    /// (`QuranTranslationStore.question`): once, on the Quran tab, when nothing else is asking. A new reader is
    /// never asked: the app opens in their language, the Quran with it.
    @ViewBuilder
    func quranLanguageQuestion(isActive: Bool) -> some View {
        #if os(iOS)
        modifier(QuranLanguageQuestion(isActive: isActive))
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct QuranLanguageQuestion: ViewModifier {
    let isActive: Bool

    private let store = QuranTranslationStore.shared
    @State private var offered: QuranTranslation?
    @State private var isAsking = false
    @State private var waiting: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onAppear(perform: ask)
            .onDisappear {
                waiting?.cancel()
                waiting = nil
            }
            .confirmationDialog("Read the Meaning in Your Language?", isPresented: $isAsking,
                                titleVisibility: .visible, presenting: offered) { translation in
                Button("Use This Translation") { store.answerQuestion(with: translation) }
                // Not a cancel button: the system leaves those out of a dialog drawn as a popover, and a question
                // with one answer on it is not a question.
                Button("Keep English") { store.answerQuestion(with: nil) }
            } message: { translation in
                Text("\(translation.displayName) can appear under the Arabic in place of the English. You can change it any time in Quran Settings.")
            }
            // Put away without a choice, it was still asked.
            .onChange(of: isAsking) { asking in
                if !asking { store.answerQuestion(with: nil) }
            }
    }

    private func ask() {
        guard isActive, waiting == nil, store.question != nil else { return }
        #if DEBUG
        guard !WhatsNewCenter.isScriptedLaunch || ProcessInfo.processInfo.arguments.contains("-askQuranLanguage") else { return }
        #endif
        waiting = Task { @MainActor in
            await AppReveal.waitUntilRevealed()
            // A minute at most, then the next visit to the tab.
            for _ in 0..<60 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                guard WhatsNewCenter.shared.screenIsFree else { continue }
                offered = store.question
                isAsking = offered != nil
                break
            }
            waiting = nil
        }
    }
}
#endif

extension QuranDisplay {
    /// Every English line at once, the "Show English" switch, the fetched English translation among them: turned
    /// on, it brings back at least Saheeh International, so the switch can stay on.
    @MainActor
    var showsAnyEnglish: Bool {
        get { showTransliteration || showEnglishSaheeh || showEnglishMustafa || readsFetchedEnglish }
        set {
            if newValue {
                if !showsAnyEnglish { showEnglishSaheeh = true }
            } else {
                showTransliteration = false
                showEnglishSaheeh = false
                showEnglishMustafa = false
                if readsFetchedEnglish {
                    QuranTranslationStore.shared.choose(nil)
                } else if quranTranslationID.isEmpty {
                    // As `choose(nil)` does (2026-12-26): the last line taken off the rows brings the Arabic back.
                    showArabicText = true
                }
            }
        }
    }

    private var readsFetchedEnglish: Bool { QuranTranslation.find(quranTranslationID)?.isEnglish == true }
}
