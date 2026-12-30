#if os(iOS)
import SwiftUI
import MapKit
import CoreLocation
import UIKit

/// The map a city is chosen on. Two screens share it: Set Home City (`choosingPrayerTimes: false`), where a
/// choice is saved as home at once, and the city picker of City Prayer Times and Adhan Stats (`onSelectCity`).
///
/// Redesigned 2026-12-23 (Abu: "set home city looks so ugly"): the search bar floats alone, one card at the
/// foot says where home is and offers the phone's own place, and the map draws the 48 mile line itself
/// instead of a bullet point telling of it.
struct MapView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemScheme

    @State private var searchText = ""
    @State private var cityItems: [MKMapItem] = []
    /// The words `cityItems` answers: "No matches found" waits for a search that came back empty.
    @State private var answeredText = ""
    /// The last search could not be asked at all (no connection): "No matches found" said the place did
    /// not exist, when nothing had been looked up (2026-12-25).
    @State private var couldNotAsk = false
    @State private var isSearching = false
    @State private var selectedItem: MKMapItem?
    @State private var showAlert = false
    @State private var searchTask: Task<Void, Never>?
    @State private var region: MKCoordinateRegion
    /// Bumped to move the map to `region`, so choosing the same city again brings the map back to it.
    @State private var regionMoves = 0

    /// When set, tapping a city calls this instead of setting homeLocation.
    private let onSelectCity: ((Location) -> Void)?
    private var choosesHome: Bool { onSelectCity == nil }

    private static let kaabaCoordinate = CLLocationCoordinate2D(latitude: 21.422445, longitude: 39.826388)
    /// Closer than this the phone is at home: the distance would be GPS noise, and one pin would cover the other.
    private static let atHomeRadius: CLLocationDistance = 1_000

    init(choosingPrayerTimes: Bool, onSelectCity: ((Location) -> Void)? = nil) {
        self.onSelectCity = onSelectCity

        let settings = Settings.shared
        if let home = settings.homeLocation, Self.isOnGlobe(home) {
            _region = State(initialValue: onSelectCity == nil ? Self.homeRegion(home.coordinate) : Self.cityRegion(home.coordinate))
        } else if let current = settings.currentLocation, Self.isOnGlobe(current) {
            _region = State(initialValue: Self.cityRegion(current.coordinate))
        } else {
            _region = State(initialValue: Self.cityRegion(Self.kaabaCoordinate))
        }
    }

    private var scheme: ColorScheme {
        settings.colorScheme ?? systemScheme
    }

    private var accent: Color { settings.accentColor.color }

    // MARK: Places

    /// The old "no fix yet" location is (1000, 1000), and MKMapView throws on a point off the globe.
    private static func isOnGlobe(_ location: Location) -> Bool {
        CLLocationCoordinate2DIsValid(location.coordinate)
    }

    /// A city and its surroundings.
    private static func cityRegion(_ center: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2))
    }

    /// Home with the whole traveling line around it. Before iOS 17 the map draws no line, so it stays on the city.
    private static func homeRegion(_ center: CLLocationCoordinate2D) -> MKCoordinateRegion {
        guard #available(iOS 17.0, *) else { return cityRegion(center) }
        let across = Settings.travelThresholdM * 2.35
        return MKCoordinateRegion(center: center, latitudinalMeters: across, longitudinalMeters: across)
    }

    private var current: Location? {
        live.currentLocation.flatMap { Self.isOnGlobe($0) ? $0 : nil }
    }

    /// Meters between here and home, once both are known.
    private var metersFromHome: CLLocationDistance? {
        guard let current, let home = settings.homeLocation else { return nil }
        return CLLocation(latitude: current.latitude, longitude: current.longitude)
            .distance(from: CLLocation(latitude: home.latitude, longitude: home.longitude))
    }

    private var isAtHome: Bool { (metersFromHome ?? .infinity) < Self.atHomeRadius }

    private var markers: [MarkerItem] {
        var items: [MarkerItem] = []
        if let current, !(choosesHome && isAtHome) {
            items.append(MarkerItem(id: "current", title: String(localized: "Your location"),
                                    coordinate: current.coordinate, tint: .blue, systemImage: "location.fill"))
        }
        if let selectedItem {
            items.append(MarkerItem(id: "selected", title: primaryLocationName(for: selectedItem),
                                    coordinate: selectedItem.placemark.coordinate, tint: accent, systemImage: "mappin"))
        } else if let home = settings.homeLocation, Self.isOnGlobe(home), choosesHome || !isAtHome {
            items.append(MarkerItem(id: "home", title: String(localized: "Your home city"),
                                    coordinate: home.coordinate, tint: accent, systemImage: "house.fill"))
        }
        return items
    }

    // MARK: Body

    var body: some View {
        SheetNavigationContainer {
            page
                .navigationTitle(choosesHome ? "Set Home City" : "Choose City")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            settings.hapticFeedback()
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.body.weight(.semibold))
                        }
                        .tint(accent)
                        .accessibilityLabel("Close")
                    }
                }
                .questionDialog("Location Access Denied", isPresented: $showAlert, titleVisibility: .visible) {
                    Button("Open Settings") { settings.hapticFeedback(); openSettings() }
                    Button("Never Ask Again", role: .destructive) { settings.hapticFeedback(); settings.locationNeverAskAgain = true }
                    Button("Ignore") { settings.hapticFeedback() }
                } message: {
                    Text("Please enable location services to accurately determine prayer times.")
                }
                .onChange(of: searchText) { newText in
                    scheduleSearch(for: newText)
                }
                .preferredColorScheme(scheme)
        }
        .accentColor(accent)
        .tint(accent)
    }

    @ViewBuilder
    private var page: some View {
        if #available(iOS 17.0, *) {
            // The map runs on behind the card, and keeps the city above it. A plain inset, not
            // `adaptiveSafeArea`, which ends a sheet's page above its bar: that left a black strip here.
            CityMap(region: region, moves: regionMoves, markers: markers,
                    travelLine: choosesHome ? settings.homeLocation?.coordinate : nil, accent: accent)
                .overlay(alignment: .top) { searchControls }
                .safeAreaInset(edge: .bottom, spacing: 0) { visibleCard }
        } else {
            // This older Map draws no tiles at all when it runs under a bar in a sheet, so it ends above the card.
            Map(coordinateRegion: $region, annotationItems: markers) { marker in
                MapAnnotation(coordinate: marker.coordinate) {
                    AnimatedMarkerBubble(marker: marker)
                }
            }
            .edgesIgnoringSafeArea(.all)
            .overlay(alignment: .top) { searchControls }
            .adaptiveSafeArea(edge: .bottom, groundsBar: false) { visibleCard }
        }
    }

    /// Out of the way while a city is being looked for: the keyboard carried it up over the matches.
    @ViewBuilder
    private var visibleCard: some View {
        if !isSearching, searchText.isEmpty { card }
    }

    // MARK: Search

    private var searchControls: some View {
        VStack(spacing: 8) {
            SearchBar(text: $searchText, placeholder: String(localized: "Search a city or address"),
                      onFocusChanged: { focused in
                          withAnimation(.easeInOut(duration: 0.2)) { isSearching = focused }
                      })

            if !searchText.isEmpty {
                if !cityItems.isEmpty {
                    matches
                } else if answeredText == searchText {
                    EmptyStateView(couldNotAsk ? String(localized: "No connection. Try again when you are online.")
                                               : String(localized: "No matches found"),
                                   symbol: couldNotAsk ? "wifi.slash" : "magnifyingglass")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .mapPanel()
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, 4)
    }

    private var matches: some View {
        UpToHeight(maxHeight: 340) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(cityItems.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Divider().padding(.leading, 52) }
                        SearchResultRow(primaryTitle: primaryLocationName(for: item),
                                        secondaryTitle: secondaryLocationName(for: item),
                                        isHome: isHome(item), searchQuery: searchText) { select(item) }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .mapPanel()
    }

    // MARK: Card

    private var card: some View {
        Group {
            if choosesHome {
                homeCard
            } else if let selectedItem {
                pickedCityCard(selectedItem)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var homeCard: some View {
        MapCard {
            if let home = settings.homeLocation {
                MapCardRow(systemImage: "house.fill", title: home.displayCity,
                           caption: isAtHome ? String(localized: "Your home city. You are here now.") : String(localized: "Your home city"),
                           isHeading: true)
            } else {
                MapCardRow(systemImage: "house.fill", title: String(localized: "No home city yet"),
                           caption: String(localized: "Traveling Mode measures how far you are from your home city. Set it to the place you live."),
                           isHeading: true)
            }

            // The one-tap answer whenever the phone knows where it is, before a home has been chosen too.
            if let current, !isAtHome {
                Divider()
                Button(action: useCurrentLocation) {
                    MapCardRow(systemImage: "location.fill", title: String(localized: "Use Current Location"),
                               caption: currentCaption(current))
                }
                .buttonStyle(.plain)
            }

            if settings.homeLocation != nil {
                Divider()
                Label {
                    Text(String(localized: "Past 48 mi (77 km) from home, you are traveling.").localizedDigits)
                        .foregroundColor(.secondaryOnGlass)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "circle.dashed").foregroundColor(accent)
                }
                .font(.caption)
            }
        }
    }

    /// "Princeton, NJ · 45 mi from home"
    private func currentCaption(_ current: Location) -> String {
        guard let metersFromHome else { return current.displayCity }
        let distance = TravelingModeBanner.distanceText(metersFromHome)
        return current.displayCity + " · " + String(localized: "\(distance) from home")
    }

    private func pickedCityCard(_ item: MKMapItem) -> some View {
        let city = primaryLocationName(for: item)
        return MapCard {
            MapCardRow(systemImage: "mappin", title: city, caption: secondaryLocationName(for: item), isHeading: true)
            Button {
                settings.hapticFeedback()
                onSelectCity?(location(of: item))
            } label: {
                Text("Select \(city)")
                    .font(.headline)
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.16)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Actions

    private func useCurrentLocation() {
        settings.hapticFeedback()
        guard let current else { return }

        withAnimation {
            settings.homeLocation = Location(city: current.city, latitude: current.latitude, longitude: current.longitude)
            move(to: Self.homeRegion(current.coordinate))
        }

        settings.fetchPrayerTimes {
            if !settings.locationNeverAskAgain && settings.showLocationAlert {
                showAlert = true
                // Asked for the current location and got "access denied": no review prompt on
                // its heels (AppReview.swift).
                AppReviewManager.shared.noteSetback(.minor)
            }
        }
    }

    private func select(_ item: MKMapItem) {
        settings.hapticFeedback()
        endEditing()

        withAnimation {
            searchText = ""
            isSearching = false
            if choosesHome {
                settings.homeLocation = location(of: item)
                move(to: Self.homeRegion(item.placemark.coordinate))
            } else {
                selectedItem = item
                move(to: Self.cityRegion(item.placemark.coordinate))
            }
        }

        // A new home is a new distance from it, which is what Traveling Mode goes by.
        if choosesHome { settings.fetchPrayerTimes() }
    }

    private func move(to newRegion: MKCoordinateRegion) {
        guard CLLocationCoordinate2DIsValid(newRegion.center) else { return }
        region = newRegion
        regionMoves += 1
    }

    // MARK: Names

    /// The state or province, unless it only repeats the city ("Cairo, Cairo").
    private func region(of item: MKMapItem) -> String? {
        let area = item.placemark.administrativeArea
        return area == (item.placemark.locality ?? item.placemark.name) ? nil : area
    }

    /// "Irvine, CA", as every saved place in the app is named.
    private func location(of item: MKMapItem) -> Location {
        let city = item.placemark.locality ?? item.placemark.name ?? "Unknown"
        return Location(city: [city, region(of: item) ?? ""].filter { !$0.isEmpty }.joined(separator: ", "),
                        latitude: item.placemark.coordinate.latitude,
                        longitude: item.placemark.coordinate.longitude)
    }

    private func formattedName(for item: MKMapItem) -> String {
        let city = item.placemark.locality ?? item.placemark.name ?? ""
        let state = item.placemark.administrativeArea ?? ""
        let name = state.isEmpty ? city : "\(city), \(state)"
        return name + ", " + (item.placemark.country ?? "")
    }

    private func primaryLocationName(for item: MKMapItem) -> String {
        item.placemark.locality ?? item.placemark.name ?? String(localized: "Unknown")
    }

    private func secondaryLocationName(for item: MKMapItem) -> String {
        let parts = [region(of: item) ?? "", item.placemark.country ?? ""].filter { !$0.isEmpty }
        return (parts.isEmpty ? formattedName(for: item) : parts.joined(separator: ", ")).cityDisplay
    }

    private func isHome(_ item: MKMapItem) -> Bool {
        guard let home = settings.homeLocation else { return false }
        let coordinate = item.placemark.coordinate
        return abs(coordinate.latitude - home.latitude) < 0.0001 && abs(coordinate.longitude - home.longitude) < 0.0001
    }

    private func search(for text: String) async {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            await MainActor.run { cityItems = []; answeredText = "" }
            return
        }

        // "Nothing by that name" is an answer; any other failure (no connection above all) is not one.
        func ask(_ types: MKLocalSearch.ResultType) async -> (items: [MKMapItem], answered: Bool) {
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = query
            req.resultTypes = types
            do {
                return (try await MKLocalSearch(request: req).start().mapItems, true)
            } catch let error as MKError where error.code == .placemarkNotFound {
                return ([], true)
            } catch {
                return ([], false)
            }
        }

        // Run address + point-of-interest searches in parallel for better city coverage
        async let addressSearch = ask(.address)
        async let poiSearch = ask(.pointOfInterest)

        let (address, poi) = await (addressSearch, poiSearch)
        let addressItems = address.items, poiItems = poi.items
        let unanswered = !address.answered && !poi.answered

        // Merge: prefer items that have a locality (city) set, deduplicate by name
        let combined = (addressItems + poiItems)
            .sorted { a, b in
                let aHasCity = a.placemark.locality != nil
                let bHasCity = b.placemark.locality != nil
                if aHasCity != bHasCity { return aHasCity }
                return false
            }

        var seen = Set<String>()
        let uniqueItems = combined.filter {
            let key = formattedName(for: $0)
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }

        await MainActor.run {
            // An answer to words typed over since would replace the newer one.
            guard !Task.isCancelled else { return }
            cityItems = Array(uniqueItems.prefix(10))
            answeredText = text
            couldNotAsk = unanswered
        }
    }

    private func scheduleSearch(for text: String) {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            await search(for: text)
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

private struct MarkerItem: Identifiable {
    let id: String
    let title: String
    let coordinate: CLLocationCoordinate2D
    let tint: Color
    let systemImage: String
}

private struct AnimatedMarkerBubble: View {
    let marker: MarkerItem

    @State private var isVisible = false

    var body: some View {
        Image(systemName: marker.systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 34, height: 34)
            .background(Circle().fill(marker.tint))
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
            .scaleEffect(isVisible ? 1 : 0.72)
            .opacity(isVisible ? 1 : 0)
            .accessibilityElement()
            .accessibilityLabel(Text(marker.title))
            .onAppear {
                // Built inside the Map's own update, where a state write is "Modifying state during view
                // update" (`MasjidView`'s marker, same reason).
                DispatchQueue.main.async {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) { isVisible = true }
                }
            }
    }
}

/// iOS 17+: the camera-position Map, which can draw the traveling line. It moves when it is told to
/// (`moves`) and leaves the camera to the reader's fingers otherwise.
@available(iOS 17.0, *)
private struct CityMap: View {
    let region: MKCoordinateRegion
    let moves: Int
    let markers: [MarkerItem]
    /// The middle of the 48 mile line, on Set Home City.
    let travelLine: CLLocationCoordinate2D?
    let accent: Color

    @State private var position: MapCameraPosition

    init(region: MKCoordinateRegion, moves: Int, markers: [MarkerItem], travelLine: CLLocationCoordinate2D?, accent: Color) {
        self.region = region
        self.moves = moves
        self.markers = markers
        self.travelLine = travelLine
        self.accent = accent
        _position = State(initialValue: .region(region))
    }

    var body: some View {
        Map(position: $position) {
            if let travelLine, CLLocationCoordinate2DIsValid(travelLine) {
                MapCircle(center: travelLine, radius: Settings.travelThresholdM)
                    .foregroundStyle(accent.opacity(0.1))
                    .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 6]))
            }
            ForEach(markers) { marker in
                Annotation(marker.title, coordinate: marker.coordinate, anchor: .center) {
                    AnimatedMarkerBubble(marker: marker)
                }
                .annotationTitles(.hidden)
            }
        }
        // The map's own points of interest step back, so the city reads as its subject.
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .onChange(of: moves) {
            withAnimation(.easeInOut(duration: 0.35)) { position = .region(region) }
        }
    }
}

/// As tall as its one view, up to `maxHeight`: a ScrollView alone takes all the height it is offered.
private struct UpToHeight: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let ideal = view.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? ideal.width, height: min(ideal.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct SearchResultRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let primaryTitle: String
    let secondaryTitle: String
    let isHome: Bool
    let searchQuery: String
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: isHome ? "house.fill" : "mappin.and.ellipse")
                    .font(.body)
                    .foregroundColor(settings.accentColor.color)
                    .frame(width: 24)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HighlightedSnippet(source: primaryTitle, term: searchQuery, font: .body.weight(.semibold),
                                       accent: settings.accentColor.color, fg: .primary)
                    HighlightedSnippet(source: secondaryTitle, term: searchQuery, font: .caption,
                                       accent: settings.accentColor.color, fg: .secondaryOnGlass)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The one card at the foot of the map.
private struct MapCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(16)
            .mapPanel()
    }
}

private extension View {
    /// The ground of the matches and of the card. A material and not Liquid Glass: over the middle of a city the
    /// glass let the streets and their names through, across the words on it.
    func mapPanel() -> some View {
        let shape = RoundedRectangle(cornerRadius: GlassCorner.rectangle, style: .continuous)
        return background(.regularMaterial, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
    }
}

/// A row of the card: a symbol in its circle, a name, and a line under it. The heading is the place itself;
/// a row under it is something to tap, in the accent.
private struct MapCardRow: View {
    @Environment(\.appearance) private var appearance
    let systemImage: String
    let title: String
    let caption: String
    var isHeading = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(isHeading ? .title3 : .body)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundColor(appearance.accent)
                .frame(width: 44, height: isHeading ? 44 : 28)
                .background { if isHeading { Circle().fill(appearance.accent.opacity(0.15)) } }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(isHeading ? .title3.weight(.bold) : .body.weight(.semibold))
                    .foregroundColor(isHeading ? .primary : appearance.accent)
                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        MapView(choosingPrayerTimes: false)
    }
}
#endif
