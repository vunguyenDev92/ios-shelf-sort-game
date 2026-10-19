import BaseCore
import SwiftUI

struct ShelfSortItemPresentation {
    let symbolName: String
    let title: String
    let color: Color
    let usesDarkForeground: Bool

    static func forItem(_ item: ShelfSortItemType) -> ShelfSortItemPresentation {
        switch item {
        case .apple:
            return .init(symbolName: "apple.logo", title: "Apple", color: .red, usesDarkForeground: false)
        case .milk:
            return .init(symbolName: "carton", title: "Milk", color: .blue, usesDarkForeground: false)
        case .bread:
            return .init(symbolName: "birthday.cake", title: "Bread", color: .orange, usesDarkForeground: false)
        case .cheese:
            return .init(symbolName: "square.fill", title: "Cheese", color: .yellow, usesDarkForeground: true)
        case .fish:
            return .init(symbolName: "fish", title: "Fish", color: .teal, usesDarkForeground: false)
        case .carrot:
            return .init(symbolName: "carrot", title: "Carrot", color: .orange, usesDarkForeground: false)
        case .egg:
            return .init(symbolName: "oval.fill", title: "Egg", color: .white, usesDarkForeground: true)
        }
    }
}

struct ShelfSortItemView: View {
    let item: ShelfSortItemType
    let size: CGFloat
    let opacity: Double
    let scale: CGFloat

    var body: some View {
        let presentation = ShelfSortItemPresentation.forItem(item)
        ZStack {
            Circle()
                .fill(presentation.color.gradient)
                .overlay(Circle().stroke(.white.opacity(0.45), lineWidth: 1))
            Image(systemName: presentation.symbolName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(presentation.usesDarkForeground ? .black.opacity(0.65) : .white)
        }
        .frame(width: size, height: size)
        .opacity(opacity)
        .scaleEffect(scale)
        .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
        .accessibilityHidden(true)
    }
}
