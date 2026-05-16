import SwiftUI
import UIKit

enum AppMode: Int, CaseIterable, Identifiable {
    case whiteIsland = 0
    case red
    case yellow
    case green
    case blue
    case magenta
    case cyan
    case orange
    case purple

    var id: Int { rawValue }

    var color: Color {
        switch self {
        case .whiteIsland: return .white
        case .red: return Color(red: 1.0, green: 0.1, blue: 0.1)
        case .yellow: return Color(red: 1.0, green: 1.0, blue: 0.0)
        case .green: return Color(red: 0.1, green: 1.0, blue: 0.1)
        case .blue: return Color(red: 0.1, green: 0.5, blue: 1.0)
        case .magenta: return Color(red: 1.0, green: 0.15, blue: 0.85)
        case .cyan: return Color(red: 0.0, green: 0.95, blue: 1.0)
        case .orange: return Color(red: 1.0, green: 0.45, blue: 0.0)
        case .purple: return Color(red: 0.72, green: 0.2, blue: 1.0)
        }
    }

    var iconName: String {
        switch self {
        case .whiteIsland: return "house.and.flag.fill"
        case .red: return "figure.walk"
        case .yellow: return "bicycle"
        case .green: return "car.fill"
        case .blue: return "airplane"
        case .magenta: return "train.side.front.car"
        case .cyan: return "sailboat.fill"
        case .orange: return "bus.fill"
        case .purple: return "bolt.car.fill"
        }
    }

    var displayName: String {
        switch self {
        case .whiteIsland: return "Island"
        case .red: return "Walk"
        case .yellow: return "Cycle"
        case .green: return "Drive"
        case .blue: return "Fly"
        case .magenta: return "Rail"
        case .cyan: return "Sail"
        case .orange: return "Transit"
        case .purple: return "Boost"
        }
    }
}

final class DialNavigationModel: ObservableObject {
    @Published var currentMode: AppMode = .whiteIsland
    @Published var isExpanded: Bool = false

    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let landingGenerator = UIImpactFeedbackGenerator(style: .medium)

    init() {
        selectionGenerator.prepare()
        landingGenerator.prepare()
    }

    func mode(stepping mode: AppMode, by steps: Int) -> AppMode {
        let modes = AppMode.allCases
        let count = modes.count
        let wrapped = ((mode.rawValue + steps) % count + count) % count
        return AppMode(rawValue: wrapped) ?? .whiteIsland
    }

    func previewTick() {
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    func commit(_ mode: AppMode) {
        guard mode != currentMode else { return }
        currentMode = mode
        landingGenerator.impactOccurred(intensity: 0.85)
        landingGenerator.prepare()
    }

    func expand() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            isExpanded = true
        }
    }

    func collapse() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            isExpanded = false
        }
    }

    func toggleExpanded() {
        isExpanded ? collapse() : expand()
    }
}
