//
//  SettingsView.swift
//  RecipeManager
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    private var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
    }

    private var versionString: String {
        if buildNumber.isEmpty {
            return "Version \(appVersion)"
        }
        return "Version \(appVersion) (\(buildNumber))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 36, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Recipe Manager")
                                .font(.headline)
                            Text(versionString)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("1. Open Instagram, TikTok, Safari, or any app with a recipe link.")
                        Text("2. Tap the Share button.")
                        Text("3. Choose \"Recipe Manager\" (or \"Save to Recipe Manager\").")
                        Text("4. Pick a category if shown, then tap Save.")
                        Text("The app will open and your recipe will appear in the list with ingredients and steps when available.")
                    }
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                } header: {
                    Label("Save recipes from other apps", systemImage: "square.and.arrow.down.fill")
                        .font(.subheadline.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }

                Section {
                    Text("Use the + menu to import from a pasted URL, scan a recipe from a photo, or add a recipe manually.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } header: {
                    Label("Import from the app", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }

                Section {
                    Text("If Recipe Manager keeps appearing when you share from TikTok or another app and you don't want it there: in the share sheet tap \"More\" or \"Edit\", then turn off Recipe Manager for that app.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } header: {
                    Label("Hide from share sheet", systemImage: "eye.slash.fill")
                        .font(.subheadline.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
    }
}
