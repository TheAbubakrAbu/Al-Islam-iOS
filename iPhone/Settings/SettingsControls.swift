//
//  SettingsControls.swift
//  Al-Islam
//
//  The controls every settings page is built from, in one grammar (Abu, 2026-10-21: "redo all of
//  settings and make it look good ... small baa on the left, big baa on the right ... switching
//  arabic font size is mad laggy, switching some settings in general very laggy").
//
//  Compiles into the iPhone and Watch targets (SettingsQuranView and SettingsAdhanView are shared),
//  so nothing here may need UIKit outside `#if os(iOS)`.
//

import SwiftUI

// MARK: - Page animations

/// Why a settings write carries a FLAGGED animation, and why the readers refuse it.
///
/// A settings write is a publish: an `@AppStorage` write republishes `Settings` to every observer in
/// the app. `$settings.x.animation(.easeInOut)` put that write inside an animated transaction, so
/// the mushaf pages behind the sheet and every ayah row re-laid themselves out INSIDE the animation
/// on every flip (the trap recorded in `page-mode-chrome-bands` and in the Two-Page Spread comment
/// that used to sit in SettingsQuranView). All the animation was ever for was the settings page: a
/// dependent row sliding in under its switch.
///
/// SwiftUI gives no way to animate only the page: a List's row insert animates only when the
/// transaction of the state change that inserted it carries an animation, and that state is
/// `Settings` itself (tried and measured 2026-10-21: a page-local counter animated through
/// `.animation(_:value:)` on the List left the row popping in one frame). So the write keeps its
/// animation and is flagged (`Transaction.isSettingsWrite`), and the reading surfaces strip the
/// animation from that one kind of transaction (`ignoresSettingsPageAnimation()`), keeping their own.
/// The flag needs iOS 17's `TransactionKey`; on iOS 16 the write animates everything, as it always did.
@available(iOS 17.0, watchOS 10.0, *)
private struct SettingsWriteTransactionKey: TransactionKey {
    static let defaultValue = false
}

extension Transaction {
    /// True for the transaction a settings control writes in (see above).
    var isSettingsWrite: Bool {
        get {
            if #available(iOS 17.0, watchOS 10.0, *) { return self[SettingsWriteTransactionKey.self] }
            return false
        }
        set {
            if #available(iOS 17.0, watchOS 10.0, *) { self[SettingsWriteTransactionKey.self] = newValue }
        }
    }
}

/// Runs `write` in the transaction every settings control writes in: the page's ease-in-out (none
/// under Reduce Motion or Low Power Mode), flagged so the readers can refuse it.
func withSettingsPageAnimation(_ write: () -> Void) {
    var transaction = Transaction(animation: AppPerformance.shouldReduceAnimations ? nil : .easeInOut)
    transaction.isSettingsWrite = true
    withTransaction(transaction, write)
}

extension View {
    /// For the reading surfaces (the mushaf pager, the ayah list): a settings page's animated write
    /// updates this view plainly, while the view's own animations are untouched. Put it INSIDE any
    /// `.sheet` that hosts a settings page, or that page loses its row animations too.
    func ignoresSettingsPageAnimation() -> some View {
        transaction { transaction in
            if transaction.isSettingsWrite { transaction.animation = nil }
        }
    }
}

// MARK: - Labels and captions

/// A control's label in the Settings grammar: an optional accent symbol, the title, and the caption
/// under the title. Inside a `Toggle`'s label, so the switch centres on title and caption together
/// and the caption never runs on under the switch, which is where the old free-standing caption
/// `Text` under each toggle ended up.
struct SettingsControlLabel: View {
    let title: String
    var caption: String? = nil
    var systemImage: String? = nil
    /// The symbol as a coloured chip in this tint (`AccentIconChip`), the way the doors around it draw
    /// theirs: every row of an ESSENTIALS card wears one. Nil keeps the plain accent symbol.
    var chipTint: Color? = nil
    /// The chip's second colour, for an area that wears two (Islam: `SettingsTint.islamSecondary`).
    var chipSecondaryTint: Color? = nil

    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(spacing: WatchMetric.pick(12, watch: 7)) {
            if let systemImage {
                if let chipTint {
                    AccentIconChip(systemImage: systemImage, tint: chipTint, secondaryTint: chipSecondaryTint)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: systemImage)
                        .foregroundColor(appearance.accent)
                        .frame(width: WatchMetric.pick(22, watch: 18), alignment: .center)
                        .accessibilityHidden(true)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title.localizedDigits)
                    .foregroundColor(.primary)

                // The caption is an iPhone luxury; the watch's rows have no room for it.
                #if os(iOS)
                if let caption, !caption.isEmpty {
                    SettingsCaption(caption)
                }
                #endif
            }
        }
        .padding(.vertical, caption == nil ? 0 : WatchMetric.pick(3, watch: 0))
    }
}

extension Text {
    /// A section header the wrist does without: one that repeats the page's title, which stands right
    /// above it there ("NAGGING MODE" on Nagging Mode), or the one row under it ("RECITER" over Choose
    /// Reciter). The phone draws it as it always did.
    @ViewBuilder
    func phoneHeader() -> some View {
        #if os(iOS)
        self
        #endif
    }
}

