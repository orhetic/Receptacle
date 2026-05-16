import Foundation
import SwiftUI

enum ReceptacleOverlayTheme: String, Codable, CaseIterable, Identifiable {
    case standard
    case sketch

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return "Standard"
        case .sketch: return "Sketch"
        }
    }
}

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case appleBasic
    case appleUltra
    case neon
    case chroma
    case pastel
    case bee
    case yellowRainbow
    case scatteredPastel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appleBasic: return "Apple Basic"
        case .appleUltra: return "Apple Ultra"
        case .neon: return "Neon"
        case .chroma: return "Chroma"
        case .pastel: return "Pastel"
        case .bee: return "Bee"
        case .yellowRainbow: return "Yellow/Rainbow"
        case .scatteredPastel: return "Scattered Pastel"
        }
    }
}

struct ReceptaclePagePalette {
    let background: Color
    let primaryInk: Color
    let accent: Color
    let surface: Color
    let mutedInk: Color

    static let neutral = ReceptaclePagePalette(
        background: .white,
        primaryInk: Color(hex: "#111111"),
        accent: Color(hex: "#B477DB"),
        surface: .white,
        mutedInk: Color(hex: "#111111").opacity(0.6)
    )
}

struct ReceptacleOverlayTokens {
    let cardFill: Color
    let cardStroke: Color
    let primaryStroke: Color
    let secondaryStroke: Color
    let shadowOpacity: Double
    let shadowRadius: CGFloat
    let shadowYOffset: CGFloat
    let cornerRadius: CGFloat
    let controlCornerRadius: CGFloat
    let strokeWidth: CGFloat
    let usesHatching: Bool
    let usesSketchDecoration: Bool

    static func tokens(for theme: ReceptacleOverlayTheme, pagePalette: ReceptaclePagePalette) -> ReceptacleOverlayTokens {
        switch theme {
        case .standard:
            return ReceptacleOverlayTokens(
                cardFill: .white,
                cardStroke: Color.black.opacity(0.15),
                primaryStroke: Color(hex: "#111111"),
                secondaryStroke: Color(hex: "#111111").opacity(0.4),
                shadowOpacity: 0.12,
                shadowRadius: 8,
                shadowYOffset: 4,
                cornerRadius: 18,
                controlCornerRadius: 12,
                strokeWidth: 1,
                usesHatching: false,
                usesSketchDecoration: false
            )
        case .sketch:
            return ReceptacleOverlayTokens(
                cardFill: .white.opacity(0.9),
                cardStroke: Color(hex: "#111111"),
                primaryStroke: Color(hex: "#111111"),
                secondaryStroke: Color(hex: "#111111").opacity(0.6),
                shadowOpacity: 0,
                shadowRadius: 0,
                shadowYOffset: 0,
                cornerRadius: 12,
                controlCornerRadius: 8,
                strokeWidth: 1.5,
                usesHatching: true,
                usesSketchDecoration: true
            )
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

enum AppAppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

enum CommandCenterIcon: String, Codable, CaseIterable, Identifiable {
    case note = "note.text"
    case proof = "doc.text.magnifyingglass"
    case person = "person.crop.circle"
    case deadline = "calendar.badge.exclamationmark"
    case followUp = "arrow.uturn.forward"
    case linkSource = "arrow.up.right.circle"
    case outgoingLink = "arrow.right.circle"
    case incomingLink = "arrow.left.circle"
    case pin = "pin.fill"
    case urgent = "exclamationmark.triangle.fill"
    case attachment = "paperclip"
    case export = "square.and.arrow.up"
    case archive = "archivebox"
    case graph = "point.3.connected.trianglepath.dotted"
    case emergency = "cross.case.fill"
    case carBattery = "bolt.car"
    case mood = "gauge.with.dots.needle.bottom.50percent"
    case application = "building.columns"
    case appointment = "calendar"
    case dailyLog = "calendar.day.timeline.left"
    case task = "checkmark.square"
    case noun = "cube.box"
    case nounType = "square.stack.3d.up"
    case report = "doc.text.image"
    case webLink = "link.circle"
    case tag = "number"
    case reminder = "bell.badge"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .note: return "Note"
        case .proof: return "Proof"
        case .person: return "Person"
        case .deadline: return "Deadline"
        case .followUp: return "Follow-up"
        case .linkSource: return "Source link"
        case .outgoingLink: return "Outgoing"
        case .incomingLink: return "Incoming"
        case .pin: return "Pin"
        case .urgent: return "Urgent"
        case .attachment: return "Attachment"
        case .export: return "Export"
        case .archive: return "Archive"
        case .graph: return "Graph"
        case .emergency: return "Emergency"
        case .carBattery: return "Car / battery"
        case .mood: return "Mood"
        case .application: return "Application"
        case .appointment: return "Appointment"
        case .dailyLog: return "Daily log"
        case .task: return "Task"
        case .noun: return "Thing"
        case .nounType: return "Thing type"
        case .report: return "Report"
        case .webLink: return "Web link"
        case .tag: return "Tag"
        case .reminder: return "Reminder"
        }
    }
}

enum EntityKind: String, Codable, CaseIterable, Identifiable {
    case note
    case document
    case contact
    case benefitApplication
    case appointment
    case dailyLog
    case moodEntry
    case task
    case noun
    case nounType
    case report
    case webLink

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .note: return "Card"
        case .document: return "Document"
        case .contact: return "Contact"
        case .benefitApplication: return "Benefit Application"
        case .appointment: return "Appointment"
        case .dailyLog: return "Daily Log"
        case .moodEntry: return "Mood Entry"
        case .task: return "Task"
        case .noun: return "Thing"
        case .nounType: return "Thing Type"
        case .report: return "Report"
        case .webLink: return "Web Link"
        }
    }

    var pluralName: String {
        switch self {
        case .note: return "Cards"
        case .document: return "Documents"
        case .contact: return "Contacts"
        case .benefitApplication: return "Applications"
        case .appointment: return "Appointments"
        case .dailyLog: return "Daily Logs"
        case .moodEntry: return "Mood Entries"
        case .task: return "Tasks"
        case .noun: return "Things"
        case .nounType: return "Thing Types"
        case .report: return "Reports"
        case .webLink: return "Web Links"
        }
    }

    var defaultSystemImageName: String {
        switch self {
        case .note: return CommandCenterIcon.note.rawValue
        case .document: return CommandCenterIcon.proof.rawValue
        case .contact: return CommandCenterIcon.person.rawValue
        case .benefitApplication: return CommandCenterIcon.application.rawValue
        case .appointment: return CommandCenterIcon.appointment.rawValue
        case .dailyLog: return CommandCenterIcon.dailyLog.rawValue
        case .moodEntry: return CommandCenterIcon.mood.rawValue
        case .task: return CommandCenterIcon.task.rawValue
        case .noun: return CommandCenterIcon.noun.rawValue
        case .nounType: return CommandCenterIcon.nounType.rawValue
        case .report: return CommandCenterIcon.report.rawValue
        case .webLink: return CommandCenterIcon.webLink.rawValue
        }
    }

    var tintColor: Color {
        switch self {
        case .note: return .blue
        case .document: return .indigo
        case .contact: return .teal
        case .benefitApplication: return .orange
        case .appointment: return .green
        case .dailyLog: return .purple
        case .moodEntry: return .pink
        case .task: return .red
        case .noun: return .cyan
        case .nounType: return .mint
        case .report: return .brown
        case .webLink: return .blue
        }
    }
}

struct EntityReference: Codable, Hashable, Identifiable {
    var kind: EntityKind
    var itemID: UUID

    var id: String { stableID }
    var stableID: String { "\(kind.rawValue):\(itemID.uuidString)" }
}

enum LinkRelationship: String, Codable, CaseIterable, Identifiable {
    case related = "Related"
    case source = "Source"
    case proof = "Proof"
    case contact = "Contact"
    case followUp = "Follow-up"
    case deadline = "Deadline"
    case sameEvent = "Same event"
    case supports = "Supports"
    case contradicts = "Contradicts"
    case elaborates = "Elaborates"
    case parent = "Parent"
    case child = "Child"
    case sequence = "Sequence"

    var id: String { rawValue }
}

struct RecordLink: Identifiable, Hashable, Codable {
    var id: UUID
    var source: EntityReference
    var target: EntityReference
    var relationship: LinkRelationship
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        source: EntityReference,
        target: EntityReference,
        relationship: LinkRelationship = .related,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.source = source
        self.target = target
        self.relationship = relationship
        self.note = note
        self.createdAt = createdAt
    }
}

enum TitleTextStyle: String, Codable, CaseIterable, Identifiable {
    case normal
    case bold
    case italic
    case boldItalic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .normal: return "Normal"
        case .bold: return "Bold"
        case .italic: return "Italic"
        case .boldItalic: return "Bold Italic"
        }
    }
}

enum RowDensity: String, Codable, CaseIterable, Identifiable {
    case normal
    case compact

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .normal: return "Normal"
        case .compact: return "Compact"
        }
    }
}

enum ItemAccentColor: String, Codable, CaseIterable, Identifiable {
    case none
    case blue
    case green
    case orange
    case red
    case purple

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "None"
        case .blue: return "Blue"
        case .green: return "Green"
        case .orange: return "Orange"
        case .red: return "Red"
        case .purple: return "Purple"
        }
    }
}

