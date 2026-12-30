// The welcome's own questions, in Al-Islam alone (Abu, 2026-12-29: "make sure splash screen asks main questions like
// accent color and sky lighten up or not and list or page mode and font and translations and stuff"): the first page
// under the sky of the hour, Color and Sky, List or Pages, Arabic Font and Translation. SplashScreen.swift runs them
// between About You and the permissions.
//
// Every page is a picture that changes under the finger, and its choices below it. The picture is made of the app's
// own parts (the drawn sky, the reader's row, the settings pages' tiles), so it cannot promise what the app does not
// do. A good answer is already picked, Skip puts back what the page opened on, and everything finer is in Settings.
#if os(iOS) && HAS_ICLOUD_BACKUP
import SwiftUI

// MARK: - The page

/// A question: its title and one line, a picture, the choices, and the bar.
private struct WelcomeQuestionPage<Content: View>: View {
    let title: String
    let text: String
    let onContinue: () -> Void
    let onSkip: () -> Void
    let onBack: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    WelcomeHeader(title: title, text: text)
                    content()
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }

            WelcomePageBar(bar: WelcomeActionBar(
                primaryTitle: String(localized: "Continue"),
                primaryAction: onContinue,
                secondaryTitle: String(localized: "Skip"),
                secondaryIdentifier: "welcomeSkip",
                secondaryAction: onSkip,
                backAction: onBack
            ))
        }
    }
}

// MARK: - Salaam

