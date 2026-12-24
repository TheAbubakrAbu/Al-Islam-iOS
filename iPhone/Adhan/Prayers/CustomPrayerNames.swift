import SwiftUI

/// The names of the five daily prayers, as this reader wants them: with or without their transliteration marks,
/// and spelled however they say them ("Fadjr", "Zuhr", "Maghreb").
///
/// Only the *displayed* name changes. `Prayer.nameTransliteration` stays canonical, because notification
/// preferences, the optional-prayer set, Siri's search keys and the scrubber's highlight all key off it.
/// Both choices live in the app group, so widgets and the Watch render the same names.
///
/// Until 2026-12-23 each row said its prayer twice, a gray label beside a grayer placeholder ("the setting page
/// looks hideous"). A row is now the prayer as the Adhan tab shows it, its symbol and its name, and the name
/// itself is the field.
struct CustomPrayerNamesSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Edited locally and committed on blur. Writing straight through on every keystroke would recompute
    /// prayer times and reschedule notifications once per typed character.
    @State private var drafts: [String: String] = [:]
    @FocusState private var focusedPrayer: String?

    private var hasAnyCustomName: Bool { Settings.renameablePrayerNames.contains(where: isRenamed) }

    /// A name typed here that is not simply the default typed again.
    private func isRenamed(_ prayer: String) -> Bool {
        guard let custom = settings.customPrayerName(for: prayer) else { return false }
        return custom != settings.defaultPrayerName(for: prayer)
    }

    var body: some View {
        // For all of them, then for one. Only where the marks change something: Turkish says "Öğle".
        if Settings.prayerNamesTakeMarks {
            Section { marksSwitch }
        }

        Section(header: sectionHeader,
                footer: Text("Renaming a prayer only changes how it is displayed: in the app, its notifications, the widgets and on your Apple Watch. Leave a field blank to use the default spelling.")) {
            ForEach(Settings.renameablePrayerNames, id: \.self) { prayer in
                row(for: prayer)
            }
        }

        if hasAnyCustomName {
            Section {
                Button(role: .destructive) {
                    settings.hapticFeedback()
                    focusedPrayer = nil
                    drafts = [:]
                    withAnimation { settings.customPrayerNames = [:] }
                } label: {
                    #if os(iOS)
                    SettingsActionLabel(title: String(localized: "Reset to Default Names"),
                                        systemImage: "arrow.counterclockwise", tint: .red)
                    #else
                    Label("Reset to Default Names", systemImage: "arrow.counterclockwise")
                    #endif
                }
            }
        }
    }

    /// The watch's page already says it on the line above.
    @ViewBuilder
    private var sectionHeader: some View {
        #if !os(watchOS)
        Text("EACH PRAYER")
        #endif
    }

    // MARK: The marks

    @ViewBuilder
    private var marksSwitch: some View {
        let toggle = SettingsToggle(String(localized: "Transliteration Marks"),
                                    caption: String(localized: "Shows the exact Arabic letters. A name you typed yourself stays as it is."),
                                    isOn: $adhanSettings.prayerNameMarks)
        #if os(iOS)
        VStack(alignment: .leading, spacing: 8) {
            toggle
            SettingsChoiceTiles([.init(false, String(localized: "Off")), .init(true, String(localized: "On"))]) { on in
                marksPicture(on)
            }
        }
        #else
        toggle
        #endif
    }

    #if os(iOS)
    /// The names the marks change, as the Adhan tab would list them.
    private func marksPicture(_ on: Bool) -> some View {
        let changed = Settings.renameablePrayerNames.filter { Settings.markedPrayerName(for: $0) != nil }
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(changed, id: \.self) { prayer in
                HStack(spacing: 8) {
                    symbol(for: prayer)
                        .font(.footnote)
                        .frame(width: 18)
                    Text(on ? Settings.markedPrayerName(for: prayer) ?? prayer : prayer.localizedDisplay)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
            }
        }
        .fixedSize()
    }

    /// The prayer's symbol in the color of its time of day, as on the Adhan tab. It stops growing where its
    /// column would, or at a large text size it runs into the name.
    private func symbol(for prayer: String) -> some View {
        Image(systemName: Settings.prayerSymbol(for: prayer))
            .foregroundColor(settings.adhanInk(.prayer(prayer)))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityHidden(true)
    }
    #endif

    // MARK: One prayer

    /// The phone's row: the prayer's symbol, its name (which is the field), and at the end a pencil, or the
    /// button that clears it while it is typed or once it is renamed. A renamed prayer keeps its default under
    /// the name, so "Zuhr" still says which.
    ///
    /// The watch draws every field on a platter of its own, a card inside the row's card, so there the field is
    /// the row: its placeholder is the prayer's name, which moves to the trailing end once another is typed over
    /// it.
    private func row(for prayer: String) -> some View {
        #if os(watchOS)
        TextField(settings.defaultPrayerName(for: prayer), text: draft(for: prayer))
            .autocorrectionDisabled()
            .focused($focusedPrayer, equals: prayer)
            .submitLabel(.done)
            .onSubmit { commit(prayer) }
            .overlay(alignment: .trailing) {
                if isRenamed(prayer) {
                    Text(settings.defaultPrayerName(for: prayer))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.trailing, 10)
                        .allowsHitTesting(false)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .onChange(of: focusedPrayer) { commitIfLeft(prayer, for: $0) }
        #else
        let editing = focusedPrayer == prayer
        let renamed = isRenamed(prayer)
        return HStack(spacing: 12) {
            symbol(for: prayer)
                .font(.body) // a row's own font ignores the size limit
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 1) {
                TextField(settings.defaultPrayerName(for: prayer), text: draft(for: prayer))
                    .foregroundColor(.primary)
                    .autocorrectionDisabled()
                    .focused($focusedPrayer, equals: prayer)
                    .submitLabel(.done)
                    .onSubmit { commit(prayer) }
                    #if os(iOS)
                    .textInputAutocapitalization(.words)
                    #endif
                    .accessibilityLabel(settings.defaultPrayerName(for: prayer))

                if renamed {
                    Text(settings.defaultPrayerName(for: prayer))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .accessibilityHidden(true)
                }
            }

            // One slot for all three, so a row keeps its height while its name is typed.
            ZStack {
                if editing ? drafts[prayer]?.isEmpty != true : renamed {
                    Button {
                        settings.hapticFeedback()
                        clear(prayer)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear")
                } else if !editing {
                    Image(systemName: "pencil")
                        .foregroundColor(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 28, height: 28)
        }
        // Every divider starts at the name, renamed or not (the symbol's 26 and the 12 beside it).
        .rowSeparatorAtTitle(inset: 38)
        // The whole row is the field, not only the words in it.
        .contentShape(Rectangle())
        .onTapGesture { focusedPrayer = prayer }
        .onChange(of: focusedPrayer) { commitIfLeft(prayer, for: $0) }
        #endif
    }

    /// What the field holds: the letters being typed, else the name in use. The watch shows a default name as the
    /// field's placeholder instead.
    private func draft(for prayer: String) -> Binding<String> {
        Binding(
            get: {
                #if os(watchOS)
                return drafts[prayer] ?? settings.customPrayerName(for: prayer) ?? ""
                #else
                return drafts[prayer] ?? settings.shownPrayerName(for: prayer)
                #endif
            },
            set: { newValue in
                // Taking the focus writes the same text back, which is not an edit.
                guard drafts[prayer] != nil || newValue != settings.shownPrayerName(for: prayer) else { return }
                drafts[prayer] = newValue
            }
        )
    }

    /// While it is being edited, the field empties and stays open; otherwise the default comes back at once.
    private func clear(_ prayer: String) {
        drafts[prayer] = ""
        if focusedPrayer != prayer { withAnimation { commit(prayer) } }
    }

    /// Committing when focus *leaves* a row covers tapping another field or dismissing the keyboard, neither of
    /// which fires onSubmit.
    private func commitIfLeft(_ prayer: String, for newFocus: String?) {
        if newFocus != prayer, drafts[prayer] != nil { commit(prayer) }
    }

    private func commit(_ prayer: String) {
        guard let draft = drafts.removeValue(forKey: prayer) else { return }
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)

        // A name identical to the default, or an empty one, is stored as "no custom name" rather than as a
        // redundant entry - that keeps `hasAnyCustomName` and the reset button honest. The default is the one on
        // screen: with the marks on, a plain "Dhuhr" is a name of the reader's own.
        var names = settings.customPrayerNames
        if trimmed.isEmpty || trimmed == settings.defaultPrayerName(for: prayer) {
            guard names[prayer] != nil else { return }
            names.removeValue(forKey: prayer)
        } else {
            guard names[prayer] != trimmed else { return }
            names[prayer] = trimmed
        }
        settings.customPrayerNames = names
    }
}
