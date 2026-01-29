import Foundation
import SwiftUI
import Combine
import Vision
import UIKit
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Basic domain model representing a recipe captured from the web or social media.
struct Recipe: Identifiable, Codable, Hashable {
    enum SourceType: String, Codable, CaseIterable {
        case manual
        case web
        case instagram
        case tiktok
        case youtube
        case pinterest
        case other
    }

    struct Step: Identifiable, Codable, Hashable {
        var id: UUID = UUID()
        var text: String
        /// Optional duration in minutes for cook mode timers.
        var estimatedMinutes: Int?
    }

    var id: UUID = UUID()
    var title: String
    var sourceURL: URL?
    var sourceType: SourceType
    var notes: String
    /// Plain-text list of ingredients.
    var ingredients: [String] = []
    /// Ordered steps for cook mode.
    var steps: [Step] = []
    /// User-defined tags used for filtering and organization (e.g. “Dinner”, “Vegan”).
    var tags: [String] = []
    /// Optional thumbnail image data (small photo for the recipe card).
    var thumbnailData: Data? = nil
    /// Additional photos (e.g. step-by-step visuals).
    var additionalPhotoData: [Data] = []
    /// Servings the recipe is written for (used for scaling).
    var baseServings: Int = 1
    var createdAt: Date
    /// User favourited this recipe (shown in Favourites and with heart in list).
    var isFavourite: Bool = false

    init(
        id: UUID = UUID(),
        title: String,
        sourceURL: URL? = nil,
        sourceType: SourceType = .manual,
        notes: String = "",
        ingredients: [String] = [],
        steps: [Step] = [],
        tags: [String] = [],
        thumbnailData: Data? = nil,
        additionalPhotoData: [Data] = [],
        baseServings: Int = 1,
        createdAt: Date = Date(),
        isFavourite: Bool = false
    ) {
        self.id = id
        self.title = title
        self.sourceURL = sourceURL
        self.sourceType = sourceType
        self.notes = notes
        self.ingredients = ingredients
        self.steps = steps
        self.tags = tags
        self.thumbnailData = thumbnailData
        self.additionalPhotoData = additionalPhotoData
        self.baseServings = baseServings
        self.createdAt = createdAt
        self.isFavourite = isFavourite
    }

    enum CodingKeys: String, CodingKey {
        case id, title, sourceURL, sourceType, notes, ingredients, steps, tags
        case thumbnailData, additionalPhotoData, baseServings, createdAt, isFavourite
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        sourceURL = try c.decodeIfPresent(URL.self, forKey: .sourceURL)
        sourceType = try c.decode(SourceType.self, forKey: .sourceType)
        notes = try c.decode(String.self, forKey: .notes)
        ingredients = try c.decodeIfPresent([String].self, forKey: .ingredients) ?? []
        steps = try c.decodeIfPresent([Step].self, forKey: .steps) ?? []
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        thumbnailData = try c.decodeIfPresent(Data.self, forKey: .thumbnailData)
        additionalPhotoData = try c.decodeIfPresent([Data].self, forKey: .additionalPhotoData) ?? []
        baseServings = try c.decodeIfPresent(Int.self, forKey: .baseServings) ?? 1
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        isFavourite = try c.decodeIfPresent(Bool.self, forKey: .isFavourite) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(sourceURL, forKey: .sourceURL)
        try c.encode(sourceType, forKey: .sourceType)
        try c.encode(notes, forKey: .notes)
        try c.encode(ingredients, forKey: .ingredients)
        try c.encode(steps, forKey: .steps)
        try c.encode(tags, forKey: .tags)
        try c.encode(thumbnailData, forKey: .thumbnailData)
        try c.encode(additionalPhotoData, forKey: .additionalPhotoData)
        try c.encode(baseServings, forKey: .baseServings)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(isFavourite, forKey: .isFavourite)
    }

    /// Ingredients scaled for a given number of servings (best-effort amount parsing).
    func scaledIngredients(servings: Int) -> [String] {
        guard servings != baseServings, baseServings > 0, servings > 0 else { return ingredients }
        let factor = Double(servings) / Double(baseServings)
        return ingredients.map { scaleIngredientLine($0, factor: factor) }
    }
}

private func scaleIngredientLine(_ line: String, factor: Double) -> String {
    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return line }
    let numPrefix = trimmed.prefix(while: { $0.isNumber || $0 == "." || $0 == "/" || $0 == " " })
    let numPart = String(numPrefix).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !numPart.isEmpty, let val = parseAmount(numPart), val > 0 else { return line }
    let scaled = val * factor
    let restStart = trimmed.dropFirst(numPrefix.count)
    let rest = restStart.trimmingCharacters(in: .whitespacesAndNewlines)
    return formatScaledAmount(scaled) + (rest.isEmpty ? "" : " " + rest)
}

