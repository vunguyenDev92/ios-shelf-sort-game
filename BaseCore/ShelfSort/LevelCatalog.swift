import Foundation

public struct ShelfSortChapterID: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

public enum ShelfSortChapterTheme: String, Codable, CaseIterable, Sendable {
    case grocery
    case bakery
    case dairy
    case produce
    case market
}

public struct ShelfSortChapter: Codable, Equatable, Identifiable, Sendable {
    public let id: ShelfSortChapterID
    public let title: String
    public let subtitle: String?
    public let requiredTotalStars: Int
    public let theme: ShelfSortChapterTheme
    public let levelIDs: [Int]

    public init(
        id: ShelfSortChapterID,
        title: String,
        subtitle: String? = nil,
        requiredTotalStars: Int,
        theme: ShelfSortChapterTheme,
        levelIDs: [Int]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.requiredTotalStars = requiredTotalStars
        self.theme = theme
        self.levelIDs = levelIDs
    }
}

public struct ShelfSortLevelCatalog: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let chapters: [ShelfSortChapter]
    public let levels: [ShelfSortLevelConfig]

    public init(
        schemaVersion: Int = 2,
        chapters: [ShelfSortChapter],
        levels: [ShelfSortLevelConfig]
    ) {
        self.schemaVersion = schemaVersion
        self.chapters = chapters
        self.levels = levels
    }

    /// Compatibility initializer for fixtures that do not exercise chapter presentation.
    public init(schemaVersion: Int = 2, levels: [ShelfSortLevelConfig]) {
        self.init(
            schemaVersion: schemaVersion,
            chapters: [
                ShelfSortChapter(
                    id: ShelfSortChapterID("default"),
                    title: "Levels",
                    requiredTotalStars: 0,
                    theme: .grocery,
                    levelIDs: levels.map(\.id)
                ),
            ],
            levels: levels
        )
    }
}

public enum ShelfSortLevelCatalogError: Error, Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case emptyCatalog
    case emptyChapter(ShelfSortChapterID)
    case duplicateChapterID(ShelfSortChapterID)
    case invalidChapterID(ShelfSortChapterID)
    case invalidRequiredTotalStars(ShelfSortChapterID, Int)
    case unreachableRequiredTotalStars(ShelfSortChapterID, Int, maximumAvailable: Int)
    case duplicateLevelID(Int)
    case invalidLevelID(Int)
    case duplicateChapterLevelID(Int)
    case unknownChapterLevelID(ShelfSortChapterID, Int)
    case unassignedLevelID(Int)
    case invalidLevel(Int, ShelfSortGenerationError)
    case resourceNotFound(String)
    case unreadableResource(String)
    case invalidJSON(String)
}

public struct ShelfSortLevelCatalogLoader: Sendable {
    public let supportedSchemaVersion: Int

