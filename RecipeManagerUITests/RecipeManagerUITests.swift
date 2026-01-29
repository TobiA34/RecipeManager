//
//  RecipeManagerUITests.swift
//  RecipeManagerUITests
//
//  Created by Tobi Adegoroye on 29/01/2026.
//

import XCTest

final class RecipeManagerUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
    }

    /// Verifies Recipes tab: title, empty state or list, add menu, settings.
    @MainActor
    func testRecipesTabFlow() throws {
        let app = XCUIApplication()
        app.launch()

        // Recipes tab is selected by default; navigation title "Recipe Manager"
        XCTAssertTrue(app.navigationBars["Recipe Manager"].waitForExistence(timeout: 3))

        // Add button (plus) exists
        XCTAssertTrue(app.buttons["Add or import recipe"].waitForExistence(timeout: 2))

        // Settings (gear) exists
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 2))

        // Either empty state text or recipe list
        let emptyText = app.staticTexts["Never lose a recipe again"]
        let pasteLink = app.buttons["Paste link"]
        XCTAssertTrue(emptyText.waitForExistence(timeout: 2) || pasteLink.waitForExistence(timeout: 2))
    }

    /// Verifies Grocery and Meal Plan tabs are reachable.
    @MainActor
    func testGroceryAndMealPlanTabsExist() throws {
        let app = XCUIApplication()
        app.launch()

        // Tap Grocery tab
        app.tabBars.buttons["Grocery"].tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 2))

        // Tap Meal Plan tab
        app.tabBars.buttons["Meal Plan"].tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 2))

        // Back to Recipes
        app.tabBars.buttons["Recipes"].tap()
        XCTAssertTrue(app.navigationBars["Recipe Manager"].waitForExistence(timeout: 2))
    }

    /// Verifies Add manually flow: open sheet, cancel.
    @MainActor
    func testAddManuallySheetOpens() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["Add or import recipe"].tap()
        app.buttons["Add manually"].tap()

        // Edit sheet: "New Recipe" or "Edit Recipe" title, Cancel button
        let cancelExists = app.buttons["Cancel"].waitForExistence(timeout: 2)
        XCTAssertTrue(cancelExists)

        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Recipe Manager"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
