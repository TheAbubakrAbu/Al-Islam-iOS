import SwiftUI
#if os(iOS)
import Photos
#endif

private struct Wallpaper: Identifiable {
    let id = UUID()
    let imageName: String
    let description: String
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
    var body: some View {
        List {
            Group {
                #if os(iOS)
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "FOR YOUR SCREENS"),
                    systemImage: "photo.on.rectangle.angled",
                    headline: String(localized: "Let your lock screen remind you of Allah."),
                    message: String(localized: "Islamic art and calligraphy for your phone. Press and hold any wallpaper to copy it or save it to Photos."),
                    stats: [ResourceHeroStat(wallpapers.count.formatted(), String(localized: "wallpapers"))]
                ) {
                    WallpaperFormatsArt(phones: wallpapers.filter {
                        !$0.imageName.hasPrefix("Laptop") && !$0.imageName.hasPrefix("Desktop")
                    }.count)
                }.folding(.message))
                #endif
                wallpaperSections
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        // The tile's name, so the screen a tile opens is titled as the tile is (Design Grammar section 9).
        .navigationTitle("Islamic Wallpapers")
        #if DEBUG
        .onAppear { MemoryFootprint.logLater("wallpapers") }
        #endif
    }

    @ViewBuilder
    private var wallpaperSections: some View {
        ForEach(wallpapers) { wallpaper in
            WallpaperCell(wallpaper: wallpaper)
        }
    }
}

private struct WallpaperCell: View {
    let wallpaper: Wallpaper

    var body: some View {
        Section(header: ResourceSectionHeader(wallpaper.description.localizedDigits, icon: deviceSymbol)) {
            wallpaperImage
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
            .cornerRadius(24)
            #if os(iOS)
            .contextMenu {
                Text("Image Actions")
                    .foregroundStyle(.secondary)

                Button {
                    Settings.shared.hapticFeedback()
                    guard let uiImage = ImageThumbnails.fullImage(wallpaper.imageName) else { return }
                    presentSystemShareSheet(items: [uiImage])
                } label: {
                    Label("Share Image", systemImage: "square.and.arrow.up")
                }

                Button {
                    Settings.shared.hapticFeedback()
                    if let uiImage = ImageThumbnails.fullImage(wallpaper.imageName) {
                        UIPasteboard.general.image = uiImage
                    }
                } label: {
                    Label("Copy Image", systemImage: "doc.on.doc")
                }

                Button {
                    Settings.shared.hapticFeedback()
                    guard let uiImage = ImageThumbnails.fullImage(wallpaper.imageName) else { return }

                    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                        guard status == .authorized || status == .limited else { return }
                        PHPhotoLibrary.shared().performChanges({
                            PHAssetChangeRequest.creationRequestForAsset(from: uiImage)
                        })
                    }
                } label: {
                    Label("Save to Photos", systemImage: "square.and.arrow.down")
                }
            }
            #endif
    }
}

#Preview {
    AlIslamPreviewContainer {
        WallpaperView()
    }
}
