import Foundation

@MainActor
class ChatViewModel: ObservableObject {
    @Published var messages: [Message] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var allLocations: [JSONLocation] = []
    private var systemPrompt: String = ClaudeService.baseSystemPrompt

    init(username: String = "") {
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let greeting = name.isEmpty
            ? "Bună ziua!\nI'm your Moldova travel guide.\n\nTell me what do you want to visit?"
            : "Bună ziua, \(name)!\nI'm your Moldova travel guide.\n\nTell me what do you want to visit?"
        messages = [Message(role: .assistant, content: greeting)]
        loadCatalog()
    }

    private func loadCatalog() {
        guard
            let url = Bundle.main.url(forResource: "discover_data", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(DiscoverData.self, from: data)
        else { return }

        var catalogLines: [String] = []
        var locations: [JSONLocation] = []

        for district in decoded.districts {
            for cat in district.categories {
                let locs = locationsIn(cat)
                if !locs.isEmpty {
                    let entries = locs.map { loc -> String in
                        if let address = loc.address, !address.isEmpty {
                            return "\(loc.name) (\(address))"
                        }
                        return loc.name
                    }.joined(separator: ", ")
                    catalogLines.append("\(district.name) – \(cat.name): \(entries)")
                    locations.append(contentsOf: locs)
                }
            }
        }

        allLocations = locations
        let catalog = catalogLines.joined(separator: "\n")
        systemPrompt = ClaudeService.baseSystemPrompt + "\n\nMOLDOVA APP CATALOG:\n" + catalog
    }

    private func locationsIn(_ cat: JSONDistrictCategory) -> [JSONLocation] {
        var result = cat.locations
        for sub in cat.subcategories ?? [] {
            result += sub.locations
        }
        return result
    }

    private func parseRecommended(from response: String) -> (content: String, locations: [JSONLocation]) {
        let locationIndex = allLocations.reduce(into: [String: JSONLocation]()) { $0[$1.name.lowercased()] = $1 }

        // Look for the PLACES: line added by Claude
        let lines = response.components(separatedBy: "\n")
        guard let placesLineIndex = lines.firstIndex(where: { $0.hasPrefix("PLACES:") }) else {
            // No PLACES line — fall back to scanning the whole text (old behaviour)
            var matched: [JSONLocation] = []
            var seen = Set<String>()
            for location in allLocations {
                guard !seen.contains(location.id) else { continue }
                if response.range(of: location.name, options: .caseInsensitive) != nil {
                    matched.append(location)
                    seen.insert(location.id)
                    if matched.count >= 5 { break }
                }
            }
            return (response, matched)
        }

        // Strip the PLACES: line from the visible content
        let content = lines[..<placesLineIndex]
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Parse the comma-separated names after "PLACES:"
        let namesRaw = lines[placesLineIndex].dropFirst("PLACES:".count)
        let names = namesRaw.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

        var matched: [JSONLocation] = []
        var seen = Set<String>()
        for name in names {
            if let loc = locationIndex[name.lowercased()], !seen.contains(loc.id) {
                matched.append(loc)
                seen.insert(loc.id)
            }
        }
        return (content, matched)
    }

    func updateGreeting(username: String) {
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, messages.count == 1, messages[0].role == .assistant else { return }
        let greeting = "Bună ziua, \(name)!\nI'm your Moldova travel guide.\n\nTell me what do you want to visit?"
        messages[0] = Message(role: .assistant, content: greeting)
    }

    func sendMessage(_ text: String, apiKey: String) async {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Please add your Claude API key in Settings first."
            return
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        errorMessage = nil
        messages.append(Message(role: .user, content: trimmed))
        isLoading = true

        let apiMessages = Array(messages.drop(while: { $0.role == .assistant }))

        let service = ClaudeService(apiKey: apiKey)
        do {
            let response = try await service.sendMessages(apiMessages, systemPrompt: systemPrompt)
            let (content, locations) = parseRecommended(from: response)
            messages.append(Message(role: .assistant, content: content, locations: locations))
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
