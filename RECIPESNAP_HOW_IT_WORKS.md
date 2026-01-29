# How RecipeSnap Works (Exact Feature Flows)

This document describes **exactly** how each RecipeSnap feature works in the app, step by step. Copy as needed.

---

## 1. Share extension (save from Instagram, TikTok, Safari, etc.)

**Where:** TriplyWidgetExtension (Share Extension). User taps Share → RecipeSnap/Recipe Manager → Save.

1. **Extension opens**
   - Shows a card with: thumbnail (from shared image/video attachment, or placeholder icon), recipe title overlay (from compose text first line, or plain-text attachment, or URL-based label like "TikTok Video"), category chips (Appetizers, Bakery, Breakfast, Desserts, Main Dishes), and "Processing Recipe" progress.
   - Keyboard is hidden (hidden text field steals focus, then resigns).
   - Right bar button says "Save".

2. **User taps Save**
   - **URL source:** Extension gets URL from (in order): compose field text (if it contains a link), URL attachment, or plain-text attachment. It writes to App Group: `pendingImportURL`, `pendingImportText` (if any), `pendingImportCategory` (if user picked one). Then opens main app with `recipemanager://import?url=<encoded_url>`.
   - **Text only (no URL in attachments):** If compose or plain-text has content, it writes `pendingImportText` (and if that text contains a URL, also `pendingImportURL`) to App Group, then opens main app with a dummy URL so the app activates.

3. **Main app receives**
   - **If opened via URL:** `onOpenURL` runs → `handleIncomingURL(url)`. App reads App Group for `pendingImportText`, `pendingImportURL`, `pendingImportCategory`, clears those keys, then defers import one run loop: `DispatchQueue.main.async { store.importSharedRecipe(...) }`.
   - **If user opened app manually after sharing:** On scene phase `.active`, `processPendingImportIfNeeded()` runs, reads same App Group keys, clears them, and does the same deferred `importSharedRecipe(...)`.

4. **Import in main app**
   - `importSharedRecipe(titleHint:url:text:sourceBundleID:categoryTag:)` builds a recipe: title from titleHint / first line of text / URL-based name (e.g. "TikTok Video") / "New Recipe"; notes = text; parses text into ingredients/steps via `parseRecipeFromSharedText`; adds category as tag; sets `sourceURL` and `sourceType` (web, tiktok, instagram, etc.). Saves recipe and sets `lastImportedRecipeID`.
   - Optional: If Foundation Models (iOS 18+) is available, a background task re-parses text with AI and updates title/ingredients/steps.
   - If a URL exists: background task fetches page (URLSession) for og:description, og:title, og:image; updates recipe with parsed title/ingredients/steps/notes and thumbnail. If that yields nothing and URL is not social, WKWebView fallback fetches og:meta and thumbnail.

5. **Navigation to the new recipe**
   - ContentView observes `store.lastImportedRecipeID`. When it changes (and we’re not in the “Import from URL” sheet flow), it clears `lastImportedRecipeID`, sets `selectedTab = 0` (Recipes), then on the next run loop appends the recipe to `navigationPath` so the Recipes tab pushes **RecipeDetailView** for that recipe. User sees the app with the Recipes tab and the new recipe’s detail screen; detail updates when enrichment (title, thumbnail, ingredients) finishes because it uses `currentRecipe` from the store.

---

## 2. Import from URL (in-app paste link)

**Where:** Recipes tab → + → "Import from URL".

1. **User flow**
   - Sheet opens with a single field: "Recipe link" (URL). User pastes a link and taps "Import".

2. **On Import**
   - `importFromURL()` runs: sets `pendingNavigateFromURLImport = true`, calls `store.importSharedRecipe(titleHint: nil, url: url, text: nil, sourceBundleID: nil)` (same enrichment as share: URLSession then optional WKWebView for non-social), clears the field, sets `showingImportSheet = false` so the sheet dismisses.

3. **After sheet dismisses**
   - Sheet `onDismiss` runs → `navigateToLastImportedRecipeIfNeeded()`. If `pendingNavigateFromURLImport` is true, it clears it, gets the recipe by `store.lastImportedRecipeID`, clears `lastImportedRecipeID`, sets `selectedTab = 0`, then on the next run loop appends that recipe to `navigationPath`. User sees the Recipes tab and the new recipe’s detail screen with imported (and later enriched) information.

---

## 3. Scan from photo

**Where:** Recipes tab → + → "Scan from photo".

1. **User flow**
   - Sheet opens with PhotosPicker: "Choose a photo of a recipe". User picks an image.

2. **On pick**
   - `ImportFromPhotoSheet` loads image data, calls `store.parsePhotoForRecipe(uiImage)` (Vision OCR), then parses recognized text into title/ingredients/steps via `parseRecipeLines`. Builds a `Recipe` (title or "Scanned Recipe", ingredients, steps or ingredients-as-steps, thumbnailData = image data), closes the sheet, and sets `scannedRecipeForEdit` to that recipe.

3. **After close**
   - A sheet tied to `scannedRecipeForEdit` presents **EditRecipeView** for that recipe in create mode. User can edit and tap Save to add it to the library (no automatic push to detail; they stay in list and can tap the new recipe).

---

## 4. Add manually

**Where:** Recipes tab → + → "Add manually".

