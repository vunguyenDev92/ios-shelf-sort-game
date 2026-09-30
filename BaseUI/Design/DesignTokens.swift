import SwiftUI

/// Semantic tokens for reusable screens. Applications can layer their own brand
/// colors on top of these adaptive system defaults.
public enum BaseSpacing {
    public static let xSmall: CGFloat = 4
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 16
    public static let large: CGFloat = 24
    public static let xLarge: CGFloat = 32
    public static let xxLarge: CGFloat = 48
}

public enum BaseRadius {
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 12
    public static let large: CGFloat = 20
}

public enum BaseSize {
    /// Apple's recommended minimum touch target.
    public static let minimumTouchTarget: CGFloat = 44
    public static let stateIcon: CGFloat = 44
    public static let remoteImage: CGFloat = 64
}

public enum BaseColor {
    public static let background = Color(uiColor: .systemBackground)
    public static let secondaryBackground = Color(uiColor: .secondarySystemBackground)
    public static let groupedBackground = Color(uiColor: .systemGroupedBackground)
    public static let primaryText = Color.primary
    public static let secondaryText = Color.secondary
    public static let separator = Color(uiColor: .separator)
    public static let accent = Color.accentColor
    public static let destructive = Color(uiColor: .systemRed)
}

public struct BaseCardStyle: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        content
            .padding(BaseSpacing.medium)
            .background(BaseColor.secondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous))
    }
}

public extension View {
    func baseCardStyle() -> some View {
        modifier(BaseCardStyle())
    }
}
