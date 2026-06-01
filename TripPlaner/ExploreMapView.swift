import SwiftUI
import MapKit
import CoreLocation

// MARK: - Location Manager

@MainActor
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = manager.authorizationStatus
        }
    }
}

// MARK: - Discover Map Pin

struct DiscoverMapPin: Identifiable {
    let id: String
    let location: JSONLocation
    let color: Color
    let categoryName: String
    let filterKey: String
    let icon: String

    static func mapToFilter(_ categoryName: String) -> String {
        switch categoryName {
        case "Restaurants", "Local Cuisine", "Other Restaurants", "Pastry": return "Restaurants"
        case "Museums":                  return "Museums"
        case "Theatres":                 return "Theatres"
        case "Monuments":                return "Monuments"
        case "Churches & Monasteries":   return "Churches"
        case "Parks", "Nature":          return "Parks"
        case "Wineries":                 return "Wineries"
        default:                         return "All"
        }
    }

    static func mapToIcon(_ categoryName: String) -> String {
        switch categoryName {
        case "Restaurants", "Local Cuisine", "Other Restaurants": return "fork.knife"
        case "Pastry":                   return "cup.and.saucer.fill"
        case "Museums":                  return "building.columns.fill"
        case "Theatres":                 return "theatermasks.fill"
        case "Monuments":                return "staroflife.fill"
        case "Churches & Monasteries":   return "building.fill"
        case "Parks", "Nature":          return "leaf.fill"
        case "Wineries":                 return "wineglass.fill"
        case "Hotels":                   return "bed.double.fill"
        case "Markets", "Shopping":      return "bag.fill"
        case "Attractions", "Buildings": return "star.fill"
        case "Streets":                  return "road.lanes"
        default:                         return "mappin.fill"
        }
    }
}

// MARK: - Explore Map View

