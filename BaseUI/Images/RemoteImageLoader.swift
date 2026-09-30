import BaseCore
import SwiftUI
import UIKit

/// The only contract BaseUI needs from an image-loading implementation.
/// BaseData or an application may adapt its image cache with a closure.
public typealias RemoteImageLoader = @Sendable (_ url: URL) async throws -> UIImage

/// Converts technical image-loading failures into content safe to present to a user.
public typealias RemoteImageFailureMapper = @Sendable (any Error) -> ErrorPresentation

public enum RemoteImageFailure {
    public nonisolated static let defaultMapper: RemoteImageFailureMapper = { error in
        presentation(for: error)
    }

    public nonisolated static func presentation(for error: any Error) -> ErrorPresentation {
        if let appError = error as? AppError {
            return appError.presentation
        }

        return ErrorPresentation(
            title: "Image unavailable",
            message: "The image could not be loaded. Please try again.",
            recoveryAction: .retry
        )
    }
}

@MainActor
final class RemoteImageModel: ObservableObject {
    @Published var state: Loadable<UIImage> = .idle

    private var task: Task<Void, Never>?
    private var requestedURL: URL?
    private var generation = 0

    deinit {
        task?.cancel()
    }

    func loadIfNeeded(
        url: URL?,
        loader: @escaping RemoteImageLoader,
        failureMapper: @escaping RemoteImageFailureMapper
    ) {
        if requestedURL == url {
            switch state {
            case .loaded, .failed:
                return
            case .loading where task != nil:
                return
            case .idle where url == nil:
                return
            default:
                break
            }
        }

        load(url: url, loader: loader, failureMapper: failureMapper)
    }

    func load(
        url: URL?,
        loader: @escaping RemoteImageLoader,
        failureMapper: @escaping RemoteImageFailureMapper
    ) {
        task?.cancel()
        generation += 1
        let requestGeneration = generation
        requestedURL = url

        guard let url else {
            state = .idle
            task = nil
            return
        }

        state = .loading
        task = Task { [weak self] in
            do {
                let image = try await loader(url)
                try Task.checkCancellation()
                guard let self, self.generation == requestGeneration else { return }
                self.state = .loaded(image)
                self.task = nil
            } catch is CancellationError {
                // A newer URL or a disappearing view superseded this request.
            } catch {
                guard !Task.isCancelled else { return }
                guard let self, self.generation == requestGeneration else { return }
                self.state = .failed(failureMapper(error))
                self.task = nil
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        generation += 1
    }
}

public struct CachedRemoteImage<Content: View, Placeholder: View, Failure: View>: View {
    private let url: URL?
    private let loader: RemoteImageLoader
    private let failureMapper: RemoteImageFailureMapper
    private let content: (Image) -> Content
    private let placeholder: () -> Placeholder
    private let failure: (ErrorPresentation, @escaping () -> Void) -> Failure

    @StateObject private var model = RemoteImageModel()

    public init(
        url: URL?,
        loader: @escaping RemoteImageLoader,
        failureMapper: @escaping RemoteImageFailureMapper = RemoteImageFailure.defaultMapper,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder,
        @ViewBuilder failure: @escaping (ErrorPresentation, @escaping () -> Void) -> Failure
    ) {
        self.url = url
        self.loader = loader
        self.failureMapper = failureMapper
        self.content = content
        self.placeholder = placeholder
        self.failure = failure
    }

    public var body: some View {
        Group {
            switch model.state {
            case .idle, .loading:
                placeholder()
            case let .loaded(image):
                content(Image(uiImage: image))
            case let .failed(error):
                failure(error) {
                    model.load(
                        url: url,
                        loader: loader,
                        failureMapper: failureMapper
                    )
                }
            }
        }
        .onAppear {
            model.loadIfNeeded(
                url: url,
                loader: loader,
                failureMapper: failureMapper
            )
        }
        .onChange(of: url) { newURL in
            model.load(
                url: newURL,
                loader: loader,
                failureMapper: failureMapper
            )
        }
        .onDisappear(perform: model.cancel)
    }
}

public extension CachedRemoteImage where Content == Image, Placeholder == ProgressView<EmptyView, EmptyView>, Failure == Image {
    init(
        url: URL?,
        loader: @escaping RemoteImageLoader,
        failureMapper: @escaping RemoteImageFailureMapper = RemoteImageFailure.defaultMapper
    ) {
        self.init(
            url: url,
            loader: loader,
            failureMapper: failureMapper,
            content: { $0.resizable() },
            placeholder: { ProgressView() },
            failure: { _, _ in Image(systemName: "photo") }
        )
    }
}

#Preview("Cached Remote Image") {
    CachedRemoteImage(
        url: URL(string: "preview://avatar"),
        loader: { _ in
            guard let image = UIImage(systemName: "person.crop.circle.fill") else {
                throw CocoaError(.coderInvalidValue)
            }
            return image
        },
        content: { image in
            image
                .resizable()
                .scaledToFit()
                .foregroundStyle(.blue)
        },
        placeholder: { ProgressView() },
        failure: { _, retry in
            Button("Retry", action: retry)
        }
    )
    .frame(width: 120, height: 120)
    .accessibilityLabel("Profile photo")
}
