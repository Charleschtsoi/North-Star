import Foundation

struct HealthResponse: Decodable, Equatable {
    let status: String
    let service: String
    let env: String
    let timestamp: String
    let version: String
}

enum APIClientError: LocalizedError {
    case invalidURL
    case badStatus(Int, String?)
    case decoding
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .badStatus(let code, let detail):
            if let detail, !detail.isEmpty { return detail }
            return "API returned status \(code)"
        case .decoding:
            return "Could not decode API response"
        case .transport(let message):
            return message
        }
    }
}

/// Thin async HTTP client for health + chart generation.
final class APIClient: @unchecked Sendable {
    private let baseURL: URL
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    func fetchHealth() async throws -> HealthResponse {
        let url = baseURL.appending(path: "health")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request)
        do {
            return try decoder.decode(HealthResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func generateChart(_ body: ChartGenerateRequest) async throws -> DualChartResponse {
        let url = baseURL.appending(path: "charts/generate")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 60
        let data = try await perform(request)
        do {
            return try decoder.decode(DualChartResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIClientError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.badStatus(-1, nil)
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8)
            throw APIClientError.badStatus(http.statusCode, detail)
        }
        return data
    }
}
