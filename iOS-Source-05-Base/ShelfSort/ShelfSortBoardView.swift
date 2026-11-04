import BaseCore
import BaseUI
import SwiftUI

private struct ShelfSortSlotFramesKey: PreferenceKey {
    static let defaultValue: [ShelfSortSlotPosition: [CGRect]] = [:]

    static func reduce(
        value: inout [ShelfSortSlotPosition: [CGRect]],
        nextValue: () -> [ShelfSortSlotPosition: [CGRect]]
    ) {
        for (position, frames) in nextValue() {
            value[position, default: []].append(contentsOf: frames)
        }
    }
}

private struct ShelfSortLockedSlotOverlay: View {
    let progress: Int
    let requiredMatches: Int

    var body: some View {
        GeometryReader { proxy in
            let lineWidth = max(proxy.size.width * 0.07, 3)
            ZStack {
                RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                    .fill(Color.black.opacity(0.34))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.85), Color.gray, Color.white.opacity(0.65)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: proxy.size.width * 1.32, height: lineWidth)
                    .rotationEffect(.degrees(34))
                    .shadow(color: .black.opacity(0.55), radius: 2, y: 2)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.85), Color.gray, Color.white.opacity(0.65)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: proxy.size.width * 1.32, height: lineWidth)
                    .rotationEffect(.degrees(-34))
                    .shadow(color: .black.opacity(0.55), radius: 2, y: 2)

                VStack(spacing: 1) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: max(proxy.size.width * 0.23, 12), weight: .black))
                    Text("\(progress)/\(requiredMatches)")
                        .font(.system(size: max(proxy.size.width * 0.13, 9), weight: .black, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(Color(red: 0.20, green: 0.11, blue: 0.05))
                .padding(proxy.size.width * 0.12)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.94, green: 0.56, blue: 0.27),
                            Color(red: 0.72, green: 0.31, blue: 0.11),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: RoundedRectangle(cornerRadius: proxy.size.width * 0.18, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: proxy.size.width * 0.18, style: .continuous)
                        .stroke(Color.gray.opacity(0.95), lineWidth: 3)
                }
                .shadow(color: .black.opacity(0.6), radius: 4, y: 3)
            }
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Locked shelf")
        .accessibilityValue("\(progress) of \(requiredMatches) matches completed")
    }
}

struct ShelfSortBoardView: View {
    let board: ShelfSortBoard
    let shelfLayouts: [ShelfSortShelfLayout]
    let isCenterElevatorEnabled: Bool
    let completedMatchCount: Int
    let isInputLocked: Bool
    let removedPositions: Set<ShelfSortSlotPosition>
    let reduceMotion: Bool
    let hintedMove: ShelfSortMove?
    let canMove: (ShelfSortSlotPosition, ShelfSortSlotPosition) -> Bool
    let onMove: (ShelfSortSlotPosition, ShelfSortSlotPosition) -> Void
    let onFeedback: (ShelfSortFeedbackEvent) -> Void

    init(
        board: ShelfSortBoard,
        shelfLayouts: [ShelfSortShelfLayout]? = nil,
        isCenterElevatorEnabled: Bool = false,
        completedMatchCount: Int = 0,
        isInputLocked: Bool,
        removedPositions: Set<ShelfSortSlotPosition>,
        reduceMotion: Bool,
        hintedMove: ShelfSortMove? = nil,
        canMove: @escaping (ShelfSortSlotPosition, ShelfSortSlotPosition) -> Bool = { _, _ in true },
        onMove: @escaping (ShelfSortSlotPosition, ShelfSortSlotPosition) -> Void,
        onFeedback: @escaping (ShelfSortFeedbackEvent) -> Void = { _ in }
    ) {
        self.board = board
        self.shelfLayouts = shelfLayouts ?? ShelfSortShelfLayout.grid(
            rows: board.rows.count,
            columns: board.rows.map(\.count).max() ?? 0
        )
        self.isCenterElevatorEnabled = isCenterElevatorEnabled
        self.completedMatchCount = completedMatchCount
        self.isInputLocked = isInputLocked
        self.removedPositions = removedPositions
        self.reduceMotion = reduceMotion
        self.hintedMove = hintedMove
        self.canMove = canMove
        self.onMove = onMove
        self.onFeedback = onFeedback
    }

