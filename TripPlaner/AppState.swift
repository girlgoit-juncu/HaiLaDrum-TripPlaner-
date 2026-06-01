import Foundation

class AppState: ObservableObject {
    @Published var apiKey: String {
        didSet { UserDefaults.standard.set(apiKey, forKey: "claude_api_key") }
    }
    @Published var trips: [Trip] = []

    init() {
        self.apiKey = UserDefaults.standard.string(forKey: "claude_api_key") ?? ""
    }

    func loadTrips(userId: String) async {
        do {
            let fetched = try await TripsRepository.shared.fetchTrips(userId: userId)
            await MainActor.run { self.trips = fetched }
        } catch {
            print("Error loading trips: \(error)")
        }
    }

    func addTrip(_ trip: Trip, userId: String) {
        trips.append(trip)
        Task { try? await TripsRepository.shared.saveTrip(trip, userId: userId) }
    }

    func updateTrip(_ trip: Trip, userId: String) {
        if let index = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[index] = trip
        }
        Task { try? await TripsRepository.shared.saveTrip(trip, userId: userId) }
    }

    func deleteTrip(_ trip: Trip) {
        trips.removeAll { $0.id == trip.id }
        Task { try? await TripsRepository.shared.deleteTrip(id: trip.id) }
    }
}
