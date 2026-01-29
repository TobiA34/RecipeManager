import Foundation
import SwiftUI
import Combine

/// A single day/meal slot in the meal plan (e.g. Monday dinner).
struct MealPlanSlot: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date // Calendar start of day
    var mealLabel: String // e.g. "Breakfast", "Lunch", "Dinner"
    var recipeID: UUID?
    var createdAt: Date = Date()
}

@MainActor
final class MealPlanManager: ObservableObject {
    @Published private(set) var slots: [MealPlanSlot] = []
    static let shared = MealPlanManager()
    private let fileName = "mealplan.json"

    private init() {
        load()
    }

    private static let mealLabels = ["Breakfast", "Lunch", "Dinner", "Snack"]

    /// Get or create slots for the next 7 days.
    func slotsForWeek(starting from: Date = Date()) -> [(date: Date, label: String, slot: MealPlanSlot?)] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: from)
        var result: [(Date, String, MealPlanSlot?)] = []
        for dayOffset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: start) else { continue }
            for label in Self.mealLabels {
                let slot = slots.first { cal.isDate($0.date, inSameDayAs: day) && $0.mealLabel == label }
                result.append((day, label, slot))
            }
        }
        return result
    }

    /// Get slots grouped by day for a given week.
    func weekSlots(starting from: Date = Date()) -> [(date: Date, slots: [MealPlanSlot])] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: from)
        return (0..<7).compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
            let daySlots = slots.filter { cal.isDate($0.date, inSameDayAs: day) }
            return (day, daySlots.sorted { Self.mealLabels.firstIndex(of: $0.mealLabel) ?? 0 < Self.mealLabels.firstIndex(of: $1.mealLabel) ?? 0 })
        }
    }

    func assignRecipe(recipeID: UUID?, to date: Date, mealLabel: String) {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: date)
        if let idx = slots.firstIndex(where: { cal.isDate($0.date, inSameDayAs: dayStart) && $0.mealLabel == mealLabel }) {
            if let rid = recipeID {
                slots[idx].recipeID = rid
            } else {
                slots.remove(at: idx)
            }
        } else if let rid = recipeID {
            slots.append(MealPlanSlot(date: dayStart, mealLabel: mealLabel, recipeID: rid))
        }
        save()
    }

    func slot(for date: Date, mealLabel: String) -> MealPlanSlot? {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: date)
        return slots.first { cal.isDate($0.date, inSameDayAs: dayStart) && $0.mealLabel == mealLabel }
    }

    private func load() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([MealPlanSlot].self, from: data) else { return }
        slots = decoded
    }

    private func save() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
        try? JSONEncoder().encode(slots).write(to: url, options: .atomic)
    }
}
