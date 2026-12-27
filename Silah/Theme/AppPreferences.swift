import SwiftUI
import UIKit

/// Applies the chosen language and text size. Every page uses it, so changes show at once.
struct AppPreferences: ViewModifier {
    @Environment(AppSettings.self) private var settings
    // Read so the view updates when the iPhone's own text size changes.
    @Environment(\.dynamicTypeSize) private var inheritedTypeSize

    init() {}

    func body(content: Content) -> some View {
        _ = inheritedTypeSize
        return content
            .environment(\.locale, settings.language.locale)
            .environment(\.layoutDirection, settings.language.isArabic ? .rightToLeft : .leftToRight)
            .dynamicTypeSize(typeSize)
            .tint(Theme.brand)
    }

    /// The slider changes text only: icons have fixed sizes, and it stops before the accessibility
    /// sizes that rearrange the layout. Those are used only when the iPhone itself is set to them.
    private var typeSize: DynamicTypeSize {
        let system = DynamicTypeSize(UIApplication.shared.preferredContentSizeCategory) ?? .large
        let sizes = DynamicTypeSize.allCases.filter { $0.isAccessibilitySize == system.isAccessibilitySize }
        let index = (sizes.firstIndex(of: system) ?? 0) + settings.textSizeStep
        return sizes[min(max(index, 0), sizes.count - 1)]
    }
}

extension View {
    func appPreferences() -> some View { modifier(AppPreferences()) }
}

extension AppAppearance {
    /// Set on the window, so pages that are already open change too.
    @MainActor
    func apply() {
        let style: UIUserInterfaceStyle = switch self {
        case .dark: .dark
        case .light: .light
        case .system: .unspecified
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.windows.forEach { $0.overrideUserInterfaceStyle = style }
        }
    }
}

extension AppLanguage {
    /// Typing starts from the right in Arabic, even when the iPhone itself is in English.
    @MainActor
    func applyToTextFields() {
        UITextField.appearance().semanticContentAttribute = isArabic ? .forceRightToLeft : .forceLeftToRight
    }
}