/// A stepper's label: what is being set, and its value. One line on the phone, the value trailing. On
/// the wrist the two stack between the system's minus and plus, which leave some sixty points for them:
/// the phone's line wrapped to one letter a line there, and "Remind Before" ran five screens (2026-12-15).
struct SettingsStepperLabel: View {
    let title: String
    let value: String

    @Environment(\.appearance) private var appearance

    var body: some View {
        #if os(watchOS)
        VStack(spacing: 0) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundColor(appearance.accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity)
        #else
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundColor(appearance.accent)
                .monospacedDigit()
        }
        #endif
    }
}

/// The one caption style: `.caption`, secondary, wrapping. Under a control, or free-standing in a
/// section for a note that belongs to no single control.
struct SettingsCaption: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        // Under the row's own size on the wrist too, where `.caption` is a step over it.
        QuotedArabicText(text.localizedDigits, WatchMetric.pick(Font.TextStyle.caption, watch: .footnote))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Starts the List row separator at the row's title. A List aligns the separator to a row's
    /// text, and a note line under the title (an icon, then text) dragged it part-way across.
    /// The guide does not exist on watchOS, whose lists draw no separators to align.
    @ViewBuilder
    func rowSeparatorAtTitle(inset: CGFloat) -> some View {
        #if os(watchOS)
        self
        #else
        if #available(iOS 16.0, *) {
            alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + inset }
        } else {
            self
        }
        #endif
    }
}

// MARK: - Toggle

/// A switch in the Settings grammar: title, caption under it inside the label, the accent tint, a
/// haptic on every flip, and the flagged page animation described under "Page animations" above.
///
/// Pass a plain binding (`$settings.x` or a hand-rolled `Binding`), never one with `.animation`
/// on it, and never wrap a hand-rolled setter's writes in `withAnimation`: this control supplies
/// the one transaction the readers know how to refuse.
struct SettingsToggle: View {
    let title: String
    var caption: String? = nil
    var systemImage: String? = nil
    /// The chip's tint, for a switch in an ESSENTIALS card (see `SettingsControlLabel.chipTint`).
    var chipTint: Color? = nil
    var chipSecondaryTint: Color? = nil
    @Binding var isOn: Bool

    @Environment(\.appearance) private var appearance

    init(_ title: String, caption: String? = nil, systemImage: String? = nil, chipTint: Color? = nil,
         chipSecondaryTint: Color? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.caption = caption
        self.systemImage = systemImage
        self.chipTint = chipTint
        self.chipSecondaryTint = chipSecondaryTint
        self._isOn = isOn
    }

    var body: some View {
        Toggle(isOn: pageAnimatedBinding) {
            SettingsControlLabel(title: title, caption: caption, systemImage: systemImage, chipTint: chipTint,
                                 chipSecondaryTint: chipSecondaryTint)
        }
        .tint(appearance.accent)
    }

    private var pageAnimatedBinding: Binding<Bool> {
        Binding(
            get: { isOn },
            set: { newValue in
                guard newValue != isOn else { return }
                Settings.shared.hapticFeedback()
                withSettingsPageAnimation { isOn = newValue }
            }
        )
    }
}

/// A switch over its Off and On preview (`SettingsPreviewTiles`): the same words without and with the
/// setting, so a reader sees what it does before flipping it (Abu, 2026-12-13). One row, so the
/// switch and its picture move together. The watch, which has no room for the picture, draws the
/// switch alone.
struct SettingsPreviewToggle: View {
    let title: String
    let caption: String?
    @Binding var isOn: Bool
    let off: AttributedString
    let on: AttributedString
    let offFontName: String
    let onFontName: String
    let size: CGFloat

    init(_ title: String, caption: String? = nil, isOn: Binding<Bool>, off: String, on: String,
         fontName: String, onFontName: String? = nil, size: CGFloat) {
        self.init(title, caption: caption, isOn: isOn, offAttributed: AttributedString(off),
                  onAttributed: AttributedString(on), fontName: fontName, onFontName: onFontName, size: size)
    }

    init(_ title: String, caption: String? = nil, isOn: Binding<Bool>, offAttributed: AttributedString,
         onAttributed: AttributedString, fontName: String, onFontName: String? = nil, size: CGFloat) {
        self.title = title
        self.caption = caption
        self._isOn = isOn
        self.off = offAttributed
        self.on = onAttributed
        self.offFontName = fontName
        self.onFontName = onFontName ?? fontName
        self.size = size
    }

    var body: some View {
        #if os(iOS)
        VStack(alignment: .leading, spacing: 8) {
            SettingsToggle(title, caption: caption, isOn: $isOn)
            SettingsPreviewTiles([
                SettingsPreviewSample(false, label: String(localized: "Off"), attributed: off, fontName: offFontName),
                SettingsPreviewSample(true, label: String(localized: "On"), attributed: on, fontName: onFontName),
            ], size: size)
        }
        #else
        SettingsToggle(title, caption: caption, isOn: $isOn)
        #endif
    }
}

// MARK: - Essentials

#if os(iOS)
/// The ESSENTIALS card at the top of every area's settings page (Docs/Product/Settings Redesign
/// Design.md): the three to five choices most people come to the page for, each row a chip and a
/// title with no caption. The full setting keeps its own page; a row here is the shortcut to it.
struct EssentialsSection<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @ViewBuilder let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        Section(header: Text("ESSENTIALS")) {
            content()
        }
        .tint(appearance.accent)
    }
}

