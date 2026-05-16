import SwiftUI

enum AppPage: Int, CaseIterable, Identifiable {
    case mood
    case binder
    case projects
    case schedule
    case study
    case archive
    case tools
    case settings

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .mood: return "Mood"
        case .binder: return "Binder"
        case .projects: return "Projects"
        case .schedule: return "Schedule"
        case .study: return "Study"
        case .archive: return "Archive"
        case .tools: return "Tools"
        case .settings: return "Settings"
        }
    }

    var iconName: String {
        switch self {
        case .mood: return "heart.fill"
        case .binder: return "folder.fill"
        case .projects: return "hammer.fill"
        case .schedule: return "calendar"
        case .study: return "book.fill"
        case .archive: return "archivebox.fill"
        case .tools: return "wrench.and.screwdriver.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var palette: ReceptaclePagePalette {
        switch self {
        case .settings:
            return ReceptaclePagePalette(
                background: Color(hex: "#FFFFFF"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#B477DB"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .mood:
            return ReceptaclePagePalette(
                background: Color(hex: "#E692CE"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#6D8FB7"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .projects:
            return ReceptaclePagePalette(
                background: Color(hex: "#F9FA6B"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#B477DB"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .tools:
            return ReceptaclePagePalette(
                background: Color(hex: "#6D8FB7"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#F9FA6B"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .study:
            return ReceptaclePagePalette(
                background: Color(hex: "#D8A3A6"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#9FE3B0"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .binder:
            return ReceptaclePagePalette(
                background: Color(hex: "#9FE3B0"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#B477DB"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .schedule:
            return ReceptaclePagePalette(
                background: Color(hex: "#F06960"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#F9FA6B"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        case .archive:
            return ReceptaclePagePalette(
                background: Color(hex: "#B477DB"),
                primaryInk: Color(hex: "#111111"),
                accent: Color(hex: "#9FE3B0"),
                surface: .white,
                mutedInk: Color(hex: "#111111").opacity(0.6)
            )
        }
    }

    var accentColor: Color {
        palette.accent
    }

    var description: String {
        switch self {
        case .mood:
            return "Track mood entries, symptoms, emotional patterns, energy, stress, and personal history."
        case .binder:
            return "Store important notes, documents, IDs, addresses, references, contacts, and life records."
        case .projects:
            return "Manage long-term creative, personal, and professional projects with notes, updates, and expansion over time."
        case .schedule:
            return "Create appointments, deadlines, reminders, errands, and time-sensitive commitments."
        case .study:
            return "Create study cards, review material, learning notes, and reinforcement loops."
        case .archive:
            return "Preserve completed, inactive, historical, and no-longer-active material without losing it."
        case .tools:
            return "Use small utilities like clickers, checklists, templates, counters, and helper systems."
        case .settings:
            return "Configure appearance, accessibility, data behavior, backup/export, and app preferences."
        }
    }
}

struct CaptureDraft: Hashable {
    var title: String = ""
    var priority: Bool = false
    var pinned: Bool = false
    var followUp: Bool = false
}

enum CreationRoute: Int, CaseIterable, Identifiable {
    case moodEntry
    case binderItem
    case project
    case appointment
    case studyCard
    case clicker
    case checklist

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .moodEntry: return "New Mood Entry"
        case .binderItem: return "New Binder Item"
        case .project: return "New Project"
        case .appointment: return "New Appointment"
        case .studyCard: return "New Study Card"
        case .clicker: return "New Clicker"
        case .checklist: return "New Checklist"
        }
    }

    var parentPage: AppPage {
        switch self {
        case .moodEntry: return .mood
        case .binderItem: return .binder
        case .project: return .projects
        case .appointment: return .schedule
        case .studyCard: return .study
        case .clicker, .checklist: return .tools
        }
    }

    var iconName: String {
        switch self {
        case .moodEntry: return "heart.fill"
        case .binderItem: return "folder.fill"
        case .project: return "hammer.fill"
        case .appointment: return "calendar.badge.plus"
        case .studyCard: return "book.fill"
        case .clicker: return "plus.forwardslash.minus"
        case .checklist: return "checklist"
        }
    }

    var description: String {
        switch self {
        case .moodEntry: return "Start a new mood record in the Mood system."
        case .binderItem: return "Create a binder record for durable life information."
        case .project: return "Start a project context with notes and updates."
        case .appointment: return "Create a time-bound scheduling item."
        case .studyCard: return "Create a study card or review object."
        case .clicker: return "Create a small counter or click-based utility."
        case .checklist: return "Create a checklist or quick task list."
        }
    }
}

struct ActiveEditorRoute: Identifiable, Hashable {
    var id = UUID()
    var route: CreationRoute
    var draft: CaptureDraft
}

enum AppShellMetrics {
    static let dashboardHorizontalPadding: CGFloat = 14
    static let dashboardTopPadding: CGFloat = 10
    static let dashboardBottomPadding: CGFloat = 10
    static let dashboardSpacing: CGFloat = 12
    static let dashboardCornerRadius: CGFloat = 28
    static let dashboardHeight: CGFloat = 188
    static let collapsedDialDiameter: CGFloat = 88
    static let collapsedDialIconSize: CGFloat = 32
    static let expandedDialDiameter: CGFloat = 372
    static let expandedDialRingHoleRatio: CGFloat = 0.46
    static let dialClearance: CGFloat = 196
    static let collapsedDialBadgeDiameter: CGFloat = 56
    static let collapsedDialBadgeIconSize: CGFloat = 23
    static let collapsedDialReservedWidth: CGFloat = collapsedDialDiameter + 28
    static let collapsedDialReservedHeight: CGFloat = collapsedDialDiameter + 28
    static let dialReservedWidth: CGFloat = collapsedDialReservedWidth
    static let dialReservedHeight: CGFloat = collapsedDialReservedHeight
    static let bottomChromeHeight: CGFloat = 230
    static let deckTopPadding: CGFloat = 28
    static let deckSidePadding: CGFloat = 28
    static let deckControlSpacing: CGFloat = 14
    static let deckSubmitButtonSize: CGFloat = 64
    static let deckInputHeight: CGFloat = 126
    static let deckInputCornerRadius: CGFloat = 28
    static let deckTrailingDialClearance: CGFloat = 170
    static let contentPadding: CGFloat = 18
    static let panelCornerRadius: CGFloat = 30
    static let bottomBandFraction: CGFloat = 0.2
}
