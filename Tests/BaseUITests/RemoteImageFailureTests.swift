import BaseCore
import UIKit
import XCTest
@testable import BaseUI

final class RemoteImageFailureTests: XCTestCase {
    func testAppErrorUsesItsSafePresentation() {
        let presentation = ErrorPresentation(
            title: "Offline",
            message: "Check your connection.",
            recoveryAction: .retry
        )
        let error = AppError(
            category: .networking,
            code: "offline",
            technicalMessage: "NSURLErrorNotConnectedToInternet",
            presentation: presentation,
            isRetryable: true
        )

        XCTAssertEqual(RemoteImageFailure.presentation(for: error), presentation)
    }

    func testUnknownErrorUsesConservativePresentation() {
        struct TechnicalError: Error {}

        let presentation = RemoteImageFailure.presentation(for: TechnicalError())

        XCTAssertEqual(presentation.title, "Image unavailable")
        XCTAssertEqual(
            presentation.message,
            "The image could not be loaded. Please try again."
        )
        XCTAssertEqual(presentation.recoveryAction, .retry)
    }
}

@MainActor
final class RemoteImageModelTests: XCTestCase {
    private enum TestError: Error {
        case failed
    }

    func testSupersededFailureCannotOverwriteNewerSuccess() async {
        let oldRequest = URL(string: "https://example.com/old.png")!
        let newRequest = URL(string: "https://example.com/new.png")!
        let oldStarted = expectation(description: "Old request started")
        let releaseOldRequest = AsyncGate()
        let expectedImage = UIImage()
        let model = RemoteImageModel()

        let loader: RemoteImageLoader = { url in
            if url == oldRequest {
                oldStarted.fulfill()
                await releaseOldRequest.wait()
                throw TestError.failed
            }
            return expectedImage
        }

        model.load(
            url: oldRequest,
            loader: loader,
            failureMapper: RemoteImageFailure.defaultMapper
        )
        await fulfillment(of: [oldStarted], timeout: 1)

        model.load(
            url: newRequest,
            loader: loader,
            failureMapper: RemoteImageFailure.defaultMapper
        )
        await Task.yield()
        await releaseOldRequest.open()
        await Task.yield()

        guard case let .loaded(image) = model.state else {
            return XCTFail("Expected the newer image to remain loaded")
        }
        XCTAssertTrue(image === expectedImage)
    }

    func testLoadIfNeededKeepsLoadedImageForSameURL() async {
        let url = URL(string: "https://example.com/avatar.png")!
        let expectedImage = UIImage()
        let requestCount = LockedCounter()
        let model = RemoteImageModel()
        let loader: RemoteImageLoader = { _ in
            requestCount.increment()
            return expectedImage
        }

        model.loadIfNeeded(
            url: url,
            loader: loader,
            failureMapper: RemoteImageFailure.defaultMapper
        )
        await Task.yield()
        model.cancel()
        model.loadIfNeeded(
            url: url,
            loader: loader,
            failureMapper: RemoteImageFailure.defaultMapper
        )
        await Task.yield()

        XCTAssertEqual(requestCount.value, 1)
        guard case let .loaded(image) = model.state else {
            return XCTFail("Expected the previously loaded image")
        }
        XCTAssertTrue(image === expectedImage)
    }
}

private actor AsyncGate {
    private var isOpen = false
    private var continuations: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { continuation in
            continuations.append(continuation)
        }
    }

    func open() {
        isOpen = true
        let pending = continuations
        continuations.removeAll()
        pending.forEach { $0.resume() }
    }
}

private final class LockedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    func increment() {
        lock.lock()
        defer { lock.unlock() }
        count += 1
    }
}