/// The first page: the greeting in the sky of this hour, over the app's own skyline, and what the app promises under
/// it. On a new device that finds a backup in the person's iCloud, the backup is offered here instead: it answers
/// every question the walk asks, so taking it goes straight to the permissions.
struct WelcomeSalaamPage<Promises: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var manager = CloudBackupManager.shared

    /// How much of the sky stands above the text (the page starts under the bar).
    let skyHeight: CGFloat
    /// Someone who has the app already: their choices are picked, and there is no backup to look for.
    let isReturning: Bool
    let onNext: () -> Void
    let onRestored: () -> Void
    @ViewBuilder let promises: () -> Promises

    @State private var found: CloudBackupManager.ProfileSummary?
    @State private var working = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    greeting
                        .frame(height: skyHeight, alignment: .top)
                        .background(GeometryReader { geo in
                            Color.clear.preference(key: WelcomeSkyOffset.self, value: geo.frame(in: .named(WelcomeSkyOffset.space)).minY)
                        })

                    WelcomeHeader(title: title, text: text)

                    if let found {
                        backupCard(found)
                    } else if !isReturning {
                        promises()
                    }
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .padding(.bottom, 12)
            }
            .coordinateSpace(name: WelcomeSkyOffset.space)

            WelcomePageBar(bar: bar)
        }
        .animation(.easeInOut(duration: 0.3), value: found)
        .task {
            guard !isReturning, !manager.isEnabled, await manager.refreshAccountStatus() else { return }
            let others = ((try? await manager.listProfiles()) ?? []).filter { !$0.isNewerThanThisApp }
            found = others.first { $0.deviceKind == CloudDevice.kind } ?? others.first
        }
    }

    private var title: String {
        if found != nil { return String(localized: "Welcome back") }
        return isReturning ? String(localized: "A few quick choices") : String(localized: "Welcome to \(AppIdentifiers.displayName)")
    }

    private var text: String {
        if found != nil { return String(localized: "Your backup is in your iCloud. Use it, and everything is as you left it.") }
        return isReturning
            ? String(localized: "What you have now is already picked. Nothing changes unless you change it.")
            : String(localized: "Prayer times, the Quran, hadith and more, in one place.")
    }

    /// On the sky, so white whatever the phone's appearance.
    private var greeting: some View {
        VStack(spacing: 2) {
            Text(verbatim: "ٱلسَّلَامُ عَلَيكُم".shownTashkeel)
                .font(Font.arabic(settings.nonQuranArabicFontName, size: 44))
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
            // The Arabic greeting above already says it in Arabic.
            if !AppLanguage.isArabicScript {
                Text("Assalamu Alaikum")
                    .font(.title3.weight(.semibold))
            }
        }
        // White on the sky, so it has to stay on the sky, whatever the text size.
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 8, y: 1)
        .padding(.top, 22)
        .accessibilityElement(children: .combine)
    }

    private func backupCard(_ backup: CloudBackupManager.ProfileSummary) -> some View {
        VStack(spacing: 10) {
            CloudProfileCard(profile: backup, isOwn: false, selected: true)
            let others = manager.profiles.filter { $0.id != backup.id && !$0.isNewerThanThisApp }
            if !others.isEmpty {
                Menu {
                    ForEach(others) { other in Button(other.nickname) { found = other } }
                } label: {
                    Text("Choose Another Backup")
                        .font(.subheadline)
                        .frame(minHeight: 32)
                }
                .disabled(working)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var bar: WelcomeActionBar {
        guard let found else {
            return WelcomeActionBar(primaryTitle: String(localized: "Get Started"), primaryAction: onNext, holdsSecondaryRow: true)
        }
        return WelcomeActionBar(
            primaryTitle: String(localized: "Use This Backup"),
            primaryBusy: working,
            primaryAction: { use(found) },
            secondaryTitle: String(localized: "Start Fresh"),
            secondaryIdentifier: "welcomeStartFresh",
            secondaryAction: onNext
        )
    }

    private func use(_ backup: CloudBackupManager.ProfileSummary) {
        working = true
        errorMessage = nil
        Task {
            do {
                try await manager.join(backup, isNew: true)
                onRestored()
            } catch {
                errorMessage = error.localizedDescription
            }
            working = false
        }
    }
}

/// How far the first page is scrolled (a large text size, a short phone): its sky, drawn under the pages, goes with it.
struct WelcomeSkyOffset: PreferenceKey {
    static let space = "welcomePages"
    static var defaultValue: CGFloat { 0 }
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value += nextValue() }
}

/// The sky of this hour over the reader's own skyline, the sun (or the moon) coming up behind it as the welcome opens.
struct WelcomeSky: View {
    let height: CGFloat
    /// The status bar and the dots above the pages: the greeting stands the same way under them on every phone,
    /// however tall the sky.
    let topInset: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen: CGFloat = 0

    /// The prayer whose colors the sky wears now, by the clock: no location is known yet.
    static var prayer: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 4..<6: return "Fajr"
        case 6..<9: return "Shurooq"
        case 9..<15: return "Dhuhr"
        case 15..<17: return "Asr"
        case 17..<20: return "Maghrib"
        default: return "Isha"
        }
    }

    private static let ground: CGFloat = 0.9

    /// How far down to the ground the sun and the moon stand. The moon grows with the sky (0.16 of its height), so in
    /// the returning reader's taller one it has to stand higher to clear the greeting, whose letters begin 44 points
    /// under the dots.
    private var high: CGFloat {
        min(0.34, (topInset + 34 - height * 0.08) / (height * Self.ground))
    }

    var body: some View {
        // Above the greeting and to its side, over the mosque: written across the sun, the greeting could not be read.
        SettingsSkyPicture(prayer: Self.prayer, style: Settings.shared.skylineStyle, ground: Self.ground, sunSize: 34,
                           high: UnitPoint(x: 0.84, y: high), risen: risen)
            .frame(height: height)
            // The ground melts into the page under it.
            .mask(LinearGradient(stops: [.init(color: .black, location: Self.ground), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { risen = 1; return }
                withAnimation(.easeOut(duration: 1.6).delay(0.4)) { risen = 1 }
            }
    }
}

// MARK: - Color and Sky

struct WelcomeLookPage: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @Environment(\.appearance) private var appearance

    let onFinished: () -> Void
    let onBack: () -> Void

    /// What the page opened on, which Skip puts back.
    @State private var before: (accent: AccentColor, sky: Bool, fills: Bool)?

    var body: some View {
        WelcomeQuestionPage(
            title: String(localized: "Make it yours"),
            text: String(localized: "Pick a color, and whether the sky fills your prayer times."),
            onContinue: onFinished,
            onSkip: { restore(); onFinished() },
            onBack: onBack
        ) {
            AdhanTabPicture(fills: skyFills.wrappedValue)
                .animation(.easeInOut(duration: 0.35), value: skyFills.wrappedValue)

            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    ForEach(colors, id: \.self) { swatch($0) }
                }
                Text(settings.accentColor == .multicolor ? String(localized: "Multicolor: each tab has its own color") : settings.accentColor.displayName)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(WelcomeCardSurface())

            SettingsToggle(String(localized: "Sky Fills the Screen"), caption: String(localized: "The whole Adhan tab wears the sky"), isOn: skyFills)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(WelcomeCardSurface())
        }
        .onAppear {
            if before == nil { before = (settings.accentColor, adhanSettings.showSkyView, adhanSettings.skyFillsAdhanTab) }
        }
    }

    /// The colors that fit one line; the other six, and a color of one's own, are in Settings. One of those already in
    /// use stands last, so what is chosen is always on the page.
    private var colors: [AccentColor] {
        var list: [AccentColor] = [.green, .yellow, .orange, .pink, .purple, .blue]
        if AccentColor.offersMulticolor { list.insert(.multicolor, at: 0) }
        let own = before?.accent ?? settings.accentColor
        if !list.contains(own) { list[list.count - 1] = own }
        return list
    }

    /// Filling the screen needs the sky itself on; without it the card keeps whatever it had.
    private var skyFills: Binding<Bool> {
        Binding(get: { adhanSettings.showSkyView && adhanSettings.skyFillsAdhanTab }, set: { fills in
            if fills, !adhanSettings.showSkyView { adhanSettings.showSkyView = true }
            adhanSettings.skyFillsAdhanTab = fills
        })
    }

    private func swatch(_ color: AccentColor) -> some View {
        let isChosen = settings.accentColor == color
        return Button {
            guard !isChosen else { return }
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.25)) { settings.accentColor = color }
        } label: {
            Group {
                if color == .multicolor {
                    Circle().fill(AngularGradient(gradient: Gradient(stops: Self.tabStops), center: .center, angle: .degrees(-90)))
                } else {
                    Circle().fill(color == .custom ? color.color : color.swatchColor)
                }
            }
            .frame(width: 30, height: 30)
            .overlay(Circle().stroke(isChosen ? Color.primary : .clear, lineWidth: 2).padding(-4))
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(color.displayName)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private static let tabStops: [Gradient.Stop] = {
        let colors = AccentColor.placeSwatches
        return colors.enumerated().flatMap { index, color in
            [Gradient.Stop(color: color, location: Double(index) / Double(colors.count)),
             Gradient.Stop(color: color, location: Double(index + 1) / Double(colors.count))]
        }
    }()

    private func restore() {
        guard let before else { return }
        if settings.accentColor != before.accent { settings.accentColor = before.accent }
        if adhanSettings.showSkyView != before.sky { adhanSettings.showSkyView = before.sky }
        if adhanSettings.skyFillsAdhanTab != before.fills { adhanSettings.skyFillsAdhanTab = before.fills }
    }
}

