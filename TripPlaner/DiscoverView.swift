import SwiftUI

// MARK: - Models

struct DiscoverData: Codable {
    let districts: [JSONDistrict]
    let facts: [JSONFact]
}

struct JSONDistrict: Identifiable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let imageName: String
    let emoji: String?
    let region: String
    let categories: [JSONDistrictCategory]

    var hasContent: Bool { categories.contains { !$0.locations.isEmpty } }
}

struct JSONDistrictCategory: Identifiable, Codable {
    let id: String
    let name: String
    let icon: String
    let color: String
    let locations: [JSONLocation]
    let subcategories: [JSONDistrictCategory]?

    var hasContent: Bool {
        !(subcategories ?? []).isEmpty || !locations.isEmpty
    }

    var totalLocationsCount: Int {
        let direct = locations.count
        let fromSubs = (subcategories ?? []).reduce(0) { $0 + $1.locations.count }
        return direct + fromSubs
    }

    var swiftColor: Color {
        switch color {
        case "purple": return .purple
        case "blue":   return .moldovaBlue
        case "green":  return .moldovaGreen
        case "orange": return .orange
        case "pink":   return .moldovaPink
        case "teal":   return .teal
        case "red":    return .red
        default:       return .gray
        }
    }
}

struct JSONLocation: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let description: String
    let imageName: String
    let website: String
    let latitude: Double?
    let longitude: Double?
    let badge: String?
    let address: String?

    var mapsURL: URL? {
        if let latitude, let longitude {
            let name = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return URL(string: "maps://?ll=\(latitude),\(longitude)&q=\(name)")
        } else if let address, !address.isEmpty {
            let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return URL(string: "maps://?q=\(encoded)")
        }
        return nil
    }
}

struct JSONFact: Identifiable, Codable {
    let id: String
    let emoji: String
    let title: String
    let body: String
}

// MARK: - Store

class DiscoverStore: ObservableObject {
    @Published var districts: [JSONDistrict] = []
    @Published var facts: [JSONFact] = []

    var regionOrder: [String] { ["Municipality", "North", "Center", "South", "ATU"] }

    func districts(for region: String) -> [JSONDistrict] {
        districts.filter { $0.region == region }
    }

    init() { load() }

    private func load() {
        guard
            let url = Bundle.main.url(forResource: "discover_data", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(DiscoverData.self, from: data)
        else { return }
        districts = decoded.districts
        facts = decoded.facts
    }
}

// MARK: - Level 1: Discover View (Districts)

struct DiscoverView: View {
    @StateObject private var store = DiscoverStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    heroBanner

                    ForEach(store.regionOrder, id: \.self) { region in
                        let list = store.districts(for: region)
                        if !list.isEmpty {
                            regionSection(region: region, districts: list)
                        }
                    }

                    factsSection
                        .padding(.horizontal)