struct ItemDisplayStyle: Identifiable, Hashable, Codable {
    var entity: EntityReference
    var titleStyle: TitleTextStyle
    var accentColor: ItemAccentColor
    var rowDensity: RowDensity
    var systemImageName: String
    var isPinnedToBinderHome: Bool
    var isPinnedInSection: Bool
    var fancyBackgroundAttachmentID: UUID?
    var fancyGradientStart: ColorComponents
    var fancyGradientEnd: ColorComponents
    var usesFancyGradient: Bool
    var updatedAt: Date

    var id: String { entity.stableID }

    enum CodingKeys: String, CodingKey {
        case entity
        case titleStyle
        case accentColor
        case rowDensity
        case systemImageName
        case isPinnedToBinderHome
        case isPinnedInSection
        case fancyBackgroundAttachmentID
        case fancyGradientStart
        case fancyGradientEnd
        case usesFancyGradient
        case updatedAt
    }

    static func `default`(for entity: EntityReference) -> ItemDisplayStyle {
        ItemDisplayStyle(
            entity: entity,
            titleStyle: .normal,
            accentColor: .none,
            rowDensity: .normal,
            systemImageName: "",
            isPinnedToBinderHome: false,
            isPinnedInSection: false,
            fancyBackgroundAttachmentID: nil,
            fancyGradientStart: .defaultStart,
            fancyGradientEnd: .defaultEnd,
            usesFancyGradient: true,
            updatedAt: Date()
        )
    }

    init(
        entity: EntityReference,
        titleStyle: TitleTextStyle,
        accentColor: ItemAccentColor,
        rowDensity: RowDensity,
        systemImageName: String = "",
        isPinnedToBinderHome: Bool = false,
        isPinnedInSection: Bool = false,
        fancyBackgroundAttachmentID: UUID? = nil,
        fancyGradientStart: ColorComponents = .defaultStart,
        fancyGradientEnd: ColorComponents = .defaultEnd,
        usesFancyGradient: Bool = true,
        updatedAt: Date
    ) {
        self.entity = entity
        self.titleStyle = titleStyle
        self.accentColor = accentColor
        self.rowDensity = rowDensity
        self.systemImageName = systemImageName
        self.isPinnedToBinderHome = isPinnedToBinderHome
        self.isPinnedInSection = isPinnedInSection
        self.fancyBackgroundAttachmentID = fancyBackgroundAttachmentID
        self.fancyGradientStart = fancyGradientStart
        self.fancyGradientEnd = fancyGradientEnd
        self.usesFancyGradient = usesFancyGradient
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entity = try container.decode(EntityReference.self, forKey: .entity)
        titleStyle = try container.decode(TitleTextStyle.self, forKey: .titleStyle)
        accentColor = try container.decode(ItemAccentColor.self, forKey: .accentColor)
        rowDensity = try container.decode(RowDensity.self, forKey: .rowDensity)
        systemImageName = try container.decodeIfPresent(String.self, forKey: .systemImageName) ?? ""
        isPinnedToBinderHome = try container.decodeIfPresent(Bool.self, forKey: .isPinnedToBinderHome) ?? false
        isPinnedInSection = try container.decodeIfPresent(Bool.self, forKey: .isPinnedInSection) ?? false
        fancyBackgroundAttachmentID = try container.decodeIfPresent(UUID.self, forKey: .fancyBackgroundAttachmentID)
        fancyGradientStart = try container.decodeIfPresent(ColorComponents.self, forKey: .fancyGradientStart) ?? .defaultStart
        fancyGradientEnd = try container.decodeIfPresent(ColorComponents.self, forKey: .fancyGradientEnd) ?? .defaultEnd
        usesFancyGradient = try container.decodeIfPresent(Bool.self, forKey: .usesFancyGradient) ?? true
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }
}

struct EntitySummary: Identifiable, Hashable {
    var reference: EntityReference
    var title: String
    var subtitle: String
    var detail: String
    var isArchived: Bool
    var date: Date?
    var status: String
    var systemImageName: String

    var id: String { reference.stableID }

    init(
        reference: EntityReference,
        title: String,
        subtitle: String,
        detail: String,
        isArchived: Bool,
        date: Date? = nil,
        status: String = "",
        systemImageName: String = ""
    ) {
        self.reference = reference
        self.title = title
        self.subtitle = subtitle
        self.detail = detail
        self.isArchived = isArchived
        self.date = date
        self.status = status
        self.systemImageName = systemImageName
    }
}

struct ColorComponents: Hashable, Codable {
    var red: Double
    var green: Double
    var blue: Double

    static let defaultStart = ColorComponents(red: 0.20, green: 0.48, blue: 0.95)
    static let defaultEnd = ColorComponents(red: 0.62, green: 0.34, blue: 0.84)
}

enum EntityDateLabel: String, Codable, CaseIterable, Identifiable {
    case created
    case updated
    case appointment
    case deadline
    case expiration
    case submitted
    case followUp
    case logDate
    case moodDate

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .created: return "Created"
        case .updated: return "Updated"
        case .appointment: return "Appointment"
        case .deadline: return "Deadline"
        case .expiration: return "Expiration"
        case .submitted: return "Submitted"
        case .followUp: return "Follow-up"
        case .logDate: return "Log date"
        case .moodDate: return "Mood date"
        }
    }
}

struct EntityDateSignal: Identifiable, Hashable, Codable {
    var id: UUID
    var entity: EntityReference
    var date: Date
    var label: EntityDateLabel
    var isCompleted: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        entity: EntityReference,
        date: Date,
        label: EntityDateLabel,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.entity = entity
        self.date = date
        self.label = label
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

enum DocumentCategory: String, Codable, CaseIterable, Identifiable {
    case identity
    case benefits
    case medical
    case housing
    case vehicle
    case legal
    case financial
    case receipt
    case letter
    case court
    case insurance
    case proof
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .identity: return "Identity"
        case .benefits: return "Benefits"
        case .medical: return "Medical"
        case .housing: return "Housing"
        case .vehicle: return "Vehicle"
        case .legal: return "Legal"
        case .financial: return "Financial"
        case .receipt: return "Receipt"
        case .letter: return "Letter"
        case .court: return "Court"
        case .insurance: return "Insurance"
        case .proof: return "Proof"
        case .other: return "Other"
        }
    }

    static func normalized(_ rawValue: String) -> DocumentCategory {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !value.isEmpty else { return .other }
        if let exact = allCases.first(where: { $0.rawValue == value || $0.displayName.lowercased() == value }) {
            return exact
        }
        if value.contains("id") || value.contains("birth") || value.contains("social security") { return .identity }
        if value.contains("snap") || value.contains("ssi") || value.contains("benefit") || value.contains("dta") { return .benefits }
        if value.contains("health") || value.contains("medical") || value.contains("doctor") { return .medical }
        if value.contains("housing") || value.contains("shelter") || value.contains("lease") || value.contains("homeless") { return .housing }
        if value.contains("car") || value.contains("vehicle") || value.contains("registration") || value.contains("tesla") { return .vehicle }
        if value.contains("legal") || value.contains("lawyer") { return .legal }
        if value.contains("bank") || value.contains("pay") || value.contains("financial") { return .financial }
        if value.contains("receipt") { return .receipt }
        if value.contains("letter") || value.contains("notice") { return .letter }
        if value.contains("court") { return .court }
        if value.contains("insurance") { return .insurance }
        if value.contains("proof") { return .proof }
        return .other
    }
}

enum TaskStatus: String, Codable, CaseIterable, Identifiable {
    case inbox
    case next
    case waiting
    case done
    case canceled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .inbox: return "Inbox"
        case .next: return "Next"
        case .waiting: return "Waiting"
        case .done: return "Done"
        case .canceled: return "Canceled"
        }
    }
}

enum TaskOverlayTag {
    static let task = "task"
    static let open = "not-yet-completed"
    static let done = "completed"
    static let canceled = "cancelled"
    static let support = "support"

    static func tags(for status: TaskStatus, includesSupport: Bool = false) -> [String] {
        var tags = [task]
        switch status {
        case .inbox, .next, .waiting:
            tags.append(open)
        case .done:
            tags.append(done)
        case .canceled:
            tags.append(canceled)
        }
        if includesSupport {
            tags.append(support)
        }
        return tags
    }

    static var stateTags: [String] {
        [open, done, canceled]
    }
}

enum TaskPriority: String, Codable, CaseIterable, Identifiable {
    case low
    case normal
    case high
    case urgent

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .low: return "Low"
        case .normal: return "Normal"
        case .high: return "High"
        case .urgent: return "Urgent"
        }
    }
}

struct TaskItem: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var notes: String
    var status: TaskStatus
    var priority: TaskPriority
    var dueDate: Date?
    var completedAt: Date?
    var tags: [String]
    var owner: EntityReference?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled task" : title
    }

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        status: TaskStatus = .inbox,
        priority: TaskPriority = .normal,
        dueDate: Date? = nil,
        completedAt: Date? = nil,
        tags: [String] = [],
        owner: EntityReference? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.status = status
        self.priority = priority
        self.dueDate = dueDate
        self.completedAt = completedAt
        self.tags = tags
        self.owner = owner
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct TaskListBlock: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var items: [ChecklistItem]

    init(id: UUID = UUID(), title: String = "", items: [ChecklistItem] = []) {
        self.id = id
        self.title = title
        self.items = items
    }
}

