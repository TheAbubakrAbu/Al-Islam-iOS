#if os(iOS)
import SwiftUI

// The Qiraat Explorer's screen, rebuilt 2026-10-09 (Abu: "messy and hard to understand and is laggy
// and is ugly; also takes a second to load"). The data it stands on is in QiraatExplorer.swift (the
// word diff, the place index) and QiraatPlace.swift (a place worked out word by word).
//
// One question per place: which words of this ayah do the riwayat read differently, how, and who reads
// each way. The band at the top steps from place to place. Under it: the Hafs ayah with those words
// tinted; one card per word with every reading, its readers and, from the Quran.com reference, its
// meaning; the recordings; and, folded away, each riwayah's whole ayah. Compare Two puts two riwayat
// against each other in the same cards, kept to the words where the two part ways (it replaced the old
// Head-to-Head and By Surah modes, which were the same comparison twice).
//
// Speed. A place is built off the main thread with the riwayat in parallel (`QiraatPlaceBuilder`) and
// swapped in whole, without an animation, so a step costs the main thread one layout of a few short
// rows instead of an animated diff of nineteen ayah cards. The first place no longer waits for the
// place index and the packs one after another, and while it builds the screen says so rather than
// showing "read alike here".

struct QiraatExplorerView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Each riwayah's face (`quranArabicFontName(for:)`) and the reader's riwayah are read straight off
    /// `Settings` in the body. Observed, so a face or script change made in Settings while this page sits
    /// in the Quran tab's stack redraws it instead of waiting for the next tap here (2026-10-28).
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    enum Mode: String {
        /// Every riwayah at one place, against Hafs.
        case ayah
        /// Two chosen riwayat against each other, stepping through the places where THEY differ.
        case duel
    }

    @State private var mode: Mode
    @State private var surahID: Int
    @State private var hafsAyah: Int
    /// Opened at the constant first place (1:4), which the index confirms or corrects once it is in;
    /// Compare Two from a door looks for the first place where its two sides part ways.
    @State private var seekFirstPlace: Bool
    /// A surah picked in the place picker: Compare Two moves to its first place once that is known.
    @State private var seekInSurah = false
    /// The pair this screen was opened to compare (a narrator's page walks him against Hafs; the
    /// comparison sheet's Compare Two hands over its two sides), until the first build writes it.
    @State private var pendingPair: (a: String, b: String)?
    /// Opened from the reader's own comparison sheet, which already stands on the ayah: the door back
    /// to the reader would only stack a second copy of it.
    private let openedFromReader: Bool
    /// Counts builds, so a superseded build's `defer` cannot put away the spinner its successor raised.
    @State private var buildGeneration = 0

    @AppStorage("qiraatExplorerFontSize") private var fontSize: Double = 24
    /// Off: step by word-level changes (another word form, added or dropped letters, other vowels).
    /// On: every change, down to one letter's dots, hamzah or vowel.
    @AppStorage("qiraatExplorerEveryDifference") private var everyDifference = false
    /// Compare Two's sides, remembered across places and openings (Hafs against Warsh until the reader
    /// picks). Either may be Hafs (the empty tag).
    @AppStorage("qiraatExplorerDuelA") private var duelARaw: String = Settings.Riwayah.hafsTag
    @AppStorage("qiraatExplorerDuelB") private var duelBRaw: String = Settings.Riwayah.warsh
    /// Which riwayat may render text, read from its key rather than by observing all of Settings.
    @AppStorage("betaQiraatEnabled") private var betaQiraatEnabled = false
    /// The first-visit card closed (Abu, 2026-11-01: "make qiraat explorer ... very easy and navigable").
    @AppStorage("qiraatExplorerIntroSeen") private var introSeen = false

    @State private var place: QiraatPlace?
    @State private var duel: QiraatDuelPlace?
    @State private var duelNavigation: DuelBand?
    @State private var indexReady = QiraatPlacesStore.shared.isIndexLoaded
    @State private var showBusy = false
    @State private var showTexts = false
    @State private var showPicker = false
    @State private var showUnlock = false
    @State private var warmTask: Task<Void, Never>?
    @State private var bandMemo = BandMemo()

    private static let topRow = "explorer-top"
    private static let introRow = "explorer-intro"

    /// `ayah` in the reader's riwayah numbering (`originTag`); the explorer thinks in Hafs numbers.
    init(surah: Int, ayah: Int, originTag: String? = nil) {
        let anchor = QiraahComparison.hafsAnchor(surahID: surah, ayahNumber: ayah, tag: originTag, quranData: QuranData.shared)
        _mode = State(initialValue: .ayah)
        _surahID = State(initialValue: surah)
        _hafsAyah = State(initialValue: anchor)
        _seekFirstPlace = State(initialValue: false)
        openedFromReader = originTag != nil
        // The reader's comparison sheet built this very place (`QiraatPlaceCache`).
        _place = State(initialValue: Self.seeded(mode: .ayah, at: QiraatPlaceRef(surah: surah, ayah: anchor), pair: nil).place)
    }

    /// The comparison sheet's Compare Two door: the same ayah with the same two sides, so the walk
    /// goes on from the pair the reader was looking at rather than from the Explorer's last pair.
    init(surah: Int, ayah: Int, originTag: String?, duelA: String, duelB: String) {
        self.init(surah: surah, ayah: ayah, originTag: originTag)
        _mode = State(initialValue: .duel)
        _pendingPair = State(initialValue: (duelA, duelB))
        let anchor = QiraahComparison.hafsAnchor(surahID: surah, ayahNumber: ayah, tag: originTag, quranData: QuranData.shared)
        let seeded = Self.seeded(mode: .duel, at: QiraatPlaceRef(surah: surah, ayah: anchor), pair: (duelA, duelB))
        _place = State(initialValue: nil)
        _duel = State(initialValue: seeded.duel)
    }

    /// Opens where the Explorer was left, in the mode it was left in (Abu, 2026-11-30: "have it remember
    /// last thing I opened rather than always resetting to Fatiha"; `QiraatExplorerMemory`). The first
    /// visit opens All Riwayat on the first place in the Quran where a riwayah differs: al-Fatiha's
    /// مالك / ملك (1:4), the first place in every riwayah set, so it is a constant here and the index
    /// (parsed off the main thread beside the first build) only corrects it in the rare case it says
    /// otherwise.
    init() {
        self.init(mode: QiraatExplorerMemory.mode ?? .ayah)
    }

    /// Opens straight into a mode (the guide's two doors) where the Explorer was left; the first visit
    /// opens at the mode's first place. The place a door built as it came on screen (`prewarm`) is up on
    /// the first frame.
    init(mode: Mode) {
        let remembered = QiraatExplorerMemory.place
        _mode = State(initialValue: mode)
        _surahID = State(initialValue: remembered?.surah ?? 1)
        _hafsAyah = State(initialValue: remembered?.ayah ?? 4)
        _seekFirstPlace = State(initialValue: remembered == nil)
        openedFromReader = false
        if let remembered {
            let seeded = Self.seeded(mode: mode, at: remembered, pair: nil)
            _place = State(initialValue: seeded.place)
            _duel = State(initialValue: seeded.duel)
        }
    }

    /// Walks one riwayah against Hafs (a narrator's page in the Qiraat guide): Compare Two with Hafs on
    /// one side and the riwayah on the other, remembered exactly as if picked here.
    init(surahWalk tag: String) {
        self.init(mode: .duel)
        // A walk starts at the pair's first place, not where the Explorer was left.
        _surahID = State(initialValue: 1)
        _hafsAyah = State(initialValue: 4)
        _seekFirstPlace = State(initialValue: true)
        _place = State(initialValue: nil)
        _duel = State(initialValue: nil)
        // Applied by the first build (see `rebuild`), not here: a View initializer runs again on every
        // re-render of the pushing page (any Settings publish), and writing the defaults from it
        // snapped the pair the user had since picked back to Hafs and the narrator.
        _pendingPair = State(initialValue: (Settings.Riwayah.hafsTag, tag))
    }

    // MARK: Inputs

    private var accent: Color { appearance.accent }
    private var store: QiraatPlacesStore { QiraatPlacesStore.shared }

    /// Every riwayah whose text may render, Hafs excluded (it is the reference).
    private var enabledTags: [String] { store.enabledTags }

    private var duelA: String { Self.sideA(duelARaw, enabled: enabledTags) }

    /// The stored riwayah while it may render and is not side A, else the first other one.
    private var duelB: String { Self.sideB(duelBRaw, a: duelA, enabled: enabledTags) }

    private static func sideA(_ raw: String, enabled: [String]) -> String {
        let tag = Settings.Riwayah.canonicalTag(raw)
        return tag.isEmpty || enabled.contains(tag) ? tag : Settings.Riwayah.hafsTag
    }

    private static func sideB(_ raw: String, a: String, enabled: [String]) -> String {
        let tag = Settings.Riwayah.canonicalTag(raw)
        if (tag.isEmpty || enabled.contains(tag)) && tag != a { return tag }
        return enabled.first { $0 != a } ?? Settings.Riwayah.hafsTag
    }

    /// The riwayat a build reads: every enabled one, or Compare Two's sides other than Hafs.
    private var buildTags: [String] {
        mode == .duel ? [duelA, duelB].filter { !$0.isEmpty } : enabledTags
    }

    private var buildKey: String {
        "\(mode.rawValue)|\(surahID):\(hafsAyah)|\(everyDifference ? 1 : 0)|\(duelA)>\(duelB)|\(buildTags.joined(separator: ","))|\(betaQiraatEnabled ? 1 : 0)"
    }

    /// Changes when the content shows another place, which scrolls the list back to its top.
    private var shownKey: String {
        mode == .duel ? "duel|\(duel?.place.key ?? "")" : "all|\(place?.key ?? "")"
    }

    private var comparedSet: Set<String> {
        Set(enabledTags + [Settings.Riwayah.hafsTag])
    }

    private var lockedCount: Int {
        Settings.Riwayah.allOptions.count - enabledTags.count - 1
    }

    private func face(_ tag: String) -> String {
        Settings.shared.quranArabicFontName(for: tag)
    }

    private var customFace: Bool {
        Settings.shared.quranDisplayUsesCustomArabicFace
    }

    /// The narrator's short name as the reader sees it (the Arabic interface's own name for him).
    private func shortName(_ tag: String) -> String {
        QiraatReaderNames.narratorName(tag, compared: comparedSet, display: true)
    }

    /// "Hafs an Asim", "Warsh an Nafi": the pickers' names without Hafs's "(default)".
    private func fullName(_ tag: String) -> String {
        // The Arabic interface names it in Arabic (`displayLabel`).
        if AppLanguage.isArabicScript { return Settings.Riwayah.option(for: tag).displayLabel(omitsDefaultSuffix: true) }
        return tag.isEmpty ? "Hafs an Asim" : Settings.Riwayah.option(for: tag).label
    }

    // MARK: Body

    var body: some View {
        let _ = RenderCounter.hit("QiraatExplorerView")
        ScrollViewReader { proxy in
            List {
                Group {
                    switch mode {
                    case .ayah: allSections
                    case .duel: duelSections
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle(disableNowPlayingInset: true)
            .compactListSectionSpacing()
            .safeAreaInset(edge: .top, spacing: 0) { sidesBand }
            // The place row is the bottom bar, where the readers keep their Previous | Next pair.
            .adaptiveSafeArea(edge: .bottom, spacing: 0) { placeBar }
            .onChange(of: shownKey) { _ in
                proxy.scrollTo(introSeen ? Self.topRow : Self.introRow, anchor: .top)
            }
        }
        .navigationTitle("Qiraat Explorer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { modePicker }
            ToolbarItem(placement: .primaryAction) { optionsMenu }
        }
        .openScreen(.qiraatExplorer)
        .sheet(isPresented: $showPicker) { placePicker }
        .sheet(isPresented: $showUnlock) { QiraatExplorerUnlockSheet() }
        .task(id: buildKey) { await rebuild() }
        .onChange(of: mode) { _ in Settings.shared.hapticFeedback() }
        .onChange(of: betaQiraatEnabled) { _ in store.invalidateVariantCache() }
        .onDisappear { warmTask?.cancel() }
    }

    // MARK: Toolbar

    private var modePicker: some View {
        Picker("Mode", selection: $mode) {
            Text("All Riwayat").tag(Mode.ayah)
            Text("Compare Two").tag(Mode.duel)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityLabel("Explorer mode")
    }

    private var optionsMenu: some View {
        Menu {
            Picker("Text Size", selection: $fontSize) {
                Text("Small").tag(20.0)
                Text("Medium").tag(24.0)
                Text("Large").tag(28.0)
                Text("Extra Large").tag(34.0)
            }
            Divider()
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            Toggle(isOn: $everyDifference) {
                Label("Every Difference", systemImage: "textformat.abc.dottedunderline")
                Text("Count one letter's dots, hamzah or vowel too")
            }
            .toggleStyle(.automatic)
            if lockedCount > 0 {
                Divider()
                Button {
                    showUnlock = true
                } label: {
                    Label("Compare All 20 Riwayat", systemImage: "flask")
                }
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(accent)
        .accessibilityLabel("Explorer options")
    }

    // MARK: The band

    /// Where the step buttons go and what the caption says.
    private struct Band {
        var previous: QiraatPlaceRef?
        var next: QiraatPlaceRef?
        var caption: String
    }

    /// Compare Two's band, worked out off the main thread for one place, pair and tier.
    private struct DuelBand: Equatable {
        let key: String
        var previous: QiraatPlaceRef?
        var next: QiraatPlaceRef?
        /// Nil until the surah's list is in (the caption then counts the places).
        var placesInSurah: [Int]?
    }

    /// The All Riwayat band is cheap (cached index lookups) but walks up to 114 surahs at an end of
    /// the Quran: kept per place here rather than recomputed on every body.
    private final class BandMemo {
        var key = ""
        var band: Band?
    }

    private var duelBandKey: String {
        "\(surahID):\(hafsAyah)|\(duelA)>\(duelB)|\(everyDifference ? 1 : 0)|\(betaQiraatEnabled ? 1 : 0)"
    }

    /// Compare Two's two sides stay pinned under the navigation bar; All Riwayat pins nothing up here.
    /// The place row went to the bottom (Abu, 2026-11-01: "the toolbar surah and arrows should be at
    /// the bottom not the top"), so the top band is the pair alone.
    @ViewBuilder
    private var sidesBand: some View {
        if mode == .duel {
            sidesRow
                .padding(.horizontal)
                .padding(.top, 6)
                .padding(.bottom, 8)
                .background(.ultraThinMaterial)
                .overlay(Divider(), alignment: .bottom)
        }
    }

    /// The place row as a floating glass bar in the readers' bottom-bar dress: 24 pt side margins and
    /// the standard cushion off the tab bar (`BottomBarCushion`).
    private var placeBar: some View {
        placeRow
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .conditionalGlassEffect(rectangle: true)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
    }

    private var currentBand: Band {
        switch mode {
        case .ayah:
            // Before the index is in, any lookup would parse it here, on the main thread.
            guard indexReady else { return Band(caption: String(localized: "Finding the places…")) }
            let key = "\(surahID):\(hafsAyah)|\(everyDifference ? 1 : 0)|\(enabledTags.joined(separator: ","))"
            if bandMemo.key == key, let band = bandMemo.band { return band }
            let tags = enabledTags
            let previous = store.step(from: surahID, ayah: hafsAyah, forward: false, tags: tags, everyDifference: everyDifference)
            let next = store.step(from: surahID, ayah: hafsAyah, forward: true, tags: tags, everyDifference: everyDifference)
            let places = store.variantAyahs(surah: surahID, tags: tags, everyDifference: everyDifference)
            let band = Band(previous: previous.map { QiraatPlaceRef(surah: $0.surah, ayah: $0.ayah) },
                            next: next.map { QiraatPlaceRef(surah: $0.surah, ayah: $0.ayah) },
                            caption: caption(places: places, alike: String(localized: "No riwayah differs in this surah")))
            bandMemo.key = key
            bandMemo.band = band
            return band
        case .duel:
            if QiraatProfiles.shareOneText(duelA, duelB) {
                return Band(caption: String(localized: "\(shortName(duelA)) and \(shortName(duelB)) carry one text"))
            }
            guard let duelNavigation, duelNavigation.key == duelBandKey else {
                return Band(caption: String(localized: "Finding where they differ…"))
            }
            let caption = duelNavigation.placesInSurah.map {
                caption(places: $0, alike: String(localized: "\(shortName(duelA)) and \(shortName(duelB)) read this surah alike"))
            } ?? (duelNavigation.next == nil && duelNavigation.previous == nil ? String(localized: "They read alike throughout") : String(localized: "Counting the places…"))
            return Band(previous: duelNavigation.previous, next: duelNavigation.next, caption: caption)
        }
    }

    private func caption(places: [Int], alike: String) -> String {
        if let index = places.firstIndex(of: hafsAyah) {
            return String(localized: "Place \(index + 1) of \(places.count) in this surah")
        }
        switch places.count {
        case 0: return alike
        case 1: return String(localized: "Read alike here · 1 place in this surah")
        default: return String(localized: "Read alike here · \(places.count) places in this surah")
        }
    }

    private var placeRow: some View {
        let band = currentBand
        return HStack(spacing: 4) {
            stepButton(forward: false, to: band.previous)

            Button {
                Settings.shared.hapticFeedback()
                showPicker = true
            } label: {
                VStack(spacing: 2) {
                    HStack(spacing: 4) {
                        Text(ayahSheetTitle(surahNumber: surahID, ayahNumber: hafsAyah))
                            .font(.headline)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        if showBusy {
                            ProgressView()
                                .controlSize(.mini)
                        }
                        Text(band.caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Choose another place")

            stepButton(forward: true, to: band.next)
        }
    }

    /// The reader's Previous | Next grammar: the chevron in a soft accent disc, gray and dimmed when
    /// there is nowhere to go.
    private func stepButton(forward: Bool, to target: QiraatPlaceRef?) -> some View {
        let enabled = target != nil
        return Button {
            guard let target else { return }
            Settings.shared.hapticFeedback()
            surahID = target.surah
            hafsAyah = target.ayah
        } label: {
            Image(systemName: forward ? "chevron.forward" : "chevron.backward")
                .font(.subheadline.weight(.bold))
                .foregroundColor(enabled ? accent : .secondary)
                .frame(width: 36, height: 36)
                .background(Circle().fill((enabled ? accent : Color.secondary).opacity(0.16)))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityLabel(forward ? "Next place" : "Previous place")
    }

    private var sidesRow: some View {
        HStack(spacing: 8) {
            ArabicTextRiwayahPicker(selection: Binding(get: { duelA }, set: { duelARaw = $0 }),
                                    sideLabel: "A", compactLabel: true)

            Button {
                Settings.shared.hapticFeedback()
                let a = duelA
                let b = duelB
                duelARaw = b
                duelBRaw = a
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(accent)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(accent.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Swap the two riwayat")

            ArabicTextRiwayahPicker(selection: Binding(get: { duelB }, set: { duelBRaw = $0 }),
                                    sideLabel: "B", compactLabel: true)
        }
    }

    // MARK: All Riwayat

    /// The place the band names, as the built places are keyed.
    private var bandPlaceKey: String { "\(surahID):\(hafsAyah)" }

    /// A built place stays up while the next one builds (a step lands in a few milliseconds), unless
    /// the build runs long enough to show the spinner: then the band's own ayah takes its place.
    private func isShowable(_ key: String) -> Bool {
        key == bandPlaceKey || !showBusy
    }

    /// A first-visit card, closed once and remembered: what a place is, what the tint means, how to
    /// step. The screen is the one place in the app where "place", the tint and the bottom bar all
    /// have to be understood at once; one short card beats learning them by trial.
    @ViewBuilder
    private var introSection: some View {
        if !introSeen {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    AccentIconChip(systemImage: "arrow.left.and.right.text.vertical", size: 34)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("New to the Explorer?")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("Every place where a riwayah reads a word differently, one ayah at a time. The tint marks what changes, down to the letter; each card under the ayah shows one such word, who reads it each way, and what it means. The bar at the bottom steps between places, and its title lists them.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut) { introSeen = true }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("Close"))
                }
                .padding(.vertical, 4)
                .id(Self.introRow)
            }
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var allSections: some View {
        introSection

        if let place, isShowable(place.key) {
            Section {
                ayahCard(place)
                    .id(Self.topRow)
            } footer: {
                // The twelve beta riwayat are one tap away where the count is read (Abu, 2026-11-29: "Qiraat
                // explorer doesn't support beta riwayaat?"): they were offered only in the options menu
                // and at the foot of the page.
                if lockedCount > 0 {
                    Button {
                        Settings.shared.hapticFeedback()
                        showUnlock = true
                    } label: {
                        Label(String(localized: "Compare all \(Settings.Riwayah.allOptions.count) riwayat: add the \(lockedCount) with beta text"),
                              systemImage: "flask")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                }
            }

            if place.sites.isEmpty {
                Section {
                    readAlikeRow(String(localized: "No riwayah reads a word of this ayah differently"),
                                 detail: everyDifference
                                    ? String(localized: "Use the arrows to step to the nearest place where one does.")
                                    : String(localized: "Use the arrows to step to the nearest place where one does. Every Difference (in the options) counts single dots and vowels too."))
                }
            } else {
                siteSections(place.sites, label: nil)
            }

            listenSection(place.audioTags, surah: place.surah, ayah: place.hafsAyah)
            textsSection(place)
            moreSection(hasReference: place.hasReference)
            qiraatSection
        } else {
            // Nothing built for this place yet: its ayah needs no riwayah, so it is up at once. No
            // spinner unless the build runs long enough to see (`showBusy`, 0.6 s here): a door builds its
            // place as it comes on screen (`prewarm`), so an opening lands on a built place (Abu,
            // 2026-11-30: "when I open qiraat explorer STILL PROGRESS VIEW FOR LOADING").
            Section {
                pendingAyahCard
                    .id(Self.topRow)
            }
            if showBusy {
                Section {
                    loadingRow
                }
            }
        }
    }

    private func ayahCard(_ place: QiraatPlace) -> some View {
        let differing = place.differingTags.count
        let available = place.sides.count - place.unavailableTags.count
        return ayahCard(text: place.hafsText, tokens: place.hafsTokens, tinted: place.hafsTint, english: place.english,
                        summary: differing == 0 ? String(localized: "No riwayah differs") : String(localized: "\(differing) of \(available) riwayat differ"),
                        summaryTinted: differing > 0)
    }

    private var pendingAyahCard: some View {
        let ayah = QuranData.shared.ayah(surah: surahID, ayah: hafsAyah)
        return ayahCard(text: ayah?.rawArabicText(surahId: surahID, qiraahOverride: "") ?? "", tokens: [], tinted: .none,
                        english: ayah?.textEnglishSaheeh ?? "", summary: nil, summaryTinted: false)
    }

    private func ayahCard(text: String, tokens: [QiraatWordDiff.Token], tinted: QiraatTint.Spec, english: String,
                          summary: String?, summaryTinted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("HAFS AN ASIM")
                    .font(.caption.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(0.8))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                if let summary {
                    Text(summary)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(summaryTinted ? accent : .secondary)
                }
            }

            QiraatArabicText(text: text, tokens: tokens, tinted: tinted,
                             accent: accent, fontName: face(""), size: fontSize, customFace: customFace)
                .equatable()

            if !english.isEmpty {
                // The ayah's English translation keeps the left edge in the Arabic interface.
                Text(english)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.vertical, 6)
    }

    /// One card per word read differently. `label` names each reading by its side (Compare Two) instead
    /// of by everyone who reads it.
    @ViewBuilder
    private func siteSections(_ sites: [QiraatSite], label: ((QiraatSiteReading) -> String)?) -> some View {
        ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
            let stacked = QiraatSiteCopy.isStacked(site, at: dynamicTypeSize)
            Section {
                ForEach(site.readings) { reading in
                    QiraatSiteReadingRow(reading: reading, site: site, label: label?(reading),
                                         emphasized: QiraatSiteCopy.isEmphasized(reading, in: site, labeled: label != nil),
                                         stacked: stacked, compared: comparedSet, accent: accent,
                                         fontName: face(reading.fontTag), fontSize: fontSize, customFace: customFace)
                }
            } header: {
                Text(QiraatSiteCopy.header(site, index: index, of: sites.count))
            } footer: {
                if let note = QiraatSiteCopy.footer(site) {
                    Text(note)
                        .font(.caption)
                }
            }
        }
    }

    @ViewBuilder
    private func listenSection(_ tags: [String], surah: Int, ayah: Int) -> some View {
        if !tags.isEmpty {
            Section(header: Text("HEAR BOTH READINGS")) {
                // A riwayah with no clips for this ayah has no row, and is left out HERE (the row
                // draws nothing without its pair): a row that may be nothing is one the List has to
                // build to count (see `OneRow`).
                ForEach(tags.filter { QiraatVariantAudioStore.shared.pair(tag: $0, surah: surah, ayah: ayah) != nil }, id: \.self) { tag in
                    OneRow { QiraatClipPairRow(tag: tag, surah: surah, ayah: ayah) }
                }
            }
        }
    }

    @ViewBuilder
    private func textsSection(_ place: QiraatPlace) -> some View {
        let differing = place.differingTags
        Section {
            Button {
                Settings.shared.hapticFeedback()
                showTexts.toggle()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "text.alignright")
                        .foregroundColor(accent)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    Text("Each Riwayah's Whole Ayah")
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    Text("\(place.sides.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Image(systemName: showTexts ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showTexts {
                ForEach(differing, id: \.self) { tag in
                    riwayahTextRow(tag, place: place)
                }
                if !place.alikeTags.isEmpty {
                    Text("Same words as Hafs here (\(QiraatReaderNames.count(place.alikeTags))): \(QiraatReaderNames.list(QiraatReaderNames.grouped(place.alikeTags)))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !place.unavailableTags.isEmpty {
                    Text("Not a separate ayah in \(QiraatReaderNames.list(QiraatReaderNames.grouped(place.unavailableTags))).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func riwayahTextRow(_ tag: String, place: QiraatPlace) -> some View {
        let option = Settings.Riwayah.option(for: tag)
        let side = place.side(tag)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(fullName(tag))
                    .font(.subheadline.weight(.semibold))
                Text(option.arabic)
                    .font(.caption)
                    .foregroundColor(accent)
                if option.beta { BetaBadge() }
            }
            if let resolved = side?.resolved, let note = QiraahAyahResolver.numberNote(resolved) {
                Text(note)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if let change = side?.change {
                QiraatArabicText(text: change.riwayahText, tokens: change.diff.riwayah, tinted: place.tint(tag),
                                 accent: accent, fontName: face(tag), size: fontSize, customFace: customFace)
                    .equatable()
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func moreSection(hasReference: Bool) -> some View {
        Section {
            // The way from a place to the page itself: the Quran tab opens the reader at this ayah, in
            // the riwayah the reader displays. Not from the reader's own sheet, which stands on it.
            if !openedFromReader {
                Button {
                    Settings.shared.hapticFeedback()
                    AppNavigation.shared.open(.ayah(surahID, readerAyahObject?.id ?? hafsAyah))
                } label: {
                    SettingsRowLabel(title: OpenInTab.quranTitle, systemImage: OpenInTab.quranSymbol,
                                     subtitle: String(localized: "Open \(ayahSheetTitle(surahNumber: surahID, ayahNumber: hafsAyah)) in the reader"))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            // The reference is keyed by the Hafs number; the page's preview card wants the reader's own
            // row for it (see `readerAyahObject`).
            if hasReference, let surah = QuranData.shared.surah(surahID), let ayah = readerAyahObject {
                NavigationLink(destination: LazyDestination {
                    AyahQiraatVariantsView(surah: surah, ayah: ayah, hafsAyahs: hafsAyah...hafsAyah)
                }) {
                    SettingsRowLabel(title: String(localized: "All Readings and Notes"), systemImage: "text.book.closed",
                                     subtitle: String(localized: "Every reading of this ayah with its notes"))
                }
            }
            if lockedCount > 0 {
                Button {
                    Settings.shared.hapticFeedback()
                    showUnlock = true
                } label: {
                    SettingsRowLabel(title: String(localized: "Compare All 20 Riwayat"), systemImage: "flask",
                                     value: String(localized: "\(enabledTags.count + 1) of \(Settings.Riwayah.allOptions.count) now"))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("MORE")
        } footer: {
            Text("Each riwayah's words come from its printed mushaf, lined up with Hafs word by word. Meanings and transliterations are from the Quran.com qiraat reference.")
        }
    }

    /// Every other qiraat page and tool, under the place (Abu, 2026-11-30: "Put all the qiraat stuff in
    /// preservation of the Quran and in qiraat explorer"): the ten imams and twenty narrators, the
    /// chains, the statistics, and the four pages of Preservation of the Quran's THE AHRUF AND THE
    /// QIRAAT. They are English pages, so the rows read English and the header says so. A page already
    /// on the stack is greyed (`OpenScreenLink`), and so is a narrator's walk back into the Explorer.
    private var qiraatSection: some View {
        Section {
            QiraatStudyDoors()
            ForEach(Self.qiraatArticles, id: \.self) { id in
                ArticleDoorRow(door: .article(id))
            }
        } header: {
            HStack(spacing: 8) {
                Text("LEARN THE QIRAAT")
                if EnglishOnly.isShown {
                    EnglishOnlyTag()
                }
            }
        }
    }

    private static let qiraatArticles = ["AhrufView", "QiraatView", "QiraatContradictView", "RiwayatDifferencesView"]

    /// The explorer's ayah as the READER numbers it: the readings page's preview card draws the ayah
    /// in the displayed riwayah, and under the Hafs number it drew another verse wherever the two
    /// counts have drifted apart. Nil when the displayed riwayah numbers no such ayah.
    private var readerAyahObject: Ayah? {
        let quranData = QuranData.shared
        let tag = Settings.Riwayah.canonicalTag(Settings.shared.displayQiraahForArabic ?? "")
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: surahID, tag: tag, quranData: quranData)
        else { return quranData.ayah(surah: surahID, ayah: hafsAyah) }
        return alignment.riwayahNumberForHafs[hafsAyah].flatMap { quranData.ayah(surah: surahID, ayah: $0) }
    }

    private var loadingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Lining up the riwayat…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
    }

    private func readAlikeRow(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "checkmark.circle")
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }

    // MARK: Compare Two

    @ViewBuilder
    private var duelSections: some View {
        introSection

        if let duel, isShowable(duel.place.key), (duel.a == duelA && duel.b == duelB) || !showBusy {
            Section {
                duelTextRow(duel, tag: duel.a, tinted: duel.aTint)
                    .id(Self.topRow)
                duelTextRow(duel, tag: duel.b, tinted: duel.bTint)
            }

            if QiraatProfiles.shareOneText(duel.a, duel.b) {
                Section {
                    Text(QiraatProfiles.sharedTextExplanation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if duel.sites.isEmpty {
                Section {
                    readAlikeRow(String(localized: "\(shortName(duel.a)) and \(shortName(duel.b)) read this ayah alike"),
                                 detail: String(localized: "Use the arrows to step to the nearest place where the two part ways."))
                }
            } else {
                siteSections(duel.sites) { reading in
                    shortName(reading.tags.first ?? "")
                }
            }

            listenSection(duel.place.audioTags, surah: duel.place.surah, ayah: duel.place.hafsAyah)
            moreSection(hasReference: duel.place.hasReference)
            qiraatSection
        } else {
            // As All Riwayat: the band's ayah alone until a slow build shows the spinner.
            Section {
                if showBusy {
                    loadingRow
                        .id(Self.topRow)
                } else {
                    pendingAyahCard
                        .id(Self.topRow)
                }
            }
        }
    }

    private func duelTextRow(_ duel: QiraatDuelPlace, tag: String, tinted: QiraatTint.Spec) -> some View {
        let option = Settings.Riwayah.option(for: tag)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(fullName(tag))
                    .font(.subheadline.weight(.semibold))
                Text(option.arabic)
                    .font(.caption)
                    .foregroundColor(accent)
                if option.beta { BetaBadge() }
            }
            if let resolved = duel.resolved(tag), let note = QiraahAyahResolver.numberNote(resolved) {
                Text(note)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if duel.isAvailable(tag), let text = duel.text(tag) {
                QiraatArabicText(text: text.text, tokens: text.tokens, tinted: tinted,
                                 accent: accent, fontName: face(tag), size: fontSize, customFace: customFace)
                    .equatable()
            } else {
                Text("Not a separate ayah in this riwayah.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: The place picker

    private var placePicker: some View {
        let tags = buildTags
        let every = everyDifference
        let store = self.store
        let places: [Int]
        let count: ((Int) -> Int)?
        switch mode {
        case .ayah:
            places = indexReady ? store.variantAyahs(surah: surahID, tags: tags, everyDifference: every) : []
            count = indexReady && store.hasWholeQuranCounts
                ? { store.count(surah: $0, tags: tags, everyDifference: every) } : nil
        case .duel:
            places = duelNavigation?.key == duelBandKey ? (duelNavigation?.placesInSurah ?? []) : []
            // Against Hafs, the other side's own places are the pair's; two riwayat have no count
            // before their texts are compared.
            let hafsSided = duelA.isEmpty || duelB.isEmpty
            count = hafsSided && indexReady && store.hasWholeQuranCounts
                ? { store.count(surah: $0, tags: tags, everyDifference: every) } : nil
        }
        return QiraatPlacePickerSheet(surahID: surahID, hafsAyah: hafsAyah, places: places, tags: tags,
                                      everyDifference: every, count: count) { surah, ayah in
            if let ayah {
                surahID = surah
                hafsAyah = ayah
            } else if mode == .ayah {
                surahID = surah
                hafsAyah = store.variantAyahs(surah: surah, tags: tags, everyDifference: every).first ?? 1
            } else {
                // Seek the surah's first place only when that is a NEW build: the same surah picked
                // again leaves `buildKey` unchanged, and a flag left armed (or set outside Compare
                // Two, which alone consumes it) hijacked a later, unrelated rebuild.
                let changes = surahID != surah || hafsAyah != 1
                surahID = surah
                hafsAyah = 1
                seekInSurah = mode == .duel && changes
            }
        }
    }

    // MARK: Opening on a built place

    /// The place an Explorer opening in `mode` at `ref` would build, if it is built already, and
    /// Compare Two's view of it. `pair`: the sides it was opened to compare, else the remembered ones.
    private static func seeded(mode: Mode, at ref: QiraatPlaceRef, pair: (a: String, b: String)?) -> (place: QiraatPlace?, duel: QiraatDuelPlace?) {
        let request = request(mode: mode, at: ref, pair: pair)
        guard let place = QiraatPlaceCache.shared.cached(request.key) else { return (nil, nil) }
        switch mode {
        case .ayah: return (place, nil)
        case .duel: return (nil, QiraatPlaceBuilder.duel(a: request.a, b: request.b, place: place))
        }
    }

    /// What an Explorer opening in `mode` at `ref` builds: the cache key, the riwayat, the tier and the
    /// two sides, read the way the screen reads them (its `@AppStorage` keys).
    private static func request(mode: Mode, at ref: QiraatPlaceRef, pair: (a: String, b: String)?)
        -> (key: String, tags: [String], every: Bool, a: String, b: String) {
        let defaults = UserDefaults.standard
        let enabled = Settings.Riwayah.textOptions.map(\.tag).filter { !$0.isEmpty }
        let every = defaults.bool(forKey: "qiraatExplorerEveryDifference")
        let a = sideA(pair?.a ?? defaults.string(forKey: "qiraatExplorerDuelA") ?? Settings.Riwayah.hafsTag, enabled: enabled)
        let b = sideB(pair?.b ?? defaults.string(forKey: "qiraatExplorerDuelB") ?? Settings.Riwayah.warsh, a: a, enabled: enabled)
        let tags = mode == .duel ? [a, b].filter { !$0.isEmpty } : enabled
        return (QiraatPlaceCache.key(surah: ref.surah, ayah: ref.ayah, tags: tags, everyDifference: every), tags, every, a, b)
    }

    /// Builds, off the main thread, the place a door to the Explorer opens on (where it was left, else
    /// 1:4), with the place index, so the screen opens on it instead of a spinner. Called as the door
    /// comes on screen; a place built or building already costs nothing. The first build reads every
    /// riwayah's text and aligns the surah (335 ms for 19 riwayat in the Debug simulator), a later one
    /// a few milliseconds.
    static func prewarm(mode: Mode? = nil) {
        let mode = mode ?? QiraatExplorerMemory.mode ?? .ayah
        let ref = QiraatExplorerMemory.place ?? QiraatPlaceRef(surah: 1, ayah: 4)
        let request = request(mode: mode, at: ref, pair: nil)
        let store = QiraatPlacesStore.shared
        let indexNeeded = !store.isIndexLoaded
        let quranData = QuranData.shared
        if !quranData.carriesQiraatTexts {
            // Show Riwayah / Qiraah off: the riwayat's texts come first (`QuranData.qiraatTexts`), and
            // the place is built once they are in, never from the ayahs without them.
            Task.detached(priority: .utility) {
                guard await quranData.qiraatTexts() else { return }
                await MainActor.run { prewarm(mode: mode) }
            }
            return
        }
        QiraatPlaceCache.shared.warm(request.key) {
            if indexNeeded { store.prewarmIndex() }
            return await QiraatPlaceBuilder.build(surah: ref.surah, hafsAyah: ref.ayah, tags: request.tags,
                                                  everyDifference: request.every, quranData: quranData)
        }
    }

    // MARK: Building

    /// The place index parses here, off the main thread, beside the first place's build.
    nonisolated private static func loadIndex(_ store: QiraatPlacesStore, needed: Bool) async {
        if needed { store.prewarmIndex() }
    }

    @MainActor
    private func rebuild() async {
        let store = self.store
        let quranData = QuranData.shared
        let tags = buildTags
        let every = everyDifference
        let surah = surahID
        let ayah = hafsAyah
        let currentMode = mode
        let a = duelA
        let b = duelB
        if let pair = pendingPair {
            // The screen was opened to compare a pair: it is written here, on the first build. When the
            // derived pair changes, the changed key cancels this build and starts the right one; when it
            // does not (a side is not enabled, so `duelB` falls back as before), this build is it.
            pendingPair = nil
            if duelARaw != pair.a { duelARaw = pair.a }
            if duelBRaw != pair.b { duelBRaw = pair.b }
        }
        #if DEBUG
        if RenderCounter.enabled { NSLog("EXPLORER build start %d:%d", surah, ayah) }
        #endif

        // A spinner by the caption only when a build is slow enough to see (a cold surah, a debug
        // build): a step that lands in a few milliseconds never flashes one.
        buildGeneration &+= 1
        let generation = buildGeneration
        // An opening with nothing up yet waits longer before it says so: the band's ayah is already on
        // screen, and a cold first place (the riwayat's texts read in) lands in a few hundred ms.
        let patience: UInt64 = place == nil && duel == nil ? 600_000_000 : 180_000_000
        let busy = Task { @MainActor in
            try? await Task.sleep(nanoseconds: patience)
            if !Task.isCancelled { showBusy = true }
        }
        defer {
            busy.cancel()
            // Only the build still current puts the spinner away: a superseded build landing late
            // switched off the one its successor's timer had just raised.
            if buildGeneration == generation { showBusy = false }
        }

        async let index: Void = Self.loadIndex(store, needed: !store.isIndexLoaded)

        // Every riwayah's text, which a launch with Show Riwayah / Qiraah off leaves out: without them
        // the verified riwayat read as missing. At once when they are in; the spinner covers a reload.
        if !quranData.carriesQiraatTexts {
            _ = await quranData.qiraatTexts()
            guard !Task.isCancelled else { return }
        }

        if currentMode == .duel, seekFirstPlace || seekInSurah {
            await index
            indexReady = true
            let from = seekInSurah ? QiraatPlaceRef(surah: surah, ayah: 0) : QiraatPlaceRef(surah: 1, ayah: 0)
            let first = await QiraatPlaceBuilder.duelStep(from: from.surah, ayah: from.ayah, forward: true, a: a, b: b,
                                                          everyDifference: every, store: store, quranData: quranData)
            guard !Task.isCancelled else { return }
            let keepSurah = seekInSurah
            seekFirstPlace = false
            seekInSurah = false
            if let first, first != QiraatPlaceRef(surah: surah, ayah: ayah), !keepSurah || first.surah == surah {
                surahID = first.surah
                hafsAyah = first.ayah
                return
            }
        }

        #if DEBUG
        let started = DispatchTime.now().uptimeNanoseconds
        #endif
        // A place built already (a door's `prewarm`, the reader's comparison sheet, a step back) is
        // taken as it is; one a door is building now is waited for, not built twice.
        let cacheKey = QiraatPlaceCache.key(surah: surah, ayah: ayah, tags: tags, everyDifference: every)
        let built = await QiraatPlaceCache.shared.place(cacheKey) {
            await QiraatPlaceBuilder.build(surah: surah, hafsAyah: ayah, tags: tags,
                                           everyDifference: every, quranData: quranData)
        }
        guard !Task.isCancelled else { return }
        #if DEBUG
        if RenderCounter.enabled {
            NSLog("EXPLORER place %d:%d %d riwayat %.1f ms off main, %d sites", surah, ayah, tags.count,
                  Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000, built.sites.count)
        }
        #endif

        // The place goes up the moment it is built: only the band's arrows wait for the index.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            switch currentMode {
            case .ayah: place = built
            case .duel: duel = QiraatPlaceBuilder.duel(a: a, b: b, place: built)
            }
        }
        QiraatExplorerMemory.remember(QiraatPlaceRef(surah: surah, ayah: ayah), mode: currentMode)

        await index
        guard !Task.isCancelled else { return }
        indexReady = true
        if currentMode == .ayah, seekFirstPlace {
            seekFirstPlace = false
            // 1:4 opens every riwayah set; this only moves when the index says otherwise.
            if let first = store.firstPlace(tags: tags, everyDifference: every),
               first.surah != surah || first.ayah != ayah {
                surahID = first.surah
                hafsAyah = first.ayah
                return
            }
        }
        warmNextSurah(tags: tags)

        guard currentMode == .duel else { return }
        let key = duelBandKey
        guard duelNavigation?.key != key else { return }
        async let next = QiraatPlaceBuilder.duelStep(from: surah, ayah: ayah, forward: true, a: a, b: b,
                                                     everyDifference: every, store: store, quranData: quranData)
        async let previous = QiraatPlaceBuilder.duelStep(from: surah, ayah: ayah, forward: false, a: a, b: b,
                                                         everyDifference: every, store: store, quranData: quranData)
        let steps = await (previous, next)
        guard !Task.isCancelled else { return }
        duelNavigation = DuelBand(key: key, previous: steps.0, next: steps.1, placesInSurah: nil)
        let list = await QiraatPlaceBuilder.duelAyahs(surah: surah, a: a, b: b, everyDifference: every,
                                                      store: store, quranData: quranData)
        guard !Task.isCancelled, duelNavigation?.key == key else { return }
        duelNavigation?.placesInSurah = list
    }

    /// Every resolve needs its surah's alignment against Hafs, about 7 ms a riwayah (optimized): so
    /// while the reader looks at this place the NEXT surah is aligned, and the step into it finds the
    /// tables built. Off the main thread (the tables are behind `QiraahComparison`'s lock), forward
    /// only, and never on the reduced tier, which does no prebuilds at all.
    private func warmNextSurah(tags: [String]) {
        warmTask?.cancel()
        guard !AppPerformance.shouldAvoidBroadPrewarm, surahID < 114, !tags.isEmpty else { return }
        let next = surahID + 1
        let quranData = QuranData.shared
        warmTask = Task.detached(priority: .utility) {
            #if DEBUG
            let started = DispatchTime.now().uptimeNanoseconds
            #endif
            for tag in tags {
                guard !Task.isCancelled else { return }
                _ = QiraahComparison.alignment(surahID: next, tag: tag, quranData: quranData)
            }
            #if DEBUG
            if RenderCounter.enabled {
                NSLog("EXPLORER warm surah %d, %d riwayat, %.1f ms spread", next, tags.count,
                      Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
            }
            #endif
        }
    }
}

// MARK: - Pieces

/// An ayah (or a riwayah's text of it) with chosen words, or chosen letters, tinted. Compared by
/// value, so a parent's re-render (a sheet opening, the texts folding out) leaves its layout alone.
struct QiraatArabicText: View, Equatable {
    let text: String
    let tokens: [QiraatWordDiff.Token]
    let tinted: QiraatTint.Spec
    let accent: Color
    let fontName: String
    let size: Double
    let customFace: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.text == rhs.text && lhs.tinted == rhs.tinted && lhs.accent == rhs.accent
            && lhs.fontName == rhs.fontName && lhs.size == rhs.size && lhs.customFace == rhs.customFace
    }

    var body: some View {
        Text(QiraatTint.attributed(text, tokens: tokens, spec: tinted, base: .primary, tint: accent))
            .font(.custom(fontName, size: CGFloat(size)))
            .arabicFontDesign(custom: customFace)
            .multilineTextAlignment(.trailing)
            .lineSpacing(6)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
            .environment(\.layoutDirection, .leftToRight)
            .textSelection(.enabled)
    }
}

/// One way a site is read: who reads it so (or the side's name in Compare Two), the reference's
/// transliteration and meaning, and the words themselves in that print's face. The Explorer's cards
/// and the comparison sheet's WHAT CHANGES HERE draw the same row (2026-11-01).
struct QiraatSiteReadingRow: View {
    let reading: QiraatSiteReading
    let site: QiraatSite
    /// Names the reading by its side (Compare Two) instead of by everyone who reads it.
    var label: String? = nil
    /// The words in the accent: every reading but Hafs's, or Compare Two's second side.
    let emphasized: Bool
    /// The words above their readers instead of beside them (long readings, accessibility sizes).
    let stacked: Bool
    /// Every riwayah on the screen, Hafs included: an imam stands for both his narrators when both agree.
    let compared: Set<String>
    let accent: Color
    let fontName: String
    let fontSize: Double
    let customFace: Bool

    var body: some View {
        let arabic = arabicLabel
            .font(.custom(fontName, size: CGFloat(fontSize * 1.08)))
            .arabicFontDesign(custom: customFace)
            .multilineTextAlignment(.trailing)
        let details = VStack(alignment: .leading, spacing: 3) {
            readersLine

            if !reading.transliteration.isEmpty {
                Text(reading.transliteration)
                    .font(.caption)
                    .italic()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    // The reading's transliteration and English rendering keep their own direction in
                    // the Arabic interface; the row around them follows it.
                    .leftToRightContent()
            }
            if site.sharedEnglish == nil, !reading.english.isEmpty {
                Text(reading.english)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
        }
        // `OneRow`, not a `Group`: this is a List row on the explorer, and a Group round a branch
        // leaves it a branch.
        return OneRow {
            if stacked {
                VStack(alignment: .leading, spacing: 6) {
                    arabic
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)
                    details
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    details
                        .frame(maxWidth: .infinity, alignment: .leading)
                    arabic
                        .fixedSize()
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// The words, in the accent when emphasized: only the letters that change (the print's, or the
    /// words' own where the print marks none) when the reading is set against Hafs's reading, which
    /// is what the letters were measured from, in either position (Compare Two puts the riwayah first
    /// and carries its letters onto Hafs's words); whole where it is set against another riwayah's
    /// own reading (two riwayat that both change the word).
    private var arabicLabel: Text {
        if reading.text.isEmpty {
            return Text(String(localized: "(none)")).foregroundColor(emphasized ? accent : .primary)
        }
        if emphasized, let letters = reading.letters, reading.readsAsHafs || site.readings.first?.readsAsHafs == true {
            return Text(QiraatTint.attributed(reading.text, tokens: [], spec: QiraatTint.Spec(letters: letters),
                                              base: .primary, tint: accent))
        }
        return Text(reading.text).foregroundColor(emphasized ? accent : .primary)
    }

    @ViewBuilder
    private var readersLine: some View {
        if let label {
            Text(label)
                .font(.subheadline.weight(.semibold))
        } else {
            // Hafs's reading is named like every other (it was "Hafs" with an "also" line): the qiraat
            // whose two riwayat both read it, then the lone riwayat, and how many riwayat that is.
            Text(QiraatReaderNames.list(QiraatReaderNames.grouped(reading.tags)))
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(QiraatReaderNames.count(reading.tags))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// What a site's card says around its readings, shared by the two screens that draw one.
enum QiraatSiteCopy {
    /// "2 OF 3 · DIFFERS IN SENSE": the site's place among the ayah's sites and the reference's caption.
    static func header(_ site: QiraatSite, index: Int, of count: Int) -> String {
        let caption = site.caption?.localizedUppercase
        guard count > 1 else { return caption ?? String(localized: "READ DIFFERENTLY") }
        return caption.map { String(localized: "\(index + 1) OF \(count) · \($0)") } ?? String(localized: "\(index + 1) OF \(count)")
    }

    /// The reference's shared rendering and its note, or nil when it says nothing here.
    static func footer(_ site: QiraatSite) -> String? {
        // The reference's renderings carry their own quotation marks.
        let shared = site.sharedEnglish.map { String(localized: "Every reading here is rendered \($0).") }
        let parts = [shared, site.note.isEmpty ? nil : site.note].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// A site whose readings run past two words, or any site at an accessibility text size, sets each
    /// reading's Arabic above its readers; otherwise the word sits beside them at its own width.
    static func isStacked(_ site: QiraatSite, at size: DynamicTypeSize) -> Bool {
        size.isAccessibilitySize || site.readings.contains { $0.text.split(separator: " ").count > 2 }
    }

    /// Which readings take the accent: every one but Hafs's, or, with the readings named by side
    /// (`labeled`), every one but the first.
    static func isEmphasized(_ reading: QiraatSiteReading, in site: QiraatSite, labeled: Bool) -> Bool {
        labeled ? reading.id != site.readings.first?.id : !reading.isHafs
    }
}

/// One recording pair as a row: who recorded it, then the verse as Hafs and as the riwayah reads it.
/// The same keys as `QiraatVariantAudioButtons`, so the two never disagree about what is playing.
private struct QiraatClipPairRow: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var player = QiraatClipPlayer.shared

    let tag: String
    let surah: Int
    let ayah: Int

    var body: some View {
        if let pair = QiraatVariantAudioStore.shared.pair(tag: tag, surah: surah, ayah: ayah) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hafs and \(QiraatProfiles.shortName(of: tag).localizedDisplay)")
                        .font(.subheadline.weight(.semibold))
                    Text(pair.reciter)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                clipButton(String(localized: "Hafs"), key: key("hafs"), clip: pair.hafs)
                clipButton(QiraatProfiles.shortName(of: tag).localizedDisplay, key: key("riwayah"), clip: pair.riwayah)
            }
            .padding(.vertical, 2)
        }
    }

    private func key(_ side: String) -> String { "\(tag)|\(surah):\(ayah)|\(side)" }

    private func clipButton(_ label: String, key: String, clip: QiraatVariantAudioStore.Clip) -> some View {
        let playing = player.playingKey == key
        let loading = playing && player.isLoading
        return Button {
            Settings.shared.hapticFeedback()
            player.toggle(key: key, clip: clip)
        } label: {
            HStack(spacing: 5) {
                if loading {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(.white)
                } else {
                    Image(systemName: playing ? "stop.fill" : "play.fill")
                        .font(.caption2)
                }
                Text(label)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundColor(playing ? .white : appearance.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(playing ? appearance.accent : appearance.accent.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playing ? "Stop" : "Hear the verse as \(label) reads it")
    }
}
// MARK: - Opening where it was left

/// Where the Explorer was left, so every door opens there (Abu, 2026-11-30: "have it remember last thing
/// I opened rather than always resetting to Fatiha"): the last place it showed, by its Hafs number, and
/// the mode. Written by each build that goes up (`rebuild`). A door that names a place (the reader's
/// comparison sheet, a narrator's example) still opens on that place, and a narrator's walk at his first.
enum QiraatExplorerMemory {
    private static let placeKey = "qiraatExplorerPlace"
    private static let modeKey = "qiraatExplorerMode"

    /// The remembered place, while it names an ayah of the Quran.
    static var place: QiraatPlaceRef? {
        guard let raw = UserDefaults.standard.string(forKey: placeKey) else { return nil }
        let parts = raw.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (1...114).contains(parts[0]), parts[1] >= 1,
              parts[1] <= (QuranData.shared.surah(parts[0])?.numberOfAyahs ?? 0) else { return nil }
        return QiraatPlaceRef(surah: parts[0], ayah: parts[1])
    }

    static var mode: QiraatExplorerView.Mode? {
        UserDefaults.standard.string(forKey: modeKey).flatMap(QiraatExplorerView.Mode.init(rawValue:))
    }

    static func remember(_ ref: QiraatPlaceRef, mode: QiraatExplorerView.Mode) {
        let defaults = UserDefaults.standard
        let raw = "\(ref.surah):\(ref.ayah)"
        if defaults.string(forKey: placeKey) != raw { defaults.set(raw, forKey: placeKey) }
        if defaults.string(forKey: modeKey) != mode.rawValue { defaults.set(mode.rawValue, forKey: modeKey) }
    }
}

/// The places built most recently, by place, riwayat and tier, so the Explorer opens on a place a door
/// built as it came on screen (`QiraatExplorerView.prewarm`) or the reader's comparison sheet built for
/// its ayah, and a step back lands on a place already built. A place being built is kept as its task, so
/// an opening waits for it instead of building it twice. A dozen and a half small values, the oldest
/// dropped first. Emptied whenever the Quran's ayahs are published again (`QuranData.didPublishAyahs`):
/// a place built from the old ones may lack a riwayah's text.
final class QiraatPlaceCache: @unchecked Sendable {
    static let shared = QiraatPlaceCache()

    private static let limit = 16
    private let lock = NSLock()
    private var places: [String: QiraatPlace] = [:]
    private var order: [String] = []
    private var building: [String: Task<QiraatPlace, Never>] = [:]
    /// Moves on at every purge: a build that started before it is not kept.
    private var generation = 0
    private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(forName: QuranData.didPublishAyahs, object: nil, queue: nil) { [weak self] _ in
            self?.purge()
        }
    }

    static func key(surah: Int, ayah: Int, tags: [String], everyDifference: Bool) -> String {
        "\(surah):\(ayah)|\(everyDifference ? 1 : 0)|\(tags.joined(separator: ","))"
    }

    func cached(_ key: String) -> QiraatPlace? {
        lock.lock(); defer { lock.unlock() }
        return places[key]
    }

    /// The place for `key`: kept, being built (awaited), or built now by `build` and kept.
    func place(_ key: String, build: () async -> QiraatPlace) async -> QiraatPlace {
        lock.lock()
        if let place = places[key] {
            lock.unlock()
            return place
        }
        let task = building[key]
        let started = generation
        lock.unlock()
        if let task { return await task.value }
        let built = await build()
        keep(built, for: key, startedIn: started)
        return built
    }

    /// Builds the place for `key` off the main thread unless it is kept or being built.
    func warm(_ key: String, build: @escaping @Sendable () async -> QiraatPlace) {
        lock.lock(); defer { lock.unlock() }
        guard places[key] == nil, building[key] == nil else { return }
        let started = generation
        building[key] = Task.detached(priority: .utility) { [weak self] in
            let built = await build()
            self?.keep(built, for: key, startedIn: started)
            return built
        }
    }

    func purge() {
        lock.lock(); defer { lock.unlock() }
        places.removeAll()
        order.removeAll()
        building.removeAll()
        generation &+= 1
    }

    private func keep(_ place: QiraatPlace, for key: String, startedIn started: Int) {
        lock.lock(); defer { lock.unlock() }
        guard started == generation else { return }
        building[key] = nil
        places[key] = place
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > Self.limit {
            places[order.removeFirst()] = nil
        }
    }
}
#endif