struct ExploreMapView: View {
    @StateObject private var locationManager = LocationManager()
    @State private var selectedPlace: Place?
    @State private var selectedDiscoverPin: DiscoverMapPin?
    @State private var selectedFilter: String = "All"
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 47.0230, longitude: 28.8340),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
    )
    @State private var searchText = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching = false
    @FocusState private var searchFocused: Bool

    private let searchRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 47.0230, longitude: 28.8340),
        span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
    )

    let filters = ["All", "Restaurants", "Museums", "Theatres", "Monuments", "Churches", "Parks", "Wineries"]
    let places = Place.chisinauPlaces

    var discoverPins: [DiscoverMapPin] {
        guard let url = Bundle.main.url(forResource: "discover_data", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(DiscoverData.self, from: data)
        else { return [] }

        var pins: [DiscoverMapPin] = []
        var seen = Set<String>()

        func addPin(_ loc: JSONLocation, catName: String, color: Color) {
            guard let lat = loc.latitude, let lon = loc.longitude else { return }
            guard !seen.contains(loc.id) else { return }
            let _ = (lat, lon)
            seen.insert(loc.id)
            pins.append(DiscoverMapPin(
                id: loc.id,
                location: loc,
                color: color,
                categoryName: catName,
                filterKey: DiscoverMapPin.mapToFilter(catName),
                icon: DiscoverMapPin.mapToIcon(catName)
            ))
        }

        for district in decoded.districts {
            for cat in district.categories {
                for loc in cat.locations {
                    addPin(loc, catName: cat.name, color: cat.swiftColor)
                }
                for sub in cat.subcategories ?? [] {
                    for loc in sub.locations {
                        addPin(loc, catName: sub.name, color: sub.swiftColor)
                    }
                }
            }
        }
        return pins
    }

    var filteredPlaces: [Place] {
        guard selectedFilter != "All" else { return places }
        let map: [String: Place.PlaceType] = [
            "Museums": .museum, "Theatres": .theatre, "Monuments": .monument,
            "Churches": .church, "Parks": .park, "Wineries": .winery,
            "Restaurants": .restaurant
        ]
        guard let type = map[selectedFilter] else { return places }
        return places.filter { $0.type == type }
    }

    var filteredDiscoverPins: [DiscoverMapPin] {
        guard selectedFilter != "All" else { return discoverPins }
        return discoverPins.filter { $0.filterKey == selectedFilter }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $position) {
                    UserAnnotation()
                    ForEach(filteredPlaces) { place in
                        Annotation(place.name, coordinate: CLLocationCoordinate2D(
                            latitude: place.latitude, longitude: place.longitude
                        )) {
                            PlacePin(place: place, isSelected: selectedPlace?.id == place.id)
                                .onTapGesture {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                        selectedPlace = selectedPlace?.id == place.id ? nil : place
                                        selectedDiscoverPin = nil
                                        searchFocused = false
                                    }
                                }
                        }
                    }
                    ForEach(filteredDiscoverPins) { pin in
                        Annotation(pin.location.name, coordinate: CLLocationCoordinate2D(
                            latitude: pin.location.latitude!, longitude: pin.location.longitude!
                        )) {
                            DiscoverPin(pin: pin, isSelected: selectedDiscoverPin?.id == pin.id)
                                .onTapGesture {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                        selectedDiscoverPin = selectedDiscoverPin?.id == pin.id ? nil : pin
                                        selectedPlace = nil
                                        searchFocused = false
                                    }
                                }
                        }
                    }
                }
                .sheet(item: $selectedDiscoverPin) { pin in
                    LocationDetailSheet(location: pin.location, color: pin.color)
                }
                .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
                .ignoresSafeArea(edges: .top)
                .onTapGesture {
                    searchFocused = false
                    withAnimation { searchResults = [] }
                }
                .overlay(alignment: .topTrailing) {
                    Button {
                        withAnimation(.easeInOut) {
                            position = .userLocation(fallback: .automatic)
                        }
                    } label: {
                        Image(systemName: "location.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.moldovaBlue)
                            .frame(width: 42, height: 42)
                            .background(.regularMaterial)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                    }
                    .padding(.top, 60)
                    .padding(.trailing, 16)
                }

                // Search bar + results anchored to top
                VStack(spacing: 0) {
                    searchBar
                        .padding(.horizontal, 16)
                        .padding(.top, 60)

                    if !searchResults.isEmpty && searchFocused {
                        searchResultsList
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                    }

                    Spacer()
                }

                // Filter + detail card at bottom
                VStack(spacing: 0) {
                    filterBar
                        .padding(.bottom, 8)

                    if let place = selectedPlace {
                        PlaceDetailCard(place: place) {
                            withAnimation(.spring()) { selectedPlace = nil }
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.bottom, 4)
                    }
                }
                .padding(.bottom, 50)
            }
            .navigationTitle("Explore Moldova")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                locationManager.requestPermission()
            }
            .onChange(of: locationManager.authorizationStatus) { _, status in
                if status == .authorizedWhenInUse || status == .authorizedAlways {
                    withAnimation(.easeInOut) {
                        position = .userLocation(fallback: .automatic)
                    }
                }
            }
            .onChange(of: searchText) { _, query in
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    searchResults = []
                } else {
                    performSearch(query: query)
                }
            }
        }
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: isSearching ? "circle.dotted" : "magnifyingglass")
                .foregroundStyle(Color.moldovaBlue)
                .font(.system(size: 15, weight: .semibold))

            TextField("Search places...", text: $searchText)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { performSearch(query: searchText) }

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchResults = []
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 3)
    }

    // MARK: - Search Results

    private var searchResultsList: some View {
        VStack(spacing: 0) {
            ForEach(searchResults.prefix(5), id: \.self) { item in
                Button {
                    select(item)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Color.moldovaBlue)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name ?? "Unknown")
                                .font(.subheadline.bold())
                                .foregroundStyle(.primary)
                            if let subtitle = item.placemark.title {
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)

                if item != searchResults.prefix(5).last {
                    Divider().padding(.leading, 46)
                }
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 3)
    }

    // MARK: - Helpers

    private func performSearch(query: String) {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = searchRegion

        isSearching = true
        Task {
            let search = MKLocalSearch(request: request)
            let response = try? await search.start()
            await MainActor.run {
                searchResults = response?.mapItems ?? []
                isSearching = false
            }
        }
    }

    private func select(_ item: MKMapItem) {
        let coord = item.placemark.coordinate
        withAnimation(.easeInOut) {
            position = .region(MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            ))
        }
        searchText = item.name ?? ""
        searchResults = []
        searchFocused = false
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters, id: \.self) { filter in
                    Button {
                        withAnimation(.spring(response: 0.3)) {
                            selectedFilter = filter
                            selectedPlace = nil
                        }
                    } label: {
                        Text(filter)
                            .font(.subheadline.bold())
                            .foregroundStyle(selectedFilter == filter ? .white : .primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background {
                                if selectedFilter == filter {
                                    Capsule().fill(Color.moldovaBlue)
                                } else {
                                    Capsule().fill(.ultraThinMaterial)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Place Pin

struct PlacePin: View {
    let place: Place
    let isSelected: Bool

    var color: Color {
        switch place.type {
        case .museum:      return .moldovaBlue
        case .theatre:     return .moldovaPink
        case .monument:    return .moldovaGreen
        case .church:      return Color.orange
        case .park:        return Color.green
        case .winery:      return Color.purple
        case .restaurant:  return Color.red
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: isSelected ? 46 : 36, height: isSelected ? 46 : 36)
                    .shadow(color: color.opacity(0.45), radius: isSelected ? 8 : 4)
                Image(systemName: place.type.icon)
                    .font(.system(size: isSelected ? 18 : 14, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(isSelected ? 1.1 : 1.0)
            .animation(.spring(response: 0.3), value: isSelected)

            if isSelected {
                Text(place.name)
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .fixedSize()
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }
}

// MARK: - Discover Pin

struct DiscoverPin: View {
    let pin: DiscoverMapPin
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(pin.color)
                    .frame(width: isSelected ? 46 : 32, height: isSelected ? 46 : 32)
                    .shadow(color: pin.color.opacity(0.45), radius: isSelected ? 8 : 4)
                Image(systemName: pin.icon)
                    .font(.system(size: isSelected ? 16 : 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(isSelected ? 1.1 : 1.0)
            .animation(.spring(response: 0.3), value: isSelected)

            if isSelected {
                Text(pin.location.name)
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .fixedSize()
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }
}

// MARK: - Place Detail Card

struct PlaceDetailCard: View {
    let place: Place
    let onDismiss: () -> Void

    var color: Color {
        switch place.type {
        case .museum:      return .moldovaBlue
        case .theatre:     return .moldovaPink
        case .monument:    return .moldovaGreen
        case .church:      return Color.orange
        case .park:        return Color.green
        case .winery:      return Color.purple
        case .restaurant:  return Color.red
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(color.opacity(0.18))
                    .frame(width: 56, height: 56)
                Image(systemName: place.type.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(place.name)
                    .font(.headline)
                Text(place.type.rawValue)
                    .font(.caption.bold())
                    .foregroundStyle(color)
                Text(place.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 20, y: 8)
        .padding(.horizontal)
    }
}

#Preview {
    ExploreMapView()
}
