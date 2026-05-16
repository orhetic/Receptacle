import AppIntents
import Foundation

enum ShortcutEntityKind: String, AppEnum {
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

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Record Type")
    static var caseDisplayRepresentations: [ShortcutEntityKind: DisplayRepresentation] = [
        .note: "Card",
        .document: "Document",
        .contact: "Contact",
        .benefitApplication: "Benefit Application",
        .appointment: "Appointment",
        .dailyLog: "Daily Log",
        .moodEntry: "Mood Entry",
        .task: "Task",
        .noun: "Thing",
        .nounType: "Thing Type",
        .report: "Report",
        .webLink: "Web Link"
    ]

    var entityKind: EntityKind {
        switch self {
        case .note: return .note
        case .document: return .document
        case .contact: return .contact
        case .benefitApplication: return .benefitApplication
        case .appointment: return .appointment
        case .dailyLog: return .dailyLog
        case .moodEntry: return .moodEntry
        case .task: return .task
        case .noun: return .noun
        case .nounType: return .nounType
        case .report: return .report
        case .webLink: return .webLink
        }
    }
}

enum ShortcutTaskPriority: String, AppEnum {
    case low
    case normal
    case high
    case urgent

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Task Priority")
    static var caseDisplayRepresentations: [ShortcutTaskPriority: DisplayRepresentation] = [
        .low: "Low",
        .normal: "Normal",
        .high: "High",
        .urgent: "Urgent"
    ]

    var taskPriority: TaskPriority {
        switch self {
        case .low: return .low
        case .normal: return .normal
        case .high: return .high
        case .urgent: return .urgent
        }
    }
}

enum ShortcutReminderRecurrence: String, AppEnum {
    case once
    case daily
    case weekly
    case weekdays

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Reminder Repeat")
    static var caseDisplayRepresentations: [ShortcutReminderRecurrence: DisplayRepresentation] = [
        .once: "Once",
        .daily: "Daily",
        .weekly: "Weekly",
        .weekdays: "Weekdays"
    ]

    var reminderRecurrence: ReminderRecurrence {
        switch self {
        case .once: return .once
        case .daily: return .daily
        case .weekly: return .weekly
        case .weekdays: return .weekdays
        }
    }
}

struct CreateFieldNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Receptacle Card"
    static var description = IntentDescription("Capture a local offline Receptacle card.")

    @Parameter(title: "Body")
    var body: String

    @Parameter(title: "Title")
    var titleText: String?

    @Parameter(title: "Tags")
    var tags: String?

    @Parameter(title: "Urgent")
    var urgent: Bool?

    @Parameter(title: "Pinned")
    var pinned: Bool?

    static var parameterSummary: some ParameterSummary {
        Summary("Create card \(\.$body)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let note = model.createNote(
            title: titleText ?? "",
            body: body,
            tagText: tags ?? "",
            isPinned: pinned ?? false,
            isUrgent: urgent ?? false
        )
        return .result(dialog: note == nil ? "No card was created." : "Receptacle card saved offline.")
    }
}

struct CreateMoodEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Mood Entry"
    static var description = IntentDescription("Create a local mood and car-life check-in.")

    @Parameter(title: "Note")
    var note: String?

    @Parameter(title: "Stress", default: 5)
    var stress: Int

    @Parameter(title: "Body Discomfort", default: 5)
    var bodyDiscomfort: Int

    @Parameter(title: "Hunger", default: 5)
    var hunger: Int

    @Parameter(title: "Tiredness", default: 5)
    var tiredness: Int

    @Parameter(title: "Situation Difficulty", default: 5)
    var situationDifficulty: Int

    @Parameter(title: "Tesla Battery Percent")
    var teslaBatteryPercent: Int?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        var entry = MoodEntry(note: note ?? "")
        entry.stress = clamped(stress)
        entry.bodyDiscomfort = clamped(bodyDiscomfort)
        entry.hunger = clamped(hunger)
        entry.tiredness = clamped(tiredness)
        entry.situationDifficulty = clamped(situationDifficulty)
        entry.teslaBatteryPercent = teslaBatteryPercent.map { min(max($0, 0), 100) }
        model.saveMoodEntry(entry)
        return .result(dialog: "Mood entry saved offline.")
    }

    private func clamped(_ value: Int) -> Int {
        min(max(value, 0), 10)
    }
}

