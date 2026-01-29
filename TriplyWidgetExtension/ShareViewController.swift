//
//  ShareViewController.swift
//  TriplyWidgetExtension
//
//  Created by Tobi Adegoroye on 29/01/2026.
//

import UIKit
import Social
import UniformTypeIdentifiers
import AVFoundation

/// Share Extension controller that shows an "Importing Recipe"
/// UI (thumbnail, categories, progress) and forwards the shared URL
/// into the main app using the custom recipemanager://import?url=...
/// deep link that `RecipeManagerApp` already handles.
final class ShareViewController: SLComposeServiceViewController, UITableViewDataSource, UITableViewDelegate {

    // MARK: - UI elements

    private let cardView = UIView()
    private let imageContainerView = UIView()
    private let imageView = UIImageView()
    /// Placeholder when no image/video (gradient + icon).
    private let placeholderView = UIView()
    private let placeholderIconView = UIImageView()
    /// Recipe title overlaid on the video/thumbnail (e.g. "Chicken Alfredo").
    private let recipeTitleOverlayLabel = UILabel()
    private let categoryStack = UIStackView()
    private let progressTitleLabel = UILabel()
    private let progressSubtitleLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)

    private var progressTimer: Timer?
    /// Steal first responder so the compose text view never gets focus and the keyboard doesn't show.
    private let hiddenTextField = UITextField()
    /// Category chosen by the user (e.g. "Main Dishes"); written to App Group when saving.
    private var selectedCategory: String?
    /// Auto-save runs once when the extension appears; then we open the app and complete.
    private var hasAutoSaved = false

    private static let categoryNames = ["Appetizers", "Bakery", "Breakfast", "Desserts", "Main Dishes"]

    // MARK: - Lifecycle

    private static let appGroupID = "group.com.tobiadegoroye.recipemanager"
    private static let recipeListFileName = "recipe_list.json"

    /// Lightweight recipe entry read from App Group (must match main app's RecipeListEntry).
    private struct RecipeListEntry: Codable {
        let id: String
        let title: String
    }

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let recipesTableContainer = UIView()
    private let recipesSectionLabel = UILabel()
    private let recipesTableView = UITableView(frame: .zero, style: .plain)
    private var recipeListEntries: [RecipeListEntry] = []

    /// All input items (host may put caption in attributedContentText, URL in attachments).
    private var allInputItems: [NSExtensionItem] {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else { return [] }
        return items
    }

    /// All attachments from all input items (some apps put URL in a separate item).
    private var allAttachments: [NSItemProvider] {
        allInputItems.flatMap { $0.attachments ?? [] }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = UIColor.black.withAlphaComponent(0.2)
        // Prevent compose text view from getting focus: make a hidden field first responder, then resign in viewDidAppear.
        hiddenTextField.isHidden = true
        hiddenTextField.isUserInteractionEnabled = false
        hiddenTextField.frame = .zero
        view.addSubview(hiddenTextField)
        setupUI()
        loadRecipeList()
        loadThumbnailIfPossible()
        preloadRecipeTitleForOverlay()
        startProgressAnimation()
    }

    /// Load recipe list from App Group (written by main app) and reload the table.
    private func loadRecipeList() {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) else { return }
        let listURL = container.appendingPathComponent(Self.recipeListFileName)
        guard FileManager.default.fileExists(atPath: listURL.path),
              let data = try? Data(contentsOf: listURL),
              let decoded = try? JSONDecoder().decode([RecipeListEntry].self, from: data) else {
            recipesTableContainer.isHidden = true
            return
        }
        recipeListEntries = decoded
        recipesTableContainer.isHidden = recipeListEntries.isEmpty
        recipesTableView.reloadData()
    }

    /// Pre-load caption/title so we can show the recipe name on the video card (e.g. "Chicken Alfredo" from video caption).
    private func preloadRecipeTitleForOverlay() {
        let attachments = allAttachments
        let inputItems = allInputItems
        let composeText = contentText.trimmingCharacters(in: .whitespacesAndNewlines)
        collectCaptionAndTitle(composeText: composeText, attachments: attachments, inputItems: inputItems) { [weak self] caption, title in
            guard let self else { return }
            if let t = title, !t.isEmpty {
                self.recipeTitleOverlayLabel.text = t
            }
            if self.recipeTitleOverlayLabel.text?.isEmpty ?? true {
                self.loadSharedURL(from: attachments) { url in
                    guard let url else { return }
                    DispatchQueue.main.async {
                        if self.recipeTitleOverlayLabel.text?.isEmpty ?? true {
                            self.recipeTitleOverlayLabel.text = Self.titleForURL(url)
                        }
                    }
                }
            }
        }
    }

    private static func titleForURL(_ url: URL) -> String {
        let host = (url.host ?? "").lowercased()
        if host.contains("tiktok") { return "TikTok Video" }
        if host.contains("instagram") { return "Instagram" }
        if host.contains("youtube") || host.contains("youtu.be") { return "YouTube Video" }
        if host.contains("pinterest") { return "Pinterest" }
        return url.lastPathComponent.isEmpty ? (host.isEmpty ? "Recipe" : host) : url.lastPathComponent
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        dismissComposeKeyboardIfNeeded()
    }

    /// Recursively find and hide all text views/fields and dismiss keyboard.
    private func dismissComposeKeyboardIfNeeded() {
        func findTextInputs(in v: UIView, into result: inout [UIView]) {
            if v is UITextView || v is UITextField {
                result.append(v)
            }
            for sub in v.subviews {
                findTextInputs(in: sub, into: &result)
            }
        }
        var inputs: [UIView] = []
        findTextInputs(in: view, into: &inputs)
        inputs.forEach { v in
            if let tv = v as? UITextView {
                tv.isHidden = true
                tv.isEditable = false
                if tv.isFirstResponder { tv.resignFirstResponder() }
            }
            if v is UITextField, v !== hiddenTextField {
                v.isHidden = true
                if v.isFirstResponder { v.resignFirstResponder() }
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applySaveButtonTitle()
        hiddenTextField.becomeFirstResponder()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        applySaveButtonTitle()
        hiddenTextField.resignFirstResponder()
        view.endEditing(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.applySaveButtonTitle() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.applySaveButtonTitle() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.view.endEditing(true)
            self?.dismissComposeKeyboardIfNeeded()
        }
        // Auto-save: run save flow once and open the app without requiring the user to tap Save.
        guard !hasAutoSaved else { return }
        hasAutoSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.performSave()
        }
    }

    /// Set "Save" on the Post button so it appears in the share sheet (host may use navigationItem or nav bar topItem).
    private func applySaveButtonTitle() {
        navigationItem.rightBarButtonItem?.title = "Save"
        if let nav = navigationController, let top = nav.navigationBar.topItem {
            top.rightBarButtonItem?.title = "Save"
        }
        // Some hosts embed us in another nav stack; try parent's topItem.
        if let parentNav = parent as? UINavigationController, let top = parentNav.navigationBar.topItem {
            top.rightBarButtonItem?.title = "Save"
        }
    }

    // User can tap Save to finish; validation is trivial.
    override func isContentValid() -> Bool {
        true
    }

    override func didSelectPost() {
        performSave()
    }

    /// Run save/import flow (from nav bar Post/Save or from the in-card Save button). Uses caption/title from compose, attributedContentText, and all plain-text attachments.
    private func performSave() {
        view.endEditing(true)

        let attachments = allAttachments
        let inputItems = allInputItems
        let composeText = contentText.trimmingCharacters(in: .whitespacesAndNewlines)

        collectCaptionAndTitle(composeText: composeText, attachments: attachments, inputItems: inputItems) { [weak self] caption, title in
            guard let self else { return }
            let sharedText = caption

            // 1) Caption (or compose) contains a URL — use it with full caption and title.
            if !sharedText.isEmpty, let urlFromCaption = Self.extractURL(from: sharedText) {
                self.saveAndOpenInHostApp(url: urlFromCaption, sharedText: sharedText, title: title)
                return
            }

            if attachments.isEmpty {
                if !sharedText.isEmpty {
                    self.writePendingAndOpen(sharedText: sharedText, title: title)
                } else {
                    self.complete()
                }
                return
            }

            // 2) Get URL from URL attachment or from plain-text attachment; use collected caption and title.
            self.loadSharedURL(from: attachments) { [weak self] url in
                guard let self else { return }
                if let url = url {
                    let text = sharedText.isEmpty ? nil : sharedText
                    DispatchQueue.main.async {
                        self.saveAndOpenInHostApp(url: url, sharedText: text ?? "", title: title)
                    }
                    return
                }
                if !sharedText.isEmpty {
                    self.writePendingAndOpen(sharedText: sharedText, title: title)
                    return
                }
                self.loadPlainText(from: attachments) { [weak self] loaded in
                    guard let self else { return }
                    let text = loaded?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if !text.isEmpty {
                        DispatchQueue.main.async {
                            self.writePendingAndOpen(sharedText: text, title: Self.titleFromCaption(text))
                        }
                    } else {
                        self.tryPasteboardThenOpenApp()
                    }
                }
            }
        }
    }

    /// When share gave no URL/text: check pasteboard for a recipe link (e.g. user copied TikTok link), then always open app (with paste prompt if needed).
    private func tryPasteboardThenOpenApp() {
        let pasteboard = UIPasteboard.general
        let pasteString = pasteboard.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let url = Self.extractURL(from: pasteString), Self.isRecipeLikeURL(url) {
            writeToAppGroup(url: url.absoluteString, text: pasteString.isEmpty ? nil : pasteString)
        } else {
            writeToAppGroup(url: nil, text: nil)
            if let suite = UserDefaults(suiteName: Self.appGroupID) {
                suite.set(true, forKey: "pendingImportPasteRequired")
                suite.synchronize()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.openInHostApp()
        }
    }

    private static func isRecipeLikeURL(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased()
        return host.contains("tiktok") || host.contains("instagram") || host.contains("youtube") || host.contains("youtu.be")
            || host.contains("pinterest") || host.contains("allrecipes") || host.contains("food") || url.scheme == "http" || url.scheme == "https"
    }

    /// Load the first plain-text attachment (e.g. video caption); calls completion on main queue.
    private func loadPlainText(from attachments: [NSItemProvider], completion: @escaping (String?) -> Void) {
        guard let provider = attachments.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
            let text = (item as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { completion(text?.isEmpty == false ? text : nil) }
        }
    }

    /// Load all plain-text attachments and concatenate (e.g. caption + URL from different attachments). Completion on main queue.
    private func loadAllPlainText(from attachments: [NSItemProvider], completion: @escaping (String) -> Void) {
        let providers = attachments.filter { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }
        guard !providers.isEmpty else {
            DispatchQueue.main.async { completion("") }
            return
        }
        var results: [String] = []
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                let text = (item as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !text.isEmpty { results.append(text) }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            let combined = results.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
            completion(combined)
        }
    }

    /// Collect video caption and title from compose field, NSExtensionItem.attributedContentText, and all plain-text attachments.
    /// Title is the first line of caption that looks like a title (or first line); caption is full text for notes/parsing.
    private func collectCaptionAndTitle(
        composeText: String,
        attachments: [NSItemProvider],
        inputItems: [NSExtensionItem],
        completion: @escaping (_ caption: String, _ title: String?) -> Void
    ) {
        var parts: [String] = []
        let compose = composeText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !compose.isEmpty { parts.append(compose) }
        for item in inputItems {
            if let attr = item.attributedContentText, attr.length > 0 {
                let s = attr.string.trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { parts.append(s) }
            }
        }
        loadAllPlainText(from: attachments) { [weak self] plainText in
            guard let self else { return }
            if !plainText.isEmpty { parts.append(plainText) }
            let caption = parts.joined(separator: "\n\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
            let title = Self.titleFromCaption(caption)
            DispatchQueue.main.async { completion(caption, title) }
        }
    }

    /// First line of caption that isn’t only a URL (for recipe title); otherwise first non-empty line.
    private static func titleFromCaption(_ caption: String) -> String? {
        let lines = caption.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        for line in lines {
            if extractURL(from: line) == nil || line.count > 80 { return line }
        }
        return lines.first
    }

    private func writePendingAndOpen(sharedText: String, title: String? = nil) {
        let extractedURL = Self.extractURL(from: sharedText)
        let urlString = extractedURL?.absoluteString ?? ""
        writeToAppGroup(url: urlString.isEmpty ? nil : urlString, text: sharedText, title: title)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.openInHostApp()
        }
    }

    // MARK: - UI setup

    private func setupUI() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = true
        scrollView.alwaysBounceVertical = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = 16
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        // "Your recipes" section with list
        recipesSectionLabel.text = "Your recipes"
        recipesSectionLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        recipesSectionLabel.textColor = .label
        recipesSectionLabel.translatesAutoresizingMaskIntoConstraints = false

        recipesTableView.translatesAutoresizingMaskIntoConstraints = false
        recipesTableView.dataSource = self
        recipesTableView.delegate = self
        recipesTableView.isScrollEnabled = false
        recipesTableView.backgroundColor = .secondarySystemGroupedBackground
        recipesTableView.layer.cornerRadius = 12
        recipesTableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        recipesTableView.register(UITableViewCell.self, forCellReuseIdentifier: "RecipeCell")
        recipesTableView.heightAnchor.constraint(equalToConstant: 176).isActive = true

        recipesTableContainer.translatesAutoresizingMaskIntoConstraints = false
        recipesTableContainer.addSubview(recipesSectionLabel)
        recipesTableContainer.addSubview(recipesTableView)
        NSLayoutConstraint.activate([
            recipesSectionLabel.topAnchor.constraint(equalTo: recipesTableContainer.topAnchor),
            recipesSectionLabel.leadingAnchor.constraint(equalTo: recipesTableContainer.leadingAnchor, constant: 16),
            recipesSectionLabel.trailingAnchor.constraint(equalTo: recipesTableContainer.trailingAnchor, constant: -16),
            recipesTableView.topAnchor.constraint(equalTo: recipesSectionLabel.bottomAnchor, constant: 8),
            recipesTableView.leadingAnchor.constraint(equalTo: recipesTableContainer.leadingAnchor, constant: 16),
            recipesTableView.trailingAnchor.constraint(equalTo: recipesTableContainer.trailingAnchor, constant: -16),
            recipesTableView.bottomAnchor.constraint(equalTo: recipesTableContainer.bottomAnchor)
        ])
        contentStack.addArrangedSubview(recipesTableContainer)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = .systemBackground
        cardView.layer.cornerRadius = 24
        cardView.layer.masksToBounds = true
        contentStack.addArrangedSubview(cardView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -8),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16)
        ])

        // Video/thumbnail card with recipe title overlay (like reference: "Chicken Alfredo" on the image)
        imageContainerView.translatesAutoresizingMaskIntoConstraints = false
        imageContainerView.backgroundColor = .secondarySystemBackground
        imageContainerView.layer.cornerRadius = 18
        imageContainerView.clipsToBounds = true
        stack.addArrangedSubview(imageContainerView)

        // Placeholder when no image from video (gradient + icon)
        placeholderView.translatesAutoresizingMaskIntoConstraints = false
        placeholderView.backgroundColor = UIColor.systemGray4
        placeholderView.layer.cornerRadius = 18
        imageContainerView.addSubview(placeholderView)
        placeholderIconView.translatesAutoresizingMaskIntoConstraints = false
        placeholderIconView.contentMode = .scaleAspectFit
        placeholderIconView.tintColor = .white
        placeholderIconView.image = UIImage(systemName: "play.rectangle.fill")
        placeholderIconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 56, weight: .medium)
        placeholderView.addSubview(placeholderIconView)
        NSLayoutConstraint.activate([
            placeholderView.topAnchor.constraint(equalTo: imageContainerView.topAnchor),
            placeholderView.leadingAnchor.constraint(equalTo: imageContainerView.leadingAnchor),
            placeholderView.trailingAnchor.constraint(equalTo: imageContainerView.trailingAnchor),
            placeholderView.bottomAnchor.constraint(equalTo: imageContainerView.bottomAnchor),
            placeholderIconView.centerXAnchor.constraint(equalTo: placeholderView.centerXAnchor),
            placeholderIconView.centerYAnchor.constraint(equalTo: placeholderView.centerYAnchor)
        ])

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = .clear
        imageView.layer.cornerRadius = 18
        imageContainerView.addSubview(imageView)

        recipeTitleOverlayLabel.translatesAutoresizingMaskIntoConstraints = false
        recipeTitleOverlayLabel.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        recipeTitleOverlayLabel.textColor = .white
        recipeTitleOverlayLabel.textAlignment = .left
        recipeTitleOverlayLabel.text = "Importing Recipe"
        recipeTitleOverlayLabel.layer.shadowColor = UIColor.black.cgColor
        recipeTitleOverlayLabel.layer.shadowRadius = 2
        recipeTitleOverlayLabel.layer.shadowOpacity = 0.8
        recipeTitleOverlayLabel.layer.shadowOffset = .zero
        recipeTitleOverlayLabel.numberOfLines = 2
        imageContainerView.addSubview(recipeTitleOverlayLabel)

        NSLayoutConstraint.activate([
            imageContainerView.heightAnchor.constraint(equalToConstant: 220),
            imageView.topAnchor.constraint(equalTo: imageContainerView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: imageContainerView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: imageContainerView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: imageContainerView.bottomAnchor),
            recipeTitleOverlayLabel.leadingAnchor.constraint(equalTo: imageContainerView.leadingAnchor, constant: 16),
            recipeTitleOverlayLabel.trailingAnchor.constraint(equalTo: imageContainerView.trailingAnchor, constant: -16),
            recipeTitleOverlayLabel.bottomAnchor.constraint(equalTo: imageContainerView.bottomAnchor, constant: -16)
        ])

        // Categories
        let categoryTitle = UILabel()
        categoryTitle.text = "Select Category"
        categoryTitle.font = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .subheadline).pointSize,
                                               weight: .semibold)
        categoryTitle.textAlignment = .center

        categoryStack.axis = .horizontal
        categoryStack.alignment = .center
        categoryStack.spacing = 8
        categoryStack.distribution = .fillEqually

        let categoriesContainer = UIStackView(arrangedSubviews: [categoryTitle, categoryStack])
        categoriesContainer.axis = .vertical
        categoriesContainer.alignment = .fill
        categoriesContainer.spacing = 8

        stack.addArrangedSubview(categoriesContainer)

        for name in Self.categoryNames {
            let button = makeCategoryChip(title: name)
            button.addTarget(self, action: #selector(categoryTapped(_:)), for: .touchUpInside)
            categoryStack.addArrangedSubview(button)
        }

        // Processing Recipe section (loading feature like reference)
        progressTitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        progressTitleLabel.textAlignment = .left
        progressTitleLabel.textColor = .label
        progressTitleLabel.text = "Processing Recipe"

        progressSubtitleLabel.font = UIFont.systemFont(ofSize: 13)
        progressSubtitleLabel.textAlignment = .left
        progressSubtitleLabel.textColor = .secondaryLabel
        progressSubtitleLabel.text = "This may take 5-20 seconds..."

        progressView.progressTintColor = UIColor.systemGreen
        progressView.trackTintColor = .systemGray5
        progressView.setProgress(0.1, animated: false)

        let progressStack = UIStackView(arrangedSubviews: [progressTitleLabel, progressSubtitleLabel, progressView])
        progressStack.axis = .vertical
        progressStack.spacing = 6
        progressStack.alignment = .fill

        stack.addArrangedSubview(progressStack)
    }

    private func makeCategoryChip(title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        button.backgroundColor = UIColor.systemGray6
        button.setTitleColor(.label, for: .normal)
        button.layer.cornerRadius = 14
        button.isUserInteractionEnabled = true
        button.tag = Self.categoryNames.firstIndex(of: title) ?? -1
        return button
    }

    @objc private func categoryTapped(_ sender: UIButton) {
        let index = sender.tag
        guard index >= 0, index < Self.categoryNames.count else { return }
        selectedCategory = Self.categoryNames[index]
        categoryStack.arrangedSubviews.compactMap { $0 as? UIButton }.forEach { btn in
            let selected = (btn.tag == index)
            btn.backgroundColor = selected ? UIColor.systemGreen.withAlphaComponent(0.3) : UIColor.systemGray6
            btn.setTitleColor(selected ? .systemGreen : .label, for: .normal)
        }
    }

    // MARK: - Loading thumbnail

    private func loadThumbnailIfPossible() {
        let attachments = allAttachments
        guard !attachments.isEmpty else { return }

        // 1) Try image attachment (e.g. preview image from share).
        if let provider = attachments.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { [weak self] item, _ in
                guard let self else { return }
                let uiImage: UIImage?
                if let image = item as? UIImage {
                    uiImage = image
                } else if let url = item as? URL,
                          let data = try? Data(contentsOf: url) {
                    uiImage = UIImage(data: data)
                } else {
                    uiImage = nil
                }
                if let uiImage {
                    DispatchQueue.main.async {
                        self.imageView.image = uiImage
                        self.placeholderView.isHidden = true
                    }
                    return
                }
                DispatchQueue.main.async { self.loadVideoThumbnailIfNeeded(from: attachments) }
            }
            return
        }

        // 2) No image: try video/movie (local file) for a frame. No network — main app will fetch thumbnail via WKWebView.
        loadVideoThumbnailIfNeeded(from: attachments)
    }

    /// Try to get a thumbnail from a video/movie attachment (e.g. shared video from TikTok).
    private func loadVideoThumbnailIfNeeded(from attachments: [NSItemProvider]) {
        guard let provider = attachments.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.movie.identifier) || $0.hasItemConformingToTypeIdentifier(UTType.video.identifier) }) else {
            return
        }
        let typeId = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) ? UTType.movie.identifier : UTType.video.identifier
        provider.loadItem(forTypeIdentifier: typeId, options: nil) { [weak self] item, _ in
            guard let self else { return }
            guard let url = item as? URL else { return }
            let thumbnail = Self.thumbnailImage(from: url)
            if let thumbnail {
                DispatchQueue.main.async {
                    self.imageView.image = thumbnail
                    self.placeholderView.isHidden = true
                }
            }
        }
    }

    private static func thumbnailImage(from videoURL: URL) -> UIImage? {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 600, height: 600)
        let time = CMTime(seconds: 0, preferredTimescale: 600)
        if #available(iOS 18.0, *) {
            var resultImage: UIImage?
            let semaphore = DispatchSemaphore(value: 0)
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, _ in
                if let cgImage { resultImage = UIImage(cgImage: cgImage) }
                semaphore.signal()
            }
            semaphore.wait()
            return resultImage
        } else {
            do {
                let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
                return UIImage(cgImage: cgImage)
            } catch {
                return nil
            }
        }
    }

    /// Get the shared URL from URL attachment or by parsing from plain-text (e.g. TikTok sometimes shares link as text).
    private func loadSharedURL(from attachments: [NSItemProvider], completion: @escaping (URL?) -> Void) {
        if let provider = attachments.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.url.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    DispatchQueue.main.async { completion(url) }
                    return
                }
                self.loadURLFromPlainText(from: attachments, completion: completion)
            }
            return
        }
        loadURLFromPlainText(from: attachments, completion: completion)
    }

    private func loadURLFromPlainText(from attachments: [NSItemProvider], completion: @escaping (URL?) -> Void) {
        loadPlainText(from: attachments) { text in
            guard let text = text else { DispatchQueue.main.async { completion(nil) }; return }
            let url = Self.extractURL(from: text)
            DispatchQueue.main.async { completion(url) }
        }
    }

    private static func extractURL(from text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        guard let match = detector?.firstMatch(in: text, options: [], range: range) else { return nil }
        guard let range = Range(match.range, in: text) else { return nil }
        return URL(string: String(text[range]))
    }

    // MARK: - Progress animation

    private func startProgressAnimation() {
        progressTimer?.invalidate()
        progressView.setProgress(0.1, animated: false)

        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self else { return }
            let next = min(self.progressView.progress + 0.08, 0.95)
            self.progressView.setProgress(next, animated: true)
        }
    }

    // MARK: - Save and open main app

    private func saveAndOpenInHostApp(url: URL, sharedText: String, title: String? = nil) {
        writeToAppGroup(url: url.absoluteString, text: sharedText.isEmpty ? nil : sharedText, title: title)
        openInHostApp()
    }

    private func openInHostApp() {
        guard let deepLink = URL(string: "recipemanager://import") else {
            complete()
            return
        }
        // extensionContext?.open() returns false for Share Extensions, so the host (e.g. TikTok) stays in front.
        // Use the responder chain to get UIApplication and open the URL so Recipe Manager comes to the foreground.
        let opened = openURLViaResponderChain(deepLink)
        if !opened {
            extensionContext?.open(deepLink) { [weak self] _ in }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.complete()
        }
    }

    /// Open a URL by finding UIApplication in the responder chain. Share Extensions cannot use extensionContext?.open to launch the containing app; this workaround opens Recipe Manager so the user lands in the app instead of returning to TikTok.
    @objc private func openURLViaResponderChain(_ url: URL) -> Bool {
        var responder: UIResponder? = self
        while let r = responder {
            if let app = r as? UIApplication {
                if #available(iOS 18.0, *) {
                    app.open(url, options: [:], completionHandler: nil)
                    return true
                } else {
                    return app.perform(Selector(("openURL:")), with: url) != nil
                }
            }
            responder = r.next
        }
        return false
    }

    /// Write URL, caption text, and optional title to App Group so the main app can read them when it opens. Call before openInHostApp().
    private func writeToAppGroup(url: String?, text: String?, title: String? = nil) {
        guard let suite = UserDefaults(suiteName: Self.appGroupID) else { return }
        suite.set(url ?? "", forKey: "pendingImportURL")
        suite.set(text ?? "", forKey: "pendingImportText")
        if let t = title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
            suite.set(t, forKey: "pendingImportTitle")
        }
        if let cat = selectedCategory, !cat.isEmpty { suite.set(cat, forKey: "pendingImportCategory") }
        suite.synchronize()
    }

    private func complete() {
        progressTimer?.invalidate()
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }

    // MARK: - UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        recipeListEntries.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "RecipeCell", for: indexPath)
        if indexPath.row < recipeListEntries.count {
            cell.textLabel?.text = recipeListEntries[indexPath.row].title
            cell.textLabel?.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }
}


