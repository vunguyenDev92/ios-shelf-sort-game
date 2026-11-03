import BaseCore
import SwiftUI

private enum ShelfSortWoodPalette {
    static let light = Color(red: 0.94, green: 0.56, blue: 0.27)
    static let medium = Color(red: 0.72, green: 0.31, blue: 0.11)
    static let dark = Color(red: 0.32, green: 0.11, blue: 0.04)
    static let cavityTop = Color(red: 0.38, green: 0.14, blue: 0.055)
    static let cavityBottom = Color(red: 0.20, green: 0.06, blue: 0.025)
    static let highlight = Color(red: 1.00, green: 0.72, blue: 0.38)
}

struct ShelfSortCabinetView<SlotContent: View>: View {
    let board: ShelfSortBoard
    let layouts: [ShelfSortShelfLayout]
    let itemSize: CGFloat
    let isCenterElevatorEnabled: Bool
    let reduceMotion: Bool
    let slotContent: (ShelfSortSlot, ShelfSortSlotPosition, CGFloat) -> SlotContent

    @State private var isElevatorMoving = false

    var body: some View {
        GeometryReader { proxy in
            let rowStyles = board.rows.indices.map { style(for: $0, column: 0) }
            let horizontalSpacing = max(proxy.size.width * 0.01, 3)
            let verticalSpacing = max(proxy.size.height * 0.022, 8)
            let horizontalInset = max(proxy.size.width * 0.025, 8)
            let verticalInset = max(proxy.size.height * 0.06, 18)
            let availableHeight = max(
                proxy.size.height
                    - verticalInset * 2
                    - verticalSpacing * CGFloat(max(board.rows.count - 1, 0)),
                0
            )
            let totalWeight = rowStyles.map(rowWeight).reduce(0, +)
            let rowHeights = rowStyles.map { availableHeight * rowWeight($0) / max(totalWeight, 1) }

            ZStack(alignment: .topLeading) {
                ShelfSortCabinetBody()

                HStack(spacing: horizontalSpacing) {
                    stationaryColumn(
                        groupStart: 0,
                        rowHeights: rowHeights,
                        spacing: verticalSpacing,
                        horizontalSpacing: horizontalSpacing
                    )

                    if isCenterElevatorEnabled, !reduceMotion {
                        animatedElevatorColumn(
                            spacing: verticalSpacing,
                            horizontalSpacing: horizontalSpacing
                        )
                    } else {
                        stationaryColumn(
                            groupStart: ShelfSortRules.slotsPerShelf,
                            rowHeights: rowHeights,
                            spacing: verticalSpacing,
                            horizontalSpacing: horizontalSpacing
                        )
                    }

                    stationaryColumn(
                        groupStart: ShelfSortRules.slotsPerShelf * 2,
                        rowHeights: rowHeights,
                        spacing: verticalSpacing,
                        horizontalSpacing: horizontalSpacing
                    )
                }
                .padding(.horizontal, horizontalInset)
                .padding(.vertical, verticalInset)
            }
            .clipped()
        }
    }