private func parseAmount(_ s: String) -> Double? {
    let s = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if let d = Double(s) { return d }
    let parts = s.split(separator: "/")
    if parts.count == 2, let n = Double(parts[0].trimmingCharacters(in: .whitespaces)), let d = Double(parts[1].trimmingCharacters(in: .whitespaces)), d > 0 {
        return n / d
    }
    return nil
}

private func formatScaledAmount(_ v: Double) -> String {
    if v.truncatingRemainder(dividingBy: 1) == 0 { return String(Int(v)) }
    if abs(v - floor(v) - 0.5) < 0.1 { return String(Int(floor(v))) + " 1/2" }
    if abs(v - floor(v) - 0.25) < 0.1 { return String(Int(floor(v))) + " 1/4" }
    if abs(v - floor(v) - 0.75) < 0.1 { return String(Int(floor(v))) + " 3/4" }
    return String(format: "%.1f", v)
}

/// Lightweight recipe entry for sharing with the share extension (id + title only).
struct RecipeListEntry: Codable {
    let id: String
    let title: String
}

/// Simple file-based store so it works both in the main app and (later) from extensions via an app-group container.
@MainActor
final class RecipeManager: ObservableObject {
    @Published private(set) var recipes: [Recipe] = []
    /// Set when a recipe is added via share/URL import so the UI can navigate to it.
    @Published var lastImportedRecipeID: UUID?
    /// Set by app when share extension opened with no URL/text (e.g. TikTok share); UI should show "Paste link" sheet.
    @Published var showPasteLinkFromShare: Bool = false
    /// When true, UI should switch to the Grocery tab (e.g. after "Add to Grocery List").
    @Published private(set) var switchToGroceryTab: Bool = false

    static let shared = RecipeManager()

    private let fileName = "recipes.json"

    private init() {
        Task {
            await load()
        }
    }

    // MARK: - Public API

    /// Add a recipe if it's not a duplicate. Returns (true, recipe) when added, (false, existing) when duplicate.
    /// Duplicate = same sourceURL (when both have URL), or same normalized title when both have no URL.
    func add(_ recipe: Recipe) -> (added: Bool, recipe: Recipe) {
        if let url = recipe.sourceURL,
           let existing = recipes.first(where: { $0.sourceURL == url }) {
            return (false, existing)
        }
        let normalizedTitle = recipe.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if recipe.sourceURL == nil,
           let existing = recipes.first(where: {
               $0.sourceURL == nil && $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle
           }) {
            return (false, existing)
        }
        recipes.insert(recipe, at: 0)
        save()
        return (true, recipe)
    }

    func update(_ recipe: Recipe) {
        guard let index = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        recipes[index] = recipe
        save()
    }

    func delete(at offsets: IndexSet) {
        recipes.remove(atOffsets: offsets)
        save()
    }

    /// Delete a recipe by reference (e.g. from swipe or context menu).
    func deleteRecipe(_ recipe: Recipe) {
        recipes.removeAll { $0.id == recipe.id }
        save()
    }

    /// Toggle favourite state for a recipe.
    func toggleFavourite(_ recipe: Recipe) {
        guard let index = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        recipes[index].isFavourite.toggle()
        save()
    }

    /// If this recipe has long notes that look like a raw caption (ingredients + method in one block)
    /// parse notes into structured fields and clear the dump.
    /// Call when displaying a recipe so the detail view shows clean Ingredients and Method sections.
    func parseNotesIntoStructuredIfNeeded(_ recipe: Recipe) {
        let notes = recipe.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard notes.count > 80 else { return }
        let looksLikeDump = notesLooksLikeRecipeDump(notes)
        let hasLittleStructure = recipe.ingredients.isEmpty || recipe.steps.isEmpty
        guard looksLikeDump || hasLittleStructure else { return }
        let parsed = parseRecipeFromSharedText(recipe.notes)
        let gotIngredients = !parsed.ingredients.isEmpty
        let gotSteps = !parsed.steps.isEmpty
        guard gotIngredients || gotSteps else { return }
        var updated = recipe
        if gotIngredients { updated.ingredients = parsed.ingredients }
        if gotSteps { updated.steps = parsed.steps }
        updated.notes = ""
        update(updated)
    }

    private func notesLooksLikeRecipeDump(_ notes: String) -> Bool {
        let t = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 120 else { return false }
        let lower = t.lowercased()
        let hasIngredientLike = lower.contains("g ") || lower.contains("tbsp") || lower.contains("ml ") || lower.contains("cup")
        let hasStepLike = lower.contains("fry") || lower.contains("add ") || lower.contains("heat") || lower.contains("until ") || lower.contains("mix")
        return hasIngredientLike && hasStepLike
    }

    /// Clear the last-imported recipe ID after the UI has navigated to it.
    func clearLastImportedRecipeID() {
        lastImportedRecipeID = nil
    }

    /// Request that the UI switch to the Grocery tab (e.g. after "Add to Grocery List").
    func requestSwitchToGroceryTab() {
        switchToGroceryTab = true
    }

