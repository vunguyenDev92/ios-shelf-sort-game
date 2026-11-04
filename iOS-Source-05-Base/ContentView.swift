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
    private let progressionRepository: (any ShelfSortProgressionRepository)?
    private let dailyChallengeProvider: (any ShelfSortDailyChallengeProviding)?
    private let analytics: any AnalyticsTracking

    init(boardProvider: (any ShelfSortBoardProviding)? = nil) {
        if let boardProvider {
            self.boardProvider = boardProvider
            self.progressionRepository = nil
            self.dailyChallengeProvider = nil
            self.analytics = NoOpAnalyticsTracker()
        } else if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            self.boardProvider = UITestShelfSortBoardProvider()
            self.progressionRepository = nil
            self.dailyChallengeProvider = nil
            self.analytics = NoOpAnalyticsTracker()
        } else {
            do {
                let dependencies = try AppDependencies.live()
                self.boardProvider = dependencies.shelfSortBoardProvider
                self.progressionRepository = dependencies.shelfSortProgressionRepository
                self.dailyChallengeProvider = dependencies.shelfSortDailyChallengeProvider
                self.analytics = dependencies.analytics
            } catch {
                self.boardProvider = UnavailableShelfSortBoardProvider(error: error)
                self.progressionRepository = nil
                self.dailyChallengeProvider = nil
                self.analytics = NoOpAnalyticsTracker()
            }
        }
    }

    var body: some View {
        ShelfSortGameView(
            boardProvider: boardProvider,
            progressionRepository: progressionRepository,
            dailyChallengeProvider: dailyChallengeProvider,
            analytics: analytics
        )
    }
}

#Preview {
    ContentView()
}
