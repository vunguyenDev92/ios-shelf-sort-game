import BaseCore
import Foundation

struct ShelfSortLevelLoader {
    enum LoaderError: LocalizedError {
        case resourceMissing
        case invalidCatalog(ShelfSortLevelCatalogError)

        var errorDescription: String? {
            switch self {
            case .resourceMissing:
                return "Shelf Sort levels are not included in this build."
            case let .invalidCatalog(error):
                return "Shelf Sort level data is invalid: \(error)."
            }
        }
    }

    let bundle: Bundle
    private let loader = ShelfSortLevelCatalogLoader()

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func loadCatalog() throws -> ShelfSortLevelCatalog {
        let url = bundle.url(
            forResource: "levels",
            withExtension: "json",
            subdirectory: "ShelfSort/Levels"
        ) ?? bundle.url(forResource: "levels", withExtension: "json")
        guard let url else {
            throw LoaderError.resourceMissing
        }

        do {
            return try loader.load(data: Data(contentsOf: url))
        } catch let error as ShelfSortLevelCatalogError {
            throw LoaderError.invalidCatalog(error)
        } catch {
            throw LoaderError.resourceMissing
        }
    }

}
