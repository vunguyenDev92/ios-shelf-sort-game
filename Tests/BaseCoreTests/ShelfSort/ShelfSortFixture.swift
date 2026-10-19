import BaseCore
import Foundation

extension ShelfSortBoard {
    static func fixture(_ description: String) -> ShelfSortBoard {
        let aliases: [Character: ShelfSortItemType] = [
            "A": .apple,
            "M": .milk,
            "B": .bread,
            "C": .cheese,
            "F": .fish,
            "R": .carrot,
            "E": .egg,
        ]

        let rows = description.split(separator: "/").enumerated().map { rowIndex, row in
            row.split(whereSeparator: \Character.isWhitespace).enumerated().map { columnIndex, token in
                let layers = token.split(separator: ",").compactMap { layer in
                    layer.first.flatMap { aliases[$0] }
                }
                let uuidString = String(
                    format: "00000000-0000-0000-%04X-%012X",
                    rowIndex,
                    columnIndex
                )
                return ShelfSortSlot(
                    id: UUID(uuidString: uuidString) ?? UUID(),
                    layers: layers
                )
            }
        }
        return ShelfSortBoard(rows: rows)
    }
}
