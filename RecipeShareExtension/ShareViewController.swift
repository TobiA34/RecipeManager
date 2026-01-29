import UIKit
import Social
import UniformTypeIdentifiers

/// Minimal Share Extension controller that forwards the shared URL
/// into the main app using the custom recipemanager://import?url=...
/// deep link that `RecipeManagerApp` already handles.
///
/// Hook this file up to a Share Extension target in Xcode
/// (iOS → Application Extension → Share Extension) and set the
/// extension's principal class to `$(PRODUCT_MODULE_NAME).ShareViewController`.
final class ShareViewController: SLComposeServiceViewController {

    // Allow user to hit "Post" straight away – we don't need extra text here.
    override func isContentValid() -> Bool {
        true
    }

    override func didSelectPost() {
        // Called when the user taps Post in the share sheet.
        guard let extensionItem = extensionContext?.inputItems.first as? NSExtensionItem,
              let attachments = extensionItem.attachments
        else {
            complete()
            return
        }

        // Look for the first URL in the shared items.
        for provider in attachments {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] item, _ in
                    guard let self else { return }
                    defer { self.complete() }

                    guard let url = item as? URL else { return }
                    self.openInHostApp(url: url)
                }
                return
            }
        }

        // If there was no URL we care about, just finish quietly.
        complete()
    }

    // MARK: - Deep link into the main app

    private func openInHostApp(url: URL) {
        // Build recipemanager://import?url=ENCODED_URL
        let raw = url.absoluteString
        guard let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let deepLink = URL(string: "recipemanager://import?url=\(encoded)") else {
            return
        }

        // Ask the system to open the main app with this URL.
        // `RecipeManagerApp` already handles this in `onOpenURL`.
        extensionContext?.open(deepLink, completionHandler: { _ in })
    }

    private func complete() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}