    /// Clear the switch-to-grocery flag after the UI has switched.
    func clearSwitchToGroceryTab() {
        switchToGroceryTab = false
    }

    /// Create and save a recipe coming from an iOS Share Extension.
    /// categoryTag: optional category chosen in the share extension (e.g. "Main Dishes").
    func importSharedRecipe(
        titleHint: String?,
        url: URL?,
        text: String?,
        sourceBundleID: String?,
        categoryTag: String? = nil
    ) {
        let sourceType = Self.inferSourceType(from: sourceBundleID, url: url)

        let primaryTitle: String? =
            titleHint ??
            text?.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespacesAndNewlines) ??
            (url.map { Self.titleForURL($0) }) ??
            url?.lastPathComponent.replacingOccurrences(of: "-", with: " ")

        let title = (primaryTitle?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? "New Recipe"

        let rawText = text ?? ""

        // If we have shared text (e.g. from video caption), parse into title, ingredients, steps.
        var initialTitle = title
        var initialIngredients: [String] = []
        var initialSteps: [Recipe.Step] = []
        var notesToStore = rawText
        if let text = text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let parsed = parseRecipeFromSharedText(text)
            if let t = parsed.title, !t.isEmpty { initialTitle = t }
            initialIngredients = parsed.ingredients
            initialSteps = parsed.steps
            // Don't store raw caption in notes when we successfully parsed structure — keeps detail view clean.
            if !parsed.ingredients.isEmpty || !parsed.steps.isEmpty {
                notesToStore = ""
            }
        }

        var tags: [String] = []
        if let cat = categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !cat.isEmpty {
            tags.append(cat)
        }

        let recipe = Recipe(
            title: initialTitle ?? "New Recipe",
            sourceURL: url,
            sourceType: sourceType,
            notes: notesToStore,
            ingredients: initialIngredients,
            steps: initialSteps,
            tags: tags,
            createdAt: Date()
        )

        let (_, addedOrExisting) = add(recipe)
        lastImportedRecipeID = addedOrExisting.id