/// A short choice made in place, in the Settings grammar: the chip and the title, then a menu showing
/// the value in the accent with its up and down chevrons (the HIG's pop-up button, beside the doors'
/// gray value and chevron). For a list that needs no explanation; a choice that does gets a door.
struct SettingsMenuRow<Selection: Hashable, Options: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    var secondaryTint: Color? = nil
    @Binding var selection: Selection
    @ViewBuilder let options: () -> Options

    @Environment(\.appearance) private var appearance

    init(_ title: String, systemImage: String, tint: Color, secondaryTint: Color? = nil,
         selection: Binding<Selection>, @ViewBuilder options: @escaping () -> Options) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.secondaryTint = secondaryTint
        self._selection = selection
        self.options = options
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            Picker(selection: hapticBinding) {
                options()
            } label: {
                label
            }
            .pickerStyle(.menu)
            .tint(appearance.accent)
        } else {
            // iOS 15 (Al-Adhan, Al-Quran) draws a menu picker in a list row as its value alone, with
            // no label: the row sets the label beside it itself.
            HStack {
                label
                Spacer(minLength: 8)
                Picker(selection: hapticBinding) {
                    options()
                } label: {
                    Text(title)
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .tint(appearance.accent)
            }
        }
    }

    private var label: some View {
        SettingsControlLabel(title: title, systemImage: systemImage, chipTint: tint, chipSecondaryTint: secondaryTint)
    }

    /// A haptic on every real change, written plainly: a picker's binding never carries an animation.
    private var hapticBinding: Binding<Selection> {
        Binding(
            get: { selection },
            set: { newValue in
                guard newValue != selection else { return }
                Settings.shared.hapticFeedback()
                selection = newValue
            }
        )
    }
}

// MARK: - More Options

/// The door from a sub-page's everyday settings to the page holding the rest (Docs/Product/Settings
/// Redesign Design.md, section 3): the chip, "More Options", and one line naming what waits behind
/// it, in a section of its own after the everyday settings. The page it opens is titled "More
/// Options" and uses its parent's list scaffold, so its back button names the page it belongs to.
struct MoreOptionsSection<Destination: View>: View {
    let caption: String
    let tint: Color
    let destination: () -> Destination

    @Environment(\.appearance) private var appearance

    init(caption: String, tint: Color, @ViewBuilder destination: @escaping () -> Destination) {
        self.caption = caption
        self.tint = tint
        self.destination = destination
    }

    var body: some View {
        Section {
            NavigationLink(destination: LazyDestination(build: destination)) {
                SettingsRowLabel(title: String(localized: "More Options"), systemImage: "ellipsis", subtitle: caption,
                                 tint: tint)
            }
            .tint(appearance.accent)
        }
    }
}

// MARK: - Previews

/// One tile of a `SettingsPreviewTiles`: the words as one choice draws them, in the face that choice
/// draws them in, and the choice's name under them.
struct SettingsPreviewSample<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    let text: AttributedString
    let fontName: String

    var id: Value { value }

    init(_ value: Value, label: String, text: String, fontName: String) {
        self.init(value, label: label, attributed: AttributedString(text), fontName: fontName)
    }

    init(_ value: Value, label: String, attributed: AttributedString, fontName: String) {
        self.value = value
        self.label = label
        self.text = attributed
        self.fontName = fontName
    }
}

/// What a setting does to the text, shown instead of told (Abu, 2026-12-13: "I like me some previews
/// like for dots under yaa ... add preview and explanations everywhere"). Two or three tiles side by
/// side, each the same words as one choice draws them, in the face that choice uses, over the choice's
/// name. Design Grammar section 8b.
///
/// Two uses, one look:
/// - **The control itself** (`init(_:selected:size:choose:)`): a tap picks that tile, with the haptic
///   and the page animation every settings control writes in. The chosen tile wears an accent ring and
///   a checkmark. It replaces a segmented picker whose English words could not show the choice
///   (Hamzat al-Wasl's Saad and Dot, the Hijazi marks, the Uthmani scripts).
/// - **An illustration under a switch** (`init(_:size:)`): Off and On side by side, plain. Not a
///   second control: no ring, no tap, and VoiceOver skips it; the switch above is the one way to
///   change the setting and already says which state is on.
///
/// The tiles are equals, so they shrink as one and then stack (`ShrinkTogether`), never one smaller
/// than its neighbour. The Arabic draws at the size the caller passes: the reader's own Arabic size on
/// the Quran pages, as Hamzat al-Wasl's preview has since 2026-11-10.
struct SettingsPreviewTiles<Value: Hashable>: View {
    let samples: [SettingsPreviewSample<Value>]
    let selected: Value?
    let size: CGFloat
    let choose: ((Value) -> Void)?

    init(_ samples: [SettingsPreviewSample<Value>], selected: Value, size: CGFloat = 28,
         choose: @escaping (Value) -> Void) {
        self.samples = samples
        self.selected = selected
        self.size = size
        self.choose = choose
    }

    init(_ samples: [SettingsPreviewSample<Value>], size: CGFloat = 28) {
        self.samples = samples
        self.selected = nil
        self.size = size
        self.choose = nil
    }

