import SwiftUI
#if os(iOS)
import Photos
#endif

private struct Wallpaper: Identifiable {
    let id = UUID()
    let imageName: String
    let description: String

    var isForPhone: Bool { !imageName.hasPrefix("Laptop") && !imageName.hasPrefix("Desktop") }
}

private let wallpapers: [Wallpaper] = [
    // Abu's own photo composite of the Dome of the Rock, with "Free Palestine" / فلسطين and the
    // ayah of hope (2:214) burned into the pixels. Two DRAWN vector replacements shipped between
    // 2026-09-16 and 2026-09-18 (a redrawn wallpaper and a "Palestine Poster" beside it); both were
    // dropped 2026-09-23 and this one restored, so there is one Palestine wallpaper again and it is
    // his. `Scripts/build_palestine_wallpaper.py`, which rendered the drawn one, went with them.
    Wallpaper(imageName: "Palestine Wallpaper", description: String(localized: "FREE PALESTINE PHONE WALLPAPER")),
    // OC Ummah's launch scene (its emerald desert night: crescent, pyramids, masjid) rendered as a
    // wallpaper, without the palms and with the pyramids grown (Abu, 2026-09-16). Above Al-Islam's
    // own wallpaper since 2026-09-18.
    Wallpaper(imageName: "OC Ummah Wallpaper", description: String(localized: "OC UMMAH PHONE WALLPAPER")),
    Wallpaper(imageName: "Phone Wallpaper", description: String(localized: "AL-ISLAM PHONE WALLPAPER")),
    Wallpaper(imageName: "Laptop Wallpaper", description: String(localized: "LAPTOP (16:9) WALLPAPER")),
    Wallpaper(imageName: "Desktop Wallpaper", description: String(localized: "DESKTOP (21:9) WALLPAPER"))
]

struct WallpaperView: View {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsMaker = false

    /// iPad and Mac: the phone wallpapers side by side. One to a row, a phone's picture was 1,700 pt
    /// tall on a 13-inch iPad and the next one was two screens down (2026-12-15).
    private var phonesShareARow: Bool {
        WideLayout.isWideIdiom && horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
    }
    #endif

    var body: some View {
        List {
            Group {
                #if os(iOS)
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "FOR YOUR SCREENS"),
                    systemImage: "photo.on.rectangle.angled",
                    headline: String(localized: "Let your lock screen remind you of Allah."),
                    message: String(localized: "Islamic art and calligraphy for your phone. Press and hold any wallpaper to copy it or save it to Photos.").namingThisDevice,
                    stats: [ResourceHeroStat(wallpapers.count.formatted(), String(localized: "wallpapers"))]
                ) {
                    WallpaperFormatsArt(phones: wallpapers.filter(\.isForPhone).count)
                }.folding(.message))
                Section(header: ResourceSectionHeader(String(localized: "MAKE YOUR OWN"), icon: "wand.and.stars")) {
                    Button {
                        Settings.shared.hapticFeedback()
                        showsMaker = true
                    } label: {
                        PictureDoorLabel(title: String(localized: "Make a Wallpaper"),
                                         caption: String(localized: "Painted places, stars, arches or tonight's moon, in your colors, with an ayah or without")) {
                            WallpaperPlate()
                        }
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $showsMaker) { WallpaperMakerView() }
                }
                #endif
                wallpaperSections
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        // The tile's name, so the screen a tile opens is titled as the tile is (Design Grammar section 9).
        .islamPageBar(resource: "islamicWallpapers")
        .navigationTitle("Islamic Wallpapers")
        #if DEBUG
        .onAppear { MemoryFootprint.logLater("wallpapers") }
        #endif
    }

    @ViewBuilder
    private var wallpaperSections: some View {
        #if os(iOS)
        if phonesShareARow {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(wallpapers.filter(\.isForPhone)) { WallpaperTile(wallpaper: $0) }
                }
                .padding(.vertical, 6)
            }
            ForEach(wallpapers.filter { !$0.isForPhone }) { WallpaperCell(wallpaper: $0) }
        } else {
            ForEach(wallpapers) { WallpaperCell(wallpaper: $0) }
        }
        #else
        ForEach(wallpapers) { wallpaper in
            WallpaperCell(wallpaper: wallpaper)
        }
        #endif
    }
}

#if os(iOS)
/// One phone wallpaper among the three on a wide screen: the picture over its name. A tap opens what a
/// hold opens on its own row; a context menu here would lift all three at once, being one List row
/// (`GridTileMenu`).
private struct WallpaperTile: View {
    let wallpaper: Wallpaper

    var body: some View {
        VStack(spacing: 10) {
            Menu {
                WallpaperActions(imageName: wallpaper.imageName)
            } label: {
                DownsampledImage(wallpaper.imageName)
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(wallpaper.description))

            Text(wallpaper.description.localizedDigits)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Share, copy, or save the full picture: the menu a wallpaper opens, on its row or on its tile.
private struct WallpaperActions: View {
    let imageName: String

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            guard let uiImage = ImageThumbnails.fullImage(imageName) else { return }
            presentSystemShareSheet(items: [uiImage])
        } label: {
            Label("Share Image", systemImage: "square.and.arrow.up")
        }

        Button {
            Settings.shared.hapticFeedback()
            if let uiImage = ImageThumbnails.fullImage(imageName) {
                AppClipboard.copy(uiImage)
            }
        } label: {
            Label("Copy Image", systemImage: "doc.on.doc")
        }

        Button {
            Settings.shared.hapticFeedback()
            guard let uiImage = ImageThumbnails.fullImage(imageName) else { return }

            // Every outcome is said (2026-12-25): a save made no sign, and with Photos refused once, or
            // out of room, the button did nothing at all.
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                guard status == .authorized || status == .limited else {
                    DispatchQueue.main.async { AppNotice.shared.failed(String(localized: "Photos is off for Al-Islam")) }
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: uiImage)
                }) { done, _ in
                    DispatchQueue.main.async {
                        if done {
                            AppNotice.shared.done(String(localized: "Saved"))
                        } else {
                            AppNotice.shared.failed(String(localized: "The picture could not be saved."))
                        }
                    }
                }
            }
        } label: {
            Label("Save to Photos", systemImage: "square.and.arrow.down")
        }
    }
}
#endif

private struct WallpaperCell: View {
    let wallpaper: Wallpaper

    var body: some View {
        Section(header: ResourceSectionHeader(wallpaper.description.localizedDigits, icon: deviceSymbol)) {
            wallpaperImage
                .watchBareRow(vertical: 2)
        }
    }

    /// The screen the wallpaper is made for, as its header's symbol.
    private var deviceSymbol: String {
        if wallpaper.imageName.hasPrefix("Laptop") { return "laptopcomputer" }
        if wallpaper.imageName.hasPrefix("Desktop") { return "desktopcomputer" }
        return "iphone"
    }

    private var wallpaperImage: some View {
        // Decoded at row width (Phase 6 step 4); Copy and Save below still take the full asset.
        DownsampledImage(wallpaper.imageName)
            .aspectRatio(contentMode: .fit)
            .cornerRadius(WatchMetric.pick(24, watch: 14))
            #if os(watchOS)
            // The picture is the whole row on the wrist, not a smaller one inside a gray card.
            .frame(maxWidth: .infinity)
            #endif
            #if os(iOS)
            .contextMenu {
                Text("Image Actions")
                    .foregroundStyle(.secondary)

                WallpaperActions(imageName: wallpaper.imageName)
            }
            #endif
    }
}

#Preview {
    AlIslamPreviewContainer {
        WallpaperView()
    }
}
