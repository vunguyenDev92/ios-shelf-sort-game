import Foundation
import OSLog

/// Writes structured application logs through Unified Logging.
///
/// Messages and metadata keys must be static, non-sensitive text. Dynamic values belong in
/// metadata so their privacy classification can be enforced. Sensitive values are never passed
/// to OSLog. Private values are emitted only in Development and remain OSLog-private there.
public struct OSLogAppLogger: AppLogging {
    private let minimumLevel: LogLevel
    private let renderer: OSLogEntryRenderer
    private let loggers: [LogCategory: Logger]

    public init(
        subsystem: String,
        minimumLevel: LogLevel = .info,
        environment: AppEnvironment
    ) {
        self.minimumLevel = minimumLevel
        self.renderer = OSLogEntryRenderer(environment: environment)
        self.loggers = Dictionary(uniqueKeysWithValues: LogCategory.allCases.map {
            ($0, Logger(subsystem: subsystem, category: $0.rawValue))
        })
    }

    public func log(
        _ level: LogLevel,
        category: LogCategory,
        _ message: String,
        metadata: [String: LogValue],
        file: String,
        function: String,
        line: UInt
    ) {
        guard level >= minimumLevel, let logger = loggers[category] else { return }

        let entry = renderer.render(
            message: message,
            metadata: metadata,
            file: file,
            function: function,
            line: line
        )
        emit(entry.publicMessage, level: level, logger: logger, isPublic: true)

        if let privateMetadata = entry.privateMetadata {
            emit(privateMetadata, level: level, logger: logger, isPublic: false)
        }
    }

    private func emit(
        _ message: String,
        level: LogLevel,
        logger: Logger,
        isPublic: Bool
    ) {
        switch level {
        case .debug:
            if isPublic {
                logger.debug("\(message, privacy: .public)")
            } else {
                logger.debug("\(message, privacy: .private)")
            }
        case .info:
            if isPublic {
                logger.info("\(message, privacy: .public)")
            } else {
                logger.info("\(message, privacy: .private)")
            }
        case .notice:
            if isPublic {
                logger.notice("\(message, privacy: .public)")
            } else {
                logger.notice("\(message, privacy: .private)")
            }
        case .warning:
            if isPublic {
                logger.warning("\(message, privacy: .public)")
            } else {
                logger.warning("\(message, privacy: .private)")
            }
        case .error:
            if isPublic {
                logger.error("\(message, privacy: .public)")
            } else {
                logger.error("\(message, privacy: .private)")
            }
        case .critical:
            if isPublic {
                logger.critical("\(message, privacy: .public)")
            } else {
                logger.critical("\(message, privacy: .private)")
            }
        }
    }
}

struct RenderedOSLogEntry: Equatable {
    let publicMessage: String
    let privateMetadata: String?
}

struct OSLogEntryRenderer: Sendable {
    private let includesPrivatePayloads: Bool

    init(environment: AppEnvironment) {
        self.includesPrivatePayloads = environment == .development
    }

    func render(
        message: String,
        metadata: [String: LogValue],
        file: String,
        function: String,
        line: UInt
    ) -> RenderedOSLogEntry {
        let location = "source=\(file):\(line) function=\(function)"
        guard !metadata.isEmpty else {
            return RenderedOSLogEntry(
                publicMessage: "\(message) | \(location)",
                privateMetadata: nil
            )
        }

        var publicValues: [String] = []
        var privateValues: [String] = []

        for key in metadata.keys.sorted() {
            guard let value = metadata[key] else { continue }

            switch value.privacy {
            case .public:
                publicValues.append("\(key)=\(value.renderedPayload)")
            case .private:
                publicValues.append("\(key)=<private>")
                if includesPrivatePayloads {
                    privateValues.append("\(key)=\(value.renderedPayload)")
                }
            case .sensitive:
                publicValues.append("\(key)=<redacted>")
            }
        }

        let publicMetadata = publicValues.joined(separator: " ")
        let privateMetadata = privateValues.isEmpty
            ? nil
            : "private metadata | \(privateValues.joined(separator: " "))"

        return RenderedOSLogEntry(
            publicMessage: "\(message) | \(publicMetadata) | \(location)",
            privateMetadata: privateMetadata
        )
    }
}

private extension LogValue {
    var renderedPayload: String {
        switch payload {
        case let .string(value):
            return String(reflecting: value)
        case let .integer(value):
            return String(value)
        case let .double(value):
            return String(value)
        case let .boolean(value):
            return String(value)
        }
    }
}