    var body: some View {
        SettingsChoiceTiles(samples.map { .init($0.value, $0.label) }, selected: selected, choose: choose) { value in
            if let sample = samples.first(where: { $0.value == value }) {
                Text(sample.text)
                    .font(Font.arabic(sample.fontName, size: size))
                    .multilineTextAlignment(.center)
                    .environment(\.layoutDirection, .rightToLeft)
                    .arabicFontDesign(custom: sample.fontName != Settings.systemArabicFontName)
            }
        }
    }
}

/// The tiles every settings preview is drawn in, whatever each one shows: a word as one choice writes
/// it (`SettingsPreviewTiles`), or a small picture of the screen it changes (SettingsPictures.swift,
/// Abu, 2026-12-14: "make sure we have previews for all relevant settings"). Off and On, or the two,
/// three or four choices of one setting, side by side, each over its name; a longer set takes rows of
/// `columns`.
///
/// With `choose` the tiles ARE the control: a tap picks one, with the haptic and the page animation,
/// and the chosen one wears an accent ring and a checkmark. Without it they illustrate the switch
/// above them: no ring, no tap, and VoiceOver skips them.
struct SettingsChoiceTiles<Value: Hashable, Picture: View>: View {
    struct Choice: Identifiable {
        let value: Value
        let label: String
        var id: Value { value }

        init(_ value: Value, _ label: String) {
            self.value = value
            self.label = label
        }
    }

    let choices: [Choice]
    let selected: Value?
    let columns: Int
    /// Five to a row: narrower tiles, each name on one line, the tick in the tile's corner.
    let compact: Bool
    let choose: ((Value) -> Void)?
    @ViewBuilder let picture: (Value) -> Picture

    @Environment(\.appearance) private var appearance

    init(_ choices: [Choice], selected: Value? = nil, columns: Int? = nil, compact: Bool = false,
         choose: ((Value) -> Void)? = nil, @ViewBuilder picture: @escaping (Value) -> Picture) {
        self.choices = choices
        self.selected = selected
        self.columns = max(columns ?? choices.count, 1)
        self.compact = compact
        self.choose = choose
        self.picture = picture
    }

    var body: some View {
        ShrinkTogether {
            SummaryTileGrid(columns: columns, spacing: compact ? 6 : 10, alignment: .top) { tiles }
        } fallback: {
            if compact {
                ShrinkTogether {
                    SummaryTileGrid(columns: 3, spacing: 8, alignment: .top) { tiles }
                } fallback: {
                    VStack(spacing: 8) { tiles }
                }
            } else {
                VStack(spacing: 8) { tiles }
            }
        }
        .padding(.vertical, 4)
        .accessibilityHidden(choose == nil)
    }

    @ViewBuilder
    private var tiles: some View {
        ForEach(choices) { choice in
            if let choose {
                Button {
                    guard choice.value != selected else { return }
                    Settings.shared.hapticFeedback()
                    withSettingsPageAnimation { choose(choice.value) }
                } label: {
                    tile(choice)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(choice.label)
                .accessibilityAddTraits(choice.value == selected ? .isSelected : [])
            } else {
                tile(choice)
            }
        }
    }

    private func tile(_ choice: Choice) -> some View {
        let isChosen = choose != nil && choice.value == selected
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 6) {
            picture(choice.value)
                .frame(maxWidth: .infinity)

            HStack(spacing: 4) {
                if isChosen, !compact {
                    Image(systemName: "checkmark.circle.fill")
                        .accessibilityHidden(true)
                }
                Text(choice.label.localizedDigits)
                    .multilineTextAlignment(.center)
                    .lineLimit(compact ? 1 : nil)
            }
            .font(.caption)
            .foregroundColor(isChosen ? appearance.accent : .secondary)
            // The name wraps rather than widening its tile: what is drawn above it decides whether the
            // tiles fit side by side, so "Follow the Print" takes two lines instead of stacking all three.
            // Five to a row keep their names whole instead (`compact`), so there the names decide too.
            .frame(idealWidth: compact ? nil : 64)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, compact ? 4 : 8)
        // From the top: beside a name of two lines, one of one line keeps its picture level with the rest.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(shape.fill(Color.primary.opacity(0.05)))
        .overlay(shape.strokeBorder(isChosen ? appearance.accent : Color.clear, lineWidth: 2))
        .overlay(alignment: .topTrailing) {
            if isChosen, compact {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, appearance.accent)
                    .font(.footnote)
                    .padding(4)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(shape)
    }
}

/// One Arabic word in each face the app writes it in, and the choice between them. It was a segmented
/// control of five names, which says nothing about a face to someone who has never seen it (2026-12-23).
struct ArabicFaceTiles<Face: Hashable>: View {
    /// The face, its name, and the font that draws it.
    let faces: [(face: Face, name: String, font: String)]
    let selected: Face
    let choose: (Face) -> Void

    /// بِسۡمِ, the first word of the Quran: short, and every face writes its teeth and its
    /// closing meem in its own way.
    private static var word: String { "\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}" }

    var body: some View {
        SettingsChoiceTiles(faces.map { .init($0.face, $0.name) }, selected: selected, compact: true, choose: choose) { face in
            let font = faces.first { $0.face == face }?.font ?? Settings.systemArabicFontName
            Text(Self.word)
                .font(Font.arabic(font, size: 25))
                .arabicFontDesign(custom: font != Settings.systemArabicFontName)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 48)
        }
    }
}

