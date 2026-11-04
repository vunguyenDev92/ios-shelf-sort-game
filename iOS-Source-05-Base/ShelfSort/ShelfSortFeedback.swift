import AudioToolbox
import Combine
import Foundation
import UIKit

enum ShelfSortFeedbackEvent {
    case pickup
    case validTarget
    case move
    case invalidMove
    case match
    case combo
    case unlock
    case victory
    case timeExpired
    case hint
}

struct ShelfSortFeedbackSettings: Codable, Equatable {
    var soundEnabled: Bool = true
    var musicEnabled: Bool = true
    var hapticsEnabled: Bool = true
}

@MainActor
final class ShelfSortFeedbackController: ObservableObject {
    @Published private(set) var settings: ShelfSortFeedbackSettings

    private enum Key {
        static let settings = "shelfSort.feedbackSettings"
    }

    private let defaults: UserDefaults
    private let impact = UIImpactFeedbackGenerator(style: .medium)
    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Key.settings),
           let stored = try? PropertyListDecoder().decode(ShelfSortFeedbackSettings.self, from: data) {
            settings = stored
        } else {
            settings = ShelfSortFeedbackSettings()
        }
    }

    func toggleSound() {
        settings.soundEnabled.toggle()
        persist()
        if settings.soundEnabled {
            AudioServicesPlaySystemSound(soundID(for: .validTarget))
        }
    }

    func toggleMusic() {
        settings.musicEnabled.toggle()
        persist()
    }

    func toggleHaptics() {
        settings.hapticsEnabled.toggle()
        persist()
        if settings.hapticsEnabled { selection.selectionChanged() }
    }

    func play(_ event: ShelfSortFeedbackEvent) {
        if settings.soundEnabled {
            AudioServicesPlaySystemSound(soundID(for: event))
        }
        guard settings.hapticsEnabled else { return }
        switch event {
        case .pickup, .validTarget, .hint:
            selection.selectionChanged()
        case .move:
            impact.impactOccurred(intensity: 0.6)
        case .invalidMove, .timeExpired:
            notification.notificationOccurred(.error)
        case .match, .unlock:
            notification.notificationOccurred(.success)
        case .combo:
            impact.impactOccurred(intensity: 1)
        case .victory:
            notification.notificationOccurred(.success)
        }
    }

    private func soundID(for event: ShelfSortFeedbackEvent) -> SystemSoundID {
        switch event {
        case .pickup, .validTarget: return 1104
        case .move: return 1105
        case .invalidMove, .timeExpired: return 1053
        case .match, .unlock: return 1114
        case .combo: return 1111
        case .victory: return 1025
        case .hint: return 1103
        }
    }

    private func persist() {
        guard let data = try? PropertyListEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Key.settings)
    }
}