        // If Apple Foundation Models are available, try a richer structured parse of the shared text.
        #if canImport(FoundationModels)
        if let text = text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if #available(iOS 18.0, macOS 15.0, *) {
                Task.detached { [weak self] in
                    guard let self else { return }
                    guard let aiParsed = try? await parseRecipeFromSharedTextUsingFoundationModels(text) else { return }

                    await MainActor.run {
                        var updated = recipe

                        if let parsedTitle = aiParsed.title,
                           !parsedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            updated.title = parsedTitle
                        }

                        if !aiParsed.ingredients.isEmpty {
                            updated.ingredients = aiParsed.ingredients
                        }

                        if !aiParsed.steps.isEmpty {
                            updated.steps = aiParsed.steps
                        }

                        self.update(updated)
                    }
                }
            }
        }
        #endif

        // Enrich with title/description/thumbnail: try URLSession first (fast, works for many sites).
        guard let url else { return }

        let hadNoText = text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            // 1) URLSession fetch + scrape: og:meta and JSON-LD Recipe from same HTML (recipe blogs).
            let (pageDesc, pageTitle, pageImageData, scrapedRecipe) = await fetchPageAndScrapeRecipe(from: url)
            let gotSomething = (pageDesc != nil && !(pageDesc?.isEmpty ?? true)) || (pageTitle != nil && !(pageTitle?.isEmpty ?? true)) || pageImageData != nil || (scrapedRecipe != nil && (!(scrapedRecipe?.ingredients.isEmpty ?? true) || !(scrapedRecipe?.steps.isEmpty ?? true)))

            await MainActor.run {
                var updated = recipe
                if let idx = self.recipes.firstIndex(where: { $0.id == recipe.id }) {
                    updated = self.recipes[idx]
                }
                // Prefer scraped JSON-LD recipe (structured ingredients/steps) when present.
                if let scraped = scrapedRecipe, !scraped.ingredients.isEmpty || !scraped.steps.isEmpty {
                    if let t = scraped.title, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { updated.title = t }
                    if !scraped.ingredients.isEmpty { updated.ingredients = scraped.ingredients }
                    if !scraped.steps.isEmpty { updated.steps = scraped.steps }
                    if updated.notes.isEmpty, let desc = pageDesc, !desc.isEmpty { updated.notes = desc }
                } else if hadNoText, let desc = pageDesc, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let parsed = parseRecipeFromSharedText(desc)
                    if let t = parsed.title, !t.isEmpty { updated.title = t }
                    if !parsed.ingredients.isEmpty { updated.ingredients = parsed.ingredients }
                    if !parsed.steps.isEmpty { updated.steps = parsed.steps }
                    if !parsed.ingredients.isEmpty || !parsed.steps.isEmpty { updated.notes = "" }
                    else if updated.notes.isEmpty { updated.notes = desc }
                }
                if let pageTitle = pageTitle, !pageTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   (updated.title.isEmpty || updated.title == "New Recipe") {
                    updated.title = pageTitle
                }
                if let imageData = pageImageData { updated.thumbnailData = imageData }
                self.update(updated)
            }

            // 2) TikTok: try official oEmbed API first (no auth, returns title/caption + thumbnail).
            let host = (url.host ?? "").lowercased()
            let isTikTok = host.contains("tiktok")
            var tiktokApplied = false
            if isTikTok {
                let (ttTitle, ttDesc, ttAuthor, ttThumbURL) = await fetchTikTokVideoInfo(url: url)
                if ttTitle != nil || ttDesc != nil || ttThumbURL != nil {
                    await MainActor.run {
                        var updated = recipe
                        if let idx = self.recipes.firstIndex(where: { $0.id == recipe.id }) { updated = self.recipes[idx] }
                        let genericTitle = updated.title.isEmpty || updated.title == "New Recipe" || updated.title == "TikTok Video"
                        if let t = ttTitle, !t.isEmpty, genericTitle { updated.title = t }
                        if hadNoText, let desc = ttDesc, !desc.isEmpty {
                            let parsed = parseRecipeFromSharedText(desc)
                            if let pt = parsed.title, !pt.isEmpty, genericTitle { updated.title = pt }
                            if !parsed.ingredients.isEmpty { updated.ingredients = parsed.ingredients }
                            if !parsed.steps.isEmpty { updated.steps = parsed.steps }
                            if !parsed.ingredients.isEmpty || !parsed.steps.isEmpty {
                                updated.notes = ttAuthor.map { "By @\($0)" } ?? ""
                            } else if updated.notes.isEmpty { updated.notes = desc }
                        }
                        if let author = ttAuthor, !author.isEmpty, updated.notes.isEmpty { updated.notes = "By @\(author)" }
                        self.update(updated)
                    }
                    if let thumbURLString = ttThumbURL, let thumbURL = URL(string: thumbURLString.hasPrefix("http") ? thumbURLString : "https:" + thumbURLString) {
                        if let imageData = try? await URLSession.shared.data(from: thumbURL).0 {
                            await MainActor.run {
                                var r = recipe
                                if let idx = self.recipes.firstIndex(where: { $0.id == recipe.id }) { r = self.recipes[idx] }
                                r.thumbnailData = imageData
                                self.update(r)
                            }
                        }
                    }
                    tiktokApplied = true
                }
            }

            // 3) For other social or when URLSession/TikTok oEmbed got nothing: use WKWebView to get og:title / og:description.
            let isSocial = host.contains("tiktok") || host.contains("instagram") || host.contains("youtube") || host.contains("youtu.be") || host.contains("pinterest") || host.contains("twitter") || host.contains("x.com") || host.contains("facebook") || host.contains("fb.")
            if (!gotSomething || isSocial) && (!isTikTok || !tiktokApplied) {
                Task { @MainActor in
                    let (wd, wt, imageURLString) = await fetchOGMetaWithWebView(url: url)
                    var updated = recipe
                    if let idx = self.recipes.firstIndex(where: { $0.id == recipe.id }) { updated = self.recipes[idx] }
                    let genericTitle = updated.title.isEmpty || updated.title == "New Recipe" || updated.title == "TikTok Video" || updated.title == "Instagram" || updated.title == "YouTube Video"
                    if let desc = wd, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        if hadNoText {
                            let parsed = parseRecipeFromSharedText(desc)
                            if let t = parsed.title, !t.isEmpty { updated.title = t }
                            if !parsed.ingredients.isEmpty { updated.ingredients = parsed.ingredients }
                            if !parsed.steps.isEmpty { updated.steps = parsed.steps }
                            if !parsed.ingredients.isEmpty || !parsed.steps.isEmpty { updated.notes = "" }
                            else if updated.notes.isEmpty { updated.notes = desc }
                        } else if updated.notes.isEmpty {
                            updated.notes = desc
                        }
                    }
                    if let t = wt, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, genericTitle { updated.title = t }
                    self.update(updated)
                    if let imageURLString = imageURLString,
                       let imageURL = URL(string: imageURLString.hasPrefix("http") ? imageURLString : "https:" + imageURLString) {
                        Task.detached(priority: .utility) {
                            guard let imageData = try? await URLSession.shared.data(from: imageURL).0 else { return }
                            await MainActor.run {
                                var r = recipe
                                if let idx = self.recipes.firstIndex(where: { $0.id == recipe.id }) { r = self.recipes[idx] }
                                r.thumbnailData = imageData
                                self.update(r)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Persistence

    private static let appGroupID = "group.com.tobiadegoroye.recipemanager"
    private static let recipeListFileName = "recipe_list.json"

    private func load() async {
        let url = storageURL()
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([Recipe].self, from: data)
            await MainActor.run {
                self.recipes = decoded.sorted(by: { $0.createdAt > $1.createdAt })
                self.writeRecipeListToAppGroup()
            }
        } catch {
            // In a real app you might log this; for now we fail silently.
        }
    }

    private func save() {
        let url = storageURL()
        do {
            let data = try JSONEncoder().encode(recipes)
            try data.write(to: url, options: [.atomic])
            writeRecipeListToAppGroup()
        } catch {
            // Silent failure to avoid crashing; consider logging.
        }
    }

    /// Write a lightweight list (id, title) to the App Group so the share extension can show "Your recipes".
    private func writeRecipeListToAppGroup() {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) else { return }
        let listURL = container.appendingPathComponent(Self.recipeListFileName)
        let entries = recipes.map { RecipeListEntry(id: $0.id.uuidString, title: $0.title) }
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: listURL, options: [.atomic])
        } catch {
            // Extension will show empty list if write fails.
        }
    }

    // MARK: - Helpers

    /// Friendly title when we only have a URL (e.g. "TikTok Video", "Instagram").
    private static func titleForURL(_ url: URL) -> String {
        let host = (url.host ?? "").lowercased()
        if host.contains("tiktok") { return "TikTok Video" }
        if host.contains("instagram") { return "Instagram" }
        if host.contains("youtube") || host.contains("youtu.be") { return "YouTube Video" }
        if host.contains("pinterest") { return "Pinterest" }
        if host.contains("twitter") || host.contains("x.com") { return "Post" }
        if host.contains("facebook") || host.contains("fb.") { return "Facebook" }
        let path = url.lastPathComponent
        if !path.isEmpty, path != "/", !path.hasPrefix("video") { return path.replacingOccurrences(of: "-", with: " ") }
        return host.isEmpty ? "Link" : host
    }

    private static func inferSourceType(from bundleID: String?, url: URL?) -> Recipe.SourceType {
        if let bundleID = bundleID?.lowercased() {
            if bundleID.contains("instagram") { return .instagram }
            if bundleID.contains("tiktok") { return .tiktok }
            if bundleID.contains("youtube") || bundleID.contains("google.ios.youtube") { return .youtube }
            if bundleID.contains("pinterest") { return .pinterest }
        }

        if let host = url?.host?.lowercased() {
            if host.contains("instagram.com") { return .instagram }
            if host.contains("tiktok.com") { return .tiktok }
            if host.contains("youtube.com") || host.contains("youtu.be") { return .youtube }
            if host.contains("pinterest.") { return .pinterest }
            return .web
        }

        return .other
    }

    private func storageURL() -> URL {
        // This lives in the app's documents directory for now.
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return urls[0].appendingPathComponent(fileName)
    }
}