/// What a line of the reader says, under the switch that shows it: its own words for one ayah.
struct SettingsSampleLine: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
            .leftToRightContent()
    }
}

// MARK: - Action rows

/// An action row on a pushed settings page (Design Grammar, section 3): the symbol and the title in
/// the accent, the way SwiftUI draws a `Button` in a List, and at most one gray caption line. No chip
/// and no chevron. The accent says "this acts", a chevron says "this opens a page", a plain title says
/// "this is information"; a chip says none of them, and on the Widgets page a how-to row and Refresh
/// Widgets wore the same chip and could not be told apart (2026-12-13). The Settings home, a tab root
/// whose every row wears a chip, keeps the chip on its actions too. `tint` is for a destructive row.
struct SettingsActionLabel: View {
    let title: String
    let systemImage: String
    var caption: String? = nil
    var tint: Color? = nil

    @Environment(\.appearance) private var appearance
    /// A disabled action reads gray, as a disabled list button does (Back Up Now while a backup runs).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                #if os(iOS)
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                #endif
            }
        } icon: {
            Image(systemName: systemImage)
        }
        .foregroundColor(isEnabled ? (tint ?? appearance.accent) : Color.secondary)
        .contentShape(Rectangle())
    }
}

// MARK: - About the scripts

/// The last row of an Arabic Text page's FONT section: the door to where each face comes from. The
/// history used to be the section's footer, about fifteen lines under the picker on three pages
/// (Settings Redesign Design.md, Sub-pages).
struct ArabicScriptsHistoryLink: View {
    let tint: Color

    @Environment(\.appearance) private var appearance

    var body: some View {
        NavigationLink(destination: LazyDestination { ArabicScriptsHistoryView() }) {
            SettingsRowLabel(title: String(localized: "About the Scripts"), systemImage: "scroll.fill", tint: tint)
        }
        .tint(appearance.accent)
    }
}

/// Every Arabic face the pickers offer, in their order, each with a line of the basmalah in it and
/// its history, under the Uthmani rasm they all share.
struct ArabicScriptsHistoryView: View {
    private static let faces: [Settings.IslamArabicFace] = [.uthmani, .indopak, .hijazi, .kufi, .basic]
    private static let sample = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"

