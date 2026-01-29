# RecipeSnap Spec vs RecipeManager

Core purpose: **All-in-one recipe organizer and kitchen companion** — save, organize, and manage recipes from the web and social media into a personal digital cookbook.

---

## 📥 Recipe Capture & Import

| Feature | Status | Notes |
|--------|--------|-------|
| **Instant recipe capture** (Instagram, TikTok, YouTube, Pinterest, blogs, one tap) | ✅ Done | Share extension (TriplyWidgetExtension) + App Group; source tagging. |
| **Smart import from any link** (paste URL → clean recipe) | ✅ Done | URL paste in app; fetches og:description + JSON-LD; parses title/ingredients/steps. |
| **Photo / screenshot import** | ✅ Done | Vision OCR; parse photo into title/ingredients/steps; edit before save. |

---

## 📚 Recipe Library & Organization

| Feature | Status | Notes |
|--------|--------|-------|
| **Personal cookbook** (all recipes in one place) | ✅ Done | Recipe list, detail, edit; JSON store. |
| **Custom categories & tags** | ✅ Done | Tags on `Recipe`; category from share sheet; tag filter chips on list; TagsEditor in edit. |
| **Unlimited recipes (subscription)** | ❌ Not started | Requires IAP + limit logic (e.g. cap free tier). |

---

## 🛒 Grocery & Meal Planning

| Feature | Status | Notes |
|--------|--------|-------|
| **Smart grocery lists** (from recipe ingredients) | ✅ Done | GroceryManager; add from recipe; list by aisle. |
| **Lists sorted by aisle** | ✅ Done | GroceryAisle; itemsByAisle; heuristic from ingredient name. |
| **Meal planning** (daily/weekly) | ✅ Done | MealPlanManager; week view; assign recipe to day/meal; RecipePickerView. |

---

## 📊 Cooking Support

| Feature | Status | Notes |
|--------|--------|-------|
| **Nutrition info** (calories, protein, carbs, fats) | ✅ Done | NutritionInfo; estimateNutrition (keyword-based); shown in detail. |
| **Serving size adjustments** (rescale ingredients) | ✅ Done | baseServings; scaledIngredients(); serving stepper in detail. |
| **Step-by-step cooking UI** (screen awake) | ✅ Done | Cook Mode: full-screen steps, timers, next/back. |

---

## 🔁 Sync & Accessibility

| Feature | Status | Notes |
|--------|--------|-------|
| **Cloud sync** (iPhone, iPad, Mac/visionOS) | ❌ Not started | iCloud CloudKit or similar; shared container for app + extension. |

---

## 🔗 Sharing & Exporting

| Feature | Status | Notes |
|--------|--------|-------|
| **Share recipes / cookbooks** | ✅ Done | Share as text (ShareSheet); Copy recipe (pasteboard); Share as PDF. |
| **Export to PDF** | ✅ Done | generateRecipePDF; ShareSheet for PDF; scaled servings. |

---

## 🎯 Additional Tools

| Feature | Status | Notes |
|--------|--------|-------|
| **Keep original links** | ✅ Done | `sourceURL` on recipe; open in Safari. |
| **Multiple photos per recipe** | ✅ Done | additionalPhotoData; AdditionalPhotosEditor in edit; gallery in detail. |
| **Ingredient & step ordering** | ✅ Done | Edit view: reorder ingredients/steps. |

---

## 💰 Monetisation & IAP

| Feature | Status | Notes |
|--------|--------|-------|
| Unlimited Import / Social Packs / Full Upgrade | ❌ Not started | StoreKit 2; paywall; feature flags (e.g. recipe cap, grocery list). |

---

## Suggested implementation order

1. **Tags & categories UI** — Filter list by tag; add/edit tags on recipe; optional “Categories” screen.
2. **Grocery list** — “Add to grocery list” from recipe; screen showing combined ingredients (with aisle sorting later).
3. **Serving size** — Add `servings: Int` to `Recipe`; UI to change servings; rescale ingredient amounts (needs parsing “2 cups flour” → amount + unit).
4. **Export to PDF** — Single recipe → PDF for printing/sharing.
5. **Cloud sync** — Move store to CloudKit or NSUbiquitousKeyValueStore.
6. **IAP + limits** — Recipe cap for free; unlock with subscription/one-time.

---

## Summary

- **Done:** Capture (share, URL, photo), library, cook mode, original links, step/ingredient editing, tags & filter, grocery list (by aisle), meal plan, nutrition estimate, serving size & scaling, PDF export, share/copy as text, multiple photos, delete recipe (context menu), Settings (about + share-extension tips).
- **Remaining:** Cloud sync, IAP / recipe cap / paywall.

Use this as the roadmap; implement remaining features as needed.
