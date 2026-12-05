import Foundation

/// Stan agenta zwracany przez serwer na Macu (GET /status).
struct AgentStatus: Decodable {
    struct Question: Decodable {
        let kind: String     // "confirm" albo "manual"
        let message: String
    }
    struct LogEntry: Decodable, Identifiable, Hashable {
        let t: Double
        let text: String
        var id: String { "\(t)-\(text.hashValue)" }
    }

    let status: String
    let task: String
    let step: Int
    let actions: Int
    let result: String
    let stopped: Bool
    let question: Question?
    let log: [LogEntry]
}

enum AgentClientError: LocalizedError {
    case notConfigured
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Ustaw adres serwera i token w Ustawieniach."
        case .http(let code, let body):
            if code == 401 { return "Zły token (401). Sprawdź token w Ustawieniach." }
            return "Błąd serwera \(code): \(body)"
        }
    }
}

/// Komunikacja z serwerem agenta na Macu w sieci lokalnej.
struct AgentClient {
    var baseURL: String
    var token: String

    private func request(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> Data {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !token.isEmpty,
              let url = URL(string: trimmed.hasSuffix("/") ? trimmed + String(path.dropFirst()) : trimmed + path)
        else { throw AgentClientError.notConfigured }

        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            throw AgentClientError.http(code, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    func status() async throws -> AgentStatus {
        try JSONDecoder().decode(AgentStatus.self, from: try await request("/status"))
    }

    func sendTask(_ text: String) async throws {
        _ = try await request("/task", method: "POST", body: ["text": text])
    }

    func stop() async throws {
        _ = try await request("/stop", method: "POST")
    }

    func resume() async throws {
        _ = try await request("/resume", method: "POST")
    }

    func answer(_ approve: Bool) async throws {
        _ = try await request("/answer", method: "POST", body: ["approve": approve])
    }
}