enum ReminderRecurrence: String, Codable, CaseIterable, Identifiable {
    case once
    case daily
    case weekly
    case weekdays
    case customWeekdays

    var id: String { rawValue }
}

struct ReminderRule: Identifiable, Hashable, Codable {
    var id: UUID
    var target: EntityReference
    var title: String
    var fireDate: Date
    var recurrence: ReminderRecurrence
    var startDate: Date?
    var endDate: Date?
    var selectedWeekdays: [Int]
    var isEnabled: Bool
    var lastScheduledAt: Date?
    var createdAt: Date
    var updatedAt: Date

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Reminder" : title
    }

    init(
        id: UUID = UUID(),
        target: EntityReference,
        title: String,
        fireDate: Date,
        recurrence: ReminderRecurrence = .once,
        startDate: Date? = nil,
        endDate: Date? = nil,
        selectedWeekdays: [Int] = [],
        isEnabled: Bool = true,
        lastScheduledAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.target = target
        self.title = title
        self.fireDate = fireDate
        self.recurrence = recurrence
        self.startDate = startDate
        self.endDate = endDate
        self.selectedWeekdays = Self.normalizedWeekdays(selectedWeekdays)
        self.isEnabled = isEnabled
        self.lastScheduledAt = lastScheduledAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        normalizeWindow()
    }

    private static func normalizedWeekdays(_ weekdays: [Int]) -> [Int] {
        Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
    }

    mutating func normalizeWindow() {
        selectedWeekdays = Self.normalizedWeekdays(selectedWeekdays)
        if let startDate, let endDate, endDate < startDate {
            self.endDate = startDate
        }
    }
}

enum NounFieldKind: String, Codable, CaseIterable, Identifiable {
    case text
    case number
    case date
    case url
    case checkbox
    case rating
    case percent
    case money
    case longText
    case entityLink
    case classReference

    var id: String { rawValue }
}

struct NounFieldDefinition: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var kind: NounFieldKind
    var iconName: String
    var isRequired: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        name: String,
        kind: NounFieldKind = .text,
        iconName: String = "",
        isRequired: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.iconName = iconName
        self.isRequired = isRequired
        self.sortOrder = sortOrder
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case kind
        case iconName
        case isRequired
        case sortOrder
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        kind = try container.decode(NounFieldKind.self, forKey: .kind)
        iconName = try container.decodeIfPresent(String.self, forKey: .iconName) ?? ""
        isRequired = try container.decodeIfPresent(Bool.self, forKey: .isRequired) ?? false
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(kind, forKey: .kind)
        try container.encode(iconName, forKey: .iconName)
        try container.encode(isRequired, forKey: .isRequired)
        try container.encode(sortOrder, forKey: .sortOrder)
    }
}

struct NounFieldValue: Identifiable, Hashable, Codable {
    var id: UUID { fieldID }
    var fieldID: UUID
    var kind: NounFieldKind
    var stringValue: String
    var numberValue: Double?
    var boolValue: Bool
    var dateValue: Date?
    var linkedEntity: EntityReference?

    init(
        fieldID: UUID,
        kind: NounFieldKind,
        stringValue: String = "",
        numberValue: Double? = nil,
        boolValue: Bool = false,
        dateValue: Date? = nil,
        linkedEntity: EntityReference? = nil
    ) {
        self.fieldID = fieldID
        self.kind = kind
        self.stringValue = stringValue
        self.numberValue = numberValue
        self.boolValue = boolValue
        self.dateValue = dateValue
        self.linkedEntity = linkedEntity
    }
}

struct NounType: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var iconName: String
    var accentColor: ItemAccentColor
    var summary: String
    var fieldDefinitions: [NounFieldDefinition]
    var defaultTags: [String]
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    var displayTitle: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled type" : name
    }

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String = CommandCenterIcon.nounType.rawValue,
        accentColor: ItemAccentColor = .none,
        summary: String = "",
        fieldDefinitions: [NounFieldDefinition] = [],
        defaultTags: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.accentColor = accentColor
        self.summary = summary
        self.fieldDefinitions = fieldDefinitions
        self.defaultTags = defaultTags
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct NounEntry: Identifiable, Hashable, Codable {
    var id: UUID
    var typeID: UUID?
    var title: String
    var body: String
    var tags: [String]
    var iconName: String
    var accentColor: ItemAccentColor
    var fieldValues: [NounFieldValue]
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled thing" : title
    }

    init(
        id: UUID = UUID(),
        typeID: UUID? = nil,
        title: String,
        body: String = "",
        tags: [String] = [],
        iconName: String = CommandCenterIcon.noun.rawValue,
        accentColor: ItemAccentColor = .none,
        fieldValues: [NounFieldValue] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.typeID = typeID
        self.title = title
        self.body = body
        self.tags = tags
        self.iconName = iconName
        self.accentColor = accentColor
        self.fieldValues = fieldValues
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

enum ReportClassification: String, Codable, CaseIterable, Identifiable {
    case general
    case proof
    case research
    case incident
    case medical
    case vehicle
    case benefit
    case resource

    var id: String { rawValue }
}

struct ReportEntry: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var body: String
    var reportType: String
    var classification: ReportClassification
    var tags: [String]
    var sourceURL: String
    var sourceText: String
    var pdfAttachmentID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled report" : title
    }

    init(
        id: UUID = UUID(),
        title: String,
        body: String = "",
        reportType: String = "",
        classification: ReportClassification = .general,
        tags: [String] = [],
        sourceURL: String = "",
        sourceText: String = "",
        pdfAttachmentID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.reportType = reportType
        self.classification = classification
        self.tags = tags
        self.sourceURL = sourceURL
        self.sourceText = sourceText
        self.pdfAttachmentID = pdfAttachmentID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

enum WebLinkFetchStatus: String, Codable, CaseIterable, Identifiable {
    case pending
    case fetched
    case failed
    case cached

    var id: String { rawValue }
}

struct WebLinkMetadata: Identifiable, Hashable, Codable {
    var id: UUID
    var url: String
    var normalizedURL: String
    var title: String
    var summary: String
    var siteName: String
    var imageAttachmentID: UUID?
    var faviconAttachmentID: UUID?
    var fetchedAt: Date?
    var status: WebLinkFetchStatus
    var sourceEntity: EntityReference?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    var displayTitle: String {
        if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
        return normalizedURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled web link" : normalizedURL
    }

    init(
        id: UUID = UUID(),
        url: String,
        normalizedURL: String = "",
        title: String = "",
        summary: String = "",
        siteName: String = "",
        imageAttachmentID: UUID? = nil,
        faviconAttachmentID: UUID? = nil,
        fetchedAt: Date? = nil,
        status: WebLinkFetchStatus = .pending,
        sourceEntity: EntityReference? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.url = url
        self.normalizedURL = normalizedURL.isEmpty ? url : normalizedURL
        self.title = title
        self.summary = summary
        self.siteName = siteName
        self.imageAttachmentID = imageAttachmentID
        self.faviconAttachmentID = faviconAttachmentID
        self.fetchedAt = fetchedAt
        self.status = status
        self.sourceEntity = sourceEntity
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct TagMetadata: Identifiable, Hashable, Codable {
    var id: String { name.lowercased() }
    var name: String
    var color: ItemAccentColor
    var aliases: [String]
    var createdAt: Date
    var updatedAt: Date

    init(name: String, color: ItemAccentColor = .none, aliases: [String] = [], createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.name = name
        self.color = color
        self.aliases = aliases
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct AppTag: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var normalizedName: String
    var tintName: String?
    var createdAt: Date
    var updatedAt: Date
    var usageCount: Int

    init(
        id: UUID = UUID(),
        name: String,
        tintName: String? = nil,
        usageCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.normalizedName = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        self.tintName = tintName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.usageCount = usageCount
    }

    var tintColor: Color {
        switch tintName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "rose", "pink":
            return Color(red: 1.00, green: 0.45, blue: 0.67)
        case "coral", "red":
            return Color(red: 1.00, green: 0.49, blue: 0.40)
        case "amber", "gold", "yellow":
            return Color(red: 1.00, green: 0.75, blue: 0.25)
        case "green":
            return Color(red: 0.29, green: 0.78, blue: 0.52)
        case "teal":
            return Color(red: 0.26, green: 0.72, blue: 0.78)
        case "blue":
            return Color(red: 0.35, green: 0.62, blue: 1.00)
        case "purple":
            return Color(red: 0.68, green: 0.52, blue: 1.00)
        case "gray":
            return Color(red: 0.55, green: 0.60, blue: 0.66)
        default:
            return Color(red: 0.96, green: 0.55, blue: 0.70)
        }
    }
}

struct TagAssignment: Identifiable, Hashable, Codable {
    var id: UUID
    var tagID: UUID
    var targetID: UUID
    var targetType: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        tagID: UUID,
        targetID: UUID,
        targetType: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.tagID = tagID
        self.targetID = targetID
        self.targetType = targetType
        self.createdAt = createdAt
    }
}

struct MoodLog: Identifiable, Hashable, Codable {
    var id: UUID
    var createdAt: Date
    var moodLabel: String
    var energy: Double
    var stress: Double
    var pain: Double
    var clarity: Double
    var note: String?
    var weatherSummary: String?
    var locationLabel: String?
    var moneySnapshot: String?
    var vehicleChargePercent: Double?
    var tags: [AppTag]

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        moodLabel: String,
        energy: Double,
        stress: Double,
        pain: Double,
        clarity: Double,
        note: String? = nil,
        weatherSummary: String? = nil,
        locationLabel: String? = nil,
        moneySnapshot: String? = nil,
        vehicleChargePercent: Double? = nil,
        tags: [AppTag] = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.moodLabel = moodLabel
        self.energy = Self.clampedMetric(energy)
        self.stress = Self.clampedMetric(stress)
        self.pain = Self.clampedMetric(pain)
        self.clarity = Self.clampedMetric(clarity)
        self.note = note
        self.weatherSummary = weatherSummary
        self.locationLabel = locationLabel
        self.moneySnapshot = moneySnapshot
        self.vehicleChargePercent = vehicleChargePercent
        self.tags = tags
    }

    private static func clampedMetric(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return max(0, min(1, value))
    }
}

struct AppTag: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var normalizedName: String
    var tintName: String?
    var createdAt: Date
    var updatedAt: Date
    var usageCount: Int

    init(
        id: UUID = UUID(),
        name: String,
        tintName: String? = nil,
        usageCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.normalizedName = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        self.tintName = tintName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.usageCount = usageCount
    }

    var tintColor: Color {
        switch tintName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "rose", "pink":
            return Color(red: 1.00, green: 0.45, blue: 0.67)
        case "coral", "red":
            return Color(red: 1.00, green: 0.49, blue: 0.40)
        case "amber", "gold", "yellow":
            return Color(red: 1.00, green: 0.75, blue: 0.25)
        case "green":
            return Color(red: 0.29, green: 0.78, blue: 0.52)
        case "teal":
            return Color(red: 0.26, green: 0.72, blue: 0.78)
        case "blue":
            return Color(red: 0.35, green: 0.62, blue: 1.00)
        case "purple":
            return Color(red: 0.68, green: 0.52, blue: 1.00)
        case "gray":
            return Color(red: 0.55, green: 0.60, blue: 0.66)
        default:
            return Color(red: 0.96, green: 0.55, blue: 0.70)
        }
    }
}