// MARK: - Automatic recipe import from URL

/// Result of parsing a recipe from URL or photo; used to build a `Recipe`.
struct ParsedRecipe {
    var title: String?
    var ingredients: [String]
    var steps: [Recipe.Step]
}

// MARK: - TikTok oEmbed API (public, no auth – title, author, thumbnail)

private struct TikTokOEmbedResponse: Codable {
    let title: String?
    let authorName: String?
    let authorUrl: String?
    let thumbnailUrl: String?
    let thumbnailWidth: Int?
    let thumbnailHeight: Int?
    let html: String?
    let providerName: String?
}

/// Fetch TikTok video metadata via official oEmbed API. No authentication required.
/// Returns title (video caption), author name, and thumbnail URL. Use for TikTok URLs before WKWebView fallback.
private func fetchTikTokVideoInfo(url: URL) async -> (title: String?, description: String?, authorName: String?, thumbnailURL: String?) {
    let host = (url.host ?? "").lowercased()
    guard host.contains("tiktok") else { return (nil, nil, nil, nil) }
    guard var comp = URLComponents(string: "https://www.tiktok.com/oembed") else { return (nil, nil, nil, nil) }
    comp.queryItems = [URLQueryItem(name: "url", value: url.absoluteString)]
    guard let oembedURL = comp.url else { return (nil, nil, nil, nil) }
    var request = URLRequest(url: oembedURL)
    request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(TikTokOEmbedResponse.self, from: data)
        let title = decoded.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let author = decoded.authorName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let thumb = decoded.thumbnailUrl?.trimmingCharacters(in: .whitespacesAndNewlines)
        let description = title
        return (title, description, author, thumb?.isEmpty == false ? thumb : nil)
    } catch {
        return (nil, nil, nil, nil)
    }
}

/// Fetch page once, then scrape og:meta and JSON-LD Recipe from the same HTML.
/// Returns description, title, image data, and structured recipe (ingredients/steps) when the page has JSON-LD Recipe schema.
private func fetchPageAndScrapeRecipe(from url: URL) async -> (description: String?, title: String?, imageData: Data?, parsedRecipe: ParsedRecipe?) {
    var request = URLRequest(url: url)
    request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
    request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else { return (nil, nil, nil, nil) }
        let desc = extractOGDescription(from: html) ?? extractTwitterDescription(from: html)
        let title = extractOGTitle(from: html) ?? extractTwitterTitle(from: html)
        let imageURLString = extractOGImage(from: html) ?? extractTwitterImage(from: html)
        let parsedRecipe = parseJsonLDRecipe(fromHTML: html)
        var imageData: Data?
        if let imageURLString = imageURLString,
           let imageURL = URL(string: imageURLString.hasPrefix("http") ? imageURLString : "https:" + imageURLString) {
            var imgRequest = URLRequest(url: imageURL)
            imgRequest.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
            imageData = try? await URLSession.shared.data(for: imgRequest).0
        }
        return (desc, title, imageData, parsedRecipe)
    } catch {
        return (nil, nil, nil, nil)
    }
}

