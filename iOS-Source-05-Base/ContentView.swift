//
//  ContentView.swift
//  iOS-Source-05-Base
//
//  Created by Nguyễn Anh Vũ - Android on 29/9/26.
//

import BaseCore
import SwiftUI

struct ContentView: View {
    private let boardProvider: any ShelfSortBoardProviding

    init(boardProvider: (any ShelfSortBoardProviding)? = nil) {
        if let boardProvider {
            self.boardProvider = boardProvider
        } else if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            self.boardProvider = UITestShelfSortBoardProvider()
        } else {
            do {
                self.boardProvider = try AppDependencies.live().shelfSortBoardProvider
            } catch {
                self.boardProvider = UnavailableShelfSortBoardProvider(error: error)
            }
        }
    }

    var body: some View {
        ShelfSortGameView(boardProvider: boardProvider)
    }
}

#Preview {
    ContentView()
}
