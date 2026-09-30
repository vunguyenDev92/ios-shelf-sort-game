import BaseCore
import SwiftUI

public struct LoadingStateView: View {
    private let title: LocalizedStringKey

    public init(_ title: LocalizedStringKey = "Loading…") {
        self.title = title
    }

    public var body: some View {
        VStack(spacing: BaseSpacing.medium) {
            ProgressView()
                .controlSize(.large)
            Text(title)
                .font(.body)
                .foregroundStyle(BaseColor.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(BaseSpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

public struct EmptyStateView: View {
    private let title: LocalizedStringKey
    private let message: LocalizedStringKey?
    private let systemImage: String
    private let actionTitle: LocalizedStringKey?
    private let action: (() -> Void)?

    public init(
        title: LocalizedStringKey = "Nothing here yet",
        message: LocalizedStringKey? = nil,
        systemImage: String = "tray",
        actionTitle: LocalizedStringKey? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        BaseStateView(
            title: Text(title),
            message: message.map { Text($0) },
            systemImage: systemImage,
            imageColor: BaseColor.secondaryText,
            actionTitle: actionTitle,
            action: action
        )
    }
}

public struct ErrorStateView: View {
    private let title: Text
    private let message: Text?
    private let recoveryTitle: LocalizedStringKey
    private let recovery: (() -> Void)?

    public init(
        title: LocalizedStringKey = "Something went wrong",
        message: String? = nil,
        retryTitle: LocalizedStringKey = "Try Again",
        retry: (() -> Void)? = nil
    ) {
        self.title = Text(title)
        self.message = message.map(Text.init(verbatim:))
        self.recoveryTitle = retryTitle
        self.recovery = retry
    }

    public init(
        _ presentation: ErrorPresentation,
        recovery: (() -> Void)? = nil
    ) {
        title = Text(verbatim: presentation.title)
        message = Text(verbatim: presentation.message)
        recoveryTitle = Self.title(for: presentation.recoveryAction)
        self.recovery = presentation.recoveryAction == nil ? nil : recovery
    }

    public var body: some View {
        BaseStateView(
            title: title,
            message: message,
            systemImage: "exclamationmark.triangle",
            imageColor: BaseColor.destructive,
            actionTitle: recovery == nil ? nil : recoveryTitle,
            action: recovery
        )
    }

    private static func title(
        for recoveryAction: ErrorPresentation.RecoveryAction?
    ) -> LocalizedStringKey {
        switch recoveryAction {
        case .retry:
            return "Try Again"
        case .openSettings:
            return "Open Settings"
        case .dismiss:
            return "Dismiss"
        case nil:
            return ""
        }
    }
}

private struct BaseStateView: View {
    let title: Text
    let message: Text?
    let systemImage: String
    let imageColor: Color
    let actionTitle: LocalizedStringKey?
    let action: (() -> Void)?

    var body: some View {
        VStack(spacing: BaseSpacing.medium) {
            Image(systemName: systemImage)
                .font(.system(size: BaseSize.stateIcon, weight: .regular))
                .foregroundStyle(imageColor)
                .accessibilityHidden(true)

            VStack(spacing: BaseSpacing.small) {
                title
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BaseColor.primaryText)

                if let message {
                    message
                        .font(.body)
                        .foregroundStyle(BaseColor.secondaryText)
                }
            }
            .multilineTextAlignment(.center)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(minHeight: BaseSize.minimumTouchTarget)
            }
        }
        .padding(BaseSpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("States") {
    ScrollView {
        VStack(spacing: BaseSpacing.large) {
            LoadingStateView("Loading profile…")
                .frame(height: 180)
                .baseCardStyle()
            EmptyStateView(
                title: "No favorites",
                message: "Items you save will appear here.",
                systemImage: "heart",
                actionTitle: "Browse Items",
                action: {}
            )
            .frame(minHeight: 260)
            .baseCardStyle()
            ErrorStateView(message: "Check your connection and try again.", retry: {})
                .frame(minHeight: 260)
                .baseCardStyle()
        }
        .padding()
    }
}