struct TagAssignment: Identifiable, Hashable, Codable {
    var id: UUID
    var tagID: UUID
    var targetID: UUID
    var targetType: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        tagID: UUID,
        targetID: UUID,
        targetType: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.tagID = tagID
        self.targetID = targetID
        self.targetType = targetType
        self.createdAt = createdAt
    }
}

enum AppFontChoice: String, Codable, CaseIterable, Identifiable {
    case system
    case barlow
    case futura

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .barlow: return "Barlow"
        case .futura: return "Futura"
        }
    }
}

enum ItemViewMode: String, Codable, CaseIterable, Identifiable {
    case plain
    case fancy
    case merged
    case experimental

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .plain: return "Plain"
        case .fancy: return "Fancy"
        case .merged: return "Merged"
        case .experimental: return "Experimental"
        }
    }
}

struct EditorBlock: Identifiable, Hashable {
    var id: String
    var index: Int
    var kind: KnowledgeBlockKind
    var rawText: String
    var displayText: String

    var isEmpty: Bool {
        displayText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func parse(_ body: String) -> [EditorBlock] {
        let rawLines = body.components(separatedBy: .newlines)
        let sourceLines = rawLines.isEmpty ? [""] : rawLines
        return sourceLines.enumerated().map { index, line in
            let normalized = normalizeSlashCommand(line)
            let kind = KnowledgeBlockLine(index: index, text: normalized).kind
            return EditorBlock(
                id: "editor-block-\(index)",
                index: index,
                kind: kind,
                rawText: normalized,
                displayText: normalized
            )
        }
    }

    static func serialize(_ blocks: [EditorBlock]) -> String {
        blocks
            .sorted { $0.index < $1.index }
            .map(\.rawText)
            .joined(separator: "\n")
    }

    static func snippet(for kind: KnowledgeBlockKind) -> String {
        switch kind {
        case .paragraph: return ""
        case .heading: return "## Heading"
        case .checklist: return "- [ ] Task"
        case .quote: return "> Quote"
        case .callout: return "Callout: "
        case .question: return "Question: "
        case .claim: return "Claim: "
        case .evidence: return "Evidence: "
        case .source: return "Source: "
        case .flashcard: return "Question:\n---\nAnswer:"
        case .image: return "[[image: attach or paste reference]]"
        case .file: return "[[file: attach reference]]"
        case .webEmbed: return "[[web: https://]]"
        case .divider: return "---"
        case .task: return "Task: "
        case .linkedItem: return "[[]]"
        case .customField: return "Field: value"
        }
    }

    static func normalizeSlashCommand(_ line: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let suffix = trimmed.dropFirstSlashCommandArgument
        switch trimmed.lowercased() {
        case "/h", "/heading": return "## \(suffix.nilIfBlank ?? "Heading")"
        case "/task", "/todo", "/check": return "- [ ] \(suffix.nilIfBlank ?? "Task")"
        case "/quote": return "> \(suffix.nilIfBlank ?? "Quote")"
        case "/question": return "Question: \(suffix)"
        case "/claim": return "Claim: \(suffix)"
        case "/evidence": return "Evidence: \(suffix)"
        case "/source": return "Source: \(suffix)"
        case "/divider", "/line": return "---"
        case "/link": return "[[\(suffix.nilIfBlank ?? "")]]"
        case "/field": return "Field: \(suffix.nilIfBlank ?? "value")"
        default: break
        }

        if trimmed.hasPrefix("/") {
            let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
            guard let command = parts.first?.lowercased() else { return line }
            let value = parts.count > 1 ? parts[1] : ""
            switch command {
            case "/h", "/heading": return "## \(value.nilIfBlank ?? "Heading")"
            case "/task", "/todo", "/check": return "- [ ] \(value.nilIfBlank ?? "Task")"
            case "/quote": return "> \(value.nilIfBlank ?? "Quote")"
            case "/question": return "Question: \(value)"
            case "/claim": return "Claim: \(value)"
            case "/evidence": return "Evidence: \(value)"
            case "/source": return "Source: \(value)"
            case "/divider", "/line": return "---"
            case "/link": return "[[\(value.nilIfBlank ?? "")]]"
            case "/field": return "Field: \(value.nilIfBlank ?? "value")"
            default: return line
            }
        }
        return line
    }

    func applying(rawText newText: String) -> EditorBlock {
        let normalized = Self.normalizeSlashCommand(newText)
        return EditorBlock(
            id: id,
            index: index,
            kind: KnowledgeBlockLine(index: index, text: normalized).kind,
            rawText: normalized,
            displayText: normalized
        )
    }
}

enum EntityActionKind: String, CaseIterable, Identifiable {
    case pin
    case archive
    case restore
    case duplicate
    case createTask
    case markTaskOpen
    case markTaskDone
    case markTaskCanceled
    case markTaskSupport
    case remindTomorrow
    case copySummary
    case copyWikilink
    case compactDensity
    case normalDensity
    case blueAccent
    case greenAccent
    case orangeAccent
    case markPermanent
    case markSource
    case delete

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pin: return "Pin"
        case .archive: return "Archive"
        case .restore: return "Restore"
        case .duplicate: return "Duplicate"
        case .createTask: return "Task"
        case .markTaskOpen: return "Not Done"
        case .markTaskDone: return "Done"
        case .markTaskCanceled: return "Canceled"
        case .markTaskSupport: return "Support"
        case .remindTomorrow: return "Remind"
        case .copySummary: return "Copy"
        case .copyWikilink: return "Wikilink"
        case .compactDensity: return "Compact"
        case .normalDensity: return "Normal"
        case .blueAccent: return "Blue"
        case .greenAccent: return "Green"
        case .orangeAccent: return "Orange"
        case .markPermanent: return "Permanent"
        case .markSource: return "Source"
        case .delete: return "Delete"
        }
    }

    var systemImage: String {
        switch self {
        case .pin: return "pin"
        case .archive: return "archivebox"
        case .restore: return "arrow.uturn.backward"
        case .duplicate: return "plus.square.on.square"
        case .createTask: return "checkmark.square"
        case .markTaskOpen: return "circle"
        case .markTaskDone: return "checkmark.circle.fill"
        case .markTaskCanceled: return "xmark.circle.fill"
        case .markTaskSupport: return "plus.circle.fill"
        case .remindTomorrow: return "bell.badge"
        case .copySummary: return "doc.on.doc"
        case .copyWikilink: return "brackets.square"
        case .compactDensity: return "rectangle.compress.vertical"
        case .normalDensity: return "rectangle.expand.vertical"
        case .blueAccent, .greenAccent, .orangeAccent: return "paintpalette"
        case .markPermanent: return ZettelCardRole.permanent.systemImage
        case .markSource: return ZettelCardRole.source.systemImage
        case .delete: return "trash"
        }
    }

    var isDestructive: Bool {
        self == .delete
    }

    var isClipboardAction: Bool {
        self == .copySummary || self == .copyWikilink
    }

    static let batchPrimary: [EntityActionKind] = [.pin, .archive, .createTask, .markTaskDone]
    static let batchOverflow: [EntityActionKind] = [
        .markTaskOpen,
        .markTaskCanceled,
        .markTaskSupport,
        .remindTomorrow,
        .duplicate,
        .copySummary,
        .copyWikilink,
        .markPermanent,
        .markSource,
        .compactDensity,
        .normalDensity
    ]
}