/// The Adhan tab on a phone: the sky behind the whole screen or in its card alone, the prayers as the reader's layout
/// arranges them, and the tab bar in the accent, or in every tab's own.
struct AdhanTabPicture: View {
    let fills: Bool

    /// The Adhan tab's own layout (`PrayerList`).
    @AppStorage("prayerDisplayModeV2") private var layout = PrayerList.PrayerDisplayMode.standard.rawValue
    @Environment(\.appearance) private var appearance

    /// Drawn at the size the settings pages' little pictures are, then enlarged: their lines and dots stay in step.
    private static let size = CGSize(width: 132, height: 188)
    private static let scale: CGFloat = 1.5

    private static let tabs: [(symbol: String, color: Int?)] = [(NewerSymbol.named("mecca"), 0), ("character.book.closed.ar", 1), ("books.vertical", 2), ("moon.stars", 3), ("gearshape", nil)]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        screen
            .frame(width: Self.size.width, height: Self.size.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.28), lineWidth: 1.5))
            .scaleEffect(Self.scale)
            .frame(width: Self.size.width * Self.scale, height: Self.size.height * Self.scale)
            .modifier(AdhanPlace())
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(fills ? "The Adhan tab with the sky behind it" : "The Adhan tab with the sky in its card")
    }

    private var screen: some View {
        let sky = WelcomeSky.prayer
        return ZStack {
            Color(UIColor.systemGroupedBackground)
            SettingsSkyPicture(prayer: sky, style: nil, ground: 1).opacity(fills ? 1 : 0)

            VStack(spacing: 7) {
                Text(AppLanguage.adhanTab)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(fills ? Color.white : .primary)
                    .padding(.top, 9)

                ZStack {
                    SettingsSkyPicture(prayer: sky, style: Settings.shared.skylineStyle, ground: 0.66, bare: fills)
                    MiniCountdown(onSky: true, overSkyline: true)
                }
                .frame(height: 66)
                .background(card)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                MiniPrayerTimes(layout: PrayerList.PrayerDisplayMode(rawValue: layout) ?? .standard, rows: 2, light: fills)
                    .padding(5)
                    .frame(maxWidth: .infinity)
                    .background(card)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Spacer(minLength: 0)
                tabBar
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 7)
        }
    }

    private var card: Color { fills ? .black.opacity(0.22) : Color(UIColor.secondarySystemGroupedBackground) }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Self.tabs.indices, id: \.self) { index in
                let tab = Self.tabs[index]
                Image(systemName: tab.symbol)
                    .symbolVariant(.fill)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(ink(tab.color, isFirst: index == 0))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 21)
        .background(Capsule().fill(Color(UIColor.systemBackground).opacity(fills ? 0.82 : 1)))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75))
    }

    /// The Adhan tab is the one open; under Multicolor the others show the color each opens in.
    private func ink(_ color: Int?, isFirst: Bool) -> Color {
        if appearance.multicolor, let color { return AccentColor.placeSwatches[color] }
        return isFirst ? appearance.accent : .secondary
    }

    /// The accent the Adhan tab wears, which under Multicolor is its own gold.
    private struct AdhanPlace: ViewModifier {
        func body(content: Content) -> some View { content.environment(\.accentPlace, .adhan) }
    }
}

