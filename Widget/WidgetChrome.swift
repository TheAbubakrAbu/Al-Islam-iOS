import SwiftUI
import WidgetKit

// The chrome every widget in the bundle shares, in a file the app compiles too: the DEBUG widget gallery
// (`-widgetGallery`, iPhone/Adhan/WidgetGalleryView.swift) draws the same layouts inside the app, and it
// needs this extension without the `@main` bundle that used to sit beside it (Widgets.swift).

extension View {
    /// iOS 17 requires every widget to declare its background through `containerBackground(for:)`.
    /// Widgets that don't adopt it render blank on iOS 17+ and can disappear from the widget gallery.
    /// Home-screen (system) widgets get the default system background; lock-screen (accessory) widgets
    /// stay clear so the system can apply its own vibrant treatment. `legacyPadding` restores the manual
    /// padding these widgets relied on before iOS 17.
    ///
    /// Every widget goes through here, so this is also where the app-wide rounded design is applied to the widget
    /// tree (the app's own root modifier can't reach an extension). Arabic in a widget opts back out at its own
    /// call site, the same as in the app.
    ///
    /// And where the system's gray shapes are turned off (`unredacted`): from the moment a widget is added, or
    /// the app updated, until its first timeline is ready, WidgetKit draws the provider's `placeholder` with every
    /// word and picture grayed out (Abu, 2027-01-01: "instead of showing a preview it just turns gray for a couple
    /// seconds"). Shown as it is, the placeholder has to be true: each provider's is the reader's own entry.
    ///
    /// And where the words stop growing. A card cannot scroll, and past `xLarge` the largest text sizes cut times and
    /// names. The Quran, hadith and daily cards stop at `large`: one point more and the meaning lost its last words.
    ///
    /// `opensAdhan`: a tap on a prayer widget opens the prayer times. It opened the app on whatever had been left
    /// up, a surah for one (2026-12-26). The Quran, hadith and daily widgets pass false: they set a link of their
    /// own, and two in one tree are undefined.
    @ViewBuilder
    func widgetContainerBackground(accessory: Bool = false, legacyPadding: Bool = false, opensAdhan: Bool = true) -> some View {
        let dressed = Group {
            if #available(iOS 17.0, *) {
                if accessory {
                    containerBackground(.clear, for: .widget)
                } else {
                    containerBackground(.background, for: .widget)
                }
            } else if legacyPadding {
                padding()
            } else {
                self
            }
        }
        .appFontDesign()
        .unredacted()
        .dynamicTypeSize(...(opensAdhan ? DynamicTypeSize.xLarge : .large))
        if opensAdhan {
            dressed.widgetURL(URL(string: "\(AppIdentifiers.linkScheme)://open?tab=adhan"))
        } else {
            dressed
        }
    }
}

/// WidgetKit's `\.widgetFamily` is read-only, so a layout drawn OUTSIDE WidgetKit (the app's widget gallery)
/// can't be told which family to render. The layouts that switch on the family read this first; it is nil
/// everywhere but the gallery, where each card sets it to the family it is drawing.
private struct PreviewWidgetFamilyKey: EnvironmentKey {
    static let defaultValue: WidgetFamily? = nil
}

extension EnvironmentValues {
    var previewWidgetFamily: WidgetFamily? {
        get { self[PreviewWidgetFamilyKey.self] }
        set { self[PreviewWidgetFamilyKey.self] = newValue }
    }
}
