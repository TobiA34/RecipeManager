import SwiftUI
import PhotosUI
import UIKit

// MARK: - Detail

struct RecipeDetailView: View {
    @EnvironmentObject private var store: RecipeManager
    @EnvironmentObject private var grocery: GroceryManager
    @EnvironmentObject private var mealPlan: MealPlanManager
    @EnvironmentObject private var collections: CollectionManager
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe
    private var currentRecipe: Recipe {
        store.recipes.first(where: { $0.id == recipe.id }) ?? recipe
    }

    @State private var showingEdit = false
    @State private var showingCookMode = false
    @State private var servings: Int
    @State private var showingShareSheet = false
    @State private var sharePDFData: Data?
    @State private var showingShareTextSheet = false
    @State private var shareText: String?
    @State private var showingMealPlanPicker = false
    @State private var showCopiedConfirmation = false
    @State private var showingAddToCollection = false
    @State private var showAddedToGroceryToast = false

    init(recipe: Recipe) {
        self.recipe = recipe
        _servings = State(initialValue: max(1, recipe.baseServings))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if currentRecipe.baseServings > 0 {
                    servingSizeSection
                }
                if !currentRecipe.ingredients.isEmpty {
                    ingredientsSection
                }
                if !currentRecipe.steps.isEmpty {
                    stepsPreview
                }
                if !currentRecipe.notes.isEmpty, !notesLookLikeDump(currentRecipe.notes) {
                    notesSection
                }
                nutritionSection
                if !currentRecipe.additionalPhotoData.isEmpty {
                    additionalPhotosSection
                }
                if let url = currentRecipe.sourceURL {
                    linkSection(url: url)
                }
                actionButtonsSection
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden, axes: .vertical)
        .navigationTitle(currentRecipe.title.isEmpty ? "Recipe" : currentRecipe.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    HapticHelper.lightImpact()
                    store.toggleFavourite(currentRecipe)
                } label: {
                    Image(systemName: currentRecipe.isFavourite ? "heart.fill" : "heart")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(currentRecipe.isFavourite ? AppTheme.accent : .secondary)
                }
                .accessibilityLabel(currentRecipe.isFavourite ? "Remove from Favourites" : "Add to Favourites")
                Menu {
                    Button {
                        showingCookMode = true
                    } label: { Label("Start Cook Mode", systemImage: "play.circle.fill") }
                    Button {
                        grocery.addRecipe(currentRecipe)
                        store.requestSwitchToGroceryTab()
                        HapticHelper.success()
                        showAddedToGroceryToast = true
                        Task {
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            await MainActor.run { showAddedToGroceryToast = false }
                        }
                    } label: { Label("Add to Grocery List", systemImage: "cart.badge.plus") }
                    Button {
                        showingAddToCollection = true
                    } label: { Label("Add to collection", systemImage: "folder.badge.plus") }
                    Button {
                        showingShareSheet = true
                        sharePDFData = generateRecipePDF(recipe: currentRecipe, scaledServings: servings != currentRecipe.baseServings ? servings : nil)
                    } label: { Label("Share as PDF", systemImage: "square.and.arrow.up") }
                    Button {
                        shareText = recipeAsPlainText(recipe: currentRecipe, scaledServings: servings != currentRecipe.baseServings ? servings : nil)
                        showingShareTextSheet = true
                    } label: { Label("Share as text", systemImage: "doc.plaintext") }
                    Button {
                        copyRecipeToPasteboard()
                    } label: { Label("Copy recipe", systemImage: "doc.on.clipboard") }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                Button {
                    showingEdit = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                .accessibilityLabel("Edit Recipe")
            }
        }
        .sheet(isPresented: $showingAddToCollection) {
            AddToCollectionSheet(recipeID: currentRecipe.id)
                .environmentObject(collections)
        }
        .sheet(isPresented: $showingShareSheet) {
            if let data = sharePDFData {
                ShareSheet(items: [data as Any])
            }
        }
        .sheet(isPresented: $showingShareTextSheet) {
            if let text = shareText {
                ShareSheet(items: [text as Any])
            }
        }
        .overlay(alignment: .bottom) {
            if showCopiedConfirmation {
                toastView(text: "Copied to clipboard")
            }
            if showAddedToGroceryToast {
                toastView(text: "Added to grocery list", icon: "cart.fill")
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showCopiedConfirmation)
        .animation(.easeInOut(duration: 0.25), value: showAddedToGroceryToast)
        .sheet(isPresented: $showingEdit) {
            NavigationStack {
                EditRecipeView(recipe: currentRecipe, mode: .edit)
            }
            .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showingCookMode) {
            CookModeView(recipe: currentRecipe)
        }
        .onAppear {
            store.parseNotesIntoStructuredIfNeeded(currentRecipe)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Hero image with gradient overlay when present
            Group {
                if let image = imageFromData(currentRecipe.thumbnailData) {
                    ZStack(alignment: .bottomLeading) {
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 240)
                            .clipped()
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.5)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        sourceBadge
                            .padding(12)
                    }
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [AppTheme.accentSoft.opacity(0.5), AppTheme.accent.opacity(0.2)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 160)
                        VStack(spacing: 8) {
                            Image(systemName: iconName(for: currentRecipe.sourceType) ?? "fork.knife.circle.fill")
                                .font(.system(size: 48, weight: .medium))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(AppTheme.accent.opacity(0.9))
                            sourceBadge
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 10) {
                Text(currentRecipe.title.isEmpty ? "Untitled Recipe" : currentRecipe.title)
                    .font(.title.bold())
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.primary)

                if currentRecipe.thumbnailData == nil { sourceBadge }

                if currentRecipe.sourceURL != nil, !currentRecipe.ingredients.isEmpty || !currentRecipe.steps.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "link.circle.fill")
                            .font(.caption)
                            .symbolRenderingMode(.hierarchical)
                        Text("Imported from link")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }

