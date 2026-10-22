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
            let cabinetColumns = max(
                (maximumColumns + ShelfSortRules.slotsPerShelf - 1) / ShelfSortRules.slotsPerShelf,
                1
            )
            let cabinetRows = max(
                (board.rows.count + ShelfSortRules.slotsPerShelf - 1) / ShelfSortRules.slotsPerShelf,
                1
            )
            let cabinetSpacing = BaseSpacing.small
            let cabinetWidth = max(
                (proxy.size.width - CGFloat(cabinetColumns - 1) * cabinetSpacing) / CGFloat(cabinetColumns),
                0
            )
            let itemSize = min(max(cabinetWidth * 0.23, 30), 88)

            ZStack(alignment: .topLeading) {
                VStack(spacing: BaseSpacing.medium) {
                    ForEach(0..<cabinetRows, id: \.self) { cabinetRow in
                        HStack(spacing: cabinetSpacing) {
                            ForEach(0..<cabinetColumns, id: \.self) { cabinetColumn in
                                cabinetView(
                                    rowStart: cabinetRow * ShelfSortRules.slotsPerShelf,
                                    columnStart: cabinetColumn * ShelfSortRules.slotsPerShelf,
                                    size: cabinetWidth,
                                    itemSize: itemSize
                                )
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

    private func cabinetView(
        rowStart: Int,
        columnStart: Int,
        size: CGFloat,
        itemSize: CGFloat
    ) -> some View {
        ZStack {
            Image("ShelfSortShelf")
                .resizable()
                .scaledToFit()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                ForEach(0..<ShelfSortRules.slotsPerShelf, id: \.self) { rowOffset in
                    HStack(spacing: 0) {
                        ForEach(0..<ShelfSortRules.slotsPerShelf, id: \.self) { columnOffset in
                            let position = ShelfSortSlotPosition(
                                row: rowStart + rowOffset,
                                column: columnStart + columnOffset
                            )
                            Group {
                                if let slot = board.slot(at: position) {
                                    slotView(slot, at: position, size: itemSize)
                                } else {
                                    Color.clear
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding(.top, size * 0.145)
            .padding(.horizontal, size * 0.095)
            .padding(.bottom, size * 0.105)
        }
        .frame(width: size, height: size)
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