private func extractMetaContent(html: String, propertyName: String) -> String? {
    let patterns = [
        "<meta[^>]+property=[\"']\(propertyName)[\"'][^>]+content=[\"']([^\"']*)[\"']",
        "<meta[^>]+content=[\"']([^\"']*)[\"'][^>]+property=[\"']\(propertyName)[\"']",
        "<meta[^>]+name=[\"']\(propertyName)[\"'][^>]+content=[\"']([^\"']*)[\"']",
        "<meta[^>]+content=[\"']([^\"']*)[\"'][^>]+name=[\"']\(propertyName)[\"']"
    ]
    for pattern in patterns {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { continue }
        let range = NSRange(html.startIndex..., in: html)
        if let match = regex.firstMatch(in: html, options: [], range: range),
           match.numberOfRanges > 1,
           let contentRange = Range(match.range(at: 1), in: html) {
            return String(html[contentRange])
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    return nil
}

private func extractOGDescription(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "og:description")
}

private func extractOGTitle(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "og:title")
}

private func extractOGImage(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "og:image")
}

private func extractTwitterDescription(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "twitter:description")
}

private func extractTwitterTitle(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "twitter:title")
}

private func extractTwitterImage(from html: String) -> String? {
    extractMetaContent(html: html, propertyName: "twitter:image")
}

/// Best-effort HTML parser that looks for JSON-LD \"Recipe\" data on the page
/// and converts it into ingredients and steps.
private func fetchAndParseRecipe(from url: URL) async -> ParsedRecipe? {
    do {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else { return nil }
        return parseJsonLDRecipe(fromHTML: html)
    } catch {
        return nil
    }
}

private func parseJsonLDRecipe(fromHTML html: String) -> ParsedRecipe? {
    // Find <script type=\"application/ld+json\"> blocks.
    let pattern = "<script[^>]*type=\\\"application/ld\\+json\\\"[^>]*>([\\s\\S]*?)</script>"

    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
        return nil
    }

    let range = NSRange(location: 0, length: (html as NSString).length)
    let matches = regex.matches(in: html, options: [], range: range)

    for match in matches {
        guard match.numberOfRanges >= 2 else { continue }
        let jsonRange = match.range(at: 1)
        guard let substringRange = Range(jsonRange, in: html) else { continue }
        let jsonString = String(html[substringRange])

        // Some sites wrap multiple JSON objects in an array; try both.
        if let parsed = parseRecipeJsonLD(jsonString: jsonString) {
            return parsed
        }
    }

    return nil
}

private func parseRecipeJsonLD(jsonString: String) -> ParsedRecipe? {
    guard let data = jsonString.data(using: .utf8) else { return nil }

    func extract(from dict: [String: Any]) -> ParsedRecipe? {
        // Only care about objects where @type contains \"Recipe\".
        if !jsonHasRecipeType(dict) { return nil }

        let title = dict["name"] as? String

        var ingredients: [String] = []
        if let ing = dict["recipeIngredient"] as? [String] {
            ingredients = ing
        }

        var steps: [Recipe.Step] = []
        if let instArray = dict["recipeInstructions"] as? [[String: Any]] {
            let texts = instArray.compactMap { $0["text"] as? String }
            steps = texts.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
        } else if let instStrings = dict["recipeInstructions"] as? [String] {
            steps = instStrings.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
        } else if let instString = dict["recipeInstructions"] as? String {
            let parts = instString
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            steps = parts.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
        }

        if ingredients.isEmpty && steps.isEmpty {
            return nil
        }

        return ParsedRecipe(title: title, ingredients: ingredients, steps: steps)
    }

    do {
        let json = try JSONSerialization.jsonObject(with: data, options: [])

        if let dict = json as? [String: Any] {
            return extract(from: dict)
        } else if let array = json as? [[String: Any]] {
            for item in array {
                if let parsed = extract(from: item) {
                    return parsed
                }
            }
        }
    } catch {
        return nil
    }

    return nil
}

private func jsonHasRecipeType(_ dict: [String: Any]) -> Bool {
    if let type = dict["@type"] as? String {
        return type.lowercased().contains("recipe")
    }
    if let types = dict["@type"] as? [String] {
        return types.contains(where: { $0.lowercased().contains("recipe") })
    }
    return false
}


// MARK: - Automatic recipe import from photo (OCR)