struct CreateTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Task"
    static var description = IntentDescription("Create a local task without using the network.")

    @Parameter(title: "Title")
    var titleText: String

    @Parameter(title: "Notes")
    var notes: String?

    @Parameter(title: "Tags")
    var tags: String?

    @Parameter(title: "Due Date")
    var dueDate: Date?

    @Parameter(title: "Priority", default: .normal)
    var priority: ShortcutTaskPriority

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        model.saveTask(
            TaskItem(
                title: titleText,
                notes: notes ?? "",
                priority: priority.taskPriority,
                dueDate: dueDate,
                tags: AppModel.parseTags(tags ?? "")
            )
        )
        return .result(dialog: "Task saved offline.")
    }
}

struct CreateNounIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Thing"
    static var description = IntentDescription("Add a flexible remembered thing to the Nouns repository.")

    @Parameter(title: "Title")
    var titleText: String

    @Parameter(title: "Notes")
    var notes: String?

    @Parameter(title: "Type Name")
    var typeName: String?

    @Parameter(title: "Tags")
    var tags: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let typeID = typeName.flatMap { name in
            model.nounTypes.first {
                $0.name.localizedCaseInsensitiveCompare(name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            }?.id
        }
        model.saveNoun(
            NounEntry(
                typeID: typeID,
                title: titleText,
                body: notes ?? "",
                tags: AppModel.parseTags(tags ?? "")
            )
        )
        return .result(dialog: "Thing saved offline.")
    }
}

struct CreateReportIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Report"
    static var description = IntentDescription("Create a local report from pasted or dictated text.")

    @Parameter(title: "Title")
    var titleText: String

    @Parameter(title: "Body")
    var body: String

    @Parameter(title: "Tags")
    var tags: String?

    @Parameter(title: "Source URL")
    var sourceURL: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        model.saveReport(
            ReportEntry(
                title: titleText,
                body: body,
                reportType: "Shortcut",
                classification: .general,
                tags: AppModel.parseTags(tags ?? ""),
                sourceURL: sourceURL ?? "",
                sourceText: body
            )
        )
        return .result(dialog: "Report saved offline.")
    }
}

struct ImportLinkIntent: AppIntent {
    static var title: LocalizedStringResource = "Import Link"
    static var description = IntentDescription("Save a URL as local web-link metadata. This does not auto-fetch page content.")

    @Parameter(title: "URL")
    var urlText: String

    @Parameter(title: "Title")
    var titleText: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmedURL = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else {
            return .result(dialog: "No URL was provided.")
        }
        let normalized = trimmedURL.lowercased().hasPrefix("http") ? trimmedURL : "https://\(trimmedURL)"
        let host = URL(string: normalized)?.host(percentEncoded: false) ?? ""
        let model = AppModel.live()
        model.saveWebLink(
            WebLinkMetadata(
                url: normalized,
                normalizedURL: normalized,
                title: titleText ?? host,
                summary: "",
                siteName: host,
                fetchedAt: nil,
                status: .pending
            )
        )
        return .result(dialog: "Web link saved offline. Fetch metadata inside the app when you choose.")
    }
}

struct SearchRecordsIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Records"
    static var description = IntentDescription("Search local records without using the network.")

    @Parameter(title: "Query")
    var query: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        model.performSearch(query: query, filters: .empty)
        let titles = model.searchResults.prefix(5).map(\.title)
        let message = titles.isEmpty ? "No local matches found." : titles.joined(separator: ", ")
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

struct GetPinnedBinderItemsIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Pinned Binder Items"
    static var description = IntentDescription("List records pinned to Binder Home.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let titles = model.binderHomePinnedSummaries().prefix(6).map(\.title)
        return .result(dialog: IntentDialog(stringLiteral: titles.isEmpty ? "No Binder Home pins yet." : titles.joined(separator: ", ")))
    }
}

struct GetUpcomingTimeSensitiveItemsIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Upcoming Time-Sensitive Items"
    static var description = IntentDescription("List upcoming local binder dates and follow-ups.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let lines = model.timeSensitiveSignals(limit: 5).map { signal, summary in
            "\(summary.title): \(signal.label.displayName) \(signal.date.compactStamp)"
        }
        return .result(dialog: IntentDialog(stringLiteral: lines.isEmpty ? "No upcoming binder dates." : lines.joined(separator: "\n")))
    }
}

struct SearchTagsIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Tags"
    static var description = IntentDescription("Find local tags and record counts.")

    @Parameter(title: "Tag")
    var tag: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let needle = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        let counts = tagCounts(in: model).filter { key, _ in
            needle.isEmpty || key.localizedCaseInsensitiveContains(needle)
        }
        let lines = counts.sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            .prefix(8)
            .map { "#\($0.key): \($0.value)" }
        return .result(dialog: IntentDialog(stringLiteral: lines.isEmpty ? "No matching tags found." : lines.joined(separator: "\n")))
    }

    @MainActor
    private func tagCounts(in model: AppModel) -> [String: Int] {
        var counts: [String: Int] = [:]
        func add(_ tags: [String]) {
            for tag in tags {
                let key = tag.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty else { continue }
                counts[key, default: 0] += 1
            }
        }
        model.notes.forEach { add($0.tags) }
        model.moodEntries.forEach { add($0.tags) }
        model.tasks.forEach { add($0.tags) }
        model.nouns.forEach { add($0.tags) }
        model.reports.forEach { add($0.tags) }
        model.tagMetadata.forEach { counts[$0.name, default: 0] += 0 }
        return counts
    }
}

struct GetDueTasksIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Due Tasks"
    static var description = IntentDescription("List local incomplete tasks with due dates.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.live()
        let lines = model.tasks
            .filter { $0.status != .done && $0.dueDate != nil }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
            .prefix(8)
            .map { "\($0.displayTitle): \($0.dueDate?.compactStamp ?? "no date")" }
        return .result(dialog: IntentDialog(stringLiteral: lines.isEmpty ? "No due tasks." : lines.joined(separator: "\n")))
    }
}

struct PinUnpinItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Pin or Unpin Item"
    static var description = IntentDescription("Pin or unpin a local item from Binder Home.")

    @Parameter(title: "Type")
    var kind: ShortcutEntityKind

    @Parameter(title: "Record ID")
    var recordID: String

    @Parameter(title: "Pinned")
    var pinned: Bool

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: recordID) else {
            return .result(dialog: "Record ID was not a valid UUID.")
        }
        let model = AppModel.live()
        let entity = EntityReference(kind: kind.entityKind, itemID: id)
        model.updateDisplayStyle(entity: entity, isPinnedToBinderHome: pinned)
        return .result(dialog: pinned ? "Pinned to Binder Home." : "Unpinned from Binder Home.")
    }
}

struct MarkFollowUpIntent: AppIntent {
    static var title: LocalizedStringResource = "Mark Follow-up"
    static var description = IntentDescription("Mark a field note as needing follow-up.")

    @Parameter(title: "Note ID")
    var noteID: String

    @Parameter(title: "Needs Follow-up", default: true)
    var needsFollowUp: Bool

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: noteID) else {
            return .result(dialog: "Note ID was not a valid UUID.")
        }
        let model = AppModel.live()
        guard var note = model.notes.first(where: { $0.id == id }) else {
            return .result(dialog: "No matching note found.")
        }
        note.followUpRequired = needsFollowUp
        model.updateNote(note)
        return .result(dialog: needsFollowUp ? "Follow-up marked." : "Follow-up cleared.")
    }
}

struct ArchiveItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Archive Item"
    static var description = IntentDescription("Archive a local item. Permanent delete is not exposed to Shortcuts.")

    @Parameter(title: "Type")
    var kind: ShortcutEntityKind

    @Parameter(title: "Record ID")
    var recordID: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: recordID) else {
            return .result(dialog: "Record ID was not a valid UUID.")
        }
        let model = AppModel.live()
        model.archive(EntityReference(kind: kind.entityKind, itemID: id))
        return .result(dialog: "Item archived.")
    }
}

