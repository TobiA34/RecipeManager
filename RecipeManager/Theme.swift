import SwiftUI
import UIKit

/// Light haptic feedback for key actions (favourite, add to list, etc.).
enum HapticHelper {
    static func lightImpact() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// Central place for app-wide colors and styling so the UI
/// feels like a warm recipe app (cream + orange, no green).
enum AppTheme {
    /// Warm cream / off-white (no green tint).
    static let background = Color(red: 1.0, green: 0.97, blue: 0.94)
    static let card = Color.white.opacity(0.98)
    /// Orange accent.
    static let accent = Color(red: 1.00, green: 0.55, blue: 0.25)
    static let accentSoft = Color(red: 1.00, green: 0.78, blue: 0.58)

    /// Section header icon: medium weight, accent color, consistent size.
    static func sectionIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(accent)
    }

    /// Small list bullet (ingredients, etc.).
    static func listBullet() -> some View {
        Image(systemName: "circle.fill")
            .font(.system(size: 6))
            .foregroundStyle(accent)
    }

    /// Consistent pill/capsule sizing so badges and chips don’t look squashed or inconsistent.
    static let pillPaddingHorizontal: CGFloat = 12
    static let pillPaddingVertical: CGFloat = 6
    static let pillMinHeight: CGFloat = 28
}

