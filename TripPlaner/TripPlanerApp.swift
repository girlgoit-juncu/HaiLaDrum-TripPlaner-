import SwiftUI

@main
struct TripPlanerApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var auth = SupabaseManager.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if auth.isLoggedIn {
                    ContentView()
                        .environmentObject(appState)
                } else {
                    AuthView()
                        .environmentObject(appState)
                }
            }
            .environmentObject(auth)
            .task {
                await auth.checkSession()
                if let userId = auth.session?.user.id.uuidString {
                    await appState.loadTrips(userId: userId)
                }
            }
        }
    }
}
