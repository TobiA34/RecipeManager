import Foundation

/// Placeholder nutrition info (can be extended with API or detailed DB).
struct NutritionInfo {
    var calories: Int?
    var proteinGrams: Double?
    var carbsGrams: Double?
    var fatGrams: Double?
}

/// Very rough estimate from ingredient lines (keyword-based; no real nutrition DB).
func estimateNutrition(from ingredients: [String]) -> NutritionInfo {
    var cal = 0.0
    var protein = 0.0
    var carbs = 0.0
    var fat = 0.0
    let lowercased = ingredients.map { $0.lowercased() }
    for ing in lowercased {
        if ing.contains("flour") || ing.contains("sugar") || ing.contains("rice") || ing.contains("pasta") || ing.contains("bread") { carbs += 25; cal += 100 }
        if ing.contains("oil") || ing.contains("butter") || ing.contains("cream") { fat += 14; cal += 120 }
        if ing.contains("chicken") || ing.contains("beef") || ing.contains("pork") || ing.contains("fish") || ing.contains("egg") { protein += 20; cal += 100 }
        if ing.contains("milk") || ing.contains("cheese") { protein += 8; fat += 5; cal += 80 }
        if ing.contains("bean") || ing.contains("lentil") { protein += 10; carbs += 15; cal += 100 }
    }
    return NutritionInfo(
        calories: cal > 0 ? Int(cal) : nil,
        proteinGrams: protein > 0 ? protein : nil,
        carbsGrams: carbs > 0 ? carbs : nil,
        fatGrams: fat > 0 ? fat : nil
    )
}
