// Every AR view on one page, behind the AR capsule on the Adhan and Islam tabs (Abu, 2026-12-26: "have all 3
// be in AR mode for where about and tutorial are"). Until then each view had only its own door: the Qiblah's on
// the full-screen compass, the sky's on the full-screen sky, the Kaaba's a tile far down the Islam tab, and
// none of them could be found without being told where to look.
//
// Two kinds of thing: what is drawn round you through the camera (the Qiblah, the sky, the new crescent), and
// the models: the three mosques, and the map of the Hajj. A row of the first kind opens its view over the whole
// screen; a row of the second pushes the model's page, which has its picture, its two ways in and its places in words.
//
// On a Mac there is no camera to draw over, so the first section is not there and the door and the page are
// called 3D, with a cube. Apple keeps the AR glyph for what starts ARKit ("The glyph is strictly for
// initiating an ARKit-based experience") and asks that an AR feature not be offered where it cannot work.
#if os(iOS)
import SwiftUI

extension ARAvailability {
    /// The name on the capsule that opens ARHubPage, and on the page: AR where the camera views are offered,
    /// 3D where only the models are.
    static var doorTitle: String { offersLiveViews ? String(localized: "AR") : String(localized: "3D") }
    /// Its symbol, by the same rule.
    static var doorSymbol: String { offersLiveViews ? "arkit" : "cube" }
    /// What a model's row says it does: the room is offered only where a camera is.
    static var modelLine: String {
        offersLiveViews ? String(localized: "Turn it over, or stand it in your room") : String(localized: "Turn it over and tap a name")
    }
}

struct ARHubPage: View {
    private let settings = Settings.shared
    @State private var opening: ARExperienceKind?
    @State private var pictures: [HolySite: UIImage] = [:]

    /// What shows where things are: only on a device that can tell which way it points.
    private var liveKinds: [ARExperienceKind] { [.qibla, .sky, .crescent].filter(\.isOffered) }

    var body: some View {
        List {
            if !liveKinds.isEmpty {
                Section {
                    ForEach(liveKinds) { kind in
                        Button {
                            settings.hapticFeedback()
                            opening = kind
                        } label: {
                            SettingsRowLabel(title: kind.title, systemImage: Self.symbol(kind), subtitle: Self.line(kind),
                                             chip: AnyView(AccentIconChip(systemImage: Self.symbol(kind), size: Self.chipSize)),
                                             subtitleLineLimit: 2, showsChevron: true)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("arHub.\(kind.rawValue)")
                    }
                } header: {
                    Text("AROUND YOU")
                } footer: {
                    Text("Drawn over what the camera sees, where you stand. No picture is saved or sent.")
                }
            }

            Section {
                ForEach(HolySite.mosques) { site in row(site, line: ARAvailability.modelLine) }
            } header: {
                Text("THE THREE MOSQUES")
            } footer: {
                Text("The three mosques a journey is made for (Sahih al-Bukhari 1189), each built in 3D from its measurements.")
            }

            Section {
                row(.hajj, line: String(localized: "The mountains and the way from Makkah to Arafah, day by day"))
            } header: {
                Text("THE HAJJ")
            }
        }
        .islamPageBar()
        .navigationTitle(ARAvailability.doorTitle)
        .applyConditionalListStyle()
        .fullScreenCover(item: $opening) { kind in
            ARExperienceView(kind: kind)
        }
        #if DEBUG
        // `-arHubOpen crescent`: that view over this page, once the page is up, for screenshot runs.
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard let i = arguments.firstIndex(of: "-arHubOpen"), arguments.indices.contains(i + 1),
                  let kind = ARExperienceKind(rawValue: arguments[i + 1]) else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            opening = kind
        }
        #endif
        .task {
            // One after the other, the Kaaba first: it is the quickest to draw.
            let scale = UIScreen.main.scale
            for site in HolySite.allCases where pictures[site] == nil {
                let made = await Task.detached(priority: .userInitiated) { SitePicture.make(site, scale: scale) }.value
                withAnimation(.easeOut(duration: 0.25)) { pictures[site] = made }
            }
        }
    }

    private func row(_ site: HolySite, line: String) -> some View {
        NavigationLink(destination: LazyDestination { HolySitePage(site: site) }) {
            SettingsRowLabel(title: site.title, systemImage: site.symbol, subtitle: line,
                             chip: AnyView(thumbnail(site)), subtitleLineLimit: 2)
        }
        .accessibilityIdentifier("arHub.\(site.rawValue)")
    }

    private static let chipSize: CGFloat = 44

    /// The model's own picture where a row elsewhere has a symbol, the size of the chips above it, so the
    /// rows line up. Its symbol stands in until the picture is drawn.
    private func thumbnail(_ site: HolySite) -> some View {
        ZStack {
            AccentIconChip(systemImage: site.symbol, size: Self.chipSize)
            if let picture = pictures[site] ?? SitePicture.ready(site) {
                Image(uiImage: picture)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: Self.chipSize, height: Self.chipSize)
                    .clipShape(RoundedRectangle(cornerRadius: Self.chipSize * 0.24, style: .continuous))
                    .transition(.opacity)
            }
        }
        .accessibilityHidden(true)
    }

    private static func symbol(_ kind: ARExperienceKind) -> String {
        switch kind {
        case .qibla: return "location.north.line.fill"
        case .sky: return "sun.max.fill"
        case .crescent: return "moon.fill"
        case .kaaba: return "cube"
        }
    }

    private static func line(_ kind: ARExperienceKind) -> String {
        switch kind {
        case .qibla: return String(localized: "A line across your floor to the Kaaba, and a prayer mat to lay along it")
        case .sky: return String(localized: "The sun at each prayer today, the moon, and the stars by name")
        case .crescent: return String(localized: "Where to look for the next new moon after sunset, and how long it stays up")
        case .kaaba: return ARAvailability.modelLine
        }
    }
}
#endif
