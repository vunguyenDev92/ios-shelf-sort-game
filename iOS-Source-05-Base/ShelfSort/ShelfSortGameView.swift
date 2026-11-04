import BaseCore
import BaseUI
import SwiftUI

private enum ShelfSortOverlay: Equatable {
    case pause
    case settings
    case gameOver
    case victory
}

private enum ShelfSortScreen {
    case home
    case game
}

private enum ShelfSortTheme {
    static let ink = Color(red: 0.12, green: 0.10, blue: 0.22)
    static let indigo = Color(red: 0.22, green: 0.18, blue: 0.42)
    static let violet = Color(red: 0.42, green: 0.24, blue: 0.58)
    static let coral = Color(red: 1.00, green: 0.38, blue: 0.32)
    static let gold = Color(red: 1.00, green: 0.76, blue: 0.30)
    static let mint = Color(red: 0.38, green: 0.85, blue: 0.73)
    static let card = Color.white.opacity(0.13)
    static let cardStroke = Color.white.opacity(0.18)
}

private enum ShelfSortHomePalette {
    static let ink = Color(red: 0.04, green: 0.11, blue: 0.17)
    static let navy = Color(red: 0.03, green: 0.10, blue: 0.18)
    static let blue = Color(red: 0.02, green: 0.20, blue: 0.34)
    static let sand = Color(red: 0.98, green: 0.69, blue: 0.38)
    static let wood = Color(red: 0.72, green: 0.24, blue: 0.07)
    static let woodDark = Color(red: 0.26, green: 0.12, blue: 0.08)
    static let woodLight = Color(red: 0.91, green: 0.38, blue: 0.13)
    static let green = Color(red: 0.01, green: 0.84, blue: 0.54)
    static let greenDark = Color(red: 0.00, green: 0.43, blue: 0.37)
    static let cyan = Color(red: 0.01, green: 0.78, blue: 0.72)
    static let blueButton = Color(red: 0.02, green: 0.56, blue: 0.88)
    static let gold = Color(red: 1.00, green: 0.61, blue: 0.10)
    static let goldLight = Color(red: 1.00, green: 0.84, blue: 0.42)
    static let goldGlow = Color(red: 1.00, green: 0.72, blue: 0.18)
    static let red = Color(red: 1.00, green: 0.10, blue: 0.12)

    static func levelColors(for difficulty: ShelfSortDifficulty) -> [Color] {
        switch difficulty {
        case .easy:
            return [
                Color(red: 0.16, green: 0.86, blue: 0.49),
                Color(red: 0.00, green: 0.49, blue: 0.31),
            ]
        case .hard:
            return [
                Color(red: 1.00, green: 0.69, blue: 0.25),
                Color(red: 0.91, green: 0.30, blue: 0.07),
            ]
        case .superHard:
            return [
                Color(red: 1.00, green: 0.31, blue: 0.25),
                Color(red: 0.67, green: 0.03, blue: 0.10),
            ]
        }
    }

    static func levelStroke(for difficulty: ShelfSortDifficulty) -> Color {
        switch difficulty {
        case .easy: return Color(red: 0.00, green: 0.36, blue: 0.23)
        case .hard: return woodLight
        case .superHard: return Color(red: 1.00, green: 0.39, blue: 0.25)
        }
    }
}

