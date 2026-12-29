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
    /// The ayah's madds, folded open or shut: kept, so a reader who wants them has them at every place.
    @AppStorage("qiraatExplorerMadds") private var showMadds = true
    /// Each word card's letters, set out reading by reading: folded open or shut on every card at once.
    @AppStorage("qiraatExplorerLetters") private var showLetters = true
    @State private var showPicker = false
    @State private var showUnlock = false
    /// Qiraat Stats, pushed from the capsule over the page (`statsSection`).
    @State private var statsOpen = false
    /// Every Place in a List, pushed from the capsule beside it, and where it was last left.
    @State private var listOpen = false
    @State private var listSpot: QiraatPlaceListSpot?
    /// The screens open behind the Explorer: the capsule is greyed while Qiraat Stats is one of them, and
    /// the page it pushes is handed the set, since a pushed page takes the stack's environment.
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    @State private var warmTask: Task<Void, Never>?
    @State private var bandMemo = BandMemo()
    @State private var pictures = PictureMemo()
    /// A word tapped in the threads: the list moves to its card.
    @State private var soughtCard: String?

    private static let topRow = "explorer-top"
    private static let introRow = "explorer-intro"

    /// `ayah` in the reader's riwayah numbering (`originTag`); the explorer thinks in Hafs numbers.
    init(surah: Int, ayah: Int, originTag: String? = nil) {
        let anchor = QiraahComparison.hafsAnchor(surahID: surah, ayahNumber: ayah, tag: originTag, quranData: QuranData.shared)
        _mode = State(initialValue: .ayah)
        _surahID = State(initialValue: surah)
        _hafsAyah = State(initialValue: anchor)
        _seekFirstPlace = State(initialValue: false)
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
            .onChange(of: soughtCard) { card in
                guard let card else { return }
                withAnimation(.easeInOut) { proxy.scrollTo(card, anchor: .top) }
                soughtCard = nil
            }
        }
        .islamPageBar()
        .navigationTitle("Qiraat Explorer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { modePicker }
            ToolbarItem(placement: .primaryAction) { optionsMenu }
        }
        .openScreen(.qiraatExplorer)
        .pushDestination(isPresented: $statsOpen) {
            StatsHost(.qiraat)
                .carryingOpenScreens(openScreens.union([.qiraatExplorer]), openScreenInstances)
        }
        .pushDestination(isPresented: $listOpen) { placeList }
        .sheet(isPresented: $showPicker) { placePicker }
        .sheet(isPresented: $showUnlock) { QiraatExplorerUnlockSheet() }
        .task(id: buildKey) { await rebuild() }
        // The list's places, counted quietly once the page is up, so it opens on them.
        .task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled, QiraatWordNumbers.ifMade == nil else { return }
            _ = await Task.detached(priority: .utility) { QiraatWordNumbers.make().places.count }.value
        }
        .onChange(of: mode) { _ in Settings.shared.hapticFeedback() }
        .onChange(of: everyDifference) { _ in Settings.shared.hapticFeedback() }
        .onChange(of: betaQiraatEnabled) { _ in store.invalidateVariantCache() }
        .onDisappear { warmTask?.cancel() }
    }

    // MARK: Toolbar

    private var modePicker: some View {
        Picker("Mode", selection: $mode) {
            // Keys of their own: the bar has room for some 100 points a side, less than the names of the two
            // modes take in half the languages, which say only "All" and "Compare" here.
            Text(String(localized: "qiraat.mode.all", defaultValue: "All Riwayat")).tag(Mode.ayah)
            Text(String(localized: "qiraat.mode.two", defaultValue: "Compare Two")).tag(Mode.duel)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityLabel("Explorer mode")
    }

    private var optionsMenu: some View {
        Menu {
            // The reader's two letters, tapped while the text behind them changes (four named sizes until
            // 2026-12-22).
            MenuTextSizeRow(arabic: .init($fontSize, in: 18...40, step: 2))
            // Real Differences | Every Difference left this menu for the page (`tierSection`).
            if lockedCount > 0 {
                Divider()
                Button {
                    showUnlock = true
                } label: {
                    Label("Compare All 20 Riwayat", systemImage: NewerSymbol.named("flask"))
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

    /// What the place's pictures are drawn from, made once for the place on the screen: every word's
    /// letters lined up, and the threads.
    private final class PictureMemo {
        var key = ""
        var threads: QiraatThreadsModel?
        var letters: [Int: QiraatLetterTable] = [:]
    }

    private func memo(_ place: QiraatPlace, side: String) -> PictureMemo {
        let key = "\(side)|\(place.key)|\(place.everyDifference)|\(place.sides.map(\.tag).joined(separator: ","))|\(face(""))"
        if pictures.key != key {
            pictures.key = key
            pictures.threads = nil
            pictures.letters = [:]
        }
        return pictures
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
                .heldToReadingColumn()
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
            // The place on screen, once it is built: only then is it known who still behind the beta switch
            // reads it differently.
            let built = place.flatMap { $0.surah == surahID && $0.hafsAyah == hafsAyah ? $0 : nil }
            let key = "\(surahID):\(hafsAyah)|\(everyDifference ? 1 : 0)|\(enabledTags.joined(separator: ","))|\(built == nil ? 0 : 1)"
            if bandMemo.key == key, let band = bandMemo.band { return band }
            let tags = enabledTags
            let previous = store.step(from: surahID, ayah: hafsAyah, forward: false, tags: tags, everyDifference: everyDifference)
            let next = store.step(from: surahID, ayah: hafsAyah, forward: true, tags: tags, everyDifference: everyDifference)
            let places = store.variantAyahs(surah: surahID, tags: tags, everyDifference: everyDifference)
            let band = Band(previous: previous.map { QiraatPlaceRef(surah: $0.surah, ayah: $0.ayah) },
                            next: next.map { QiraatPlaceRef(surah: $0.surah, ayah: $0.ayah) },
                            caption: !places.contains(hafsAyah) && built.map { !lockedReaders($0).isEmpty } == true
                                ? String(localized: "Differs in beta text")
                                : caption(places: places, alike: String(localized: "No riwayah differs in this surah")))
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
        // Under Real Differences a word may still be said with another letter or sound, so only the words
        // are said to be the same.
        case 1: return String(localized: "Same words here · 1 place in this surah")
        default: return String(localized: "Same words here · \(places.count) places in this surah")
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
                // A second line at large text rather than a shrink, then a cut (Abu, 2026-12-10:
                // "it's chopped").
                VStack(spacing: 2) {
                    HStack(spacing: 4) {
                        Text(ayahSheetTitle(surahNumber: surahID, ayahNumber: hafsAyah))
                            .font(.headline)
                            .foregroundColor(.primary)
                            .lineLimit(2)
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
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.center)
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
                VStack(spacing: 10) {
                    QiraatThreadsEmblem()
                        .frame(height: 58)

                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("New to the Explorer?")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("Every place where a riwayah reads a word differently, one ayah at a time. The tint marks what changes, down to the letter; the threads show who reads it which way; each card shows one such word and what it means. The bar at the bottom steps between places, and its title lists them.")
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
                }
                .padding(.vertical, 4)
                .id(Self.introRow)
            }
            .transition(.opacity)
        }
    }

    /// Real Differences | Every Difference, the word card's picker (Abu, 2026-12-12: "For the pickers I
    /// really like that should we use for qiraat explorer?"): on the page above the ayah, whose count it
    /// changes, in both modes. It was a switch in the options menu. The row a step scrolls back to.
    private var tierSection: some View {
        Section {
            Picker(String(localized: "Differences"), selection: $everyDifference) {
                Text("Real Differences").tag(false)
                Text("Every Difference").tag(true)
            }
            .pickerStyle(.segmented)
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
            .listRowBackground(Color.clear)
            .id(Self.topRow)
        }
    }

    /// Qiraat Stats as a capsule over the page, a tab's Stats door (Abu, 2026-12-20: "Put qiraat stats in
    /// qiraat explorer"): until then its one door was the first row of LEARN THE QIRAAT, at the foot. It
    /// stands above the Real | Every picker, the row a step scrolls back to, so it is there as the Explorer
    /// opens and out of the way while stepping. The toolbar has no room: a second button beside the options
    /// pushes All Riwayat | Compare Two off the middle. Greyed while Qiraat Stats is open behind.
    private var statsSection: some View {
        let isOpen = openScreens.contains(.qiraatNumbers)
        return Section {
            TabDoorCapsules(doors: [
                TabDoorCapsule(String(localized: "Stats"), systemImage: "chart.bar.xaxis",
                               closed: isOpen ? OpenScreen.qiraatNumbers.alreadyHereCaption : nil) {
                    if !statsOpen { statsOpen = true }
                },
                TabDoorCapsule(String(localized: "Every Place in a List"), systemImage: "list.bullet.rectangle") {
                    if !listOpen { listOpen = true }
                },
            ])
            .listRowBackground(Color.clear)
        }
    }

    /// The two compared, or every place the ten part: Compare Two's list holds the places where its own two
    /// readers do.
    private var placeSet: QiraatPlaceSet {
        guard mode == .duel, duelA != duelB, let a = QiraatRoster.voice(duelA)?.index, let b = QiraatRoster.voice(duelB)?.index else { return .all }
        return .part(a, b)
    }

    /// Every Place in a List (Abu, 2026-12-23): a tapped place brings this Explorer to it, and the list
    /// opens again with its filters, at the place last taken from it.
    private var placeList: some View {
        let set = placeSet
        let left = listSpot.flatMap { spot -> QiraatPlaceListSpot? in
            if spot.set == set { return spot }
            if case .browse = spot.set, case .browse = set { return spot }
            return nil
        }
        return QiraatPlaceListView(left?.set ?? set, at: left?.place) { place, spot in
            listSpot = spot
            listOpen = false
            go(to: place.surah, ayah: place.ayah)
        }
    }

    @ViewBuilder
    private var allSections: some View {
        introSection
        statsSection
        tierSection

        if let place, isShowable(place.key) {
            Section {
                ayahCard(place)
                openInQuranRow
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
                              systemImage: NewerSymbol.named("flask"))
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                } else if place.differingTags.contains(where: Settings.Riwayah.isBeta) {
                    // A beta riwayah reads a word of this ayah differently, so a BETA badge is on the
                    // page below: what it means, once, under the ayah (2026-12-05).
                    BetaTextNote()
                        .textCase(nil)
                }
            }

            threadsSection(place, sites: place.sites, side: "all",
                           tags: [Settings.Riwayah.hafsTag] + place.sides.filter { $0.change != nil }.map(\.tag))

            if place.sites.isEmpty {
                Section {
                    alikeRow(place)
                }
            } else {
                siteSections(place.sites, in: place, side: "all", label: nil)
            }

            listenSection(place.audioTags, surah: place.surah, ayah: place.hafsAyah)
            maddsSection(place, tags: [Settings.Riwayah.hafsTag] + place.sides.map(\.tag))
            textsSection(place)
            findSection
            moreSection(hasReference: place.hasReference)
            qiraatSection
        } else {
            // Nothing built for this place yet: its ayah needs no riwayah, so it is up at once. No
            // spinner unless the build runs long enough to see (`showBusy`, 0.6 s here): a door builds its
            // place as it comes on screen (`prewarm`), so an opening lands on a built place (Abu,
            // 2026-11-30: "when I open qiraat explorer STILL PROGRESS VIEW FOR LOADING").
            Section {
                pendingAyahCard
                openInQuranRow
            }
            if showBusy {
                Section {
                    loadingRow
                }
            }
        }
    }

    /// The way from a place to the page itself, right under the ayah it opens (Abu, 2026-12-20: "in Qiraat
    /// explorer have a button to open the ayah in quran"): until then it was the first row of MORE, at the
    /// foot of the page. The Quran tab opens the reader at the ayah, numbered as the riwayah the reader
    /// shows numbers it. From the reader's own comparison sheet too: the sheets close and the reader turns
    /// to the ayah the steps have led to (`AppLinkRouter`).
    private var openInQuranRow: some View {
        Button {
            Settings.shared.hapticFeedback()
            AppLinkRouter.open(.ayah(surah: surahID, ayah: hafsAyah))
        } label: {
            SettingsRowLabel(title: OpenInTab.quranTitle, systemImage: OpenInTab.quranSymbol)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Open \(ayahSheetTitle(surahNumber: surahID, ayahNumber: hafsAyah)) in the reader"))
    }

    private func ayahCard(_ place: QiraatPlace) -> some View {
        let differing = place.differingTags.count
        let available = place.sides.count - place.unavailableTags.count
        return ayahCard(text: place.hafsText, tokens: place.hafsTokens, tinted: place.hafsTint, english: place.english,
                        summary: differing > 0 ? String(localized: "\(differing) of \(available) riwayat differ")
                            : lockedReaders(place).isEmpty ? String(localized: "Same words in all") : String(localized: "Differs in beta text"),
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
                // The words read differently are tinted in it as they are in the Arabic.
                Text(tintedEnglish(english, text: text, tokens: tokens, tinted: tinted))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.vertical, 6)
    }

    private func tintedEnglish(_ english: String, text: String, tokens: [QiraatWordDiff.Token], tinted: QiraatTint.Spec) -> AttributedString {
        var out = AttributedString(english)
        guard !tinted.isEmpty, let ayah = QuranData.shared.ayah(surah: surahID, ayah: hafsAyah), ayah.textEnglishSaheeh == english else { return out }
        let places = tokens.indices.filter { index in
            tinted.words.contains(index)
                || tinted.letters.contains { NSIntersectionRange($0, NSRange(tokens[index].range, in: text)).length > 0 }
        }
        let spans = CrossLanguageWordHighlight.rendering(places: places, surah: surahID, ayah: ayah, transliteration: false)?.saheeh ?? []
        for span in spans {
            guard let range = Range(span, in: english), let start = AttributedString.Index(range.lowerBound, within: out),
                  let end = AttributedString.Index(range.upperBound, within: out) else { continue }
            out[start..<end].foregroundColor = accent
        }
        return out
    }

    /// One card per word read differently. `label` names each reading by its side (Compare Two) instead
    /// of by everyone who reads it.
    @ViewBuilder
    private func siteSections(_ sites: [QiraatSite], in place: QiraatPlace, side: String, label: ((QiraatSiteReading) -> String)?) -> some View {
        ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
            let stacked = QiraatSiteCopy.isStacked(site, at: dynamicTypeSize)
            let letters = letterTable(site, in: place, side: side, label: label)
            Section {
                ForEach(site.readings.map { SiteRow(id: Self.cardRow(site.id, reading: $0.id), reading: $0) }) { row in
                    let reading = row.reading
                    QiraatSiteReadingRow(reading: reading, site: site, label: label?(reading),
                                         emphasized: QiraatSiteCopy.isEmphasized(reading, in: site, labeled: label != nil),
                                         stacked: stacked, compared: comparedSet, accent: accent,
                                         fontName: face(reading.fontTag), fontSize: fontSize, customFace: customFace)
                }
                if let letters {
                    foldRow(String(localized: "Letter by Letter"), systemImage: "squareshape.split.2x2", count: nil, isOpen: $showLetters)
                    if showLetters {
                        QiraatLetterGrid(table: letters, accent: accent)
                            .equatable()
                            .padding(.vertical, 6)
                    }
                }
            } header: {
                QiraatSiteHeader(site: site, index: index, count: sites.count, accent: accent)
            } footer: {
                if let note = QiraatSiteCopy.footer(site) {
                    Text(note)
                        .font(.caption)
                }
            }
        }
    }

    /// A reading's row under an id of its own, so the threads can send the list to a word's card: the
    /// readings count from 0 on every card.
    private struct SiteRow: Identifiable {
        let id: String
        let reading: QiraatSiteReading
    }

    private static func cardRow(_ site: Int, reading: Int = 0) -> String { "site-\(site).\(reading)" }

    private func letterTable(_ site: QiraatSite, in place: QiraatPlace, side: String, label: ((QiraatSiteReading) -> String)?) -> QiraatLetterTable? {
        let memo = memo(place, side: side)
        if let table = memo.letters[site.id] { return table }
        let table = QiraatLetterTable(site.readings, names: { label?($0) ?? QiraatRoster.readers($0.tags) }, face: { face($0.fontTag) })
        memo.letters[site.id] = table
        return table
    }

    /// The ayah as threads, one for each riwayah on the screen: together where the words are the same, a
    /// lane for each reading where they are not.
    private func threadsSection(_ place: QiraatPlace, sites: [QiraatSite], side: String, tags: [String]) -> some View {
        let memo = memo(place, side: side)
        let model = memo.threads ?? QiraatThreadsModel(sites: sites, words: place.hafsTokens, tags: tags, face: face)
        memo.threads = model
        return Section {
            DataChartBlock(title: model.knots.isEmpty ? String(localized: "All Together") : String(localized: "Where They Part and Meet"),
                           note: threadsNote(model)) {
                VStack(alignment: .leading, spacing: 10) {
                    QiraatThreads(model: model) { site in soughtCard = Self.cardRow(site) }
                    QiraatCityLegend(voices: model.voices)
                }
            }
        }
    }

    private func threadsNote(_ model: QiraatThreadsModel) -> String {
        guard !model.knots.isEmpty else {
            return String(localized: "Each thread is a riwayah, in the color of its city. Here they run together from the first word to the last.")
        }
        var note = String(localized: "Each thread is a riwayah, in the color of its city. They run together where the words are the same and part where a word is read another way.")
        let bare = model.knots.filter { $0.skeleton != nil }
        if bare.contains(where: { !Settings.isHijaziFontName($0.lanes.first?.face ?? Settings.hijaziFontName) }) {
            note += " " + String(localized: "They part from the word with no dots or vowels: as the first copies wrote it, and under it the same letters in today's script.")
        } else if !bare.isEmpty {
            // Read in the Hijazi face, the readings are in the first copies' hand already: one line.
            note += " " + String(localized: "They part from the word as the first copies wrote it, with no dots or vowels.")
        }
        return note + " " + String(localized: "Tap a word for its card.")
    }

    /// Nothing to show under the chosen tier, and what the other one would: an ayah whose words are all the
    /// same may still be said with another vowel or a hamzah dropped.
    private func alikeRow(_ place: QiraatPlace) -> some View {
        let locked = lockedReaders(place)
        let sounds = soundsOnly(place)
        guard locked.isEmpty else {
            return readAlikeRow(String(localized: "Read differently by riwayat with beta text"),
                                detail: String(localized: "\(QiraatReaderNames.qiraatList(locked)): add their text, above, to see the word as they read it."),
                                symbol: NewerSymbol.named("flask"))
        }
        guard sounds > 0 else {
            let leaning = place.sides.filter { !Self.leaned(place, $0).isEmpty }.count
            guard leaning == 0 else {
                return readAlikeRow(String(localized: "No riwayah reads another word here"),
                                    detail: String(localized: "\(leaning) of \(place.sides.count) incline a vowel in it toward “eh” (imalah)."))
            }
            return readAlikeRow(String(localized: "No riwayah reads a word of this ayah differently"),
                                detail: String(localized: "Use the arrows to step to the nearest place where one does."))
        }
        return readAlikeRow(String(localized: "No riwayah reads another word here"),
                            detail: String(localized: "\(sounds) of \(place.sides.count) say a word of it with another letter or sound. Every Difference, above, shows where."))
    }

    /// The riwayat still behind the beta switch that the readings table lists as reading a word of this ayah
    /// otherwise than Hafs. A third of the places Qiraat Stats lists are theirs alone (528 of 1,636), and with
    /// the switch off the page said nobody differs at each of them, straight after the list named who does
    /// (2026-12-22).
    private func lockedReaders(_ place: QiraatPlace) -> [String] {
        guard lockedCount > 0 else { return [] }
        let shown = Set(enabledTags + [Settings.Riwayah.hafsTag])
        return Settings.Riwayah.allOptions.map(\.tag).filter { tag in
            !shown.contains(tag) && !QiraatVariantsStore.shared.listedWords(surah: place.surah, ayah: place.hafsAyah, tag: tag,
                                                                           hafs: place.hafsTokens).isEmpty
        }
    }

    /// How many riwayat say a word of this ayah with another letter or sound, where Real Differences shows
    /// the words alone.
    private func soundsOnly(_ place: QiraatPlace) -> Int {
        guard !everyDifference else { return 0 }
        return place.sides.filter { side in side.change.map { !$0.hafsWords.isEmpty || !$0.riwayahWords.isEmpty } ?? false }.count
    }

    /// The words of this ayah a riwayah leans a vowel of where Hafs does not. A lean earns a word no card
    /// (it runs through a whole reading), so an ayah with nothing else on it says it here.
    private static func leaned(_ place: QiraatPlace, _ side: QiraatPlaceSide) -> [Int: UInt32] {
        guard let change = side.change else { return [:] }
        let words = side.hafsBase..<(side.hafsBase + place.hafsTokens.count)
        return change.diff.pairs.reduce(into: [:]) { leaned, pair in
            let own = change.diff.riwayah[pair.value].text
            guard words.contains(pair.key), QiraatAlignment.leans(own, unlike: change.diff.hafs[pair.key].text) else { return }
            leaned[pair.key - side.hafsBase] = QiraatAlignment.lean(own)
        }
    }

    /// As `alikeRow`, for two.
    private func alikeRow(_ duel: QiraatDuelPlace) -> some View {
        let same = [duel.a, duel.b].allSatisfy { tag in
            duel.place.side(tag)?.change.map { $0.hafsWords.isEmpty && $0.riwayahWords.isEmpty } ?? true
        }
        guard !everyDifference, !same else {
            let leaned = [duel.a, duel.b].map { tag in duel.place.side(tag).map { Self.leaned(duel.place, $0) } ?? [:] }
            guard leaned[0] == leaned[1] else {
                return readAlikeRow(String(localized: "\(shortName(duel.a)) and \(shortName(duel.b)) read the same words here"),
                                    detail: leaned.contains(where: \.isEmpty)
                                        ? String(localized: "One of the two inclines a vowel in it toward “eh” (imalah).")
                                        : String(localized: "Both incline its vowels toward “eh” (imalah), each in his own way."))
            }
            return readAlikeRow(String(localized: "\(shortName(duel.a)) and \(shortName(duel.b)) read this ayah alike"),
                                detail: String(localized: "Use the arrows to step to the nearest place where the two part ways."))
        }
        return readAlikeRow(String(localized: "\(shortName(duel.a)) and \(shortName(duel.b)) read the same words here"),
                            detail: String(localized: "Where one says a word with another letter or sound, Every Difference, above, shows it."))
    }

    // MARK: Find another place

    /// Moves to an ayah, or (nil) to a surah's first place.
    private func go(to surah: Int, ayah: Int?) {
        if let ayah {
            surahID = surah
            hafsAyah = ayah
        } else if mode == .ayah {
            surahID = surah
            hafsAyah = store.variantAyahs(surah: surah, tags: buildTags, everyDifference: everyDifference).first ?? 1
        } else {
            // Seek the surah's first place only when that is a NEW build: the same surah picked
            // again leaves `buildKey` unchanged, and a flag left armed (or set outside Compare
            // Two, which alone consumes it) hijacked a later, unrelated rebuild.
            let changes = surahID != surah || hafsAyah != 1
            surahID = surah
            hafsAyah = 1
            seekInSurah = changes
        }
    }

    /// The surah as a square an ayah, the 114 surahs, and the places by what changes: each a picture of
    /// where the readings part and the way there.
    private var findSection: some View {
        let tags = buildTags, every = everyDifference
        // Two riwayat neither of which is Hafs have no count of their own before their texts are compared.
        let counted = mode == .ayah || duelA.isEmpty || duelB.isEmpty
        let key = "\(tags.joined(separator: ","))|\(every)"
        return Section {
            DataChartBlock(title: String(localized: "\(QiraatPrintNumbers.surahName(surahID)), Ayah by Ayah"),
                           note: mode == .ayah ? String(localized: "A square for each ayah, stronger where more riwayat read a word differently. Tap one to go there.")
                            : String(localized: "A square for each ayah, filled where the two read a word differently. Tap one to go there.")) {
                QiraatSurahMosaic(surah: surahID, differing: differingInSurah, compared: mode == .ayah ? tags.count : 1,
                                  alike: !every ? String(localized: "Same words")
                                    : mode == .ayah ? String(localized: "qiraat.sameForAll", defaultValue: "Read the same by all") : String(localized: "Read alike"),
                                  current: hafsAyah, accent: accent) {
                    go(to: surahID, ayah: $0)
                }
            }

            if counted {
                DataChartBlock(title: String(localized: "The 114 Surahs"),
                               note: String(localized: "How much of each surah is read more than one way, as a share of its ayahs. Tap one to go to its first place.")) {
                    QiraatCounted(key: key, make: { QiraatSurahCounts.make(tags: tags, everyDifference: every) }) { counts in
                        QiraatSurahSkyline(counts: counts ?? Array(repeating: 0, count: 114), current: surahID, accent: accent) { go(to: $0, ayah: nil) }
                    }
                }
            }

            DataChartBlock(title: String(localized: "By What Changes"),
                           note: String(localized: "The ayahs where a word is read more than one way, by what changes in it. Tap one for the next of its kind.")) {
                let pair = mode == .duel, shown = pair ? [duelA, duelB] : [Settings.Riwayah.hafsTag] + tags
                QiraatCounted(key: "\(pair)|\(shown.joined(separator: ","))|\(every)", make: {
                    QiraatKindPlaces.make(tags: shown, pair: pair, everyDifference: every)
                }) { places in
                    QiraatKindDoors(places: places, current: QiraatPrintNumbers.surahStarts[surahID - 1] + hafsAyah - 1, accent: accent) { ayah in
                        let place = QiraatPrintNumbers.place(ayah)
                        go(to: place.surah, ayah: place.ayah)
                    }
                }
            }
        } header: {
            Text("FIND ANOTHER PLACE")
        }
    }

    /// For each ayah of the surah, how many riwayat read a word of it differently (Compare Two: one where
    /// the two part).
    private var differingInSurah: [Int] {
        var counts = [Int](repeating: 0, count: ScriptureCitations.ayahCounts[surahID - 1])
        switch mode {
        case .ayah:
            // Before the index is in, a lookup would parse it here, on the main thread.
            guard indexReady else { return counts }
            for tag in enabledTags {
                for (ayah, words) in store.places(surah: surahID, tag: tag)
                where counts.indices.contains(ayah - 1) && QiraatPlacesStore.counts(words, everyDifference: everyDifference) { counts[ayah - 1] += 1 }
            }
        case .duel:
            guard duelNavigation?.key == duelBandKey else { return counts }
            for ayah in duelNavigation?.placesInSurah ?? [] where counts.indices.contains(ayah - 1) { counts[ayah - 1] = 1 }
        }
        return counts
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

    /// The madds of the ayah, kind by kind, and how long each reader holds them (Abu, 2026-12-15: "And
    /// qiraat explorer??"). Found in each riwayah's own text, so a madd only some read is marked as theirs.
    @ViewBuilder
    private func maddsSection(_ place: QiraatPlace, tags: [String]) -> some View {
        let compared = tags.filter { place.madds[$0] != nil }
        let entries = QiraatMaddEntry.entries(place.madds, tags: compared)
        Section {
            foldRow(String(localized: "Madds in This Ayah"), systemImage: "waveform.path",
                    count: entries.reduce(0) { $0 + $1.count }, isOpen: $showMadds)
            if showMadds {
                ForEach(entries) { entry in
                    QiraatMaddsInAyah(entry: entry, compared: compared, accent: accent, face: face, customFace: customFace, fontSize: fontSize)
                }
                if entries.isEmpty {
                    Text("No long vowel here meets a hamzah or a resting letter, so each is held for 2 counts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                QiraatMaddsDoorRow()
            }
        }
    }

    /// A row that folds what is under it open and shut, with how many there are.
    private func foldRow(_ title: String, systemImage: String, count: Int?, isOpen: Binding<Bool>) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            isOpen.wrappedValue.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .foregroundColor(accent)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(title)
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
                if let count {
                    Text("\(count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Image(systemName: isOpen.wrappedValue ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A line about some of the readers, then the readers as their pills: names are pills wherever they are
    /// listed (Abu, 2026-12-28: "how come we not using qiraah pills I thought I told u to use it everywhere").
    private func readersRow(_ title: String, tags: [String]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            QiraatReadersFlow(tags: tags, accent: accent, compact: true)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func textsSection(_ place: QiraatPlace) -> some View {
        let differing = place.differingTags
        Section {
            foldRow(String(localized: "Each Riwayah's Whole Ayah"), systemImage: "text.alignright", count: place.sides.count, isOpen: $showTexts)

            if showTexts {
                ForEach(differing, id: \.self) { tag in
                    riwayahTextRow(tag, place: place)
                }
                if !place.alikeTags.isEmpty {
                    readersRow(String(localized: "Same words as Hafs here (\(QiraatReaderNames.count(place.alikeTags)))"), tags: place.alikeTags)
                }
                if !place.unavailableTags.isEmpty {
                    readersRow(String(localized: "Not a separate ayah in"), tags: place.unavailableTags)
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
                Text(Surah.arabicLabel(option.arabic))
                    .arabicName(.caption)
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
            // The place as a link: it opens the reader at this ayah with its Qiraah Comparison over it
            // (`AppLink.qiraah`), where every riwayah's reading of it is side by side.
            Button {
                AppLinkShare.share(.qiraah(surah: surahID, ayah: hafsAyah),
                                   title: String(localized: "Qiraah Comparison of \(ayahSheetTitle(surahNumber: surahID, ayahNumber: hafsAyah))"))
            } label: {
                SettingsRowLabel(title: String(localized: "Share Link"), systemImage: "square.and.arrow.up",
                                 subtitle: String(localized: "Opens this ayah's Qiraah Comparison in the app"))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
                    SettingsRowLabel(title: String(localized: "Compare All 20 Riwayat"), systemImage: NewerSymbol.named("flask"),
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
        LoadingStateView("Lining up the riwayat…", symbol: "arrow.left.and.right.text.vertical")
            .frame(maxWidth: .infinity, minHeight: 72)
    }

    private func readAlikeRow(_ title: String, detail: String, symbol: String = "checkmark.circle") -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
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
        statsSection
        tierSection

        if let duel, isShowable(duel.place.key), (duel.a == duelA && duel.b == duelB) || !showBusy {
            Section {
                duelTextRow(duel, tag: duel.a, tinted: duel.aTint)
                duelTextRow(duel, tag: duel.b, tinted: duel.bTint)
                openInQuranRow
            } footer: {
                // Either side beta: what its BETA badge means (2026-12-05).
                if Settings.Riwayah.isBeta(duel.a) || Settings.Riwayah.isBeta(duel.b) {
                    BetaTextNote()
                        .textCase(nil)
                }
            }

            if duel.isAvailable(duel.a), duel.isAvailable(duel.b) {
                threadsSection(duel.place, sites: duel.sites, side: "\(duel.a)>\(duel.b)", tags: [duel.a, duel.b])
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
                    alikeRow(duel)
                }
            } else {
                siteSections(duel.sites, in: duel.place, side: "\(duel.a)>\(duel.b)") { reading in
                    // A beta side's name says so on its card, as its text row's badge does above.
                    let tag = reading.tags.first ?? ""
                    return Settings.Riwayah.isBeta(tag) ? String(localized: "\(shortName(tag)) (Beta)") : shortName(tag)
                }
            }

            listenSection(duel.place.audioTags, surah: duel.place.surah, ayah: duel.place.hafsAyah)
            maddsSection(duel.place, tags: [duel.a, duel.b])
            pairSection(duel)
            findSection
            moreSection(hasReference: duel.place.hasReference)
            qiraatSection
        } else {
            // As All Riwayat: the band's ayah alone until a slow build shows the spinner.
            Section {
                if showBusy {
                    loadingRow
                } else {
                    pendingAyahCard
                }
                openInQuranRow
            }
        }
    }

    /// The pair among all 190 of the twenty, and the Companions behind their two imams.
    @ViewBuilder
    private func pairSection(_ duel: QiraatDuelPlace) -> some View {
        if let a = QiraatRoster.voice(duel.a), let b = QiraatRoster.voice(duel.b) {
            Section {
                QiraatCounted(key: "pairs", make: { QiraatWordNumbers.make() }) { numbers in
                    DataChartBlock(title: String(localized: "How Often They Agree"), note: numbers.map { agreementNote($0, a, b) }) {
                        if let numbers {
                            QiraatPairDots(numbers: numbers, a: a.index, b: b.index, accent: accent) { first, second in
                                compare(QiraatRoster.voices[first].tag, QiraatRoster.voices[second].tag)
                            }
                        } else {
                            Color.clear.frame(height: 150)
                        }
                    }
                }
                if a.imam != b.imam {
                    DataChartBlock(title: String(localized: "Where Their Chains Meet"),
                                   note: String(localized: "The Companions whose recitation reached each imam through his teachers. The names in bold stand behind both, and all of it goes back to the Prophet ﷺ.")) {
                        QiraatPairChains(first: QiraatRoster.imams[a.imam], second: QiraatRoster.imams[b.imam])
                    }
                }
            } header: {
                Text("THESE TWO")
            }
        }
    }

    private func agreementNote(_ numbers: QiraatWordNumbers, _ a: QiraatRoster.Voice, _ b: QiraatRoster.Voice) -> String {
        String(localized: "Of \(numbers.named[a.index][b.index].formatted()) places in the readings table, \(shortName(a.tag)) and \(shortName(b.tag)) read \(numbers.alike[a.index][b.index].formatted()) the same way.")
            + " " + String(localized: "Each dot is a pair of the twenty, further along the more they agree; two narrators of one imam wear his city's color. Tap a dot to compare that pair.")
    }

    /// Puts two riwayat against each other, or offers the beta texts where one of them is still locked.
    private func compare(_ a: String, _ b: String) {
        let shown = Set(enabledTags + [Settings.Riwayah.hafsTag])
        guard shown.contains(a), shown.contains(b) else {
            showUnlock = true
            return
        }
        duelARaw = a
        duelBRaw = b
    }

    private func duelTextRow(_ duel: QiraatDuelPlace, tag: String, tinted: QiraatTint.Spec) -> some View {
        let option = Settings.Riwayah.option(for: tag)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(fullName(tag))
                    .font(.subheadline.weight(.semibold))
                Text(Surah.arabicLabel(option.arabic))
                    .arabicName(.caption)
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
                                      everyDifference: every, count: count) { surah, ayah in go(to: surah, ayah: ayah) }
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
                Text(marked: reading.transliteration)
                    .font(.caption)
                    .italic()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    // The reading's transliteration and English rendering keep their own direction in
                    // the Arabic interface; the row around them follows it.
                    .leftToRightContent()
            }
            // A one-sense site says its meaning once, under the readings (`QiraatSiteCopy.footer`).
            if site.sharedEnglish == nil, site.oneMeaning == nil, !reading.english.isEmpty {
                Text(reading.english)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
            // The reference's word on the form ("This is a passive form IV verb."): why two readings
            // of one sense are put in different English, and what a reading of another sense does.
            if !reading.explanation.isEmpty {
                QuotedArabicText(reading.explanation, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
        }
        // `OneRow`, not a `Group`: this is a List row on the explorer, and a Group round a branch
        // leaves it a branch.
        return OneRow {
            VStack(alignment: .leading, spacing: 8) {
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
                // The notes on the words that change (a silah, a haa of the pronoun) take the row's
                // whole width, under the words as well as the readers: beside the Arabic, a reader
                // column as narrow as one name squeezed each note to a word a line.
                if !reading.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(reading.notes) { note in
                            QiraatSiteNoteChip(note: note, accent: accent, fontName: fontName)
                        }
                    }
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
            Text.markingBeta(label)
                .font(.subheadline.weight(.semibold))
        } else {
            // Hafs's reading is named like every other (it was "Hafs" with an "also" line): by qiraah,
            // each a chip that opens to its riwayat, and how many riwayat that is.
            QiraatReadersFlow(tags: reading.tags, accent: accent)
            FlowLayout(spacing: 8) {
                Text(QiraatReaderNames.count(reading.tags))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // The same readers as twenty beads, so the cards of a place are told apart at a glance.
                QiraatReaderBeads(tags: reading.tags).equatable()
            }
        }
    }
}

/// One change a reading makes to one word that the reference does not name, as a pill: the word in
/// the accent and what its print marks on it ("Plural mīm linked with a small wāw").
struct QiraatSiteNoteChip: View {
    let note: QiraatSiteNote
    let accent: Color
    let fontName: String

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(verbatim: note.word)
                .font(.custom(fontName, size: 18, relativeTo: .body))
                .foregroundColor(accent)
                .environment(\.layoutDirection, .rightToLeft)
                .fixedSize()
            Text(verbatim: note.text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.10)))
        .accessibilityElement(children: .combine)
    }
}

/// Who reads a reading, a chip a qiraah (Abu, 2026-12-01: "Instead of saying qiraah (riwayah +
/// riwayah) maybe just say qiraah and if u tap on the qiraah it shows the riwayaat?"). A qiraah whose
/// riwayat all read it is its imam's name, tinted; a riwayah that reads it without its twin keeps its
/// own name ("ad-Duri an Abi Amr"), outlined, since naming the imam alone would say the other read it
/// too. A tap opens the qiraah's card at the chip (`QiraahCard`), the way a hadith's marfoo‘ or
/// Agreed Upon chip opens its explanation (Abu: "open it like how clicking on marfuu or agreed upon
/// works"); it had opened in place to name the riwayat.
struct QiraatReadersFlow: View {
    let tags: [String]
    let accent: Color
    /// The smaller chip of a narrow tile: the word card's by-qiraah grid names each tile's qiraah with
    /// it (Abu, 2026-12-12: "use the pills though like in qiraat explorer"), and the full-size chip
    /// with its BETA badge ran past a two-across tile.
    var compact = false
    /// The BETA badge on a beta qiraah's chip. It is about the app's machine-read TEXT of that riwayah,
    /// so a list whose words come from elsewhere (the hold sheet's Other Qiraat, from the Quran.com
    /// reference) leaves it off.
    var showsBeta = true
    /// The rows of chips centered, under a centered word (an article's readings card).
    var centered = false
    /// The qiraah whose card is up, by its imam.
    @State private var explaining: String?
    /// The imam whose page the card opened.
    @State private var opened: QiraahMasterProfile?

    var body: some View {
        let qiraat = QiraatReaderNames.qiraat(tags)
        let flow = centered ? AnyLayout(CenteredChipFlow(spacing: 6)) : AnyLayout(LeadingChipFlow(spacing: 6))
        flow {
            ForEach(qiraat) { qiraah in
                chip(qiraah)
            }
        }
        .sheet(item: $opened) { profile in
            NavigationStack {
                QiraahMasterDetailView(profile: profile)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { opened = nil }
                        }
                    }
            }
        }
    }

    private func chip(_ qiraah: QiraatReaderNames.Qiraah) -> some View {
        let whole = qiraah.whole
        return Button {
            Settings.shared.hapticFeedback()
            explaining = qiraah.id
        } label: {
            // A beta qiraah's chip carries the badge (2026-12-05): a qiraah is wholly beta or not, and
            // its chip is what names its reading of the word.
            HStack(spacing: 5) {
                Text(qiraah.name)
                    .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    // One line, but for a name wider than the space beside the words (`LeadingChipFlow`).
                    .lineLimit(compact && !centered ? 1 : 2)
                    .multilineTextAlignment(.leading)
                if qiraah.beta, showsBeta {
                    BetaBadge()
                }
            }
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 4 : 5)
            .background(ChipShape(.caption).fill(accent.opacity(whole ? 0.12 : 0)))
            .overlay(ChipShape(.caption).strokeBorder(accent.opacity(whole ? 0 : 0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // The card's arrow at the chip that asked.
        .cardPopover(isPresented: Binding(get: { explaining == qiraah.id },
                                          set: { if $0 { explaining = qiraah.id } else if explaining == qiraah.id { explaining = nil } })) {
            QiraahCard(qiraah: qiraah, accent: accent) { profile in
                explaining = nil
                // The page rises once the card has gone.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { opened = profile }
            }
            .qiraahCardPresentation()
        }
        .accessibilityLabel(Text(verbatim: (qiraah.whole ? qiraah.name + JoinSeparator.dot + qiraah.riwayat : qiraah.name)
                                 + (qiraah.beta && showsBeta ? JoinSeparator.dot + String(localized: "Beta") : "")))
        .accessibilityHint(Text("Shows who the imam was and his riwayat"))
    }
}

/// A qiraah's card, at its chip (Abu, 2026-12-01: "when showing the riwayaat after u touch it might as
/// well also put in other info about the qiraat like how old assim was how old each one was (when they
/// died) waht city etc"): the imam, his number among the ten and what his reading is known for; his
/// city, birth, death and age; his two riwayat the same way, the ones that read the word here filled;
/// whom he read on and through whom it reaches the Companions, each group's deaths as one range; and
/// his page. Ages are the years between the birth and death years the profiles give, in hijri years.
struct QiraahCard: View {
    /// What the card is about. The Explorer's chips ask which riwayat read a word (`reading`); the
    /// reader's riwayah menu, Share Ayah's and a chip of the tree of the ten pick one riwayah out
    /// (`picked`), with their own line in the accent (nil says none) and a word under its box.
    enum Focus: Equatable {
        case reading
        case picked(line: String?, badge: String?)
    }

    let qiraah: QiraatReaderNames.Qiraah
    let accent: Color
    var focus: Focus = .reading
    var openProfile: ((QiraahMasterProfile) -> Void)? = nil
    /// The chain page the tree's chip opened before the card (Abu, 2026-12-01: "Yes do all of that"),
    /// now a door at the card's foot; nil leaves it out.
    var openChain: (() -> Void)? = nil

    var body: some View {
        // Its own height where the screen has room, and a scroll where it does not.
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
    }

    /// The riwayat of this chip that read the word, canonical.
    private var reading: Set<String> { Set(qiraah.tags.map(Settings.Riwayah.canonicalTag)) }

    private func reads(_ narrator: RiwayahNarratorProfile) -> Bool {
        reading.contains(Settings.Riwayah.canonicalTag(narrator.id))
    }

    /// The years between a birth and a death year, where the birth year is known.
    static func age(born: Int?, died: Int) -> Int? {
        born.map { died - $0 }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let master = QiraatProfiles.master(id: qiraah.teacher) {
                let narrators = QiraatProfiles.narrators(ofMaster: master.id)
                heading(master)
                Text(verbatim: master.summary)
                    .font(.subheadline)
                facts(master)
                switch focus {
                case .reading:
                    here(narrators)
                case .picked(let line, _):
                    if let line {
                        Text(verbatim: line)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(accent)
                    }
                }
                // The two narrators' boxes one height, whoever has the birth year, the age or the caption.
                HStack(alignment: .top, spacing: 8) {
                    ForEach(narrators) { narrator in
                        narratorBox(narrator)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                readOn(master.id)
                if Self.age(born: master.bornAH, died: master.diedAH) != nil
                    || narrators.contains(where: { $0.bornAH != nil }) {
                    Text("Ages are in hijri years, from the years of birth and death the sources give, so one may be a year out.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let openChain {
                    door(String(localized: "Chain of Narrators"), systemImage: "arrow.triangle.branch", action: openChain)
                }
                if let openProfile {
                    door(String(localized: "About \(master.id.localizedDisplay)"), systemImage: "person.text.rectangle") {
                        openProfile(master)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .popoverCardWidth(320)
    }

    /// A full-width tinted button at the card's foot, as a hadith term's card opens its tree.
    private func door(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .foregroundColor(accent)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.14)))
        }
        .buttonStyle(.plain)
    }

    /// "Asim" over "Imam 5 of the ten", his Arabic name at the far side.
    private func heading(_ master: QiraahMasterProfile) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: master.id.localizedDisplay)
                    .font(.headline)
                if let ordinal = QiraatProfiles.ordinal(ofMaster: master.id) {
                    Text("Imam \(ordinal) of the ten")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            // The Arabic beside the transliteration; an Arabic-script interface already writes it.
            if !AppLanguage.isArabicScript {
                Text(verbatim: Surah.arabicLabel(master.arabic))
                    .arabicName(.headline)
                    .foregroundColor(accent)
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
    }

    /// The imam's city, birth, death and age, a tile each. Where no birth year is recorded, the age
    /// tile says so rather than leaving the question open.
    private func facts(_ master: QiraahMasterProfile) -> some View {
        let count = master.bornAH == nil ? 3 : 4
        // Equals: the tiles shrink together, then go two to a row, then one, never one value shrunk
        // alone ("Damascus" came out smaller than "118 AH" beside it; Abu, 2026-12-10: "it's
        // chopped"). Equal columns, so the fit is judged by the widest tile.
        return ShrinkTogether {
            SummaryTileGrid(columns: count, spacing: 6, alignment: .top) { factTiles(master) }
        } fallback: {
            ShrinkTogether {
                SummaryTileGrid(columns: 2, spacing: 6, alignment: .top) { factTiles(master) }
            } fallback: {
                SummaryTileGrid(columns: 1, spacing: 6, alignment: .top) { factTiles(master) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func factTiles(_ master: QiraahMasterProfile) -> some View {
        tile(String(localized: "City"), master.city.localizedDisplay)
        if let born = master.bornAH {
            tile(String(localized: "Born"), String(localized: "\(String(born).localizedDigits) AH"))
        }
        tile(String(localized: "Died"), String(localized: "\(String(master.diedAH).localizedDigits) AH"),
             under: String(localized: "\(String(master.diedCE).localizedDigits) CE"))
        if let age = Self.age(born: master.bornAH, died: master.diedAH) {
            tile(String(localized: "Age"), age.formatted())
        } else {
            tile(String(localized: "Age"), String(localized: "Unknown"), under: String(localized: "No birth year"))
        }
    }

    private func tile(_ label: String, _ value: String, under: String? = nil) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: label.localizedUppercase)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(verbatim: value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
            if let under {
                Text(verbatim: under)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.07)))
    }

    /// Which of his riwayat read the word this way, in the accent: the line a hadith's card gives as
    /// "This hadith: ...".
    private func here(_ narrators: [RiwayahNarratorProfile]) -> some View {
        let names = narrators.filter(reads).map { $0.name.localizedDisplay }
        let line: String
        if names.count == 1, narrators.count > 1 {
            line = String(localized: "Here: only \(names[0]) reads it this way.")
        } else if names.count == 2 {
            line = String(localized: "Here: \(names[0]) and \(names[1]) both read it this way.")
        } else {
            // Every imam has two narrators, so only the two lines above are ever said.
            line = String(localized: "Here: \(QiraatReaderNames.list(names)) read it this way.")
        }
        return Text(verbatim: line)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(accent)
    }

    /// One riwayah: its narrator's Arabic and English name, his city, birth, death and age. Filled in
    /// the accent where it reads the word here; a beta riwayah is marked.
    private func narratorBox(_ narrator: RiwayahNarratorProfile) -> some View {
        let filled = reads(narrator)
        let ink: Color = filled ? .white : .primary
        let soft: Color = filled ? Color.white.opacity(0.85) : .secondary
        let beta = Settings.Riwayah.option(for: narrator.id).beta
        // The two boxes are equals, one height: a long line takes a second line in its box rather
        // than shrinking beside the other's (Abu, 2026-12-10: "it's chopped").
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: Surah.arabicLabel(narrator.arabic))
                    .arabicName(.headline)
                    .foregroundColor(filled ? .white : accent)
                    .lineLimit(2)
                Spacer(minLength: 2)
                if beta {
                    Text("BETA")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(filled ? accent : .white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(filled ? Color.white : accent))
                }
            }
            Text(verbatim: narrator.name.localizedDisplay)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(ink)
                .lineLimit(2)
            Group {
                Text(verbatim: narrator.city.localizedDisplay)
                if let born = narrator.bornAH {
                    Text("Born \(String(born).localizedDigits) AH")
                }
                Text("Died \(String(narrator.diedAH).localizedDigits) AH")
                Text("\(narrator.diedCE.localizedDigits) CE")
                if let age = Self.age(born: narrator.bornAH, died: narrator.diedAH) {
                    Text("Aged \(age.formatted())")
                }
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundColor(soft)
            .lineLimit(2)
            if let caption = caption(filled: filled) {
                Text(verbatim: caption)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(filled ? .white : .secondary)
                    .lineLimit(2)
                    .padding(.top, 3)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(filled
                      ? AnyShapeStyle(LinearGradient(colors: [accent, accent.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
                      : AnyShapeStyle(Color.primary.opacity(0.07)))
        )
        .accessibilityElement(children: .combine)
    }

    /// The word under a narrator's box: whether he reads the word here (the Explorer), or the picked
    /// riwayah's own word under its box alone.
    private func caption(filled: Bool) -> String? {
        switch focus {
        case .reading:
            return filled ? String(localized: "Reads it this way") : String(localized: "Reads it otherwise")
        case .picked(_, let badge):
            return filled ? badge : nil
        }
    }

    /// Whom he read on, and the Companions they read on, each group's deaths as one range ("if theres
    /// multiple people provide a range of dates for them").
    @ViewBuilder
    private func readOn(_ id: String) -> some View {
        if let chain = QiraatIsnad.imamChains[id] {
            VStack(alignment: .leading, spacing: 6) {
                if !chain.teachers.isEmpty {
                    group(String(localized: "The Successors"), names: chain.teachers.map(\.name),
                          years: QiraatIsnad.diedRange(chain.teachers))
                }
                group(String(localized: "The Companions"), names: chain.companions.map(\.short),
                      years: QiraatIsnad.diedRange(chain.companions.map(\.node)))
            }
        }
    }

    private func group(_ title: String, names: [String], years: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            // The years drop under the title when the two miss one line, never shrunk (Abu,
            // 2026-12-10: "it's chopped").
            BesideOrBelow(spacing: 16) {
                Text(verbatim: title.localizedUppercase)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
            } value: {
                Text(verbatim: years)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: names.joined(separator: AppLanguage.isArabicScript ? "\u{060C} " : ", "))
                .font(.caption)
        }
    }
}

extension QiraatReaderNames.Qiraah {
    /// The qiraah a riwayah belongs to, that riwayah alone picked out (`QiraahCard.Focus.picked`).
    /// Hafs is Asim's, as every other riwayah is its imam's.
    static func picking(_ tag: String) -> QiraatReaderNames.Qiraah {
        let option = Settings.Riwayah.option(for: tag)
        return QiraatReaderNames.Qiraah(teacher: option.teacher, tags: [Settings.Riwayah.canonicalTag(option.tag)],
                                        whole: false, beta: option.beta)
    }
}

/// A riwayah's qiraah card, at the view it is put on, and its imam's page in a sheet from the card
/// (Abu, 2026-12-01, of the Explorer's card: "is there anyone else we can do stuff like that cuase i
/// really like that makes things easy to see and shows more info"). The reader's riwayah menu and
/// Share Ayah's options each have an "About" row that raises it at the control.
struct RiwayahCardModifier: ViewModifier {
    @Binding var isPresented: Bool
    let tag: String
    let accent: Color
    /// The line in the accent: "You are reading Warsh an Nafi."
    var line: String?
    /// The word under the riwayah's box.
    var badge: String?
    @State private var opened: QiraahMasterProfile?

    func body(content: Content) -> some View {
        content
            .cardPopover(isPresented: $isPresented) {
                QiraahCard(qiraah: .picking(tag), accent: accent, focus: .picked(line: line, badge: badge)) { profile in
                    isPresented = false
                    // The page rises once the card has gone.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { opened = profile }
                }
                .qiraahCardPresentation()
            }
            .sheet(item: $opened) { profile in
                NavigationStack {
                    QiraahMasterDetailView(profile: profile)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { opened = nil }
                            }
                        }
                }
            }
    }
}

extension View {
    /// The card of the riwayah `tag`, raised at this view (`RiwayahCardModifier`), saying that it is
    /// the one being read, or (`shared`) the one a shared ayah is taken from.
    func riwayahCard(isPresented: Binding<Bool>, tag: String, accent: Color, shared: Bool = false) -> some View {
        let label = Settings.Riwayah.option(for: tag).displayLabel(omitsDefaultSuffix: true)
        return modifier(RiwayahCardModifier(
            isPresented: isPresented, tag: tag, accent: accent,
            line: shared ? String(localized: "This ayah is shared as \(label) reads it.") : String(localized: "You are reading \(label)."),
            badge: shared ? String(localized: "Shared") : String(localized: "Your riwayah")))
    }

    /// A popover that stays a popover on the phone (iOS 16.4), where it would otherwise rise as a
    /// sheet; before 16.4 a sheet at the medium height. The hadith chips' `compactPopover`, kept here
    /// so the Quran's files do not need the Hadith tab's.
    @ViewBuilder
    func qiraahCardPresentation() -> some View {
        if #available(iOS 16.4, *) {
            presentationCompactAdaptation(.popover)
        } else {
            presentationDetents([.medium])
        }
    }
}

/// What the reference's category code says about a site, a part a chip (Abu, 2026-12-01: "Yes do all
/// of that", of the "Differs in sense" headers explaining themselves the way a hadith's chips do).
/// The legend is the one `QiraatVariantsStore.Juncture.senseNote` infers from the matrix: "A" renders
/// differently in English, "B" alike, an "M" suffix where the early codices spell the word differently.
enum QiraatSiteTerm: String, Identifiable, CaseIterable {
    case sense, form, codices

    var id: String { rawValue }

    /// The parts of a code, in the caption's order.
    static func of(_ category: String?) -> [QiraatSiteTerm] {
        guard let category, !category.isEmpty else { return [] }
        var terms: [QiraatSiteTerm] = []
        switch category.first {
        case "A": terms.append(.sense)
        case "B": terms.append(.form)
        default: break
        }
        if category.hasSuffix("M") { terms.append(.codices) }
        return terms
    }

    /// The caption's own words.
    var title: String {
        switch self {
        case .sense: return String(localized: "Differs in sense")
        case .form: return String(localized: "Same sense, another form")
        case .codices: return String(localized: "The early codices spell it differently")
        }
    }

    var arabic: String {
        switch self {
        case .sense: return "اختِلَافٌ فِي المَعنَى"
        case .form: return "اختِلَافٌ فِي اللَّفظ"
        case .codices: return "اختِلَافُ الرَّسم"
        }
    }

    var systemImage: String {
        switch self {
        case .sense: return "text.bubble"
        case .form: return "waveform"
        case .codices: return "book.closed"
        }
    }

    /// What the scholars mean by it.
    var meaning: String {
        switch self {
        case .sense:
            return String(localized: "The readings carry different meanings, and each is Quran as it was sent down. Neither cancels the other: together they say more than either says alone.")
        case .form:
            return String(localized: "The readings mean the same thing. They differ in a vowel, a letter or how a word is said, as the Arabs the Quran came down among spoke it.")
        case .codices:
            return String(localized: "The copies of the Quran that Uthman sent to the cities spell this word differently, and each city's reading follows its own copy. Every spelling is the Quran's.")
        }
    }

    /// A known place it happens, in the Arabic of each reading, Hafs's first.
    var example: [String] {
        switch self {
        case .sense: return ["مَٰلِكِ", "مَلِكِ"]
        case .form: return ["عَلَيۡهِمۡ", "عَلَيۡهُمۡ"]
        case .codices: return ["وَسَارِعُوٓا۟", "سَارِعُوٓا۟"]
        }
    }

    /// Who reads the example which way, and what it comes to.
    var exampleNote: String {
        switch self {
        case .sense:
            return String(localized: "Al-Fatihah 1:4. Asim, al-Kisai, Yaqub and Khalaf al-Ashir read Owner of the Day of Judgement, the others King of it. Allah is both.")
        case .form:
            return String(localized: "Al-Fatihah 1:7. Hamzah and Yaqub read the ha of \u{201C}upon them\u{201D} with a dammah. The meaning does not change.")
        case .codices:
            return String(localized: "Al Imran 3:133. The copies of Madinah and Sham write it without the waw, and Nafi, Abu Jafar and Ibn Amir read it so.")
        }
    }
}

/// A site's header: its place among the ayah's sites ("1 OF 2"), then each part of the reference's
/// caption as a chip that explains itself in a card at it. A site the reference gives no code keeps
/// the plain caption.
struct QiraatSiteHeader: View {
    let site: QiraatSite
    let index: Int
    let count: Int
    let accent: Color
    @State private var explaining: QiraatSiteTerm?

    var body: some View {
        let terms = QiraatSiteTerm.of(site.category)
        if terms.isEmpty {
            Text(QiraatSiteCopy.header(site, index: index, of: count))
        } else {
            LeadingChipFlow(spacing: 6) {
                if count > 1 {
                    Text(String(localized: "\(index + 1) OF \(count)"))
                        .frame(minHeight: 24)
                }
                ForEach(terms) { chip($0) }
            }
        }
    }

    private func chip(_ term: QiraatSiteTerm) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            explaining = term
        } label: {
            HStack(spacing: 4) {
                Image(systemName: term.systemImage)
                    .font(.caption2.weight(.semibold))
                Text(verbatim: term.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(accent)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(Capsule().fill(accent.opacity(0.14)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .cardPopover(isPresented: Binding(get: { explaining == term },
                                          set: { if $0 { explaining = term } else if explaining == term { explaining = nil } })) {
            QiraatSiteTermCard(term: term, accent: accent)
                .qiraahCardPresentation()
        }
        .accessibilityHint(Text("Explains what this means"))
    }
}

/// What a site's caption means, in a card at its chip: the term and its Arabic, what it means, and a
/// known place it happens with who reads it which way.
struct QiraatSiteTermCard: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let term: QiraatSiteTerm
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: term.title)
                    .font(.headline)
                Spacer(minLength: 4)
                // The Arabic beside the English; an Arabic-script interface already writes it.
                if !AppLanguage.isArabicScript {
                    Text(verbatim: term.arabic)
                        .arabicName(.headline)
                        .foregroundColor(accent)
                        .environment(\.layoutDirection, .rightToLeft)
                }
            }
            Text(verbatim: term.meaning)
                .font(.subheadline)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Example").localizedUppercase)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
                // A reading a piece, in a right-to-left row: Hafs's first, on the right. As one line of
                // text the interface's direction set the first reading on the left.
                HStack(spacing: 10) {
                    ForEach(Array(term.example.enumerated()), id: \.offset) { index, reading in
                        if index > 0 {
                            Text(verbatim: "·").foregroundStyle(.secondary)
                        }
                        Text(verbatim: reading)
                            .font(.custom(Settings.shared.quranArabicFontName(for: ""), size: 24, relativeTo: .title3))
                            .foregroundColor(accent)
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                .frame(maxWidth: .infinity, alignment: .center)
                Text(verbatim: term.exampleNote)
                    .font(.caption)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.07)))
            Text("From the reference's own code for this place, read the way its readings are rendered in English.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        // A section header writes its words in capitals; the card is prose.
        .textCase(nil)
        .padding(16)
        .popoverCardWidth(320)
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
            ?? site.oneMeaning.map(QiraatVariantsStore.oneMeaningLine)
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
            .fixedSize(horizontal: false, vertical: true)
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
            .frame(maxHeight: .infinity)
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
