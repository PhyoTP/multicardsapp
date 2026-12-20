import Foundation
import Observation

@Observable final class UserManager {
    private struct TokenResponse: Decodable {
        let accessToken: String

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
        }
    }

    private let archiveURL = URL.documentsDirectory.appending(path: "user.plist")
    var user: User {
        didSet {
            do {
                let data = try PropertyListEncoder().encode(user)
                try data.write(to: archiveURL, options: .noFileProtection)
            } catch {
                print("Failed to save user: \(error.localizedDescription)")
            }
        }
    }

    init() {
        let data = try? Data(contentsOf: archiveURL)
        user = data.flatMap { try? PropertyListDecoder().decode(User.self, from: $0) }
            ?? User(username: "", password: "")
    }

    enum Action {
        case login, register

        var path: String {
            switch self {
            case .login: "/phyoid/login"
            case .register: "/phyoid/register"
            }
        }
    }

    struct AuthenticationError: LocalizedError {
        let errorDescription: String?
    }

    func authenticate(_ action: Action) async throws {
        guard let url = URL(string: baseURL + action.path) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(user)

        let (data, response) = try await URLSession.shared.data(for: request)
        let expectedStatus = action == .login ? 200 : 201
        guard (response as? HTTPURLResponse)?.statusCode == expectedStatus else {
            throw AuthenticationError(errorDescription: String(data: data, encoding: .utf8))
        }

        let result = try JSONDecoder().decode(TokenResponse.self, from: data)
        storeToken(token: result.accessToken)
    }

    func relogin() {
        Task {
            do {
                try await authenticate(.login)
            } catch {
                print("Automatic login failed")
            }
        }
    }
}