    @State private var slotFrames: [ShelfSortSlotPosition: [CGRect]] = [:]
    @State private var isCollectingSlotFrames = false
    @State private var draggedSource: ShelfSortSlotPosition?
    @State private var dragLocation: CGPoint?
    @State private var hoveredTarget: ShelfSortSlotPosition?
    @State private var rejectedPosition: ShelfSortSlotPosition?
    @State private var selectedSource: ShelfSortSlotPosition?

    private let coordinateSpaceName = "shelf-sort-board"

    var body: some View {
        GeometryReader { proxy in
            let itemSize = min(max(proxy.size.width * 0.095, 20), 48)

            ZStack(alignment: .topLeading) {
                ShelfSortCabinetView(
                    board: board,
                    layouts: shelfLayouts,
                    itemSize: itemSize,
                    isCenterElevatorEnabled: isCenterElevatorEnabled,
                    reduceMotion: reduceMotion,
                    slotContent: { slot, position, itemSize in
                        slotView(slot, at: position, size: itemSize)
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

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
            .onPreferenceChange(ShelfSortSlotFramesKey.self) { frames in
                guard isCollectingSlotFrames else { return }
                slotFrames = frames
            }
            .onChange(of: isInputLocked) { locked in
                guard locked else { return }
                resetInteraction()
            }
            .onChange(of: board) { _ in
                if let selectedSource,
                   board.slot(at: selectedSource)?.front == nil {
                    self.selectedSource = nil
                }
            }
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
        let isValidDestination = activeSource.map { canMove($0, position) } ?? false
        let isHovered = hoveredTarget == position
        let isHintSource = hintedMove?.from == position
        let isHintTarget = hintedMove?.to == position
        let isRejected = rejectedPosition == position
        let highlight = slotHighlight(
            isSelected: isSelected,
            isValidDestination: isValidDestination,
            isHovered: isHovered,
            isHintSource: isHintSource,
            isHintTarget: isHintTarget,
            isRejected: isRejected
        )

        ZStack {
            RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                .fill(highlight.color.opacity(highlight.fillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: BaseRadius.medium, style: .continuous)
                        .stroke(highlight.color, lineWidth: highlight.lineWidth)
                )

            ForEach(
                Array(slot.layers.prefix(ShelfSortRules.maximumItemsPerSlot).enumerated().reversed()),
                id: \.offset
            ) { depth, item in
                ShelfSortItemView(
                    item: item,
                    size: size * (1 - CGFloat(depth) * 0.08),
                    opacity: depth == 0 ? 1 : 0.42,
                    scale: depth == 0 ? 1 : 0.92
                )
                .offset(y: CGFloat(depth) * -5)
                .blur(radius: depth == 0 ? 0 : 0.3)
                .opacity(depth == 0 && (isDragged || isRemoved) ? 0 : 1)
                .scaleEffect(depth == 0 && isRemoved ? 1.3 : 1)
            }

            if case let .locked(requiredMatches) = slot.state {
                ShelfSortLockedSlotOverlay(
                    progress: min(completedMatchCount, requiredMatches),
                    requiredMatches: requiredMatches
                )
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: slot.layers)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isRejected)
        .frame(width: size, height: size * 1.08)
        .contentShape(Rectangle())
        .background(
            GeometryReader { geometry in
                Color.clear.preference(
                    key: ShelfSortSlotFramesKey.self,
                    value: isCollectingSlotFrames
                        ? [position: [geometry.frame(in: .named(coordinateSpaceName))]]
                        : [:]
                )
            }
        )
        .gesture(dragGesture(for: slot, at: position))
        .onTapGesture { handleTap(slot: slot, at: position) }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("shelfSort.slot.r\(position.row).c\(position.column)")
        .accessibilityLabel(accessibilityLabel(for: slot, position: position))
        .accessibilityValue(accessibilityValue(
            isSelected: isSelected,
            isValidDestination: isValidDestination,
            isHintSource: isHintSource,
            isHintTarget: isHintTarget
        ))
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
                if draggedSource == nil {
                    isCollectingSlotFrames = true
                    onFeedback(.pickup)
                }
                draggedSource = position
                dragLocation = value.location
                let target = dropTarget(at: value.location, source: position)
                if target != hoveredTarget, target != nil {
                    onFeedback(.validTarget)
                }
                hoveredTarget = target
            }
            .onEnded { value in
                guard let source = draggedSource else { return }
                if let target = dropTarget(at: value.location, source: source) {
                    if !reduceMotion,
                       let targetFrame = nearestFrame(for: target, to: value.location) {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                            dragLocation = CGPoint(x: targetFrame.midX, y: targetFrame.midY)
                        }
                    }
                    onMove(source, target)
                    onFeedback(.move)
                } else {
                    rejectedPosition = source
                    onFeedback(.invalidMove)
                    if !reduceMotion,
                       let sourceFrame = nearestFrame(for: source, to: value.location) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
                            dragLocation = CGPoint(x: sourceFrame.midX, y: sourceFrame.midY)
                        }
                    }
                }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                    draggedSource = nil
                    dragLocation = nil
                    hoveredTarget = nil
                }
                isCollectingSlotFrames = false
                slotFrames = [:]
                clearRejectedPosition()
            }
    }

    private func handleTap(slot: ShelfSortSlot, at position: ShelfSortSlotPosition) {
        guard !isInputLocked else { return }
        if let source = selectedSource {
            if source == position {
                selectedSource = nil
            } else if canMove(source, position) {
                onMove(source, position)
                onFeedback(.move)
                selectedSource = nil
            } else if slot.front != nil, isMovable(slot) {
                selectedSource = position
                onFeedback(.pickup)
            } else {
                rejectedPosition = position
                onFeedback(.invalidMove)
                clearRejectedPosition()
            }
        } else if slot.front != nil, isMovable(slot) {
            selectedSource = position
            onFeedback(.pickup)
        }
    }

    private func dropTarget(
        at location: CGPoint,
        source: ShelfSortSlotPosition
    ) -> ShelfSortSlotPosition? {
        let candidates = slotFrames.compactMap { position, frames -> (ShelfSortSlotPosition, CGFloat)? in
            guard canMove(source, position),
                  let distance = frames.compactMap({ frame -> CGFloat? in
                      let distance = hypot(frame.midX - location.x, frame.midY - location.y)
                      let tolerance = max(frame.width, frame.height) * 0.72
                      return frame.contains(location) || distance <= tolerance ? distance : nil
                  }).min()
            else { return nil }
            return (position, distance)
        }
        return candidates.min(by: { $0.1 < $1.1 })?.0
    }

    private var activeSource: ShelfSortSlotPosition? {
        draggedSource ?? selectedSource
    }

    private func nearestFrame(
        for position: ShelfSortSlotPosition,
        to location: CGPoint
    ) -> CGRect? {
        slotFrames[position]?.min {
            hypot($0.midX - location.x, $0.midY - location.y)
                < hypot($1.midX - location.x, $1.midY - location.y)
        }
    }

    private func resetInteraction() {
        draggedSource = nil
        dragLocation = nil
        hoveredTarget = nil
        selectedSource = nil
        isCollectingSlotFrames = false
        slotFrames = [:]
    }

    private func clearRejectedPosition() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                rejectedPosition = nil
            }
        }
    }

    private func slotHighlight(
        isSelected: Bool,
        isValidDestination: Bool,
        isHovered: Bool,
        isHintSource: Bool,
        isHintTarget: Bool,
        isRejected: Bool
    ) -> (color: Color, fillOpacity: Double, lineWidth: CGFloat) {
        if isRejected { return (Color.red, 0.28, 3) }
        if isHovered { return (Color(red: 0.38, green: 0.85, blue: 0.73), 0.38, 4) }
        if isHintTarget { return (Color.yellow, 0.30, 4) }
        if isHintSource { return (Color.orange, 0.26, 4) }
        if isSelected { return (Color(red: 0.38, green: 0.85, blue: 0.73), 0.22, 3) }
        if isValidDestination { return (Color(red: 0.38, green: 0.85, blue: 0.73), 0.13, 2) }
        return (Color.white.opacity(0.15), 0.20, 1)
    }

    private func accessibilityValue(
        isSelected: Bool,
        isValidDestination: Bool,
        isHintSource: Bool,
        isHintTarget: Bool
    ) -> String {
        if isHintSource { return "Hint source" }
        if isHintTarget { return "Hint destination" }
        if isSelected { return "Selected" }
        if isValidDestination { return "Valid drop target" }
        return ""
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
