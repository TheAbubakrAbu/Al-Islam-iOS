#if os(iOS)
import SwiftUI

// About You: the one question the app asks everyone (Abu, 2026-09-20: "add a mini onboarding tutorial
// asking if you are a born Muslim, a revert, or a beginner Muslim who is just getting on or a non
// muslim learning more (and like show quran and islam tabs if you are a new Muslim)... do it for
// every user on the app even if they already have it").
//
// Two short pages. The first asks; the second, for everyone but someone raised Muslim, offers the few
// settings worth turning on and names the Start Here guide, which for anyone here to learn then opens
// the Islam tab. (Until 2026-11-05 it also described the four tabs, a card apiece: Abu, "make them
// simple make them clear"; each tab's tutorial does that now.) It is a ROOT STAGE (`AlIslamApp.rootStage`),
// not a sheet: as a sheet it would have raced the location prompt, the traveling dialog, the review
// prompt and a tapped notification's question for the first seconds of a launch, and as a stage all
// of those simply wait (`appRevealed` stays false until it is answered or skipped).
//
// The answer never leaves the device. It is read in two places only: `StartHere` (the Islam tab's
// guide) and the About You screen in Settings, which changes it.
//
// Since 2026-10-19 a new install meets it as the second page of the welcome (SplashScreen.swift,
// `embedded`), with Skip in place of Not Now (Abu: "when it says not now replace that to skip and make
// it skip just that screen"). Both steps carry Skip ("have each page option have a skip button"): on
// the question it saves nothing, on the tailored page it keeps the answer and leaves the suggested
// settings alone. Everyone who already had the app still meets the stage on its own.

// MARK: - The answer

enum UserBackground: String, CaseIterable, Identifiable {
    case raised, revert, beginner, exploring

    var id: String { rawValue }

    var title: String {
        switch self {
        case .raised: return String(localized: "Raised Muslim")
        case .revert: return String(localized: "Revert")
        case .beginner: return String(localized: "Just getting started")
        case .exploring: return String(localized: "Learning about Islam")
        }
    }

    var subtitle: String {
        switch self {
        case .raised: return String(localized: "I grew up with Islam.")
        case .revert: return String(localized: "I embraced Islam.")
        case .beginner: return String(localized: "I am new, or coming back to it.")
        case .exploring: return String(localized: "I am not Muslim, and want to learn.")
        }
    }

    var systemImage: String {
        switch self {
        case .raised: return "house.fill"
        case .revert: return "heart.fill"
        case .beginner: return "leaf.fill"
        case .exploring: return "book.fill"
        }
    }

    /// Everyone but someone raised in it gets the Islam tab's guide (and can put it away).
    var wantsStartHere: Bool { self != .raised }

    /// The two answers that mean "I am here to learn": the welcome ends on the Islam tab, where the
    /// guide is, instead of on the prayer times.
    var landsOnIslamTab: Bool { self == .beginner || self == .exploring }
}

extension Settings {
    var userBackground: UserBackground? {
        get { UserBackground(rawValue: userBackgroundRaw) }
        set { userBackgroundRaw = newValue?.rawValue ?? "" }
    }
}

// MARK: - Start Here

/// One step of the Islam tab's guide. `resource` is an `IslamView.IslamDestination` raw value (the
/// enum is private to that view, which resolves it); nil is the one step that leaves the tab, for
/// the Quran.
struct StartHereStep: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let resource: String?
}

enum StartHere {
    static func isShown(_ settings: Settings) -> Bool {
        !settings.startHereHidden && settings.userBackground?.wantsStartHere == true
    }

    static func steps(for background: UserBackground) -> [StartHereStep] {
        #if HAS_QURAN
        return catalog(for: background)
        #else
        // The one step that leaves for the Quran tab, which this app does not have.
        return catalog(for: background).filter { $0.id != "quran" }
        #endif
    }