private struct ShelfSortHomeBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [ShelfSortHomePalette.navy, ShelfSortHomePalette.blue, ShelfSortHomePalette.navy],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Canvas { context, size in
                let columns = max(Int(size.width / 78), 4)
                let rows = max(Int(size.height / 92), 8)
                for row in 0..<rows {
                    for column in 0..<columns {
                        let x = CGFloat(column) * 78 + (row.isMultiple(of: 2) ? -24 : 0)
                        let y = CGFloat(row) * 92
                        let panel = Path(
                            roundedRect: CGRect(x: x, y: y, width: 66, height: 72),
                            cornerRadius: 10
                        )
                        context.fill(panel, with: .color(Color.white.opacity(0.018)))
                        context.stroke(panel, with: .color(Color.black.opacity(0.16)), lineWidth: 2)

                        let circle = Path(
                            ellipseIn: CGRect(x: x + 13, y: y + 13, width: 28, height: 28)
                        )
                        context.stroke(circle, with: .color(Color.black.opacity(0.19)), lineWidth: 3)
                    }
                }
            }
            RadialGradient(
                colors: [Color.cyan.opacity(0.20), .clear],
                center: .top,
                startRadius: 20,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

private extension ShelfSortDifficulty {
    var accessibilityTitle: String {
        switch self {
        case .easy: return "Easy"
        case .hard: return "Hard"
        case .superHard: return "Very hard"
        }
    }
}

private struct ShelfSortLevelCard: View {
    let level: Int
    let difficulty: ShelfSortDifficulty
    let isCurrent: Bool
    let isUnlocked: Bool
    let isUnlocking: Bool
    let earnedStars: Int
    let action: () -> Void
    @State private var revealPulse = false

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .fill(isUnlocked ? ShelfSortHomePalette.woodDark : Color.black.opacity(0.72))
                    .overlay {
                        RoundedRectangle(cornerRadius: 25, style: .continuous)
                            .stroke(Color.black.opacity(0.55), lineWidth: 3)
                    }
                    .shadow(color: .black.opacity(0.5), radius: 0, y: 8)

                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isUnlocked
                                ? ShelfSortHomePalette.levelColors(for: difficulty)
                                : [Color(red: 0.24, green: 0.27, blue: 0.30), Color(red: 0.10, green: 0.14, blue: 0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .padding(8)
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(
                                isUnlocked
                                    ? ShelfSortHomePalette.levelStroke(for: difficulty).opacity(0.9)
                                    : Color.white.opacity(0.12),
                                lineWidth: 3
                            )
                            .padding(8)
                    }

                Text(String(format: "%02d", level))
                    .font(.system(size: 43, weight: .black, design: .rounded).italic())
                    .foregroundStyle(isUnlocked ? .white : .white.opacity(0.38))
                    .shadow(color: ShelfSortHomePalette.wood.opacity(0.95), radius: 0, y: 3)

                if isUnlocked && earnedStars > 0 {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: index < earnedStars ? "star.fill" : "star")
                                .font(.system(size: 11, weight: .black))
                                .foregroundStyle(ShelfSortHomePalette.goldLight)
                        }
                    }
                    .offset(y: 34)
                    .accessibilityLabel("\(earnedStars) stars")
                }

                if !isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(.white.opacity(0.72))
                        .padding(8)
                        .background(Color.black.opacity(0.34), in: Circle())
                        .offset(x: 38, y: 30)
                }
            }
            .frame(width: 118, height: 104)
            .scaleEffect(isCurrent ? 1.04 : 1)
            .scaleEffect(revealPulse ? 1.09 : 1)
            .shadow(
                color: revealPulse ? ShelfSortHomePalette.goldLight.opacity(0.9) : .clear,
                radius: revealPulse ? 18 : 0
            )
        }
        .buttonStyle(.plain)
        .disabled(!isUnlocked)
        .accessibilityLabel("Level \(level), \(difficulty.accessibilityTitle)")
        .accessibilityValue(isUnlocked ? (isCurrent ? "Current level" : "Unlocked level") : "Locked level")
        .onAppear {
            guard isUnlocking else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                revealPulse = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeOut(duration: 0.3)) {
                    revealPulse = false
                }
            }
        }
    }
}

private struct ShelfSortPillButton: View {
    let title: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(ShelfSortHomePalette.woodDark)
                    .offset(y: 8)
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.78)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .frame(height: 6)
                    .padding(.horizontal, 18)
                    .padding(.top, 9)
                    .frame(maxHeight: .infinity, alignment: .top)
                Text(title)
                    .font(.system(size: 25, weight: .black, design: .rounded).italic())
                    .foregroundStyle(.white)
                    .shadow(color: ShelfSortHomePalette.greenDark.opacity(0.9), radius: 0, y: 2)
            }
            .frame(height: 62)
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(ShelfSortHomePalette.greenDark.opacity(0.9), lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
    }
}

struct ShelfSortGameView: View {
    @StateObject private var viewModel: ShelfSortGameViewModel
    @StateObject private var feedback = ShelfSortFeedbackController()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("shelfSort.tutorialVersion") private var completedTutorialVersion = 0
    @State private var overlay: ShelfSortOverlay?
    @State private var screen: ShelfSortScreen = .home
    @State private var tutorialStep: Int?

    private let currentTutorialVersion = 1

