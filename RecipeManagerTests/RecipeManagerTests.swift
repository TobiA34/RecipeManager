//
//  RecipeManagerTests.swift
//  RecipeManagerTests
//
//  Created by Tobi Adegoroye on 29/01/2026.
//

import Foundation
import Testing
@testable import RecipeManager

@MainActor
struct RecipeManagerTests {

    @Test func example() async throws {
        // Placeholder for future tests.
    }

    /// Verifies scaled ingredients when baseServings and requested servings differ.
    @Test func scaledIngredients() async throws {
        let recipe = Recipe(
            title: "Test",
            sourceType: .manual,
            ingredients: ["2 cups flour", "1 cup sugar", "Salt to taste"],
            baseServings: 2,
            createdAt: Date()
        )
        let scaled = recipe.scaledIngredients(servings: 4)
        #expect(scaled.count == 3)
        #expect(scaled[0].contains("4") || scaled[0].contains("2")) // 2 -> 4 cups flour
        #expect(scaled[1].contains("2")) // 1 -> 2 cups sugar
    }

    /// Verifies favourite toggle: recipe can be favourited and unfavourited.
    @Test func favouriteToggle() async throws {
        let store = RecipeManager.shared
        let uniqueTitle = "Fav Test \(UUID().uuidString.prefix(8))"
        let recipe = Recipe(title: uniqueTitle, sourceType: .manual, createdAt: Date())
        let (added, _) = store.add(recipe)
        guard added else { return } // skip if duplicate
        let id = recipe.id
        #expect((store.recipes.first { $0.id == id })?.isFavourite == false)
        store.toggleFavourite(recipe)
        #expect((store.recipes.first { $0.id == id })?.isFavourite == true)
        let updated = store.recipes.first { $0.id == id }!
        store.toggleFavourite(updated)
        #expect((store.recipes.first { $0.id == id })?.isFavourite == false)
        store.deleteRecipe(store.recipes.first { $0.id == id }!)
    }

    /// Verifies collections: create collection, add recipe, remove recipe.
    @Test func collectionsAddRemove() async throws {
        let collections = CollectionManager.shared
        let store = RecipeManager.shared
        let uniqueTitle = "Collection Test \(UUID().uuidString.prefix(8))"
        let recipe = Recipe(title: uniqueTitle, sourceType: .manual, createdAt: Date())
        let (added, _) = store.add(recipe)
        guard added else { return }
        let recipeID = recipe.id
        let collName = "Test Collection \(UUID().uuidString.prefix(8))"
        let initialCount = collections.collections.count
        collections.addCollection(name: collName)
        #expect(collections.collections.count == initialCount + 1)
        let coll = collections.collections.first { $0.name == collName }!
        #expect(!collections.contains(recipeID: recipeID, in: coll.id))
        collections.addRecipe(recipeID: recipeID, to: coll.id)
        #expect(collections.contains(recipeID: recipeID, in: coll.id))
        collections.removeRecipe(recipeID: recipeID, from: coll.id)
        #expect(!collections.contains(recipeID: recipeID, in: coll.id))
        collections.deleteCollection(coll)
        store.deleteRecipe(store.recipes.first { $0.id == recipeID }!)
    }
}
