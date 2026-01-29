//
//  ContentView.swift
//  RecipeManager
//
//  Created by Tobi Adegoroye on 29/01/2026.
//

import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var store: RecipeManager
    @EnvironmentObject private var grocery: GroceryManager
    @EnvironmentObject private var mealPlan: MealPlanManager
    @EnvironmentObject private var collections: CollectionManager
    @State private var showingAddSheet = false
    @State private var showingImportSheet = false
    @State private var showingPhotoImportSheet = false
    @State private var scannedRecipeForEdit: Recipe?
    @State private var navigationPath = NavigationPath()
    @State private var selectedTag: String? = nil
    @State private var selectedCollectionID: UUID? = nil
    @State private var showFavouritesOnly: Bool = false
    @State private var importURLString: String = ""
    @State private var searchText: String = ""
    @State private var showingSettings = false
    @State private var showingCollectionsManager = false
    /// When true, we imported from the URL sheet and will navigate in the sheet's onDismiss (so the push is visible).
    @State private var pendingNavigateFromURLImport = false
    /// Selected tab index so we can switch to Recipes when showing an imported recipe.
    @State private var selectedTab = 0
    /// Timer fallback: when app opens from share, sometimes onChange fires before view is ready; this rechecks for a few seconds.
    @State private var pendingImportCheckTimer: Timer?

    var body: some View {
        TabView(selection: $selectedTab) {
            recipesTab
                .tag(0)
            groceryTab
                .tag(1)
            mealPlanTab
                .tag(2)
        }
        .onChange(of: store.switchToGroceryTab) { _, new in
            if new {
                selectedTab = 1
                store.clearSwitchToGroceryTab()
            }
        }
    }

    private var recipesTab: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                AppTheme.background
                    .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        searchBar
                        heroCard

                        favouritesAndCollectionsRow
                        if !allTags.isEmpty {
                            tagFilterRow
                        }

                        if store.recipes.isEmpty {
                            emptyState
                        } else {
                            list
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Recipe Manager")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.2.fill")
                            .font(.title3)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showingImportSheet = true
                        } label: {
                            Label("Import from URL", systemImage: "link.circle.fill")
                        }

                        Button {
                            showingPhotoImportSheet = true
                        } label: {
                            Label("Scan from photo", systemImage: "camera.viewfinder")
                        }

                        Button {
                            showingAddSheet = true
                        } label: {
                            Label("Add manually", systemImage: "pencil.and.list.clipboard")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    .accessibilityLabel("Add or import recipe")
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                NavigationStack {
                    EditRecipeView(
                        recipe: Recipe(title: "", sourceType: .manual),
                        mode: .create
                    )
                }
                .environmentObject(store)
            }
            .sheet(isPresented: $showingImportSheet, onDismiss: {
                navigateToLastImportedRecipeIfNeeded()
            }) {
                ImportFromURLSheet(
                    urlString: $importURLString,
                    onImport: { importFromURL() }
                )
            }
            .sheet(isPresented: $showingPhotoImportSheet) {
                ImportFromPhotoSheet { scannedRecipe in
                    showingPhotoImportSheet = false
                    if let scannedRecipe { scannedRecipeForEdit = scannedRecipe }
                }
                .environmentObject(store)
            }
            .sheet(item: $scannedRecipeForEdit) { recipe in
                NavigationStack {
                    EditRecipeView(recipe: recipe, mode: .create)
                }
                .environmentObject(store)
                .onDisappear { scannedRecipeForEdit = nil }
            }
            .navigationDestination(for: Recipe.self) { recipe in
                RecipeDetailView(recipe: recipe)
            }
            .onChange(of: store.lastImportedRecipeID) { _, newValue in
                guard newValue != nil else { return }
                if pendingNavigateFromURLImport { return }
                navigateToImportedRecipeIfNeeded()
            }
            .onChange(of: store.showPasteLinkFromShare) { _, newValue in
                if newValue {
                    showingImportSheet = true
                    store.showPasteLinkFromShare = false
                }
            }
            .onAppear {
                navigateToImportedRecipeIfNeeded()
                startPendingImportCheckTimer()
            }
            .onDisappear {
                pendingImportCheckTimer?.invalidate()
                pendingImportCheckTimer = nil
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
        .tabItem {
            Label("Recipes", systemImage: "book.closed.fill")
        }
    }

    private var groceryTab: some View {
        NavigationStack {
            GroceryListView()
        }
        .environmentObject(store)
        .environmentObject(grocery)
        .environmentObject(mealPlan)
        .tabItem {
            Label("Grocery", systemImage: "cart.circle.fill")
        }
    }

    private var mealPlanTab: some View {
        NavigationStack {
            MealPlanView()
                .environmentObject(store)
        }
        .tabItem {
            Label("Meal Plan", systemImage: "calendar.circle.fill")
        }
    }

    // MARK: - Header & Filters

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("No more lost recipes")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppTheme.accent)
                    .textCase(.uppercase)

                Text("All your recipes\nin one place")
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .foregroundColor(.primary)

                Text("Save from the web, Instagram, TikTok, YouTube and more.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.accent.opacity(0.8))
            TextField("Find a saved recipe", text: $searchText)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 3)
    }

    private var heroCard: some View {
        ZStack {
            LinearGradient(
                colors: [AppTheme.accent, AppTheme.accentSoft],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                Text("Found it online? Keep it.")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .textCase(.uppercase)

                Text("Import recipes from anywhere")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("Save from Safari, Instagram, TikTok, YouTube and more. We’ll pull the ingredients and steps for you.")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.9))

                HStack(spacing: 12) {
                    socialIcon("safari")
                    socialIcon("camera")       // Instagram
                    socialIcon("music.note")   // TikTok (approx)
                    socialIcon("play.rectangle.fill") // YouTube
                    socialIcon("link")

                    Spacer()

                    Button {
                        showingImportSheet = true
                    } label: {
                        Text("Paste link")
                            .font(.footnote.bold())
                            .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                            .padding(.vertical, AppTheme.pillPaddingVertical)
                            .frame(minHeight: AppTheme.pillMinHeight)
                            .background(Color.white.opacity(0.16))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity)
    }

    private func socialIcon(_ systemName: String) -> some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 32, height: 32)
            Image(systemName: systemName)
                .foregroundColor(.white)
                .font(.system(size: 16, weight: .semibold))
        }
    }

    private var tagFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                TagChip(
                    label: "All",
                    isSelected: selectedTag == nil,
                    emoji: "⭐️"
                ) {
                    selectedTag = nil
                }

                ForEach(allTags, id: \.self) { tag in
                    TagChip(
                        label: tag,
                        isSelected: selectedTag?.caseInsensitiveCompare(tag) == .orderedSame,
                        emoji: nil
                    ) {
                        selectedTag = tag
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    /// Recipe list: VStack so rows are visible inside the main ScrollView. Delete via long-press context menu.
    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(filteredRecipes.enumerated()), id: \.element.id) { index, recipe in
                NavigationLink(value: recipe) {
                    RecipeRow(recipe: recipe, onToggleFavourite: { store.toggleFavourite(recipe) }, onDelete: { store.deleteRecipe(recipe) })
                }
                .buttonStyle(.plain)
                .modifier(StaggeredAppear(index: index))
                .contextMenu {
                    Button {
                        store.toggleFavourite(recipe)
                    } label: {
                        Label(
                            (store.recipes.first(where: { $0.id == recipe.id }) ?? recipe).isFavourite ? "Remove from Favourites" : "Add to Favourites",
                            systemImage: (store.recipes.first(where: { $0.id == recipe.id }) ?? recipe).isFavourite ? "heart.slash" : "heart"
                        )
                    }
                    Button(role: .destructive) {
                        store.deleteRecipe(recipe)
                    } label: {
                        Label("Delete recipe", systemImage: "trash")
                    }
                }
            }
        }
    }

    private var favouritesAndCollectionsRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TagChip(
                    label: "All",
                    isSelected: !showFavouritesOnly && selectedCollectionID == nil && selectedTag == nil,
                    emoji: "📋"
                ) {
                    showFavouritesOnly = false
                    selectedCollectionID = nil
                    selectedTag = nil
                }
                TagChip(
                    label: "Favourites",
                    isSelected: showFavouritesOnly,
                    emoji: "❤️"
                ) {
                    showFavouritesOnly = true
                    selectedCollectionID = nil
                }
            }
            if !collections.collections.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(collections.collections) { collection in
                            TagChip(
                                label: collection.name,
                                isSelected: selectedCollectionID == collection.id,
                                emoji: "📁"
                            ) {
                                if selectedCollectionID == collection.id {
                                    selectedCollectionID = nil
                                } else {
                                    selectedCollectionID = collection.id
                                    showFavouritesOnly = false
                                }
                            }
                        }
                        Button {
                            showingCollectionsManager = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "folder.badge.plus")
                                Text("Manage")
                                    .font(.caption.weight(.medium))
                            }
                            .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                            .padding(.vertical, AppTheme.pillPaddingVertical)
                            .frame(minHeight: AppTheme.pillMinHeight)
                            .background(AppTheme.accentSoft.opacity(0.5))
                            .foregroundStyle(AppTheme.accent)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Button {
                    showingCollectionsManager = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.badge.plus")
                        Text("Create a collection")
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                    .padding(.vertical, AppTheme.pillPaddingVertical)
                    .frame(minHeight: AppTheme.pillMinHeight)
                    .background(AppTheme.accentSoft.opacity(0.5))
                    .foregroundStyle(AppTheme.accent)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $showingCollectionsManager) {
            CollectionsManagerView()
                .environmentObject(store)
                .environmentObject(collections)
                .environmentObject(grocery)
                .environmentObject(mealPlan)
        }
    }

    private var filteredRecipes: [Recipe] {
        var list: [Recipe] = store.recipes
        if showFavouritesOnly {
            list = list.filter(\.isFavourite)
        }
        if let cid = selectedCollectionID,
           let collection = collections.collection(by: cid) {
            list = list.filter { collection.recipeIDs.contains($0.id) }
        }
        if let selectedTag {
            list = list.filter { recipe in
                recipe.tags.contains { $0.caseInsensitiveCompare(selectedTag) == .orderedSame }
            }
        }
        let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSearch.isEmpty else { return list }
        return list.filter { recipe in
            let haystack = (recipe.title + " " + recipe.notes + " " + recipe.ingredients.joined(separator: " "))
                .lowercased()
            return haystack.contains(trimmedSearch.lowercased())
        }
    }

    private var allTags: [String] {
        let tags = store.recipes.flatMap { $0.tags }
        let unique = Array(Set(tags.map { $0.lowercased() }))
        return unique.sorted()
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Never lose a recipe again")
                .font(.headline)
            Text("Paste a link or share from your favorite apps. Recipes you save will appear here with ingredients and steps filled in automatically when possible.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func importFromURL() {
        let trimmed = importURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), !trimmed.isEmpty else { return }

        pendingNavigateFromURLImport = true
        store.importSharedRecipe(
            titleHint: nil,
            url: url,
            text: nil,
            sourceBundleID: nil
        )

        importURLString = ""
        showingImportSheet = false
    }

    /// Called when the Import from URL sheet dismisses; navigates to the newly imported recipe so the user sees it.
    private func navigateToLastImportedRecipeIfNeeded() {
        guard pendingNavigateFromURLImport else { return }
        pendingNavigateFromURLImport = false
        navigateToImportedRecipeIfNeeded()
    }

    /// Navigate to the recipe pointed to by lastImportedRecipeID (share shortcut or in-app URL import). Idempotent. Returns true if navigation was triggered.
    @discardableResult
    private func navigateToImportedRecipeIfNeeded() -> Bool {
        guard let id = store.lastImportedRecipeID,
              let recipe = store.recipes.first(where: { $0.id == id }) else { return false }
        store.clearLastImportedRecipeID()
        selectedTab = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            navigationPath.append(recipe)
        }
        return true
    }

    /// When Recipes tab appears (e.g. app opened from share), recheck for pending import every 0.5s for 3s in case onChange didn't fire.
    private func startPendingImportCheckTimer() {
        pendingImportCheckTimer?.invalidate()
        var count = 0
        let timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { t in
            count += 1
            if count > 6 {
                t.invalidate()
                DispatchQueue.main.async { pendingImportCheckTimer = nil }
                return
            }
            if navigateToImportedRecipeIfNeeded() {
                t.invalidate()
                DispatchQueue.main.async { pendingImportCheckTimer = nil }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pendingImportCheckTimer = timer
    }
}

struct RecipeRow: View {
    let recipe: Recipe
    var onToggleFavourite: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 14) {
            if let image = imageFromData(recipe.thumbnailData) {
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.accentSoft.opacity(0.4), AppTheme.accent.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                    Image(systemName: iconName(for: recipe.sourceType) ?? "fork.knife.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent.opacity(0.9))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(recipe.title.isEmpty ? "Untitled Recipe" : recipe.title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        if let icon = iconName(for: recipe.sourceType) {
                            Image(systemName: icon)
                                .font(.caption.bold())
                                .symbolRenderingMode(.hierarchical)
                        }
                        Text(label(for: recipe.sourceType))
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                    .padding(.vertical, AppTheme.pillPaddingVertical)
                    .frame(minHeight: AppTheme.pillMinHeight)
                    .background(AppTheme.accentSoft.opacity(0.5))
                    .foregroundStyle(AppTheme.accent)
                    .clipShape(Capsule())

                    if !recipe.tags.isEmpty {
                        ForEach(recipe.tags.prefix(2), id: \.self) { tag in
                            Text(tag)
                                .font(.caption)
                                .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                                .padding(.vertical, AppTheme.pillPaddingVertical)
                                .frame(minHeight: AppTheme.pillMinHeight)
                                .background(Color(.tertiarySystemFill))
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            Spacer()
            if let onToggleFavourite {
                Button {
                    HapticHelper.lightImpact()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                        onToggleFavourite()
                    }
                } label: {
                    Image(systemName: recipe.isFavourite ? "heart.fill" : "heart")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(recipe.isFavourite ? AppTheme.accent : .secondary)
                        .scaleEffect(recipe.isFavourite ? 1.15 : 1)
                }
                .buttonStyle(.plain)
                .animation(.spring(response: 0.35, dampingFraction: 0.6), value: recipe.isFavourite)
            }
            if let onDelete {
                Button(role: .destructive) {
                    HapticHelper.lightImpact()
                    onDelete()
                } label: {
                    Image(systemName: "trash.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete recipe")
            }
            Image(systemName: "chevron.right.circle.fill")
                .font(.title3)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.accent.opacity(0.5))
        }
        .padding(14)
        .background(AppTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 2)
    }

    private func label(for source: Recipe.SourceType) -> String {
        switch source {
        case .manual: return "Manual"
        case .web: return "Web"
        case .instagram: return "Instagram"
        case .tiktok: return "TikTok"
        case .youtube: return "YouTube"
        case .pinterest: return "Pinterest"
        case .other: return "Other"
        }
    }

    private func iconName(for source: Recipe.SourceType) -> String? {
        switch source {
        case .manual: return "pencil.and.list.clipboard"
        case .web: return "globe"
        case .instagram: return "camera.fill"
        case .tiktok: return "music.note.list"
        case .youtube: return "play.rectangle.fill"
        case .pinterest: return "pin.circle.fill"
        case .other: return "link.circle.fill"
        }
    }

    private func imageFromData(_ data: Data?) -> Image? {
        guard
            let data,
            let uiImage = UIImage(data: data)
        else { return nil }
        return Image(uiImage: uiImage)
    }
}

// MARK: - Helper Views

private struct StaggeredAppear: ViewModifier {
    let index: Int
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8).delay(Double(index) * 0.06)) {
                    appeared = true
                }
            }
    }
}

