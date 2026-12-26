#if os(iOS)
import SwiftUI

/// Two color pickers per prayer for the Adhan tab's sky card, with a live preview above them: that prayer's
/// sky as the card draws it, sun, moon and skyline included.
///
/// Only the six real prayers appear. Jumuah, the traveling-mode pairs and the optional night times inherit
/// through `SkyPalette.editableKey`, so there is nothing extra to set or keep in sync.
struct SkyColorsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Which prayer the preview is showing. Follows whichever picker was touched last.
    @State private var previewPrayer = "Fajr"

    var body: some View {
        List {
            Section(header: Text("PREVIEW")) {
                preview
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
            }

            Section(header: Text("SKY COLORS"),
                    footer: Text("These color the sky at the top of the Adhan tab. Friday's Jumuah, the combined traveling prayers and the optional night times follow the prayer they belong to.")) {
                ForEach(SkyPalette.editablePrayers, id: \.self) { prayer in
                    row(for: prayer)
                }
            }
            .themedListRowBackground()

            if settings.hasCustomSkyGradients {
                Section(header: Text("RESET")) {
                    Button(role: .destructive) {
                        settings.hapticFeedback()
                        withAnimation { settings.resetSkyGradients() }
                    } label: {
                        SettingsActionLabel(title: String(localized: "Restore Default Colors"),
                                            systemImage: "arrow.counterclockwise", tint: .red)
                    }
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Sky Colors")
    }

    private var preview: some View {
        SettingsSkyPicture(prayer: previewPrayer,
                           style: settings.showSkyScene ? SkySceneStyle(rawValue: settings.skySceneStyle) ?? .pyramidsMosque : nil,
                           ground: 0.8)
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            )
            .overlay(alignment: .topLeading) {
                Label(settings.shownPrayerName(for: previewPrayer), systemImage: Settings.prayerSymbol(for: previewPrayer))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 2)
                    .padding(12)
            }
            .animation(.easeInOut(duration: 0.25), value: previewPrayer)
            .animation(.easeInOut(duration: 0.25), value: settings.skyGradientsJSON)
    }

    private func row(for prayer: String) -> some View {
        let isShown = previewPrayer == prayer
        return HStack(spacing: 12) {
            Image(systemName: Settings.prayerSymbol(for: prayer))
                .foregroundColor(settings.adhanInk(.prayer(prayer)))
                .font(.body) // a row's own font ignores the size limit
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 26)
                .accessibilityHidden(true)

            // The one in the preview reads in the accent.
            Text(settings.shownPrayerName(for: prayer))
                .fontWeight(isShown ? .semibold : .regular)
                .foregroundColor(isShown ? settings.accentColor.color : .primary)

            Spacer()

            ColorPicker("", selection: binding(for: prayer, isTop: true), supportsOpacity: false)
                .labelsHidden()
            ColorPicker("", selection: binding(for: prayer, isTop: false), supportsOpacity: false)
                .labelsHidden()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard previewPrayer != prayer else { return }
            settings.hapticFeedback()
            withAnimation { previewPrayer = prayer }
        }
        .rowSeparatorAtTitle(inset: 38)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(prayer.prayerDisplay) sky colors, top and bottom")
    }

    /// `ColorPicker` needs a `Binding<Color>`, but the palette is stored as a hex pair. Reading rebuilds the
    /// colors from storage; writing rewrites only the half that changed.
    private func binding(for prayer: String, isTop: Bool) -> Binding<Color> {
        Binding(
            get: {
                let hexes = settings.skyGradientHexes(for: prayer)
                return Color(hex: hexes[isTop ? 0 : 1]) ?? .black
            },
            set: { newColor in
                let hexes = settings.skyGradientHexes(for: prayer)
                let top = isTop ? newColor : (Color(hex: hexes[0]) ?? .black)
                let bottom = isTop ? (Color(hex: hexes[1]) ?? .black) : newColor
                settings.setSkyGradient(top: top, bottom: bottom, for: prayer)
                if previewPrayer != prayer {
                    withAnimation { previewPrayer = prayer }
                }
            }
        )
    }
}
#endif