// MARK: - List or Pages

struct WelcomeReadingPage: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let onFinished: () -> Void
    let onBack: () -> Void

    /// Written when the page ends: the Quran tab, already standing behind the welcome, would open and close its
    /// reader under every tap.
    @State private var pages = Settings.shared.quranPageMode

    var body: some View {
        WelcomeQuestionPage(
            title: String(localized: "How do you like to read?"),
            text: String(localized: "Switch any time from the book at the top of the Quran."),
            onContinue: {
                if quranDisplay.quranPageMode != pages { quranDisplay.quranPageMode = pages }
                onFinished()
            },
            onSkip: onFinished,
            onBack: onBack
        ) {
            SettingsChoiceTiles([.init(false, String(localized: "List")), .init(true, String(localized: "Pages"))],
                                selected: pages, choose: { pages = $0 }) { pages in
                ReaderPicture(pages: pages)
            }
            Text(pages ? String(localized: "The pages of the printed mushaf, turned like a book.") : String(localized: "One ayah after another, each with its translation."))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Al-Fatihah in the reader's own face, as the list or as a page of the mushaf.
struct ReaderPicture: View {
    let pages: Bool

    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Group {
            if pages { page } else { list }
        }
        // Half a phone wide unless there is more: its lines are longer than that, and would ask the tiles to stack.
        .frame(idealWidth: 140, maxWidth: .infinity)
        .frame(height: 268)
        .background(Color(UIColor.systemBackground))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
        .dynamicTypeSize(.large)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private var list: some View {
        VStack(spacing: 9) {
            ForEach(1..<5, id: \.self) { number in
                VStack(alignment: .trailing, spacing: 6) {
                    arabic(text(number), size: 14)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    // The translation under it.
                    VStack(alignment: .leading, spacing: 3.5) {
                        Capsule().fill(Color.primary.opacity(0.22)).frame(height: 3.5)
                        Capsule().fill(Color.primary.opacity(0.22)).frame(width: 62, height: 3.5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if number < 4 { Divider() }
            }
        }
        .padding(.horizontal, 10)
    }

    private var page: some View {
        let frame = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(appearance.accent.opacity(0.16))
                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(appearance.accent.opacity(0.7), lineWidth: 1))
                .frame(height: 18)
            arabic((1...7).map(text).joined(separator: " "), size: 14.5)
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .frame(maxHeight: .infinity)
        }
        .padding(8)
        .overlay(frame.strokeBorder(appearance.accent.opacity(0.7), lineWidth: 1.5))
        .padding(9)
    }

    private func arabic(_ text: String, size: CGFloat) -> some View {
        Text(verbatim: text)
            .font(Font.arabic(settings.fontArabic, size: size))
            .arabicFontDesign(custom: settings.fontArabic != Settings.systemArabicFontName)
            .foregroundColor(.primary)
            .environment(\.layoutDirection, .rightToLeft)
    }

    /// Ayah `number` of Al-Fatihah with its number, from the Quran itself.
    private func text(_ number: Int) -> String {
        guard let ayah = QuranData.shared.ayah(surah: 1, ayah: number) else { return " " }
        return ayah.displayArabicText(surahId: 1, clean: settings.cleanArabicText, qiraahOverride: "")
            + AyahNumberGlue.suffix(AyahNumberGlue.number(number))
    }
}

// MARK: - Arabic Font and Translation

struct WelcomeWordsPage: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var store = QuranTranslationStore.shared
    @Environment(\.appearance) private var appearance

    let onFinished: () -> Void
    let onBack: () -> Void

    private struct Choices {
        let face: String
        let translation: String
        let saheeh, clear, transliteration, arabic: Bool
    }

    /// What the page opened on, which Skip puts back.
    @State private var before: Choices?
    @State private var showsLanguages = false
    /// Room for the tallest face with its transliteration and translation.
    @ScaledMetric(relativeTo: .body) private var previewHeight: CGFloat = 210

    var body: some View {
        WelcomeQuestionPage(
            title: String(localized: "The Quran, your way"),
            text: String(localized: "The Arabic you read best, and its meaning under it."),
            onContinue: onFinished,
            onSkip: { restore(); onFinished() },
            onBack: onBack
        ) {
            // Al-Ikhlas: one line in every face, so the faces and the switch under it stay where the finger found them.
            QuranReadingPreview(surahNumber: 112, ayahNumber: 1)
                .padding(.vertical, 6)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: previewHeight)
                .background(WelcomeCardSurface())
                .animation(.easeInOut(duration: 0.25), value: quranDisplay.fontArabic)

            ArabicFaceTiles(faces: [(Settings.hafsUthmaniFontName, String(localized: "Uthmani"), Settings.hafsUthmaniFontName),
                                    (Settings.indopakFontName, String(localized: "Indopak"), Settings.indopakFontName),
                                    (Settings.hijaziFontName, String(localized: "Hijazi"), Settings.currentHijaziFontName),
                                    (Settings.kufiFontName, String(localized: "Kufi"), Settings.kufiFontName),
                                    (Settings.systemArabicFontName, String(localized: "Basic"), Settings.systemArabicFontName)],
                            selected: Settings.pickerFaceName(for: quranDisplay.fontArabic),
                            choose: { quranDisplay.fontArabic = $0 })

            VStack(spacing: 0) {
                translationMenu
                if !AppLanguage.isArabicScript {
                    Divider()
                    SettingsToggle(String(localized: "Show Transliteration"), caption: String(localized: "The Arabic in Latin letters, for reading along"),
                                   isOn: $quranDisplay.showTransliteration)
                        .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 14)
            .background(WelcomeCardSurface())
        }
        .onAppear {
            if before == nil {
                before = Choices(face: quranDisplay.fontArabic, translation: quranDisplay.quranTranslationID,
                                 saheeh: quranDisplay.showEnglishSaheeh, clear: quranDisplay.showEnglishMustafa,
                                 transliteration: quranDisplay.showTransliteration, arabic: quranDisplay.showArabicText)
            }
        }
        .sheet(isPresented: $showsLanguages) {
            SheetNavigationContainer { TranslationLanguagesView().sheetDismissToolbar() }
        }
    }

    // MARK: Translation

    private var chosen: QuranTranslation? { QuranTranslation.find(quranDisplay.quranTranslationID) }

    private var translationMenu: some View {
        Menu {
            if let own = QuranTranslation.suggested {
                choice(own.languageInfo.displayName, isOn: chosen?.language == own.language) { store.choose(own) }
            }
            choice("Saheeh International", isOn: chosen == nil && quranDisplay.showEnglishSaheeh) { readEnglish(saheeh: true) }
            choice(String(localized: "The Clear Quran"), isOn: chosen == nil && quranDisplay.showEnglishMustafa) { readEnglish(saheeh: false) }
            Divider()
            Button("Another Language…") { showsLanguages = true }
            choice(String(localized: "Arabic Only"), isOn: chosen == nil && !quranDisplay.showEnglishSaheeh && !quranDisplay.showEnglishMustafa) { readEnglish(saheeh: nil) }
        } label: {
            HStack(spacing: 6) {
                Text("Translation")
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
                Text(translationName)
                    .foregroundColor(appearance.accent)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("welcomeTranslation")
    }

    private func choice(_ name: String, isOn: Bool, choose: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.25), choose)
        } label: {
            if isOn { Label(name, systemImage: "checkmark") } else { Text(name) }
        }
    }

    private var translationName: String {
        if let chosen { return chosen.isEnglish ? chosen.translator : chosen.languageInfo.displayName }
        switch (quranDisplay.showEnglishSaheeh, quranDisplay.showEnglishMustafa) {
        case (true, true): return QuranLanguage.english.displayName
        case (true, false): return "Saheeh International"
        case (false, true): return String(localized: "The Clear Quran")
        case (false, false): return String(localized: "Arabic Only")
        }
    }

    /// One of the two English translations the app carries, or none.
    private func readEnglish(saheeh: Bool?) {
        quranDisplay.showEnglishSaheeh = saheeh == true
        quranDisplay.showEnglishMustafa = saheeh == false
        store.choose(nil)
        if saheeh == nil { quranDisplay.showArabicText = true }
    }

    private func restore() {
        guard let before else { return }
        if quranDisplay.fontArabic != before.face { quranDisplay.fontArabic = before.face }
        if quranDisplay.showEnglishSaheeh != before.saheeh { quranDisplay.showEnglishSaheeh = before.saheeh }
        if quranDisplay.showEnglishMustafa != before.clear { quranDisplay.showEnglishMustafa = before.clear }
        if quranDisplay.showTransliteration != before.transliteration { quranDisplay.showTransliteration = before.transliteration }
        if quranDisplay.quranTranslationID != before.translation { store.choose(QuranTranslation.find(before.translation)) }
        if quranDisplay.showArabicText != before.arabic { quranDisplay.showArabicText = before.arabic }
    }
}

// MARK: - What makes it special

/// The welcome's very last page (Abu, 2026-12-30: "Mention some of the big cool unique features at the very end"): six
/// things worth trying, each a small picture and one line, and where the rest are. It asks nothing, so it has no Skip.
/// It follows the iCloud page, which is a stage of its own (CloudBackupViews.swift); where that page is not shown, it is
/// the last page of the walk itself (SplashScreen.swift).
struct WelcomeFeatures: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                WelcomeHeader(title: String(localized: "What makes \(AppIdentifiers.displayName) special"),
                              text: String(localized: "A few things to try first. The rest are in Settings, under Tips & Tricks."))
                SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, alignment: .top) {
                    ForEach(WelcomeFeature.allCases) { WelcomeFeatureTile(feature: $0) }
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }

    static func bar(onFinished: @escaping () -> Void, onBack: (() -> Void)?) -> WelcomeActionBar {
        WelcomeActionBar(primaryTitle: String(localized: "Start Exploring"), primaryAction: onFinished, backAction: onBack, holdsSecondaryRow: true)
    }
}