    private static func catalog(for background: UserBackground) -> [StartHereStep] {
        switch background {
        case .exploring:
            return [
                .init(id: "beliefs", title: String(localized: "What Muslims believe"), subtitle: String(localized: "The Five Pillars and the Six Beliefs, with their sources"),
                      systemImage: "moon.stars", resource: "pillarsAndBasics"),
                .init(id: "quran", title: AppLanguage.isEnglish ? String(localized: "Read the Quran in English") : String(localized: "Read the Quran with its meaning"), subtitle: String(localized: "Every ayah with its translation, and each surah's background"),
                      systemImage: "character.book.closed.ar", resource: nil),
                .init(id: "miracles", title: String(localized: "Why Muslims trust it"), subtitle: String(localized: "Signs in the Quran, in creation, science, and history"),
                      systemImage: "sparkle.magnifyingglass", resource: "miraclesOfQuran"),
                .init(id: "prophecies", title: String(localized: "What the Prophet foretold"), subtitle: String(localized: "His prophecies, and what history did"),
                      systemImage: "checkmark.seal", resource: "propheciesOfProphet"),
                .init(id: "proving", title: String(localized: "Is it true?"), subtitle: String(localized: "The complete case, one line of evidence at a time"),
                      systemImage: "checkmark.shield", resource: "provingIslam"),
                .init(id: "names", title: String(localized: "Who Allah is"), subtitle: String(localized: "His 99 Names, each with its meaning"),
                      systemImage: "signature", resource: "namesOfAllah"),
            ]
        case .raised, .revert, .beginner:
            return [
                .init(id: "beliefs", title: String(localized: "The foundations"), subtitle: String(localized: "The Five Pillars and the Six Beliefs, with their sources"),
                      systemImage: "moon.stars", resource: "pillarsAndBasics"),
                .init(id: "guides", title: String(localized: "Wudu and the prayer, step by step"), subtitle: String(localized: "How-To Guides for wudu, salah, Jumuah, and more"),
                      systemImage: "list.bullet.rectangle", resource: "howToGuides"),
                .init(id: "alphabet", title: String(localized: "The Arabic letters"), subtitle: String(localized: "Every letter and mark, with their sounds"),
                      systemImage: "textformat.size.ar", resource: "arabicAlphabet"),
                .init(id: "duas", title: String(localized: "Duas for every day"), subtitle: String(localized: "Authenticated supplications with their sources"),
                      systemImage: "text.book.closed", resource: "commonDuas"),
                .init(id: "quran", title: String(localized: "Read the Quran with help"), subtitle: String(localized: "Translation, transliteration, and a word's meaning with two taps"),
                      systemImage: "character.book.closed.ar", resource: nil),
            ]
        }
    }

    static func visited(_ settings: Settings) -> Set<String> {
        Set(settings.startHereVisitedRaw.split(separator: ",").map(String.init))
    }

    /// Ticks a step off. Called from the Islam tab's one door for every resource, so a step counts
    /// as opened however it was reached; a no-op once recorded, and for resources no step names.
    static func markVisited(resource: String?, settings: Settings = .shared) {
        guard isShown(settings), let background = settings.userBackground,
              let step = steps(for: background).first(where: { $0.resource == resource }) else { return }
        var seen = visited(settings)
        guard seen.insert(step.id).inserted else { return }
        settings.startHereVisitedRaw = seen.sorted().joined(separator: ",")
    }
}

// MARK: - The welcome