private struct TagChip: View {
    let label: String
    let isSelected: Bool
    let emoji: String?
    let action: () -> Void

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                action()
            }
        }) {
            HStack(spacing: 4) {
                if let emoji {
                    Text(emoji)
                }
                Text(label)
            }
            .font(.caption)
            .padding(.horizontal, AppTheme.pillPaddingHorizontal)
            .padding(.vertical, AppTheme.pillPaddingVertical)
            .frame(minHeight: AppTheme.pillMinHeight)
            .background(
                isSelected ? AppTheme.accent.opacity(0.18) : Color(.secondarySystemBackground)
            )
            .foregroundColor(.primary)
            .clipShape(Capsule())
            .scaleEffect(isSelected ? 1.02 : 1)
        }
        .buttonStyle(.plain)
    }
}

private struct ImportFromURLSheet: View {
    @Binding var urlString: String
    let onImport: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://example.com/my-favorite-recipe", text: $urlString)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Label("Recipe link", systemImage: "link.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                Section {
                    Label("We'll scrape the page for title, ingredients, and steps when the site supports it (e.g. recipe blogs with structured data).", systemImage: "doc.text.magnifyingglass")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .symbolRenderingMode(.hierarchical)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Import from URL")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Import") {
                        onImport()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(AppTheme.accent)
                    .disabled(urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// Sheet: pick a photo, scan for title/ingredients/steps, then show edit screen so user sees and can edit before saving.
private struct ImportFromPhotoSheet: View {
    @EnvironmentObject private var store: RecipeManager
    @Environment(\.dismiss) private var dismiss
    /// Called with the scanned recipe (title, ingredients, steps) so parent can show EditRecipeView; nil on error.
    var onScanned: (Recipe?) -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var isProcessing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 40, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                        Text("Choose a photo of a recipe")
                            .font(.headline)
                        Text("We’ll read the text and turn it into ingredients and steps for you.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(AppTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .disabled(isProcessing)

                if isProcessing {
                    ProgressView("Scanning recipe…")
                        .progressViewStyle(.circular)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Spacer()
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppTheme.background)
            .navigationTitle("Import from Photo")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                handlePickedItem(newItem)
            }
        }
    }

    private func handlePickedItem(_ item: PhotosPickerItem) {
        isProcessing = true
        errorMessage = nil

        Task {
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: data)
                else {
                    await MainActor.run {
                        self.errorMessage = "Could not read that photo. Please try another image."
                        self.isProcessing = false
                    }
                    return
                }

                guard let parsed = await store.parsePhotoForRecipe(uiImage) else {
                    await MainActor.run {
                        self.errorMessage = "No text found in this photo. Try a clearer image of the recipe."
                        self.isProcessing = false
                    }
                    return
                }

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
                    tags: [],
                    thumbnailData: data,
                    createdAt: Date()
                )

                await MainActor.run {
                    self.isProcessing = false
                    onScanned(recipe)
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = "Something went wrong while scanning. Please try again."
                    self.isProcessing = false
                }
            }
        }
    }
}