/// The page inside the splash, which draws the bar.
struct WelcomeFeaturesPage: View {
    let onFinished: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            WelcomeFeatures()
            WelcomePageBar(bar: WelcomeFeatures.bar(onFinished: onFinished, onBack: onBack))
        }
    }
}

private enum WelcomeFeature: CaseIterable, Identifiable {
    case words, readings, chains, nagging, flight, models

    var id: Self { self }

    /// The tab it lives on, whose color it wears under Multicolor.
    var place: AccentPlace {
        switch self {
        case .words, .readings: return .quran
        case .chains: return .hadith
        case .nagging, .flight, .models: return .adhan
        }
    }

    var title: String {
        switch self {
        case .words: return String(localized: "Word Study")
        case .readings: return String(localized: "The 10 Qiraat")
        case .chains: return String(localized: "Chains of Narrators")
        case .nagging: return String(localized: "Nagging Mode")
        case .flight: return String(localized: "Flight Mode")
        case .models: return ARAvailability.offersLiveViews ? String(localized: "Qiblah in AR") : String(localized: "Kaaba in 3D")
        }
    }

    var text: String {
        switch self {
        case .words: return String(localized: "Tap a word twice for its meaning and its root.")
        case .readings: return String(localized: "See who reads each word, and how.")
        case .chains: return String(localized: "Follow a hadith back, name by name.")
        case .nagging: return String(localized: "Keeps asking if you prayed until you answer.")
        case .flight: return String(localized: "Prayer times that follow your plane.")
        case .models:
            return ARAvailability.offersLiveViews
                ? String(localized: "A line on your floor, and the Kaaba in your room.")
                : String(localized: "Turn it over and tap a name")
        }
    }
}