    var body: some View {
        List {
            Group {
                // What every face shares comes first: the letters are the same whichever hand writes them.
                Section {
                    Text(Settings.uthmaniRasmCaption.localizedDigits)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ForEach(Self.faces, id: \.self) { face in
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Self.sample)
                                .font(Font.arabic(face.fontName, size: 26))
                                .arabicFontDesign(custom: face != .basic)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .accessibilityHidden(true)
                            Text(face.historyCaption.localizedDigits)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text(face.pickerName.localizedUppercase)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("About the Scripts")
    }
}

private extension Settings.IslamArabicFace {
    /// The pickers' own segment labels.
    var pickerName: String {
        switch self {
        case .uthmani: return String(localized: "Uthmani")
        case .indopak: return String(localized: "Indopak")
        case .hijazi: return String(localized: "Hijazi")
        case .kufi: return String(localized: "Kufi")
        case .basic: return String(localized: "Basic")
        }
    }
}
#endif

// MARK: - Font size

/// A text-size control the way iOS draws its own (Settings > Display & Brightness > Text Size): the
/// title and the size, a sample of the text at that size, and a slider running from a small glyph
/// to a large one of the same letter: a small ب and a big ب for Arabic, a small A and a big A for
/// English (Abu, 2026-10-21). The two glyphs are buttons: a tap steps the size one point, which is
/// what the Stepper row that used to sit above the slider was for.
///
/// Performance: the control holds the size LOCALLY while the thumb moves and writes `value` once,
/// on release. Bound straight to `Settings`, the slider wrote UserDefaults on every point the thumb
/// passed, and every write republished Settings inside an animated transaction: the mushaf pages
/// behind the sheet recomposed, every ayah row re-laid itself out and every tab root re-rendered,
/// once per point, which was the "mad laggy" Arabic font size slider. Now the sample line is what
/// moves while the thumb does; the reader moves once, when the thumb lifts.
struct FontSizeSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    /// The sample text drawn at the live size; nil for a control whose page previews elsewhere.
    let sample: String?
    /// The face the sample and the two glyphs are set in; nil is the system face.
    var fontName: String? = nil
    /// The letter at the slider's two ends.
    var glyph: String = "A"
    /// The size as the row's trailing read-out.
    var label: (Double) -> String = { String(localized: "\(Int($0.rounded())) pt") }
    /// Every size the thumb passes, for a page that previews the size outside this control.
    var onLiveChange: ((Double) -> Void)? = nil
    /// For a control whose value is a Dynamic Type STEP rather than a point size (the Islam tab's
    /// two sliders): the type size the sample reads at for a value. The sample is then the body
    /// style at that size, in `fontName` when one is given, instead of `value` points.
    var sampleTypeSize: ((Double) -> DynamicTypeSize)? = nil
    /// Without the title row: the two glyph steps and the slider alone, for a floating bar that has
    /// no room for a title (the riwayah comparison sheet's text size bar). The title still names the
    /// control to accessibility.
    var compact = false

    @Environment(\.appearance) private var appearance
    /// The size while the thumb is down; nil otherwise.
    @State private var dragging: Double? = nil

    init(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, sample: String?,
         fontName: String? = nil, glyph: String = "A",
         label: @escaping (Double) -> String = { String(localized: "\(Int($0.rounded())) pt") },
         onLiveChange: ((Double) -> Void)? = nil,
         sampleTypeSize: ((Double) -> DynamicTypeSize)? = nil,
         compact: Bool = false) {
        self.title = title
        self._value = value
        self.range = range
        self.sample = sample
        self.fontName = fontName
        self.glyph = glyph
        self.label = label
        self.onLiveChange = onLiveChange
        self.sampleTypeSize = sampleTypeSize
        self.compact = compact
    }

    private var shown: Double { dragging ?? value }

    private func font(size: Double) -> Font {
        fontName.map { Font.arabic($0, size: CGFloat(size)) } ?? .system(size: CGFloat(size))
    }

    /// The sample at the live size: `shown` points, or the body style at the Dynamic Type step
    /// `sampleTypeSize` names for it.
    @ViewBuilder
    private func sampleText(_ sample: String) -> some View {
        if let sampleTypeSize {
            Text(sample)
                .font(scaledSampleFont)
                .dynamicTypeSize(sampleTypeSize(shown))
        } else {
            Text(sample)
                .font(font(size: shown * Self.sampleScale(arabic: fontName != nil)))
        }
    }

    /// The reader draws the synced sizes a step smaller on the wrist (`WatchScreen.arabicScale`), so the
    /// sample does too: it shows what the reader will.
    private static func sampleScale(arabic: Bool) -> Double {
        #if os(watchOS)
        return Double(arabic ? WatchScreen.arabicScale : WatchScreen.englishScale)
        #else
        return 1
        #endif
    }

    /// The body style in `fontName`, scaling with Dynamic Type. The Basic sentinel is the rounded
    /// system face (`Font.arabic`'s fixed-size branch would not scale).
    private var scaledSampleFont: Font {
        guard let fontName else { return .body }
        if fontName == Settings.systemArabicFontName { return .system(.body, design: .rounded) }
        return .custom(fontName, size: 17, relativeTo: .body)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !compact {
                HStack {
                    Text(title)
                    Spacer()
                    Text(label(shown))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }

            if let sample {
                sampleText(sample)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 4)
                    .accessibilityHidden(true)
            }

            #if os(iOS)
            HStack(spacing: 10) {
                stepButton(delta: -1, glyphSize: 13)
                slider
                stepButton(delta: 1, glyphSize: 26)
            }
            #else
            slider
            #endif
        }
        .padding(.vertical, 4)
        // A drag the system cancels (the sheet pulled down mid-drag) never sends the release.
        .onDisappear(perform: commit)
    }

    private var slider: some View {
        Slider(
            value: Binding(get: { shown }, set: { dragging = $0; onLiveChange?($0) }),
            in: range,
            step: 1
        ) { editing in
            if !editing { commit() }
        }
        .tint(appearance.accent)
        .accessibilityLabel(title)
        .accessibilityValue(label(shown))
    }

    /// Writes the dragged size once, on release.
    private func commit() {
        guard let dragged = dragging else { return }
        dragging = nil
        let clamped = min(max(dragged.rounded(), range.lowerBound), range.upperBound)
        guard clamped != value else { return }
        Settings.shared.hapticFeedback()
        value = clamped
    }

    #if os(iOS)
    private func stepButton(delta: Double, glyphSize: CGFloat) -> some View {
        let enabled = range.contains(value + delta)
        return Button {
            dragging = nil
            Settings.shared.hapticFeedback()
            value = min(max(value + delta, range.lowerBound), range.upperBound)
        } label: {
            Text(glyph)
                .font(font(size: glyphSize))
                .foregroundColor(enabled ? .primary : .secondary)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(delta < 0 ? String(localized: "Smaller") : String(localized: "Larger"))
    }
    #endif
}

// MARK: - The samples

extension Settings {
    /// What the size sliders draw at the live size where a page has no reading preview (the watch).
    /// Short on purpose: the Quran's Arabic runs to 75 pt, where even the Basmalah alone takes two
    /// lines of a phone. On the iPhone the Quran, hadith and Al-Islam size pages show the reader's
    /// own row instead (`QuranReadingPreview` and its siblings below).
    static let arabicSizeSample = "بِسْمِ ٱللَّهِ"
    static let englishSizeSample = "In the name of Allah, the Entirely Merciful, the Especially Merciful."
    static let hadithArabicSizeSample = "قَالَ رَسُولُ اللَّهِ"
    static let hadithEnglishSizeSample = "The Messenger of Allah (ﷺ) said:"
}

#if os(iOS)
// MARK: - Reading previews

/// The settings previews (Abu, 2026-11-01: "for the preview make it actually look like the preview we
/// have ... actually make it a full preview and do stuff like that everywhere in the app"): each size
/// page shows the row the reader will draw, every setting of the page applied, at the size its slider
/// is at RIGHT NOW. The sliders feed the live size every point the thumb passes
/// (`FontSizeSlider.onLiveChange`), so the card moves with the thumb while the reader itself still
/// moves once, on release.
///
/// The Quran and hadith previews ARE the reader's rows since 2026-11-29 (`AyahRow`, `HadithRow`, told
/// only the thumb's sizes through `ReaderRowPreview`). Until then each was a picture drawn by hand
/// beside the row, and the picture drifted every time the row changed (Abu: the previews "are
/// inaccurate"): a Compact reader draws a fifth smaller and the picture did not, and it had no
/// ayah-end mark, no translation caption, no similar-ayah count and no chain card. Hosting the row
/// leaves nothing to keep in step. Nothing in a preview is tappable.

/// A header control the reader's rows wear (the ▶ and ⋯), drawn, not wired.
private struct PreviewHeaderIcon: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 25, height: 25)
            .foregroundColor(Settings.shared.accentColor.color)
            .contentSurface(interactive: false)
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)
    }
}