struct AboutYouView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.dismiss) private var dismiss

    /// True when Settings replays it as a sheet over the running app: finishing dismisses the sheet
    /// and never moves the reader to another tab.
    var presentedAsSheet = false
    /// True for someone who met the splash in this very launch. Only then are the suggested settings
    /// switched on ahead of time; anyone who already had the app sees their own settings as they are,
    /// and nothing changes unless they change it.
    var isNewInstall = false
    /// True as a page of the welcome (SplashScreen.swift): the splash draws the backdrop and moves on
    /// through `onFinished` when the question is answered or skipped; the stage's flag is still set, so
    /// the standalone stage never follows.
    var embedded = false
    var onFinished: (() -> Void)? = nil

    /// Al-Islam's welcome asks this in one step (2026-12-29): the suggestions are the defaults a new install would have
    /// been shown switched on, the transliteration has its switch two pages on, and the permissions page asks about
    /// notifications.
    private var isOneStep: Bool {
        #if HAS_ICLOUD_BACKUP
        return embedded
        #else
        return false
        #endif
    }

    @State private var choice: UserBackground?
    @State private var page = 0

    @State private var transliteration = false
    @State private var englishMeanings = false
    @State private var prayerNotifications = true
    /// The switch as the page opened on it: turned on from off, it turns the five prayers on.
    @State private var prayerNotificationsWereOn = true
    @State private var didSeedSuggestions = false

    private var isDarkMode: Bool { (settings.colorScheme ?? systemColorScheme) == .dark }
    private var accent: Color { settings.accentColor.color }

    var body: some View {
        ZStack {
            if !embedded { backdrop }

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    Group {
                        // The welcome's own page change (WelcomePages.swift): the question leaves and
                        // comes back on the leading side, the tailored page on the trailing side.
                        if page == 0 {
                            questionPage
                                .transition(.welcomePage(enteringFrom: .leading, leavingTo: .leading))
                        } else {
                            tailoredPage
                                .transition(.welcomePage(enteringFrom: .trailing, leavingTo: .trailing))
                        }
                    }
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 22)
                    // On its own as a stage it stands where the welcome's pages do, under their bar.
                    .padding(.top, presentedAsSheet ? 24 : (embedded ? 8 : 62))
                    .padding(.bottom, 16)
                }

                // Under the page, or handed up to the splash's one bar when this is a page of the
                // welcome (`WelcomePageBar`).
                WelcomePageBar(bar: actions)
            }
        }
        .onAppear {
            // Come back to in the welcome, or met again: the answer given stands.
            if isOneStep, choice == nil { choice = settings.userBackground }
            applyDebugArguments()
        }
    }

    // MARK: Page one

    private var questionPage: some View {
        VStack(spacing: 22) {
            WelcomeHeader(systemImage: "person.fill.questionmark",
                          title: String(localized: "Which describes you best?"),
                          text: String(localized: "\(AppIdentifiers.displayName) uses it to show you where to begin."))

            VStack(spacing: 10) {
                ForEach(UserBackground.allCases) { option in
                    optionCard(option)
                }
            }
        }
    }

    private func optionCard(_ option: UserBackground) -> some View {
        let selected = choice == option
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { choice = option }
        } label: {
            HStack(spacing: 14) {
                AccentIconChip(systemImage: option.systemImage, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(option.subtitle)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(selected ? accent : Color.secondary.opacity(0.5))
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(WelcomeCardSurface(selected: selected))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.title). \(option.subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Page two

    /// Whether the answer has a second page: someone raised Muslim is offered nothing to switch on, so
    /// the question is the whole of it for them.
    private func hasSuggestions(_ background: UserBackground?) -> Bool {
        guard let background else { return false }
        return background != .raised
    }

    private var tailoredPage: some View {
        let background = choice ?? .revert
        return VStack(spacing: 22) {
            WelcomeHeader(systemImage: "hand.wave.fill",
                          title: background == .exploring ? String(localized: "Welcome") : String(localized: "Ahlan wa sahlan"),
                          text: String(localized: "Start Here, at the top of the Islam tab, shows you where to begin."))

            suggestions(for: background)
        }
    }

    private func suggestions(for background: UserBackground) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("WORTH TURNING ON")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)

            #if HAS_QURAN
            suggestionToggle(String(localized: "Transliteration under the Arabic"),
                             String(localized: "The Quran in Latin letters, for reading along."),
                             isOn: $transliteration)
            #endif

            #if HAS_ADHAN
            suggestionToggle(String(localized: "What each prayer's name means"),
                             String(localized: "Notifications that read \u{201C}Time for Maghrib (sunset)\u{201D}."),
                             isOn: $englishMeanings)

            if background == .exploring {
                suggestionToggle(String(localized: "Prayer-time notifications"),
                                 String(localized: "Off if you are only here to read."),
                                 isOn: $prayerNotifications)
            }
            #endif

            // No "Open the app on the Islam tab" switch here any more (Abu, 2026-09-25): which tab
            // the app opens on is chosen in one place only, Appearance > Look and Feel. Finishing the
            // welcome as a learner still lands on the Islam tab this once (`finish`).
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WelcomeCardSurface())
    }

    private func suggestionToggle(_ title: String, _ detail: String, isOn: Binding<Bool>) -> some View {
        SettingsToggle(title, caption: detail, isOn: isOn)
    }

    // MARK: Actions

    /// Continue (then Get Started or Start Learning) with Skip under it, and Back beside Skip on the
    /// tailored page. The welcome's bar (WelcomePages.swift), so every page of it ends the same way.
    private var actions: WelcomeActionBar {
        WelcomeActionBar(
            primaryTitle: primaryTitle,
            primaryEnabled: choice != nil,
            primaryAction: {
                seedSuggestions()
                if page == 0, hasSuggestions(choice), !isOneStep {
                    // No `withAnimation`: the steps' transitions carry their own timing, out then in
                    // (WelcomePages.swift, `welcomePage`), and the bar animates itself.
                    page = 1
                } else {
                    finish(saving: true)
                }
            },
            secondaryTitle: String(localized: "Skip"),
            secondaryIdentifier: "welcomeSkip",
            secondaryAction: {
                if page == 0 {
                    finish(saving: false)
                } else {
                    finish(saving: true, applyingSuggestions: false)
                }
            },
            backAction: page == 0 ? nil : {
                page = 0
            }
        )
    }

    private var primaryTitle: String {
        guard page == 1 else {
            // The question is the last step for an answer with no second page: a sheet is then done.
            return presentedAsSheet && choice != nil && !hasSuggestions(choice) ? String(localized: "Done") : String(localized: "Continue")
        }
        if presentedAsSheet { return String(localized: "Done") }
        return choice?.landsOnIslamTab == true ? String(localized: "Start Learning") : String(localized: "Get Started")
    }

    /// The suggestions open on the reader's OWN settings. A new install has none worth keeping, so
    /// for it (and only it) the two reading aids start switched on; the transliteration not for a reader of
    /// the Arabic script, who has no use for Latin letters under it.
    private func seedSuggestions() {
        guard !didSeedSuggestions else { return }
        didSeedSuggestions = true
        #if HAS_QURAN
        transliteration = settings.showTransliteration || (isNewInstall && !AppLanguage.isArabicScript)
        #endif
        #if HAS_ADHAN
        englishMeanings = settings.prayerNotificationEnglishNames || isNewInstall
        prayerNotifications = settings.notificationFajr || settings.notificationDhuhr || settings.notificationAsr
            || settings.notificationMaghrib || settings.notificationIsha
        prayerNotificationsWereOn = prayerNotifications
        #endif
    }

    /// `applyingSuggestions` false is Skip on the tailored page: the answer is kept, the page's toggles
    /// and its jump to the Islam tab are not.
    private func finish(saving: Bool, applyingSuggestions: Bool = true) {
        if saving, let choice {
            settings.userBackground = choice
            if choice.wantsStartHere { settings.startHereHidden = false }
        }
        if saving, applyingSuggestions, let choice {
            if choice != .raised {
                #if HAS_QURAN
                if transliteration != settings.showTransliteration { settings.showTransliteration = transliteration }
                #endif
                #if HAS_ADHAN
                if englishMeanings != settings.prayerNotificationEnglishNames { settings.prayerNotificationEnglishNames = englishMeanings }
                #endif
            }
            #if HAS_ADHAN
            if choice == .exploring, !prayerNotifications {
                settings.notificationFajr = false
                settings.notificationSunrise = false
                settings.notificationDhuhr = false
                settings.notificationAsr = false
                settings.notificationMaghrib = false
                settings.notificationIsha = false
            } else if choice == .exploring, prayerNotifications, !prayerNotificationsWereOn {
                // The switch, turned on from off, did nothing: on a replay of the welcome with every
                // prayer's notification off it showed off, took the tap and changed no setting
                // (2026-12-26). The five prayers; Sunrise is no prayer and stays as it was.
                settings.notificationFajr = true
                settings.notificationDhuhr = true
                settings.notificationAsr = true
                settings.notificationMaghrib = true
                settings.notificationIsha = true
            }
            #endif
        }

        if presentedAsSheet {
            dismiss()
            return
        }
        if embedded {
            // A page of the welcome: the splash moves on, and the standalone stage never follows.
            settings.aboutYouVersionSeen = Settings.aboutYouCurrentVersion
        } else {
            // Ends the root stage: `RootAppearance` sees the version and the cover fades away.
            withAnimation {
                settings.aboutYouVersionSeen = Settings.aboutYouCurrentVersion
            }
        }
        if saving, applyingSuggestions, choice?.landsOnIslamTab == true {
            AppNavigation.shared.openIslam(.tab)
        }
        onFinished?()
    }

    // MARK: Backdrop

    /// The splash's whisper of the accent at the top, over an opaque ground: this is a cover, and
    /// the tabs are mounted beneath it.
    private var backdrop: some View {
        ZStack(alignment: .top) {
            Color(UIColor.systemBackground)

            RadialGradient(
                colors: [accent.opacity(isDarkMode ? 0.22 : 0.14), .clear],
                center: .top,
                startRadius: 10,
                endRadius: 380
            )
            .frame(height: 420)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// "-aboutYouPick <raw>" preselects an answer and "-aboutYouPage 2" lands on the second page
    /// (DEBUG; screenshots without a tap).
    private func applyDebugArguments() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-aboutYouPick"), arguments.indices.contains(index + 1),
           let picked = UserBackground(rawValue: arguments[index + 1]) {
            choice = picked
        }
        if let index = arguments.firstIndex(of: "-aboutYouPage"), arguments.indices.contains(index + 1),
           arguments[index + 1] == "2", hasSuggestions(choice) {
            seedSuggestions()
            page = 1
        }
        #endif
    }
}

