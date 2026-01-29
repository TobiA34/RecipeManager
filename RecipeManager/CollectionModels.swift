import Foundation
import SwiftUI
import Combine

/// A named collection of recipes (e.g. "Weeknight Dinners", "Holiday Baking").
struct RecipeCollection: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var recipeIDs: Set<UUID> = []
    var createdAt: Date = Date()

    enum CodingKeys: String, CodingKey {
        case id, name, recipeIDs, createdAt
    }

    init(id: UUID = UUID(), name: String, recipeIDs: Set<UUID> = [], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.recipeIDs = recipeIDs
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        let ids = try c.decodeIfPresent([UUID].self, forKey: .recipeIDs) ?? []
        recipeIDs = Set(ids)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(Array(recipeIDs), forKey: .recipeIDs)
        try c.encode(createdAt, forKey: .createdAt)
    }
}

@MainActor
final class CollectionManager: ObservableObject {
    @Published private(set) var collections: [RecipeCollection] = []
    static let shared = CollectionManager()
    private let fileName = "collections.json"

    private init() {
        load()
    }

    func addCollection(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        collections.append(RecipeCollection(name: trimmed))
        collections.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func updateCollection(_ collection: RecipeCollection) {
        guard let index = collections.firstIndex(where: { $0.id == collection.id }) else { return }
        collections[index] = collection
        save()
    }

    func deleteCollection(_ collection: RecipeCollection) {
        collections.removeAll { $0.id == collection.id }
        save()
    }

    func addRecipe(recipeID: UUID, to collectionID: UUID) {
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        collections[index].recipeIDs.insert(recipeID)
        save()
    }

    func removeRecipe(recipeID: UUID, from collectionID: UUID) {
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        collections[index].recipeIDs.remove(recipeID)
        save()
    }

    func toggleRecipe(recipeID: UUID, in collectionID: UUID) {
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        if collections[index].recipeIDs.contains(recipeID) {
            collections[index].recipeIDs.remove(recipeID)
        } else {
            collections[index].recipeIDs.insert(recipeID)
        }
        save()
    }

    func contains(recipeID: UUID, in collectionID: UUID) -> Bool {
        collections.first(where: { $0.id == collectionID })?.recipeIDs.contains(recipeID) ?? false
    }

    func collection(by id: UUID) -> RecipeCollection? {
        collections.first { $0.id == id }
    }

    private func load() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([RecipeCollection].self, from: data) else { return }
        collections = decoded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func save() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        try? JSONEncoder().encode(collections).write(to: url, options: .atomic)
    }
}