    private func stationaryColumn(
        groupStart: Int,
        rowHeights: [CGFloat],
        spacing: CGFloat,
        horizontalSpacing: CGFloat
    ) -> some View {
        VStack(spacing: spacing) {
            ForEach(board.rows.indices, id: \.self) { row in
                shelfGroup(
                    row: row,
                    groupStart: groupStart,
                    horizontalSpacing: horizontalSpacing
                )
                .frame(height: rowHeights[row])
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func animatedElevatorColumn(
        spacing: CGFloat,
        horizontalSpacing: CGFloat
    ) -> some View {
        GeometryReader { proxy in
            let shelfCount = max(board.rows.count, 1)
            let shelfHeight = max(
                (proxy.size.height - spacing * CGFloat(shelfCount - 1)) / CGFloat(shelfCount),
                1
            )
            let shelfStride = shelfHeight + spacing
            let cycleHeight = shelfStride * CGFloat(shelfCount)

            ZStack(alignment: .top) {
                elevatorSequence(
                    shelfHeight: shelfHeight,
                    spacing: spacing,
                    horizontalSpacing: horizontalSpacing
                )
                .offset(y: isElevatorMoving ? cycleHeight : 0)

                elevatorSequence(
                    shelfHeight: shelfHeight,
                    spacing: spacing,
                    horizontalSpacing: horizontalSpacing
                )
                .offset(y: isElevatorMoving ? 0 : -cycleHeight)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .drawingGroup(opaque: false, colorMode: .nonLinear)
            .animation(
                .linear(duration: Double(shelfCount) * 2.8)
                    .repeatForever(autoreverses: false),
                value: isElevatorMoving
            )
            .onAppear {
                guard !isElevatorMoving else { return }
                DispatchQueue.main.async {
                    isElevatorMoving = true
                }
            }
            .clipped()
        }
    }

    private func elevatorSequence(
        shelfHeight: CGFloat,
        spacing: CGFloat,
        horizontalSpacing: CGFloat
    ) -> some View {
        VStack(spacing: spacing) {
            ForEach(board.rows.indices, id: \.self) { row in
                shelfGroup(
                    row: row,
                    groupStart: ShelfSortRules.slotsPerShelf,
                    horizontalSpacing: horizontalSpacing
                )
                .frame(height: shelfHeight)
            }
        }
    }

    @ViewBuilder
    private func shelfGroup(
        row: Int,
        groupStart: Int,
        horizontalSpacing: CGFloat
    ) -> some View {
        let slots = board.rows[row]
        let groupEnd = min(groupStart + ShelfSortRules.slotsPerShelf, slots.count)
        let columns = Array(groupStart..<groupEnd)

        if usesSingleSlotCubbies(row: row, groupStart: groupStart) {
            let visibleColumns = Array(columns.prefix(2))
            HStack(spacing: horizontalSpacing) {
                ForEach(visibleColumns, id: \.self) { column in
                    let position = ShelfSortSlotPosition(row: row, column: column)
                    ZStack {
                        ShelfSortShelfGroupFrame(style: .cubbies)
                        slotContent(slots[column], position, itemSize)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.horizontal, 2)
                            .padding(.top, 5)
                            .padding(.bottom, 3)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        } else {
            ZStack {
                ShelfSortShelfGroupFrame(style: style(for: row, column: groupStart))

                HStack(spacing: 0) {
                    ForEach(columns, id: \.self) { column in
                        let position = ShelfSortSlotPosition(row: row, column: column)
                        slotContent(slots[column], position, itemSize)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(.horizontal, 3)
                .padding(.top, 5)
                .padding(.bottom, 3)
            }
        }
    }

    private func usesSingleSlotCubbies(row: Int, groupStart: Int) -> Bool {
        (groupStart == 0 || groupStart == ShelfSortRules.slotsPerShelf * 2)
            && style(for: row, column: groupStart) == .cubbies
    }

    private func style(for row: Int, column: Int) -> ShelfSortShelfStyle {
        let position = ShelfSortSlotPosition(row: row, column: column)
        return layouts.first(where: { $0.contains(position) })?.style ?? defaultStyle(for: row)
    }

    private func defaultStyle(for row: Int) -> ShelfSortShelfStyle {
        switch row {
        case 0, 1: return .compartment
        case 2: return .displayLedge
        default: return .cubbies
        }
    }

    private func rowWeight(_ style: ShelfSortShelfStyle) -> CGFloat {
        switch style {
        case .compartment, .arched: return 1
        case .displayLedge, .floating: return 0.7
        case .cubbies, .marketCrate: return 1.08
        }
    }

}

private struct ShelfSortCabinetBody: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [ShelfSortWoodPalette.light, ShelfSortWoodPalette.medium],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(ShelfSortWoodPalette.highlight.opacity(0.7), lineWidth: 3)
            }
            .overlay {
                Canvas { context, size in
                    for index in 1...7 {
                        let x = size.width * CGFloat(index) / 8
                        var grain = Path()
                        grain.move(to: CGPoint(x: x, y: 18))
                        grain.addCurve(
                            to: CGPoint(x: x + 3, y: size.height - 18),
                            control1: CGPoint(x: x - 5, y: size.height * 0.35),
                            control2: CGPoint(x: x + 7, y: size.height * 0.68)
                        )
                        context.stroke(grain, with: .color(ShelfSortWoodPalette.dark.opacity(0.08)), lineWidth: 1)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .shadow(color: .black.opacity(0.45), radius: 0, y: 10)
    }
}

private struct ShelfSortShelfCeilingShape: Shape {
    let depth: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - depth, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + depth, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct ShelfSortShelfSideWallShape: Shape {
    let depth: CGFloat
    let leading: Bool

    func path(in rect: CGRect) -> Path {
        Path { path in
            if leading {
                path.move(to: rect.origin)
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + depth))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            } else {
                path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + depth))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - depth))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            }
            path.closeSubpath()
        }
    }
}

private struct ShelfSortShelfGroupFrame: View {
    let style: ShelfSortShelfStyle

    var body: some View {
        GeometryReader { proxy in
            let depth = min(max(proxy.size.width * 0.055, 7), 13)
            let lipHeight = min(max(proxy.size.height * 0.14, 10), 18)
            let cornerRadius: CGFloat = style == .cubbies || style == .marketCrate ? 8 : 10

            ZStack {
                cavity(cornerRadius: cornerRadius)

                if style != .floating {
                    ShelfSortShelfCeilingShape(depth: depth)
                        .fill(
                            LinearGradient(
                                colors: [ShelfSortWoodPalette.medium, ShelfSortWoodPalette.dark],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: style == .arched ? depth * 1.45 : depth)
                        .frame(maxHeight: .infinity, alignment: .top)
                }

                if style != .floating {
                    HStack(spacing: 0) {
                        ShelfSortShelfSideWallShape(depth: depth, leading: true)
                            .fill(
                                LinearGradient(
                                    colors: [ShelfSortWoodPalette.medium, ShelfSortWoodPalette.dark],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: depth)
                        Spacer(minLength: 0)
                        ShelfSortShelfSideWallShape(depth: depth, leading: false)
                            .fill(
                                LinearGradient(
                                    colors: [ShelfSortWoodPalette.dark, ShelfSortWoodPalette.medium],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: depth)
                    }
                }

                if style == .arched {
                    archTrim(lineWidth: max(depth * 0.55, 4))
                        .padding(.horizontal, depth * 0.4)
                        .padding(.top, depth * 0.35)
                }

                if style == .marketCrate {
                    crateSlats
                        .padding(.horizontal, depth * 0.7)
                        .padding(.vertical, depth * 0.65)
                }

                frontLip(height: style == .floating ? lipHeight * 0.72 : lipHeight)
                    .frame(height: style == .floating ? lipHeight * 0.72 : lipHeight)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        ShelfSortWoodPalette.dark.opacity(style == .floating ? 0.35 : 0.88),
                        lineWidth: style == .floating ? 1 : 2
                    )
            }
            .shadow(color: .black.opacity(0.38), radius: style == .floating ? 3 : 5, y: 4)
        }
    }

    private func cavity(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        ShelfSortWoodPalette.cavityTop.opacity(style == .floating ? 0.58 : 0.92),
                        ShelfSortWoodPalette.cavityBottom.opacity(style == .floating ? 0.72 : 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
    }

    private func archTrim(lineWidth: CGFloat) -> some View {
        Capsule(style: .continuous)
            .trim(from: 0, to: 0.5)
            .stroke(
                LinearGradient(
                    colors: [ShelfSortWoodPalette.highlight, ShelfSortWoodPalette.medium],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .rotationEffect(.degrees(180))
    }

    private var crateSlats: some View {
        VStack(spacing: 5) {
            Spacer(minLength: 0)
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [ShelfSortWoodPalette.light, ShelfSortWoodPalette.medium],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 7)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(ShelfSortWoodPalette.dark.opacity(0.7), lineWidth: 1)
                    }
            }
        }
    }

    private func frontLip(height: CGFloat) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            ShelfSortWoodPalette.light,
                            ShelfSortWoodPalette.medium,
                            ShelfSortWoodPalette.dark,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Capsule()
                .fill(ShelfSortWoodPalette.highlight.opacity(0.9))
                .frame(height: 2)
                .padding(.horizontal, 5)
                .padding(.top, 2)
        }
        .shadow(color: .black.opacity(0.5), radius: 0, y: 4)
    }
}
