import Foundation

struct Message: Identifiable, Equatable {
    let id = UUID()
    let role: Role
    let content: String
    let timestamp: Date
    var locations: [JSONLocation]

    enum Role: String {
        case user
        case assistant
    }

    init(role: Role, content: String, locations: [JSONLocation] = []) {
        self.role = role
        self.content = content
        self.timestamp = Date()
        self.locations = locations
    }
}