/// The Quran reader's row, as Quran Settings previews it: `AyahRow` itself, so the face, the tajweed
/// colors, beginner spacing, hidden tashkeel or dots, the riwayah on screen, the ayah-end mark, the
/// lines the reader shows and their captions are the reader's by construction.
struct QuranReadingPreview: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The list reader's Compact switch (`SurahView.compactRows`, the same key): a Compact reader sets
    /// its text a fifth smaller, so its preview does too.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false
    /// The Arabic size while a slider's thumb is down; nil reads the setting.
    var arabicSize: Double? = nil
    /// The English size while a slider's thumb is down; nil reads the setting.
    var englishSize: Double? = nil

    /// Al-Fatihah's second ayah: short, known by heart, and colored by four tajweed rules.
    private static let surahNumber = 1
    private static let ayahNumber = 2

    var body: some View {
        if let surah = QuranData.shared.surah(Self.surahNumber),
           let ayah = QuranData.shared.ayah(surah: Self.surahNumber, ayah: Self.ayahNumber) {
            AyahRow(
                surah: surah,
                ayah: ayah,
                renderSettingsSignature: settings.ayahRenderSettingsSignature,
                compact: compactRows,
                preview: ReaderRowPreview(arabicSize: arabicSize, englishSize: englishSize),
                scrollDown: .constant(nil),
                searchText: .constant("")
            )
            .equatable()
            .padding(.vertical, 4)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Preview of the reader")
        }
    }
}

/// A hadith row, as Hadith Settings previews it: `HadithRow` itself on Sahih al-Bukhari 13 (short,
/// and one every reader knows), so the chain card, the counts, the sizes and the spacing are the
/// chapter reader's by construction.
struct HadithReadingPreview: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The chapter reader's Compact switch (`HadithChapterView.searchCompact`, the same key): a
    /// Compact reader sets its text a fifth smaller, so its preview does too.
    @AppStorage("hadithChapterSearchCompact") private var compactReading = false
    var arabicSize: Double? = nil
    var englishSize: Double? = nil
    /// The chapter heading the hadith stands under, over it, as the chapter reader draws it: on
    /// Reading View, whose switches it answers to. The size pages are about the hadith's own text.
    var showsHeading = false

    #if HAS_HADITH
    /// The hadith from the bundled pack, looked up once. Nil only if the pack cannot be opened, and
    /// the page then falls back to `picture`.
    private static let sample: (book: HadithCatalogBook, hadith: HadithBookData.Hadith)? = {
        guard let book = HadithCatalogBook.bySlug["bukhari"],
              let data = HadithStore.shared.book(book),
              let hadith = data.hadith(referenced: 13) else { return nil }
        return (book, hadith)
    }()
    /// The headings that stand above it in its book.
    private static let sampleHeadings: [HadithChapterHeadingIndex.Heading] = sample.flatMap { sample in
        HadithChapterHeadingIndex.shared.heading(slug: sample.book.slug, row: sample.hadith.row).map { [$0] }
    } ?? []
    #endif

    var body: some View {
        #if HAS_HADITH
        if let sample = Self.sample {
            VStack(spacing: 10) {
                if showsHeading, settings.showHadithChapterHeadings {
                    HadithChapterHeadingStack(headings: Self.sampleHeadings, dense: compactReading)
                }
                HadithRow(
                    book: sample.book,
                    hadith: sample.hadith,
                    dense: compactReading,
                    showsChapterPosition: true,
                    preview: ReaderRowPreview(arabicSize: arabicSize, englishSize: englishSize)
                )
                .equatable()
            }
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Preview of a hadith")
        } else {
            picture
        }
        #else
        picture
        #endif
    }

    /// The same hadith as sunnah.com prints it, drawn by hand: what the page shows in an app built
    /// without the hadith books, or if the pack cannot be opened.
    private static let arabic = "عَنْ أَنَسٍ عَنِ النَّبِيِّ صلى الله عليه وسلم قَالَ: لاَ يُؤْمِنُ أَحَدُكُمْ حَتَّى يُحِبَّ لأَخِيهِ مَا يُحِبُّ لِنَفْسِهِ."
    private static let narrator = "Narrated Anas:"
    private static let english = "The Prophet (ﷺ) said, \"None of you will have faith till he wishes for his (Muslim) brother what he likes for himself.\""

    @ViewBuilder
    private var picture: some View {
        let arabicPoints = CGFloat(arabicSize ?? settings.hadithArabicFontSize)
        let englishPoints = CGFloat(englishSize ?? settings.hadithEnglishFontSize)
        let customFace = settings.hadithArabicWantsCustomFace
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Text("13")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                    Text("Sahih al-Bukhari")
                        .font(.caption.weight(.semibold))
                }
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .contentSurface(interactive: false)

                Spacer(minLength: 4)

                PreviewHeaderIcon(systemName: "ellipsis.circle")
            }

            if settings.showHadithArabic {
                HighlightedSnippet(
                    source: Settings.hadithLetters(Self.arabic, tashkeel: settings.hideHadithTashkeel,
                                                   dots: settings.hideHadithDots, beginner: settings.hadithBeginnerMode),
                    term: "",
                    font: customFace ? Font.arabic(settings.nonQuranArabicFontName, size: arabicPoints) : .system(size: arabicPoints),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    highlightAllahNames: settings.highlightAllahNamesHadith
                )
                .arabicFontDesign(custom: customFace)
                .multilineTextAlignment(.trailing)
                .lineSpacing(6)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .leftToRight)
                .fixedSize(horizontal: false, vertical: true)
            }

            if settings.showHadithEnglish {
                HighlightedSnippet(
                    source: Self.narrator,
                    term: "",
                    font: .system(size: englishPoints).italic(),
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    highlightAllahNames: settings.highlightAllahNamesHadith
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()

                HighlightedSnippet(
                    source: Self.english,
                    term: "",
                    font: .system(size: englishPoints),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    highlightAllahNames: settings.highlightAllahNamesHadith
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()
            }
        }
        .padding(.vertical, 4)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview of a hadith")
    }
}

