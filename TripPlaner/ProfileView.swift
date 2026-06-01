import SwiftUI
import MapKit
import CoreLocation

struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var auth: SupabaseManager
    @State private var selectedFilter: TripFilter = .all
    @State private var showSettings = false
    @State private var showNewTrip = false
    @State private var currentTrip: Trip? = nil
    @State private var editingStopIndex: Int? = nil
    @State private var editingStopText: String = ""

    enum TripFilter: String, CaseIterable {
        case all       = "All trips"
        case planned   = "Planned"
        case completed = "Completed"
    }

    private var displayName: String {
        if let name = auth.session?.user.userMetadata["full_name"],
           case .string(let str) = name, !str.isEmpty {
            return str
        }
        return auth.session?.user.email ?? "Traveler"
    }

    private var initials: String {
        let words = displayName.split(separator: " ")
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(displayName.prefix(2)).uppercased()
    }

    private var safeAreaTopInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.safeAreaInsets.top ?? 44
    }

    var filteredTrips: [Trip] {
        switch selectedFilter {
        case .all:       return appState.trips
        case .planned:   return appState.trips.filter { $0.status == .planned }
        case .completed: return appState.trips.filter { $0.status == .completed }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea(edges: .top)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 20) {
                        topHeader
                            .id("top")
                        statsCard
                        currentTripSection
                        filterTabs
                        tripsList(proxy: proxy)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 100)
                }
            }

            // Floating new trip button
            Button { showNewTrip = true } label: {
                Label("New trip", systemImage: "plus")
                    .font(.headline.bold())
                    .foregroundStyle(.black)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 16)
                    .background(Color.moldovaGreen)
                    .clipShape(Capsule())
                    .shadow(color: Color.moldovaGreen.opacity(0.5), radius: 12, y: 6)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 20)
            .sheet(isPresented: $showNewTrip) {
                NewTripView { newTrip in
                    if let userId = auth.session?.user.id.uuidString {
                        appState.addTrip(newTrip, userId: userId)
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            Color(.systemBackground)
                .frame(height: safeAreaTopInset)
                .ignoresSafeArea(edges: .top)
        }
        .onTapGesture {
            if editingStopIndex != nil { commitEdit() }
        }
        .onAppear {
            if currentTrip == nil { currentTrip = appState.trips.first }
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.moldovaGreen, .moldovaBlue],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 50, height: 50)
                        .shadow(color: .moldovaBlue.opacity(0.3), radius: 8, y: 3)
                    Text(initials)
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Welcome back")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(displayName)
                        .font(.title3.bold())
                }
            }

            Spacer()

            HStack(spacing: 10) {
                Button { showSettings = true } label: {
                    Image(systemName: "gear")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 42, height: 42)
                        .background(Color(.systemBackground))
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                iconButton("bell", badge: true)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView().environmentObject(appState)
            }
        }
    }

    private func iconButton(_ name: String, badge: Bool = false) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: name)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 42, height: 42)
                .background(Color(.systemBackground))
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            if badge {
                Circle()
                    .fill(.red)
                    .frame(width: 9, height: 9)
                    .offset(x: 1, y: 1)
            }
        }
    }

    // MARK: - Stats Card

    private var totalTrips: Int { appState.trips.count }
    private var visitedPlaces: Int {
        appState.trips
            .filter { $0.status == .completed }
            .flatMap { $0.destinations }
            .count
    }

    /// Maps location name → filter key by scanning discover_data.json
    private var locationCategoryMap: [String: String] {
        guard let url = Bundle.main.url(forResource: "discover_data", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(DiscoverData.self, from: data)
        else { return [:] }

        var map: [String: String] = [:]
        for district in decoded.districts {
            for cat in district.categories {
                for loc in cat.locations {
                    map[loc.name] = DiscoverMapPin.mapToFilter(cat.name)
                }
                for sub in cat.subcategories ?? [] {
                    for loc in sub.locations {
                        map[loc.name] = DiscoverMapPin.mapToFilter(sub.name)
                    }
                }
            }
        }
        return map
    }

    private func destinationCount(forFilter filter: String) -> Int {
        let catMap = locationCategoryMap
        return appState.trips
            .flatMap { $0.destinations }
            .filter { dest in
                let display = dest.components(separatedBy: "|||").first ?? dest
                let name = display.components(separatedBy: " – ").first ?? display
                return catMap[name] == filter
            }
            .count
    }

    private var statsCard: some View {
        let wineCount       = destinationCount(forFilter: "Wineries")
        let museumCount     = destinationCount(forFilter: "Museums")
        let churchCount     = destinationCount(forFilter: "Churches")
        let restaurantCount = destinationCount(forFilter: "Restaurants")
        let parkCount       = destinationCount(forFilter: "Parks")
        let theatreCount    = destinationCount(forFilter: "Theatres")
        let total           = wineCount + museumCount + churchCount + restaurantCount + parkCount + theatreCount

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("My Trips")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Spacer()
            }

            HStack(spacing: 40) {
                bigStat(value: "\(totalTrips)", unit: "trips",  label: "Total")
                bigStat(value: "\(visitedPlaces)", unit: "places", label: "Visited")
            }

            HStack(spacing: 0) {
                categoryBadge(icon: "wineglass.fill",        color: .moldovaPink,                              count: "\(wineCount)")
                categoryBadge(icon: "building.columns.fill", color: .moldovaGreen,                            count: "\(museumCount)")
                categoryBadge(icon: "fork.knife",            color: Color.red.opacity(0.8),                   count: "\(restaurantCount)")
                categoryBadge(icon: "building.fill",         color: .moldovaBlue,                             count: "\(churchCount)")
                categoryBadge(icon: "leaf.fill",             color: Color.green,                              count: "\(parkCount)")
                categoryBadge(icon: "theatermasks.fill",     color: Color(red: 1, green: 0.65, blue: 0.2),    count: "\(theatreCount)")
            }

            HStack(spacing: 6) {
                bar(color: .moldovaPink,                           fill: total > 0 ? Double(wineCount)       / Double(total) : 0)
                bar(color: .moldovaGreen,                          fill: total > 0 ? Double(museumCount)     / Double(total) : 0)
                bar(color: Color.red.opacity(0.8),                 fill: total > 0 ? Double(restaurantCount) / Double(total) : 0)
                bar(color: .moldovaBlue,                           fill: total > 0 ? Double(churchCount)     / Double(total) : 0)
                bar(color: Color.green,                            fill: total > 0 ? Double(parkCount)       / Double(total) : 0)
                bar(color: Color(red: 1, green: 0.65, blue: 0.2), fill: total > 0 ? Double(theatreCount)    / Double(total) : 0)
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.42, green: 0.50, blue: 0.94),
                    Color(red: 0.76, green: 0.55, blue: 0.91)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: Color(red: 0.42, green: 0.50, blue: 0.94).opacity(0.35), radius: 16, y: 6)
    }

    private func bigStat(value: String, unit: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(unit)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    private func categoryBadge(icon: String, color: Color, count: String) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.25))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
            }
            Text(count)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private func bar(color: Color, fill: Double) -> some View {
        Capsule()
            .fill(.white.opacity(0.2))
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule().fill(color).frame(width: geo.size.width * fill)
                }
            }
            .frame(height: 5)
    }

    // MARK: - Current Trip Section

    private var currentTripSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current trip")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let trip = currentTrip {
                        Text(trip.name)
                            .font(.title2.bold())
                            .lineLimit(2)
                    } else {
                        Text("No trip selected")
                            .font(.title2.bold())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    if let trip = currentTrip, !trip.destinations.isEmpty {
                        openMapsRoute(for: trip.destinations)
                    }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(currentTrip != nil ? Color.primary : Color.secondary)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(currentTrip == nil)
            }

            if let trip = currentTrip, !trip.destinations.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(Array(trip.destinations.enumerated()), id: \.offset) { index, dest in
                        destinationCard(name: dest, index: index + 1, isEditing: editingStopIndex == index)
                            .onTapGesture {
                                editingStopIndex = index
                                editingStopText = dest
                            }
                    }
                }
            }
        }
    }

    private func destinationCard(name: String, index: Int, isEditing: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Stop \(index)")
                .font(.caption.bold())
                .foregroundStyle(Color.moldovaBlue)

            if isEditing {
                TextField("Destination", text: $editingStopText)
                    .font(.subheadline.bold())
                    .submitLabel(.done)
                    .onSubmit { commitEdit() }
                    .onAppear { }
            } else {
                let display = name.components(separatedBy: "|||").first ?? name
                let parts = display.components(separatedBy: " – ")
                Text(parts.first ?? display)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)
            let display = name.components(separatedBy: "|||").first ?? name
            let parts = display.components(separatedBy: " – ")
            Text(parts.count > 1 ? parts[1] : "Moldova")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(isEditing ? Color.moldovaBlue : Color.clear, lineWidth: 2)
        )
        .shadow(color: isEditing ? Color.moldovaBlue.opacity(0.2) : .black.opacity(0.06), radius: 8, y: 3)
    }

    private func commitEdit() {
        let trimmed = editingStopText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = editingStopIndex,
              !trimmed.isEmpty,
              let tripIndex = appState.trips.firstIndex(where: { $0.id == currentTrip?.id }),
              let userId = auth.session?.user.id.uuidString else {
            editingStopIndex = nil
            return
        }
        var updated = appState.trips[tripIndex]
        updated.destinations[index] = trimmed
        appState.updateTrip(updated, userId: userId)
        currentTrip = updated
        editingStopIndex = nil
    }

    private func openMapsRoute(for destinations: [String]) {
        Task {
            let geocoder = CLGeocoder()
            var mapItems: [MKMapItem] = []

            for destination in destinations {
                let segments = destination.components(separatedBy: "|||")
                let display = segments.first ?? destination
                let nameParts = display.components(separatedBy: " – ")
                let displayName = nameParts.first ?? display

                // Use coordinates directly if available
                if segments.count > 1 {
                    let coords = segments[1].components(separatedBy: "|")
                    if coords.count == 2,
                       let lat = Double(coords[0]),
                       let lon = Double(coords[1]) {
                        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
                        let item = MKMapItem(placemark: placemark)
                        item.name = displayName
                        mapItems.append(item)
                        continue
                    }
                }

                // Fall back to geocoding the address
                let geocodeQuery = nameParts.count > 1 ? "\(nameParts[1]), Moldova" : "\(display), Moldova"
                if let placemarks = try? await geocoder.geocodeAddressString(geocodeQuery),
                   let placemark = placemarks.first {
                    let item = MKMapItem(placemark: MKPlacemark(placemark: placemark))
                    item.name = displayName
                    mapItems.append(item)
                }
            }

            guard !mapItems.isEmpty else { return }
            MKMapItem.openMaps(
                with: mapItems,
                launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving]
            )
        }
    }

    // MARK: - Filter Tabs

    private var filterTabs: some View {
        HStack(spacing: 2) {
            ForEach(TripFilter.allCases, id: \.self) { filter in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        selectedFilter = filter
                    }
                } label: {
                    Text(filter.rawValue)
                        .font(.subheadline.bold())
                        .foregroundStyle(selectedFilter == filter ? .black : Color.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background {
                            if selectedFilter == filter {
                                Capsule().fill(Color.moldovaGreen)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color(.systemBackground))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }

    // MARK: - Trips List

    private func tripsList(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 12) {
            ForEach(filteredTrips) { trip in
                TripRow(
                    trip: trip,
                    isCurrentTrip: currentTrip?.id == trip.id,
                    onTap: {
                        withAnimation { currentTrip = trip }
                        withAnimation(.easeInOut(duration: 0.4)) {
                            proxy.scrollTo("top", anchor: .top)
                        }
                    },
                    onToggleStatus: {
                        guard let index = appState.trips.firstIndex(where: { $0.id == trip.id }),
                              let userId = auth.session?.user.id.uuidString else { return }
                        var updated = appState.trips[index]
                        updated.status = updated.status == .completed ? .planned : .completed
                        withAnimation { appState.updateTrip(updated, userId: userId) }
                    },
                    onDelete: {
                        withAnimation {
                            if currentTrip?.id == trip.id { currentTrip = nil }
                            appState.deleteTrip(trip)
                        }
                    }
                )
            }
            if filteredTrips.isEmpty {
                Text("No trips here yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            }
        }
    }

}

// MARK: - Trip Row

struct TripRow: View {
    let trip: Trip
    var isCurrentTrip: Bool = false
    let onTap: () -> Void
    let onToggleStatus: () -> Void
    let onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var showDeleteConfirm = false

    private let swipeThreshold: CGFloat = 80

    private var statusLabel: String {
        switch trip.status {
        case .planned:   return "Planned"
        case .active:    return "In Progress"
        case .completed: return "Completed"
        }
    }

    private var statusColor: Color {
        switch trip.status {
        case .planned:   return Color(red: 0.95, green: 0.65, blue: 0.1)
        case .active:    return Color.moldovaBlue
        case .completed: return Color(red: 0.25, green: 0.72, blue: 0.35)
        }
    }

    private var durationText: String {
        guard let end = trip.endDate else { return "1 day" }
        let days = Calendar.current.dateComponents([.day], from: trip.startDate, to: end).day ?? 0
        return "\(max(days, 1)) day\(days > 1 ? "s" : "")"
    }

    private var destinationFlow: String {
        trip.destinations.prefix(4).map { dest in
            let display = dest.components(separatedBy: "|||").first ?? dest
            return (display.components(separatedBy: " – ").first ?? display)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }.joined(separator: " → ")
    }

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 20)
                .fill(trip.status == .completed ? Color.moldovaBlue : Color.moldovaGreen)
                .overlay(alignment: .leading) {
                    Image(systemName: trip.status == .completed ? "arrow.uturn.left" : "checkmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.leading, 24)
                        .opacity(Double(min(offset / swipeThreshold, 1)))
                }

            HStack(alignment: .top, spacing: 14) {
                // Icon
                Group {
                    if UIImage(named: trip.emoji) != nil {
                        Image(trip.emoji)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(statusColor)
                    }
                }
                .frame(width: 58, height: 58)
                .background(statusColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 6) {
                    // Name + status badge
                    HStack(alignment: .center) {
                        Text(trip.name)
                            .font(.title3.bold())
                            .foregroundStyle(.primary)
                        Spacer()
                        HStack(spacing: 5) {
                            if trip.status == .completed {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                            } else {
                                Circle()
                                    .fill(statusColor)
                                    .frame(width: 7, height: 7)
                            }
                            Text(statusLabel)
                                .font(.caption.bold())
                        }
                        .foregroundStyle(trip.status == .completed ? .white : statusColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(trip.status == .completed ? statusColor : statusColor.opacity(0.15))
                        .clipShape(Capsule())
                    }

                    // Destinations flow
                    if !trip.destinations.isEmpty {
                        Text(destinationFlow)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    // Stats row
                    HStack(spacing: 14) {
                        Label("\(trip.destinations.count) stops", systemImage: "mappin.and.ellipse")
                        Label(durationText, systemImage: "clock")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(isCurrentTrip ? Color.moldovaBlue : Color.clear, lineWidth: 2)
            )
            .shadow(color: isCurrentTrip ? Color.moldovaBlue.opacity(0.2) : .black.opacity(0.06), radius: 10, y: 4)
            .offset(x: offset)
            .onTapGesture { onTap() }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.width > 0 {
                            offset = min(value.translation.width, swipeThreshold + 20)
                        }
                    }
                    .onEnded { value in
                        if value.translation.width >= swipeThreshold { onToggleStatus() }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { offset = 0 }
                    }
            )
            .onLongPressGesture { showDeleteConfirm = true }
        }
        .confirmationDialog("Delete \"\(trip.name)\"?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { onDelete() }
            Button("Cancel", role: .cancel) {}
        }
    }
}

#Preview {
    ProfileView()
}

// MARK: - New Trip View

struct NewTripView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Trip) -> Void

    @State private var name = ""
    @State private var destinationInput = ""
    @State private var destinations: [String] = []
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(86400 * 3)
    @State private var selectedIcon = "restaurant"

    private let icons = ["restaurant", "wine", "museum", "park", "church", "theatre"]

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip details") {
                    TextField("Trip name", text: $name)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(icons, id: \.self) { icon in
                                Image(icon)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 54, height: 54)
                                    .background(selectedIcon == icon
                                        ? Color.moldovaBlue.opacity(0.15)
                                        : Color(.systemFill))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(selectedIcon == icon ? Color.moldovaBlue : Color.clear, lineWidth: 2)
                                    )
                                    .onTapGesture { selectedIcon = icon }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                Section("Destinations") {
                    HStack {
                        TextField("Add a destination", text: $destinationInput)
                            .submitLabel(.done)
                            .onSubmit { addDestination() }
                        Button(action: addDestination) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.moldovaBlue)
                                .font(.title3)
                        }
                        .disabled(destinationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    ForEach(destinations, id: \.self) { dest in
                        HStack {
                            Text(dest)
                            Spacer()
                            Button {
                                destinations.removeAll { $0 == dest }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Dates") {
                    DatePicker("Start date", selection: $startDate, displayedComponents: .date)
                    DatePicker("End date", selection: $endDate, in: startDate..., displayedComponents: .date)
                }
            }
            .navigationTitle("New Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trip = Trip(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            destinations: destinations,
                            startDate: startDate,
                            endDate: endDate,
                            status: .planned,
                            emoji: selectedIcon
                        )
                        onSave(trip)
                        dismiss()
                    }
                    .disabled(!canSave)
                    .bold()
                }
            }
        }
    }

    private func addDestination() {
        let trimmed = destinationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !destinations.contains(trimmed) else { return }
        destinations.append(trimmed)
        destinationInput = ""
    }
}