// MARK: - Collections Manager

struct CollectionsManagerView: View {
    @EnvironmentObject private var store: RecipeManager
    @EnvironmentObject private var collections: CollectionManager
    @Environment(\.dismiss) private var dismiss
    @State private var newCollectionName: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Collection name", text: $newCollectionName)
                        Button("Add") {
                            let trimmed = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            collections.addCollection(name: trimmed)
                            newCollectionName = ""
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                        .disabled(newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("New collection")
                }
                Section {
                    ForEach(collections.collections) { collection in
                        NavigationLink(value: collection) {
                            HStack {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(AppTheme.accent)
                                Text(collection.name)
                                Spacer()
                                Text("\(collection.recipeIDs.count) recipe\(collection.recipeIDs.count == 1 ? "" : "s")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                collections.deleteCollection(collection)
                            } label: {
                                Label("Delete collection", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { indexSet in
                        for i in indexSet {
                            collections.deleteCollection(collections.collections[i])
                        }
                    }
                } header: {
                    Text("Your collections")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Collections")
            .navigationDestination(for: RecipeCollection.self) { collection in
                CollectionDetailView(collection: collection)
                    .environmentObject(store)
                    .environmentObject(collections)
            }
            .navigationDestination(for: Recipe.self) { recipe in
                RecipeDetailView(recipe: recipe)
                    .environmentObject(store)
                    .environmentObject(collections)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
    }
}

// MARK: - Collection Detail (see what's in a collection)

struct CollectionDetailView: View {
    @EnvironmentObject private var store: RecipeManager
    @EnvironmentObject private var collections: CollectionManager
    let collection: RecipeCollection

    private var currentCollection: RecipeCollection? {
        collections.collection(by: collection.id)
    }

    private var recipesInCollection: [Recipe] {
        let ids = currentCollection?.recipeIDs ?? collection.recipeIDs
        return store.recipes.filter { ids.contains($0.id) }
            .sorted { ($0.title).localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()
            if recipesInCollection.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(recipesInCollection.enumerated()), id: \.element.id) { index, recipe in
                            NavigationLink(value: recipe) {
                                RecipeRow(recipe: recipe, onToggleFavourite: { store.toggleFavourite(recipe) })
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                        collections.removeRecipe(recipeID: recipe.id, from: collection.id)
                                    }
                                } label: {
                                    Label("Remove from collection", systemImage: "folder.badge.minus")
                                }
                            }
                            .modifier(StaggeredAppear(index: index))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 32)
                }
            }
        }
        .navigationTitle(collection.name)
        .navigationBarTitleDisplayMode(.large)
        .background(AppTheme.background)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.badge.plus")
                .font(.system(size: 56))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.accent.opacity(0.8))
            Text("No recipes yet")
                .font(.title2.bold())
                .foregroundStyle(.primary)
            Text("Add recipes from the recipe menu with “Add to collection”.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