// MARK: - Settings: About You

/// The answer, changeable: a row of the Settings tab, under Your Progress.
struct AboutYouSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var showWelcome = false

    var body: some View {
        List {
            Group {
                Section(header: Text("WHICH DESCRIBES YOU BEST"),
                        footer: Text("It decides only what \(AppIdentifiers.displayName) suggests, such as the Start Here guide on the Islam tab. Nothing in the app is locked or hidden by it.")) {
                    ForEach(UserBackground.allCases) { option in
                        choiceRow(title: option.title, subtitle: option.subtitle, systemImage: option.systemImage,
                                  selected: settings.userBackground == option) {
                            settings.userBackground = option
                            if option.wantsStartHere { settings.startHereHidden = false }
                        }
                    }

                    choiceRow(title: String(localized: "Prefer not to say"), subtitle: String(localized: "No suggestions are tailored."), systemImage: "hand.raised.fill",
                              selected: settings.userBackground == nil) {
                        settings.userBackground = nil
                    }
                }

                if settings.userBackground?.wantsStartHere == true {
                    Section(header: Text("START HERE"),
                            footer: Text("It ticks off each step as you open it. It does not change which tab the app opens on.")) {
                        // Was "Start Here on the Islam Tab", which reads as "start the app on
                        // the Islam tab" (Abu read it that way himself, 2026-09-21). It shows a
                        // guide; the opening tab is Appearance > Look and Feel's picker, which
                        // is its only home now (Abu, 2026-09-25: "remove open the app on in
                        // about you, only keep that for the looks one"). The settings switch
                        // (haptic, flagged page animation) like every other switch in Settings.
                        SettingsToggle(String(localized: "Show the Start Here Guide"),
                                       caption: String(localized: "A short guided path atop the Islam tab"),
                                       isOn: Binding(
                                           get: { !settings.startHereHidden },
                                           set: { settings.startHereHidden = !$0 }
                                       ))
                    }
                }

                Section(header: Text("WELCOME")) {
                    Button {
                        settings.hapticFeedback()
                        showWelcome = true
                    } label: {
                        Label("Replay the Welcome Tutorial", systemImage: "arrow.counterclockwise")
                    }
                    .tint(settings.accentColor.color)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("About You")
        .sheet(isPresented: $showWelcome) {
            SheetNavigationContainer {
                AboutYouView(presentedAsSheet: true)
                    .navigationBarTitleDisplayMode(.inline)
                    .sheetDismissToolbar()
            }
        }
    }

    private func choiceRow(title: String, subtitle: String, systemImage: String, selected: Bool,
                           select: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { select() }
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: systemImage)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                }
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The Settings tab's row for it, under Your Progress. Islam Settings carries the same row in its
/// own two colors (Abu, 2026-09-20: "allow me to change my tutorial somewhere in settings"; the
/// guide it switches on lives on the Islam tab, so that is where he looked). One screen, two doors.
struct AboutYouSettingsRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    var tint: Color? = nil
    var secondaryTint: Color? = nil

    var body: some View {
        NavigationLink(destination: LazyDestination { AboutYouSettingsView() }) {
            SettingsRowLabel(title: String(localized: "About You"), systemImage: "person.crop.circle.fill",
                             // Short on purpose: this column outranks the value, and a longer caption squeezed the
                             // answer beside it ("Just getting started") down to a single dot.
                             subtitle: String(localized: "Start Here, welcome tutorial"),
                             tint: tint, secondaryTint: secondaryTint,
                             value: settings.userBackground?.title)
        }
        .tint(settings.accentColor.color)
    }
}

extension SettingsSearchEntry {
    static let aboutYouEntries: [SettingsSearchEntry] = [
        .init(title: "About You", path: "Settings", keywords: "born raised muslim revert convert new beginner non muslim learning welcome onboarding tutorial intro change answer start here guide who are you background", destination: .aboutYou),
        .init(title: "Replay the Welcome Tutorial", path: "Settings → About You", keywords: "tutorial onboarding welcome replay again redo intro walkthrough", destination: .aboutYou),
        .init(title: "Show the Start Here Guide", path: "Settings → About You", keywords: "start here guide beginner path steps islam tab hide show learn", destination: .aboutYou),
    ]
}
#endif