extension RecipeManager {
    /// Parse a photo into title, ingredients, and steps (Vision OCR). Call from UI to show/edit before saving.
    func parsePhotoForRecipe(_ image: UIImage) async -> ParsedRecipe? {
        await parseRecipeFromImage(image)
    }

    /// Create and add a recipe from scanned photo (used if you don’t need the edit step).
    func importFromPhoto(_ image: UIImage) {
        Task.detached { [weak self] in
            guard let self else { return }
            guard let parsed = await parseRecipeFromImage(image) else { return }

            await MainActor.run {
                let title = parsed.title?.trimmingCharacters(in: .whitespacesAndNewlines)
                let recipe = Recipe(
                    title: (title?.isEmpty == false ? title! : "Scanned Recipe"),
                    sourceURL: nil,
                    sourceType: .other,
                    notes: "",
                    ingredients: parsed.ingredients,
                    steps: parsed.steps.isEmpty
                        ? parsed.ingredients.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
                        : parsed.steps,
                    createdAt: Date()
                )
                self.add(recipe)
            }
        }
    }
}

/// Use Vision text recognition to read the recipe text from an image
/// and split into title, ingredients, and steps (section headers + heuristics).
private func parseRecipeFromImage(_ image: UIImage) async -> ParsedRecipe? {
    guard let cgImage = image.cgImage else { return nil }

    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true

    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

    do {
        try handler.perform([request])
    } catch {
        return nil
    }

    let observations = request.results ?? []
    // Sort top-to-bottom (Vision uses bottom-left origin; higher y = higher on image).
    let sorted = observations.sorted { obs1, obs2 in
        let y1 = obs1.boundingBox.origin.y + obs1.boundingBox.height
        let y2 = obs2.boundingBox.origin.y + obs2.boundingBox.height
        if abs(y1 - y2) > 0.02 { return y1 > y2 } // different line
        return obs1.boundingBox.origin.x < obs2.boundingBox.origin.x // same line: left to right
    }

    let lines: [String] = sorted
        .compactMap { $0.topCandidates(1).first?.string }
        .flatMap { $0.split(separator: "\n").map(String.init) }
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }

    guard !lines.isEmpty else { return nil }

    return parseRecipeLines(lines)
}

/// Parse shared text (e.g. from video caption) into title, ingredients, steps.
private func parseRecipeFromSharedText(_ text: String) -> ParsedRecipe {
    // Normalize so " - " (step prefix) and double newlines become single newlines; split into lines.
    var normalized = text
        .replacingOccurrences(of: " - ", with: "\n- ")
        .replacingOccurrences(of: "\n\n", with: "\n")
    var lines = normalized.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
    // TikTok-style one-line caption: split long lines so "150g pasta 380g chicken 1 onion" becomes separate lines.
    lines = lines.flatMap { line -> [String] in
        guard line.count > 80 else { return [line] }
        return splitLongIngredientLine(line)
    }
    guard !lines.isEmpty else { return ParsedRecipe(title: nil, ingredients: [], steps: []) }
    return parseRecipeLines(lines)
}

/// Split a long run-on line into ingredient-sized lines (space + number + optional unit).
private func splitLongIngredientLine(_ line: String) -> [String] {
    // Split at " 380g", " 1 ", " 1.5 tbsp" etc. — space then number then optional decimal then space or unit.
    guard let regex = try? NSRegularExpression(pattern: " (?=\\d+(?:\\.\\d+)?\\s*(?:g|kg|ml|tbsp|tsp|cup|cups|oz|lb|clove|cloves)?\\b)") else {
        return [line]
    }
    let range = NSRange(line.startIndex..., in: line)
    let matches = regex.matches(in: line, range: range)
    guard !matches.isEmpty else { return [line] }
    var start = line.startIndex
    var result: [String] = []
    for match in matches {
        guard let range = Range(match.range, in: line) else { continue }
        let segment = String(line[start..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
        if !segment.isEmpty { result.append(segment) }
        start = range.upperBound
    }
    let remainder = String(line[start...]).trimmingCharacters(in: .whitespaces)
    if !remainder.isEmpty { result.append(remainder) }
    return result.isEmpty ? [line] : result
}

#if canImport(FoundationModels)
@available(iOS 18.0, macOS 15.0, *)
@Generable
private struct AIParsedRecipeOutput {
    @Guide(description: "A concise human-readable title for the recipe.")
    var title: String?

    @Guide(description: "One ingredient per item, cleaned of numbering or bullets. Keep original quantities.")
    var ingredients: [String]

    @Guide(description: "One cooking step per item, in order, without numbering.")
    var steps: [String]
}

/// Use Apple Foundation Models structured output to extract title, ingredients, and steps from free-form recipe text.
@available(iOS 18.0, macOS 15.0, *)
private func parseRecipeFromSharedTextUsingFoundationModels(_ text: String) async throws -> ParsedRecipe {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
        return ParsedRecipe(title: nil, ingredients: [], steps: [])
    }

    let instructions = """
    You are a recipe extraction assistant. Given text from a social media caption, blog post, or notes, \
    extract a single recipe. If there is no recipe, return empty arrays.

    - \"title\" should be short and not include emojis or numbering.
    - \"ingredients\" should have one ingredient per item, including quantities and units.
    - \"steps\" should be clear cooking directions in order, without numbering like \"1.\" or \"Step 1\".
    """

    let session = LanguageModelSession(instructions: instructions)
    let prompt = """
    Extract the recipe from the following text:

    \(trimmed)
    """

    let result = try await session.respond(to: prompt, generating: AIParsedRecipeOutput.self)
    let content = result.content

    let title = content.title?.trimmingCharacters(in: .whitespacesAndNewlines)
    let ingredients = content.ingredients.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
    let steps = content.steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }

    return ParsedRecipe(
        title: (title?.isEmpty == false ? title : nil),
        ingredients: ingredients,
        steps: steps.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
    )
}
#endif

