import BaseCore
import SwiftUI

struct ShelfSortItemPresentation {
    let assetName: String
    let symbolName: String
    let title: String
    let color: Color
    let usesDarkForeground: Bool

    static func forItem(_ item: ShelfSortItemType) -> ShelfSortItemPresentation {
        switch item {
        case .apple:
            return .init(assetName: "ShelfSortApple", symbolName: "apple.logo", title: "Apple", color: .red, usesDarkForeground: false)
        case .milk:
            return .init(assetName: "ShelfSortMilk", symbolName: "carton", title: "Milk", color: .blue, usesDarkForeground: false)
        case .bread:
            return .init(assetName: "ShelfSortBread", symbolName: "birthday.cake", title: "Bread", color: .orange, usesDarkForeground: false)
        case .cheese:
            return .init(assetName: "ShelfSortCheese", symbolName: "square.fill", title: "Cheese", color: .yellow, usesDarkForeground: true)
        case .fish:
            return .init(assetName: "ShelfSortFish", symbolName: "fish", title: "Fish", color: .teal, usesDarkForeground: false)
        case .carrot:
            return .init(assetName: "ShelfSortCarrot", symbolName: "carrot", title: "Carrot", color: .orange, usesDarkForeground: false)
        case .egg:
            return .init(assetName: "ShelfSortEgg", symbolName: "oval.fill", title: "Egg", color: .white, usesDarkForeground: true)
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
            Image(presentation.assetName)
                .resizable()
                .scaledToFit()
                .shadow(color: .black.opacity(0.2), radius: 3, y: 3)
        }
        .frame(width: size, height: size)
        .opacity(opacity)
        .scaleEffect(scale)
        .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
        .accessibilityHidden(true)
    }
}
