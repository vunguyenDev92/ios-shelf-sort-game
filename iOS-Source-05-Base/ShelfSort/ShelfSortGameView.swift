import BaseCore
import BaseUI
import SwiftUI

struct ShelfSortGameView: View {
    @StateObject private var viewModel = ShelfSortGameViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BaseScreen(background: BaseColor.groupedBackground) {
            Group {
                if let errorMessage = viewModel.errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await viewModel.load() }
                    }
                } else if let board = viewModel.board {
                    game(board: board)
                } else {
                    LoadingStateView("Preparing shelves…")
                }
            }
        }
        .task { await viewModel.load() }
        .accessibilityIdentifier("shelfSort.game")
    }

    private func game(board: ShelfSortBoard) -> some View {
        VStack(spacing: BaseSpacing.medium) {
            header
            ShelfSortBoardView(
                board: board,
                isInputLocked: viewModel.isResolving || viewModel.isTimeExpired,
                removedPositions: viewModel.removedPositions,
                reduceMotion: reduceMotion
            ) { source, target in
                viewModel.move(from: source, to: target, reduceMotion: reduceMotion)
            }
            .accessibilityIdentifier("shelfSort.board")

            controls
        }
        .padding(BaseSpacing.medium)
        .overlay(alignment: .top) {
            if let combo = viewModel.activeComboIndex, combo > 1 {
                Text("Combo x\(combo)")
                    .font(.title2.bold())
                    .padding(.horizontal, BaseSpacing.medium)
                    .padding(.vertical, BaseSpacing.small)
                    .background(.ultraThinMaterial, in: Capsule())
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Combo \(combo)")
            }
            if viewModel.isTimeExpired {
                Text("Time's up")
                    .font(.title2.bold())
                    .padding(.horizontal, BaseSpacing.medium)
                    .padding(.vertical, BaseSpacing.small)
                    .background(.ultraThinMaterial, in: Capsule())
                    .foregroundStyle(.red)
                    .accessibilityLabel("Time's up")
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: BaseSpacing.xSmall) {
                Text("Shelf Sort")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Level \(viewModel.selectedLevelIndex + 1) of \(viewModel.levels.count)")
                    .font(.subheadline)
                    .foregroundStyle(BaseColor.secondaryText)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: BaseSpacing.xSmall) {
                Label(formattedTime, systemImage: "timer")
                    .font(.headline)
                    .foregroundStyle(viewModel.remainingTime <= 10 ? .red : BaseColor.primaryText)
                    .accessibilityLabel("Time remaining: \(formattedTime)")
                    .accessibilityIdentifier("shelfSort.timer")
                Label("\(viewModel.moveCount)", systemImage: "arrow.left.arrow.right")
                    .font(.subheadline)
                    .accessibilityLabel("Moves: \(viewModel.moveCount)")
                    .accessibilityIdentifier("shelfSort.moveCount")
            }
        }
    }

    private var formattedTime: String {
        let totalSeconds = max(Int(ceil(viewModel.remainingTime)), 0)
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    private var controls: some View {
        HStack(spacing: BaseSpacing.medium) {
            Button(action: viewModel.previousLevel) {
                Label("Previous", systemImage: "chevron.left")
            }
            .disabled(viewModel.isResolving || viewModel.levels.count < 2)

            Button(action: viewModel.restart) {
                Label("Restart", systemImage: "arrow.counterclockwise")
            }
            .disabled(viewModel.isResolving)
            .accessibilityIdentifier("shelfSort.restart")

            Button(action: viewModel.nextLevel) {
                Label("Next", systemImage: "chevron.right")
            }
            .disabled(viewModel.isResolving || viewModel.levels.count < 2)
        }
        .buttonStyle(.bordered)
        .labelStyle(.iconOnly)
        .controlSize(.large)
        .frame(minHeight: BaseSize.minimumTouchTarget)
    }
}