/// A dhikr as the duas and the adhkar draw it, as Islam Settings' Arabic size previews it: the Arabic on
/// the right in the tab's face at the live size, Allah's name as the tab highlights it, and the meaning
/// under it at the reader's own text size, which this slider does not touch.
struct IslamArabicSizePreview: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The slider's scale (`Settings.islamArabicScales`), 1 at the size the dua rows were designed at.
    let scale: CGFloat

    /// أَصبَحنَا وَأَصبَحَ المُلكُ لِلَّهِ: the morning remembrance, long enough to wrap at the larger sizes.
    private static let arabic = "\u{0623}\u{064E}\u{0635}\u{0652}\u{0628}\u{064E}\u{062D}\u{0652}\u{0646}\u{064E}\u{0627} \u{0648}\u{064E}\u{0623}\u{064E}\u{0635}\u{0652}\u{0628}\u{064E}\u{062D}\u{064E} \u{0627}\u{0644}\u{0652}\u{0645}\u{064F}\u{0644}\u{0652}\u{0643}\u{064F} \u{0644}\u{0650}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"

    var body: some View {
        let custom = settings.islamUsesCustomArabicFace
        VStack(alignment: .leading, spacing: 8) {
            Text.islamArabic(Self.arabic, highlightAllah: islamSettings.highlightAllahNamesIslam)
                .font(custom ? Font.arabic(settings.nonQuranArabicFontName, size: (26 * scale).rounded(), relativeTo: .title2)
                             : .system(size: (22 * scale).rounded()))
                .arabicFontDesign(custom: custom)
                // Leading, inside a right-to-left line, is the right edge.
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, .rightToLeft)
                .fixedSize(horizontal: false, vertical: true)

            Text("We have reached the morning, and the dominion has reached the morning belonging to Allah.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .contentSurface(clear: true, rectangle: true)
        .padding(.vertical, 4)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview of a dua")
    }
}

/// The alphabet's rows (`ArabicLetterRow`), as Islam Settings' Arabic Size previews them: the letter
/// in its glass badge, its name and transliteration, its three joined forms, at the live size.
struct AlphabetReadingPreview: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The size the rows read at before the slider: the device's.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The slider's position: the alphabet's own floor (`arabicLetterTypeFloor`), applied as the alphabet
    /// screen applies it, to the Arabic alone. The whole preview used to be set at the floor, so the English
    /// reading grew with an Arabic slider and the letter, held in a fixed badge, did not.
    let steps: Int

    /// The first three letters: enough rows to read as the alphabet screen.
    private var letters: [LetterData] { Array(standardArabicLetters.prefix(3)) }

    var body: some View {
        let useFace = settings.useFontArabic
        let face = settings.nonQuranArabicFontName
        let custom = useFace && face != Settings.systemArabicFontName
        VStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.element.id) { index, letter in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    Text(letter.letter.components(separatedBy: " - ").last ?? letter.letter)
                        .font(useFace ? Font.arabic(face, size: 24, relativeTo: .title2) : .title2)
                        .arabicFontDesign(custom: custom)
                        .arabicLetterTypeFloor(steps: steps)
                        .foregroundColor(settings.accentColor.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .arabicLetterBadgeFrame(steps: steps, base: dynamicTypeSize)
                        .contentSurface(clear: true, rectangle: true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(letter.name)
                            .font(useFace ? Font.arabic(face, size: 16, relativeTo: .subheadline) : .subheadline)
                            .arabicFontDesign(custom: custom)
                            .arabicLetterTypeFloor(steps: steps)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Text(letter.transliteration)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(letter.writtenForms.reversed().joined(separator: "\u{2002}"))
                        .font(useFace ? Font.arabic(face, size: 13, relativeTo: .caption) : .caption)
                        .arabicFontDesign(custom: custom)
                        .arabicLetterTypeFloor(steps: steps)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .padding(.vertical, 6)
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview of the alphabet")
    }
}
#endif