/// Split lines into title, ingredients, steps using section headers and heuristics.
private func parseRecipeLines(_ lines: [String]) -> ParsedRecipe {
    let ingredientHeaders = ["ingredients", "ingredient"]
    let stepHeaders = ["instructions", "instruction", "directions", "direction", "steps", "step", "method", "directions:"]

    var title: String?
    var ingredients: [String] = []
    var steps: [Recipe.Step] = []
    var currentSection: String? = nil // "ingredients" or "steps"
    var titleLines: [String] = []

    for line in lines {
        let lower = line.lowercased()
        let isIngredientHeader = ingredientHeaders.contains(where: { lower == $0 || lower.hasPrefix($0 + ":") || lower == $0 + " list" })
        let isStepHeader = stepHeaders.contains(where: { lower == $0 || lower.hasPrefix($0 + ":") })

        if isIngredientHeader {
            currentSection = "ingredients"
            if title == nil, !titleLines.isEmpty {
                title = titleLines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            }
            continue
        }
        if isStepHeader {
            currentSection = "steps"
            if title == nil, !titleLines.isEmpty {
                title = titleLines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            }
            continue
        }

        switch currentSection {
        case "ingredients":
            if !line.isEmpty { ingredients.append(line) }
        case "steps":
            if !line.isEmpty { steps.append(Recipe.Step(text: line, estimatedMinutes: nil)) }
        default:
            if title == nil {
                if looksLikeIngredient(line) {
                    currentSection = "ingredients"
                    ingredients.append(line)
                } else if looksLikeStep(line) {
                    currentSection = "steps"
                    steps.append(Recipe.Step(text: line, estimatedMinutes: nil))
                } else {
                    titleLines.append(line)
                }
            }
        }
    }

    if title == nil, !titleLines.isEmpty {
        title = titleLines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    if title == nil, let first = lines.first {
        title = first
    }

    // If we never found section headers, use heuristics on all body lines.
    if ingredients.isEmpty, steps.isEmpty, lines.count > 1 {
        let bodyLines = title == nil ? lines : Array(lines.dropFirst())
        for line in bodyLines {
            if looksLikeIngredient(line) {
                ingredients.append(line)
            } else {
                steps.append(Recipe.Step(text: line, estimatedMinutes: nil))
            }
        }
    }

    if ingredients.isEmpty, steps.isEmpty {
        steps = lines.map { Recipe.Step(text: $0, estimatedMinutes: nil) }
    }

    return ParsedRecipe(title: title, ingredients: ingredients, steps: steps)
}

private func looksLikeStep(_ line: String) -> Bool {
    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return false }
    // Numbered step: "1.", "1)", "Step 1", "Step 1:"
    if let first = trimmed.first, first.isNumber { return true }
    if trimmed.lowercased().hasPrefix("step ") { return true }
    return false
}

/// Classifier for ingredient-style lines (units, amounts, bullets).
private func looksLikeIngredient(_ line: String) -> Bool {
    let lower = line.lowercased()
    let units = ["cup", "cups", "tbsp", "tb ", "tsp", "teaspoon", "tablespoon",
                 "gram", "grams", " g ", "kg", "ml", " l ", "oz", "ounce", "ounces",
                 "lb", "pound", "pinch", "clove", "cloves", "can", "cans", "package",
                 "slice", "slices", "handful", "bunch", "sprig", "leaf", "piece"]
    let descriptors = ["chopped", "diced", "minced", "sliced", "grated", "optional"]

    if line.first == "-" || line.first == "•" || line.first == "*" { return true }
    if line.first == "–" || line.first == "—" { return true } // en/em dash
    if let first = line.first, first.isNumber { return true }
    if units.contains(where: { lower.contains($0) }) { return true }
    if descriptors.contains(where: { lower.contains($0) }) { return true }
    // Fraction at start (e.g. "1/2 cup")
    if lower.prefix(3).contains("/") { return true }
    return false
}

