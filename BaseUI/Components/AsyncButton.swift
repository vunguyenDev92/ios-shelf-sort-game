import SwiftUI

public struct AsyncButton<Label: View>: View {
    private let role: ButtonRole?
    private let action: @MainActor @Sendable () async throws -> Void
    private let onError: @MainActor (any Error) -> Void
    private let label: () -> Label

    @State private var isRunning = false
    @State private var task: Task<Void, Never>?

    public init(
        role: ButtonRole? = nil,
        action: @escaping @MainActor @Sendable () async throws -> Void,
        onError: @escaping @MainActor (any Error) -> Void = { _ in },
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.role = role
        self.action = action
        self.onError = onError
        self.label = label
    }

    public var body: some View {
        Button(role: role, action: runAction) {
            ZStack {
                label()
                    .opacity(isRunning ? 0 : 1)
                if isRunning {
                    ProgressView()
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: BaseSize.minimumTouchTarget)
        }
        .disabled(isRunning)
        .accessibilityValue(isRunning ? Text("In progress") : Text("Ready"))
        .onDisappear {
            task?.cancel()
            task = nil
            isRunning = false
        }
    }

    private func runAction() {
        guard !isRunning else { return }
        isRunning = true
        task = Task { @MainActor in
            defer {
                isRunning = false
                task = nil
            }
            do {
                try await action()
            } catch is CancellationError {
                // Disappearing views cancel their work without surfacing an error.
            } catch {
                onError(error)
            }
        }
    }
}

public extension AsyncButton where Label == Text {
    init(
        _ titleKey: LocalizedStringKey,
        role: ButtonRole? = nil,
        action: @escaping @MainActor @Sendable () async throws -> Void,
        onError: @escaping @MainActor (any Error) -> Void = { _ in }
    ) {
        self.init(role: role, action: action, onError: onError) {
            Text(titleKey)
        }
    }
}

#Preview {
    AsyncButton("Save", action: {
        try await Task.sleep(nanoseconds: 1_500_000_000)
    })
    .buttonStyle(.borderedProminent)
    .padding()
}