private struct WelcomeFeatureTile: View {
    let feature: WelcomeFeature

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            WelcomeFeaturePicture(feature: feature)
                .padding(.bottom, 6)
            Text(feature.title)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(feature.text)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(WelcomeCardSurface())
        .accessibilityElement(children: .combine)
    }
}

/// The feature drawn small, in the color of its tab.
private struct WelcomeFeaturePicture: View {
    let feature: WelcomeFeature

    var body: some View {
        WelcomeFeatureDrawing(feature: feature)
            .frame(maxWidth: .infinity)
            .frame(height: 68)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .environment(\.accentPlace, feature.place)
            .environment(\.layoutDirection, .leftToRight)
            .dynamicTypeSize(.large)
            .accessibilityHidden(true)
    }
}

private struct WelcomeFeatureDrawing: View {
    let feature: WelcomeFeature

    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance

    var body: some View {
        ZStack {
            ground.opacity(0.16)
            switch feature {
            case .words: words
            case .readings: readings
            case .chains: chain
            case .nagging: question
            case .flight: flight
            case .models: kaaba
            }
        }
    }

    /// The tab's bright color under Multicolor: the Adhan tab's accent is a gold dark enough to read, and gray this thin.
    private var ground: Color {
        guard appearance.multicolor else { return appearance.accent }
        switch feature.place {
        case .quran: return AccentColor.placeSwatches[1]
        case .hadith: return AccentColor.placeSwatches[2]
        default: return AccentColor.placeSwatches[0]
        }
    }

