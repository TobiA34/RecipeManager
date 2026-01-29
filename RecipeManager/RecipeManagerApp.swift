//
//  RecipeManagerApp.swift
//  RecipeManager
//
//  Created by Tobi Adegoroye on 29/01/2026.
//

import SwiftUI

@main
struct RecipeManagerApp: App {
    @StateObject private var store = RecipeManager.shared
    @StateObject private var grocery = GroceryManager.shared
    @StateObject private var mealPlan = MealPlanManager.shared
    @StateObject private var collections = CollectionManager.shared
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var isLaunchComplete = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                if isLaunchComplete {
                    Group {
                        if hasCompletedOnboarding {
                            ContentView()
                                .onOpenURL { url in
                                    handleIncomingURL(url)
                                }
                                .onChange(of: scenePhase) { _, newPhase in
                                    if newPhase == .active {
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                            processPendingImportIfNeeded()
                                        }
                                    }
                                }
                        } else {
                            OnboardingView(onComplete: {
                                hasCompletedOnboarding = true
                            })
                        }
                    }
                    .environmentObject(store)
                    .environmentObject(grocery)
                    .environmentObject(mealPlan)
                    .environmentObject(collections)
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
                    .zIndex(1)
                }

                LoadingView()
                    .opacity(isLaunchComplete ? 0 : 1)
                    .scaleEffect(isLaunchComplete ? 1.08 : 1)
                    .allowsHitTesting(!isLaunchComplete)
                    .zIndex(0)
            }
            .animation(.easeOut(duration: 0.5), value: isLaunchComplete)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    isLaunchComplete = true
                }
            }
            .preferredColorScheme(.light)
        }
    }

    /// Process recipe data written by the share extension to App Group (when user opened app via share or manually).
    private func processPendingImportIfNeeded() {
        let suite = UserDefaults(suiteName: "group.com.tobiadegoroye.recipemanager")
        let sharedText = suite?.string(forKey: "pendingImportText")
        let sharedURLString = suite?.string(forKey: "pendingImportURL")
        let sharedTitle = suite?.string(forKey: "pendingImportTitle")
        let categoryTag = suite?.string(forKey: "pendingImportCategory")
        let pasteRequired = suite?.bool(forKey: "pendingImportPasteRequired") ?? false
        guard sharedText != nil || (sharedURLString != nil && sharedURLString != "") || pasteRequired else { return }

        suite?.removeObject(forKey: "pendingImportText")
        suite?.removeObject(forKey: "pendingImportURL")
        suite?.removeObject(forKey: "pendingImportTitle")
        suite?.removeObject(forKey: "pendingImportCategory")
        suite?.removeObject(forKey: "pendingImportPasteRequired")

        // Share extension opened with no URL/text (e.g. TikTok share) → show paste link sheet.
        if pasteRequired && (sharedText == nil || sharedText!.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            && (sharedURLString == nil || sharedURLString!.isEmpty) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                store.showPasteLinkFromShare = true
            }
            return
        }

        var urlToUse = sharedURLString.flatMap { URL(string: $0) }
        if urlToUse?.absoluteString == "https://" || urlToUse?.absoluteString.isEmpty == true { urlToUse = nil }
        if urlToUse == nil, let text = sharedText, !text.isEmpty, let extracted = extractURL(from: text) {
            urlToUse = extracted
        }
        let hasText = sharedText.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        guard urlToUse != nil || hasText else { return }

        let titleHint = sharedTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? sharedTitle
            : sharedText?.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespacesAndNewlines)
        runImportAfterShortDelay(
            titleHint: titleHint,
            url: urlToUse,
            text: sharedText,
            categoryTag: categoryTag
        )
    }

    /// Run import on main actor after a delay so the window and Recipes tab are ready; then ContentView can navigate.
    private func runImportAfterShortDelay(titleHint: String?, url: URL?, text: String?, categoryTag: String?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            Task { @MainActor in
                store.importSharedRecipe(
                    titleHint: titleHint,
                    url: url,
                    text: text,
                    sourceBundleID: nil,
                    categoryTag: categoryTag
                )
            }
        }
    }

    /// Handle custom URL scheme from share extension: recipemanager://import (all data comes from App Group).
    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "recipemanager", url.host?.lowercased() == "import" else { return }
        processPendingImportIfNeeded()
    }

    private func extractURL(from text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        guard let match = detector?.firstMatch(in: text, options: [], range: range),
              let range = Range(match.range, in: text) else { return nil }
        return URL(string: String(text[range]))
    }
}
