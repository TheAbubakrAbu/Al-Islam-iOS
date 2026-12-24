#if os(iOS)
import SwiftUI

// Any chart or diagram as a picture to send (Abu, 2026-12-22: "Share any chart"): the small share button at
// the end of a chart's title, and the sheet it opens, with the picture as it will go out and Copy and Share
// under it, as every other share sheet has.
//
// The picture is what is on the screen, not a second drawing of it: a chart keeps its own choices (which
// surah, which school, how many days), and one drawn afresh would go back to the first of them. So the
// chart's block is photographed where it stands, title and note and all, without the button, and set on a
// card with the app's line. `sharesChart(_:)` makes a block shareable; the `ShareChartButton` inside it (the
// chart block's title and an article card's title both end in one) does the rest.

/// What a share button inside a shareable block needs: how to send it, and whether it is being photographed
/// now, when the button steps out of the picture.
struct ChartShare {
    let title: String
    let photographing: Bool
    let send: () -> Void
}

private struct ChartShareKey: EnvironmentKey {
    static let defaultValue: ChartShare? = nil
}

extension EnvironmentValues {
    /// The shareable block this view stands in, nil outside one.
    var chartShare: ChartShare? {
        get { self[ChartShareKey.self] }
        set { self[ChartShareKey.self] = newValue }
    }
}

extension View {
    /// Lets a share button inside this block send the block as a picture. `off` for a block that is a door or
    /// a row of tiles rather than a chart.
    func sharesChart(_ title: String, off: Bool = false) -> some View {
        modifier(ChartShareModifier(title: title, off: off))
    }
}

/// The share button at the end of a chart's title: small and quiet, a full finger wide. Nothing outside a
/// shareable block.
struct ShareChartButton: View {
    @Environment(\.chartShare) private var share
    /// On a colored plate the button takes the plate's own ink.
    var ink: Color? = nil

    var body: some View {
        if let share {
            Button {
                Settings.shared.hapticFeedback()
                share.send()
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.footnote.weight(.semibold))
                    .imageScale(.medium)
                    .foregroundStyle(ink ?? Color.secondary)
                    // Held by its trailing edge, so the glyph stays on the card's margin at every text size:
                    // centered in a fixed 44 it grew past the margin, almost to the card's edge.
                    .padding(.trailing, 13)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            // The finger's room stands in the card's own margins, so the title's line keeps its height.
            .padding(.vertical, -14)
            .padding(.trailing, -13)
            .opacity(share.photographing ? 0 : 1)
            .accessibilityLabel(Text("Share Chart"))
            .accessibilityValue(Text(verbatim: share.title))
        }
    }
}

private struct ChartShareModifier: ViewModifier {
    let title: String
    let off: Bool

    @Environment(\.colorScheme) private var scheme
    @State private var spot = ChartSpot()
    @State private var photographing = false
    @State private var shared: SharedChart?

    func body(content: Content) -> some View {
        content
            .environment(\.chartShare, off ? nil : ChartShare(title: title, photographing: photographing, send: send))
            .background(off ? nil : ChartSpotMark(spot: spot))
            .sheet(item: $shared) { ShareChartSheet(chart: $0) }
    }

    private func send() {
        guard !photographing else { return }
        photographing = true
        Task { @MainActor in
            // A frame for the button to leave the picture.
            try? await Task.sleep(nanoseconds: 60_000_000)
            let picture = spot.photograph()
            photographing = false
            guard let picture else { return }
            shared = SharedChart(title: title, image: card(picture))
        }
    }

    @MainActor
    private func card(_ picture: UIImage) -> UIImage {
        let renderer = ImageRenderer(content: SharedChartCard(picture: picture).environment(\.colorScheme, scheme))
        renderer.scale = picture.scale
        return renderer.uiImage ?? picture
    }
}

/// Where a block stands on the page.
private final class ChartSpot {
    weak var view: UIView?

    /// The block as it is on the screen now, on nothing: the card brings its own ground.
    @MainActor
    func photograph() -> UIImage? {
        guard let view, view.window != nil, view.bounds.width > 1, view.bounds.height > 1 else { return nil }
        // Up to the whole row, or the page's content: the block is drawn by its ancestors' layers, not by this
        // view, which only marks its place.
        var host = view
        while !(host is UICollectionViewCell), !(host is UITableViewCell),
              let next = host.superview, !(next is UIWindow), !(next is UIScrollView) {
            host = next
        }
        // A row's own background stays behind.
        if let cell = host as? UICollectionViewCell { host = cell.contentView }
        if let cell = host as? UITableViewCell { host = cell.contentView }
        // A stroke or a letter may stand a point outside its block.
        let area = view.convert(view.bounds, to: host).insetBy(dx: -SharedChartCard.bleed, dy: -SharedChartCard.bleed)
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = false
        format.scale = max(1, min(3, (ShareCardComposer.mostPixels / max(1, area.width * area.height)).squareRoot()))
        return UIGraphicsImageRenderer(size: area.size, format: format).image { context in
            let whole = CGRect(origin: CGPoint(x: -area.minX, y: -area.minY), size: host.bounds.size)
            if !host.drawHierarchy(in: whole, afterScreenUpdates: true) {
                context.cgContext.translateBy(x: whole.minX, y: whole.minY)
                host.layer.render(in: context.cgContext)
            }
        }
    }
}

private struct ChartSpotMark: UIViewRepresentable {
    let spot: ChartSpot

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        spot.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { spot.view = view }
}

private struct SharedChart: Identifiable {
    let id = UUID()
    let title: String
    let image: UIImage
}

/// The card a chart goes out on: the block as it stands on the page, and the app's line.
private struct SharedChartCard: View {
    static let bleed: CGFloat = 4
    let picture: UIImage

    var body: some View {
        VStack(spacing: 14) {
            Image(uiImage: picture)
                .resizable()
                .frame(width: picture.size.width, height: picture.size.height)
                .padding(-Self.bleed)
            HStack(spacing: 7) {
                if let logo = UIImage(named: AppIdentifiers.appName) {
                    Image(uiImage: logo)
                        .resizable()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                }
                Text(verbatim: AppIdentifiers.appFullName)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// The picture as it will go out, with Copy and Share: the other share sheets' preview and buttons, without
/// their choices, since a chart is one thing.
private struct ShareChartSheet: View {
    let chart: SharedChart

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appearance) private var appearance
    @State private var sending = false
    @State private var sent = false

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                GeometryReader { slot in
                    ShareCardPreview(image: chart.image, slot: slot.size, dimmed: false) {
                        Button {
                            Settings.shared.hapticFeedback()
                            AppClipboard.copy(chart.image)
                        } label: { Label("Copy Image", systemImage: "doc.on.doc.fill") }
                    }
                    .frame(width: slot.size.width, height: slot.size.height)
                }
                ShareSheetActions(isSharing: sending) {
                    Settings.shared.hapticFeedback()
                    AppReviewManager.shared.celebrate(.small)
                    AppClipboard.copy(chart.image)
                    dismiss()
                } share: {
                    sent = false
                    sending = true
                }
            }
            .navigationTitle("Share Chart")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accentWashedBackground()
        }
        .accentColor(appearance.accent)
        .sheet(isPresented: $sending, onDismiss: { if sent { dismiss() } }) {
            ActivityView(activityItems: [chart.image], onComplete: { sent = $0 })
                .presentationDetents([.medium, .large])
        }
        .smallMediumSheetPresentation(startLarge: true)
    }
}
#endif
