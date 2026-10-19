import Foundation

public struct ShelfSortGeneratedLevel: Equatable, Sendable {
    public let board: ShelfSortBoard
    public let solutionLength: Int
    public let generationSeed: UInt64
    public let timeLimit: TimeInterval

    public init(
        board: ShelfSortBoard,
        solutionLength: Int,
        generationSeed: UInt64,
        timeLimit: TimeInterval = 0
    ) {
        self.board = board
        self.solutionLength = solutionLength
        self.generationSeed = generationSeed
        self.timeLimit = timeLimit
    }
}

public struct ShelfSortLevelGenerator: Sendable {
    public let maximumAttempts: Int
    public let solver: ShelfSortSolver

    public init(maximumAttempts: Int = 64, solver: ShelfSortSolver = .init()) {
        self.maximumAttempts = maximumAttempts
        self.solver = solver
    }

    public func generate(from config: ShelfSortLevelConfig) throws -> ShelfSortGeneratedLevel {
        _ = try validateForCatalog(config)

        for attempt in 0..<maximumAttempts {
            let subSeed = config.seed &+ UInt64(attempt) &* 0x9E3779B97F4A7C15
            var random = SplitMix64(seed: subSeed)
            let board = makeCandidate(config: config, random: &random)
            guard ShelfSortEngine.findMatches(in: board).isEmpty,
                  let solution = solver.solve(board)
            else { continue }

            return ShelfSortGeneratedLevel(
                board: board,
                solutionLength: solution.moves.count,
                generationSeed: subSeed,
                timeLimit: config.timeLimit
            )
        }

        throw ShelfSortGenerationError.unableToGenerateSolvableLevel
    }

    private func makeCandidate(
        config: ShelfSortLevelConfig,
        random: inout SplitMix64
    ) -> ShelfSortBoard {
        let slotCount = config.rows * config.columns
        var positions = Array(0..<slotCount)
        positions.shuffle(using: &random)
        let filledPositions = Array(positions.dropFirst(config.emptySlots)).sorted()

        var items = config.itemTypes.flatMap { item in
            Array(repeating: item, count: config.setsPerType * 3)
        }
        items.shuffle(using: &random)

        var layers = Array(repeating: [ShelfSortItemType](), count: slotCount)
        for position in filledPositions {
            if let item = items.popLast() {
                layers[position].append(item)
            }
        }
        while let item = items.popLast() {
            let candidates = filledPositions.filter { layers[$0].count < config.maxDepth }
            guard let position = candidates.randomElement(using: &random) else { break }
            layers[position].append(item)
        }

        return ShelfSortBoard(rows: (0..<config.rows).map { row in
            (0..<config.columns).map { column in
                let linearPosition = row * config.columns + column
                return ShelfSortSlot(
                    id: deterministicUUID(random: &random),
                    layers: layers[linearPosition]
                )
            }
        })
    }

    private func deterministicUUID(random: inout SplitMix64) -> UUID {
        let high = random.next()
        let low = random.next()
        let value = String(format: "%016llX%016llX", high, low)
        let index8 = value.index(value.startIndex, offsetBy: 8)
        let index12 = value.index(value.startIndex, offsetBy: 12)
        let index16 = value.index(value.startIndex, offsetBy: 16)
        let index20 = value.index(value.startIndex, offsetBy: 20)
        let formatted = "\(value[..<index8])-\(value[index8..<index12])-\(value[index12..<index16])-\(value[index16..<index20])-\(value[index20...])"
        return UUID(uuidString: formatted) ?? UUID()
    }
}

private struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}
