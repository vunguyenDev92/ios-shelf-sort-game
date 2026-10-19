import BaseCore
import BaseUI
import SwiftUI

private struct ShelfSortSlotFramesKey: PreferenceKey {
    static var defaultValue: [ShelfSortSlotPosition: CGRect] = [:]

    static func reduce(
        value: inout [ShelfSortSlotPosition: CGRect],
        nextValue: () -> [ShelfSortSlotPosition: CGRect]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct ShelfSortBoardView: View {
    let board: ShelfSortBoard
    let isInputLocked: Bool
    let removedPositions: Set<ShelfSortSlotPosition>
    let reduceMotion: Bool
    let onMove: (ShelfSortSlotPosition, ShelfSortSlotPosition) -> Void

    @State private var slotFrames: [ShelfSortSlotPosition: CGRect] = [:]
    @State private var draggedSource: ShelfSortSlotPosition?
    @State private var dragLocation: CGPoint?
    @State private var selectedSource: ShelfSortSlotPosition?

    private let coordinateSpaceName = "shelf-sort-board"

    var body: some View {
        GeometryReader { proxy in
            let maximumColumns = max(board.rows.map(\.count).max() ?? 1, 1)
            let shelfCount = max(
                (maximumColumns + ShelfSortRules.slotsPerShelf - 1) / ShelfSortRules.slotsPerShelf,
                1
            )
            let availableWidth = max(proxy.size.width - BaseSpacing.medium * 2, 0)
            let slotGaps = CGFloat(max(maximumColumns - 1, 0)) * BaseSpacing.small
            let shelfPadding = CGFloat(shelfCount * 2) * BaseSpacing.small
            let itemSize = min(
                max(
                    (availableWidth - slotGaps - shelfPadding) / CGFloat(maximumColumns),
                    BaseSize.minimumTouchTarget
                ),
                88
            )

            ZStack(alignment: .topLeading) {
                VStack(spacing: BaseSpacing.medium) {
                    ForEach(Array(board.rows.enumerated()), id: \.offset) { rowIndex, row in
                        let shelves = shelfGroups(for: row)
                        HStack(spacing: BaseSpacing.small) {
                            ForEach(Array(shelves.enumerated()), id: \.offset) { shelfIndex, shelf in
                                HStack(spacing: BaseSpacing.small) {
                                    ForEach(Array(shelf.enumerated()), id: \.element.id) { itemIndex, slot in
                                        let columnIndex = shelfIndex * ShelfSortRules.slotsPerShelf + itemIndex
                                        let position = ShelfSortSlotPosition(row: rowIndex, column: columnIndex)
                                        slotView(slot, at: position, size: itemSize)
                                    }
                                }
                                .padding(.vertical, BaseSpacing.small)
                                .padding(.horizontal, BaseSpacing.small)
                                .background(shelfBackground)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)

                if let source = draggedSource,
                   let item = board.slot(at: source)?.front,
                   let dragLocation {
                    ShelfSortItemView(item: item, size: itemSize, opacity: 1, scale: 1.1)
                        .position(dragLocation)
                        .rotationEffect(reduceMotion ? .zero : .degrees(3))
                        .allowsHitTesting(false)
                        .zIndex(100)
                }
            }
            .coordinateSpace(name: coordinateSpaceName)
            .onPreferenceChange(ShelfSortSlotFramesKey.self) { slotFrames = $0 }
        }
    }

    private var shelfBackground: some View {
        RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.55, green: 0.31, blue: 0.21),
                        Color(red: 0.31, green: 0.16, blue: 0.15)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 2) {
                    Capsule()
                        .fill(Color(red: 0.16, green: 0.08, blue: 0.09).opacity(0.8))
                        .frame(height: 6)
                    Capsule()
                        .fill(Color(red: 0.83, green: 0.48, blue: 0.24).opacity(0.55))
                        .frame(height: 2)
                }
                .padding(.horizontal, 7)
                .padding(.bottom, 5)
            }
    }

    private func shelfGroups(for row: [ShelfSortSlot]) -> [[ShelfSortSlot]] {
        guard !row.isEmpty else { return [] }

        return stride(from: 0, to: row.count, by: ShelfSortRules.slotsPerShelf).map { start in
            Array(row[start..<min(start + ShelfSortRules.slotsPerShelf, row.count)])
        }
    }

    @ViewBuilder
    private func slotView(
        _ slot: ShelfSortSlot,
        at position: ShelfSortSlotPosition,
        size: CGFloat
    ) -> some View {
        let isDragged = draggedSource == position
        let isRemoved = removedPositions.contains(position)
        let isSelected = selectedSource == position

        ZStack {
            RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                .fill(isSelected ? Color(red: 0.38, green: 0.85, blue: 0.73).opacity(0.22) : Color.black.opacity(0.2))
                .overlay(
                    RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                        .stroke(
                            isSelected ? Color(red: 0.38, green: 0.85, blue: 0.73) : Color.white.opacity(0.15),
                            lineWidth: isSelected ? 3 : 1
                        )
                )

            ForEach(
                Array(slot.layers.prefix(ShelfSortRules.maximumItemsPerShelf).enumerated().reversed()),
                id: \.offset
            ) { depth, item in
                ShelfSortItemView(
                    item: item,
                    size: size * (1 - CGFloat(depth) * 0.08),
                    opacity: depth == 0 ? 1 : 0.36,
                    scale: depth == 0 ? 1 : 0.92
                )
                .offset(y: CGFloat(depth) * -5)
                .blur(radius: depth == 0 ? 0 : 0.35)
                .opacity(depth == 0 && (isDragged || isRemoved) ? 0 : 1)
                .scaleEffect(depth == 0 && isRemoved ? 1.3 : 1)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: slot.layers.count)
        .frame(width: size, height: size * 1.08)
        .contentShape(Rectangle())
        .background(
            GeometryReader { geometry in
                Color.clear.preference(
                    key: ShelfSortSlotFramesKey.self,
                    value: [position: geometry.frame(in: .named(coordinateSpaceName))]
                )
            }
        )
        .gesture(dragGesture(for: slot, at: position))
        .onTapGesture { handleTap(slot: slot, at: position) }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("shelfSort.slot.r\(position.row).c\(position.column)")
        .accessibilityLabel(accessibilityLabel(for: slot, position: position))
        .accessibilityValue(isSelected ? "Selected" : "")
        .accessibilityHint(slot.isEmpty ? "Select after choosing an item to move here." : "Double tap to select this item.")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func dragGesture(
        for slot: ShelfSortSlot,
        at position: ShelfSortSlotPosition
    ) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(coordinateSpaceName))
            .onChanged { value in
                guard !isInputLocked, slot.front != nil, isMovable(slot) else { return }
                draggedSource = position
                dragLocation = value.location
            }
            .onEnded { value in
                guard let source = draggedSource else { return }
                if let target = dropTarget(at: value.location, source: source) {
                    onMove(source, target)
                }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    draggedSource = nil
                    dragLocation = nil
                }
            }
    }

    private func handleTap(slot: ShelfSortSlot, at position: ShelfSortSlotPosition) {
        guard !isInputLocked else { return }
        if let source = selectedSource {
            if source == position {
                selectedSource = nil
            } else if slot.isEmpty, isMovable(slot) {
                onMove(source, position)
                selectedSource = nil
            } else if slot.front != nil, isMovable(slot) {
                selectedSource = position
            }
        } else if slot.front != nil, isMovable(slot) {
            selectedSource = position
        }
    }

    private func dropTarget(
        at location: CGPoint,
        source: ShelfSortSlotPosition
    ) -> ShelfSortSlotPosition? {
        let candidates = slotFrames.compactMap { position, frame -> (ShelfSortSlotPosition, CGFloat)? in
            guard position != source,
                  board.slot(at: position)?.isEmpty == true,
                  let slot = board.slot(at: position), isMovable(slot)
            else { return nil }
            let distance = hypot(frame.midX - location.x, frame.midY - location.y)
            let tolerance = max(frame.width, frame.height) * 0.72
            return frame.contains(location) || distance <= tolerance ? (position, distance) : nil
        }
        return candidates.min(by: { $0.1 < $1.1 })?.0
    }

    private func isMovable(_ slot: ShelfSortSlot) -> Bool {
        if case .locked = slot.state { return false }
        return true
    }

    private func accessibilityLabel(
        for slot: ShelfSortSlot,
        position: ShelfSortSlotPosition
    ) -> String {
        let shelf = position.column / ShelfSortRules.slotsPerShelf + 1
        let itemIndex = position.column % ShelfSortRules.slotsPerShelf + 1
        guard let frontItem = slot.front else {
            return "Row \(position.row + 1), shelf \(shelf), item \(itemIndex): empty"
        }
        let presentation = ShelfSortItemPresentation.forItem(frontItem)
        let behind = max(slot.layers.count - 1, 0)
        return "Row \(position.row + 1), shelf \(shelf), item \(itemIndex): \(presentation.title), \(behind) layers behind"
    }
}
