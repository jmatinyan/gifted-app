import CoreLocation
import MapKit
import SwiftUI

/// A map of shops near the user, searched by a gift's search words or a quick category.
struct NearbyView: View {
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL
    @Environment(\.isActiveTab) private var isActiveTab

    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var region: MKCoordinateRegion?
    @State private var results: [MKMapItem] = []
    @State private var selection: MKMapItem?
    @State private var searching = false
    @State private var message: String?
    @State private var locator = Locator()

    private var query: String { router.nearbyQuery ?? GiftOptions.nearbyCategories[0] }

    /// The search words as shown, in Russian for the shop kinds when the app is in Russian.
    private var shownQuery: String {
        let word = Words.show(query)
        return word == query ? query.capitalized : word
    }

    var body: some View {
        Map(position: $position, selection: $selection) {
            UserAnnotation()
            ForEach(results, id: \.self) { item in
                Marker(item: item)
                    .tint(Palette.deepPink)
                    .tag(item)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            region = context.region
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let selection {
                StoreCard(item: selection, distance: distance(to: selection), openURL: openURL) {
                    self.selection = nil
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: selection)
        .task(id: query) { await search() }
        // Location only runs while the map is on show, so it doesn't wear the phone down.
        .onChange(of: isActiveTab, initial: true) { _, active in
            if active { locator.start() } else { locator.stop() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                Text(shownQuery)
                    .font(.giftedMono(14, weight: .medium))
                    .lineLimit(1)
                Spacer()
                if searching {
                    ProgressView().controlSize(.small)
                } else if !results.isEmpty {
                    Text(L("\(results.count) nearby", "Рядом: \(results.count)"))
                        .font(.giftedMono(12))
                        .foregroundStyle(Palette.ink)
                }
            }
            .foregroundStyle(Palette.espresso)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(GiftOptions.nearbyCategories, id: \.self) { category in
                        TicketPill(label: Words.show(category), isOn: query.caseInsensitiveCompare(category) == .orderedSame) {
                            router.nearbyQuery = category
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 1)
            }
            .padding(.horizontal, -16)

            if let message {
                Text(message)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.espresso)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Palette.kraft.opacity(0.94))
    }

    private func search() async {
        searching = true
        message = nil
        defer { searching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .pointOfInterest
        if let region {
            request.region = region
        } else if let here = locator.location?.coordinate {
            request.region = MKCoordinateRegion(center: here, latitudinalMeters: 6000, longitudinalMeters: 6000)
        }

        do {
            let response = try await MKLocalSearch(request: request).start()
            results = response.mapItems
            selection = nil
            if !results.isEmpty {
                withAnimation { position = .automatic }
            }
        } catch {
            results = []
            message = L("No shops turned up for \(query.lowercased()). Try another kind of shop.", "Ничего не нашлось по запросу «\(shownQuery.lowercased())». Попробуйте другой тип магазина.")
        }
    }

    private func distance(to item: MKMapItem) -> CLLocationDistance? {
        guard let here = locator.location, let there = item.placemark.location else { return nil }
        return here.distance(from: there)
    }
}

/// The card for the shop that's selected on the map.
private struct StoreCard: View {
    var item: MKMapItem
    var distance: CLLocationDistance?
    var openURL: OpenURLAction
    var close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name ?? L("Shop", "Магазин"))
                        .font(.giftedDisplay(19))
                        .foregroundStyle(Palette.espresso)
                    Text(subtitle)
                        .font(.giftedMono(12))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)
                }
                Spacer()
                CloseButton(action: close)
                    .padding(.top, -8)
                    .padding(.trailing, -8)
            }
            HStack(spacing: 10) {
                Button {
                    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
                } label: {
                    Label(L("Directions", "Маршрут"), systemImage: "arrow.triangle.turn.up.right.diamond")
                }
                .buttonStyle(.giftedPrimary)

                if let phone = item.phoneNumber, let url = URL(string: "tel:" + phone.filter { "0123456789+".contains($0) }) {
                    Button {
                        openURL(url)
                    } label: {
                        Label(L("Call", "Позвонить"), systemImage: "phone")
                    }
                    .buttonStyle(.giftedSecondary)
                }
            }
        }
        .padding(16)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.twine, lineWidth: 1))
        .shadow(color: Palette.espresso.opacity(0.12), radius: 10, y: 4)
    }

    private var subtitle: String {
        var parts: [String] = []
        if let distance {
            let miles = Measurement(value: distance, unit: UnitLength.meters).converted(to: .miles)
            parts.append(miles.formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(1)))))
        }
        if let street = item.placemark.thoroughfare {
            parts.append([item.placemark.subThoroughfare, street].compactMap { $0 }.joined(separator: " "))
        }
        return parts.isEmpty ? L("Nearby", "Рядом") : parts.joined(separator: " · ")
    }
}

/// Asks for location while the app is open and keeps the last fix.
@Observable
final class Locator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @ObservationIgnored private var wanted = false
    private(set) var location: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        // Only updates after you move about 50 meters, not every second.
        manager.distanceFilter = 50
    }

    func start() {
        wanted = true
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
    }

    func stop() {
        wanted = false
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard wanted else { return }
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
