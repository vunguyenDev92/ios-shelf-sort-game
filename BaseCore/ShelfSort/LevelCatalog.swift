import Foundation

public struct ShelfSortLevelCatalog: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let levels: [ShelfSortLevelConfig]

    public init(schemaVersion: Int = 1, levels: [ShelfSortLevelConfig]) {
        self.schemaVersion = schemaVersion
        self.levels = levels
    }
}

public enum ShelfSortLevelCatalogError: Error, Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case emptyCatalog
    case duplicateLevelID(Int)
    case invalidLevel(Int, ShelfSortGenerationError)
    case resourceNotFound(String)
    case unreadableResource(String)
    case invalidJSON(String)
}

public struct ShelfSortLevelCatalogLoader: Sendable {
    public let supportedSchemaVersion: Int

    public init(supportedSchemaVersion: Int = 1) {
        self.supportedSchemaVersion = supportedSchemaVersion
    }

    public func load(data: Data) throws -> ShelfSortLevelCatalog {
        let decoder = JSONDecoder()
        let catalog: ShelfSortLevelCatalog
        do {
            catalog = try decoder.decode(ShelfSortLevelCatalog.self, from: data)
        } catch {
            throw ShelfSortLevelCatalogError.invalidJSON(String(describing: error))
        }
        return try validate(catalog)
    }

    public func load(
        resource name: String,
        withExtension pathExtension: String = "json",
        bundle: Bundle
    ) throws -> ShelfSortLevelCatalog {
        guard let url = bundle.url(forResource: name, withExtension: pathExtension) else {
            throw ShelfSortLevelCatalogError.resourceNotFound("\(name).\(pathExtension)")
        }
        do {
            return try load(data: Data(contentsOf: url))
        } catch let error as ShelfSortLevelCatalogError {
            throw error
        } catch {
            throw ShelfSortLevelCatalogError.unreadableResource(String(describing: error))
        }
    }

    public func level(
        id: Int,
        in catalog: ShelfSortLevelCatalog
    ) -> ShelfSortLevelConfig? {
        catalog.levels.first { $0.id == id }
    }

    private func validate(_ catalog: ShelfSortLevelCatalog) throws -> ShelfSortLevelCatalog {
        guard catalog.schemaVersion == supportedSchemaVersion else {
            throw ShelfSortLevelCatalogError.unsupportedSchemaVersion(catalog.schemaVersion)
        }
        guard !catalog.levels.isEmpty else {
            throw ShelfSortLevelCatalogError.emptyCatalog
        }

        var identifiers = Set<Int>()
        for level in catalog.levels {
            guard identifiers.insert(level.id).inserted else {
                throw ShelfSortLevelCatalogError.duplicateLevelID(level.id)
            }
            do {
                _ = try ShelfSortLevelValidator().validate(level)
            } catch let error as ShelfSortGenerationError {
                throw ShelfSortLevelCatalogError.invalidLevel(level.id, error)
            } catch {
                throw ShelfSortLevelCatalogError.invalidLevel(
                    level.id,
                    .invalidConfiguration(String(describing: error))
                )
            }
        }
        return catalog
    }
}

public struct ShelfSortLevelValidator: Sendable {
    public init() {}

    public func validate(_ config: ShelfSortLevelConfig) throws -> ShelfSortLevelConfig {
        guard config.rows > 0, config.columns > 0 else {
            throw ShelfSortGenerationError.invalidConfiguration("Board dimensions must be positive.")
        }
        guard !config.itemTypes.isEmpty, config.itemTypes.count == Set(config.itemTypes).count else {
            throw ShelfSortGenerationError.invalidConfiguration("Item types must be non-empty and unique.")
        }
        guard config.setsPerType > 0, config.maxDepth > 0, config.timeLimit > 0 else {
            throw ShelfSortGenerationError.invalidConfiguration("Sets, depth, and time limit must be positive.")
        }
        guard config.maxDepth <= ShelfSortRules.maximumItemsPerSlot else {
            throw ShelfSortGenerationError.invalidConfiguration(
                "Each shelf position can contain at most " + String(ShelfSortRules.maximumItemsPerSlot) + " items."
            )
        }
        try validateShelfLayouts(config)
        guard (0...1).contains(config.starThresholds.threeStarsTimeRatio),
              (0...1).contains(config.starThresholds.twoStarsTimeRatio),
              config.starThresholds.threeStarsTimeRatio >= config.starThresholds.twoStarsTimeRatio
        else {
            throw ShelfSortGenerationError.invalidConfiguration("Star time ratios must be ordered values from zero through one.")
        }
        let slotCount = config.rows * config.columns
        let filledSlots = slotCount - config.emptySlots
        let itemCount = config.itemTypes.count * config.setsPerType * 3
        guard config.emptySlots > 0, filledSlots > 0 else {
            throw ShelfSortGenerationError.invalidConfiguration("The board must contain filled and empty slots.")
        }
        guard itemCount >= filledSlots, itemCount <= filledSlots * config.maxDepth else {
            throw ShelfSortGenerationError.invalidConfiguration("Item count does not fit the configured slots and depth.")
        }
        return config
    }

    private func validateShelfLayouts(_ config: ShelfSortLevelConfig) throws {
        let validPositions = Set(
            (0..<config.rows).flatMap { row in
                (0..<config.columns).map { column in
                    ShelfSortSlotPosition(row: row, column: column)
                }
            }
        )
        var coveredPositions = Set<ShelfSortSlotPosition>()

        for layout in config.shelfLayouts {
            guard !layout.rowRange.isEmpty, !layout.columnRange.isEmpty,
                  layout.rowRange.lowerBound >= 0,
                  layout.columnRange.lowerBound >= 0,
                  layout.rowRange.upperBound <= config.rows,
                  layout.columnRange.upperBound <= config.columns
            else {
                throw ShelfSortGenerationError.invalidConfiguration(
                    "Shelf layouts must be within the board dimensions."
                )
            }

            for row in layout.rowRange {
                for column in layout.columnRange {
                    let position = ShelfSortSlotPosition(row: row, column: column)
                    guard validPositions.contains(position), coveredPositions.insert(position).inserted else {
                        throw ShelfSortGenerationError.invalidConfiguration(
                            "Shelf layouts must cover each board position at most once."
                        )
                    }
                }
            }
        }

        guard coveredPositions == validPositions else {
            throw ShelfSortGenerationError.invalidConfiguration(
                "Shelf layouts must cover every board position."
            )
        }
    }
}
