import Foundation

struct CardSet: Codable, Identifiable {
    var id = UUID()
    var name: String
    var cards: [Card]
    var creator: String?
    var formattedCreator: String {creator ?? "Deleted User"}
    var isPublic: Bool
    var tags: Set<String>?
    var safeTags: Set<String> { tags ?? [] }

    var cover: SetCover {
        SetCover(id: id, name: name, creator: creator, cardCount: cards.count, tags: safeTags)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        cards = try container.decode([Card].self, forKey: .cards)
        creator = try container.decodeIfPresent(String.self, forKey: .creator)
        isPublic = try container.decode(Bool.self, forKey: .isPublic)
        tags = try container.decodeIfPresent(Set<String>.self, forKey: .tags) ?? []
    }
    
    init(id: UUID = UUID(), name: String, cards: [Card], creator: String? = nil, isPublic: Bool, tags: Set<String> = []) {
        self.id = id
        self.name = name
        self.cards = cards
        self.creator = creator
        self.isPublic = isPublic
        self.tags = tags
    }

    func convertToColumns() -> [Column] {
        cards.sides.map { name in
            // Keep each value aligned with its card when a side is missing.
            Column(name: name, values: cards.map { $0.sides[name] ?? "" })
        }
    }
}

struct Card: Codable, Identifiable, Hashable {
    var id = UUID()
    var sides: [String: String]
    var streak = 0
    enum CodingKeys: String, CodingKey {
        case id
        case sides
        case streak
    }

    init(id: UUID = UUID(), sides: [String: String], streak: Int = 0) {
        self.id = id
        self.sides = sides
        self.streak = streak
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        sides = try container.decode([String: String].self, forKey: .sides)
        streak = try container.decodeIfPresent(Int.self, forKey: .streak) ?? 0
    }
}

extension [Card] {
    var sides: [String] {
        Set(flatMap { $0.sides.keys }).sorted()
    }
}
struct Column: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var values: [String]
}
struct User: Codable {
    var username: String
    var password: String
}


extension [Column] {
    var numCards: Int {
        map(\.values.count).max() ?? 0
    }

    var cards: [Card] {
        (0..<numCards).map { row in
            var sides: [String: String] = [:]
            for column in self where sides[column.name] == nil {
                sides[column.name] = column.values.indices.contains(row) ? column.values[row] : ""
            }
            return Card(sides: sides)
        }
    }
}

struct SetCover: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var creator: String?
    var formattedCreator: String {creator ?? "Deleted User"}
    var cardCount: Int
    var tags: Set<String> = []
}
