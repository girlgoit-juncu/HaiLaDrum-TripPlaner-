import Foundation
import Supabase

// MARK: - Supabase Config
// Înlocuiește valorile de mai jos cu cheile tale din Supabase Dashboard → Settings → API Keys
let supabaseURL = URL(string: "https://ksiklolvkshcnesmvbre.supabase.co")!
let supabaseKey = "sb_publishable_H8xGIK2uFpVQsQWoLpPYfw_yya7o8Cb"

// MARK: - Supabase Client
let supabase = SupabaseClient(supabaseURL: supabaseURL, supabaseKey: supabaseKey)

// MARK: - Auth Manager
@MainActor
class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()

    @Published var session: Session? = nil
    @Published var isLoading = false
    @Published var errorMessage: String?

    var isLoggedIn: Bool { session != nil }

    init() {
        Task { await checkSession() }
    }

    func checkSession() async {
        do {
            session = try await supabase.auth.session
        } catch {
            session = nil
        }
    }

    func signUp(email: String, password: String, fullName: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await supabase.auth.signUp(
                email: email,
                password: password,
                data: ["full_name": AnyJSON.string(fullName)]
            )
            session = response.session
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func signIn(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await supabase.auth.signIn(email: email, password: password)
            session = response
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func signOut() async {
        do {
            try await supabase.auth.signOut()
            session = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Trips Database
struct TripDBRow: Codable {
    let id: String?
    let userId: String
    let name: String
    let destinations: [String]
    let startDate: String
    let endDate: String?
    let status: String
    let emoji: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case name
        case destinations
        case startDate = "start_date"
        case endDate = "end_date"
        case status
        case emoji
    }
}

@MainActor
class TripsRepository {
    static let shared = TripsRepository()

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    func fetchTrips(userId: String) async throws -> [Trip] {
        let rows: [TripDBRow] = try await supabase
            .from("trips")
            .select()
            .eq("user_id", value: userId)
            .execute()
            .value

        return rows.compactMap { row in
            guard let startDate = dateFormatter.date(from: row.startDate) else { return nil }
            let endDate = row.endDate.flatMap { dateFormatter.date(from: $0) }
            let status = Trip.TripStatus(rawValue: row.status) ?? .planned
            return Trip(
                id: UUID(uuidString: row.id ?? "") ?? UUID(),
                name: row.name,
                destinations: row.destinations,
                startDate: startDate,
                endDate: endDate,
                status: status,
                emoji: row.emoji
            )
        }
    }

    func saveTrip(_ trip: Trip, userId: String) async throws {
        let row = TripDBRow(
            id: trip.id.uuidString,
            userId: userId,
            name: trip.name,
            destinations: trip.destinations,
            startDate: dateFormatter.string(from: trip.startDate),
            endDate: trip.endDate.map { dateFormatter.string(from: $0) },
            status: trip.status.rawValue,
            emoji: trip.emoji
        )
        try await supabase.from("trips").upsert(row).execute()
    }

    func deleteTrip(id: UUID) async throws {
        try await supabase.from("trips").delete().eq("id", value: id.uuidString).execute()
    }
}
