import BaseCore
import Foundation

enum ShelfSortGeneratedLevelDecoder {
    static func decode(
        levelNumber: Int,
        seed: Int64,
        board: ShelfSortBoard,
        solutionLength: Int,
        generatorVersion: Int,
        timeLimit: TimeInterval,
        difficulty: ShelfSortDifficulty?,
        shelfLayouts: [ShelfSortShelfLayout]?,
        expandLegacyBoard: (ShelfSortBoard, Int) -> ShelfSortBoard = { board, _ in board }
    ) throws -> ShelfSortGeneratedLevel {
        guard levelNumber > 0 else {
            throw ShelfSortBoardLoadingError.invalidResponse("The level number is invalid.")
        }
        guard seed >= 0 else {
            throw ShelfSortBoardLoadingError.invalidResponse("The generation seed is negative.")
        }
        guard solutionLength >= 0, generatorVersion > 0, timeLimit > 0 else {
            throw ShelfSortBoardLoadingError.invalidResponse("The board metadata is out of range.")
        }

        let decodedBoard = expandLegacyBoard(board, levelNumber)
        guard !decodedBoard.rows.isEmpty,
              let columnCount = decodedBoard.rows.first?.count,
              columnCount > 0,
              decodedBoard.rows.allSatisfy({ $0.count == columnCount }),
              decodedBoard.rows.flatMap({ $0 }).allSatisfy({
                  $0.layers.count <= ShelfSortRules.maximumItemsPerSlot
              })
        else {
            throw ShelfSortBoardLoadingError.invalidResponse("The board layout is invalid.")
        }

        return ShelfSortGeneratedLevel(
            board: decodedBoard,
            solutionLength: solutionLength,
            generationSeed: UInt64(seed),
            generatorVersion: generatorVersion,
            timeLimit: timeLimit,
            difficulty: difficulty ?? .easy,
            shelfLayouts: shelfLayouts ?? []
        )
    }
}
