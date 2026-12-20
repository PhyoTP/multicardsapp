import Foundation
import SwiftUI

let baseURL = "https://api.phyotp.dev"
@Observable final class SetsManager {
    enum ConnectionState: Equatable {
        case suspended
        case checking
        case connected
        case failed(String)
    }

    private(set) var connectionState: ConnectionState = .suspended
    var sets: [SetCover]?
    var recommendedSets: [SetCover]?

    func getSets(tags: [String] = []) {
        connectionState = .checking
        var urlString = baseURL + "/multicards/sets"
        if !tags.isEmpty {
            let tagString = tags.joined(separator: ",")
            urlString += "?tags=\(tagString)"
        }
        guard let apiURL = URL(string: urlString) else {
            connectionState = .failed(URLError(.badURL).localizedDescription)
            return
        }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: apiURL)

                try await MainActor.run {
                    let decodedSets = try JSONDecoder().decode([SetCover].self, from: data)
                    self.connectionState = .connected
                    if !tags.isEmpty {
                        self.recommendedSets = decodedSets
                    }else{
                        self.sets = decodedSets
                    }
                }
            } catch {
                print("Failed to fetch sets: \(error.localizedDescription)")
                await MainActor.run {
                    self.connectionState = .failed(error.localizedDescription)
                }
            }
        }
    }
    func getSet(_ id: UUID) async throws -> CardSet {
        guard let apiURL = URL(string: baseURL + "/multicards/set/" + id.uuidString) else {
            throw URLError(.badURL)
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: apiURL)
            return try JSONDecoder().decode(CardSet.self, from: data)

        } catch {
            print("Failed to fetch set: \(error.localizedDescription)")
            throw URLError(.badServerResponse)
        }
    }
    func postSet(_ set: CardSet) {
        guard let apiURL = URL(string: baseURL + "/multicards/sets") else { return }
        Task {
            do {
                var request = URLRequest(url: apiURL)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                request.httpBody = try JSONEncoder().encode(set)
                let (_, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 201 else {
                    throw URLError(.badServerResponse)
                }
            } catch {
                // Handle errors
                print("Failed to post set: \(error.localizedDescription)")
            }
        }
    }
}

@Observable class LocalSetsManager {
    var localSets: [CardSet] = [] {
        didSet {
            save()
        }
    }

    init() {
        load()
    }

    private let archiveURL = URL.documentsDirectory.appending(path: "localSets.plist")

    private func save() {
        do {
            let data = try PropertyListEncoder().encode(localSets)
            try data.write(to: archiveURL, options: .noFileProtection)
        } catch {
            print("Failed to save sets: \(error.localizedDescription)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: archiveURL),
              let sets = try? PropertyListDecoder().decode([CardSet].self, from: data) else {
            return
        }
        localSets = sets
    }

    func sync() {

        if let token = retrieveToken() {

            guard let apiURL = URL(string: baseURL+"/phyoid/userdata/sets") else {
                print("Invalid URL")
                return
            }

            Task {
                do {
                    var request = URLRequest(url: apiURL)
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

                    // Perform the network request
                    let (data, response) = try await URLSession.shared.data(for: request)

                    // Validate response
                    if let httpResponse = response as? HTTPURLResponse{
                        print("Syncing HTTP Status code: \(httpResponse.statusCode)")
                        guard httpResponse.statusCode == 200 else {
                            throw URLError(.badServerResponse)
                        }
                    }

                    // Decode and update sets on the main thread
                    try await MainActor.run {
                        let sets = try JSONDecoder().decode([CardSet].self, from: data)

                        // Add missing sets to localSets
                        let newSets = sets.filter { set in
                            !localSets.contains { $0.id == set.id }
                        }
                        localSets.append(contentsOf: newSets)
                    }

                    // Update sets after localSets have been modified
                    updateSets()
                } catch {
                    print("Failed to sync sets: \(error.localizedDescription)")
                }
            }
        } else {
            print("Token retrieval failed")
        }
    }

    func updateSets() {
        send("PATCH", path: "/phyoid/update/sets") {
            try JSONEncoder().encode(["sets": self.localSets])
        }
    }

    func updateSet(_ set: CardSet) {
        send("PUT", path: "/multicards/sets/update/\(set.id)") {
            try JSONEncoder().encode(set)
        }
    }

    func deleteSet(_ set: CardSet) {
        send("DELETE", path: "/multicards/sets/delete/\(set.id)", expectedStatus: 204)
    }

    private func send(
        _ method: String,
        path: String,
        expectedStatus: Int = 200,
        body: @escaping () throws -> Data? = { nil }
    ) {
        guard let token = retrieveToken(), let url = URL(string: baseURL + path) else { return }
        Task {
            do {
                var request = URLRequest(url: url)
                request.httpMethod = method
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try body()

                let (_, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == expectedStatus else {
                    throw URLError(.badServerResponse)
                }
            } catch {
                print("Set request failed (\(method)): \(error.localizedDescription)")
            }
        }
    }

    var setCovers: [SetCover] {
        localSets.map(\.cover)
    }
}

@Observable final class RecentSetManager {
    var sets: [SetCover] = [] {
        didSet {
            save()
        }
    }

    init() {
        load()
    }

    private func getArchiveURL() -> URL {
        URL.documentsDirectory.appending(path: "recentSets.json")
    }

    private func save() {
        let archiveURL = getArchiveURL()
        let jsonEncoder = JSONEncoder()
        jsonEncoder.outputFormatting = .prettyPrinted

        let encodedSets = try? jsonEncoder.encode(sets)
        try? encodedSets?.write(to: archiveURL, options: .noFileProtection)
    }

    private func load() {
        let archiveURL = getArchiveURL()
        let jsonDecoder = JSONDecoder()

        if let retrievedSetData = try? Data(contentsOf: archiveURL),
           let setsDecoded = try? jsonDecoder.decode([SetCover].self, from: retrievedSetData) {
            sets = setsDecoded
        }
    }
    func record(_ set: SetCover) {
        sets = sets.filter { $0.id != set.id } + [set]
    }

    func reload(localSetsManager: LocalSetsManager, setsManager: SetsManager) {
        sets = sets.compactMap { recent in
            localSetsManager.localSets.first { $0.id == recent.id }?.cover
                ?? setsManager.sets?.first { $0.id == recent.id }
        }
    }
}