                if !currentRecipe.tags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(currentRecipe.tags, id: \.self) { tag in
                                Text(tag)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                                    .padding(.vertical, AppTheme.pillPaddingVertical)
                                    .frame(minHeight: AppTheme.pillMinHeight)
                                    .background(AppTheme.accentSoft.opacity(0.6))
                                    .foregroundStyle(AppTheme.accent)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sourceBadge: some View {
        HStack(spacing: 6) {
            if let icon = iconName(for: currentRecipe.sourceType) {
                Image(systemName: icon)
                    .font(.caption.bold())
                    .symbolRenderingMode(.hierarchical)
            }
            Text(label(for: currentRecipe.sourceType))
                .font(.caption.bold())
        }
        .padding(.horizontal, AppTheme.pillPaddingHorizontal)
        .padding(.vertical, AppTheme.pillPaddingVertical)
        .frame(minHeight: AppTheme.pillMinHeight)
        .background(.ultraThinMaterial)
        .foregroundStyle(currentRecipe.thumbnailData != nil ? .white : .primary)
        .clipShape(Capsule())
    }

    private var servingSizeSection: some View {
        detailSection(title: "Servings", icon: "person.2.circle.fill") {
            HStack(spacing: 16) {
                Button {
                    if servings > 1 { servings -= 1 }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(AppTheme.accent)
                }
                .buttonStyle(.plain)
                Text("\(servings)")
                    .font(.title2.bold())
                    .frame(minWidth: 44)
                Button {
                    servings += 1
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(AppTheme.accent)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }

    private var ingredientsSection: some View {
        let raw = (currentRecipe.baseServings > 0 && servings != currentRecipe.baseServings)
            ? currentRecipe.scaledIngredients(servings: servings)
            : currentRecipe.ingredients
        let displayLines = raw.flatMap { Self.splitIngredientForDisplay($0) }
        let title = currentRecipe.baseServings > 0
            ? "Ingredients (\(currentRecipe.baseServings) serving\(currentRecipe.baseServings == 1 ? "" : "s"))"
            : "Ingredients"
        return detailSection(title: title, icon: "carrot.fill") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(displayLines.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 12) {
                        AppTheme.listBullet()
                            .padding(.top, 8)
                        Text(line)
                            .font(.subheadline)
                            .fontWeight(.regular)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// Splits a single ingredient string into one line per item when TikTok/captions paste run‑on text (e.g. "360g chicken 1 pepper" → ["360g chicken", "1 pepper"]).
    private static func splitIngredientForDisplay(_ ingredient: String) -> [String] {
        let trimmed = ingredient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let byNewlines = trimmed.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var result: [String] = []
        for part in byNewlines {
            if part.count < 40 {
                result.append(part)
                continue
            }
            // Split at space before a number so "360g chicken 1 red pepper" → ["360g chicken", "1 red pepper"]
            if let regex = try? NSRegularExpression(pattern: " (?=\\d)") {
                let range = NSRange(part.startIndex..., in: part)
                let withNewlines = regex.stringByReplacingMatches(in: part, range: range, withTemplate: "\n")
                let split = withNewlines.components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                result.append(contentsOf: split.isEmpty ? [part] : split)
            } else {
                result.append(part)
            }
        }
        return result.isEmpty ? [trimmed] : result
    }

    private var stepsPreview: some View {
        let stepCount = currentRecipe.steps.count
        let title = stepCount > 0 ? "Method (\(stepCount) step\(stepCount == 1 ? "" : "s"))" : "Method"
        return detailSection(title: title, icon: "frying.pan.fill") {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(currentRecipe.steps.prefix(3)) { step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index(of: step) + 1)")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(AppTheme.accent)
                            .clipShape(Circle())
                        Text(step.text)
                            .font(.subheadline)
                            .fontWeight(.regular)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if currentRecipe.steps.count > 3 {
                    Text("Start Cook Mode to see all \(currentRecipe.steps.count) steps.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var notesSection: some View {
        let isImported = currentRecipe.sourceURL != nil || currentRecipe.sourceType != .manual
        return detailSection(title: "Notes", icon: "text.quote") {
            Text(currentRecipe.notes)
                .font(.subheadline)
                .fontWeight(.regular)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(isImported ? 14 : 0)
                .background(isImported ? Color(.tertiarySystemFill) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var nutritionSection: some View {
        let nutrition = estimateNutrition(from: currentRecipe.ingredients)
        let hasAny = nutrition.calories != nil || nutrition.proteinGrams != nil || nutrition.carbsGrams != nil || nutrition.fatGrams != nil
        if hasAny {
            detailSection(title: "Nutrition (estimated)", icon: "flame.circle.fill") {
                HStack(spacing: 12) {
                    if let cal = nutrition.calories {
                        nutritionChip("Cal", value: "\(cal)")
                    }
                    if let p = nutrition.proteinGrams {
                        nutritionChip("Protein", value: String(format: "%.0fg", p))
                    }
                    if let c = nutrition.carbsGrams {
                        nutritionChip("Carbs", value: String(format: "%.0fg", c))
                    }
                    if let f = nutrition.fatGrams {
                        nutritionChip("Fat", value: String(format: "%.0fg", f))
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func nutritionChip(_ label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppTheme.accentSoft.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var additionalPhotosSection: some View {
        detailSection(title: "More photos", icon: "photo.on.rectangle.angled.fill") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(currentRecipe.additionalPhotoData.enumerated()), id: \.offset) { _, data in
                        if let img = imageFromData(data) {
                            img
                                .resizable()
                                .scaledToFill()
                                .frame(width: 140, height: 140)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var actionButtonsSection: some View {
        detailSection(title: "Quick actions", icon: "square.grid.2x2.fill") {
            HStack(spacing: 12) {
                Button {
                    grocery.addRecipe(currentRecipe)
                    store.requestSwitchToGroceryTab()
                } label: {
                    Label("Grocery", systemImage: "cart.badge.plus")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                Button {
                    showingMealPlanPicker = true
                } label: {
                    Label("Meal plan", systemImage: "calendar.badge.plus")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                Button {
                    sharePDFData = generateRecipePDF(recipe: currentRecipe, scaledServings: servings != currentRecipe.baseServings ? servings : nil)
                    showingShareSheet = true
                } label: {
                    Label("Share PDF", systemImage: "square.and.arrow.up")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: $showingMealPlanPicker) {
            MealPlanQuickAddSheet(recipe: currentRecipe)
                .environmentObject(mealPlan)
        }
    }

    private func linkSection(url: URL) -> some View {
        let host = url.host ?? "Link"
        let sourceLabel = label(for: currentRecipe.sourceType)
        return Link(destination: url) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppTheme.accentSoft.opacity(0.8))
                        .frame(width: 48, height: 48)
                    Image(systemName: iconName(for: currentRecipe.sourceType) ?? "link.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("View on \(sourceLabel)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(host)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Image(systemName: "arrow.up.right.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(16)
            .background(AppTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(AppTheme.accent.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // Helpers

    /// Hide the notes section when it's a raw caption dump (ingredients + method in one block).
    private func notesLookLikeDump(_ notes: String) -> Bool {
        let t = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 120 else { return false }
        let lower = t.lowercased()
        let hasIngredientLike = lower.contains("g ") || lower.contains("tbsp") || lower.contains("ml ") || lower.contains("cup")
        let hasStepLike = lower.contains("fry") || lower.contains("add ") || lower.contains("heat") || lower.contains("until ") || lower.contains("mix")
        return hasIngredientLike && hasStepLike
    }

    private func detailSection<Content: View>(title: String, icon: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let icon {
                    AppTheme.sectionIcon(icon)
                }
                Text(title)
                    .font(.title3.bold())
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(AppTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private func index(of step: Recipe.Step) -> Int {
        currentRecipe.steps.firstIndex(of: step) ?? 0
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

    private func copyRecipeToPasteboard() {
        let text = recipeAsPlainText(recipe: currentRecipe, scaledServings: servings != currentRecipe.baseServings ? servings : nil)
        UIPasteboard.general.string = text
        showCopiedConfirmation = true
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run { showCopiedConfirmation = false }
        }
    }

    private func toastView(text: String, icon: String? = nil) -> some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.accent)
            }
            Text(text)
                .font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .padding(.bottom, 40)
        .transition(.opacity)
    }
}

// MARK: - Add to Collection

struct AddToCollectionSheet: View {
    @EnvironmentObject private var collections: CollectionManager
    @Environment(\.dismiss) private var dismiss
    let recipeID: UUID

    var body: some View {
        NavigationStack {
            List {
                ForEach(collections.collections) { collection in
                    Button {
                        collections.toggleRecipe(recipeID: recipeID, in: collection.id)
                    } label: {
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(AppTheme.accent)
                            Text(collection.name)
                            Spacer()
                            if collections.contains(recipeID: recipeID, in: collection.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Add to collection")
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

// MARK: - Edit

struct EditRecipeView: View {
    enum Mode {
        case create
        case edit
    }

    @EnvironmentObject private var store: RecipeManager
    @Environment(\.dismiss) private var dismiss

    @State private var workingRecipe: Recipe
    @State private var showDuplicateAlert = false
    let mode: Mode

    init(recipe: Recipe, mode: Mode) {
        _workingRecipe = State(initialValue: recipe)
        self.mode = mode
    }

    var body: some View {
        Form {
            Section("Basics") {
                TextField("Title", text: $workingRecipe.title)

                Picker("Source", selection: $workingRecipe.sourceType) {
                    ForEach(Recipe.SourceType.allCases, id: \.self) { type in
                        Text(typeLabel(type)).tag(type)
                    }
                }

                TextField("Source URL", text: Binding(
                    get: { workingRecipe.sourceURL?.absoluteString ?? "" },
                    set: { newValue in
                        workingRecipe.sourceURL = URL(string: newValue)
                    }
                ))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)

                Stepper(value: $workingRecipe.baseServings, in: 1...24) {
                    Text("Base servings: \(workingRecipe.baseServings)")
                }
            }

            Section("Photo") {
                PhotoPickerView(imageData: $workingRecipe.thumbnailData)
            }

            Section("Additional photos") {
                AdditionalPhotosEditor(photos: $workingRecipe.additionalPhotoData)
            }

            Section("Tags") {
                TagsEditor(tags: $workingRecipe.tags)
            }

            Section("Ingredients") {
                IngredientsEditor(ingredients: $workingRecipe.ingredients)
            }

            Section("Steps") {
                StepsEditor(steps: $workingRecipe.steps)
            }

            Section("Notes") {
                TextEditor(text: $workingRecipe.notes)
                    .frame(minHeight: 100)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle(mode == .create ? "New Recipe" : "Edit Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    save()
                }
                .fontWeight(.bold)
                .foregroundStyle(AppTheme.accent)
            }
        }
        .alert("Recipe already saved", isPresented: $showDuplicateAlert) {
            Button("OK") { dismiss() }
        } message: {
            Text("A recipe with this URL or title already exists.")
        }
    }

    private func save() {
        var toSave = workingRecipe
        if toSave.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toSave.title = "Untitled Recipe"
        }

        switch mode {
        case .create:
            let (added, _) = store.add(toSave)
            if added {
                dismiss()
            } else {
                showDuplicateAlert = true
            }
        case .edit:
            store.update(toSave)
            dismiss()
        }
    }

    private func typeLabel(_ type: Recipe.SourceType) -> String {
        switch type {
        case .manual: return "Manual"
        case .web: return "Web"
        case .instagram: return "Instagram"
        case .tiktok: return "TikTok"
        case .youtube: return "YouTube"
        case .pinterest: return "Pinterest"
        case .other: return "Other"
        }
    }
}

private struct IngredientsEditor: View {
    @Binding var ingredients: [String]
    @State private var newIngredient: String = ""

    var body: some View {
        VStack(alignment: .leading) {
            ForEach(ingredients.indices, id: \.self) { index in
                HStack {
                    TextField("Ingredient", text: Binding(
                        get: { ingredients[index] },
                        set: { ingredients[index] = $0 }
                    ))
                    Button(role: .destructive) {
                        ingredients.remove(at: index)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }

            HStack {
                TextField("Add ingredient", text: $newIngredient)
                Button {
                    addIngredient()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                .disabled(newIngredient.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func addIngredient() {
        let trimmed = newIngredient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        ingredients.append(trimmed)
        newIngredient = ""
    }
}

private struct StepsEditor: View {
    @Binding var steps: [Recipe.Step]
    @State private var newStepText: String = ""
    @State private var newStepMinutes: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(steps.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        Text("\(index + 1).")
                            .font(.subheadline.bold())
                        TextField("Step", text: Binding(
                            get: { steps[index].text },
                            set: { steps[index].text = $0 }
                        ), axis: .vertical)
                    }

                    HStack {
                        TextField("Minutes (optional)", text: Binding(
                            get: {
                                if let m = steps[index].estimatedMinutes {
                                    return String(m)
                                }
                                return ""
                            },
                            set: { value in
                                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                                if let m = Int(trimmed) {
                                    steps[index].estimatedMinutes = m
                                } else if trimmed.isEmpty {
                                    steps[index].estimatedMinutes = nil
                                }
                            }
                        ))
                        .keyboardType(.numberPad)

                        Spacer()

                        Button(role: .destructive) {
                            steps.remove(at: index)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                TextField("Add step", text: $newStepText, axis: .vertical)
                HStack {
                    TextField("Minutes (optional)", text: $newStepMinutes)
                        .keyboardType(.numberPad)
                    Spacer()
                    Button {
                        addStep()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .font(.footnote)
                .foregroundColor(.secondary)
            }
        }
    }

    private func addStep() {
        let trimmed = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let minutes = Int(newStepMinutes.trimmingCharacters(in: .whitespacesAndNewlines))
        let step = Recipe.Step(text: trimmed, estimatedMinutes: minutes)
        steps.append(step)
        newStepText = ""
        newStepMinutes = ""
    }
}

// MARK: - Photo & Tags Editors

private struct PhotoPickerView: View {
    @Binding var imageData: Data?
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if let image = previewImage {
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AppTheme.accentSoft.opacity(0.3))
                            .frame(width: 80, height: 80)
                        Image(systemName: "photo")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                }

                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    HStack {
                        Image(systemName: "photo.on.rectangle.angled")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                        Text(imageData == nil ? "Choose Photo" : "Change Photo")
                    }
                }
                .onChange(of: pickerItem) { _, newValue in
                    guard let newValue else { return }
                    Task {
                        if let data = try? await newValue.loadTransferable(type: Data.self) {
                            await MainActor.run {
                                imageData = data
                            }
                        }
                    }
                }

                if imageData != nil {
                    Spacer()
                    Button(role: .destructive) {
                        imageData = nil
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }

            Text("An optional thumbnail helps you spot recipes faster in the list.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var previewImage: Image? {
        guard
            let imageData,
            let uiImage = UIImage(data: imageData)
        else { return nil }
        return Image(uiImage: uiImage)
    }
}

private struct AdditionalPhotosEditor: View {
    @Binding var photos: [Data]
    @State private var pickerItems: [PhotosPickerItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(photos.indices, id: \.self) { index in
                            ZStack(alignment: .topTrailing) {
                                if let img = imageFromData(photos[index]) {
                                    img
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 80, height: 80)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                Button(role: .destructive) {
                                    photos.remove(at: index)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                }
                                .offset(x: 6, y: -6)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            PhotosPicker(selection: $pickerItems, maxSelectionCount: 1, matching: .images, photoLibrary: .shared()) {
                Label("Add photo", systemImage: "photo.badge.plus")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.accent)
            }
            .onChange(of: pickerItems) { _, newValue in
                guard let item = newValue.first else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            photos.append(data)
                            pickerItems = []
                        }
                    }
                }
            }
        }
    }

    private func imageFromData(_ data: Data) -> Image? {
        guard let uiImage = UIImage(data: data) else { return nil }
        return Image(uiImage: uiImage)
    }
}

private struct TagsEditor: View {
    @Binding var tags: [String]
    @State private var newTag: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            HStack(spacing: 4) {
                                Text(tag)
                                Button {
                                    remove(tag)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                }
                                .buttonStyle(.plain)
                            }
                            .font(.caption)
                            .padding(.horizontal, AppTheme.pillPaddingHorizontal)
                            .padding(.vertical, AppTheme.pillPaddingVertical)
                            .frame(minHeight: AppTheme.pillMinHeight)
                            .background(AppTheme.accentSoft.opacity(0.4))
                            .foregroundStyle(AppTheme.accent)
                            .clipShape(Capsule())
                        }
                    }
                }
            }

            HStack {
                TextField("Add tag (e.g. Dinner, Vegan)", text: $newTag)
                Button {
                    addTag()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
                .disabled(newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func addTag() {
        let trimmed = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let normalized = trimmed
        if !tags.contains(where: { $0.caseInsensitiveCompare(normalized) == .orderedSame }) {
            tags.append(normalized)
        }
        newTag = ""
    }

    private func remove(_ tag: String) {
        tags.removeAll(where: { $0.caseInsensitiveCompare(tag) == .orderedSame })
    }
}

// MARK: - Cook Mode (Unique Twist)

/// A focused, full-screen experience that walks you through steps with large text and optional timers.
struct CookModeView: View {
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe

    @State private var currentIndex: Int = 0
    @State private var remainingSeconds: Int? = nil
    @State private var timerActive: Bool = false
    @State private var timer: Timer? = nil

    private var currentStep: Recipe.Step? {
        guard recipe.steps.indices.contains(currentIndex) else { return nil }
        return recipe.steps[currentIndex]
    }

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    Spacer()
                    Text(recipe.title.isEmpty ? "Cook Mode" : recipe.title)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    if !recipe.steps.isEmpty {
                        Text("\(currentIndex + 1)/\(recipe.steps.count)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                if let step = currentStep {
                    VStack(spacing: 16) {
                        Text(step.text)
                            .font(.title2)
                            .multilineTextAlignment(.center)
                            .padding()

                        if let est = step.estimatedMinutes {
                            timerView(estimatedMinutes: est)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(AppTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
                } else {
                    Text("No steps yet. Edit this recipe to add some.")
                        .foregroundColor(.secondary)
                }

                Spacer()

                HStack {
                    Button {
                        previous()
                    } label: {
                        HStack {
                            Image(systemName: "chevron.left")
                                .symbolRenderingMode(.hierarchical)
                            Text("Back")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.accent)
                    .disabled(currentIndex == 0)

                    Button {
                        next()
                    } label: {
                        HStack {
                            Text(currentIndex == recipe.steps.count - 1 ? "Done" : "Next")
                            Image(systemName: "chevron.right")
                                .symbolRenderingMode(.hierarchical)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .disabled(recipe.steps.isEmpty)
                }
            }
            .padding()
        }
        .onDisappear {
            invalidateTimer()
        }
    }

    @ViewBuilder
    private func timerView(estimatedMinutes: Int) -> some View {
        VStack(spacing: 8) {
            if let remainingSeconds {
                Text(formatTime(remainingSeconds))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
            } else {
                Text("\(estimatedMinutes) min suggested")
                    .font(.headline)
            }

            HStack {
                Button {
                    toggleTimer(estimatedMinutes: estimatedMinutes)
                } label: {
                    Label(
                        remainingSeconds == nil ? "Start Timer" : (timerActive ? "Pause" : "Resume"),
                        systemImage: remainingSeconds == nil ? "timer" : (timerActive ? "pause.fill" : "play.fill")
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)

                if remainingSeconds != nil {
                    Button(role: .destructive) {
                        resetTimer()
                    } label: {
                        Image(systemName: "gobackward")
                            .symbolRenderingMode(.hierarchical)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.accent)
                }
            }
        }
    }

    // MARK: - Navigation

    private func previous() {
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        resetTimer()
    }

    private func next() {
        if currentIndex < recipe.steps.count - 1 {
            currentIndex += 1
            resetTimer()
        } else {
            dismiss()
        }
    }

    // MARK: - Timer Logic

    private func toggleTimer(estimatedMinutes: Int) {
        if remainingSeconds == nil {
            remainingSeconds = estimatedMinutes * 60
            startTimer()
        } else {
            if timerActive {
                pauseTimer()
            } else {
                startTimer()
            }
        }
    }

    private func startTimer() {
        guard remainingSeconds ?? 0 > 0 else { return }
        timerActive = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if let value = remainingSeconds, value > 0 {
                remainingSeconds = value - 1
            } else {
                timerActive = false
                timer?.invalidate()
            }
        }
    }

    private func pauseTimer() {
        timerActive = false
        timer?.invalidate()
    }

    private func resetTimer() {
        timerActive = false
        remainingSeconds = nil
        timer?.invalidate()
    }

    private func invalidateTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func formatTime(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", minutes, secs)
    }
}

// MARK: - Grocery List

struct GroceryListView: View {
    @StateObject private var grocery = GroceryManager.shared
    @EnvironmentObject private var store: RecipeManager
    @State private var expandedDishes: Set<String> = []

    /// Group items by dish (recipe). Only include ingredients that have a measurement (tbsp, tsp, g, ml, etc.); titles (dish names) kept.
    private var itemsByDish: [(id: String, title: String, items: [GroceryItem])] {
        var sections: [(id: String, title: String, items: [GroceryItem])] = []
        let recipeIDs = Set(grocery.items.flatMap(\.recipeIDs))
        for rid in recipeIDs {
            let recipe = store.recipes.first(where: { $0.id == rid })
            let title = recipe?.title.isEmpty == false ? recipe!.title : "Untitled"
            let items = grocery.items.filter { $0.recipeIDs.contains(rid) && GroceryManager.hasMeasurement($0) }
            if !items.isEmpty {
                sections.append((id: rid.uuidString, title: title, items: items))
            }
        }
        sections.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        let otherItems = grocery.items.filter { $0.recipeIDs.isEmpty && GroceryManager.hasMeasurement($0) }
        if !otherItems.isEmpty {
            sections.append((id: "other", title: "Other", items: otherItems))
        }
        return sections
    }

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if grocery.items.isEmpty {
                        emptyState
                    } else {
                        shoppingListCard
                        if grocery.items.contains(where: { $0.isChecked }) {
                            clearCheckedButton
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Grocery")
        .onAppear {
            grocery.removeNonIngredientItems()
            grocery.removeItemsWithoutMeasurement()
            if expandedDishes.isEmpty, !itemsByDish.isEmpty {
                expandedDishes = Set(itemsByDish.map(\.id))
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if grocery.items.contains(where: { $0.isChecked }) {
                    Button("Clear checked") {
                        grocery.removeChecked()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Shopping list")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
                .textCase(.uppercase)
            Text("Ingredients to buy")
                .font(.system(.largeTitle, design: .rounded).bold())
                .foregroundStyle(.primary)
            Text("From your saved recipes. Tap to mark as got.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One card with accordion sections per aisle.
    private var shoppingListCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "cart.fill")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.accent)
                Text("Shopping list")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(grocery.items.count) item\(grocery.items.count == 1 ? "" : "s")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 12)

            ForEach(Array(itemsByDish.enumerated()), id: \.element.id) { index, dishGroup in
                dishSection(id: dishGroup.id, title: dishGroup.title, items: dishGroup.items, isLast: index == itemsByDish.count - 1)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)
    }

    private func dishSection(id: String, title: String, items: [GroceryItem], isLast: Bool) -> some View {
        let isExpanded = expandedDishes.contains(id)
        let unchecked = items.filter { !$0.isChecked }
        let checked = items.filter(\.isChecked)
        let ordered = unchecked + checked

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    if isExpanded {
                        expandedDishes.remove(id)
                    } else {
                        expandedDishes.insert(id)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppTheme.accentSoft.opacity(0.4))
                            .frame(width: 36, height: 36)
                        Image(systemName: "fork.knife")
                            .font(.subheadline)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("\(items.count) ingredient\(items.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            expandedDishes.remove(id)
                            grocery.removeItems(items)
                        }
                    } label: {
                        Image(systemName: "trash.circle.fill")
                            .font(.subheadline)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(title) ingredients")
                }
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(ordered) { item in
                        ingredientRow(item: item)
                    }
                }
                .padding(.leading, 4)
                .padding(.bottom, 12)
            }
            if !isLast {
                Divider()
                    .background(Color(.separator).opacity(0.4))
                    .padding(.vertical, 4)
            }
        }
    }

    /// One ingredient per row: checkbox to complete, then name and quantity; tap checkbox to mark got.
    private func ingredientRow(item: GroceryItem) -> some View {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let quantity = item.quantity?.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(alignment: .top, spacing: 12) {
            Button {
                grocery.toggleChecked(item)
            } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(item.isChecked ? AppTheme.accent : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isChecked ? "Mark as not got" : "Mark as got")
            .accessibilityHint("Tap to \(item.isChecked ? "uncheck" : "check") this ingredient")

            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.subheadline)
                    .fontWeight(.regular)
                    .strikethrough(item.isChecked)
                    .foregroundStyle(item.isChecked ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let q = quantity, !q.isEmpty {
                    Text(q)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)

            Button {
                grocery.removeItem(item)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }

    private func aisleIcon(_ aisle: String) -> String {
        let lower = aisle.lowercased()
        if lower.contains("produce") { return "leaf.fill" }
        if lower.contains("dairy") || lower.contains("egg") { return "drop.fill" }
        if lower.contains("meat") || lower.contains("seafood") { return "fish.fill" }
        if lower.contains("bakery") { return "birthday.cake.fill" }
        if lower.contains("frozen") { return "snowflake" }
        if lower.contains("pantry") { return "cabinet.fill" }
        if lower.contains("spice") || lower.contains("oil") { return "leaf.circle.fill" }
        return "cart.fill"
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "cart.badge.plus")
                .font(.system(size: 40, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.accent)
            Text("No items yet")
                .font(.headline)
            Text("Add ingredients from your recipes: open a recipe and tap the menu, then \"Add to Grocery List\".")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var clearCheckedButton: some View {
        Button {
            grocery.removeChecked()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                Text("Clear checked items")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(AppTheme.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(AppTheme.accentSoft.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Meal Plan

struct MealPlanView: View {
    @StateObject private var mealPlan = MealPlanManager.shared
    @EnvironmentObject private var store: RecipeManager
    @State private var weekStart = Calendar.current.startOfDay(for: Date())

    private var weekSlots: [(date: Date, slots: [MealPlanSlot])] {
        mealPlan.weekSlots(starting: weekStart)
    }

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    private let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d"
        return f
    }()

    var body: some View {
        List {
            ForEach(weekSlots, id: \.date) { date, slots in
                Section {
                    ForEach(["Breakfast", "Lunch", "Dinner", "Snack"], id: \.self) { label in
                        let slot = slots.first { $0.mealLabel == label }
                        let recipe = slot?.recipeID.flatMap { id in store.recipes.first { $0.id == id } }
                        NavigationLink {
                            RecipePickerView(
                                selectedRecipeID: Binding(
                                    get: { slot?.recipeID },
                                    set: { mealPlan.assignRecipe(recipeID: $0, to: date, mealLabel: label) }
                                )
                            )
                            .environmentObject(store)
                        } label: {
                            HStack {
                                Text(label)
                                    .foregroundColor(.secondary)
                                Spacer()
                                if let r = recipe {
                                    Text(r.title)
                                        .lineLimit(1)
                                        .foregroundColor(.primary)
                                } else {
                                    Text("Add recipe")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                } header: {
                    Label(dayFormatter.string(from: date) + " " + shortDateFormatter.string(from: date), systemImage: "calendar")
                        .font(.subheadline.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Meal Plan")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 16) {
                    Button { previousWeek() } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                    Button { nextWeek() } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
        }
    }

    private func previousWeek() {
        weekStart = Calendar.current.date(byAdding: .day, value: -7, to: weekStart) ?? weekStart
    }

    private func nextWeek() {
        weekStart = Calendar.current.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
    }
}

struct RecipePickerView: View {
    @EnvironmentObject private var store: RecipeManager
    @Binding var selectedRecipeID: UUID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Button("Clear selection") {
                selectedRecipeID = nil
                dismiss()
            }
            .foregroundStyle(AppTheme.accent)
            ForEach(store.recipes) { recipe in
                Button {
                    selectedRecipeID = recipe.id
                    dismiss()
                } label: {
                    HStack {
                        Text(recipe.title.isEmpty ? "Untitled" : recipe.title)
                        if selectedRecipeID == recipe.id {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Choose Recipe")
    }
}

// MARK: - Meal Plan Quick Add Sheet

private struct MealPlanQuickAddSheet: View {
    let recipe: Recipe
    @EnvironmentObject private var mealPlan: MealPlanManager
    @Environment(\.dismiss) private var dismiss

    private let mealLabels = ["Breakfast", "Lunch", "Dinner", "Snack"]
    private var weekDates: [Date] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE M/d"
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                ForEach(weekDates, id: \.self) { date in
                    Section(dayFormatter.string(from: date)) {
                        ForEach(mealLabels, id: \.self) { label in
                            Button {
                                mealPlan.assignRecipe(recipeID: recipe.id, to: date, mealLabel: label)
                                dismiss()
                            } label: {
                                HStack {
                                    Text(label)
                                    Spacer()
                                    Image(systemName: "plus.circle.fill")
                                        .symbolRenderingMode(.hierarchical)
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Add to Meal Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
    }
}

// MARK: - Share Sheet (UIKit)

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

