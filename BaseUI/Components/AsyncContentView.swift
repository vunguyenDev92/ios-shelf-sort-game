import SwiftUI

public struct AsyncContentView<Value, Content: View, EmptyContent: View>: View {
    private let state: Loadable<Value>
    private let retry: (() -> Void)?
    private let isEmpty: (Value) -> Bool
    private let content: (Value) -> Content
    private let emptyContent: () -> EmptyContent

    public init(
        state: Loadable<Value>,
        retry: (() -> Void)? = nil,
        isEmpty: @escaping (Value) -> Bool = { _ in false },
        @ViewBuilder empty: @escaping () -> EmptyContent,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.state = state
        self.retry = retry
        self.isEmpty = isEmpty
        self.emptyContent = empty
        self.content = content
    }

    public var body: some View {
        Group {
            switch state {
            case .idle, .loading:
                LoadingStateView()
            case let .loaded(value):
                if isEmpty(value) {
                    emptyContent()
                } else {
                    content(value)
                }
            case let .failed(error):
                ErrorStateView(error, recovery: retry)
            }
        }
    }
}

public extension AsyncContentView where EmptyContent == EmptyStateView {
    init(
        state: Loadable<Value>,
        retry: (() -> Void)? = nil,
        isEmpty: @escaping (Value) -> Bool = { _ in false },
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.init(
            state: state,
            retry: retry,
            isEmpty: isEmpty,
            empty: { EmptyStateView() },
            content: content
        )
    }
}

#Preview("Async Content") {
    AsyncContentView(
        state: Loadable<[String]>.loaded([]),
        retry: {},
        isEmpty: \[String].isEmpty
    ) { values in
        List(values, id: \.self) { Text($0) }
    }
}
