import Foundation

public struct ErrorPresentation: Equatable, Sendable {
    public enum RecoveryAction: String, Equatable, Sendable {
        case retry
        case openSettings
        case dismiss
    }

    public let title: String
    public let message: String
    public let recoveryAction: RecoveryAction?

    public init(title: String, message: String, recoveryAction: RecoveryAction? = nil) {
        self.title = title
        self.message = message
        self.recoveryAction = recoveryAction
    }
}

public struct AppError: Error, Equatable, Sendable {
    public enum Category: String, Codable, Sendable {
        case configuration
        case networking
        case storage
        case analytics
        case advertising
        case purchase
        case remoteConfiguration
        case unknown
    }

    public let category: Category
    public let code: String
    public let technicalMessage: String
    public let presentation: ErrorPresentation
    public let isRetryable: Bool

    public init(
        category: Category,
        code: String,
        technicalMessage: String,
        presentation: ErrorPresentation = .init(
            title: "Something went wrong",
            message: "Please try again.",
            recoveryAction: .retry
        ),
        isRetryable: Bool = false
    ) {
        self.category = category
        self.code = code
        self.technicalMessage = technicalMessage
        self.presentation = presentation
        self.isRetryable = isRetryable
    }
}

extension AppError: LocalizedError {
    public var errorDescription: String? { presentation.message }
}

@available(*, deprecated, renamed: "AppError")
public typealias BaseCoreError = AppError
