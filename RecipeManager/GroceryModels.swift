import Foundation
import SwiftUI
import Combine

/// A single grocery list item (can be aggregated from multiple recipes).
struct GroceryItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var quantity: String?
    /// Supermarket aisle/category for sorting (e.g. "Produce", "Dairy").
    var aisle: String?
    var isChecked: Bool = false
    var recipeIDs: Set<UUID> = [] // Which recipes contributed this (for grouping)
    var createdAt: Date = Date()
}

/// Aisle categories for sorting grocery list (supermarket order).
enum GroceryAisle: String, CaseIterable, Codable {
    case produce
    case dairy
    case meat
    case bakery
    case frozen
    case pantry
    case spices
    case other

    var displayName: String {
        switch self {
        case .produce: return "Produce"
        case .dairy: return "Dairy & Eggs"
        case .meat: return "Meat & Seafood"
        case .bakery: return "Bakery"
        case .frozen: return "Frozen"
        case .pantry: return "Pantry"
        case .spices: return "Spices & Oils"
        case .other: return "Other"
        }
    }

    /// Heuristic: guess aisle from ingredient name.
    static func infer(from ingredient: String) -> GroceryAisle {
        let lower = ingredient.lowercased()
        if lower.contains("milk") || lower.contains("cheese") || lower.contains("yogurt") || lower.contains("egg") || lower.contains("butter") { return .dairy }
        if lower.contains("chicken") || lower.contains("beef") || lower.contains("pork") || lower.contains("fish") || lower.contains("shrimp") || lower.contains("meat") { return .meat }
        if lower.contains("bread") || lower.contains("flour") || lower.contains("pastry") { return .bakery }
        if lower.contains("frozen") || lower.contains("ice") { return .frozen }
        if lower.contains("oil") || lower.contains("vinegar") || lower.contains("salt") || lower.contains("pepper") || lower.contains("spice") || lower.contains("herb") { return .spices }
        if lower.contains("apple") || lower.contains("onion") || lower.contains("garlic") || lower.contains("tomato") || lower.contains("lettuce") || lower.contains("carrot") || lower.contains("potato") || lower.contains("lemon") || lower.contains("fruit") || lower.contains("vegetable") { return .produce }
        if lower.contains("canned") || lower.contains("rice") || lower.contains("pasta") || lower.contains("bean") || lower.contains("sugar") || lower.contains("flour") { return .pantry }
        return .other
    }
}

@MainActor
final class GroceryManager: ObservableObject {
    @Published private(set) var items: [GroceryItem] = []
    static let shared = GroceryManager()
    private let fileName = "grocery.json"

    private init() {
        load()
    }

    func addItem(name: String, quantity: String? = nil, recipeID: UUID? = nil) {
        let aisle = GroceryAisle.infer(from: name).rawValue
        if let idx = items.firstIndex(where: { $0.name.lowercased() == name.lowercased() && !$0.isChecked }) {
            var existing = items[idx]
            let alreadyFromThisRecipe = recipeID.map { existing.recipeIDs.contains($0) } ?? false
            if let rid = recipeID { existing.recipeIDs.insert(rid) }
            if !alreadyFromThisRecipe, let q = quantity, !q.isEmpty {
                existing.quantity = existing.quantity.map { "\($0), \(q)" } ?? q
            }
            items[idx] = existing
        } else {
            var ids: Set<UUID> = []
            if let rid = recipeID { ids.insert(rid) }
            items.append(GroceryItem(name: name, quantity: quantity, aisle: aisle, recipeIDs: ids))
        }
        save()
    }

    /// Add all ingredients from a recipe to the grocery list.
    func addRecipe(_ recipe: Recipe) {
        for ing in recipe.ingredients {
            addItem(name: ing, recipeID: recipe.id)
        }
        save()
    }