    /// Al-Ikhlas 1 with its last word lit, and that word's root under it.
    private var words: some View {
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                ForEach(Array(Self.ikhlas.enumerated()), id: \.offset) { index, word in
                    let lit = index == Self.ikhlas.count - 1
                    arabic(word, size: 19)
                        .foregroundColor(lit ? appearance.accent : .primary)
                        .padding(.horizontal, lit ? 5 : 0)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(appearance.accent.opacity(lit ? 0.22 : 0)))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            HStack(spacing: 4) {
                ForEach(["أ", "ح", "د"], id: \.self) { letter in
                    Text(verbatim: letter)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(appearance.accent)
                        .frame(width: 18, height: 17)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(UIColor.systemBackground)))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 6)
    }

    private static let ikhlas: [String] = {
        guard let ayah = QuranData.shared.ayah(surah: 112, ayah: 1) else { return [] }
        return ayah.displayArabicText(surahId: 112, clean: false, qiraahOverride: "").split(separator: " ").map(String.init)
    }()

    /// Al-Fatihah 4: four of the ten imams read the first with a long a (Asim, al-Kisai, Yaqub and Khalaf), six the
    /// second. A dot for each.
    private var readings: some View {
        HStack(spacing: 8) {
            reading("مَٰلِكِ", imams: 4, tint: appearance.accent)
            reading("مَلِكِ", imams: 6, tint: .orange)
        }
        .padding(.horizontal, 8)
    }

    private func reading(_ word: String, imams: Int, tint: Color) -> some View {
        VStack(spacing: 5) {
            arabic(word, size: 21)
                .foregroundColor(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 3) {
                ForEach(0..<imams, id: \.self) { _ in Circle().fill(tint).frame(width: 5, height: 5) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color(UIColor.systemBackground)))
    }

    /// From the book back to the Prophet ﷺ, a narrator at a time.
    private var chain: some View {
        ZStack {
            Capsule().fill(appearance.accent.opacity(0.45)).frame(height: 2.5).padding(.horizontal, 12)
            HStack(spacing: 0) {
                link { Image(systemName: "book.closed.fill").font(.system(size: 11, weight: .semibold)) }
                ForEach(0..<3, id: \.self) { _ in
                    Spacer(minLength: 0)
                    link { Image(systemName: "person.fill").font(.system(size: 10, weight: .semibold)) }
                }
                Spacer(minLength: 0)
                Text(verbatim: "ﷺ")
                    .font(.system(size: 21))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(appearance.accent))
            }
        }
        .padding(.horizontal, 8)
    }

    private func link<Symbol: View>(@ViewBuilder _ symbol: () -> Symbol) -> some View {
        symbol()
            .foregroundColor(appearance.accent)
            .frame(width: 22, height: 22)
            .background(Circle().fill(Color(UIColor.systemBackground)))
            .overlay(Circle().strokeBorder(appearance.accent.opacity(0.7), lineWidth: 1.5))
    }

    /// The question on the Lock Screen, and the one after it.
    private var question: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(UIColor.systemBackground).opacity(0.55))
                .frame(height: 36)
                .padding(.horizontal, 10)
                .offset(y: 7)
            banner.offset(y: -4)
        }
        .padding(.horizontal, 8)
    }

    private var banner: some View {
        HStack(spacing: 6) {
            Image(AppIdentifiers.appName)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
            Text("Did you pray \("Asr".prayerDisplay)?")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .padding(7)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(UIColor.systemBackground)))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75))
    }

    private var flight: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Maghrib", style: nil, ground: 1)
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                Path { path in
                    path.move(to: CGPoint(x: w * 0.1, y: h * 0.8))
                    path.addQuadCurve(to: CGPoint(x: w * 0.9, y: h * 0.8), control: CGPoint(x: w * 0.5, y: -h * 0.22))
                }
                .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.75, lineCap: .round, dash: [3, 5]))
                ForEach([0.1, 0.9], id: \.self) { x in
                    Circle().fill(.white).frame(width: 6, height: 6).position(x: w * x, y: h * 0.8)
                }
                // The top of the curve: halfway to its control point.
                Image(systemName: "airplane")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                    .position(x: w * 0.5, y: h * 0.29)
            }
        }
    }

    /// The model's own picture, in a camera's frame where there is one to look through.
    private var kaaba: some View {
        Color.clear
            .overlay(SitePicture.whole(.kaaba).resizable().scaledToFill())
            .clipped()
            .overlay {
                if ARAvailability.offersLiveViews {
                    WelcomeFinder().stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .shadow(color: .black.opacity(0.35), radius: 2)
                        .padding(8)
                }
            }
    }

    private func arabic(_ text: String, size: CGFloat) -> some View {
        Text(verbatim: text)
            .font(Font.arabic(Settings.hafsUthmaniFontName, size: size))
            .arabicFontDesign(custom: true)
    }
}

/// The four corners of a viewfinder.
private struct WelcomeFinder: Shape {
    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 11
        var path = Path()
        for (x, y, dx, dy) in [(rect.minX, rect.minY, arm, arm), (rect.maxX, rect.minY, -arm, arm),
                               (rect.minX, rect.maxY, arm, -arm), (rect.maxX, rect.maxY, -arm, -arm)] {
            path.move(to: CGPoint(x: x + dx, y: y))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + dy))
        }
        return path
    }
}
#endif
