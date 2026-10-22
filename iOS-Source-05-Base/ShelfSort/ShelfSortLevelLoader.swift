import BaseCore
import Foundation

struct ShelfSortLevelLoader {
    enum LoaderError: LocalizedError {
        case resourceMissing
        case invalidCatalog(ShelfSortLevelCatalogError)
        case noSolvableLevel

        var errorDescription: String? {
            switch self {
            case .resourceMissing:
                return "Shelf Sort levels are not included in this build."
            case let .invalidCatalog(error):
                return "Shelf Sort level data is invalid: \(error)."
            case .noSolvableLevel:
                return "No playable Shelf Sort level is available."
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

    static func generateLevel(from configuration: ShelfSortLevelConfig) throws -> ShelfSortGeneratedLevel {
        let generator = ShelfSortLevelGenerator(maximumAttempts: 128)
        do {
            return try generator.generate(from: configuration)
        } catch {
            throw LoaderError.noSolvableLevel
        }
    }

    static func generateLevels(from catalog: ShelfSortLevelCatalog) throws -> [ShelfSortGeneratedLevel] {
        try catalog.levels.map { try generateLevel(from: $0) }
    }

    func loadLevels() throws -> [ShelfSortGeneratedLevel] {
        try Self.generateLevels(from: loadCatalog())
    }
}
