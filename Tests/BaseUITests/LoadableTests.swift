import BaseCore
import XCTest
@testable import BaseUI

final class LoadableTests: XCTestCase {
    func testLoadedValueIsExposed() {
        let state = Loadable.loaded("ready")

        XCTAssertEqual(state.value, "ready")
        XCTAssertNil(state.error)
        XCTAssertFalse(state.isLoading)
    }

    func testMapPreservesNonLoadedStates() {
        let idle = Loadable<Int>.idle.map(String.init)
        let loading = Loadable<Int>.loading.map(String.init)

        XCTAssertEqual(idle, .idle)
        XCTAssertEqual(loading, .loading)
    }

    func testMapTransformsLoadedValue() {
        let state = Loadable.loaded(42).map(String.init)

        XCTAssertEqual(state, .loaded("42"))
    }

    func testMapPreservesSafeErrorPresentation() {
        let presentation = ErrorPresentation(
            title: "Offline",
            message: "Check your connection.",
            recoveryAction: .retry
        )

        let state = Loadable<Int>.failed(presentation).map(String.init)

        XCTAssertEqual(state, .failed(presentation))
        XCTAssertEqual(state.error, presentation)
    }

    func testSendableValueProducesSendableLoadable() {
        func requireSendable<T: Sendable>(_: T) {}

        requireSendable(Loadable.loaded("ready"))
    }
}