struct SetReminderIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Reminder"
    static var description = IntentDescription("Add a local notification reminder for an item.")

    @Parameter(title: "Type")
    var kind: ShortcutEntityKind

    @Parameter(title: "Record ID")
    var recordID: String

    @Parameter(title: "Title")
    var titleText: String

    @Parameter(title: "Date")
    var fireDate: Date

    @Parameter(title: "Repeat", default: .once)
    var recurrence: ShortcutReminderRecurrence

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: recordID) else {
            return .result(dialog: "Record ID was not a valid UUID.")
        }
        let model = AppModel.live()
        model.saveReminderRule(
            ReminderRule(
                target: EntityReference(kind: kind.entityKind, itemID: id),
                title: titleText,
                fireDate: fireDate,
                recurrence: recurrence.reminderRecurrence
            )
        )
        return .result(dialog: "Reminder saved.")
    }
}

struct CreateLinkIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Link"
    static var description = IntentDescription("Create a local link between two records.")

    @Parameter(title: "Source Type")
    var sourceKind: ShortcutEntityKind

    @Parameter(title: "Source ID")
    var sourceID: String

    @Parameter(title: "Target Type")
    var targetKind: ShortcutEntityKind

    @Parameter(title: "Target ID")
    var targetID: String

    @Parameter(title: "Note")
    var note: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let sourceUUID = UUID(uuidString: sourceID),
              let targetUUID = UUID(uuidString: targetID) else {
            return .result(dialog: "One of the record IDs was not a valid UUID.")
        }
        let model = AppModel.live()
        let saved = model.saveLink(
            source: EntityReference(kind: sourceKind.entityKind, itemID: sourceUUID),
            target: EntityReference(kind: targetKind.entityKind, itemID: targetUUID),
            relationship: .related,
            note: note ?? ""
        )
        return .result(dialog: saved ? "Link created." : "Link could not be created.")
    }
}

struct ReceptacleShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CreateFieldNoteIntent(), phrases: [
            "Create a field note in \(.applicationName)",
            "Save a note in \(.applicationName)"
        ], shortTitle: "Create Note", systemImageName: "note.text")

        AppShortcut(intent: SearchRecordsIntent(), phrases: [
            "Search \(.applicationName)"
        ], shortTitle: "Search Records", systemImageName: "magnifyingglass")

        AppShortcut(intent: CreateMoodEntryIntent(), phrases: [
            "Create a mood entry in \(.applicationName)",
            "Log my mood in \(.applicationName)"
        ], shortTitle: "Mood Entry", systemImageName: "gauge.with.dots.needle.bottom.50percent")

        AppShortcut(intent: GetUpcomingTimeSensitiveItemsIntent(), phrases: [
            "Show upcoming items in \(.applicationName)"
        ], shortTitle: "Upcoming", systemImageName: "calendar.badge.exclamationmark")

        AppShortcut(intent: CreateTaskIntent(), phrases: [
            "Create a task in \(.applicationName)"
        ], shortTitle: "Create Task", systemImageName: "checkmark.square")

        AppShortcut(intent: CreateNounIntent(), phrases: [
            "Create a thing in \(.applicationName)"
        ], shortTitle: "Create Thing", systemImageName: "cube.box")

        AppShortcut(intent: CreateReportIntent(), phrases: [
            "Create a report in \(.applicationName)"
        ], shortTitle: "Create Report", systemImageName: "doc.text.image")

        AppShortcut(intent: ImportLinkIntent(), phrases: [
            "Import a link in \(.applicationName)"
        ], shortTitle: "Import Link", systemImageName: "link.badge.plus")

        AppShortcut(intent: GetDueTasksIntent(), phrases: [
            "Show due tasks in \(.applicationName)"
        ], shortTitle: "Due Tasks", systemImageName: "bell.badge")

        AppShortcut(intent: SetReminderIntent(), phrases: [
            "Set a reminder in \(.applicationName)"
        ], shortTitle: "Set Reminder", systemImageName: "bell.badge")
    }
}