    func toggleChecked(_ item: GroceryItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].isChecked.toggle()
        save()
    }

    func removeItem(_ item: GroceryItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    /// Remove all items in the list (e.g. delete an entire aisle card).
    func removeItems(_ itemsToRemove: [GroceryItem]) {
        let ids = Set(itemsToRemove.map(\.id))
        items.removeAll { ids.contains($0.id) }
        save()
    }

    func removeChecked() {
        items.removeAll { $0.isChecked }
        save()
    }

    /// Remove items that are not real ingredients (e.g. "per serving", "protein", "fat", "4-5 minutes", "look out for").
    func removeNonIngredientItems() {
        let toRemove = items.filter { Self.isNonIngredient($0) }
        guard !toRemove.isEmpty else { return }
        let ids = Set(toRemove.map(\.id))
        items.removeAll { ids.contains($0.id) }
        save()
    }

    /// Remove items that don't contain a measurement (tbsp, tsp, g, ml, cup, etc.) so only real ingredients stay; dish titles are kept via section grouping.
    func removeItemsWithoutMeasurement() {
        let toKeep = items.filter { Self.hasMeasurement($0) }
        guard toKeep.count != items.count else { return }
        items = toKeep
        save()
    }

    /// True if the ingredient name or quantity contains a measurement (tbsp, tsp, g, ml, cup, oz, etc.).
    static func hasMeasurement(_ item: GroceryItem) -> Bool {
        let measurementPatterns = [
            "tbsp", "tb ", "tsp", "teaspoon", "tablespoon",
            "g ", " g", "gram", "grams", "kg", "ml ", " ml", " l ", "litre", "liter",
            "cup", "cups", "oz", "ounce", "lb", "pound",
            "pinch", "clove", "cloves", "can", "slice", "handful", "bunch", "sprig"
        ]
        let combined = "\(item.name) \(item.quantity ?? "")".lowercased()
        return measurementPatterns.contains { combined.contains($0) }
    }

    /// True if the item looks like nutrition info, cook time, instructions ("do this"), or other non-ingredient text.
    private static func isNonIngredient(_ item: GroceryItem) -> Bool {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let quantity = (item.quantity ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let combined = "\(name) \(quantity)"

        // Phrases that indicate non-ingredient lines
        if combined.contains("per serving") { return true }
        if combined.contains("per 100") { return true }
        if combined.contains("look out for") { return true }
        if combined.contains("calories") || combined.contains("calorie") { return true }
        if combined.contains("sodium") { return true }

        // Cook time: line is mainly "4-5 minutes" or "10 minutes" (not e.g. "1 minute rice")
        if name.range(of: #"^\d+(-\d+)?\s*minutes?\s*$"#, options: .regularExpression) != nil { return true }
        if name.range(of: #"^\d+\s*minutes?\s*$"#, options: .regularExpression) != nil { return true }

        // Standalone nutrition-style words (whole word)
        let junkWords = ["protein", "fat", "carbs", "carbohydrate", "fiber", "fibre", "sugar", "cholesterol"]
        let nameWords = name.split(separator: " ").map(String.init)
        if nameWords.count <= 2 && junkWords.contains(where: { name == $0 || name.hasPrefix($0 + " ") }) {
            return true
        }
        if junkWords.contains(where: { name == $0 }) { return true }

        // Instruction / "telling you to do stuff" — method steps, not ingredients
        if combined.contains("#") { return true } // hashtags
        if name.hasPrefix("method:") || name == "method" { return true }
        if name.range(of: #"^\d+[.)]\s"#, options: .regularExpression) != nil { return true } // "1.", "2)", step numbers
        if name.range(of: #"^step\s+\d"#, options: .regularExpression) != nil { return true }
        let instructionPhrases = [
            "heat a ", "heat the ", "add a little", "add the ", "stir in ", "cook for ", "cook until ",
            "fry the ", "fry eggs", "break it up", "spoon into", "spoon rice", "let it bubble", "bring to ",
            "reduce heat", "then add", "then stir", "until golden", "until sticky", "to your liking",
            "runny yolk", "recommended", "now serve", "enjoy,"
        ]
        if instructionPhrases.contains(where: { combined.contains($0) }) { return true }
        // Long sentence-like line that starts with an action verb (instruction, not "2 tbsp soy sauce")
        let actionStarts = ["heat ", "add ", "stir ", "cook ", "mix ", "combine ", "pour ", "place ", "remove ", "fry ", "whisk ", "fold ", "season "]
        if actionStarts.contains(where: { name.hasPrefix($0) }), name.count > 50 { return true }

        return false
    }

    /// Items sorted by aisle (for supermarket order).
    var itemsByAisle: [(aisle: String, items: [GroceryItem])] {
        let order = GroceryAisle.allCases.map { $0.rawValue }
        let grouped = Dictionary(grouping: items) { $0.aisle ?? "other" }
        return order.compactMap { key in
            guard let list = grouped[key], !list.isEmpty else { return nil }
            return (GroceryAisle(rawValue: key)?.displayName ?? key, list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
        }
    }

    private func load() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([GroceryItem].self, from: data) else { return }
        items = decoded
    }

    private func save() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        try? JSONEncoder().encode(items).write(to: url, options: .atomic)
    }
}