struct EntityMutationResult: Equatable {
    var succeeded: Bool
    var message: String
    var affectedCount: Int
    var pasteboardText: String?

    static func success(_ message: String, affectedCount: Int = 1, pasteboardText: String? = nil) -> EntityMutationResult {
        EntityMutationResult(succeeded: true, message: message, affectedCount: affectedCount, pasteboardText: pasteboardText)
    }

    static func failure(_ message: String) -> EntityMutationResult {
        EntityMutationResult(succeeded: false, message: message, affectedCount: 0)
    }
}

private extension String {
    var dropFirstSlashCommandArgument: String {
        let parts = split(separator: " ", maxSplits: 1).map(String.init)
        return parts.count > 1 ? parts[1] : ""
    }
}

enum ReportExportPreset: String, Codable, CaseIterable, Identifiable {
    case compactProofPacket
    case detailedCaseFile
    case timeline
    case documentChecklist
    case moodSummary
    case nounInventory

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .compactProofPacket: return "Compact Proof Packet"
        case .detailedCaseFile: return "Detailed Case File"
        case .timeline: return "Timeline"
        case .documentChecklist: return "Document Checklist"
        case .moodSummary: return "Mood Summary"
        case .nounInventory: return "Thing Inventory"
        }
    }
}

enum LinkPreviewFetchPolicy: String, Codable, CaseIterable, Identifiable {
    case explicitOnly
    case askEveryTime
    case disabled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .explicitOnly: return "Explicit Only"
        case .askEveryTime: return "Ask Every Time"
        case .disabled: return "Disabled"
        }
    }
}

struct AppCustomizationSettings: Hashable, Codable {
    var appearanceMode: AppAppearanceMode
    var theme: AppTheme
    var overlayTheme: ReceptacleOverlayTheme
    var fontChoice: AppFontChoice
    var itemViewMode: ItemViewMode
    var enabledMoodMetrics: [String]
    var defaultReportExportPreset: ReportExportPreset
    var moodReminderEnabled: Bool
    var moodReminderTime: Date?
    var linkPreviewFetchPolicy: LinkPreviewFetchPolicy
    var reduceGradientMotion: Bool
    var updatedAt: Date

    static let `default` = AppCustomizationSettings(
        appearanceMode: .system,
        theme: .appleBasic,
        overlayTheme: .standard,
        fontChoice: .system,
        itemViewMode: .fancy,
        enabledMoodMetrics: ["moneyAvailable", "teslaBatteryPercent", "weedLeftPercent"],
        defaultReportExportPreset: .compactProofPacket,
        moodReminderEnabled: false,
        moodReminderTime: nil,
        linkPreviewFetchPolicy: .explicitOnly,
        reduceGradientMotion: false,
        updatedAt: Date()
    )
}

enum BinderKind: String, Codable, CaseIterable, Identifiable {
    case document
    case contact
    case benefitApplication
    case appointment
    case dailyLog
    case emergencyCard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .document: return "Document Record"
        case .contact: return "Contact / Caseworker"
        case .benefitApplication: return "Benefit Update"
        case .appointment: return "Appointment"
        case .dailyLog: return "Daily Log"
        case .emergencyCard: return "Emergency Card"
        }
    }
}

enum CaptureTemplate: String, CaseIterable, Identifiable {
    case blank
    case fleeting
    case permanent
    case literature
    case index
    case question
    case claim
    case decision
    case evidence
    case flashcard
    case call
    case appointment
    case incident
    case resource
    case document
    case dailyLog

    var id: String { rawValue }

    var category: CaptureTemplateCategory {
        switch self {
        case .blank:
            return .quick
        case .fleeting, .permanent, .literature, .index, .question, .claim, .decision, .evidence, .flashcard:
            return .knowledge
        case .call, .appointment, .incident, .resource, .document, .dailyLog:
            return .fieldwork
        }
    }

    var caption: String {
        switch self {
        case .blank: return "Plain capture"
        case .fleeting: return "Fast thought"
        case .permanent: return "Durable idea"
        case .literature: return "Source note"
        case .index: return "Hub card"
        case .question: return "Open loop"
        case .claim: return "Argument"
        case .decision: return "Choice trail"
        case .evidence: return "Proof"
        case .flashcard: return "Recall"
        case .call: return "Phone log"
        case .appointment: return "Visit prep"
        case .incident: return "Event proof"
        case .resource: return "Useful place"
        case .document: return "Paper trail"
        case .dailyLog: return "Day record"
        }
    }

    var label: String {
        switch self {
        case .blank: return "Quick Note"
        case .fleeting: return "Fleeting Card"
        case .permanent: return "Permanent Card"
        case .literature: return "Source Card"
        case .index: return "Index Card"
        case .question: return "Question Card"
        case .claim: return "Claim Card"
        case .decision: return "Decision Card"
        case .evidence: return "Evidence Card"
        case .flashcard: return "Recall Card"
        case .call: return "Call Note"
        case .appointment: return "Appointment Note"
        case .incident: return "Incident Note"
        case .resource: return "Resource Note"
        case .document: return "Document Note"
        case .dailyLog: return "Daily Log"
        }
    }

    var systemImage: String {
        switch self {
        case .blank: return "note.text"
        case .fleeting: return "sparkle"
        case .permanent: return "text.book.closed"
        case .literature: return "quote.bubble"
        case .index: return "list.bullet.rectangle"
        case .question: return "questionmark.bubble"
        case .claim: return "checkmark.seal"
        case .decision: return "arrow.triangle.branch"
        case .evidence: return "doc.text.magnifyingglass"
        case .flashcard: return "rectangle.on.rectangle"
        case .call: return "phone.badge.waveform"
        case .appointment: return "calendar.badge.clock"
        case .incident: return "exclamationmark.triangle"
        case .resource: return "mappin.and.ellipse"
        case .document: return "doc.text"
        case .dailyLog: return "calendar.day.timeline.left"
        }
    }

    var prompt: String {
        switch self {
        case .blank:
            return ""
        case .fleeting:
            return """
            #fleeting
            Raw thought:
            Why it may matter:
            Link candidates: [[]]
            Next action:
            """
        case .permanent:
            return """
            #permanent
            Claim:
            Context:
            Why I believe it:
            What it connects to: [[]]
            Counterpoint:
            """
        case .literature:
            return """
            #source
            Source:
            Author / org:
            Key idea in my words:
            Useful quote or fact:
            Link candidates: [[]]
            """
        case .index:
            return """
            #index
            Topic:
            Entry points:
            - [[]]
            Open questions:
            Related tags:
            """
        case .question:
            return """
            #question
            Question:
            Why now:
            What would answer it:
            Current best link: [[]]
            """
        case .claim:
            return """
            #claim
            Claim:
            Evidence:
            Supports: [[]]
            Contradicts: [[]]
            Confidence:
            """
        case .decision:
            return """
            #decision
            Decision:
            Options considered:
            Reason:
            Revisit date:
            Linked proof: [[]]
            """
        case .evidence:
            return """
            #evidence
            Evidence item:
            Who / where it came from:
            Date:
            What it proves:
            Related case/report: [[]]
            """
        case .flashcard:
            return """
            #recall
            Question:
            ---
            Answer:
            Source card: [[]]
            """
        case .call:
            return """
            Who did you call?
            Number:
            Person's name:
            What did they say?
            What needs to happen next?
            Deadline:
            """
        case .appointment:
            return """
            Appointment with:
            Date/time:
            Location:
            Purpose:
            What to bring:
            Questions to ask:
            """
        case .incident:
            return """
            What happened?
            Date/time:
            Location:
            People involved:
            Immediate impact:
            Follow-up needed:
            """
        case .resource:
            return """
            Resource name:
            Category:
            Phone/address:
            Hours:
            Eligibility/rules:
            Notes:
            Last verified:
            """
        case .document:
            return """
            What is this document?
            Where did it come from?
            Why does it matter?
            Deadline:
            Submitted to:
            Submitted when:
            """
        case .dailyLog:
            return """
            Where am I / where did I sleep?
            Major events:
            Money spent:
            Calls made:
            Appointments:
            Symptoms/health:
            Documents received:
            People contacted:
            Follow-up:
            One sentence summary:
            """
        }
    }

    var defaultTags: [String] {
        switch self {
        case .blank: return []
        case .fleeting: return ["fleeting", "inbox"]
        case .permanent: return ["permanent"]
        case .literature: return ["source"]
        case .index: return ["index"]
        case .question: return ["question"]
        case .claim: return ["claim"]
        case .decision: return ["decision"]
        case .evidence: return ["evidence"]
        case .flashcard: return ["recall"]
        case .call: return ["call"]
        case .appointment: return ["appointment"]
        case .incident: return ["incident"]
        case .resource: return ["resource"]
        case .document: return ["document", "proof"]
        case .dailyLog: return ["daily-log"]
        }
    }
}

enum CaptureTemplateCategory: String, CaseIterable, Identifiable {
    case quick = "Quick"
    case knowledge = "Cards"
    case fieldwork = "Field"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .quick: return "bolt.fill"
        case .knowledge: return "rectangle.stack.fill"
        case .fieldwork: return "case.fill"
        }
    }
}

