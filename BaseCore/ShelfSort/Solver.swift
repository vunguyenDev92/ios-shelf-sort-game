import Foundation

public struct ShelfSortSolver: Sendable {
    public let nodeLimit: Int

    public init(nodeLimit: Int = 200_000) {
        self.nodeLimit = nodeLimit
    }

    public func solve(_ initialBoard: ShelfSortBoard) -> ShelfSortSolution? {
        let initialResolution = ShelfSortEngine.resolveChains(initialBoard).board
        if ShelfSortEngine.isWon(initialResolution) {
            return ShelfSortSolution(moves: [], nodesVisited: 1)
        }

        var queue: [(board: ShelfSortBoard, moves: [ShelfSortMove])] = [(initialResolution, [])]
        var cursor = 0
        var visited: Set<String> = [canonicalKey(initialResolution)]

        while cursor < queue.count, visited.count < nodeLimit {
            let current = queue[cursor]
            cursor += 1

            for move in validMoves(in: current.board) {
                let moved = ShelfSortEngine.applyMove(move, to: current.board)
                let resolved = ShelfSortEngine.resolveChains(moved).board
                let moves = current.moves + [move]
                if ShelfSortEngine.isWon(resolved) {
                    return ShelfSortSolution(moves: moves, nodesVisited: visited.count + 1)
                }

                let key = canonicalKey(resolved)
                if visited.insert(key).inserted {
                    queue.append((resolved, moves))
                    if visited.count >= nodeLimit { break }
                }
            }
        }
        return nil
    }

    public func suggestedMove(in board: ShelfSortBoard) -> ShelfSortMove? {
        solve(board)?.moves.first
    }

    private func validMoves(in board: ShelfSortBoard) -> [ShelfSortMove] {
        let positions = board.positions
        return positions.flatMap { source in
            positions.compactMap { target in
                let move = ShelfSortMove(from: source, to: target)
                return ShelfSortEngine.isValidMove(from: source, to: target, board: board) ? move : nil
            }
        }
    }

    private func canonicalKey(_ board: ShelfSortBoard) -> String {
        board.rows.map { row in
            row.map { slot in
                let state: String
                switch slot.state {
                case .normal:
                    state = "n"
                case let .locked(unlockRowIndex):
                    state = "l\(unlockRowIndex)"
                case let .ice(hits):
                    state = "i\(hits)"
                }
                return "\(state):\(slot.layers.map(\.rawValue).joined(separator: ","))"
            }.joined(separator: "|")
        }.joined(separator: "/")
    }
}
