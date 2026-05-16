import Foundation

private extension ItemAccentColor {
    var atlaslaTintName: String? {
        switch self {
        case .none:
            return nil
        case .blue:
            return "blue"
        case .green:
            return "green"
        case .orange:
            return "amber"
        case .red:
            return "coral"
        case .purple:
            return "purple"
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var notes: [FieldNote] = []
    @Published private(set) var documents: [BinderDocument] = []
    @Published private(set) var contacts: [BinderContact] = []
    @Published private(set) var applications: [BenefitApplication] = []
    @Published private(set) var appointments: [AppointmentRecord] = []
    @Published private(set) var dailyLogs: [DailyLog] = []
    @Published private(set) var moodEntries: [MoodEntry] = []
    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var reminderRules: [ReminderRule] = []
    @Published private(set) var nounTypes: [NounType] = []
    @Published private(set) var nouns: [NounEntry] = []
    @Published private(set) var reports: [ReportEntry] = []
    @Published private(set) var webLinks: [WebLinkMetadata] = []
    @Published private(set) var tagMetadata: [TagMetadata] = []
    @Published var customizationSettings: AppCustomizationSettings = .default
    @Published var emergencyProfile: EmergencyProfile = .empty
    @Published private(set) var attachments: [NoteAttachment] = []
    @Published private(set) var recordLinks: [RecordLink] = []
    @Published private(set) var displayStyles: [String: ItemDisplayStyle] = [:]
    @Published private(set) var dateSignals: [EntityDateSignal] = []
    @Published private(set) var saveEvents: [SaveEvent] = []
    @Published private(set) var lifetimeRecordInputs: Int
    @Published var searchResults: [SearchResult] = []
    @Published var generatedExportURL: URL?
    @Published var generatedArchiveURL: URL?
    @Published var archiveImportResult: AppArchiveImportResult?
    @Published var saveFeedback: SaveFeedback?
    @Published var errorMessage: String?

    let store: SQLiteStore
    let attachmentStore: AttachmentStore
    let assistiveService: AssistiveOrganizingService
    let ocrService: OCRService
    let pdfService: PDFExportService
    let archiveService: AppArchiveService
    let appLockService: AppLockService
    private static let lifetimeRecordInputsKey = "lifetimeRecordInputs"
    private var linkIndex: [String: [RecordLink]] = [:]
    private var entitySummaryIndex: [String: EntitySummary] = [:]
    private var entitySummaryKindIndex: [EntityKind: [EntitySummary]] = [:]
    private var taskOverlayIndex: [String: TaskItem] = [:]

    init(
        store: SQLiteStore,
        attachmentStore: AttachmentStore,
        assistiveService: AssistiveOrganizingService = LocalRulesAssistiveService(),
        ocrService: OCRService = ManualOCRService(),
        pdfService: PDFExportService = PDFExportService(),
        archiveService: AppArchiveService = AppArchiveService(),
        appLockService: AppLockService = AppLockService()
    ) {
        self.store = store
        self.attachmentStore = attachmentStore
        self.assistiveService = assistiveService
        self.ocrService = ocrService
        self.pdfService = pdfService
        self.archiveService = archiveService
        self.appLockService = appLockService
        lifetimeRecordInputs = UserDefaults.standard.integer(forKey: Self.lifetimeRecordInputsKey)
        refresh()
        seedLifetimeRecordInputsIfNeeded()
    }

    static func live() -> AppModel {
        var primaryStorageError: Error?
        do {
            let store = try SQLiteStore.live()
            let attachments = try AttachmentStore.live(databaseDirectory: store.directory)
            return AppModel(store: store, attachmentStore: attachments)
        } catch {
            primaryStorageError = error
        }

        do {
            let fallbackStore = try SQLiteStore.temporary()
            let fallbackAttachments = try AttachmentStore.temporary()
            let model = AppModel(store: fallbackStore, attachmentStore: fallbackAttachments)
            model.errorMessage = "Using temporary storage because local storage could not open: \(primaryStorageError?.localizedDescription ?? "Unknown error")"
            return model
        } catch {
            preconditionFailure("Receptacle could not open primary or temporary storage: \(error.localizedDescription)")
        }
    }

    func refresh(filters: SearchFilters = .empty) {
        do {
            notes = try store.fetchNotes(filters: filters)
            documents = try store.fetchDocuments()
            contacts = try store.fetchContacts()
            applications = try store.fetchApplications()
            appointments = try store.fetchAppointments()
            dailyLogs = try store.fetchDailyLogs()
            moodEntries = try store.fetchMoodEntries()
            tasks = try store.fetchTasks()
            reminderRules = try store.fetchReminderRules()
            nounTypes = try store.fetchNounTypes()
            nouns = try store.fetchNouns()
            reports = try store.fetchReports()
            webLinks = try store.fetchWebLinks()
            tagMetadata = try store.fetchTagMetadata()
            customizationSettings = try store.fetchCustomizationSettings()
            emergencyProfile = try store.fetchEmergencyProfile()
            attachments = try store.fetchAttachments()
            recordLinks = try store.fetchRecordLinks()
            displayStyles = Dictionary(
                uniqueKeysWithValues: try store.fetchDisplayStyles().map { ($0.entity.stableID, $0) }
            )
            dateSignals = try store.fetchEntityDateSignals()
            saveEvents = try store.fetchSaveEvents()
            rebuildEntityIndexes()
            writeWidgetSnapshot()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func createNote(
        title: String,
        body: String,
        tagText: String,
        isPinned: Bool,
        isUrgent: Bool,
        location: String = "",
        mood: String = "",
        followUpRequired: Bool = false,
        pendingAttachments: [PendingAttachment] = []
    ) -> FieldNote? {
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty || !pendingAttachments.isEmpty else { return nil }

        do {
            let note = FieldNote(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                body: trimmedBody,
                tags: Self.parseTags(tagText),
                isPinned: isPinned,
                isUrgent: isUrgent,
                location: location,
                mood: mood,
                followUpRequired: followUpRequired
            )
            try store.upsertNote(note)
            for pending in pendingAttachments {
                let attachment = try attachmentStore.save(pending, ownerKind: .note, ownerID: note.id)
                try store.upsertAttachment(attachment)
            }
            incrementLifetimeRecordInputs()
            refresh()
            recordSave(
                action: "Saved field note",
                entity: EntityReference(kind: .note, itemID: note.id),
                detail: note.displayTitle,
                systemImage: "checkmark.circle.fill"
            )
            return note
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func updateNote(_ note: FieldNote) {
        do {
            var updated = note
            updated.updatedAt = Date()
            try store.upsertNote(updated)
            refresh()
            recordSave(
                action: "Updated field note",
                entity: EntityReference(kind: .note, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: "checkmark.circle.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func attachments(for ownerID: UUID) -> [NoteAttachment] {
        attachments.filter { $0.ownerID == ownerID }
    }

    func attachment(id: UUID?) -> NoteAttachment? {
        guard let id else { return nil }
        return attachments.first { $0.id == id }
    }

    func fileURL(for attachment: NoteAttachment) -> URL {
        attachmentStore.url(for: attachment)
    }

    func entity(for note: FieldNote) -> EntityReference {
        EntityReference(kind: .note, itemID: note.id)
    }

    func entity(for document: BinderDocument) -> EntityReference {
        EntityReference(kind: .document, itemID: document.id)
    }

    func entity(for contact: BinderContact) -> EntityReference {
        EntityReference(kind: .contact, itemID: contact.id)
    }

    func entity(for application: BenefitApplication) -> EntityReference {
        EntityReference(kind: .benefitApplication, itemID: application.id)
    }

    func entity(for appointment: AppointmentRecord) -> EntityReference {
        EntityReference(kind: .appointment, itemID: appointment.id)
    }

    func entity(for log: DailyLog) -> EntityReference {
        EntityReference(kind: .dailyLog, itemID: log.id)
    }

    func entity(for entry: MoodEntry) -> EntityReference {
        EntityReference(kind: .moodEntry, itemID: entry.id)
    }

    func entity(for task: TaskItem) -> EntityReference {
        EntityReference(kind: .task, itemID: task.id)
    }

    func entity(for type: NounType) -> EntityReference {
        EntityReference(kind: .nounType, itemID: type.id)
    }

    func entity(for noun: NounEntry) -> EntityReference {
        EntityReference(kind: .noun, itemID: noun.id)
    }

    func entity(for report: ReportEntry) -> EntityReference {
        EntityReference(kind: .report, itemID: report.id)
    }

    func entity(for link: WebLinkMetadata) -> EntityReference {
        EntityReference(kind: .webLink, itemID: link.id)
    }

    func displayStyle(for entity: EntityReference) -> ItemDisplayStyle {
        displayStyles[entity.stableID] ?? .default(for: entity)
    }

    func systemImageName(for entity: EntityReference) -> String {
        let styleIcon = displayStyle(for: entity).systemImageName.trimmingCharacters(in: .whitespacesAndNewlines)
        return styleIcon.isEmpty ? entity.kind.defaultSystemImageName : styleIcon
    }

    func links(for entity: EntityReference) -> [RecordLink] {
        linkIndex[entity.stableID] ?? []
    }

    func linkedSummaries(for entity: EntityReference) -> [(RecordLink, EntitySummary)] {
        links(for: entity).compactMap { link in
            let other = link.source == entity ? link.target : link.source
            guard let summary = entitySummary(for: other) else { return nil }
            return (link, summary)
        }
    }

    func entitySummary(for entity: EntityReference) -> EntitySummary? {
        decoratedSummary(entitySummaryIndex[entity.stableID])
    }

    func entitySummaries(kind: EntityKind, query: String, excluding excluded: EntityReference, includeArchived: Bool = false) -> [EntitySummary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return summaries(for: kind, includeArchived: includeArchived)
            .filter { $0.reference != excluded }
            .filter { summary in
                guard !trimmed.isEmpty else { return true }
                return summary.title.localizedCaseInsensitiveContains(trimmed)
                    || summary.subtitle.localizedCaseInsensitiveContains(trimmed)
                    || summary.detail.localizedCaseInsensitiveContains(trimmed)
            }
            .compactMap(decoratedSummary)
    }

    func allEntitySummaries(query: String = "", includeArchived: Bool = true) -> [EntitySummary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return EntityKind.allCases
            .flatMap { summaries(for: $0, includeArchived: includeArchived) }
            .filter { summary in
                guard !trimmed.isEmpty else { return true }
                return summary.title.localizedCaseInsensitiveContains(trimmed)
                    || summary.subtitle.localizedCaseInsensitiveContains(trimmed)
                    || summary.detail.localizedCaseInsensitiveContains(trimmed)
            }
            .compactMap(decoratedSummary)
    }

    @discardableResult
    func saveLink(source: EntityReference, target: EntityReference, relationship: LinkRelationship, note: String) -> Bool {
        do {
            try store.upsertRecordLink(
                RecordLink(
                    source: source,
                    target: target,
                    relationship: relationship,
                    note: note.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
            refresh()
            recordSave(
                action: "Saved link",
                entity: source,
                detail: relationship.rawValue,
                systemImage: "link.circle.fill"
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func updateLink(_ link: RecordLink) -> Bool {
        do {
            var updated = link
            updated.note = updated.note.trimmingCharacters(in: .whitespacesAndNewlines)
            try store.upsertRecordLink(updated)
            refresh()
            recordSave(
                action: "Updated link",
                entity: updated.source,
                detail: updated.relationship.rawValue,
                systemImage: "link.circle.fill"
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func deleteLink(_ link: RecordLink) {
        do {
            try store.deleteRecordLink(id: link.id)
            refresh()
            recordSave(
                action: "Removed link",
                entity: link.source,
                detail: link.relationship.rawValue,
                systemImage: "link.badge.minus"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateDisplayStyle(
        entity: EntityReference,
        titleStyle: TitleTextStyle? = nil,
        accentColor: ItemAccentColor? = nil,
        rowDensity: RowDensity? = nil,
        systemImageName: String? = nil,
        isPinnedToBinderHome: Bool? = nil,
        isPinnedInSection: Bool? = nil,
        fancyBackgroundAttachmentID: UUID? = nil,
        clearFancyBackground: Bool = false,
        fancyGradientStart: ColorComponents? = nil,
        fancyGradientEnd: ColorComponents? = nil,
        usesFancyGradient: Bool? = nil
    ) {
        do {
            var style = displayStyle(for: entity)
            if let titleStyle { style.titleStyle = titleStyle }
            if let accentColor { style.accentColor = accentColor }
            if let rowDensity { style.rowDensity = rowDensity }
            if let systemImageName { style.systemImageName = systemImageName }
            if let isPinnedToBinderHome { style.isPinnedToBinderHome = isPinnedToBinderHome }
            if let isPinnedInSection { style.isPinnedInSection = isPinnedInSection }
            if clearFancyBackground {
                style.fancyBackgroundAttachmentID = nil
            } else if let fancyBackgroundAttachmentID {
                style.fancyBackgroundAttachmentID = fancyBackgroundAttachmentID
            }
            if let fancyGradientStart { style.fancyGradientStart = fancyGradientStart }
            if let fancyGradientEnd { style.fancyGradientEnd = fancyGradientEnd }
            if let usesFancyGradient { style.usesFancyGradient = usesFancyGradient }
            style.updatedAt = Date()
            try store.upsertDisplayStyle(style)
            refresh()
            recordSave(
                action: "Updated display style",
                entity: entity,
                detail: [style.titleStyle.displayName, style.accentColor.displayName, style.rowDensity.displayName, style.systemImageName].filter { !$0.isEmpty }.joined(separator: " / "),
                systemImage: "paintpalette.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleBinderHomePin(_ entity: EntityReference) {
        let current = displayStyle(for: entity).isPinnedToBinderHome
        updateDisplayStyle(entity: entity, isPinnedToBinderHome: !current)
    }

    func toggleSectionPin(_ entity: EntityReference) {
        let current = displayStyle(for: entity).isPinnedInSection
        updateDisplayStyle(entity: entity, isPinnedInSection: !current)
    }

    @discardableResult
    func perform(_ action: EntityActionKind, on entities: [EntityReference]) -> EntityMutationResult {
        let unique = Array(Dictionary(grouping: entities, by: \.stableID).compactMap { $0.value.first })
        guard !unique.isEmpty else {
            let result = EntityMutationResult.failure("No items selected.")
            errorMessage = result.message
            return result
        }

        switch action {
        case .copySummary:
            let text = unique.compactMap { entity in
                entitySummary(for: entity).map { "\($0.title)\n\($0.subtitle)\n\($0.detail)" }
            }
            .joined(separator: "\n\n---\n\n")
            let result = EntityMutationResult.success("Copied \(unique.count) summaries.", affectedCount: unique.count, pasteboardText: text)
            publishMutationFeedback(result, action: action)
            return result

        case .copyWikilink:
            let text = unique.compactMap { entity in
                entitySummary(for: entity)?.title
                    .replacingOccurrences(of: "[[", with: "")
                    .replacingOccurrences(of: "]]", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }
            .map { "[[\($0)]]" }
            .joined(separator: "\n")
            let result = EntityMutationResult.success("Copied \(unique.count) wikilinks.", affectedCount: unique.count, pasteboardText: text)
            publishMutationFeedback(result, action: action)
            return result

        case .pin:
            unique.forEach(toggleBinderHomePin)
        case .archive:
            unique.forEach(archive)
        case .restore:
            unique.forEach(restore)
        case .duplicate:
            unique.forEach(duplicate)
        case .createTask:
            unique.forEach(createTaskFromEntity)
        case .markTaskOpen:
            unique.forEach { configureTaskOverlay(for: $0, status: .next) }
        case .markTaskDone:
            unique.forEach { configureTaskOverlay(for: $0, status: .done) }
        case .markTaskCanceled:
            unique.forEach { configureTaskOverlay(for: $0, status: .canceled) }
        case .markTaskSupport:
            unique.forEach { configureTaskOverlay(for: $0, status: .next, includesSupport: true) }
        case .remindTomorrow:
            unique.forEach(createReminderFromEntity)
        case .compactDensity:
            unique.forEach { updateDisplayStyle(entity: $0, rowDensity: .compact) }
        case .normalDensity:
            unique.forEach { updateDisplayStyle(entity: $0, rowDensity: .normal) }
        case .blueAccent:
            unique.forEach { updateDisplayStyle(entity: $0, accentColor: .blue) }
        case .greenAccent:
            unique.forEach { updateDisplayStyle(entity: $0, accentColor: .green) }
        case .orangeAccent:
            unique.forEach { updateDisplayStyle(entity: $0, accentColor: .orange) }
        case .markPermanent:
            unique.forEach { markNote($0, tag: "permanent") }
        case .markSource:
            unique.forEach { markNote($0, tag: "source") }
        case .delete:
            unique.forEach(delete)
        }

        let message = "\(action.title) applied to \(unique.count) item\(unique.count == 1 ? "" : "s")."
        let result = EntityMutationResult.success(message, affectedCount: unique.count)
        publishMutationFeedback(result, action: action)
        return result
    }

    @discardableResult
    func perform(_ action: EntityActionKind, on entity: EntityReference) -> EntityMutationResult {
        perform(action, on: [entity])
    }

    private func publishMutationFeedback(_ result: EntityMutationResult, action: EntityActionKind) {
        if result.succeeded {
            saveFeedback = SaveFeedback(title: action.title, detail: result.message, systemImage: action.systemImage)
        } else {
            errorMessage = result.message
        }
    }

    private func createTaskFromEntity(_ entity: EntityReference) {
        configureTaskOverlay(for: entity, status: .next)
    }

    private func configureTaskOverlay(for entity: EntityReference, status: TaskStatus, includesSupport: Bool = false) {
        let summary = entitySummary(for: entity)
        let taskTags = taskOverlayTags(for: entity, status: status, includesSupport: includesSupport)
        if entity.kind == .task, var directTask = tasks.first(where: { $0.id == entity.itemID }) {
            directTask.status = status
            directTask.completedAt = status == .done ? (directTask.completedAt ?? Date()) : nil
            directTask.tags = mergedTaskTags(directTask.tags, overlayTags: taskTags)
            directTask.updatedAt = Date()
            saveTask(directTask)
        } else if var existing = taskForOwner(entity) {
            existing.status = status
            existing.completedAt = status == .done ? (existing.completedAt ?? Date()) : nil
            existing.tags = mergedTaskTags(existing.tags, overlayTags: taskTags)
            existing.updatedAt = Date()
            saveTask(existing)
        } else {
            saveTask(
                TaskItem(
                    title: summary?.title ?? "Follow up \(entity.kind.displayName)",
                    notes: "Created from \(entity.kind.displayName).",
                    status: status,
                    completedAt: status == .done ? Date() : nil,
                    tags: taskTags,
                    owner: entity
                )
            )
        }
        addTaskTags(taskTags, to: entity)
    }

    private func createReminderFromEntity(_ entity: EntityReference) {
        let summary = entitySummary(for: entity)
        saveReminderRule(
            ReminderRule(
                target: entity,
                title: summary?.title ?? "Review \(entity.kind.displayName)",
                fireDate: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
            )
        )
    }

    private func taskForOwner(_ entity: EntityReference) -> TaskItem? {
        tasks
            .filter { $0.owner == entity && $0.archivedAt == nil }
            .sorted { $0.updatedAt > $1.updatedAt }
            .first
    }

    private func taskOverlayTags(for entity: EntityReference, status: TaskStatus, includesSupport: Bool) -> [String] {
        TaskOverlayTag.tags(for: status, includesSupport: includesSupport) + [entity.kind.rawValue]
    }

    private func mergedTaskTags(_ existing: [String], overlayTags: [String]) -> [String] {
        let removedState = existing.filter { tag in
            !TaskOverlayTag.stateTags.contains { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }
        }
        return AppModel.parseTags((removedState + overlayTags).joined(separator: ", "))
    }

    private func addTaskTags(_ tags: [String], to entity: EntityReference) {
        switch entity.kind {
        case .note:
            guard var note = notes.first(where: { $0.id == entity.itemID }) else { return }
            note.tags = mergedTaskTags(note.tags, overlayTags: tags)
            updateNote(note)
        case .moodEntry:
            guard var entry = moodEntries.first(where: { $0.id == entity.itemID }) else { return }
            entry.tags = mergedTaskTags(entry.tags, overlayTags: tags)
            saveMoodEntry(entry)
        case .task:
            guard var task = tasks.first(where: { $0.id == entity.itemID }) else { return }
            task.tags = mergedTaskTags(task.tags, overlayTags: tags)
            task.status = tags.contains { $0.localizedCaseInsensitiveCompare(TaskOverlayTag.done) == .orderedSame } ? .done : task.status
            task.completedAt = task.status == .done ? (task.completedAt ?? Date()) : task.completedAt
            saveTask(task)
        case .nounType:
            guard var type = nounTypes.first(where: { $0.id == entity.itemID }) else { return }
            type.defaultTags = mergedTaskTags(type.defaultTags, overlayTags: tags)
            saveNounType(type)
        case .noun:
            guard var noun = nouns.first(where: { $0.id == entity.itemID }) else { return }
            noun.tags = mergedTaskTags(noun.tags, overlayTags: tags)
            saveNoun(noun)
        case .report:
            guard var report = reports.first(where: { $0.id == entity.itemID }) else { return }
            report.tags = mergedTaskTags(report.tags, overlayTags: tags)
            saveReport(report)
        case .document, .contact, .benefitApplication, .appointment, .dailyLog, .webLink:
            break
        }
    }

    private func markNote(_ entity: EntityReference, tag: String) {
        guard entity.kind == .note, let note = notes.first(where: { $0.id == entity.itemID }) else { return }
        var updated = note
        if !updated.tags.contains(where: { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }) {
            updated.tags.append(tag)
        }
        updateNote(updated)
    }

    func binderHomePinnedSummaries() -> [EntitySummary] {
        displayStyles.values
            .filter { $0.isPinnedToBinderHome && $0.entity.kind != .note }
            .compactMap { entitySummary(for: $0.entity) }
            .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    func recentBinderSummaries(limit: Int = 10) -> [EntitySummary] {
        [EntityKind.document, .benefitApplication, .contact, .appointment, .dailyLog]
            .flatMap { entitySummaries(kind: $0, query: "", excluding: EntityReference(kind: .note, itemID: UUID())) }
            .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
            .prefix(limit)
            .map { $0 }
    }

    func timeSensitiveSignals(limit: Int = 12) -> [(EntityDateSignal, EntitySummary)] {
        let actionableLabels: Set<EntityDateLabel> = [.appointment, .deadline, .expiration, .submitted, .followUp, .logDate]
        return Array(dateSignals
            .filter { !$0.isCompleted && $0.entity.kind != .note && actionableLabels.contains($0.label) }
            .compactMap { signal -> (EntityDateSignal, EntitySummary)? in
                guard let summary = entitySummary(for: signal.entity), !summary.isArchived else { return nil }
                return (signal, summary)
            }
            .sorted { lhs, rhs -> Bool in
                abs(lhs.0.date.timeIntervalSinceNow) < abs(rhs.0.date.timeIntervalSinceNow)
            }
            .prefix(limit))
    }

    func archive(_ entity: EntityReference) {
        do {
            let ownedAttachmentIDs = attachments(for: entity.itemID).map(\.id)
            try store.archiveEntity(entity)
            refresh()
            removeSearchResults(for: entity, ownedAttachmentIDs: ownedAttachmentIDs)
            recordSave(action: "Archived item", entity: entity, detail: entity.kind.displayName, systemImage: "archivebox.fill")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restore(_ entity: EntityReference) {
        do {
            try store.restoreEntity(entity)
            refresh()
            recordSave(action: "Restored item", entity: entity, detail: entity.kind.displayName, systemImage: "arrow.uturn.backward.circle.fill")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ entity: EntityReference) {
        do {
            let ownedAttachmentIDs = attachments(for: entity.itemID).map(\.id)
            for attachment in attachments(for: entity.itemID) {
                attachmentStore.delete(attachment)
            }
            try store.deleteEntity(entity)
            refresh()
            removeSearchResults(for: entity, ownedAttachmentIDs: ownedAttachmentIDs)
            recordSave(action: "Deleted item", entity: nil, detail: entity.kind.displayName, systemImage: "trash.circle.fill")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func duplicate(_ entity: EntityReference) {
        switch entity.kind {
        case .note:
            guard let source = notes.first(where: { $0.id == entity.itemID }) else { return }
            createNote(
                title: "\(source.displayTitle) Copy",
                body: source.body,
                tagText: source.tags.joined(separator: ", "),
                isPinned: false,
                isUrgent: source.isUrgent,
                location: source.location,
                mood: source.mood,
                followUpRequired: source.followUpRequired
            )
        case .document:
            guard var copy = documents.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.title = "\(copy.title) Copy"
            copy.attachmentID = nil
            copy.linkedApplicationID = nil
            copy.linkedContactID = nil
            copy.sourceNoteID = nil
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveDocument(copy)
        case .contact:
            guard var copy = contacts.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.name = "\(copy.name) Copy"
            copy.sourceNoteID = nil
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveContact(copy)
        case .benefitApplication:
            guard var copy = applications.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.programName = "\(copy.programName) Copy"
            copy.sourceNoteID = nil
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveApplication(copy)
        case .appointment:
            guard var copy = appointments.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.title = "\(copy.title) Copy"
            copy.sourceNoteID = nil
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveAppointment(copy)
        case .dailyLog:
            guard var copy = dailyLogs.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.summary = "\(copy.summary) Copy"
            copy.sourceNoteID = nil
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveDailyLog(copy)
        case .moodEntry:
            guard var copy = moodEntries.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.entryDate = Date()
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveMoodEntry(copy)
        case .task:
            guard var copy = tasks.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.title = "\(copy.displayTitle) Copy"
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveTask(copy)
        case .nounType:
            guard var copy = nounTypes.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.name = "\(copy.displayTitle) Copy"
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveNounType(copy)
        case .noun:
            guard var copy = nouns.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.title = "\(copy.displayTitle) Copy"
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveNoun(copy)
        case .report:
            guard var copy = reports.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.title = "\(copy.displayTitle) Copy"
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveReport(copy)
        case .webLink:
            guard var copy = webLinks.first(where: { $0.id == entity.itemID }) else { return }
            copy.id = UUID()
            copy.createdAt = Date()
            copy.updatedAt = Date()
            copy.archivedAt = nil
            saveWebLink(copy)
        }
    }

    func suggestedTags(for text: String) -> [String] {
        assistiveService.suggestTags(for: text)
    }

    func convertToChecklist(note: FieldNote) {
        var updated = note
        updated.checklistItems = assistiveService.checklistItems(from: note.body)
        updated.updatedAt = Date()
        updateNote(updated)
        recordSave(
            action: "Saved checklist",
            entity: EntityReference(kind: .note, itemID: note.id),
            detail: note.displayTitle,
            systemImage: "checklist.checked"
        )
    }

    func updateChecklist(note: FieldNote, item: ChecklistItem, isDone: Bool) {
        var updated = note
        updated.checklistItems = note.checklistItems.map {
            guard $0.id == item.id else { return $0 }
            return ChecklistItem(id: $0.id, title: $0.title, isDone: isDone)
        }
        updated.updatedAt = Date()
        updateNote(updated)
    }

    func formalSummary(for note: FieldNote) -> String {
        assistiveService.formalSummary(from: note.body)
    }

    func callScript(for note: FieldNote) -> String {
        assistiveService.callScript(from: note.body)
    }

    func saveGeneratedNote(title: String, body: String, tags: [String]) {
        createNote(
            title: title,
            body: body,
            tagText: tags.joined(separator: ", "),
            isPinned: false,
            isUrgent: false
        )
    }

    func promote(note: FieldNote, to kind: BinderKind) {
        do {
            var linkedNote = note
            var createdBinderRecord = false
            switch kind {
            case .document:
                let firstAttachment = attachments(for: note.id).first?.id
                let document = assistiveService.documentDraft(from: note, attachmentID: firstAttachment)
                try store.upsertDocument(document)
                createdBinderRecord = true
                linkedNote.linkedBinderKind = .document
                linkedNote.linkedBinderID = document.id
                try linkPromotedNote(noteID: note.id, target: EntityReference(kind: .document, itemID: document.id))

            case .contact:
                let contact = assistiveService.contactDraft(from: note)
                try store.upsertContact(contact)
                createdBinderRecord = true
                linkedNote.linkedBinderKind = .contact
                linkedNote.linkedBinderID = contact.id
                try linkPromotedNote(noteID: note.id, target: EntityReference(kind: .contact, itemID: contact.id))

            case .benefitApplication:
                let application = assistiveService.applicationDraft(from: note)
                try store.upsertApplication(application)
                createdBinderRecord = true
                linkedNote.linkedBinderKind = .benefitApplication
                linkedNote.linkedBinderID = application.id
                try linkPromotedNote(noteID: note.id, target: EntityReference(kind: .benefitApplication, itemID: application.id))

            case .appointment:
                let appointment = assistiveService.appointmentDraft(from: note)
                try store.upsertAppointment(appointment)
                createdBinderRecord = true
                linkedNote.linkedBinderKind = .appointment
                linkedNote.linkedBinderID = appointment.id
                try linkPromotedNote(noteID: note.id, target: EntityReference(kind: .appointment, itemID: appointment.id))

            case .dailyLog:
                let dailyLog = assistiveService.dailyLogDraft(from: note)
                try store.upsertDailyLog(dailyLog)
                createdBinderRecord = true
                linkedNote.linkedBinderKind = .dailyLog
                linkedNote.linkedBinderID = dailyLog.id
                try linkPromotedNote(noteID: note.id, target: EntityReference(kind: .dailyLog, itemID: dailyLog.id))

            case .emergencyCard:
                var profile = emergencyProfile
                let lower = note.body.lowercased()
                if lower.contains("allerg") {
                    profile.allergies = append(note.body, to: profile.allergies)
                } else if lower.contains("medication") || lower.contains("medicine") {
                    profile.medications = append(note.body, to: profile.medications)
                } else if lower.contains("doctor") || lower.contains("insurance") {
                    profile.doctors = append(note.body, to: profile.doctors)
                } else {
                    profile.communicationNotes = append(note.body, to: profile.communicationNotes)
                }
                profile.updatedAt = Date()
                try store.upsertEmergencyProfile(profile)
                linkedNote.linkedBinderKind = .emergencyCard
                linkedNote.linkedBinderID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")
            }

            linkedNote.updatedAt = Date()
            try store.upsertNote(linkedNote)
            if createdBinderRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Promoted note",
                entity: EntityReference(kind: .note, itemID: note.id),
                detail: kind.displayName,
                systemImage: "arrow.up.doc.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveDocument(_ document: BinderDocument) {
        saveDocument(document, pendingAttachments: [])
    }

    func saveDocument(_ document: BinderDocument, pendingAttachments: [PendingAttachment]) {
        do {
            var updated = document
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchDocument(id: updated.id) == nil
            let oldAttachmentID = updated.attachmentID
            if let pending = pendingAttachments.first {
                let attachment = try attachmentStore.save(pending, ownerKind: .document, ownerID: updated.id)
                try store.upsertAttachment(attachment)
                updated.attachmentID = attachment.id
            }
            try store.upsertDocument(updated)
            if let oldAttachmentID,
               oldAttachmentID != updated.attachmentID,
               let oldAttachment = attachments.first(where: { $0.id == oldAttachmentID }) {
                attachmentStore.delete(oldAttachment)
                try store.deleteAttachment(id: oldAttachment.id)
            }
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved document",
                entity: EntityReference(kind: .document, itemID: updated.id),
                detail: updated.title.isEmpty ? "Untitled document" : updated.title,
                systemImage: "doc.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveContact(_ contact: BinderContact) {
        do {
            var updated = contact
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchContact(id: updated.id) == nil
            try store.upsertContact(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved contact",
                entity: EntityReference(kind: .contact, itemID: updated.id),
                detail: updated.name.isEmpty ? "Unnamed contact" : updated.name,
                systemImage: "person.crop.circle.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveApplication(_ application: BenefitApplication) {
        do {
            var updated = application
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchApplication(id: updated.id) == nil
            try store.upsertApplication(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved application",
                entity: EntityReference(kind: .benefitApplication, itemID: updated.id),
                detail: updated.programName.isEmpty ? "Untitled application" : updated.programName,
                systemImage: "building.columns.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveAppointment(_ appointment: AppointmentRecord) {
        do {
            var updated = appointment
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchAppointment(id: updated.id) == nil
            try store.upsertAppointment(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved appointment",
                entity: EntityReference(kind: .appointment, itemID: updated.id),
                detail: updated.title.isEmpty ? "Untitled appointment" : updated.title,
                systemImage: "calendar.badge.checkmark"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveDailyLog(_ log: DailyLog) {
        do {
            var updated = log
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchDailyLog(id: updated.id) == nil
            try store.upsertDailyLog(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved daily log",
                entity: EntityReference(kind: .dailyLog, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: "calendar.day.timeline.left"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveMoodEntry(_ entry: MoodEntry) {
        do {
            var updated = entry
            updated.updatedAt = Date()
            updated.normalizeCrisisTag()
            let isNewRecord = try store.fetchMoodEntry(id: updated.id) == nil
            try store.upsertMoodEntry(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved mood entry",
                entity: EntityReference(kind: .moodEntry, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: "gauge.with.dots.needle.bottom.50percent"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveTask(_ task: TaskItem) {
        do {
            var updated = task
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchTask(id: updated.id) == nil
            try store.upsertTask(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved task",
                entity: EntityReference(kind: .task, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: CommandCenterIcon.task.rawValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveReminderRule(_ rule: ReminderRule) {
        do {
            var updated = rule
            updated.normalizeWindow()
            updated.lastScheduledAt = Date()
            updated.updatedAt = Date()
            try store.upsertReminderRule(updated)
            refresh()
            ReminderScheduler.schedule(updated)
            recordSave(
                action: "Saved reminder",
                entity: updated.target,
                detail: updated.displayTitle,
                systemImage: CommandCenterIcon.reminder.rawValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteReminderRule(id: UUID) {
        do {
            try store.deleteReminderRule(id: id)
            refresh()
            ReminderScheduler.cancel(id: id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveNounType(_ type: NounType) {
        do {
            var updated = type
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchNounType(id: updated.id) == nil
            try store.upsertNounType(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved thing type",
                entity: EntityReference(kind: .nounType, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: updated.iconName.isEmpty ? CommandCenterIcon.nounType.rawValue : updated.iconName
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveNoun(_ noun: NounEntry) {
        do {
            var updated = noun
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchNoun(id: updated.id) == nil
            try store.upsertNoun(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved thing",
                entity: EntityReference(kind: .noun, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: updated.iconName.isEmpty ? CommandCenterIcon.noun.rawValue : updated.iconName
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveReport(_ report: ReportEntry) {
        do {
            var updated = report
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchReport(id: updated.id) == nil
            try store.upsertReport(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved report",
                entity: EntityReference(kind: .report, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: CommandCenterIcon.report.rawValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveWebLink(_ link: WebLinkMetadata) {
        do {
            var updated = link
            updated.updatedAt = Date()
            let isNewRecord = try store.fetchWebLink(id: updated.id) == nil
            try store.upsertWebLink(updated)
            if isNewRecord {
                incrementLifetimeRecordInputs()
            }
            refresh()
            recordSave(
                action: "Saved web link",
                entity: EntityReference(kind: .webLink, itemID: updated.id),
                detail: updated.displayTitle,
                systemImage: CommandCenterIcon.webLink.rawValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveTagMetadata(_ tag: TagMetadata) {
        do {
            var updated = tag
            updated.updatedAt = Date()
            try store.upsertTagMetadata(updated)
            refresh()
            recordSave(action: "Saved tag", entity: nil, detail: updated.name, systemImage: CommandCenterIcon.tag.rawValue)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var atlaslaTagCloud: [AppTag] {
        let observed = observedAtlaslaTags()
        var metadataByNormalized: [String: TagMetadata] = [:]

        for metadata in tagMetadata {
            metadataByNormalized[metadata.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = metadata
            for alias in metadata.aliases {
                let normalizedAlias = alias.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !normalizedAlias.isEmpty else { continue }
                metadataByNormalized[normalizedAlias] = metadata
            }
        }

        var tagsByName: [String: AppTag] = [:]
        for (normalizedName, usageCount) in observed.counts {
            let metadata = metadataByNormalized[normalizedName]
            let canonicalName = metadata?.name ?? observed.displayNames[normalizedName] ?? normalizedName
            let key = canonicalName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let existing = tagsByName[key]
            tagsByName[key] = AppTag(
                id: existing?.id ?? UUID(),
                name: canonicalName,
                tintName: metadata?.color.atlaslaTintName ?? existing?.tintName,
                usageCount: (existing?.usageCount ?? 0) + usageCount,
                createdAt: existing?.createdAt ?? metadata?.createdAt ?? Date(),
                updatedAt: max(existing?.updatedAt ?? .distantPast, metadata?.updatedAt ?? .distantPast)
            )
        }

        for metadata in tagMetadata {
            let key = metadata.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard tagsByName[key] == nil else { continue }
            tagsByName[key] = AppTag(
                name: metadata.name,
                tintName: metadata.color.atlaslaTintName,
                usageCount: 0,
                createdAt: metadata.createdAt,
                updatedAt: metadata.updatedAt
            )
        }

        return tagsByName.values.sorted { lhs, rhs in
            if lhs.usageCount != rhs.usageCount {
                return lhs.usageCount > rhs.usageCount
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    var atlaslaMoodLogs: [MoodLog] {
        let liveEntries = moodEntries
            .filter { $0.archivedAt == nil }
            .sorted { $0.entryDate > $1.entryDate }

        guard !liveEntries.isEmpty else { return [] }

        let tagCloud = atlaslaTagCloud
        let tagLookup = Dictionary(uniqueKeysWithValues: tagCloud.map { ($0.normalizedName, $0) })

        return liveEntries.prefix(8).map { entry in
            let tags = entry.normalizedMoodTags.map { rawTag -> AppTag in
                let normalized = rawTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if let knownTag = tagLookup[normalized] {
                    return knownTag
                }
                return AppTag(name: rawTag)
            }

            return MoodLog(
                id: entry.id,
                createdAt: entry.entryDate,
                moodLabel: atlaslaMoodLabel(for: entry),
                energy: max(0, min(1, 1 - (Double(entry.tiredness) / 10))),
                stress: max(0, min(1, Double(entry.stress) / 10)),
                pain: max(0, min(1, Double(entry.bodyDiscomfort) / 10)),
                clarity: max(0, min(1, 1 - (Double(entry.disregulation) / 10))),
                note: entry.note.nilIfBlank,
                weatherSummary: entry.weatherSnapshot?.compactLabel.nilIfBlank,
                locationLabel: entry.location,
                moneySnapshot: entry.moneyAvailable.nilIfBlank,
                vehicleChargePercent: entry.teslaBatteryPercent.map(Double.init),
                tags: tags
            )
        }
    }

    func saveCustomizationSettings(_ settings: AppCustomizationSettings) {
        do {
            var updated = settings
            updated.updatedAt = Date()
            try store.saveCustomizationSettings(updated)
            customizationSettings = updated
            syncMoodReminder(using: updated)
            writeWidgetSnapshot()
            recordSave(action: "Saved customization", entity: nil, detail: updated.theme.displayName, systemImage: "paintpalette.fill")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveEmergencyProfile(_ profile: EmergencyProfile) {
        do {
            var updated = profile
            updated.updatedAt = Date()
            try store.upsertEmergencyProfile(updated)
            refresh()
            recordSave(
                action: "Saved emergency card",
                entity: nil,
                detail: updated.preferredName.isEmpty ? "Emergency profile" : updated.preferredName,
                systemImage: "cross.case.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func performSearch(query: String, filters: SearchFilters) {
        do {
            searchResults = try store.search(query: query, filters: filters)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func export(_ kind: ExportPacketKind) {
        do {
            let outputDirectory = store.directory.appendingPathComponent("Exports", isDirectory: true)
            generatedExportURL = try pdfService.export(
                kind: kind,
                notes: notes,
                documents: documents,
                contacts: contacts,
                applications: applications,
                dailyLogs: dailyLogs,
                emergencyProfile: emergencyProfile,
                outputDirectory: outputDirectory
            )
            recordSave(
                action: "Prepared export",
                entity: nil,
                detail: kind.title,
                systemImage: "square.and.arrow.up.circle.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func exportFullArchive() {
        do {
            let archive = try archiveService.makeArchive(
                notes: notes,
                documents: documents,
                contacts: contacts,
                applications: applications,
                appointments: appointments,
                dailyLogs: dailyLogs,
                moodEntries: moodEntries,
                tasks: tasks,
                reminderRules: reminderRules,
                nounTypes: nounTypes,
                nouns: nouns,
                reports: reports,
                webLinks: webLinks,
                tagMetadata: tagMetadata,
                customizationSettings: customizationSettings,
                emergencyProfile: emergencyProfile,
                attachments: attachments,
                recordLinks: recordLinks,
                displayStyles: Array(displayStyles.values),
                saveEvents: saveEvents,
                lifetimeRecordInputs: lifetimeRecordInputs,
                attachmentURL: { [attachmentStore] attachment in
                    attachmentStore.url(for: attachment)
                }
            )
            let outputDirectory = store.directory.appendingPathComponent("Archives", isDirectory: true)
            generatedArchiveURL = try archiveService.write(archive, to: outputDirectory)
            recordSave(
                action: "Prepared app archive",
                entity: nil,
                detail: archive.summary.shortDescription,
                systemImage: "archivebox.circle.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func previewArchive(data: Data) -> AppArchiveSummary? {
        do {
            return try archiveService.decode(data).summary
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func importFullArchive(data: Data) {
        do {
            let archive = try archiveService.decode(data)
            archiveImportResult = try archiveService.importArchive(
                archive,
                into: store,
                attachmentStore: attachmentStore
            )
            updateLifetimeRecordInputs(max(lifetimeRecordInputs, archive.lifetimeRecordInputs))
            refresh()
            recordSave(
                action: "Imported app archive",
                entity: nil,
                detail: archive.summary.shortDescription,
                systemImage: "tray.and.arrow.down.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearSaveFeedback() {
        saveFeedback = nil
    }

    func clearSaveLog() {
        do {
            try store.deleteAllSaveEvents()
            saveEvents = []
            saveFeedback = SaveFeedback(
                title: "Save log cleared",
                detail: "Diagnostics reset",
                systemImage: "checkmark.circle.fill"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    static func parseTags(_ text: String) -> [String] {
        var seen: Set<String> = []
        return text
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .filter { tag in
                let key = tag.lowercased()
                guard !seen.contains(key) else { return false }
                seen.insert(key)
                return true
            }
    }

    private func observedAtlaslaTags() -> (counts: [String: Int], displayNames: [String: String]) {
        var counts: [String: Int] = [:]
        var displayNames: [String: String] = [:]

        func record(_ rawTag: String) {
            let trimmed = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }

            let normalized = trimmed.lowercased()
            counts[normalized, default: 0] += 1
            if displayNames[normalized] == nil {
                displayNames[normalized] = trimmed
            }
        }

        func recordAll(_ tags: [String]) {
            tags.forEach(record)
        }

        notes.forEach { recordAll($0.tags) }
        moodEntries.forEach { recordAll($0.normalizedMoodTags) }
        tasks.forEach { recordAll($0.tags) }
        nounTypes.forEach { recordAll($0.defaultTags) }
        nouns.forEach { recordAll($0.tags) }
        reports.forEach { recordAll($0.tags) }

        return (counts, displayNames)
    }

    private func atlaslaMoodLabel(for entry: MoodEntry) -> String {
        if entry.isCrisis {
            return MoodEntry.crisisBadgeTitle
        }

        if entry.stress >= 8 && entry.disregulation >= 7 {
            return "Overwhelmed and foggy"
        }

        if entry.bodyDiscomfort >= 7 {
            return "In pain and pushing through"
        }

        if entry.stress >= 7 {
            return "Overwhelmed but functional"
        }

        if entry.tiredness >= 7 {
            return "Low power but moving"
        }

        if entry.stress <= 3 && entry.disregulation <= 3 {
            return "Calmer after a reset"
        }

        if entry.situationDifficulty >= 7 {
            return "Handling a difficult stretch"
        }

        return "Holding steady"
    }

    private func append(_ addition: String, to existing: String) -> String {
        let trimmedExisting = existing.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAddition = addition.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedExisting.isEmpty { return trimmedAddition }
        if trimmedAddition.isEmpty { return trimmedExisting }
        return "\(trimmedExisting)\n\n\(trimmedAddition)"
    }

    private func linkPromotedNote(noteID: UUID, target: EntityReference) throws {
        try store.upsertRecordLink(
            RecordLink(
                source: EntityReference(kind: .note, itemID: noteID),
                target: target,
                relationship: .source
            )
        )
    }

    private func recordSave(action: String, entity: EntityReference?, detail: String, systemImage: String) {
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let event = SaveEvent(action: action, entity: entity, detail: trimmedDetail)
        do {
            try store.insertSaveEvent(event)
            saveEvents = try store.fetchSaveEvents()
        } catch {
            errorMessage = error.localizedDescription
        }
        saveFeedback = SaveFeedback(
            title: action,
            detail: trimmedDetail,
            systemImage: systemImage
        )
        writeWidgetSnapshot()
    }

    private func writeWidgetSnapshot() {
        let upcomingItems = timeSensitiveSignals(limit: 6).map { signal, summary in
            WidgetSnapshot.Item(
                summary: summary,
                detail: "\(signal.label.displayName): \(signal.date.compactStamp)"
            )
        }
        let emergencyTitle = emergencyProfile.preferredName.isEmpty
            ? (emergencyProfile.legalName.isEmpty ? "Emergency card" : emergencyProfile.legalName)
            : emergencyProfile.preferredName
        let emergencyDetail = [
            emergencyProfile.allergies.isEmpty ? "" : "Allergies: \(emergencyProfile.allergies)",
            emergencyProfile.conditions.isEmpty ? "" : "Conditions: \(emergencyProfile.conditions)"
        ].filter { !$0.isEmpty }.joined(separator: " ")
        let emergencyItem = WidgetSnapshot.Item(
            id: "emergency-profile",
            title: emergencyTitle,
            subtitle: "Emergency",
            detail: emergencyDetail,
            systemImageName: CommandCenterIcon.emergency.rawValue
        )
        let snapshot = WidgetSnapshot(
            generatedAt: Date(),
            theme: customizationSettings.theme.rawValue,
            appearance: customizationSettings.appearanceMode.rawValue,
            pinnedItems: binderHomePinnedSummaries().prefix(6).map { WidgetSnapshot.Item(summary: $0) },
            upcomingItems: upcomingItems,
            emergencySummary: emergencyItem
        )
        do {
            try WidgetSnapshotService.write(snapshot)
        } catch {
            errorMessage = "Widget snapshot failed: \(error.localizedDescription)"
        }
    }

    private func syncMoodReminder(using settings: AppCustomizationSettings) {
        let moodEntity = EntityReference(kind: .moodEntry, itemID: UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID())
        do {
            let existing = try store.fetchReminderRules(for: moodEntity).first
            if settings.moodReminderEnabled, let time = settings.moodReminderTime {
                let rule = ReminderRule(
                    id: existing?.id ?? UUID(),
                    target: moodEntity,
                    title: "Mood check-in",
                    fireDate: time,
                    recurrence: .daily,
                    startDate: nil,
                    endDate: nil,
                    selectedWeekdays: [],
                    isEnabled: true,
                    lastScheduledAt: existing?.lastScheduledAt,
                    createdAt: existing?.createdAt ?? Date(),
                    updatedAt: Date()
                )
                try store.upsertReminderRule(rule)
                reminderRules = try store.fetchReminderRules()
                ReminderScheduler.schedule(rule)
            } else if let existing {
                try store.deleteReminderRule(id: existing.id)
                reminderRules = try store.fetchReminderRules()
                ReminderScheduler.cancel(id: existing.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func removeSearchResults(for entity: EntityReference, ownedAttachmentIDs: [UUID]) {
        searchResults.removeAll {
            ($0.entityID == entity.itemID &&
             EntityKind(searchIndexKind: $0.entityKind) == entity.kind) ||
                ($0.entityKind == "attachment" && ownedAttachmentIDs.contains($0.entityID))
        }
    }

    private func seedLifetimeRecordInputsIfNeeded() {
        guard UserDefaults.standard.object(forKey: Self.lifetimeRecordInputsKey) == nil else { return }
        updateLifetimeRecordInputs(currentRecordCount)
    }

    private var currentRecordCount: Int {
        notes.count + documents.count + contacts.count + applications.count + appointments.count + dailyLogs.count + moodEntries.count + tasks.count + nounTypes.count + nouns.count + reports.count + webLinks.count
    }

    private func incrementLifetimeRecordInputs() {
        updateLifetimeRecordInputs(lifetimeRecordInputs + 1)
    }

    private func updateLifetimeRecordInputs(_ value: Int) {
        lifetimeRecordInputs = max(value, 0)
        UserDefaults.standard.set(lifetimeRecordInputs, forKey: Self.lifetimeRecordInputsKey)
    }

    private func decoratedSummary(_ summary: EntitySummary?) -> EntitySummary? {
        guard var summary else { return nil }
        summary.systemImageName = systemImageName(for: summary.reference)
        if let task = taskOverlay(for: summary.reference) {
            let taskStatus = task.status == .done ? "Completed" : task.status == .canceled ? "Canceled" : "Task"
            summary.status = summary.status.nilIfBlank ?? taskStatus
            if summary.subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                summary.subtitle = taskStatus
            } else if !summary.subtitle.localizedCaseInsensitiveContains(taskStatus) {
                summary.subtitle += " / \(taskStatus)"
            }
        }
        return summary
    }

    private func taskOverlay(for entity: EntityReference) -> TaskItem? {
        if entity.kind == .task {
            return tasks.first(where: { $0.id == entity.itemID })
        }
        return taskOverlayIndex[entity.stableID]
    }

    private func rebuildEntityIndexes() {
        linkIndex = Dictionary(
            grouping: recordLinks.flatMap { link in
                [(link.source.stableID, link), (link.target.stableID, link)]
            },
            by: \.0
        ).mapValues { pairs in
            pairs.map(\.1).sorted { $0.createdAt > $1.createdAt }
        }

        do {
            let summaries = try EntityKind.allCases
                .flatMap { try store.entitySummaries(kind: $0, includeArchived: true) }
            entitySummaryIndex = Dictionary(uniqueKeysWithValues: summaries.map { ($0.reference.stableID, $0) })
            entitySummaryKindIndex = Dictionary(grouping: summaries, by: { $0.reference.kind })
        } catch {
            entitySummaryIndex = [:]
            entitySummaryKindIndex = [:]
            errorMessage = error.localizedDescription
        }

        taskOverlayIndex = tasks
            .filter { $0.archivedAt == nil }
            .compactMap { task -> (String, TaskItem)? in
                guard let owner = task.owner else { return nil }
                return (owner.stableID, task)
            }
            .reduce(into: [String: TaskItem]()) { partial, pair in
                if let current = partial[pair.0], current.updatedAt >= pair.1.updatedAt {
                    return
                }
                partial[pair.0] = pair.1
            }
    }

    private func summaries(for kind: EntityKind, includeArchived: Bool) -> [EntitySummary] {
        let summaries = entitySummaryKindIndex[kind] ?? []
        if includeArchived {
            return summaries
        }
        return summaries.filter { !$0.isArchived }
    }
}