enum ZettelCardRole: String, CaseIterable, Identifiable {
    case fleeting
    case permanent
    case source
    case index
    case question
    case action
    case evidence
    case orphan

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fleeting: return "Fleeting"
        case .permanent: return "Permanent"
        case .source: return "Source"
        case .index: return "Index"
        case .question: return "Question"
        case .action: return "Action"
        case .evidence: return "Evidence"
        case .orphan: return "Orphan"
        }
    }

    var systemImage: String {
        switch self {
        case .fleeting: return "spark"
        case .permanent: return "checkmark.seal"
        case .source: return "quote.bubble"
        case .index: return "list.bullet.rectangle"
        case .question: return "questionmark.bubble"
        case .action: return "checkmark.square"
        case .evidence: return "doc.text.magnifyingglass"
        case .orphan: return "link.badge.plus"
        }
    }
}

struct ZettelCardAnalysis: Hashable {
    var role: ZettelCardRole
    var wikilinks: [String]
    var blockCount: Int
    var questionCount: Int
    var taskCount: Int
    var sourceCount: Int
    var hasDivider: Bool
    var suggestedTags: [String]

    var isRecallReady: Bool {
        hasDivider && (questionCount > 0 || role == .question)
    }
}

struct ChecklistItem: Codable, Hashable, Identifiable {
    var id: UUID
    var title: String
    var isDone: Bool

    init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

struct FieldNote: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var body: String
    var createdAt: Date
    var updatedAt: Date
    var tags: [String]
    var isPinned: Bool
    var isUrgent: Bool
    var location: String
    var mood: String
    var linkedBinderKind: BinderKind?
    var linkedBinderID: UUID?
    var checklistItems: [ChecklistItem]
    var followUpRequired: Bool
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        title: String = "",
        body: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        tags: [String] = [],
        isPinned: Bool = false,
        isUrgent: Bool = false,
        location: String = "",
        mood: String = "",
        linkedBinderKind: BinderKind? = nil,
        linkedBinderID: UUID? = nil,
        checklistItems: [ChecklistItem] = [],
        followUpRequired: Bool = false,
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.tags = tags
        self.isPinned = isPinned
        self.isUrgent = isUrgent
        self.location = location
        self.mood = mood
        self.linkedBinderKind = linkedBinderKind
        self.linkedBinderID = linkedBinderID
        self.checklistItems = checklistItems
        self.followUpRequired = followUpRequired
        self.archivedAt = archivedAt
    }

    var displayTitle: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty { return trimmedTitle }
        let firstLine = body.split(separator: "\n", omittingEmptySubsequences: true).first
        return firstLine.map(String.init) ?? "Untitled card"
    }

    var zettelAnalysis: ZettelCardAnalysis {
        let lowerTags = Set(tags.map { $0.lowercased() })
        let lowerBody = body.lowercased()
        let wikilinks = body.topiaWikilinkTitles
        let blocks = body.topiaBlockLines
        let questionCount = blocks.filter { $0.contains("?") || $0.lowercased().hasPrefix("question:") }.count
        let taskCount = blocks.filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces).lowercased()
            return trimmed.hasPrefix("- [ ]") || trimmed.hasPrefix("task:")
        }.count
        let sourceCount = blocks.filter { line in
            let lower = line.lowercased()
            return lower.hasPrefix("source:") || lower.contains("http://") || lower.contains("https://") || lowerTags.contains("source")
        }.count
        let role: ZettelCardRole
        if lowerTags.contains("permanent") || lowerBody.contains("#permanent") {
            role = .permanent
        } else if lowerTags.contains("source") || lowerBody.contains("#source") || sourceCount > 0 {
            role = .source
        } else if lowerTags.contains("index") || lowerBody.contains("#index") || wikilinks.count >= 5 {
            role = .index
        } else if lowerTags.contains("question") || lowerBody.contains("#question") || questionCount > 0 {
            role = .question
        } else if lowerTags.contains("evidence") || lowerBody.contains("#evidence") || linkedBinderKind == .document {
            role = .evidence
        } else if isUrgent || followUpRequired || taskCount > 0 {
            role = .action
        } else if wikilinks.isEmpty {
            role = .orphan
        } else {
            role = .fleeting
        }

        var suggestions: [String] = []
        if wikilinks.isEmpty { suggestions.append("needs-link") }
        if role == .fleeting { suggestions.append("fleeting") }
        if role == .question { suggestions.append("question") }
        if sourceCount > 0 { suggestions.append("source") }
        if taskCount > 0 { suggestions.append("action") }

        return ZettelCardAnalysis(
            role: role,
            wikilinks: wikilinks,
            blockCount: blocks.count,
            questionCount: questionCount,
            taskCount: taskCount,
            sourceCount: sourceCount,
            hasDivider: blocks.contains("---"),
            suggestedTags: suggestions
        )
    }
}

extension String {
    var topiaBlockLines: [String] {
        components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var topiaWikilinkTitles: [String] {
        var results: [String] = []
        var remaining = self[...]
        while let start = remaining.range(of: "[["),
              let end = remaining[start.upperBound...].range(of: "]]") {
            let title = String(remaining[start.upperBound..<end.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !title.isEmpty, !results.contains(title) {
                results.append(title)
            }
            remaining = remaining[end.upperBound...]
        }
        return results
    }
}

enum AttachmentOwnerKind: String, Codable {
    case note
    case document
}

struct NoteAttachment: Identifiable, Hashable, Codable {
    var id: UUID
    var ownerKind: AttachmentOwnerKind
    var ownerID: UUID
    var fileName: String
    var relativePath: String
    var mimeType: String
    var createdAt: Date
    var searchableText: String
}

struct PendingAttachment: Identifiable {
    var id = UUID()
    var data: Data
    var fileName: String
    var mimeType: String
}

enum BenefitStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted = "not started"
    case preparing
    case submitted
    case waiting
    case needsDocuments = "needs documents"
    case interviewScheduled = "interview scheduled"
    case approved
    case denied
    case appealNeeded = "appeal needed"
    case closed
    case unknown

    var id: String { rawValue }
}

struct BinderDocument: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var category: String
    var attachmentID: UUID?
    var receivedDate: Date?
    var issuingOrganization: String
    var expirationDate: Date?
    var submittedTo: String
    var submittedWhen: Date?
    var notes: String
    var linkedApplicationID: UUID?
    var linkedContactID: UUID?
    var sourceNoteID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        category: String = "Proof",
        attachmentID: UUID? = nil,
        receivedDate: Date? = nil,
        issuingOrganization: String = "",
        expirationDate: Date? = nil,
        submittedTo: String = "",
        submittedWhen: Date? = nil,
        notes: String = "",
        linkedApplicationID: UUID? = nil,
        linkedContactID: UUID? = nil,
        sourceNoteID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.attachmentID = attachmentID
        self.receivedDate = receivedDate
        self.issuingOrganization = issuingOrganization
        self.expirationDate = expirationDate
        self.submittedTo = submittedTo
        self.submittedWhen = submittedWhen
        self.notes = notes
        self.linkedApplicationID = linkedApplicationID
        self.linkedContactID = linkedContactID
        self.sourceNoteID = sourceNoteID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct BinderContact: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var organization: String
    var role: String
    var phone: String
    var email: String
    var officeAddress: String
    var hours: String
    var preferredContactMethod: String
    var relationshipNotes: String
    var lastContactDate: Date?
    var nextFollowUpDate: Date?
    var sourceNoteID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        organization: String = "",
        role: String = "",
        phone: String = "",
        email: String = "",
        officeAddress: String = "",
        hours: String = "",
        preferredContactMethod: String = "",
        relationshipNotes: String = "",
        lastContactDate: Date? = nil,
        nextFollowUpDate: Date? = nil,
        sourceNoteID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.organization = organization
        self.role = role
        self.phone = phone
        self.email = email
        self.officeAddress = officeAddress
        self.hours = hours
        self.preferredContactMethod = preferredContactMethod
        self.relationshipNotes = relationshipNotes
        self.lastContactDate = lastContactDate
        self.nextFollowUpDate = nextFollowUpDate
        self.sourceNoteID = sourceNoteID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct BenefitApplication: Identifiable, Hashable, Codable {
    var id: UUID
    var programName: String
    var agency: String
    var status: BenefitStatus
    var applicationDate: Date?
    var caseNumber: String
    var loginHint: String
    var assignedWorker: String
    var documentsRequired: String
    var documentsSubmitted: String
    var deadlines: String
    var appointments: String
    var callHistory: String
    var notes: String
    var nextAction: String
    var sourceNoteID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        programName: String,
        agency: String = "",
        status: BenefitStatus = .unknown,
        applicationDate: Date? = nil,
        caseNumber: String = "",
        loginHint: String = "",
        assignedWorker: String = "",
        documentsRequired: String = "",
        documentsSubmitted: String = "",
        deadlines: String = "",
        appointments: String = "",
        callHistory: String = "",
        notes: String = "",
        nextAction: String = "",
        sourceNoteID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.programName = programName
        self.agency = agency
        self.status = status
        self.applicationDate = applicationDate
        self.caseNumber = caseNumber
        self.loginHint = loginHint
        self.assignedWorker = assignedWorker
        self.documentsRequired = documentsRequired
        self.documentsSubmitted = documentsSubmitted
        self.deadlines = deadlines
        self.appointments = appointments
        self.callHistory = callHistory
        self.notes = notes
        self.nextAction = nextAction
        self.sourceNoteID = sourceNoteID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }
}

struct AppointmentComplication: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var title: String = ""
    var date: Date = Date()
    var body: String = ""
    var followUp: String = ""
}

