import SwiftUI

@MainActor
public final class AppRouter<Route: Hashable & Sendable>: ObservableObject {
    @Published public var path: [Route]
    @Published public var sheet: Route?
    @Published public var fullScreenCover: Route?

    public init(path: [Route] = []) {
        self.path = path
    }

    public func push(_ route: Route) {
        path.append(route)
    }

    @discardableResult
    public func pop() -> Route? {
        path.popLast()
    }

    public func popToRoot() {
        path.removeAll()
    }

    public func presentSheet(_ route: Route) {
        sheet = route
    }

    public func dismissSheet() {
        sheet = nil
    }

    public func presentFullScreenCover(_ route: Route) {
        fullScreenCover = route
    }

    public func dismissFullScreenCover() {
        fullScreenCover = nil
    }
}

public struct AppNavigationStack<Route: Hashable & Sendable, Root: View, Destination: View>: View {
    @ObservedObject private var router: AppRouter<Route>
    private let root: () -> Root
    private let destination: (Route) -> Destination

    public init(
        router: AppRouter<Route>,
        @ViewBuilder root: @escaping () -> Root,
        @ViewBuilder destination: @escaping (Route) -> Destination
    ) {
        self.router = router
        self.root = root
        self.destination = destination
    }

    public var body: some View {
        NavigationStack(path: $router.path) {
            root()
                .navigationDestination(for: Route.self, destination: destination)
        }
    }
}

private enum PreviewRoute: String, Hashable, Sendable {
    case details
}

private struct RouterPreview: View {
    @StateObject private var router = AppRouter<PreviewRoute>()

    var body: some View {
        AppNavigationStack(router: router) {
            Button("Show Details") { router.push(.details) }
        } destination: { route in
            switch route {
            case .details:
                Text("Details")
                    .navigationTitle("Details")
            }
        }
    }
}

#Preview("Router") {
    RouterPreview()
}