1. **User flow**
   - Sheet presents **EditRecipeView** with an empty `Recipe(title: "", sourceType: .manual)` in create mode. User fills title, source type, URL, base servings, photo, extra photos, tags, ingredients, steps, notes, and taps Save.

2. **On Save**
   - `store.add(toSave)` runs and the sheet dismisses. Recipe appears at top of list. No automatic navigation to detail.

---

## 5. Recipes tab (list and navigation)

**Where:** Main TabView, first tab ("Recipes").

1. **Content**
   - Navigation title: "Recipe Manager". Header text ("No more lost recipes", "All your recipes in one place", "Save from the web..."), search bar ("Find a saved recipe"), hero card ("Import recipes from anywhere" + "Paste link" button). If any recipe has tags, horizontal tag chips (All + tag names). If no recipes: empty state ("Never lose a recipe again"). Otherwise: list of **RecipeRow** (thumbnail, title, source icon/label, up to 2 tags).

2. **Toolbar**
   - Leading: Settings (gear). Trailing: + menu → "Import from URL", "Scan from photo", "Add manually".

3. **Interactions**
   - Tapping a row pushes **RecipeDetailView** for that recipe (navigationDestination). Long-press row → context menu → "Delete recipe" (removes from store).

4. **Filtering**
   - Search filters by title, notes, and ingredients text. Tag chip filters to recipes that have that tag (case-insensitive).

---

## 6. Recipe detail screen

**Where:** Pushed from Recipes list (or from import navigation above).

1. **Content (order)**
   - Header: thumbnail (if any), title, source type label, tags.
   - Servings: stepper (base from recipe); displayed ingredients use `scaledIngredients(servings:)` when servings ≠ base.
   - Ingredients list (bullets).
   - Steps: first 3 steps + "Start Cook Mode to see all steps."
   - Notes (if any).
   - Nutrition (estimated): calories, protein, carbs, fat from `estimateNutrition(from: ingredients)`.
   - More photos: horizontal scroll of `additionalPhotoData`.
   - Original link: tappable link to `sourceURL` if set.
   - Quick actions: Grocery, Meal plan, Share PDF.

2. **Toolbar**
   - Trailing: Menu (Start Cook Mode, Add to Grocery List, Share as PDF, Share as text, Copy recipe), Edit (pencil).

3. **Actions**
   - **Start Cook Mode:** Full-screen **CookModeView** (steps one-by-one, optional timers, next/back, dismiss).
   - **Add to Grocery List:** `grocery.addRecipe(currentRecipe)` (adds ingredients to grocery list by aisle).
   - **Share as PDF / Share as text:** ShareSheet with generated PDF or plain text (uses current servings for scaling).
   - **Copy recipe:** Puts `recipeAsPlainText(...)` on pasteboard, shows "Copied to clipboard" toast.
   - **Edit:** Sheet with **EditRecipeView** in edit mode; Save calls `store.update`.

Detail always shows **currentRecipe** = `store.recipes.first(where: { $0.id == recipe.id }) ?? recipe`, so when enrichment or edit updates the recipe in the store, the screen updates.

---

## 7. Grocery tab

**Where:** Second tab ("Grocery").

1. **Content**
   - **GroceryListView**: items grouped by aisle (GroceryManager heuristic from ingredient name). Each item: name, check/uncheck, swipe to delete.

2. **Adding**
   - From recipe detail: "Add to Grocery List" or quick action "Grocery" adds that recipe’s ingredients to the grocery list (by aisle).

---

## 8. Meal plan tab

**Where:** Third tab ("Meal Plan").

1. **Content**
   - **MealPlanView**: week view; each day has meal slots. User can assign a recipe to a slot via **RecipePickerView** / **MealPlanQuickAddSheet**.

2. **Adding**
   - From recipe detail: "Meal plan" quick action or menu opens **MealPlanQuickAddSheet** to pick day/meal and assign that recipe.

---

## 9. After any import: showing the app and imported information

- **Share extension or in-app URL import:** The app switches to the Recipes tab (`selectedTab = 0`) and pushes the new recipe’s detail view on the next run loop (`DispatchQueue.main.async { navigationPath.append(recipe) }`). So the user does **not** stay on the same screen: they see the app and the new recipe’s detail. The detail shows whatever is in the store at that moment (initial title/ingredients/notes from text or URL); when URL enrichment (or AI parse) finishes, the same detail view updates because it reads `currentRecipe` from the store.
- **Scan from photo / Add manually:** No automatic push; the new recipe appears at the top of the list and the user can tap it to open detail.

---

## 10. Technical details (for implementation reference)

- **App Group:** `group.com.tobiadegoroye.recipemanager` (main app and TriplyWidgetExtension). Used for `pendingImportURL`, `pendingImportText`, `pendingImportCategory`.
- **URL scheme:** `recipemanager` (host `import`, query `url`). Extension opens main app with `recipemanager://import?url=<encoded_url>`.
- **Persistence:** Recipes in main app stored in JSON file in app Documents (`RecipeManager`). Grocery and meal plan have their own managers/persistence.
- **Enrichment order:** Create recipe immediately → optional Foundation Models parse of text (iOS 18+) → URLSession og:description/title/image → if nothing and URL not social, WKWebView og:meta + image fetch. Thumbnail image then fetched via URLSession if we got an image URL.

---

You can copy this document to describe or replicate exactly how RecipeSnap works.
