import BaseCore

/// A small, UI-friendly representation of work that produces a value.
public enum Loadable<Value> {
    case idle
    case loading
    case loaded(Value)
    case failed(ErrorPresentation)

    public var value: Value? {
        guard case let .loaded(value) = self else { return nil }
        return value
    }

    public var error: ErrorPresentation? {
        guard case let .failed(error) = self else { return nil }
        return error
    }

    public var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    public func map<NewValue>(
        _ transform: (Value) throws -> NewValue
    ) rethrows -> Loadable<NewValue> {
        switch self {
        case .idle:
            return .idle
        case .loading:
            return .loading
        case let .loaded(value):
            return .loaded(try transform(value))
        case let .failed(error):
            return .failed(error)
        }
    }
}

extension Loadable: Equatable where Value: Equatable {}
extension Loadable: Sendable where Value: Sendable {}