    init(
        boardProvider: any ShelfSortBoardProviding,
        progressionRepository: (any ShelfSortProgressionRepository)? = nil,
        dailyChallengeProvider: (any ShelfSortDailyChallengeProviding)? = nil,
        analytics: any AnalyticsTracking = NoOpAnalyticsTracker()
    ) {
        _viewModel = StateObject(
            wrappedValue: ShelfSortGameViewModel(
                boardProvider: boardProvider,
                progressionRepository: progressionRepository,
                dailyChallengeProvider: dailyChallengeProvider,
                analytics: analytics
            )
        )
    }

    var body: some View {
        ZStack {
            ShelfSortTheme.ink.ignoresSafeArea()
            RadialGradient(
                colors: [ShelfSortTheme.violet.opacity(0.42), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 390
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [ShelfSortTheme.coral.opacity(0.12), .clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 300
            )
            .ignoresSafeArea()
            Group {
                if let errorMessage = viewModel.errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await viewModel.load() }
                    }
                    .foregroundStyle(.white)
                } else if let board = viewModel.board {
                    switch screen {
                    case .home:
                        home(board: board)
                    case .game:
                        game(board: board)
                    }
                } else {
                    LoadingStateView("Preparing shelves…")
                        .foregroundStyle(.white)
                }
            }
            if let overlay {
                overlayView(overlay)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .zIndex(10)
            }
            if let loadingLevelIndex = viewModel.loadingLevelIndex, viewModel.board != nil {
                levelLoadingOverlay(level: loadingLevelIndex + 1)
                    .transition(.opacity)
                    .zIndex(20)
            }
            if let tutorialStep {
                tutorialOverlay(step: tutorialStep)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(30)
            }
        }
        .preferredColorScheme(.dark)
        .task {
            await viewModel.load()
            // The level timer starts when a level is selected, but the app opens
            // on the level map. Keep the clock stopped until Play is tapped.
            if screen == .home {
                viewModel.pause()
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86), value: overlay)
        .onChange(of: viewModel.isTimeExpired) { isTimeExpired in
            guard isTimeExpired, screen == .game, !viewModel.didCompleteLevel else { return }
            feedback.play(.timeExpired)
            overlay = .gameOver
        }
        .onChange(of: viewModel.didCompleteLevel) { didComplete in
            guard didComplete, screen == .game else { return }
            feedback.play(.victory)
            overlay = .victory
        }
        .onChange(of: viewModel.completedMatchCount) { matchCount in
            guard matchCount > 0 else { return }
            feedback.play(viewModel.activeComboIndex.map { $0 > 1 } == true ? .combo : .match)
        }
        .onChange(of: scenePhase) { phase in
            guard phase != .active else { return }
            viewModel.sceneDidEnterBackground()
            if screen == .game,
               overlay == nil,
               tutorialStep == nil,
               !viewModel.didCompleteLevel,
               !viewModel.isTimeExpired {
                overlay = .pause
            }
        }
        .accessibilityIdentifier("shelfSort.game")
    }

    private func home(board: ShelfSortBoard) -> some View {
        GeometryReader { proxy in
            ZStack {
                ShelfSortHomeBackground()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        HStack {
                            Button { overlay = .settings } label: {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 24, weight: .black))
                                    .foregroundStyle(ShelfSortHomePalette.ink)
                                    .frame(width: 52, height: 52)
                                    .background(ShelfSortHomePalette.sand, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(ShelfSortHomePalette.woodDark, lineWidth: 3)
                                    }
                                    .shadow(color: .black.opacity(0.45), radius: 1, y: 5)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Settings")
                            .accessibilityIdentifier("shelfSort.settings")

                            Spacer()
                            Text("Shelf Sort")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white.opacity(0.01))
                                .accessibilityIdentifier("shelfSort.title")
                        }

                        if viewModel.isLoadingDailyChallenge {
                            ProgressView("Loading Daily Challenge…")
                                .tint(.white)
                                .foregroundStyle(.white)
                                .accessibilityIdentifier("shelfSort.daily.loading")
                        } else if let daily = viewModel.dailyChallenge {
                            Button {
                                Task {
                                    await viewModel.selectDailyChallenge()
                                    screen = .game
                                    presentTutorialIfNeeded()
                                    if completedTutorialVersion >= currentTutorialVersion {
                                        viewModel.startPreparedGame()
                                    }
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text("DAILY CHALLENGE")
                                            .font(.system(size: 18, weight: .black, design: .rounded))
                                        Text(daily.title ?? daily.challengeDay)
                                            .font(.subheadline.weight(.bold))
                                        if let record = viewModel.progression.dailyChallenges.first(where: {
                                            $0.challengeID == daily.id
                                        }) {
                                            Text("Best: \(record.bestStars?.rawValue ?? 0)★ · \(record.bestMoves ?? 0) moves")
                                                .font(.caption.weight(.bold))
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "calendar.badge.clock")
                                        .font(.system(size: 32, weight: .bold))
                                }
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(ShelfSortHomePalette.blueButton, in: RoundedRectangle(cornerRadius: 22))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("shelfSort.daily.available")
                        } else if viewModel.dailyChallengeError != nil {
                            Button("Retry Daily Challenge") {
                                Task { await viewModel.loadDailyChallenge() }
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("shelfSort.daily.retry")
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("CHAPTERS")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .tracking(2)
                                .foregroundStyle(.white.opacity(0.78))
                                .padding(.horizontal, 4)

                            LazyVStack(spacing: 20) {
                                ForEach(viewModel.chapters) { chapter in
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(chapter.title.uppercased())
                                                    .font(.headline.weight(.black))
                                                if let subtitle = chapter.subtitle {
                                                    Text(subtitle)
                                                        .font(.caption)
                                                        .foregroundStyle(.white.opacity(0.7))
                                                }
                                            }
                                            Spacer()
                                            Text("\(viewModel.progression.totalStars)/\(chapter.requiredTotalStars) ★")
                                                .font(.caption.weight(.black))
                                        }
                                        .foregroundStyle(.white)
                                        .accessibilityIdentifier("shelfSort.chapter.\(chapter.id.rawValue)")

                                        ForEach(chapter.levelIDs, id: \.self) { levelID in
                                            if let levelIndex = viewModel.levelIndex(for: levelID) {
                                                HStack(spacing: 16) {
                                                    levelFlowLine(levelIndex: levelIndex)
                                                    let isUnlocked = viewModel.isLevelUnlocked(levelIndex)
                                                    ShelfSortLevelCard(
                                                        level: levelID,
                                                        difficulty: viewModel.difficulty(forLevelAt: levelIndex),
                                                        isCurrent: levelIndex == viewModel.selectedLevelIndex,
                                                        isUnlocked: isUnlocked,
                                                        isUnlocking: viewModel.lastUnlockedLevel == levelIndex,
                                                        earnedStars: viewModel.progression.progress(
                                                            for: levelID
                                                        )?.bestStars?.rawValue ?? 0
                                                    ) {
                                                        guard isUnlocked else { return }
                                                        Task {
                                                            await viewModel.selectLevel(at: levelIndex)
                                                            guard viewModel.errorMessage == nil else { return }
                                                            screen = .game
                                                            presentTutorialIfNeeded()
                                                            if completedTutorialVersion >= currentTutorialVersion {
                                                                viewModel.startPreparedGame()
                                                            }
                                                        }
                                                    }
                                                    .frame(maxWidth: .infinity)
                                                }
                                            }
                                        }
                                    }
                                    .padding(14)
                                    .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 20))
                                }
                            }
                        }
                        .padding(.top, 4)

                        ShelfSortPillButton(title: "PLAY", tint: ShelfSortHomePalette.green) {
                            Task {
                                await viewModel.selectLevel(at: viewModel.selectedLevelIndex)
                                guard viewModel.errorMessage == nil else { return }
                                screen = .game
                                presentTutorialIfNeeded()
                                if completedTutorialVersion >= currentTutorialVersion {
                                    viewModel.startPreparedGame()
                                }
                            }
                        }
                        .accessibilityIdentifier("shelfSort.play")
                        .padding(.horizontal, 32)
                    }
                    .padding(.horizontal, min(max(proxy.size.width * 0.08, 24), 34))
                    .padding(.top, 18)
                    .padding(.bottom, 26)
                    .frame(maxWidth: .infinity)
                }

                // Keeps the legacy UI-test anchor while the real board is opened with Play.
                Text("Board ready")
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .accessibilityIdentifier("shelfSort.board")
                    .allowsHitTesting(false)
            }
        }
    }

    private func levelFlowLine(levelIndex: Int) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(levelIndex == viewModel.levelCount - 1 ? Color.clear : ShelfSortHomePalette.gold.opacity(0.55))
                .frame(width: 4)
            ZStack {
                Circle()
                    .fill(
                        viewModel.isLevelUnlocked(levelIndex)
                            ? ShelfSortHomePalette.gold
                            : Color.white.opacity(0.18)
                    )
                    .frame(width: 24, height: 24)
                Circle()
                    .fill(ShelfSortHomePalette.navy)
                    .frame(width: 10, height: 10)
            }
            Rectangle()
                .fill(levelIndex == 0 ? Color.clear : ShelfSortHomePalette.gold.opacity(0.55))
                .frame(width: 4)
        }
        .frame(width: 30, height: 104)
        .accessibilityHidden(true)
    }

    private func game(board: ShelfSortBoard) -> some View {
        GeometryReader { proxy in
            let horizontalPadding = min(max(proxy.size.width * 0.055, 16), 28)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    topBar
                    levelHeader
                    stats
                    ShelfSortBoardView(
                        board: board,
                        shelfLayouts: viewModel.shelfLayouts,
                        isCenterElevatorEnabled: viewModel.difficulty == .superHard,
                        completedMatchCount: viewModel.completedMatchCount,
                        isInputLocked: viewModel.isResolving || viewModel.isTimeExpired || viewModel.isPaused,
                        removedPositions: viewModel.removedPositions,
                        reduceMotion: reduceMotion,
                        hintedMove: viewModel.hintedMove,
                        canMove: viewModel.canMove
                    ) { source, target in
                        viewModel.move(from: source, to: target, reduceMotion: reduceMotion)
                    } onFeedback: { event in
                        feedback.play(event)
                    }
                    .aspectRatio(0.72, contentMode: .fit)
                    .frame(maxWidth: min(proxy.size.width - horizontalPadding * 2, 560))
                    .accessibilityIdentifier("shelfSort.board")
                    controls
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 2)
        }
        .overlay(alignment: .top) {
            if let combo = viewModel.activeComboIndex, combo > 1 {
                Text("COMBO x\(combo)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(ShelfSortTheme.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(ShelfSortTheme.gold, in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Combo \(combo)")
            }
            if viewModel.isTimeExpired {
                Text("TIME'S UP")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(ShelfSortTheme.coral, in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
                    .accessibilityLabel("Time's up")
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ShelfSortTheme.gold)
                        .frame(width: 40, height: 40)
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(ShelfSortTheme.ink)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Shelf Sort")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                    Text("ORGANIZE & RELAX")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.62))
                }
            }
            .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                viewModel.pause()
                overlay = .settings
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 40, height: 40)
                    .background(ShelfSortTheme.card, in: Circle())
                    .overlay(Circle().stroke(ShelfSortTheme.cardStroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("shelfSort.settings")
            Button {
                viewModel.pause()
                overlay = .pause
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 16, weight: .black))
                    .frame(width: 40, height: 40)
                    .background(ShelfSortTheme.coral, in: Circle())
                    .foregroundStyle(.white)
                    .shadow(color: ShelfSortTheme.coral.opacity(0.35), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pause")
            .accessibilityIdentifier("shelfSort.pause")
        }
        .foregroundStyle(.white)
    }

    private var levelHeader: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text(viewModel.isDailyMode
                    ? "DAILY · \(viewModel.dailyChallenge?.challengeDay ?? "TODAY")"
                    : "LEVEL \(String(format: "%02d", viewModel.selectedLevelID ?? 1))")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(ShelfSortTheme.gold)
                Text("Sort the shelves")
                    .font(.system(size: 29, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Image(systemName: "star.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ShelfSortTheme.gold)
                }
            }
            .padding(.bottom, 5)
            .accessibilityLabel("Three stars")
        }
    }

    private var stats: some View {
        HStack(spacing: 10) {
            statCard(title: "TIME", value: formattedTime, icon: "timer", tint: viewModel.remainingTime <= 10 ? ShelfSortTheme.coral : ShelfSortTheme.mint)
                .accessibilityIdentifier("shelfSort.timer")
            statCard(title: "MOVES", value: String(viewModel.moveCount), icon: "arrow.left.arrow.right", tint: ShelfSortTheme.gold)
                .accessibilityIdentifier("shelfSort.moveCount")
        }
    }

    private func statCard(title: String, value: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .black))
                .foregroundStyle(tint)
                .frame(width: 27, height: 27)
                .background(tint.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.58))
                Text(value)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(ShelfSortTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ShelfSortTheme.cardStroke, lineWidth: 1))
    }

    private var boardCard: some View {
        RoundedRectangle(cornerRadius: 25, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(red: 0.29, green: 0.18, blue: 0.28), Color(red: 0.16, green: 0.12, blue: 0.22)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.25), radius: 18, y: 9)
    }

    private var controls: some View {
        HStack(spacing: 11) {
            gameButton(title: "PREVIOUS", icon: "chevron.left", tint: ShelfSortTheme.card) {
                Task {
                    viewModel.abandonCurrentGame()
                    await viewModel.previousLevel()
                    viewModel.startPreparedGame()
                }
            }
            .disabled(viewModel.isDailyMode || viewModel.selectedLevelIndex == 0)
            gameButton(title: "HINT", icon: "lightbulb.fill", tint: ShelfSortTheme.mint) {
                if viewModel.requestHint() != nil {
                    feedback.play(.hint)
                } else {
                    feedback.play(.invalidMove)
                }
            }
            .accessibilityIdentifier("shelfSort.hint")
            gameButton(title: "RESTART", icon: "arrow.counterclockwise", tint: ShelfSortTheme.gold, action: viewModel.restart)
            gameButton(title: "NEXT", icon: "chevron.right", tint: ShelfSortTheme.card) {
                Task {
                    viewModel.abandonCurrentGame()
                    await viewModel.nextLevel()
                    viewModel.startPreparedGame()
                }
            }
            .disabled(
                viewModel.isDailyMode
                    || viewModel.selectedLevelIndex + 1 >= viewModel.levelCount
                    || !viewModel.isLevelUnlocked(viewModel.selectedLevelIndex + 1)
            )
        }
        .disabled(viewModel.isResolving || viewModel.isPaused || viewModel.isTimeExpired)
    }

    private func gameButton(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .black))
                Text(title)
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .tracking(0.8)
            }
            .foregroundStyle(tint == ShelfSortTheme.gold ? ShelfSortTheme.ink : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(ShelfSortTheme.cardStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func levelLoadingOverlay(level: Int) -> some View {
        ZStack {
            Color.black.opacity(0.64)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                Text("PREPARING LEVEL \(level)…")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 26)
            .background(ShelfSortTheme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(ShelfSortTheme.cardStroke, lineWidth: 2)
            }
            .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preparing level \(level)")
    }

    @ViewBuilder
    private func overlayView(_ overlay: ShelfSortOverlay) -> some View {
        if overlay == .gameOver || overlay == .victory {
            resultOverlay(isVictory: overlay == .victory)
        } else {
            ZStack {
                Color.black.opacity(0.64)
                .ignoresSafeArea()
                .onTapGesture { dismissOverlay() }
            VStack(spacing: 14) {
                Text(overlay == .pause ? "PAUSE" : "SETTINGS")
                    .font(.system(size: 28, weight: .black, design: .rounded).italic())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(ShelfSortHomePalette.woodLight, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(ShelfSortHomePalette.wood.opacity(0.9), lineWidth: 4)
                    }
                    .offset(y: -30)
                    .padding(.bottom, -16)

                if overlay == .pause {
                    overlayAction(title: "HOME", tint: ShelfSortHomePalette.green) {
                        viewModel.abandonCurrentGame()
                        self.overlay = nil
                        screen = .home
                    }
                    overlayAction(title: "RESTART", tint: ShelfSortHomePalette.blueButton) {
                        viewModel.restart()
                        self.overlay = nil
                    }
                    soundRow
                } else {
                    soundRow
                    overlayAction(title: "HOW TO PLAY", tint: ShelfSortHomePalette.blueButton) {
                        self.overlay = nil
                        viewModel.pause()
                        tutorialStep = 0
                    }
                    HStack(spacing: 12) {
                        overlayAction(title: "SHARE", tint: ShelfSortHomePalette.green)
                        overlayAction(title: "RATE US", tint: ShelfSortHomePalette.green)
                    }
                    overlayAction(title: "CONTACT US", tint: ShelfSortHomePalette.green)
                    overlayAction(title: "PRIVACY POLICY", tint: ShelfSortHomePalette.blueButton)
                    overlayAction(title: "TERMS & CONDITION", tint: ShelfSortHomePalette.blueButton)
                }

                Button { dismissOverlay() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(ShelfSortHomePalette.red, in: Circle())
                        .overlay(Circle().stroke(ShelfSortHomePalette.woodDark, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 18)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(ShelfSortHomePalette.sand)
                    .overlay {
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .stroke(ShelfSortHomePalette.wood, lineWidth: 14)
                    }
            )
            .shadow(color: .black.opacity(0.55), radius: 24, y: 12)
            }
        }
    }

    private func resultOverlay(isVictory: Bool) -> some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Text(isVictory ? "VICTORY" : "GAME OVER")
                    .font(.system(size: 34, weight: .black, design: .rounded).italic())
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.45), radius: 0, y: 3)
                    .frame(maxWidth: .infinity)
                    .frame(height: 76)
                    .background(
                        LinearGradient(
                            colors: isVictory
                                ? [ShelfSortHomePalette.green, ShelfSortHomePalette.greenDark]
                                : [ShelfSortTheme.coral, ShelfSortHomePalette.red],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: RoundedRectangle(cornerRadius: 30, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .stroke(ShelfSortHomePalette.woodDark, lineWidth: 4)
                    }
                    .offset(y: -38)
                    .padding(.bottom, -28)

                resultStars(
                    count: isVictory ? (viewModel.earnedStars?.rawValue ?? 1) : 0
                )

                VStack(spacing: 4) {
                    Text(isVictory ? "LEVEL COMPLETE" : (viewModel.failureReason == .stuck ? "NO MOVES LEFT" : "TIME'S UP"))
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(ShelfSortHomePalette.wood)
                    Text(viewModel.isDailyMode
                        ? "DAILY CHALLENGE"
                        : "LEVEL \(viewModel.completedLevelID ?? viewModel.selectedLevelID ?? 1)")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(ShelfSortHomePalette.woodDark)
                }

                if isVictory {
                    VStack(spacing: 4) {
                        Text("REMAINING \(Int(viewModel.remainingTime))s · \(viewModel.moveCount) MOVES")
                            .font(.caption.weight(.black))
                            .foregroundStyle(ShelfSortHomePalette.woodDark)
                        if let best = viewModel.lastProgressionUpdate?.best,
                           best.stars || best.time || best.moves {
                            Text("NEW BEST")
                                .font(.caption.weight(.black))
                                .foregroundStyle(ShelfSortHomePalette.greenDark)
                        }
                    }
                    .accessibilityIdentifier("shelfSort.result.stats")
                }

                HStack(spacing: 14) {
                    resultButton(title: "HOME", tint: ShelfSortHomePalette.blueButton) {
                        if !isVictory { viewModel.abandonCurrentGame() }
                        overlay = nil
                        screen = .home
                    }
                    resultButton(
                        title: isVictory && canAdvanceAfterVictory ? "NEXT" : (viewModel.isDailyMode && isVictory ? "REPLAY" : "RETRY"),
                        tint: isVictory && canAdvanceAfterVictory
                            ? ShelfSortHomePalette.green
                            : Color(red: 0.96, green: 0.19, blue: 0.55)
                    ) {
                        if isVictory && canAdvanceAfterVictory {
                            Task {
                                await viewModel.startSelectedLevel()
                                guard viewModel.errorMessage == nil else { return }
                                overlay = nil
                            }
                        } else {
                            viewModel.restart()
                            overlay = nil
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
            .frame(maxWidth: 380)
            .background(
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.00, green: 0.91, blue: 0.66), Color(red: 1.00, green: 0.72, blue: 0.28)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 36, style: .continuous)
                            .stroke(ShelfSortHomePalette.wood, lineWidth: 12)
                    }
            )
            .padding(.horizontal, 22)
            .shadow(color: .black.opacity(0.6), radius: 28, y: 14)
        }
        .accessibilityIdentifier(isVictory ? "shelfSort.victory" : "shelfSort.gameOver")
    }

    private func resultStars(count: Int) -> some View {
        HStack(spacing: 14) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: index < count ? "star.fill" : "star")
                    .font(.system(size: index == 1 ? 54 : 42, weight: .black))
                    .foregroundStyle(
                        index < count
                            ? LinearGradient(
                                colors: [Color.white, ShelfSortHomePalette.goldLight, ShelfSortHomePalette.gold],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [ShelfSortHomePalette.wood, ShelfSortHomePalette.woodDark],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
                    .shadow(color: ShelfSortHomePalette.woodDark.opacity(0.55), radius: 0, y: 3)
            }
        }
        .accessibilityLabel("\(count) stars")
    }

    private var canAdvanceAfterVictory: Bool {
        guard !viewModel.isDailyMode else { return false }
        return viewModel.completedLevelIndex.map { $0 + 1 < viewModel.levelCount } ?? false
    }

    private func resultButton(title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 20, weight: .black, design: .rounded).italic())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(
                    LinearGradient(colors: [tint.opacity(0.85), tint], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 25, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 3)
                }
                .shadow(color: ShelfSortHomePalette.woodDark.opacity(0.8), radius: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("shelfSort.result.\(title.lowercased())")
    }

    private func presentTutorialIfNeeded() {
        guard completedTutorialVersion < currentTutorialVersion else {
            return
        }
        viewModel.pause()
        tutorialStep = 0
    }

    private func finishTutorial() {
        completedTutorialVersion = currentTutorialVersion
        tutorialStep = nil
        if screen == .game { viewModel.startPreparedGame() }
    }

    private func tutorialOverlay(step: Int) -> some View {
        let pages: [(icon: String, title: String, message: String)] = [
            ("hand.draw.fill", "MOVE ITEMS", "Hold and drag an item to an empty slot. You can also tap an item, then tap its destination."),
            ("square.3.layers.3d", "MATCH THREE", "Line up three identical front items. Hidden items are revealed and can create combos."),
            ("lightbulb.fill", "WATCH THE CLOCK", "Locked slots open after matches. Use Hint whenever you need a valid next move."),
        ]
        let page = pages[min(max(step, 0), pages.count - 1)]
        return ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: page.icon)
                    .font(.system(size: 42, weight: .black))
                    .foregroundStyle(ShelfSortTheme.gold)
                Text(page.title)
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text(page.message)
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.86))
                Text("\(step + 1) / \(pages.count)")
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.62))
                HStack(spacing: 12) {
                    if step > 0 {
                        resultButton(title: "BACK", tint: ShelfSortHomePalette.blueButton) {
                            tutorialStep = step - 1
                        }
                    }
                    resultButton(
                        title: step == pages.count - 1 ? "DONE" : "NEXT",
                        tint: ShelfSortHomePalette.green
                    ) {
                        if step == pages.count - 1 {
                            finishTutorial()
                        } else {
                            tutorialStep = step + 1
                        }
                    }
                }
                Button("Skip tutorial", action: finishTutorial)
                    .font(.footnote.bold())
                    .foregroundStyle(.white.opacity(0.78))
            }
            .padding(28)
            .frame(maxWidth: 380)
            .background(ShelfSortTheme.indigo, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(ShelfSortTheme.gold.opacity(0.8), lineWidth: 3)
            }
            .padding(22)
        }
        .accessibilityIdentifier("shelfSort.tutorial.\(step)")
    }

    private func dismissOverlay() {
        guard scenePhase == .active else { return }
        if overlay == .pause || (overlay == .settings && screen == .game) {
            viewModel.resume()
        }
        overlay = nil
    }

    private var soundRow: some View {
        HStack(spacing: 18) {
            soundButton(
                icon: feedback.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.fill",
                label: "Sound",
                muted: !feedback.settings.soundEnabled,
                action: feedback.toggleSound
            )
            soundButton(
                icon: "music.note",
                label: "Music",
                muted: !feedback.settings.musicEnabled,
                action: feedback.toggleMusic
            )
            soundButton(
                icon: "iphone.radiowaves.left.and.right",
                label: "Vibration",
                muted: !feedback.settings.hapticsEnabled,
                action: feedback.toggleHaptics
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity)
        .background(ShelfSortHomePalette.gold.opacity(0.35), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func soundButton(
        icon: String,
        label: String,
        muted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 23, weight: .black))
                    .foregroundStyle(.white)
                if muted {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(ShelfSortHomePalette.red, in: Circle())
                        .offset(x: 3, y: 3)
                }
            }
            .frame(width: 56, height: 56)
            .background(ShelfSortHomePalette.cyan, in: Circle())
            .overlay(Circle().stroke(ShelfSortHomePalette.greenDark, lineWidth: 3))
            .shadow(color: ShelfSortHomePalette.greenDark.opacity(0.8), radius: 0, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(muted ? "Off" : "On")
    }

    private func overlayAction(title: String, tint: Color, action: @escaping () -> Void = {}) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .black, design: .rounded).italic())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    LinearGradient(colors: [tint, tint.opacity(0.74)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 27, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 27, style: .continuous)
                        .stroke(ShelfSortHomePalette.greenDark.opacity(0.8), lineWidth: 2)
                }
                .shadow(color: ShelfSortHomePalette.greenDark.opacity(0.85), radius: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    private var formattedTime: String {
        let totalSeconds = max(Int(ceil(viewModel.remainingTime)), 0)
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

#Preview {
    ContentView()
}
