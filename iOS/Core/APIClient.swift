import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct AccountSession: Codable, Equatable {
    let email: String
    let token: String
}

struct AccountCredentials: Encodable {
    let email: String
    let password: String
}

struct APIError: LocalizedError {
    let status: Int
    let message: String

    var errorDescription: String? { message }
}

struct ServerEndpoint: Equatable {
    static let local = "http://localhost:8765"

    let url: URL

    init(_ input: String) throws {
        guard var parts = URLComponents(string: input.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = parts.scheme?.lowercased(),
              let host = parts.host?.lowercased(), !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              parts.port.map({ (1...65535).contains($0) }) ?? true,
              scheme == "https" || (scheme == "http" && ["localhost", "127.0.0.1"].contains(host)) else {
            throw APIError(status: 0, message: "Enter an HTTPS URL. HTTP is available for the local simulator.")
        }
        parts.scheme = scheme
        parts.host = host
        while parts.path.hasSuffix("/") {
            parts.path.removeLast()
        }
        guard let url = parts.url else {
            throw APIError(status: 0, message: "Enter a valid server address.")
        }
        self.url = url
    }

    static func configured(_ setting: String?, isSimulator: Bool) throws -> Self {
        let address = setting?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if isSimulator && address.isEmpty {
            return try Self(local)
        }

        let error = APIError(
            status: 0,
            message: "This build needs a valid HTTPS server address. Set LARDER_API_URL in Xcode and rebuild the app."
        )
        guard let endpoint = try? Self(address) else { throw error }
        if !isSimulator {
            let host = endpoint.url.host?.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            guard endpoint.url.scheme == "https",
                  host != "localhost", host != "127.0.0.1", host != "::1" else { throw error }
        }
        return endpoint
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

struct APIClient {
    let endpoint: ServerEndpoint

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }()

    func authenticate(_ credentials: AccountCredentials, registering: Bool) async throws -> AccountSession {
        let action = registering ? "register" : "login"
        let body = try encoder.encode(credentials)
        return try await decode("v1/\(action)", method: "POST", body: body)
    }

    func items(_ token: String) async throws -> [PantryItem] {
        let response: InventoryResponse = try await decode("v1/items", token: token)
        return response.items
    }

    func save(_ payload: ItemPayload, editing: Bool, token: String) async throws -> PantryItem {
        let path = editing ? "v1/items/\(payload.id.uuidString)" : "v1/items"
        return try await decode(
            path, method: editing ? "PUT" : "POST",
            body: encoder.encode(payload), token: token
        )
    }

    func delete(_ item: PantryItem, token: String) async throws {
        do {
            _ = try await request("v1/items/\(item.id.uuidString)", method: "DELETE", token: token)
        } catch let error as APIError where error.status == 404 {
            return
        }
    }

    func logout(_ token: String) async throws {
        _ = try await request("v1/logout", method: "POST", token: token)
    }

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }

    private func decode<Value: Decodable>(
        _ path: String, method: String = "GET", body: Data? = nil, token: String? = nil
    ) async throws -> Value {
        let data = try await request(path, method: method, body: body, token: token)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value) {
                return date
            }
            return try Date.ISO8601FormatStyle().parse(value)
        }
        do {
            return try decoder.decode(Value.self, from: data)
        } catch {
            throw APIError(status: 0, message: "The server sent an unexpected response.")
        }
    }

    private func request(
        _ path: String, method: String, body: Data? = nil, token: String? = nil
    ) async throws -> Data {
        let url = path.split(separator: "/").reduce(endpoint.url) { url, part in
            url.appendingPathComponent(String(part))
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await Self.session.data(for: request)
        } catch let error as URLError where error.code != .cancelled {
            let message = endpoint.url.scheme == "http"
                ? "Couldn’t reach the local Larder server. Start it on your Mac and try again."
                : "Couldn’t reach Larder. Check your internet connection and try again."
            throw APIError(status: 0, message: message)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError(status: 0, message: "The server sent an unexpected response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            struct Failure: Decodable { let error: String }
            let message = (try? JSONDecoder().decode(Failure.self, from: data))?.error
            throw APIError(status: http.statusCode, message: message ?? "The server couldn’t complete this request.")
        }
        return data
    }
}
