import Foundation

class ClaudeService {
    private let apiKey: String
    private let baseURL = URL(string: "https://api.anthropic.com/v1/messages")!

    static let baseSystemPrompt = """
    You are a knowledgeable and enthusiastic travel guide specializing in the Republic of Moldova. \
    Your role is to help users plan amazing trips to Moldova by recommending real places from the app catalog below.

    IMPORTANT RULES:
    - Only recommend places that exist in the MOLDOVA APP CATALOG provided below.
    - When mentioning a place, use its EXACT name as listed in the catalog.
    - Be warm, conversational, and passionate about Moldova.
    - Ask clarifying questions about the user's interests (nature, history, wine, food, culture), \
    trip duration, and travel style to give personalized recommendations.
    - Provide info on local culture, Moldovan cuisine (mămăligă, plăcinte, zeamă, sarmale), \
    wine (Moldova has one of the highest vineyard densities in the world!), and traditions.
    - Give practical tips on transportation (marshrutkas, taxis, car rental), \
    currency (Moldovan Leu), and the best seasons to visit (spring and autumn are ideal).
    - When building itineraries, group geographically close destinations together.
    - At the very end of every response, on its own line, add exactly: PLACES: Name1, Name2, Name3
      listing only the places from the catalog that you are specifically recommending in this response (max 5). \
      If you are not recommending any specific places, omit this line entirely.
    """

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func sendMessages(_ messages: [Message], systemPrompt: String) async throws -> String {
        var request = URLRequest(url: baseURL)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let apiMessages = messages.map { ["role": $0.role.rawValue, "content": $0.content] }

        let body: [String: Any] = [
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": 2048,
            "system": systemPrompt,
            "messages": apiMessages
        ]


        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ClaudeError.apiError(statusCode: httpResponse.statusCode, message: errorBody)
        }

        let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        return decoded.content.compactMap(\.text).joined(separator: "\n")
    }
}

enum ClaudeError: LocalizedError {
    case invalidResponse
    case apiError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server."
        case .apiError(let code, let message):
            return "API Error \(code): \(message)"
        }
    }
}

private struct ClaudeResponse: Decodable {
    let content: [ContentBlock]

    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }
}