struct PhoneCallRecord: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var party: String = ""
    var isReceived: Bool = true
    var body: String = ""
    var linkedEntity: EntityReference?
}

struct AppointmentRecord: Identifiable, Hashable, Codable {
    var id: UUID
    var title: String
    var date: Date
    var location: String
    var personOrOrganization: String
    var purpose: String
    var whatToBring: String
    var questionsToAsk: String
    var planningNotes: String
    var callPlan: String
    var complicationNotes: String
    var complications: [AppointmentComplication] = []
    var phoneCalls: [PhoneCallRecord] = []
    var result: String
    var followUp: String
    var sourceNoteID: UUID?
    var isUnscheduled: Bool
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case date
        case location
        case personOrOrganization
        case purpose
        case whatToBring
        case questionsToAsk
        case planningNotes
        case callPlan
        case complicationNotes
        case complications
        case phoneCalls
        case result
        case followUp
        case sourceNoteID
        case isUnscheduled
        case createdAt
        case updatedAt
        case archivedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        date: Date = Date(),
        location: String = "",
        personOrOrganization: String = "",
        purpose: String = "",
         whatToBring: String = "",
        questionsToAsk: String = "",
        planningNotes: String = "",
        callPlan: String = "",
        complicationNotes: String = "",
        complications: [AppointmentComplication] = [],
        phoneCalls: [PhoneCallRecord] = [],
        result: String = "",
        followUp: String = "",
        sourceNoteID: UUID? = nil,
        isUnscheduled: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.location = location
        self.personOrOrganization = personOrOrganization
        self.purpose = purpose
        self.whatToBring = whatToBring
        self.questionsToAsk = questionsToAsk
        self.planningNotes = planningNotes
        self.callPlan = callPlan
        self.complicationNotes = complicationNotes
        self.complications = complications
        self.phoneCalls = phoneCalls
        self.result = result
        self.followUp = followUp
        self.sourceNoteID = sourceNoteID
        self.isUnscheduled = isUnscheduled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.title = try container.decode(String.self, forKey: .title)
        self.date = try container.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        self.location = try container.decodeIfPresent(String.self, forKey: .location) ?? ""
        self.personOrOrganization = try container.decodeIfPresent(String.self, forKey: .personOrOrganization) ?? ""
        self.purpose = try container.decodeIfPresent(String.self, forKey: .purpose) ?? ""
        self.whatToBring = try container.decodeIfPresent(String.self, forKey: .whatToBring) ?? ""
        self.questionsToAsk = try container.decodeIfPresent(String.self, forKey: .questionsToAsk) ?? ""
        self.planningNotes = try container.decodeIfPresent(String.self, forKey: .planningNotes) ?? ""
        self.callPlan = try container.decodeIfPresent(String.self, forKey: .callPlan) ?? ""
        self.complicationNotes = try container.decodeIfPresent(String.self, forKey: .complicationNotes) ?? ""
        self.complications = try container.decodeIfPresent([AppointmentComplication].self, forKey: .complications) ?? []
        self.phoneCalls = try container.decodeIfPresent([PhoneCallRecord].self, forKey: .phoneCalls) ?? []
        self.result = try container.decodeIfPresent(String.self, forKey: .result) ?? ""
        self.followUp = try container.decodeIfPresent(String.self, forKey: .followUp) ?? ""
        self.sourceNoteID = try container.decodeIfPresent(UUID.self, forKey: .sourceNoteID)
        self.isUnscheduled = try container.decodeIfPresent(Bool.self, forKey: .isUnscheduled) ?? false
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.createdAt
        self.archivedAt = try container.decodeIfPresent(Date.self, forKey: .archivedAt)
    }

    var hasPlanningNotes: Bool {
        !planningNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasCallPlan: Bool {
        !callPlan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasQuestionsToAsk: Bool {
        !questionsToAsk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasComplicationNotes: Bool {
        !complicationNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func isOverdueActive(referenceDate: Date = Date()) -> Bool {
        !isUnscheduled && date < referenceDate && archivedAt == nil
    }
}

struct DailyLog: Identifiable, Hashable, Codable {
    var id: UUID
    var logDate: Date
    var whereStayed: String
    var majorEvents: String
    var moneySpent: String
    var callsMade: String
    var appointments: String
    var symptomsHealth: String
    var documentsReceived: String
    var peopleContacted: String
    var followUp: String
    var summary: String
    var sourceNoteID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        logDate: Date = Date(),
        whereStayed: String = "",
        majorEvents: String = "",
        moneySpent: String = "",
        callsMade: String = "",
        appointments: String = "",
        symptomsHealth: String = "",
        documentsReceived: String = "",
        peopleContacted: String = "",
        followUp: String = "",
        summary: String = "",
        sourceNoteID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.logDate = logDate
        self.whereStayed = whereStayed
        self.majorEvents = majorEvents
        self.moneySpent = moneySpent
        self.callsMade = callsMade
        self.appointments = appointments
        self.symptomsHealth = symptomsHealth
        self.documentsReceived = documentsReceived
        self.peopleContacted = peopleContacted
        self.followUp = followUp
        self.summary = summary
        self.sourceNoteID = sourceNoteID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }

    var displayTitle: String {
        let dateTitle = logDate.formatted(date: .abbreviated, time: .omitted)
        let trimmed = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? dateTitle : "\(dateTitle): \(trimmed)"
    }
}

enum MoodFlag: String, Codable, CaseIterable, Identifiable {
    case high = "High"
    case excited = "Excited"
    case inspired = "Inspired"
    case busy = "Busy"
    case tension = "Tension"
    case crisis = "Crisis"
    case sleepy = "Sleepy"
    case overwhelmed = "Overwhelmed"
    case overstimulated = "Overstimulated"
    case working = "Working"
    case night = "Night"
    case day = "Day"
    case parked = "Parked"
    case charging = "Charging"
    case avoidedConflict = "Avoided conflict"
    case horny = "Horny"
    case sick = "Sick"
    case upset = "Upset"
    case inPain = "In pain"
    case clean = "Clean"
    case dirty = "Dirty"
    case lonely = "Lonely"
    case regressing = "Regressing"
    case stuck = "Stuck"

    var id: String { rawValue }
}

enum MoodWeatherIcon: String, Codable, CaseIterable, Identifiable {
    case sunny
    case partlyCloudy
    case cloudy
    case rainy
    case snowy
    case lightning
    case foggy
    case moon

    var id: String { rawValue }

    var systemImageName: String {
        switch self {
        case .sunny: return "sun.max.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .rainy: return "cloud.rain.fill"
        case .snowy: return "cloud.snow.fill"
        case .lightning: return "cloud.bolt.rain.fill"
        case .foggy: return "cloud.fog.fill"
        case .moon: return "moon.stars.fill"
        }
    }
}

struct MoodWeatherSnapshot: Hashable, Codable {
    var icon: MoodWeatherIcon
    var temperatureFahrenheit: Double?
    var conditionDescription: String
    var fetchedAt: Date

    init(
        icon: MoodWeatherIcon,
        temperatureFahrenheit: Double? = nil,
        conditionDescription: String = "",
        fetchedAt: Date = Date()
    ) {
        self.icon = icon
        self.temperatureFahrenheit = temperatureFahrenheit
        self.conditionDescription = conditionDescription
        self.fetchedAt = fetchedAt
    }

    var compactLabel: String {
        let temp = temperatureFahrenheit.map { "\($0.formatted(.number.precision(.fractionLength(0))))°" }
        return [temp, conditionDescription.nilIfBlank].compactMap { $0 }.joined(separator: " ")
    }
}

struct MoodEntry: Identifiable, Hashable, Codable {
    static let crisisTag = "crisis"
    static let crisisBadgeTitle = "Crisis moment"
    static let batteryDisplayName = "Threes' battery"
    static let batterySearchToken = "threes battery"

    var id: UUID
    var entryDate: Date
    var stress: Int
    var bodyDiscomfort: Int
    var hunger: Int
    var tiredness: Int
    var situationDifficulty: Int
    var disregulation: Int
    var moneyAvailable: String
    var teslaBatteryPercent: Int?
    var weedLeftPercent: Int?
    var hoursSlept: Double?
    var waterBottles: Int?
    var location: String?
    var weatherSnapshot: MoodWeatherSnapshot?
    var flags: [MoodFlag]
    var tags: [String]
    var note: String
    var createdAt: Date
    var updatedAt: Date
    var archivedAt: Date?

    init(
        id: UUID = UUID(),
        entryDate: Date = Date(),
        stress: Int = 5,
        bodyDiscomfort: Int = 5,
        hunger: Int = 5,
        tiredness: Int = 5,
        situationDifficulty: Int = 5,
        disregulation: Int = 5,
        moneyAvailable: String = "",
        teslaBatteryPercent: Int? = nil,
        weedLeftPercent: Int? = nil,
        hoursSlept: Double? = nil,
        waterBottles: Int? = nil,
        location: String = "",
        weatherSnapshot: MoodWeatherSnapshot? = nil,
        flags: [MoodFlag] = [],
        tags: [String] = [],
        note: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.entryDate = entryDate
        self.stress = Self.clampedMetric(stress)
        self.bodyDiscomfort = Self.clampedMetric(bodyDiscomfort)
        self.hunger = Self.clampedMetric(hunger)
        self.tiredness = Self.clampedMetric(tiredness)
        self.situationDifficulty = Self.clampedMetric(situationDifficulty)
        self.disregulation = Self.clampedMetric(disregulation)
        self.moneyAvailable = moneyAvailable
        self.teslaBatteryPercent = teslaBatteryPercent
        self.weedLeftPercent = weedLeftPercent
        self.hoursSlept = hoursSlept
        self.waterBottles = waterBottles
        self.location = location.nilIfBlank
        self.weatherSnapshot = weatherSnapshot
        self.flags = flags
        self.tags = tags
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.archivedAt = archivedAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case entryDate
        case stress
        case bodyDiscomfort
        case hunger
        case tiredness
        case situationDifficulty
        case disregulation
        case moneyAvailable
        case teslaBatteryPercent
        case weedLeftPercent
        case hoursSlept
        case waterBottles
        case location
        case weatherSnapshot
        case flags
        case tags
        case note
        case createdAt
        case updatedAt
        case archivedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        entryDate = try container.decode(Date.self, forKey: .entryDate)
        stress = Self.clampedMetric(try container.decode(Int.self, forKey: .stress))
        bodyDiscomfort = Self.clampedMetric(try container.decode(Int.self, forKey: .bodyDiscomfort))
        hunger = Self.clampedMetric(try container.decode(Int.self, forKey: .hunger))
        tiredness = Self.clampedMetric(try container.decode(Int.self, forKey: .tiredness))
        situationDifficulty = Self.clampedMetric(try container.decode(Int.self, forKey: .situationDifficulty))
        disregulation = Self.clampedMetric(try container.decodeIfPresent(Int.self, forKey: .disregulation) ?? 5)
        moneyAvailable = try container.decodeIfPresent(String.self, forKey: .moneyAvailable) ?? ""
        teslaBatteryPercent = try container.decodeIfPresent(Int.self, forKey: .teslaBatteryPercent)
        weedLeftPercent = try container.decodeIfPresent(Int.self, forKey: .weedLeftPercent)
        hoursSlept = try container.decodeIfPresent(Double.self, forKey: .hoursSlept)
        waterBottles = try container.decodeIfPresent(Int.self, forKey: .waterBottles)
        location = try container.decodeIfPresent(String.self, forKey: .location)?.nilIfBlank
        weatherSnapshot = try container.decodeIfPresent(MoodWeatherSnapshot.self, forKey: .weatherSnapshot)
        flags = try container.decodeIfPresent([MoodFlag].self, forKey: .flags) ?? []
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        archivedAt = try container.decodeIfPresent(Date.self, forKey: .archivedAt)
    }

    private static func clampedMetric(_ value: Int) -> Int {
        min(max(value, 0), 10)
    }

    var displayTitle: String {
        "Mood - \(entryDate.formatted(date: .abbreviated, time: .shortened))"
    }

    var averageIntensity: Double {
        Double(stress + bodyDiscomfort + hunger + tiredness + situationDifficulty) / 5.0
    }

    var isCrisis: Bool {
        flags.contains(.crisis) || tags.contains { $0.caseInsensitiveCompare(Self.crisisTag) == .orderedSame }
    }

    mutating func normalizeCrisisTag() {
        tags = normalizedMoodTags
    }

    var normalizedMoodTags: [String] {
        var normalized: [String] = []
        var seen: Set<String> = []
        for tag in tags.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !tag.isEmpty {
            let key = tag.lowercased()
            guard !seen.contains(key) else { continue }
            normalized.append(tag)
            seen.insert(key)
        }
        if flags.contains(.crisis), !seen.contains(Self.crisisTag) {
            normalized.append(Self.crisisTag)
        }
        return normalized
    }

    var searchTags: [String] {
        normalizedMoodTags + flags.map(\.rawValue)
    }
}

struct MoodLog: Identifiable, Hashable, Codable {
    var id: UUID
    var createdAt: Date
    var moodLabel: String
    var energy: Double
    var stress: Double
    var pain: Double
    var clarity: Double
    var note: String?
    var weatherSummary: String?
    var locationLabel: String?
    var moneySnapshot: String?
    var vehicleChargePercent: Double?
    var tags: [AppTag]

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        moodLabel: String,
        energy: Double,
        stress: Double,
        pain: Double,
        clarity: Double,
        note: String? = nil,
        weatherSummary: String? = nil,
        locationLabel: String? = nil,
        moneySnapshot: String? = nil,
        vehicleChargePercent: Double? = nil,
        tags: [AppTag] = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.moodLabel = moodLabel
        self.energy = Self.clampedMetric(energy)
        self.stress = Self.clampedMetric(stress)
        self.pain = Self.clampedMetric(pain)
        self.clarity = Self.clampedMetric(clarity)
        self.note = note
        self.weatherSummary = weatherSummary
        self.locationLabel = locationLabel
        self.moneySnapshot = moneySnapshot
        self.vehicleChargePercent = vehicleChargePercent
        self.tags = tags
    }

    private static func clampedMetric(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return max(0, min(1, value))
    }
}

struct EmergencyContact: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var relationship: String
    var phone: String
    var notes: String

    init(id: UUID = UUID(), name: String = "", relationship: String = "", phone: String = "", notes: String = "") {
        self.id = id
        self.name = name
        self.relationship = relationship
        self.phone = phone
        self.notes = notes
    }
}