                    Spacer(minLength: 90)
                }
                .padding(.top, 8)
            }
            .background(Color.moldovaCream.ignoresSafeArea())
            .navigationTitle("Discover Moldova")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Hero Banner

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 24)
                .fill(LinearGradient(
                    colors: [.orange, .orange.opacity(0.7)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .frame(height: 180)
                .overlay {
                    ZStack {
                        Circle().fill(.white.opacity(0.06)).frame(width: 200).offset(x: 80, y: -30)
                        Circle().fill(.white.opacity(0.04)).frame(width: 140).offset(x: 120, y: 40)
                    }
                }
            VStack(alignment: .leading, spacing: 6) {
                Text("Welcome to Moldova")
                    .font(.caption.bold()).foregroundStyle(.white.opacity(0.85))
                Text("Hidden gem of Europe")
                    .font(.title2.bold()).foregroundStyle(.white)
                Text("Explore all 32 districts")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.75))
            }
            .padding(20)
        }
        .padding(.horizontal)
    }

    // MARK: Region Section

    private func regionSection(region: String, districts: [JSONDistrict]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(region == "ATU" ? "Autonomous Regions" : "\(region) Moldova")
                .font(.headline)
                .padding(.horizontal)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(districts) { district in
                    NavigationLink(destination: DistrictDetailView(district: district)) {
                        DistrictCard(district: district)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
    }

    private func regionIcon(_ region: String) -> String {
        switch region {
        case "Municipality": return "building.2.fill"
        case "North":        return "arrow.up.circle.fill"
        case "Center":       return "scope"
        case "South":        return "arrow.down.circle.fill"
        case "ATU":          return "globe.europe.africa.fill"
        default:             return "mappin.circle.fill"
        }
    }

    // MARK: Facts

    private var factsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Did you know?").font(.headline)
            ForEach(store.facts) { fact in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.moldovaBlue)
                        .frame(width: 36, height: 36)
                        .background(Color.moldovaBlue.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(fact.title).font(.subheadline.bold())
                        Text(fact.body).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}

// MARK: - District Card

struct DistrictCard: View {
    let district: JSONDistrict

    var body: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 14)
                .fill(
                    district.hasContent
                        ? LinearGradient(colors: [.moldovaBlue.opacity(0.8), .moldovaPink.opacity(0.6)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
                        : LinearGradient(colors: [Color(.systemGray5), Color(.systemGray4)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(height: 70)
                .overlay {
                    if UIImage(named: district.imageName) != nil {
                        Image(district.imageName)
                            .resizable()
                            .scaledToFill()
                            .overlay(.black.opacity(0.12))
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if district.hasContent {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(5)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))

            Text(district.name)
                .font(.caption.bold())
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(.primary)
                .frame(height: 32, alignment: .top)
        }
    }
}

// MARK: - Level 2: District Detail View (Categories)

struct DistrictDetailView: View {
    let district: JSONDistrict

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var nonEmptyCategories: [JSONDistrictCategory] {
        district.categories.filter { $0.hasContent }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                districtHeader

                if nonEmptyCategories.isEmpty {
                    comingSoonView
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Explore \(district.name)")
                            .font(.headline)
                            .padding(.horizontal)

                        VStack(spacing: 10) {
                            ForEach(nonEmptyCategories) { category in
                                NavigationLink(destination: CategoryLocationsView(
                                    category: category,
                                    districtName: district.name
                                )) {
                                    CategoryCard(category: category)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                    }
                }

                Spacer(minLength: 90)
            }
        }
        .background(Color.moldovaCream.ignoresSafeArea())
        .navigationTitle(district.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var districtHeader: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if UIImage(named: district.imageName) != nil {
                    Image(district.imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [.moldovaBlue, .moldovaPink.opacity(0.7)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                }
            }
            .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 200)
            .clipped()

            LinearGradient(colors: [.clear, .black.opacity(0.65)],
                           startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 4) {
                Text(district.name).font(.title.bold()).foregroundStyle(.white)
                Text(district.subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.8))
                Text(district.region == "ATU" ? "Autonomous Region" : "\(district.region) Moldova")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.white.opacity(0.2))
                    .clipShape(Capsule())
            }
            .padding(20)
        }
    }

    private var comingSoonView: some View {
        VStack(spacing: 16) {
            Image(systemName: "map.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(Color.moldovaBlue.opacity(0.4))
            Text("Coming Soon")
                .font(.title3.bold())
            Text("We're adding locations for \(district.name). Check back soon!")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - Category Card

struct CategoryCard: View {
    let category: JSONDistrictCategory

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(category.swiftColor.opacity(0.15))
                    .frame(width: 48, height: 48)
                if UIImage(named: category.icon) != nil {
                    Image(category.icon)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: category.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(category.swiftColor)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(category.name)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Text("\(category.totalLocationsCount) place\(category.totalLocationsCount == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }
}

// MARK: - Level 3: Category Locations View

struct CategoryLocationsView: View {
    let category: JSONDistrictCategory
    let districtName: String
    @State private var selectedLocation: JSONLocation?

    var body: some View {
        ScrollView {
            if let subs = category.subcategories, !subs.isEmpty {
                // Show subcategory cards
                VStack(spacing: 14) {
                    ForEach(subs) { sub in
                        NavigationLink(destination: CategoryLocationsView(
                            category: sub,
                            districtName: districtName
                        )) {
                            CategoryCard(category: sub)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            } else {
                // Show location grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ForEach(category.locations) { location in
                        LocationCard(location: location, color: category.swiftColor)
                            .onTapGesture { selectedLocation = location }
                    }
                }
                .padding()
            }
            Spacer(minLength: 90)
        }
        .background(Color.moldovaCream.ignoresSafeArea())
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedLocation) { location in
            LocationDetailSheet(location: location, color: category.swiftColor)
        }
    }
}

// MARK: - Location Card

struct LocationCard: View {
    let location: JSONLocation
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Group {
                    if UIImage(named: location.imageName) != nil {
                        Image(location.imageName)
                            .resizable()
                            .scaledToFill()
                    } else {
                        LinearGradient(
                            colors: [color, color.opacity(0.6)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 115, maxHeight: 115)
                .clipped()

                LinearGradient(colors: [.clear, .black.opacity(0.5)],
                               startPoint: .center, endPoint: .bottom)

                if let badge = location.badge {
                    Text(badge)
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(location.name)
                    .font(.subheadline.bold()).lineLimit(1)
                Text(location.description)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
    }
}

// MARK: - Location Detail Sheet

struct LocationDetailSheet: View {
    let location: JSONLocation
    let color: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .bottomLeading) {
                        Group {
                            if UIImage(named: location.imageName) != nil {
                                Image(location.imageName)
                                    .resizable().scaledToFill()
                            } else {
                                LinearGradient(colors: [color, color.opacity(0.6)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 260, maxHeight: 260)
                        .clipped()

                        LinearGradient(colors: [.clear, .black.opacity(0.6)],
                                       startPoint: .center, endPoint: .bottom)

                        VStack(alignment: .leading, spacing: 6) {
                            if let badge = location.badge {
                                Text(badge)
                                    .font(.caption.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 12).padding(.vertical, 5)
                                    .background(color).clipShape(Capsule())
                            }
                            Text(location.name)
                                .font(.title2.bold()).foregroundStyle(.white)
                        }
                        .padding(20)
                    }

                    VStack(alignment: .leading, spacing: 20) {
                        Text(location.description)
                            .font(.body).lineSpacing(4)

                        if let url = URL(string: location.website) {
                            Link(destination: url) {
                                HStack {
                                    Image(systemName: "safari.fill")
                                    Text("Open Website").fontWeight(.semibold)
                                    Spacer()
                                    Image(systemName: "arrow.up.right").font(.caption)
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20).padding(.vertical, 14)
                                .background(color)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }

                        if let lat = location.latitude, let lon = location.longitude,
                           let mapsURL = URL(string: "maps://?ll=\(lat),\(lon)&q=\(location.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")") {
                            Button { UIApplication.shared.open(mapsURL) } label: {
                                HStack {
                                    Image(systemName: "map.fill")
                                    Text("Open in Maps").fontWeight(.semibold)
                                    Spacer()
                                    Image(systemName: "arrow.up.right").font(.caption)
                                }
                                .foregroundStyle(color)
                                .padding(.horizontal, 20).padding(.vertical, 14)
                                .background(color.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                }
            }
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3).foregroundStyle(.secondary)
                            .background(Circle().fill(.regularMaterial))
                    }
                }
            }
        }
    }
}

#Preview {
    DiscoverView().environmentObject(AppState())
}