    public init(supportedSchemaVersion: Int = 2) {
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

    public func chapter(
        id: ShelfSortChapterID,
        in catalog: ShelfSortLevelCatalog
    ) -> ShelfSortChapter? {
        catalog.chapters.first { $0.id == id }
    }

    public func validate(_ catalog: ShelfSortLevelCatalog) throws -> ShelfSortLevelCatalog {
        guard catalog.schemaVersion == supportedSchemaVersion else {
            throw ShelfSortLevelCatalogError.unsupportedSchemaVersion(catalog.schemaVersion)
        }
        guard !catalog.chapters.isEmpty else {
            throw ShelfSortLevelCatalogError.emptyCatalog
        }

        var levelIdentifiers = Set<Int>()
        for level in catalog.levels {
            guard level.id > 0 else {
                throw ShelfSortLevelCatalogError.invalidLevelID(level.id)
            }
            guard levelIdentifiers.insert(level.id).inserted else {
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

        var chapterIdentifiers = Set<ShelfSortChapterID>()
        var assignedLevelIDs = Set<Int>()
        var precedingLevelCount = 0
        var previousRequiredStars = -1

        for chapter in catalog.chapters {
            guard !chapter.id.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !chapter.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ShelfSortLevelCatalogError.invalidChapterID(chapter.id)
            }
            guard chapterIdentifiers.insert(chapter.id).inserted else {
                throw ShelfSortLevelCatalogError.duplicateChapterID(chapter.id)
            }
            guard !chapter.levelIDs.isEmpty else {
                throw ShelfSortLevelCatalogError.emptyChapter(chapter.id)
            }
            guard chapter.requiredTotalStars >= 0,
                  chapter.requiredTotalStars >= previousRequiredStars else {
                throw ShelfSortLevelCatalogError.invalidRequiredTotalStars(
                    chapter.id,
                    chapter.requiredTotalStars
                )
            }

            let maximumAvailableStars = precedingLevelCount * 3
            guard chapter.requiredTotalStars <= maximumAvailableStars else {
                throw ShelfSortLevelCatalogError.unreachableRequiredTotalStars(
                    chapter.id,
                    chapter.requiredTotalStars,
                    maximumAvailable: maximumAvailableStars
                )
            }
            var chapterLevelIDs = Set<Int>()
            for levelID in chapter.levelIDs {
                guard chapterLevelIDs.insert(levelID).inserted else {
                    throw ShelfSortLevelCatalogError.duplicateChapterLevelID(levelID)
                }
                guard levelIdentifiers.contains(levelID) else {
                    throw ShelfSortLevelCatalogError.unknownChapterLevelID(chapter.id, levelID)
                }
                guard assignedLevelIDs.insert(levelID).inserted else {
                    throw ShelfSortLevelCatalogError.duplicateChapterLevelID(levelID)
                }
            }

            previousRequiredStars = chapter.requiredTotalStars
            precedingLevelCount += chapter.levelIDs.count
        }
        guard assignedLevelIDs == levelIdentifiers else {
            let missingLevelID = levelIdentifiers.subtracting(assignedLevelIDs).sorted().first ?? -1
            throw ShelfSortLevelCatalogError.unassignedLevelID(missingLevelID)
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
        guard config.setsPerType > 0, config.maxDepth > 0,
              config.timeLimit.isFinite, config.timeLimit > 0 else {
            throw ShelfSortGenerationError.invalidConfiguration("Sets, depth, and time limit must be positive.")
        }
        guard config.maxDepth <= ShelfSortRules.maximumItemsPerSlot else {
            throw ShelfSortGenerationError.invalidConfiguration(
                "Each shelf position can contain at most " + String(ShelfSortRules.maximumItemsPerSlot) + " items."
            )
        }
        try validateShelfLayouts(config)
        try validateStarThresholds(config.starThresholds)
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

    private func validateStarThresholds(_ thresholds: ShelfSortStarThresholds) throws {
        guard thresholds.threeStarsTimeRatio.isFinite,
              thresholds.twoStarsTimeRatio.isFinite,
              (0...1).contains(thresholds.threeStarsTimeRatio),
              (0...1).contains(thresholds.twoStarsTimeRatio),
              thresholds.threeStarsTimeRatio >= thresholds.twoStarsTimeRatio else {
            throw ShelfSortGenerationError.invalidConfiguration(
                "Star time ratios must be finite, ordered values from zero through one."
            )
        }

        if let threeStarMoves = thresholds.threeStarsMaximumMoves,
           threeStarMoves <= 0 {
            throw ShelfSortGenerationError.invalidConfiguration("Three-star move limits must be positive.")
        }
        if let twoStarMoves = thresholds.twoStarsMaximumMoves,
           twoStarMoves <= 0 {
            throw ShelfSortGenerationError.invalidConfiguration("Two-star move limits must be positive.")
        }
        if thresholds.threeStarsMaximumMoves == nil,
           thresholds.twoStarsMaximumMoves != nil {
            throw ShelfSortGenerationError.invalidConfiguration(
                "A two-star move limit requires a three-star move limit."
            )
        }
        if let threeStarMoves = thresholds.threeStarsMaximumMoves,
           let twoStarMoves = thresholds.twoStarsMaximumMoves,
           threeStarMoves > twoStarMoves {
            throw ShelfSortGenerationError.invalidConfiguration(
                "The three-star move limit cannot exceed the two-star move limit."
            )
        }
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
        var shelfIdentifiers = Set<ShelfSortShelfID>()

        for layout in config.shelfLayouts {
            guard !layout.id.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  shelfIdentifiers.insert(layout.id).inserted else {
                throw ShelfSortGenerationError.invalidConfiguration(
                    "Shelf layout identifiers must be non-empty and unique."
                )
            }
            guard !layout.rowRange.isEmpty, !layout.columnRange.isEmpty,
                  layout.rowRange.lowerBound >= 0,
                  layout.columnRange.lowerBound >= 0,
                  layout.rowRange.upperBound <= config.rows,
                  layout.columnRange.upperBound <= config.columns else {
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