struct EmergencyProfile: Hashable, Codable {
    var id: String
    var legalName: String
    var preferredName: String
    var allergies: String
    var medications: String
    var conditions: String
    var doctors: String
    var insurance: String
    var accessibilityNeeds: String
    var communicationNotes: String
    var crisisPlan: String
    var importantDocuments: String
    var emergencyContacts: [EmergencyContact]
    var updatedAt: Date

    static let empty = EmergencyProfile(
        id: "primary",
        legalName: "",
        preferredName: "",
        allergies: "",
        medications: "",
        conditions: "",
        doctors: "",
        insurance: "",
        accessibilityNeeds: "",
        communicationNotes: "",
        crisisPlan: "",
        importantDocuments: "",
        emergencyContacts: [],
        updatedAt: Date()
    )
}

struct SearchFilters: Hashable {
    var startDate: Date?
    var endDate: Date?
    var tag: String
    var pinnedOnly: Bool
    var urgentOnly: Bool
    var hasAttachment: Bool
    var linkedToBinder: Bool
    var unresolvedFollowUp: Bool
    var includeArchived: Bool

    static let empty = SearchFilters(
        startDate: nil,
        endDate: nil,
        tag: "",
        pinnedOnly: false,
        urgentOnly: false,
        hasAttachment: false,
        linkedToBinder: false,
        unresolvedFollowUp: false,
        includeArchived: false
    )
}

struct SearchResult: Identifiable, Hashable {
    var id: String { "\(entityKind):\(entityID.uuidString)" }
    var entityKind: String
    var entityID: UUID
    var title: String
    var snippet: String
    var tags: [String]
    var createdAt: Date?
}

struct SaveEvent: Identifiable, Hashable, Codable {
    var id: UUID
    var action: String
    var entity: EntityReference?
    var detail: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        action: String,
        entity: EntityReference? = nil,
        detail: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.action = action
        self.entity = entity
        self.detail = detail
        self.createdAt = createdAt
    }
}

struct SaveFeedback: Identifiable, Equatable {
    var id = UUID()
    var title: String
    var detail: String
    var systemImage: String
}

enum ExportPacketKind: String, CaseIterable, Identifiable {
    case emergencyCard
    case benefitPacket
    case noteSummary
    case documentChecklist
    case dailyTimeline

    var id: String { rawValue }

    var title: String {
        switch self {
        case .emergencyCard: return "Emergency Card"
        case .benefitPacket: return "Benefit Application Packet"
        case .noteSummary: return "Incident / Note Summary"
        case .documentChecklist: return "Selected Documents Checklist"
        case .dailyTimeline: return "Daily Log Timeline"
        }
    }

    var fileName: String {
        switch self {
        case .emergencyCard: return "EmergencyCard.pdf"
        case .benefitPacket: return "BenefitApplicationPacket.pdf"
        case .noteSummary: return "NoteSummary.pdf"
        case .documentChecklist: return "DocumentChecklist.pdf"
        case .dailyTimeline: return "DailyLogTimeline.pdf"
        }
    }
}

extension EntityKind {
    init?(searchIndexKind: String) {
        if let direct = EntityKind(rawValue: searchIndexKind) {
            self = direct
            return
        }
        switch searchIndexKind {
        case "application": self = .benefitApplication
        default: return nil
        }
    }

    init?(binderKind: BinderKind) {
        switch binderKind {
        case .document: self = .document
        case .contact: self = .contact
        case .benefitApplication: self = .benefitApplication
        case .appointment: self = .appointment
        case .dailyLog: self = .dailyLog
        case .emergencyCard: return nil
        }
    }

    var binderKind: BinderKind? {
        switch self {
        case .note: return nil
        case .document: return .document
        case .contact: return .contact
        case .benefitApplication: return .benefitApplication
        case .appointment: return .appointment
        case .dailyLog: return .dailyLog
        case .moodEntry, .task, .noun, .nounType, .report, .webLink: return nil
        }
    }

    var searchIndexKind: String {
        rawValue
    }
}
