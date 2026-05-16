import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum SQLiteStoreError: LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case invalidIdentifier(String)
    case selfLink
    case duplicateLink
    case missingEntity(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let message): return "Could not open database: \(message)"
        case .prepareFailed(let message): return "Could not prepare database statement: \(message)"
        case .stepFailed(let message): return "Database statement failed: \(message)"
        case .invalidIdentifier(let value): return "Invalid stored identifier: \(value)"
        case .selfLink: return "An item cannot be linked to itself."
        case .duplicateLink: return "These items already have this relationship."
        case .missingEntity(let value): return "This link points to an item that does not exist: \(value)"
        }
    }
}

final class SQLiteStore {
    let directory: URL
    let databaseURL: URL
    private var database: OpaquePointer?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let emergencySearchID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    init(directory: URL) throws {
        self.directory = directory
        self.databaseURL = directory.appendingPathComponent("offline-command-center.sqlite")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(databaseURL.path, &db, flags, nil) == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
            sqlite3_close(db)
            throw SQLiteStoreError.openFailed(message)
        }

        self.database = db
        try execute("PRAGMA foreign_keys = ON")
        try execute("PRAGMA journal_mode = WAL")
        try createSchema()
        protectFileIfPossible(databaseURL)
    }

    deinit {
        sqlite3_close(database)
    }

    static func live() throws -> SQLiteStore {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return try SQLiteStore(directory: root.appendingPathComponent("Receptacle", isDirectory: true))
    }

    static func temporary() throws -> SQLiteStore {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReceptacleTests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        return try SQLiteStore(directory: root)
    }

    func protectFileIfPossible(_ url: URL) {
        do {
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
        } catch {
            // File protection is best-effort in simulator and tests.
        }
    }

    private func createSchema() throws {
        print("SQLiteStore: Starting schema creation...")
        try execute("""
        CREATE TABLE IF NOT EXISTS notes (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            tags TEXT NOT NULL,
            isPinned INTEGER NOT NULL,
            isUrgent INTEGER NOT NULL,
            location TEXT NOT NULL,
            mood TEXT NOT NULL,
            linkedBinderKind TEXT,
            linkedBinderID TEXT,
            checklistItems TEXT NOT NULL,
            followUpRequired INTEGER NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS attachments (
            id TEXT PRIMARY KEY,
            ownerKind TEXT NOT NULL,
            ownerID TEXT NOT NULL,
            fileName TEXT NOT NULL,
            relativePath TEXT NOT NULL,
            mimeType TEXT NOT NULL,
            createdAt REAL NOT NULL,
            searchableText TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS documents (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            attachmentID TEXT,
            receivedDate REAL,
            issuingOrganization TEXT NOT NULL,
            expirationDate REAL,
            submittedTo TEXT NOT NULL,
            submittedWhen REAL,
            notes TEXT NOT NULL,
            linkedApplicationID TEXT,
            linkedContactID TEXT,
            sourceNoteID TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS contacts (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            organization TEXT NOT NULL,
            role TEXT NOT NULL,
            phone TEXT NOT NULL,
            email TEXT NOT NULL,
            officeAddress TEXT NOT NULL,
            hours TEXT NOT NULL,
            preferredContactMethod TEXT NOT NULL,
            relationshipNotes TEXT NOT NULL,
            lastContactDate REAL,
            nextFollowUpDate REAL,
            sourceNoteID TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS applications (
            id TEXT PRIMARY KEY,
            programName TEXT NOT NULL,
            agency TEXT NOT NULL,
            status TEXT NOT NULL,
            applicationDate REAL,
            caseNumber TEXT NOT NULL,
            loginHint TEXT NOT NULL,
            assignedWorker TEXT NOT NULL,
            documentsRequired TEXT NOT NULL,
            documentsSubmitted TEXT NOT NULL,
            deadlines TEXT NOT NULL,
            appointments TEXT NOT NULL,
            callHistory TEXT NOT NULL,
            notes TEXT NOT NULL,
            nextAction TEXT NOT NULL,
            sourceNoteID TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS appointments (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            date REAL NOT NULL,
            location TEXT NOT NULL,
            personOrOrganization TEXT NOT NULL,
            purpose TEXT NOT NULL,
            whatToBring TEXT NOT NULL,
            questionsToAsk TEXT NOT NULL,
            planningNotes TEXT NOT NULL DEFAULT '',
            callPlan TEXT NOT NULL DEFAULT '',
            complicationNotes TEXT NOT NULL DEFAULT '',
            result TEXT NOT NULL,
            followUp TEXT NOT NULL,
            sourceNoteID TEXT,
            isUnscheduled INTEGER NOT NULL DEFAULT 0,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS daily_logs (
            id TEXT PRIMARY KEY,
            logDate REAL NOT NULL,
            whereStayed TEXT NOT NULL,
            majorEvents TEXT NOT NULL,
            moneySpent TEXT NOT NULL,
            callsMade TEXT NOT NULL,
            appointments TEXT NOT NULL,
            symptomsHealth TEXT NOT NULL,
            documentsReceived TEXT NOT NULL,
            peopleContacted TEXT NOT NULL,
            followUp TEXT NOT NULL,
            summary TEXT NOT NULL,
            sourceNoteID TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS mood_entries (
            id TEXT PRIMARY KEY,
            entryDate REAL NOT NULL,
            stress INTEGER NOT NULL,
            bodyDiscomfort INTEGER NOT NULL,
            hunger INTEGER NOT NULL,
            tiredness INTEGER NOT NULL,
            situationDifficulty INTEGER NOT NULL,
            disregulation INTEGER NOT NULL DEFAULT 5,
            moneyAvailable TEXT NOT NULL,
            teslaBatteryPercent INTEGER,
            weedLeftPercent INTEGER,
            hoursSlept REAL,
            waterBottles INTEGER,
            flags TEXT NOT NULL,
            tags TEXT NOT NULL,
            note TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            location TEXT NOT NULL DEFAULT '',
            archivedAt REAL,
            weatherSnapshot TEXT NOT NULL DEFAULT ''
        );

        CREATE TABLE IF NOT EXISTS tasks (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            notes TEXT NOT NULL,
            status TEXT NOT NULL,
            priority TEXT NOT NULL,
            dueDate REAL,
            completedAt REAL,
            tags TEXT NOT NULL,
            ownerEntity TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS reminder_rules (
            id TEXT PRIMARY KEY,
            targetKind TEXT NOT NULL,
            targetID TEXT NOT NULL,
            title TEXT NOT NULL,
            fireDate REAL NOT NULL,
            recurrence TEXT NOT NULL,
            startDate REAL,
            endDate REAL,
            selectedWeekdays TEXT NOT NULL,
            isEnabled INTEGER NOT NULL,
            lastScheduledAt REAL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_reminder_rules_target
        ON reminder_rules(targetKind, targetID);

        CREATE INDEX IF NOT EXISTS idx_tasks_owner_entity
        ON tasks(ownerEntity);

        CREATE TABLE IF NOT EXISTS noun_types (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            iconName TEXT NOT NULL,
            accentColor TEXT NOT NULL,
            summary TEXT NOT NULL,
            fieldDefinitions TEXT NOT NULL,
            defaultTags TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS nouns (
            id TEXT PRIMARY KEY,
            typeID TEXT,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            tags TEXT NOT NULL,
            iconName TEXT NOT NULL,
            accentColor TEXT NOT NULL,
            fieldValues TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS reports (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            reportType TEXT NOT NULL,
            classification TEXT NOT NULL,
            tags TEXT NOT NULL,
            sourceURL TEXT NOT NULL,
            sourceText TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS web_links (
            id TEXT PRIMARY KEY,
            url TEXT NOT NULL,
            normalizedURL TEXT NOT NULL,
            title TEXT NOT NULL,
            summary TEXT NOT NULL,
            siteName TEXT NOT NULL,
            imageAttachmentID TEXT,
            faviconAttachmentID TEXT,
            fetchedAt REAL,
            status TEXT NOT NULL,
            sourceEntity TEXT,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL,
            archivedAt REAL
        );

        CREATE TABLE IF NOT EXISTS tag_metadata (
            name TEXT PRIMARY KEY,
            color TEXT NOT NULL,
            aliases TEXT NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS app_customization_settings (
            id TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            updatedAt REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS emergency_profile (
            id TEXT PRIMARY KEY,
            legalName TEXT NOT NULL,
            preferredName TEXT NOT NULL,
            allergies TEXT NOT NULL,
            medications TEXT NOT NULL,
            conditions TEXT NOT NULL,
            doctors TEXT NOT NULL,
            insurance TEXT NOT NULL,
            accessibilityNeeds TEXT NOT NULL,
            communicationNotes TEXT NOT NULL,
            crisisPlan TEXT NOT NULL,
            importantDocuments TEXT NOT NULL,
            emergencyContacts TEXT NOT NULL,
            updatedAt REAL NOT NULL
        );

        CREATE VIRTUAL TABLE IF NOT EXISTS search_index USING fts5(
            entityKind UNINDEXED,
            entityID UNINDEXED,
            title,
            body,
            tags,
            metadata
        );

        CREATE TABLE IF NOT EXISTS record_links (
            id TEXT PRIMARY KEY,
            sourceKind TEXT NOT NULL,
            sourceID TEXT NOT NULL,
            targetKind TEXT NOT NULL,
            targetID TEXT NOT NULL,
            relationship TEXT NOT NULL,
            note TEXT NOT NULL,
            createdAt REAL NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_record_links_source
        ON record_links(sourceKind, sourceID);

        CREATE INDEX IF NOT EXISTS idx_record_links_target
        ON record_links(targetKind, targetID);

        CREATE INDEX IF NOT EXISTS idx_notes_linked_binder
        ON notes(linkedBinderKind, linkedBinderID);

        CREATE INDEX IF NOT EXISTS idx_documents_source_note
        ON documents(sourceNoteID);

        CREATE INDEX IF NOT EXISTS idx_contacts_source_note
        ON contacts(sourceNoteID);

        CREATE INDEX IF NOT EXISTS idx_applications_source_note
        ON applications(sourceNoteID);

        CREATE INDEX IF NOT EXISTS idx_appointments_source_note
        ON appointments(sourceNoteID);

        CREATE INDEX IF NOT EXISTS idx_daily_logs_source_note
        ON daily_logs(sourceNoteID);

        CREATE INDEX IF NOT EXISTS idx_nouns_type
        ON nouns(typeID);

        CREATE INDEX IF NOT EXISTS idx_web_links_source_entity
        ON web_links(sourceEntity);

        CREATE TABLE IF NOT EXISTS item_display_styles (
            entityKind TEXT NOT NULL,
            entityID TEXT NOT NULL,
            titleStyle TEXT NOT NULL,
            accentColor TEXT NOT NULL,
            rowDensity TEXT NOT NULL,
            systemImageName TEXT NOT NULL DEFAULT '',
            isPinnedToBinderHome INTEGER NOT NULL DEFAULT 0,
            isPinnedInSection INTEGER NOT NULL DEFAULT 0,
            fancyBackgroundAttachmentID TEXT,
            fancyGradientStart TEXT NOT NULL DEFAULT '',
            fancyGradientEnd TEXT NOT NULL DEFAULT '',
            usesFancyGradient INTEGER NOT NULL DEFAULT 1,
            updatedAt REAL NOT NULL,
            PRIMARY KEY(entityKind, entityID)
        );

        CREATE TABLE IF NOT EXISTS entity_dates (
            id TEXT PRIMARY KEY,
            entityKind TEXT NOT NULL,
            entityID TEXT NOT NULL,
            date REAL NOT NULL,
            label TEXT NOT NULL,
            isCompleted INTEGER NOT NULL,
            createdAt REAL NOT NULL,
            updatedAt REAL NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_entity_dates_entity
        ON entity_dates(entityKind, entityID);

        CREATE INDEX IF NOT EXISTS idx_entity_dates_date
        ON entity_dates(date);

        CREATE TABLE IF NOT EXISTS save_events (
            id TEXT PRIMARY KEY,
            action TEXT NOT NULL,
            entityKind TEXT,
            entityID TEXT,
            detail TEXT NOT NULL,
            createdAt REAL NOT NULL
        );
        """)
        try migrateSchema()
        try backfillPromotedNoteLinks()
        try repairStoredReferences()
    }

    private func migrateSchema() throws {
        print("SQLiteStore: Checking for schema migrations...")
        for table in ["notes", "documents", "contacts", "applications", "appointments", "daily_logs", "mood_entries", "tasks", "noun_types", "nouns", "reports", "web_links"] {
            try addColumnIfMissing(table: table, column: "archivedAt", definition: "REAL")
        }
        try addColumnIfMissing(table: "item_display_styles", column: "systemImageName", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "item_display_styles", column: "isPinnedToBinderHome", definition: "INTEGER NOT NULL DEFAULT 0")
        try addColumnIfMissing(table: "item_display_styles", column: "isPinnedInSection", definition: "INTEGER NOT NULL DEFAULT 0")
        try addColumnIfMissing(table: "item_display_styles", column: "fancyBackgroundAttachmentID", definition: "TEXT")
        try addColumnIfMissing(table: "item_display_styles", column: "fancyGradientStart", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "item_display_styles", column: "fancyGradientEnd", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "item_display_styles", column: "usesFancyGradient", definition: "INTEGER NOT NULL DEFAULT 1")
        try addColumnIfMissing(table: "mood_entries", column: "location", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "mood_entries", column: "disregulation", definition: "INTEGER NOT NULL DEFAULT 5")
        try addColumnIfMissing(table: "mood_entries", column: "weatherSnapshot", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "appointments", column: "planningNotes", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "appointments", column: "callPlan", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "appointments", column: "complicationNotes", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfMissing(table: "appointments", column: "isUnscheduled", definition: "INTEGER NOT NULL DEFAULT 0")
        try ensureSupportingIndexes()
        try backfillEntityDateSignals()
    }

    private func ensureSupportingIndexes() throws {
        try execute("CREATE INDEX IF NOT EXISTS idx_tasks_owner_entity ON tasks(ownerEntity)")
        try execute("CREATE INDEX IF NOT EXISTS idx_notes_linked_binder ON notes(linkedBinderKind, linkedBinderID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_documents_source_note ON documents(sourceNoteID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_contacts_source_note ON contacts(sourceNoteID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_applications_source_note ON applications(sourceNoteID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_appointments_source_note ON appointments(sourceNoteID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_daily_logs_source_note ON daily_logs(sourceNoteID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_nouns_type ON nouns(typeID)")
        try execute("CREATE INDEX IF NOT EXISTS idx_web_links_source_entity ON web_links(sourceEntity)")
    }

    private func addColumnIfMissing(table: String, column: String, definition: String) throws {
        guard !(try self.table(table, hasColumn: column)) else { return }
        try execute("ALTER TABLE \(table) ADD COLUMN \(column) \(definition)")
    }

    private func table(_ table: String, hasColumn column: String) throws -> Bool {
        let statement = try prepare("PRAGMA table_info(\(table))")
        defer { sqlite3_finalize(statement) }
        while sqlite3_step(statement) == SQLITE_ROW {
            if text(statement, 1) == column {
                return true
            }
        }
        return false
    }

    private func backfillPromotedNoteLinks() throws {
        let statement = try prepare("""
        SELECT id, linkedBinderKind, linkedBinderID
        FROM notes
        WHERE linkedBinderKind IS NOT NULL AND linkedBinderID IS NOT NULL
        """)
        defer { sqlite3_finalize(statement) }

        while sqlite3_step(statement) == SQLITE_ROW {
            let noteID = try uuid(statement, 0)
            guard let binderKind = BinderKind(rawValue: text(statement, 1)),
                  let targetKind = EntityKind(binderKind: binderKind),
                  let targetID = UUID(uuidString: text(statement, 2)) else {
                continue
            }

            let source = EntityReference(kind: .note, itemID: noteID)
            let target = EntityReference(kind: targetKind, itemID: targetID)
            if try findExistingLink(source: source, target: target, relationship: .source) == nil {
                try insertRecordLink(RecordLink(source: source, target: target, relationship: .source))
            }
        }
    }

    private func backfillEntityDateSignals() throws {
        var filters = SearchFilters.empty
        filters.includeArchived = true
        for note in try fetchNotes(filters: filters) {
            try refreshDateSignals(for: note)
        }
        for document in try fetchDocuments(includeArchived: true) {
            try refreshDateSignals(for: document)
        }
        for contact in try fetchContacts(includeArchived: true) {
            try refreshDateSignals(for: contact)
        }
        for application in try fetchApplications(includeArchived: true) {
            try refreshDateSignals(for: application)
        }
        for appointment in try fetchAppointments(includeArchived: true) {
            try refreshDateSignals(for: appointment)
        }
        for log in try fetchDailyLogs(includeArchived: true) {
            try refreshDateSignals(for: log)
        }
        for entry in try fetchMoodEntries(includeArchived: true) {
            try refreshDateSignals(for: entry)
        }
        for task in try fetchTasks(includeArchived: true) {
            try refreshDateSignals(for: task)
        }
        for type in try fetchNounTypes(includeArchived: true) {
            try refreshDateSignals(for: type)
        }
        for noun in try fetchNouns(includeArchived: true) {
            try refreshDateSignals(for: noun)
        }
        for report in try fetchReports(includeArchived: true) {
            try refreshDateSignals(for: report)
        }
        for link in try fetchWebLinks(includeArchived: true) {
            try refreshDateSignals(for: link)
        }
    }

    /// Repair cross-record references that may have survived older delete paths or archive imports.
    private func repairStoredReferences() throws {
        try performTransaction {
            try pruneInvalidRecordLinks()
            try repairNoteBinderReferences()
            try repairSourceNoteReferences()
            try repairTaskOwners()
            try repairWebLinkSources()
            try repairNounTypeReferences()
            try repairNounLinkedEntities()
        }
    }

    func upsertNote(_ note: FieldNote) throws {
        let sql = """
        INSERT INTO notes (
            id, title, body, createdAt, updatedAt, tags, isPinned, isUrgent,
            location, mood, linkedBinderKind, linkedBinderID, checklistItems, followUpRequired,
            archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            body = excluded.body,
            updatedAt = excluded.updatedAt,
            tags = excluded.tags,
            isPinned = excluded.isPinned,
            isUrgent = excluded.isUrgent,
            location = excluded.location,
            mood = excluded.mood,
            linkedBinderKind = excluded.linkedBinderKind,
            linkedBinderID = excluded.linkedBinderID,
            checklistItems = excluded.checklistItems,
            followUpRequired = excluded.followUpRequired,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, note.id.uuidString)
        bind(statement, 2, note.title)
        bind(statement, 3, note.body)
        bind(statement, 4, note.createdAt.timeIntervalSince1970)
        bind(statement, 5, note.updatedAt.timeIntervalSince1970)
        bind(statement, 6, encode(note.tags))
        bind(statement, 7, note.isPinned)
        bind(statement, 8, note.isUrgent)
        bind(statement, 9, note.location)
        bind(statement, 10, note.mood)
        bind(statement, 11, note.linkedBinderKind?.rawValue)
        bind(statement, 12, note.linkedBinderID?.uuidString)
        bind(statement, 13, encode(note.checklistItems))
        bind(statement, 14, note.followUpRequired)
        bind(statement, 15, note.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.note.searchIndexKind,
            entityID: note.id,
            title: note.displayTitle,
            body: note.body,
            tags: note.tags,
            metadata: [note.location, note.mood, note.linkedBinderKind?.displayName ?? ""].joined(separator: " ")
        )
        try refreshDateSignals(for: note)
    }

    func fetchNotes(filters: SearchFilters = .empty) throws -> [FieldNote] {
        var clauses = ["1 = 1"]
        var bindings: [SQLiteValue] = []
        if let startDate = filters.startDate {
            clauses.append("createdAt >= ?")
            bindings.append(.double(startDate.timeIntervalSince1970))
        }
        if let endDate = filters.endDate {
            clauses.append("createdAt <= ?")
            bindings.append(.double(endDate.timeIntervalSince1970))
        }
        if !filters.tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            clauses.append("tags LIKE ?")
            bindings.append(.text("%\(filters.tag)%"))
        }
        if filters.pinnedOnly {
            clauses.append("isPinned = 1")
        }
        if filters.urgentOnly {
            clauses.append("isUrgent = 1")
        }
        if filters.linkedToBinder {
            clauses.append("linkedBinderID IS NOT NULL")
        }
        if filters.unresolvedFollowUp {
            clauses.append("followUpRequired = 1")
        }
        if filters.hasAttachment {
            clauses.append("EXISTS (SELECT 1 FROM attachments a WHERE a.ownerID = notes.id)")
        }
        if !filters.includeArchived {
            clauses.append("archivedAt IS NULL")
        }

        let sql = "SELECT * FROM notes WHERE \(clauses.joined(separator: " AND ")) ORDER BY isPinned DESC, isUrgent DESC, createdAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bindAll(statement, bindings)

        var notes: [FieldNote] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            notes.append(try decodeNote(statement))
        }
        return notes
    }

    func fetchNote(id: UUID) throws -> FieldNote? {
        let statement = try prepare("SELECT * FROM notes WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeNote(statement)
    }

    func upsertAttachment(_ attachment: NoteAttachment) throws {
        let sql = """
        INSERT INTO attachments (id, ownerKind, ownerID, fileName, relativePath, mimeType, createdAt, searchableText)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            ownerKind = excluded.ownerKind,
            ownerID = excluded.ownerID,
            fileName = excluded.fileName,
            relativePath = excluded.relativePath,
            mimeType = excluded.mimeType,
            searchableText = excluded.searchableText;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, attachment.id.uuidString)
        bind(statement, 2, attachment.ownerKind.rawValue)
        bind(statement, 3, attachment.ownerID.uuidString)
        bind(statement, 4, attachment.fileName)
        bind(statement, 5, attachment.relativePath)
        bind(statement, 6, attachment.mimeType)
        bind(statement, 7, attachment.createdAt.timeIntervalSince1970)
        bind(statement, 8, attachment.searchableText)
        try stepDone(statement)
        try index(
            entityKind: "attachment",
            entityID: attachment.id,
            title: attachment.fileName,
            body: attachment.searchableText,
            tags: [attachment.ownerKind.rawValue],
            metadata: [attachment.mimeType, attachment.ownerID.uuidString].joined(separator: " ")
        )
    }

    func fetchAttachments(ownerID: UUID? = nil) throws -> [NoteAttachment] {
        let sql = ownerID == nil
            ? "SELECT * FROM attachments ORDER BY createdAt DESC"
            : "SELECT * FROM attachments WHERE ownerID = ? ORDER BY createdAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        if let ownerID {
            bind(statement, 1, ownerID.uuidString)
        }

        var attachments: [NoteAttachment] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            attachments.append(try decodeAttachment(statement))
        }
        return attachments
    }

    func fetchAttachment(id: UUID) throws -> NoteAttachment? {
        let statement = try prepare("SELECT * FROM attachments WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeAttachment(statement)
    }

    func deleteAttachment(id: UUID) throws {
        let deleteSearch = try prepare("DELETE FROM search_index WHERE entityKind = 'attachment' AND entityID = ?")
        defer { sqlite3_finalize(deleteSearch) }
        bind(deleteSearch, 1, id.uuidString)
        try stepDone(deleteSearch)

        let statement = try prepare("DELETE FROM attachments WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        try stepDone(statement)
    }

    func upsertDocument(_ document: BinderDocument) throws {
        let sql = """
        INSERT INTO documents (
            id, title, category, attachmentID, receivedDate, issuingOrganization,
            expirationDate, submittedTo, submittedWhen, notes, linkedApplicationID,
            linkedContactID, sourceNoteID, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            category = excluded.category,
            attachmentID = excluded.attachmentID,
            receivedDate = excluded.receivedDate,
            issuingOrganization = excluded.issuingOrganization,
            expirationDate = excluded.expirationDate,
            submittedTo = excluded.submittedTo,
            submittedWhen = excluded.submittedWhen,
            notes = excluded.notes,
            linkedApplicationID = excluded.linkedApplicationID,
            linkedContactID = excluded.linkedContactID,
            sourceNoteID = excluded.sourceNoteID,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, document.id.uuidString)
        bind(statement, 2, document.title)
        bind(statement, 3, document.category)
        bind(statement, 4, document.attachmentID?.uuidString)
        bind(statement, 5, document.receivedDate)
        bind(statement, 6, document.issuingOrganization)
        bind(statement, 7, document.expirationDate)
        bind(statement, 8, document.submittedTo)
        bind(statement, 9, document.submittedWhen)
        bind(statement, 10, document.notes)
        bind(statement, 11, document.linkedApplicationID?.uuidString)
        bind(statement, 12, document.linkedContactID?.uuidString)
        bind(statement, 13, document.sourceNoteID?.uuidString)
        bind(statement, 14, document.createdAt.timeIntervalSince1970)
        bind(statement, 15, document.updatedAt.timeIntervalSince1970)
        bind(statement, 16, document.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.document.searchIndexKind,
            entityID: document.id,
            title: document.title,
            body: document.notes,
            tags: [document.category],
            metadata: [document.issuingOrganization, document.submittedTo].joined(separator: " ")
        )
        try refreshDateSignals(for: document)
    }

    func fetchDocuments(includeArchived: Bool = false) throws -> [BinderDocument] {
        let sql = includeArchived
            ? "SELECT * FROM documents ORDER BY updatedAt DESC"
            : "SELECT * FROM documents WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var documents: [BinderDocument] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            documents.append(try decodeDocument(statement))
        }
        return documents
    }

    func fetchDocument(id: UUID) throws -> BinderDocument? {
        let statement = try prepare("SELECT * FROM documents WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeDocument(statement)
    }

    func upsertContact(_ contact: BinderContact) throws {
        let sql = """
        INSERT INTO contacts (
            id, name, organization, role, phone, email, officeAddress, hours,
            preferredContactMethod, relationshipNotes, lastContactDate, nextFollowUpDate,
            sourceNoteID, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            name = excluded.name,
            organization = excluded.organization,
            role = excluded.role,
            phone = excluded.phone,
            email = excluded.email,
            officeAddress = excluded.officeAddress,
            hours = excluded.hours,
            preferredContactMethod = excluded.preferredContactMethod,
            relationshipNotes = excluded.relationshipNotes,
            lastContactDate = excluded.lastContactDate,
            nextFollowUpDate = excluded.nextFollowUpDate,
            sourceNoteID = excluded.sourceNoteID,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, contact.id.uuidString)
        bind(statement, 2, contact.name)
        bind(statement, 3, contact.organization)
        bind(statement, 4, contact.role)
        bind(statement, 5, contact.phone)
        bind(statement, 6, contact.email)
        bind(statement, 7, contact.officeAddress)
        bind(statement, 8, contact.hours)
        bind(statement, 9, contact.preferredContactMethod)
        bind(statement, 10, contact.relationshipNotes)
        bind(statement, 11, contact.lastContactDate)
        bind(statement, 12, contact.nextFollowUpDate)
        bind(statement, 13, contact.sourceNoteID?.uuidString)
        bind(statement, 14, contact.createdAt.timeIntervalSince1970)
        bind(statement, 15, contact.updatedAt.timeIntervalSince1970)
        bind(statement, 16, contact.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.contact.searchIndexKind,
            entityID: contact.id,
            title: contact.name,
            body: contact.relationshipNotes,
            tags: [contact.organization, contact.role].filter { !$0.isEmpty },
            metadata: [contact.phone, contact.email, contact.officeAddress, contact.hours].joined(separator: " ")
        )
        try refreshDateSignals(for: contact)
    }

    func fetchContacts(includeArchived: Bool = false) throws -> [BinderContact] {
        let sql = includeArchived
            ? "SELECT * FROM contacts ORDER BY updatedAt DESC"
            : "SELECT * FROM contacts WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var contacts: [BinderContact] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            contacts.append(try decodeContact(statement))
        }
        return contacts
    }

    func fetchContact(id: UUID) throws -> BinderContact? {
        let statement = try prepare("SELECT * FROM contacts WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeContact(statement)
    }

    func upsertApplication(_ application: BenefitApplication) throws {
        let sql = """
        INSERT INTO applications (
            id, programName, agency, status, applicationDate, caseNumber, loginHint,
            assignedWorker, documentsRequired, documentsSubmitted, deadlines, appointments,
            callHistory, notes, nextAction, sourceNoteID, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            programName = excluded.programName,
            agency = excluded.agency,
            status = excluded.status,
            applicationDate = excluded.applicationDate,
            caseNumber = excluded.caseNumber,
            loginHint = excluded.loginHint,
            assignedWorker = excluded.assignedWorker,
            documentsRequired = excluded.documentsRequired,
            documentsSubmitted = excluded.documentsSubmitted,
            deadlines = excluded.deadlines,
            appointments = excluded.appointments,
            callHistory = excluded.callHistory,
            notes = excluded.notes,
            nextAction = excluded.nextAction,
            sourceNoteID = excluded.sourceNoteID,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, application.id.uuidString)
        bind(statement, 2, application.programName)
        bind(statement, 3, application.agency)
        bind(statement, 4, application.status.rawValue)
        bind(statement, 5, application.applicationDate)
        bind(statement, 6, application.caseNumber)
        bind(statement, 7, application.loginHint)
        bind(statement, 8, application.assignedWorker)
        bind(statement, 9, application.documentsRequired)
        bind(statement, 10, application.documentsSubmitted)
        bind(statement, 11, application.deadlines)
        bind(statement, 12, application.appointments)
        bind(statement, 13, application.callHistory)
        bind(statement, 14, application.notes)
        bind(statement, 15, application.nextAction)
        bind(statement, 16, application.sourceNoteID?.uuidString)
        bind(statement, 17, application.createdAt.timeIntervalSince1970)
        bind(statement, 18, application.updatedAt.timeIntervalSince1970)
        bind(statement, 19, application.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.benefitApplication.searchIndexKind,
            entityID: application.id,
            title: application.programName,
            body: [application.notes, application.nextAction, application.callHistory].joined(separator: "\n"),
            tags: [application.status.rawValue, application.agency].filter { !$0.isEmpty },
            metadata: [application.caseNumber, application.assignedWorker, application.deadlines].joined(separator: " ")
        )
        try refreshDateSignals(for: application)
    }

    func fetchApplications(includeArchived: Bool = false) throws -> [BenefitApplication] {
        let sql = includeArchived
            ? "SELECT * FROM applications ORDER BY updatedAt DESC"
            : "SELECT * FROM applications WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var applications: [BenefitApplication] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            applications.append(try decodeApplication(statement))
        }
        return applications
    }

    func fetchApplication(id: UUID) throws -> BenefitApplication? {
        let statement = try prepare("SELECT * FROM applications WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeApplication(statement)
    }

    func upsertAppointment(_ appointment: AppointmentRecord) throws {
        let sql = """
        INSERT INTO appointments (
            id, title, date, location, personOrOrganization, purpose, whatToBring,
            questionsToAsk, planningNotes, callPlan, complicationNotes, result, followUp, sourceNoteID, isUnscheduled, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            date = excluded.date,
            location = excluded.location,
            personOrOrganization = excluded.personOrOrganization,
            purpose = excluded.purpose,
            whatToBring = excluded.whatToBring,
            questionsToAsk = excluded.questionsToAsk,
            planningNotes = excluded.planningNotes,
            callPlan = excluded.callPlan,
            complicationNotes = excluded.complicationNotes,
            result = excluded.result,
            followUp = excluded.followUp,
            sourceNoteID = excluded.sourceNoteID,
            isUnscheduled = excluded.isUnscheduled,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, appointment.id.uuidString)
        bind(statement, 2, appointment.title)
        bind(statement, 3, appointment.date.timeIntervalSince1970)
        bind(statement, 4, appointment.location)
        bind(statement, 5, appointment.personOrOrganization)
        bind(statement, 6, appointment.purpose)
        bind(statement, 7, appointment.whatToBring)
        bind(statement, 8, appointment.questionsToAsk)
        bind(statement, 9, appointment.planningNotes)
        bind(statement, 10, appointment.callPlan)
        bind(statement, 11, appointment.complicationNotes)
        bind(statement, 12, appointment.result)
        bind(statement, 13, appointment.followUp)
        bind(statement, 14, appointment.sourceNoteID?.uuidString)
        bind(statement, 15, appointment.isUnscheduled)
        bind(statement, 16, appointment.createdAt.timeIntervalSince1970)
        bind(statement, 17, appointment.updatedAt.timeIntervalSince1970)
        bind(statement, 18, appointment.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.appointment.searchIndexKind,
            entityID: appointment.id,
            title: appointment.title,
            body: [appointment.purpose, appointment.planningNotes, appointment.callPlan, appointment.complicationNotes, appointment.result, appointment.followUp].joined(separator: "\n"),
            tags: [appointment.personOrOrganization].filter { !$0.isEmpty },
            metadata: [appointment.location, appointment.whatToBring, appointment.questionsToAsk, appointment.isUnscheduled ? "unscheduled" : ""].joined(separator: " ")
        )
        try refreshDateSignals(for: appointment)
    }

    func fetchAppointments(includeArchived: Bool = false) throws -> [AppointmentRecord] {
        let columns = "id, title, date, location, personOrOrganization, purpose, whatToBring, questionsToAsk, planningNotes, callPlan, complicationNotes, result, followUp, sourceNoteID, isUnscheduled, createdAt, updatedAt, archivedAt"
        let sql = includeArchived
            ? "SELECT \(columns) FROM appointments ORDER BY isUnscheduled DESC, date ASC"
            : "SELECT \(columns) FROM appointments WHERE archivedAt IS NULL ORDER BY isUnscheduled DESC, date ASC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var appointments: [AppointmentRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            appointments.append(try decodeAppointment(statement))
        }
        return appointments
    }

    func fetchAppointment(id: UUID) throws -> AppointmentRecord? {
        let statement = try prepare("SELECT id, title, date, location, personOrOrganization, purpose, whatToBring, questionsToAsk, planningNotes, callPlan, complicationNotes, result, followUp, sourceNoteID, isUnscheduled, createdAt, updatedAt, archivedAt FROM appointments WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeAppointment(statement)
    }

    func upsertDailyLog(_ log: DailyLog) throws {
        let sql = """
        INSERT INTO daily_logs (
            id, logDate, whereStayed, majorEvents, moneySpent, callsMade, appointments,
            symptomsHealth, documentsReceived, peopleContacted, followUp, summary,
            sourceNoteID, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            logDate = excluded.logDate,
            whereStayed = excluded.whereStayed,
            majorEvents = excluded.majorEvents,
            moneySpent = excluded.moneySpent,
            callsMade = excluded.callsMade,
            appointments = excluded.appointments,
            symptomsHealth = excluded.symptomsHealth,
            documentsReceived = excluded.documentsReceived,
            peopleContacted = excluded.peopleContacted,
            followUp = excluded.followUp,
            summary = excluded.summary,
            sourceNoteID = excluded.sourceNoteID,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, log.id.uuidString)
        bind(statement, 2, log.logDate.timeIntervalSince1970)
        bind(statement, 3, log.whereStayed)
        bind(statement, 4, log.majorEvents)
        bind(statement, 5, log.moneySpent)
        bind(statement, 6, log.callsMade)
        bind(statement, 7, log.appointments)
        bind(statement, 8, log.symptomsHealth)
        bind(statement, 9, log.documentsReceived)
        bind(statement, 10, log.peopleContacted)
        bind(statement, 11, log.followUp)
        bind(statement, 12, log.summary)
        bind(statement, 13, log.sourceNoteID?.uuidString)
        bind(statement, 14, log.createdAt.timeIntervalSince1970)
        bind(statement, 15, log.updatedAt.timeIntervalSince1970)
        bind(statement, 16, log.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.dailyLog.searchIndexKind,
            entityID: log.id,
            title: log.displayTitle,
            body: [
                log.whereStayed,
                log.majorEvents,
                log.moneySpent,
                log.callsMade,
                log.appointments,
                log.symptomsHealth,
                log.documentsReceived,
                log.peopleContacted,
                log.followUp,
                log.summary
            ].joined(separator: "\n"),
            tags: ["daily-log", "timeline"],
            metadata: log.logDate.formatted(date: .numeric, time: .omitted)
        )
        try refreshDateSignals(for: log)
    }

    func fetchDailyLogs(includeArchived: Bool = false) throws -> [DailyLog] {
        let sql = includeArchived
            ? "SELECT * FROM daily_logs ORDER BY logDate DESC"
            : "SELECT * FROM daily_logs WHERE archivedAt IS NULL ORDER BY logDate DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var logs: [DailyLog] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            logs.append(try decodeDailyLog(statement))
        }
        return logs
    }

    func fetchDailyLog(id: UUID) throws -> DailyLog? {
        let statement = try prepare("SELECT * FROM daily_logs WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeDailyLog(statement)
    }

    func upsertMoodEntry(_ entry: MoodEntry) throws {
        let persistedTags = entry.normalizedMoodTags
        let sql = """
        INSERT INTO mood_entries (
            id, entryDate, stress, bodyDiscomfort, hunger, tiredness, situationDifficulty,
            disregulation, moneyAvailable, teslaBatteryPercent, weedLeftPercent, hoursSlept, waterBottles,
            flags, tags, note, createdAt, updatedAt, location, archivedAt, weatherSnapshot
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            entryDate = excluded.entryDate,
            stress = excluded.stress,
            bodyDiscomfort = excluded.bodyDiscomfort,
            hunger = excluded.hunger,
            tiredness = excluded.tiredness,
            situationDifficulty = excluded.situationDifficulty,
            disregulation = excluded.disregulation,
            moneyAvailable = excluded.moneyAvailable,
            teslaBatteryPercent = excluded.teslaBatteryPercent,
            weedLeftPercent = excluded.weedLeftPercent,
            hoursSlept = excluded.hoursSlept,
            waterBottles = excluded.waterBottles,
            flags = excluded.flags,
            tags = excluded.tags,
            note = excluded.note,
            updatedAt = excluded.updatedAt,
            location = excluded.location,
            archivedAt = excluded.archivedAt,
            weatherSnapshot = excluded.weatherSnapshot;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entry.id.uuidString)
        bind(statement, 2, entry.entryDate.timeIntervalSince1970)
        bind(statement, 3, entry.stress)
        bind(statement, 4, entry.bodyDiscomfort)
        bind(statement, 5, entry.hunger)
        bind(statement, 6, entry.tiredness)
        bind(statement, 7, entry.situationDifficulty)
        bind(statement, 8, entry.disregulation)
        bind(statement, 9, entry.moneyAvailable)
        bind(statement, 10, entry.teslaBatteryPercent)
        bind(statement, 11, entry.weedLeftPercent)
        bind(statement, 12, entry.hoursSlept)
        bind(statement, 13, entry.waterBottles)
        bind(statement, 14, encode(entry.flags))
        bind(statement, 15, encode(persistedTags))
        bind(statement, 16, entry.note)
        bind(statement, 17, entry.createdAt.timeIntervalSince1970)
        bind(statement, 18, entry.updatedAt.timeIntervalSince1970)
        bind(statement, 19, entry.location ?? "")
        bind(statement, 20, entry.archivedAt)
        bind(statement, 21, entry.weatherSnapshot.map(encode) ?? "")
        try stepDone(statement)

        let metricText = [
            "stress \(entry.stress)",
            "body \(entry.bodyDiscomfort)",
            "hunger \(entry.hunger)",
            "tired \(entry.tiredness)",
            "situation \(entry.situationDifficulty)",
            "disregulation \(entry.disregulation)",
            entry.moneyAvailable,
            entry.teslaBatteryPercent.map { "\(MoodEntry.batterySearchToken) \($0)%" } ?? "",
            entry.weedLeftPercent.map { "weed left \($0)%" } ?? "",
            entry.hoursSlept.map { "slept \($0) hours" } ?? "",
            entry.waterBottles.map { "water \($0)" } ?? "",
            entry.location ?? "",
            entry.weatherSnapshot?.compactLabel ?? ""
        ].joined(separator: " ")
        try index(
            entityKind: EntityKind.moodEntry.searchIndexKind,
            entityID: entry.id,
            title: entry.displayTitle,
            body: [entry.note, metricText].joined(separator: "\n"),
            tags: persistedTags + entry.flags.map(\.rawValue),
            metadata: entry.entryDate.formatted(date: .numeric, time: .shortened)
        )
        try refreshDateSignals(for: entry)
    }

    func fetchMoodEntries(includeArchived: Bool = false) throws -> [MoodEntry] {
        let columns = """
        id, entryDate, stress, bodyDiscomfort, hunger, tiredness, situationDifficulty,
        disregulation, moneyAvailable, teslaBatteryPercent, weedLeftPercent, hoursSlept, waterBottles,
        flags, tags, note, createdAt, updatedAt, location, archivedAt
        """
        let sql = includeArchived
            ? "SELECT \(columns) FROM mood_entries ORDER BY entryDate DESC"
            : "SELECT \(columns) FROM mood_entries WHERE archivedAt IS NULL ORDER BY entryDate DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var entries: [MoodEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            entries.append(try decodeMoodEntry(statement))
        }
        return entries
    }

    func fetchMoodEntry(id: UUID) throws -> MoodEntry? {
        let statement = try prepare("""
        SELECT id, entryDate, stress, bodyDiscomfort, hunger, tiredness, situationDifficulty,
               disregulation, moneyAvailable, teslaBatteryPercent, weedLeftPercent, hoursSlept, waterBottles,
               flags, tags, note, createdAt, updatedAt, location, archivedAt
        FROM mood_entries WHERE id = ? LIMIT 1
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeMoodEntry(statement)
    }

    func upsertTask(_ task: TaskItem) throws {
        let sql = """
        INSERT INTO tasks (
            id, title, notes, status, priority, dueDate, completedAt, tags,
            ownerEntity, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            notes = excluded.notes,
            status = excluded.status,
            priority = excluded.priority,
            dueDate = excluded.dueDate,
            completedAt = excluded.completedAt,
            tags = excluded.tags,
            ownerEntity = excluded.ownerEntity,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, task.id.uuidString)
        bind(statement, 2, task.title)
        bind(statement, 3, task.notes)
        bind(statement, 4, task.status.rawValue)
        bind(statement, 5, task.priority.rawValue)
        bind(statement, 6, task.dueDate)
        bind(statement, 7, task.completedAt)
        bind(statement, 8, encode(task.tags))
        bind(statement, 9, task.owner.map { encode($0) })
        bind(statement, 10, task.createdAt.timeIntervalSince1970)
        bind(statement, 11, task.updatedAt.timeIntervalSince1970)
        bind(statement, 12, task.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.task.searchIndexKind,
            entityID: task.id,
            title: task.displayTitle,
            body: task.notes,
            tags: task.tags + [task.status.rawValue, task.priority.rawValue],
            metadata: [task.dueDate?.compactStamp ?? "", task.owner?.stableID ?? ""].joined(separator: " ")
        )
        try refreshDateSignals(for: task)
    }

    func fetchTasks(includeArchived: Bool = false) throws -> [TaskItem] {
        let sql = includeArchived
            ? "SELECT * FROM tasks ORDER BY COALESCE(dueDate, updatedAt) ASC"
            : "SELECT * FROM tasks WHERE archivedAt IS NULL ORDER BY COALESCE(dueDate, updatedAt) ASC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var tasks: [TaskItem] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            tasks.append(try decodeTask(statement))
        }
        return tasks
    }

    func fetchTask(id: UUID) throws -> TaskItem? {
        let statement = try prepare("SELECT * FROM tasks WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeTask(statement)
    }

    func upsertReminderRule(_ rule: ReminderRule) throws {
        let sql = """
        INSERT INTO reminder_rules (
            id, targetKind, targetID, title, fireDate, recurrence, startDate, endDate,
            selectedWeekdays, isEnabled, lastScheduledAt, createdAt, updatedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            targetKind = excluded.targetKind,
            targetID = excluded.targetID,
            title = excluded.title,
            fireDate = excluded.fireDate,
            recurrence = excluded.recurrence,
            startDate = excluded.startDate,
            endDate = excluded.endDate,
            selectedWeekdays = excluded.selectedWeekdays,
            isEnabled = excluded.isEnabled,
            lastScheduledAt = excluded.lastScheduledAt,
            updatedAt = excluded.updatedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, rule.id.uuidString)
        bind(statement, 2, rule.target.kind.rawValue)
        bind(statement, 3, rule.target.itemID.uuidString)
        bind(statement, 4, rule.title)
        bind(statement, 5, rule.fireDate.timeIntervalSince1970)
        bind(statement, 6, rule.recurrence.rawValue)
        bind(statement, 7, rule.startDate)
        bind(statement, 8, rule.endDate)
        bind(statement, 9, encode(rule.selectedWeekdays))
        bind(statement, 10, rule.isEnabled)
        bind(statement, 11, rule.lastScheduledAt)
        bind(statement, 12, rule.createdAt.timeIntervalSince1970)
        bind(statement, 13, rule.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
        try index(
            entityKind: "reminder",
            entityID: rule.id,
            title: rule.displayTitle,
            body: "",
            tags: ["reminder", rule.recurrence.rawValue],
            metadata: [rule.target.stableID, rule.fireDate.compactStamp].joined(separator: " ")
        )
    }

    func fetchReminderRules(for target: EntityReference? = nil) throws -> [ReminderRule] {
        let sql: String
        if target == nil {
            sql = "SELECT * FROM reminder_rules ORDER BY fireDate ASC"
        } else {
            sql = "SELECT * FROM reminder_rules WHERE targetKind = ? AND targetID = ? ORDER BY fireDate ASC"
        }
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        if let target {
            bind(statement, 1, target.kind.rawValue)
            bind(statement, 2, target.itemID.uuidString)
        }
        var rules: [ReminderRule] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rules.append(try decodeReminderRule(statement))
        }
        return rules
    }

    func deleteReminderRule(id: UUID) throws {
        let deleteSearch = try prepare("DELETE FROM search_index WHERE entityKind = 'reminder' AND entityID = ?")
        defer { sqlite3_finalize(deleteSearch) }
        bind(deleteSearch, 1, id.uuidString)
        try stepDone(deleteSearch)

        let statement = try prepare("DELETE FROM reminder_rules WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        try stepDone(statement)
    }

    func upsertNounType(_ type: NounType) throws {
        let sql = """
        INSERT INTO noun_types (
            id, name, iconName, accentColor, summary, fieldDefinitions, defaultTags,
            createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            name = excluded.name,
            iconName = excluded.iconName,
            accentColor = excluded.accentColor,
            summary = excluded.summary,
            fieldDefinitions = excluded.fieldDefinitions,
            defaultTags = excluded.defaultTags,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, type.id.uuidString)
        bind(statement, 2, type.name)
        bind(statement, 3, type.iconName)
        bind(statement, 4, type.accentColor.rawValue)
        bind(statement, 5, type.summary)
        bind(statement, 6, encode(type.fieldDefinitions))
        bind(statement, 7, encode(type.defaultTags))
        bind(statement, 8, type.createdAt.timeIntervalSince1970)
        bind(statement, 9, type.updatedAt.timeIntervalSince1970)
        bind(statement, 10, type.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.nounType.searchIndexKind,
            entityID: type.id,
            title: type.displayTitle,
            body: type.summary,
            tags: type.defaultTags,
            metadata: type.fieldDefinitions.map(\.name).joined(separator: " ")
        )
        try refreshDateSignals(for: type)
    }

    func fetchNounTypes(includeArchived: Bool = false) throws -> [NounType] {
        let sql = includeArchived
            ? "SELECT * FROM noun_types ORDER BY name COLLATE NOCASE ASC"
            : "SELECT * FROM noun_types WHERE archivedAt IS NULL ORDER BY name COLLATE NOCASE ASC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var types: [NounType] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            types.append(try decodeNounType(statement))
        }
        return types
    }

    func fetchNounType(id: UUID) throws -> NounType? {
        let statement = try prepare("SELECT * FROM noun_types WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeNounType(statement)
    }

    func upsertNoun(_ noun: NounEntry) throws {
        let sql = """
        INSERT INTO nouns (
            id, typeID, title, body, tags, iconName, accentColor, fieldValues,
            createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            typeID = excluded.typeID,
            title = excluded.title,
            body = excluded.body,
            tags = excluded.tags,
            iconName = excluded.iconName,
            accentColor = excluded.accentColor,
            fieldValues = excluded.fieldValues,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, noun.id.uuidString)
        bind(statement, 2, noun.typeID?.uuidString)
        bind(statement, 3, noun.title)
        bind(statement, 4, noun.body)
        bind(statement, 5, encode(noun.tags))
        bind(statement, 6, noun.iconName)
        bind(statement, 7, noun.accentColor.rawValue)
        bind(statement, 8, encode(noun.fieldValues))
        bind(statement, 9, noun.createdAt.timeIntervalSince1970)
        bind(statement, 10, noun.updatedAt.timeIntervalSince1970)
        bind(statement, 11, noun.archivedAt)
        try stepDone(statement)
        let fieldText = noun.fieldValues.map {
            let parts: [String] = [
                $0.stringValue,
                $0.numberValue.map { String($0) } ?? "",
                $0.dateValue?.compactStamp ?? "",
                $0.linkedEntity?.stableID ?? ""
            ]
            return parts.joined(separator: " ")
        }.joined(separator: " ")
        try index(
            entityKind: EntityKind.noun.searchIndexKind,
            entityID: noun.id,
            title: noun.displayTitle,
            body: [noun.body, fieldText].joined(separator: "\n"),
            tags: noun.tags,
            metadata: noun.typeID?.uuidString ?? ""
        )
        try refreshDateSignals(for: noun)
    }

    func fetchNouns(includeArchived: Bool = false) throws -> [NounEntry] {
        let sql = includeArchived
            ? "SELECT * FROM nouns ORDER BY updatedAt DESC"
            : "SELECT * FROM nouns WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var nouns: [NounEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            nouns.append(try decodeNoun(statement))
        }
        return nouns
    }

    func fetchNoun(id: UUID) throws -> NounEntry? {
        let statement = try prepare("SELECT * FROM nouns WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeNoun(statement)
    }

    func upsertReport(_ report: ReportEntry) throws {
        let sql = """
        INSERT INTO reports (
            id, title, body, reportType, classification, tags, sourceURL, sourceText,
            createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            body = excluded.body,
            reportType = excluded.reportType,
            classification = excluded.classification,
            tags = excluded.tags,
            sourceURL = excluded.sourceURL,
            sourceText = excluded.sourceText,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, report.id.uuidString)
        bind(statement, 2, report.title)
        bind(statement, 3, report.body)
        bind(statement, 4, report.reportType)
        bind(statement, 5, report.classification.rawValue)
        bind(statement, 6, encode(report.tags))
        bind(statement, 7, report.sourceURL)
        bind(statement, 8, report.sourceText)
        bind(statement, 9, report.createdAt.timeIntervalSince1970)
        bind(statement, 10, report.updatedAt.timeIntervalSince1970)
        bind(statement, 11, report.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.report.searchIndexKind,
            entityID: report.id,
            title: report.displayTitle,
            body: [report.body, report.sourceText].joined(separator: "\n"),
            tags: report.tags + [report.classification.rawValue, report.reportType].filter { !$0.isEmpty },
            metadata: report.sourceURL
        )
        try refreshDateSignals(for: report)
    }

    func fetchReports(includeArchived: Bool = false) throws -> [ReportEntry] {
        let sql = includeArchived
            ? "SELECT * FROM reports ORDER BY updatedAt DESC"
            : "SELECT * FROM reports WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var reports: [ReportEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            reports.append(try decodeReport(statement))
        }
        return reports
    }

    func fetchReport(id: UUID) throws -> ReportEntry? {
        let statement = try prepare("SELECT * FROM reports WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeReport(statement)
    }

    func upsertWebLink(_ webLink: WebLinkMetadata) throws {
        let sql = """
        INSERT INTO web_links (
            id, url, normalizedURL, title, summary, siteName, imageAttachmentID, faviconAttachmentID,
            fetchedAt, status, sourceEntity, createdAt, updatedAt, archivedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            url = excluded.url,
            normalizedURL = excluded.normalizedURL,
            title = excluded.title,
            summary = excluded.summary,
            siteName = excluded.siteName,
            imageAttachmentID = excluded.imageAttachmentID,
            faviconAttachmentID = excluded.faviconAttachmentID,
            fetchedAt = excluded.fetchedAt,
            status = excluded.status,
            sourceEntity = excluded.sourceEntity,
            updatedAt = excluded.updatedAt,
            archivedAt = excluded.archivedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, webLink.id.uuidString)
        bind(statement, 2, webLink.url)
        bind(statement, 3, webLink.normalizedURL)
        bind(statement, 4, webLink.title)
        bind(statement, 5, webLink.summary)
        bind(statement, 6, webLink.siteName)
        bind(statement, 7, webLink.imageAttachmentID?.uuidString)
        bind(statement, 8, webLink.faviconAttachmentID?.uuidString)
        bind(statement, 9, webLink.fetchedAt)
        bind(statement, 10, webLink.status.rawValue)
        bind(statement, 11, webLink.sourceEntity.map { encode($0) })
        bind(statement, 12, webLink.createdAt.timeIntervalSince1970)
        bind(statement, 13, webLink.updatedAt.timeIntervalSince1970)
        bind(statement, 14, webLink.archivedAt)
        try stepDone(statement)
        try index(
            entityKind: EntityKind.webLink.searchIndexKind,
            entityID: webLink.id,
            title: webLink.displayTitle,
            body: webLink.summary,
            tags: ["web", webLink.siteName].filter { !$0.isEmpty },
            metadata: [webLink.normalizedURL, webLink.status.rawValue, webLink.sourceEntity?.stableID ?? ""].joined(separator: " ")
        )
        try refreshDateSignals(for: webLink)
    }

    func fetchWebLinks(includeArchived: Bool = false) throws -> [WebLinkMetadata] {
        let sql = includeArchived
            ? "SELECT * FROM web_links ORDER BY updatedAt DESC"
            : "SELECT * FROM web_links WHERE archivedAt IS NULL ORDER BY updatedAt DESC"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var links: [WebLinkMetadata] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            links.append(try decodeWebLink(statement))
        }
        return links
    }

    func fetchWebLink(id: UUID) throws -> WebLinkMetadata? {
        let statement = try prepare("SELECT * FROM web_links WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeWebLink(statement)
    }

    func upsertTagMetadata(_ tag: TagMetadata) throws {
        let sql = """
        INSERT INTO tag_metadata (name, color, aliases, createdAt, updatedAt)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(name) DO UPDATE SET
            color = excluded.color,
            aliases = excluded.aliases,
            updatedAt = excluded.updatedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, tag.name)
        bind(statement, 2, tag.color.rawValue)
        bind(statement, 3, encode(tag.aliases))
        bind(statement, 4, tag.createdAt.timeIntervalSince1970)
        bind(statement, 5, tag.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    func fetchTagMetadata() throws -> [TagMetadata] {
        let statement = try prepare("SELECT * FROM tag_metadata ORDER BY name COLLATE NOCASE ASC")
        defer { sqlite3_finalize(statement) }
        var tags: [TagMetadata] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            tags.append(decodeTagMetadata(statement))
        }
        return tags
    }

    func saveCustomizationSettings(_ settings: AppCustomizationSettings) throws {
        let sql = """
        INSERT INTO app_customization_settings (id, payload, updatedAt)
        VALUES ('primary', ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            payload = excluded.payload,
            updatedAt = excluded.updatedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, encode(settings))
        bind(statement, 2, settings.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    func fetchCustomizationSettings() throws -> AppCustomizationSettings {
        let statement = try prepare("SELECT payload FROM app_customization_settings WHERE id = 'primary' LIMIT 1")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else {
            return .default
        }
        return decode(AppCustomizationSettings.self, from: text(statement, 0), default: .default)
    }

    func upsertEmergencyProfile(_ profile: EmergencyProfile) throws {
        let sql = """
        INSERT INTO emergency_profile (
            id, legalName, preferredName, allergies, medications, conditions, doctors,
            insurance, accessibilityNeeds, communicationNotes, crisisPlan, importantDocuments,
            emergencyContacts, updatedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            legalName = excluded.legalName,
            preferredName = excluded.preferredName,
            allergies = excluded.allergies,
            medications = excluded.medications,
            conditions = excluded.conditions,
            doctors = excluded.doctors,
            insurance = excluded.insurance,
            accessibilityNeeds = excluded.accessibilityNeeds,
            communicationNotes = excluded.communicationNotes,
            crisisPlan = excluded.crisisPlan,
            importantDocuments = excluded.importantDocuments,
            emergencyContacts = excluded.emergencyContacts,
            updatedAt = excluded.updatedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, profile.id)
        bind(statement, 2, profile.legalName)
        bind(statement, 3, profile.preferredName)
        bind(statement, 4, profile.allergies)
        bind(statement, 5, profile.medications)
        bind(statement, 6, profile.conditions)
        bind(statement, 7, profile.doctors)
        bind(statement, 8, profile.insurance)
        bind(statement, 9, profile.accessibilityNeeds)
        bind(statement, 10, profile.communicationNotes)
        bind(statement, 11, profile.crisisPlan)
        bind(statement, 12, profile.importantDocuments)
        bind(statement, 13, encode(profile.emergencyContacts))
        bind(statement, 14, profile.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
        try index(
            entityKind: "emergencyCard",
            entityID: emergencySearchID,
            title: "Emergency Card",
            body: [profile.allergies, profile.medications, profile.conditions, profile.crisisPlan].joined(separator: "\n"),
            tags: ["medical", "emergency"],
            metadata: [profile.legalName, profile.preferredName, profile.insurance, profile.doctors].joined(separator: " ")
        )
    }

    func fetchEmergencyProfile() throws -> EmergencyProfile {
        let statement = try prepare("SELECT * FROM emergency_profile WHERE id = 'primary' LIMIT 1")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else {
            return .empty
        }
        return decodeEmergencyProfile(statement)
    }

    func upsertRecordLink(_ link: RecordLink) throws {
        guard link.source != link.target else { throw SQLiteStoreError.selfLink }
        guard try entityExists(link.source) else {
            throw SQLiteStoreError.missingEntity(link.source.stableID)
        }
        guard try entityExists(link.target) else {
            throw SQLiteStoreError.missingEntity(link.target.stableID)
        }
        if let existing = try findExistingLink(source: link.source, target: link.target, relationship: link.relationship),
           existing.id != link.id {
            throw SQLiteStoreError.duplicateLink
        }
        var normalized = link
        normalized.note = normalized.note.trimmingCharacters(in: .whitespacesAndNewlines)
        try insertRecordLink(normalized)
    }

    func fetchRecordLinks(for entity: EntityReference? = nil) throws -> [RecordLink] {
        let sql: String
        if entity == nil {
            sql = "SELECT * FROM record_links ORDER BY createdAt DESC"
        } else {
            sql = """
            SELECT * FROM record_links
            WHERE (sourceKind = ? AND sourceID = ?) OR (targetKind = ? AND targetID = ?)
            ORDER BY createdAt DESC
            """
        }
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        if let entity {
            bind(statement, 1, entity.kind.rawValue)
            bind(statement, 2, entity.itemID.uuidString)
            bind(statement, 3, entity.kind.rawValue)
            bind(statement, 4, entity.itemID.uuidString)
        }

        var links: [RecordLink] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            links.append(try decodeRecordLink(statement))
        }
        return links
    }

    func deleteRecordLink(id: UUID) throws {
        let statement = try prepare("DELETE FROM record_links WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        try stepDone(statement)
    }

    func fetchRecordLink(id: UUID) throws -> RecordLink? {
        let statement = try prepare("SELECT * FROM record_links WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeRecordLink(statement)
    }

    func upsertDisplayStyle(_ style: ItemDisplayStyle) throws {
        let sql = """
        INSERT INTO item_display_styles (
            entityKind, entityID, titleStyle, accentColor, rowDensity, systemImageName,
            isPinnedToBinderHome, isPinnedInSection, fancyBackgroundAttachmentID, fancyGradientStart,
            fancyGradientEnd, usesFancyGradient, updatedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(entityKind, entityID) DO UPDATE SET
            titleStyle = excluded.titleStyle,
            accentColor = excluded.accentColor,
            rowDensity = excluded.rowDensity,
            systemImageName = excluded.systemImageName,
            isPinnedToBinderHome = excluded.isPinnedToBinderHome,
            isPinnedInSection = excluded.isPinnedInSection,
            fancyBackgroundAttachmentID = excluded.fancyBackgroundAttachmentID,
            fancyGradientStart = excluded.fancyGradientStart,
            fancyGradientEnd = excluded.fancyGradientEnd,
            usesFancyGradient = excluded.usesFancyGradient,
            updatedAt = excluded.updatedAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, style.entity.kind.rawValue)
        bind(statement, 2, style.entity.itemID.uuidString)
        bind(statement, 3, style.titleStyle.rawValue)
        bind(statement, 4, style.accentColor.rawValue)
        bind(statement, 5, style.rowDensity.rawValue)
        bind(statement, 6, style.systemImageName)
        bind(statement, 7, style.isPinnedToBinderHome)
        bind(statement, 8, style.isPinnedInSection)
        bind(statement, 9, style.fancyBackgroundAttachmentID?.uuidString)
        bind(statement, 10, encode(style.fancyGradientStart))
        bind(statement, 11, encode(style.fancyGradientEnd))
        bind(statement, 12, style.usesFancyGradient)
        bind(statement, 13, style.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    func fetchDisplayStyle(for entity: EntityReference) throws -> ItemDisplayStyle {
        let statement = try prepare("""
        SELECT entityKind, entityID, titleStyle, accentColor, rowDensity, systemImageName,
               isPinnedToBinderHome, isPinnedInSection, fancyBackgroundAttachmentID,
               fancyGradientStart, fancyGradientEnd, usesFancyGradient, updatedAt
        FROM item_display_styles
        WHERE entityKind = ? AND entityID = ?
        LIMIT 1
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else {
            return .default(for: entity)
        }
        return try decodeDisplayStyle(statement)
    }

    func fetchDisplayStyles() throws -> [ItemDisplayStyle] {
        let statement = try prepare("""
        SELECT entityKind, entityID, titleStyle, accentColor, rowDensity, systemImageName,
               isPinnedToBinderHome, isPinnedInSection, fancyBackgroundAttachmentID,
               fancyGradientStart, fancyGradientEnd, usesFancyGradient, updatedAt
        FROM item_display_styles
        """)
        defer { sqlite3_finalize(statement) }
        var styles: [ItemDisplayStyle] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            styles.append(try decodeDisplayStyle(statement))
        }
        return styles
    }

    func fetchEntityDateSignals(includeCompleted: Bool = true, limit: Int = 200) throws -> [EntityDateSignal] {
        let sql = includeCompleted
            ? "SELECT * FROM entity_dates ORDER BY date ASC LIMIT ?"
            : "SELECT * FROM entity_dates WHERE isCompleted = 0 ORDER BY date ASC LIMIT ?"
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, limit)
        var signals: [EntityDateSignal] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            signals.append(try decodeEntityDateSignal(statement))
        }
        return signals
    }

    func fetchEntityDateSignals(for entity: EntityReference) throws -> [EntityDateSignal] {
        let statement = try prepare("""
        SELECT * FROM entity_dates
        WHERE entityKind = ? AND entityID = ?
        ORDER BY date ASC
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        var signals: [EntityDateSignal] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            signals.append(try decodeEntityDateSignal(statement))
        }
        return signals
    }

    func upsertEntityDateSignal(_ signal: EntityDateSignal) throws {
        let sql = """
        INSERT OR REPLACE INTO entity_dates (
            id, entityKind, entityID, date, label, isCompleted, createdAt, updatedAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, signal.id.uuidString)
        bind(statement, 2, signal.entity.kind.rawValue)
        bind(statement, 3, signal.entity.itemID.uuidString)
        bind(statement, 4, signal.date.timeIntervalSince1970)
        bind(statement, 5, signal.label.rawValue)
        bind(statement, 6, signal.isCompleted)
        bind(statement, 7, signal.createdAt.timeIntervalSince1970)
        bind(statement, 8, signal.updatedAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    func insertSaveEvent(_ event: SaveEvent) throws {
        let sql = """
        INSERT OR REPLACE INTO save_events (
            id, action, entityKind, entityID, detail, createdAt
        ) VALUES (?, ?, ?, ?, ?, ?)
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, event.id.uuidString)
        bind(statement, 2, event.action)
        bind(statement, 3, event.entity?.kind.rawValue)
        bind(statement, 4, event.entity?.itemID.uuidString)
        bind(statement, 5, event.detail)
        bind(statement, 6, event.createdAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    func fetchSaveEvents(limit: Int = 200) throws -> [SaveEvent] {
        let statement = try prepare("SELECT * FROM save_events ORDER BY createdAt DESC LIMIT ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, limit)
        var events: [SaveEvent] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            events.append(try decodeSaveEvent(statement))
        }
        return events
    }

    func deleteAllSaveEvents() throws {
        try execute("DELETE FROM save_events")
    }

    func archiveEntity(_ entity: EntityReference) throws {
        try setArchiveDate(Date(), for: entity)
    }

    func restoreEntity(_ entity: EntityReference) throws {
        try setArchiveDate(nil, for: entity)
    }

    func deleteEntity(_ entity: EntityReference) throws {
        try performTransaction {
            try deleteLinks(for: entity)
            try deleteSearchIndex(for: entity)
            try deleteAttachments(ownerID: entity.itemID)
            try deleteDisplayStyle(for: entity)
            try deleteDateSignals(for: entity)
            try deleteReminderRules(for: entity)
            try clearReferences(to: entity)

            let statement = try prepare("DELETE FROM \(tableName(for: entity.kind)) WHERE id = ?")
            defer { sqlite3_finalize(statement) }
            bind(statement, 1, entity.itemID.uuidString)
            try stepDone(statement)
        }
    }

    func deleteAttachments(ownerID: UUID) throws {
        let deleteSearch = try prepare("""
        DELETE FROM search_index
        WHERE entityKind = 'attachment'
        AND entityID IN (SELECT id FROM attachments WHERE ownerID = ?)
        """)
        defer { sqlite3_finalize(deleteSearch) }
        bind(deleteSearch, 1, ownerID.uuidString)
        try stepDone(deleteSearch)

        let statement = try prepare("DELETE FROM attachments WHERE ownerID = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, ownerID.uuidString)
        try stepDone(statement)
    }

    func entitySummary(for entity: EntityReference) throws -> EntitySummary? {
        switch entity.kind {
        case .note:
            guard let note = try fetchNote(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: note.displayTitle,
                subtitle: EntityKind.note.displayName,
                detail: note.body,
                isArchived: note.archivedAt != nil,
                date: note.createdAt,
                status: note.isUrgent ? "Urgent" : note.followUpRequired ? "Follow-up" : "",
                systemImageName: EntityKind.note.defaultSystemImageName
            )
        case .document:
            guard let document = try fetchDocument(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: document.title.isEmpty ? "Untitled document" : document.title,
                subtitle: document.category,
                detail: document.notes,
                isArchived: document.archivedAt != nil,
                date: document.expirationDate ?? document.receivedDate ?? document.createdAt,
                status: document.submittedWhen == nil ? "" : "Submitted",
                systemImageName: EntityKind.document.defaultSystemImageName
            )
        case .contact:
            guard let contact = try fetchContact(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: contact.name.isEmpty ? "Unnamed contact" : contact.name,
                subtitle: [contact.organization, contact.role].filter { !$0.isEmpty }.joined(separator: " - "),
                detail: [contact.phone, contact.email].filter { !$0.isEmpty }.joined(separator: " "),
                isArchived: contact.archivedAt != nil,
                date: contact.nextFollowUpDate ?? contact.lastContactDate ?? contact.createdAt,
                status: contact.nextFollowUpDate == nil ? "" : "Follow-up",
                systemImageName: EntityKind.contact.defaultSystemImageName
            )
        case .benefitApplication:
            guard let application = try fetchApplication(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: application.programName.isEmpty ? "Untitled application" : application.programName,
                subtitle: application.status.rawValue,
                detail: application.nextAction.isEmpty ? application.notes : application.nextAction,
                isArchived: application.archivedAt != nil,
                date: application.applicationDate ?? application.createdAt,
                status: application.status.rawValue,
                systemImageName: EntityKind.benefitApplication.defaultSystemImageName
            )
        case .appointment:
            guard let appointment = try fetchAppointment(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: appointment.title.isEmpty ? "Untitled appointment" : appointment.title,
                subtitle: appointment.isUnscheduled ? "" : appointment.date.compactStamp,
                detail: appointment.followUp.isEmpty ? appointment.purpose : appointment.followUp,
                isArchived: appointment.archivedAt != nil,
                date: appointment.isUnscheduled ? nil : appointment.date,
                status: appointment.isUnscheduled ? "Unscheduled" : (appointment.result.isEmpty ? "" : "Completed"),
                systemImageName: EntityKind.appointment.defaultSystemImageName
            )
        case .dailyLog:
            guard let log = try fetchDailyLog(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: log.displayTitle,
                subtitle: log.logDate.compactStamp,
                detail: log.followUp.isEmpty ? log.majorEvents : log.followUp,
                isArchived: log.archivedAt != nil,
                date: log.logDate,
                status: log.followUp.isEmpty ? "" : "Follow-up",
                systemImageName: EntityKind.dailyLog.defaultSystemImageName
            )
        case .moodEntry:
            guard let entry = try fetchMoodEntry(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: entry.displayTitle,
                subtitle: "Stress \(entry.stress) / Body \(entry.bodyDiscomfort) / Disreg \(entry.disregulation)",
                detail: entry.note,
                isArchived: entry.archivedAt != nil,
                date: entry.entryDate,
                status: entry.flags.map(\.rawValue).joined(separator: ", "),
                systemImageName: EntityKind.moodEntry.defaultSystemImageName
            )
        case .task:
            guard let task = try fetchTask(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: task.displayTitle,
                subtitle: task.status.displayName,
                detail: task.notes,
                isArchived: task.archivedAt != nil,
                date: task.dueDate ?? task.createdAt,
                status: task.priority == .normal ? task.status.displayName : task.priority.displayName,
                systemImageName: EntityKind.task.defaultSystemImageName
            )
        case .nounType:
            guard let type = try fetchNounType(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: type.displayTitle,
                subtitle: "Thing Type",
                detail: type.summary,
                isArchived: type.archivedAt != nil,
                date: type.updatedAt,
                status: "\(type.fieldDefinitions.count) fields",
                systemImageName: type.iconName.isEmpty ? EntityKind.nounType.defaultSystemImageName : type.iconName
            )
        case .noun:
            guard let noun = try fetchNoun(id: entity.itemID) else { return nil }
            let typeName = try noun.typeID.flatMap { try fetchNounType(id: $0)?.displayTitle } ?? "Thing"
            return EntitySummary(
                reference: entity,
                title: noun.displayTitle,
                subtitle: typeName,
                detail: noun.body,
                isArchived: noun.archivedAt != nil,
                date: noun.updatedAt,
                status: noun.tags.joined(separator: ", "),
                systemImageName: noun.iconName.isEmpty ? EntityKind.noun.defaultSystemImageName : noun.iconName
            )
        case .report:
            guard let report = try fetchReport(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: report.displayTitle,
                subtitle: report.classification.rawValue.capitalized,
                detail: report.body.isEmpty ? report.sourceText : report.body,
                isArchived: report.archivedAt != nil,
                date: report.updatedAt,
                status: report.reportType,
                systemImageName: EntityKind.report.defaultSystemImageName
            )
        case .webLink:
            guard let link = try fetchWebLink(id: entity.itemID) else { return nil }
            return EntitySummary(
                reference: entity,
                title: link.displayTitle,
                subtitle: link.siteName.isEmpty ? link.normalizedURL : link.siteName,
                detail: link.summary,
                isArchived: link.archivedAt != nil,
                date: link.fetchedAt ?? link.updatedAt,
                status: link.status.rawValue.capitalized,
                systemImageName: EntityKind.webLink.defaultSystemImageName
            )
        }
    }

    func entitySummaries(kind: EntityKind, query: String = "", includeArchived: Bool = false) throws -> [EntitySummary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let all: [EntitySummary]
        switch kind {
        case .note:
            var filters = SearchFilters.empty
            filters.includeArchived = includeArchived
            all = try fetchNotes(filters: filters).map {
                EntitySummary(
                    reference: EntityReference(kind: .note, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: EntityKind.note.displayName,
                    detail: $0.body,
                    isArchived: $0.archivedAt != nil,
                    date: $0.createdAt,
                    status: $0.isUrgent ? "Urgent" : $0.followUpRequired ? "Follow-up" : "",
                    systemImageName: EntityKind.note.defaultSystemImageName
                )
            }
        case .document:
            all = try fetchDocuments(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .document, itemID: $0.id),
                    title: $0.title.isEmpty ? "Untitled document" : $0.title,
                    subtitle: $0.category,
                    detail: $0.notes,
                    isArchived: $0.archivedAt != nil,
                    date: $0.expirationDate ?? $0.receivedDate ?? $0.createdAt,
                    status: $0.submittedWhen == nil ? "" : "Submitted",
                    systemImageName: EntityKind.document.defaultSystemImageName
                )
            }
        case .contact:
            all = try fetchContacts(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .contact, itemID: $0.id),
                    title: $0.name.isEmpty ? "Unnamed contact" : $0.name,
                    subtitle: [$0.organization, $0.role].filter { !$0.isEmpty }.joined(separator: " - "),
                    detail: [$0.phone, $0.email, $0.relationshipNotes].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.nextFollowUpDate ?? $0.lastContactDate ?? $0.createdAt,
                    status: $0.nextFollowUpDate == nil ? "" : "Follow-up",
                    systemImageName: EntityKind.contact.defaultSystemImageName
                )
            }
        case .benefitApplication:
            all = try fetchApplications(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .benefitApplication, itemID: $0.id),
                    title: $0.programName.isEmpty ? "Untitled application" : $0.programName,
                    subtitle: $0.status.rawValue,
                    detail: [$0.agency, $0.caseNumber, $0.nextAction, $0.notes].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.applicationDate ?? $0.createdAt,
                    status: $0.status.rawValue,
                    systemImageName: EntityKind.benefitApplication.defaultSystemImageName
                )
            }
        case .appointment:
            all = try fetchAppointments(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .appointment, itemID: $0.id),
                    title: $0.title.isEmpty ? "Untitled appointment" : $0.title,
                    subtitle: $0.isUnscheduled ? "" : $0.date.compactStamp,
                    detail: [$0.location, $0.personOrOrganization, $0.purpose, $0.followUp].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.isUnscheduled ? nil : $0.date,
                    status: $0.isUnscheduled ? "Unscheduled" : ($0.result.isEmpty ? "" : "Completed"),
                    systemImageName: EntityKind.appointment.defaultSystemImageName
                )
            }
        case .dailyLog:
            all = try fetchDailyLogs(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .dailyLog, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: $0.logDate.compactStamp,
                    detail: [$0.whereStayed, $0.majorEvents, $0.followUp].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.logDate,
                    status: $0.followUp.isEmpty ? "" : "Follow-up",
                    systemImageName: EntityKind.dailyLog.defaultSystemImageName
                )
            }
        case .moodEntry:
            all = try fetchMoodEntries(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .moodEntry, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: "Stress \($0.stress) / Disreg \($0.disregulation) / Threes' \($0.teslaBatteryPercent.map { "\($0)%" } ?? "n/a")",
                    detail: [$0.note, $0.moneyAvailable, $0.flags.map(\.rawValue).joined(separator: " ")].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.entryDate,
                    status: $0.flags.map(\.rawValue).joined(separator: ", "),
                    systemImageName: EntityKind.moodEntry.defaultSystemImageName
                )
            }
        case .task:
            all = try fetchTasks(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .task, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: $0.status.displayName,
                    detail: [$0.notes, $0.owner?.stableID ?? ""].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.dueDate ?? $0.createdAt,
                    status: $0.priority == .normal ? $0.status.displayName : $0.priority.displayName,
                    systemImageName: EntityKind.task.defaultSystemImageName
                )
            }
        case .nounType:
            all = try fetchNounTypes(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .nounType, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: "Thing Type",
                    detail: [$0.summary, $0.fieldDefinitions.map(\.name).joined(separator: " ")].joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.updatedAt,
                    status: "\($0.fieldDefinitions.count) fields",
                    systemImageName: $0.iconName.isEmpty ? EntityKind.nounType.defaultSystemImageName : $0.iconName
                )
            }
        case .noun:
            let typesByID = Dictionary(uniqueKeysWithValues: try fetchNounTypes(includeArchived: true).map { ($0.id, $0.displayTitle) })
            all = try fetchNouns(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .noun, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: $0.typeID.flatMap { typesByID[$0] } ?? "Thing",
                    detail: [$0.body, $0.fieldValues.map(\.stringValue).joined(separator: " ")].joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.updatedAt,
                    status: $0.tags.joined(separator: ", "),
                    systemImageName: $0.iconName.isEmpty ? EntityKind.noun.defaultSystemImageName : $0.iconName
                )
            }
        case .report:
            all = try fetchReports(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .report, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: $0.classification.rawValue.capitalized,
                    detail: [$0.body, $0.sourceText, $0.sourceURL].filter { !$0.isEmpty }.joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.updatedAt,
                    status: $0.reportType,
                    systemImageName: EntityKind.report.defaultSystemImageName
                )
            }
        case .webLink:
            all = try fetchWebLinks(includeArchived: includeArchived).map {
                EntitySummary(
                    reference: EntityReference(kind: .webLink, itemID: $0.id),
                    title: $0.displayTitle,
                    subtitle: $0.siteName.isEmpty ? $0.normalizedURL : $0.siteName,
                    detail: [$0.summary, $0.normalizedURL].joined(separator: " "),
                    isArchived: $0.archivedAt != nil,
                    date: $0.fetchedAt ?? $0.updatedAt,
                    status: $0.status.rawValue.capitalized,
                    systemImageName: EntityKind.webLink.defaultSystemImageName
                )
            }
        }

        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) ||
            $0.subtitle.localizedCaseInsensitiveContains(trimmed) ||
            $0.detail.localizedCaseInsensitiveContains(trimmed)
        }
    }

    func search(query: String, filters: SearchFilters = .empty) throws -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return try fetchNotes(filters: filters).map {
                SearchResult(
                    entityKind: EntityKind.note.searchIndexKind,
                    entityID: $0.id,
                    title: $0.displayTitle,
                    snippet: $0.body,
                    tags: $0.tags,
                    createdAt: $0.createdAt
                )
            }
        }

        let ftsQuery = SQLiteStore.ftsQuery(for: trimmed)
        guard !ftsQuery.isEmpty else { return [] }

        let sql = """
        SELECT entityKind, entityID, title, body, tags
        FROM search_index
        WHERE search_index MATCH ?
        LIMIT 100
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, ftsQuery)

        var results: [SearchResult] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let kind = text(statement, 0)
            let idString = text(statement, 1)
            guard let id = UUID(uuidString: idString) else { continue }
            let title = text(statement, 2)
            let body = text(statement, 3)
            let tags = decode([String].self, from: text(statement, 4), default: [])

            if kind == "note", let note = try fetchNote(id: id), !(try noteMatches(note, filters: filters)) {
                continue
            }
            if kind == "attachment",
               !(try attachmentMatches(id: id, tags: tags, filters: filters)) {
                continue
            }
            if let entityKind = EntityKind(searchIndexKind: kind),
               entityKind != .note,
               !(try entityMatches(EntityReference(kind: entityKind, itemID: id), tags: tags, filters: filters)) {
                continue
            }

            results.append(
                SearchResult(
                    entityKind: kind,
                    entityID: id,
                    title: title,
                    snippet: body,
                    tags: tags,
                    createdAt: nil
                )
            )
        }
        return results
    }

    private func entityMatches(_ entity: EntityReference, tags: [String], filters: SearchFilters) throws -> Bool {
        guard let summary = try entitySummary(for: entity) else { return false }
        if !filters.includeArchived, summary.isArchived { return false }
        if filters.pinnedOnly || filters.urgentOnly || filters.unresolvedFollowUp { return false }

        let trimmedTag = filters.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTag.isEmpty,
           !tags.contains(where: { $0.localizedCaseInsensitiveContains(trimmedTag) }) {
            return false
        }

        if let startDate = filters.startDate,
           let createdAt = try createdDate(for: entity),
           createdAt < startDate {
            return false
        }
        if let endDate = filters.endDate,
           let createdAt = try createdDate(for: entity),
           createdAt > endDate {
            return false
        }

        if filters.hasAttachment,
           !(try entityHasAttachment(entity)) {
            return false
        }

        if filters.linkedToBinder,
           try fetchRecordLinks(for: entity).isEmpty,
           !(try entityHasSourceNote(entity)) {
            return false
        }

        return true
    }

    private func attachmentMatches(id: UUID, tags: [String], filters: SearchFilters) throws -> Bool {
        guard let attachment = try fetchAttachment(id: id) else { return false }

        let trimmedTag = filters.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTag.isEmpty,
           !tags.contains(where: { $0.localizedCaseInsensitiveContains(trimmedTag) }) {
            return false
        }
        if let startDate = filters.startDate, attachment.createdAt < startDate { return false }
        if let endDate = filters.endDate, attachment.createdAt > endDate { return false }

        guard let owner = entityReference(ownerKind: attachment.ownerKind, ownerID: attachment.ownerID) else {
            return false
        }
        if !filters.includeArchived,
           try entitySummary(for: owner)?.isArchived == true {
            return false
        }
        if filters.pinnedOnly || filters.urgentOnly || filters.unresolvedFollowUp {
            guard owner.kind == .note,
                  let note = try fetchNote(id: owner.itemID) else { return false }
            return try noteMatches(note, filters: filters)
        }
        if filters.linkedToBinder,
           try fetchRecordLinks(for: owner).isEmpty,
           !(try entityHasSourceNote(owner)) {
            return false
        }
        return true
    }

    private func noteMatches(_ note: FieldNote, filters: SearchFilters) throws -> Bool {
        if let startDate = filters.startDate, note.createdAt < startDate { return false }
        if let endDate = filters.endDate, note.createdAt > endDate { return false }
        let trimmedTag = filters.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTag.isEmpty,
           !note.tags.contains(where: { $0.localizedCaseInsensitiveContains(trimmedTag) }) {
            return false
        }
        if filters.pinnedOnly, !note.isPinned { return false }
        if filters.urgentOnly, !note.isUrgent { return false }
        if filters.linkedToBinder, note.linkedBinderID == nil { return false }
        if filters.unresolvedFollowUp, !note.followUpRequired { return false }
        if filters.hasAttachment, try fetchAttachments(ownerID: note.id).isEmpty { return false }
        if !filters.includeArchived, note.archivedAt != nil { return false }
        return true
    }

    private func createdDate(for entity: EntityReference) throws -> Date? {
        switch entity.kind {
        case .note: return try fetchNote(id: entity.itemID)?.createdAt
        case .document: return try fetchDocument(id: entity.itemID)?.createdAt
        case .contact: return try fetchContact(id: entity.itemID)?.createdAt
        case .benefitApplication: return try fetchApplication(id: entity.itemID)?.createdAt
        case .appointment: return try fetchAppointment(id: entity.itemID)?.createdAt
        case .dailyLog: return try fetchDailyLog(id: entity.itemID)?.createdAt
        case .moodEntry: return try fetchMoodEntry(id: entity.itemID)?.createdAt
        case .task: return try fetchTask(id: entity.itemID)?.createdAt
        case .nounType: return try fetchNounType(id: entity.itemID)?.createdAt
        case .noun: return try fetchNoun(id: entity.itemID)?.createdAt
        case .report: return try fetchReport(id: entity.itemID)?.createdAt
        case .webLink: return try fetchWebLink(id: entity.itemID)?.createdAt
        }
    }

    private func entityHasAttachment(_ entity: EntityReference) throws -> Bool {
        switch entity.kind {
        case .note:
            return try !fetchAttachments(ownerID: entity.itemID).isEmpty
        case .document:
            let document = try fetchDocument(id: entity.itemID)
            let ownedAttachments = try fetchAttachments(ownerID: entity.itemID)
            return document?.attachmentID != nil || !ownedAttachments.isEmpty
        case .webLink:
            guard let link = try fetchWebLink(id: entity.itemID) else { return false }
            return link.imageAttachmentID != nil || link.faviconAttachmentID != nil
        case .contact, .benefitApplication, .appointment, .dailyLog, .moodEntry, .task, .nounType, .noun, .report:
            return false
        }
    }

    private func entityHasSourceNote(_ entity: EntityReference) throws -> Bool {
        switch entity.kind {
        case .note:
            return try fetchNote(id: entity.itemID)?.linkedBinderID != nil
        case .document:
            return try fetchDocument(id: entity.itemID)?.sourceNoteID != nil
        case .contact:
            return try fetchContact(id: entity.itemID)?.sourceNoteID != nil
        case .benefitApplication:
            return try fetchApplication(id: entity.itemID)?.sourceNoteID != nil
        case .appointment:
            return try fetchAppointment(id: entity.itemID)?.sourceNoteID != nil
        case .dailyLog:
            return try fetchDailyLog(id: entity.itemID)?.sourceNoteID != nil
        case .task:
            return try fetchTask(id: entity.itemID)?.owner != nil
        case .webLink:
            return try fetchWebLink(id: entity.itemID)?.sourceEntity != nil
        case .moodEntry, .nounType, .noun, .report:
            return false
        }
    }

    private func entityReference(ownerKind: AttachmentOwnerKind, ownerID: UUID) -> EntityReference? {
        switch ownerKind {
        case .note:
            return EntityReference(kind: .note, itemID: ownerID)
        case .document:
            return EntityReference(kind: .document, itemID: ownerID)
        }
    }

    private func insertRecordLink(_ link: RecordLink) throws {
        let sql = """
        INSERT INTO record_links (
            id, sourceKind, sourceID, targetKind, targetID, relationship, note, createdAt
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            sourceKind = excluded.sourceKind,
            sourceID = excluded.sourceID,
            targetKind = excluded.targetKind,
            targetID = excluded.targetID,
            relationship = excluded.relationship,
            note = excluded.note,
            createdAt = excluded.createdAt;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, link.id.uuidString)
        bind(statement, 2, link.source.kind.rawValue)
        bind(statement, 3, link.source.itemID.uuidString)
        bind(statement, 4, link.target.kind.rawValue)
        bind(statement, 5, link.target.itemID.uuidString)
        bind(statement, 6, link.relationship.rawValue)
        bind(statement, 7, link.note)
        bind(statement, 8, link.createdAt.timeIntervalSince1970)
        try stepDone(statement)
    }

    private func findExistingLink(source: EntityReference, target: EntityReference, relationship: LinkRelationship) throws -> RecordLink? {
        let sql = """
        SELECT * FROM record_links
        WHERE relationship = ?
        AND (
            (sourceKind = ? AND sourceID = ? AND targetKind = ? AND targetID = ?)
            OR
            (sourceKind = ? AND sourceID = ? AND targetKind = ? AND targetID = ?)
        )
        LIMIT 1
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, relationship.rawValue)
        bind(statement, 2, source.kind.rawValue)
        bind(statement, 3, source.itemID.uuidString)
        bind(statement, 4, target.kind.rawValue)
        bind(statement, 5, target.itemID.uuidString)
        bind(statement, 6, target.kind.rawValue)
        bind(statement, 7, target.itemID.uuidString)
        bind(statement, 8, source.kind.rawValue)
        bind(statement, 9, source.itemID.uuidString)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try decodeRecordLink(statement)
    }

    private func setArchiveDate(_ archivedAt: Date?, for entity: EntityReference) throws {
        let statement = try prepare("UPDATE \(tableName(for: entity.kind)) SET archivedAt = ?, updatedAt = ? WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, archivedAt)
        bind(statement, 2, Date().timeIntervalSince1970)
        bind(statement, 3, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func entityExists(_ entity: EntityReference) throws -> Bool {
        let statement = try prepare("SELECT 1 FROM \(tableName(for: entity.kind)) WHERE id = ? LIMIT 1")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.itemID.uuidString)
        return sqlite3_step(statement) == SQLITE_ROW
    }

    private func pruneInvalidRecordLinks() throws {
        for link in try fetchRecordLinks() {
            guard try entityExists(link.source), try entityExists(link.target) else {
                try deleteRecordLink(id: link.id)
                continue
            }
        }
    }

    private func repairNoteBinderReferences() throws {
        var filters = SearchFilters.empty
        filters.includeArchived = true
        for note in try fetchNotes(filters: filters) {
            guard let binderKind = note.linkedBinderKind,
                  let binderID = note.linkedBinderID,
                  let kind = EntityKind(binderKind: binderKind) else { continue }
            let target = EntityReference(kind: kind, itemID: binderID)
            guard try entityExists(target) else {
                var updated = note
                updated.linkedBinderKind = nil
                updated.linkedBinderID = nil
                updated.updatedAt = Date()
                try upsertNote(updated)
                continue
            }
            if try findExistingLink(source: EntityReference(kind: .note, itemID: note.id), target: target, relationship: .source) == nil {
                try insertRecordLink(RecordLink(source: EntityReference(kind: .note, itemID: note.id), target: target, relationship: .source))
            }
        }
    }

    private func repairSourceNoteReferences() throws {
        var filters = SearchFilters.empty
        filters.includeArchived = true
        let validNoteIDs = Set(try fetchNotes(filters: filters).map(\.id))

        for document in try fetchDocuments(includeArchived: true) {
            guard let sourceNoteID = document.sourceNoteID, !validNoteIDs.contains(sourceNoteID) else { continue }
            var updated = document
            updated.sourceNoteID = nil
            updated.updatedAt = Date()
            try upsertDocument(updated)
        }
        for contact in try fetchContacts(includeArchived: true) {
            guard let sourceNoteID = contact.sourceNoteID, !validNoteIDs.contains(sourceNoteID) else { continue }
            var updated = contact
            updated.sourceNoteID = nil
            updated.updatedAt = Date()
            try upsertContact(updated)
        }
        for application in try fetchApplications(includeArchived: true) {
            guard let sourceNoteID = application.sourceNoteID, !validNoteIDs.contains(sourceNoteID) else { continue }
            var updated = application
            updated.sourceNoteID = nil
            updated.updatedAt = Date()
            try upsertApplication(updated)
        }
        for appointment in try fetchAppointments(includeArchived: true) {
            guard let sourceNoteID = appointment.sourceNoteID, !validNoteIDs.contains(sourceNoteID) else { continue }
            var updated = appointment
            updated.sourceNoteID = nil
            updated.updatedAt = Date()
            try upsertAppointment(updated)
        }
        for log in try fetchDailyLogs(includeArchived: true) {
            guard let sourceNoteID = log.sourceNoteID, !validNoteIDs.contains(sourceNoteID) else { continue }
            var updated = log
            updated.sourceNoteID = nil
            updated.updatedAt = Date()
            try upsertDailyLog(updated)
        }
    }

    private func repairTaskOwners() throws {
        for task in try fetchTasks(includeArchived: true) {
            guard let owner = task.owner, !(try entityExists(owner)) else { continue }
            var updated = task
            updated.owner = nil
            updated.updatedAt = Date()
            try upsertTask(updated)
        }
    }

    private func repairWebLinkSources() throws {
        for link in try fetchWebLinks(includeArchived: true) {
            guard let sourceEntity = link.sourceEntity, !(try entityExists(sourceEntity)) else { continue }
            var updated = link
            updated.sourceEntity = nil
            updated.updatedAt = Date()
            try upsertWebLink(updated)
        }
    }

    private func repairNounTypeReferences() throws {
        let validTypeIDs = Set(try fetchNounTypes(includeArchived: true).map(\.id))
        for noun in try fetchNouns(includeArchived: true) {
            guard let typeID = noun.typeID, !validTypeIDs.contains(typeID) else { continue }
            var updated = noun
            updated.typeID = nil
            updated.updatedAt = Date()
            try upsertNoun(updated)
        }
    }

    private func repairNounLinkedEntities() throws {
        for noun in try fetchNouns(includeArchived: true) {
            var didChange = false
            let repairedValues = try noun.fieldValues.map { value -> NounFieldValue in
                guard let linkedEntity = value.linkedEntity else { return value }
                guard try entityExists(linkedEntity) else {
                    var cleared = value
                    cleared.linkedEntity = nil
                    didChange = true
                    return cleared
                }
                return value
            }
            guard didChange else { continue }
            var updated = noun
            updated.fieldValues = repairedValues
            updated.updatedAt = Date()
            try upsertNoun(updated)
        }
    }

    private func deleteLinks(for entity: EntityReference) throws {
        let statement = try prepare("""
        DELETE FROM record_links
        WHERE (sourceKind = ? AND sourceID = ?) OR (targetKind = ? AND targetID = ?)
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        bind(statement, 3, entity.kind.rawValue)
        bind(statement, 4, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func deleteReminderRules(for entity: EntityReference) throws {
        let deleteSearch = try prepare("""
        DELETE FROM search_index
        WHERE entityKind = 'reminder'
        AND entityID IN (SELECT id FROM reminder_rules WHERE targetKind = ? AND targetID = ?)
        """)
        defer { sqlite3_finalize(deleteSearch) }
        bind(deleteSearch, 1, entity.kind.rawValue)
        bind(deleteSearch, 2, entity.itemID.uuidString)
        try stepDone(deleteSearch)

        let statement = try prepare("DELETE FROM reminder_rules WHERE targetKind = ? AND targetID = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func deleteSearchIndex(for entity: EntityReference) throws {
        let statement = try prepare("DELETE FROM search_index WHERE entityKind = ? AND entityID = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.searchIndexKind)
        bind(statement, 2, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func deleteDisplayStyle(for entity: EntityReference) throws {
        let statement = try prepare("DELETE FROM item_display_styles WHERE entityKind = ? AND entityID = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func deleteDateSignals(for entity: EntityReference) throws {
        let statement = try prepare("DELETE FROM entity_dates WHERE entityKind = ? AND entityID = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, entity.kind.rawValue)
        bind(statement, 2, entity.itemID.uuidString)
        try stepDone(statement)
    }

    private func refreshDateSignals(for note: FieldNote) throws {
        let entity = EntityReference(kind: .note, itemID: note.id)
        try replaceDateSignals([
            EntityDateSignal(entity: entity, date: note.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: note.updatedAt, label: .updated)
        ], for: entity)
    }

    private func refreshDateSignals(for document: BinderDocument) throws {
        let entity = EntityReference(kind: .document, itemID: document.id)
        var signals = [
            EntityDateSignal(entity: entity, date: document.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: document.updatedAt, label: .updated)
        ]
        if let receivedDate = document.receivedDate {
            signals.append(EntityDateSignal(entity: entity, date: receivedDate, label: .created))
        }
        if let expirationDate = document.expirationDate {
            signals.append(EntityDateSignal(entity: entity, date: expirationDate, label: .expiration))
        }
        if let submittedWhen = document.submittedWhen {
            signals.append(EntityDateSignal(entity: entity, date: submittedWhen, label: .submitted, isCompleted: true))
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for contact: BinderContact) throws {
        let entity = EntityReference(kind: .contact, itemID: contact.id)
        var signals = [
            EntityDateSignal(entity: entity, date: contact.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: contact.updatedAt, label: .updated)
        ]
        if let lastContactDate = contact.lastContactDate {
            signals.append(EntityDateSignal(entity: entity, date: lastContactDate, label: .updated, isCompleted: true))
        }
        if let nextFollowUpDate = contact.nextFollowUpDate {
            signals.append(EntityDateSignal(entity: entity, date: nextFollowUpDate, label: .followUp))
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for application: BenefitApplication) throws {
        let entity = EntityReference(kind: .benefitApplication, itemID: application.id)
        var signals = [
            EntityDateSignal(entity: entity, date: application.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: application.updatedAt, label: .updated)
        ]
        if let applicationDate = application.applicationDate {
            signals.append(EntityDateSignal(entity: entity, date: applicationDate, label: .created))
        }
        for date in Self.detectedDates(in: [application.deadlines, application.nextAction, application.appointments].joined(separator: "\n")) {
            signals.append(EntityDateSignal(entity: entity, date: date, label: .deadline))
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for appointment: AppointmentRecord) throws {
        let entity = EntityReference(kind: .appointment, itemID: appointment.id)
        var signals = [
            EntityDateSignal(entity: entity, date: appointment.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: appointment.updatedAt, label: .updated)
        ]
        if !appointment.isUnscheduled {
            signals.append(
                EntityDateSignal(entity: entity, date: appointment.date, label: .appointment, isCompleted: !appointment.result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for log: DailyLog) throws {
        let entity = EntityReference(kind: .dailyLog, itemID: log.id)
        try replaceDateSignals([
            EntityDateSignal(entity: entity, date: log.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: log.updatedAt, label: .updated),
            EntityDateSignal(entity: entity, date: log.logDate, label: .logDate)
        ], for: entity)
    }

    private func refreshDateSignals(for entry: MoodEntry) throws {
        let entity = EntityReference(kind: .moodEntry, itemID: entry.id)
        try replaceDateSignals([
            EntityDateSignal(entity: entity, date: entry.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: entry.updatedAt, label: .updated),
            EntityDateSignal(entity: entity, date: entry.entryDate, label: .moodDate)
        ], for: entity)
    }

    private func refreshDateSignals(for task: TaskItem) throws {
        let entity = EntityReference(kind: .task, itemID: task.id)
        var signals = [
            EntityDateSignal(entity: entity, date: task.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: task.updatedAt, label: .updated)
        ]
        if let dueDate = task.dueDate {
            signals.append(EntityDateSignal(entity: entity, date: dueDate, label: .deadline, isCompleted: task.completedAt != nil || task.status == .done))
        }
        if let completedAt = task.completedAt {
            signals.append(EntityDateSignal(entity: entity, date: completedAt, label: .updated, isCompleted: true))
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for type: NounType) throws {
        let entity = EntityReference(kind: .nounType, itemID: type.id)
        try replaceDateSignals([
            EntityDateSignal(entity: entity, date: type.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: type.updatedAt, label: .updated)
        ], for: entity)
    }

    private func refreshDateSignals(for noun: NounEntry) throws {
        let entity = EntityReference(kind: .noun, itemID: noun.id)
        var signals = [
            EntityDateSignal(entity: entity, date: noun.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: noun.updatedAt, label: .updated)
        ]
        for value in noun.fieldValues {
            if let dateValue = value.dateValue {
                signals.append(EntityDateSignal(entity: entity, date: dateValue, label: .updated))
            }
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func refreshDateSignals(for report: ReportEntry) throws {
        let entity = EntityReference(kind: .report, itemID: report.id)
        try replaceDateSignals([
            EntityDateSignal(entity: entity, date: report.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: report.updatedAt, label: .updated)
        ], for: entity)
    }

    private func refreshDateSignals(for link: WebLinkMetadata) throws {
        let entity = EntityReference(kind: .webLink, itemID: link.id)
        var signals = [
            EntityDateSignal(entity: entity, date: link.createdAt, label: .created),
            EntityDateSignal(entity: entity, date: link.updatedAt, label: .updated)
        ]
        if let fetchedAt = link.fetchedAt {
            signals.append(EntityDateSignal(entity: entity, date: fetchedAt, label: .updated, isCompleted: link.status == .fetched || link.status == .cached))
        }
        try replaceDateSignals(signals, for: entity)
    }

    private func replaceDateSignals(_ signals: [EntityDateSignal], for entity: EntityReference) throws {
        try deleteDateSignals(for: entity)
        for signal in signals {
            try upsertEntityDateSignal(signal)
        }
    }

    private static func detectedDates(in text: String) -> [Date] {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.matches(in: text, options: [], range: range).compactMap(\.date)
    }

    private func clearReferences(to entity: EntityReference) throws {
        if let binderKind = entity.kind.binderKind {
            let clearNote = try prepare("""
            UPDATE notes
            SET linkedBinderKind = NULL, linkedBinderID = NULL, updatedAt = ?
            WHERE linkedBinderKind = ? AND linkedBinderID = ?
            """)
            defer { sqlite3_finalize(clearNote) }
            bind(clearNote, 1, Date().timeIntervalSince1970)
            bind(clearNote, 2, binderKind.rawValue)
            bind(clearNote, 3, entity.itemID.uuidString)
            try stepDone(clearNote)
        }

        if entity.kind == .note {
            for table in ["documents", "contacts", "applications", "appointments", "daily_logs"] {
                let statement = try prepare("UPDATE \(table) SET sourceNoteID = NULL, updatedAt = ? WHERE sourceNoteID = ?")
                defer { sqlite3_finalize(statement) }
                bind(statement, 1, Date().timeIntervalSince1970)
                bind(statement, 2, entity.itemID.uuidString)
                try stepDone(statement)
            }
        }

        if entity.kind == .nounType {
            let statement = try prepare("UPDATE nouns SET typeID = NULL, updatedAt = ? WHERE typeID = ?")
            defer { sqlite3_finalize(statement) }
            bind(statement, 1, Date().timeIntervalSince1970)
            bind(statement, 2, entity.itemID.uuidString)
            try stepDone(statement)
        }

        for task in try fetchTasks(includeArchived: true) where task.owner == entity {
            var updated = task
            updated.owner = nil
            updated.updatedAt = Date()
            try upsertTask(updated)
        }

        for link in try fetchWebLinks(includeArchived: true) where link.sourceEntity == entity {
            var updated = link
            updated.sourceEntity = nil
            updated.updatedAt = Date()
            try upsertWebLink(updated)
        }

        for noun in try fetchNouns(includeArchived: true) {
            let repairedValues = noun.fieldValues.map { value -> NounFieldValue in
                guard value.linkedEntity == entity else { return value }
                var cleared = value
                cleared.linkedEntity = nil
                return cleared
            }
            guard repairedValues != noun.fieldValues else { continue }
            var updated = noun
            updated.fieldValues = repairedValues
            updated.updatedAt = Date()
            try upsertNoun(updated)
        }
    }

    private func tableName(for kind: EntityKind) -> String {
        switch kind {
        case .note: return "notes"
        case .document: return "documents"
        case .contact: return "contacts"
        case .benefitApplication: return "applications"
        case .appointment: return "appointments"
        case .dailyLog: return "daily_logs"
        case .moodEntry: return "mood_entries"
        case .task: return "tasks"
        case .nounType: return "noun_types"
        case .noun: return "nouns"
        case .report: return "reports"
        case .webLink: return "web_links"
        }
    }

    private func index(entityKind: String, entityID: UUID, title: String, body: String, tags: [String], metadata: String) throws {
        let delete = try prepare("DELETE FROM search_index WHERE entityKind = ? AND entityID = ?")
        defer { sqlite3_finalize(delete) }
        bind(delete, 1, entityKind)
        bind(delete, 2, entityID.uuidString)
        try stepDone(delete)

        let insert = try prepare("INSERT INTO search_index (entityKind, entityID, title, body, tags, metadata) VALUES (?, ?, ?, ?, ?, ?)")
        defer { sqlite3_finalize(insert) }
        bind(insert, 1, entityKind)
        bind(insert, 2, entityID.uuidString)
        bind(insert, 3, title)
        bind(insert, 4, body)
        bind(insert, 5, encode(tags))
        bind(insert, 6, metadata)
        try stepDone(insert)
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK else {
            throw SQLiteStoreError.stepFailed(message)
        }
    }

    private func performTransaction(_ work: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            try work()
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteStoreError.prepareFailed(message)
        }
        return statement
    }

    private func stepDone(_ statement: OpaquePointer?) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw SQLiteStoreError.stepFailed(message)
        }
    }

    private var message: String {
        database.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
    }
}

private enum SQLiteValue {
    case text(String)
    case double(Double)
}

private extension SQLiteStore {
    func bindAll(_ statement: OpaquePointer?, _ values: [SQLiteValue]) {
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case .text(let text): bind(statement, index, text)
            case .double(let number): bind(statement, index, number)
            }
        }
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: String?) {
        guard let value else {
            sqlite3_bind_null(statement, index)
            return
        }
        sqlite3_bind_text(statement, index, value, -1, sqliteTransient)
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Double) {
        sqlite3_bind_double(statement, index, value)
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Double?) {
        guard let value else {
            sqlite3_bind_null(statement, index)
            return
        }
        sqlite3_bind_double(statement, index, value)
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Int) {
        sqlite3_bind_int(statement, index, Int32(value))
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Int?) {
        guard let value else {
            sqlite3_bind_null(statement, index)
            return
        }
        sqlite3_bind_int(statement, index, Int32(value))
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Bool) {
        sqlite3_bind_int(statement, index, value ? 1 : 0)
    }

    func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: Date?) {
        guard let value else {
            sqlite3_bind_null(statement, index)
            return
        }
        sqlite3_bind_double(statement, index, value.timeIntervalSince1970)
    }

    func text(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let cString = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: cString)
    }

    func optionalText(_ statement: OpaquePointer?, _ index: Int32) -> String? {
        sqlite3_column_type(statement, index) == SQLITE_NULL ? nil : text(statement, index)
    }

    func bool(_ statement: OpaquePointer?, _ index: Int32) -> Bool {
        sqlite3_column_int(statement, index) == 1
    }

    func date(_ statement: OpaquePointer?, _ index: Int32) -> Date {
        Date(timeIntervalSince1970: sqlite3_column_double(statement, index))
    }

    func optionalDate(_ statement: OpaquePointer?, _ index: Int32) -> Date? {
        sqlite3_column_type(statement, index) == SQLITE_NULL ? nil : date(statement, index)
    }

    func uuid(_ statement: OpaquePointer?, _ index: Int32) throws -> UUID {
        let value = text(statement, index)
        guard let uuid = UUID(uuidString: value) else { throw SQLiteStoreError.invalidIdentifier(value) }
        return uuid
    }

    func optionalUUID(_ statement: OpaquePointer?, _ index: Int32) -> UUID? {
        optionalText(statement, index).flatMap(UUID.init(uuidString:))
    }

    func optionalInt(_ statement: OpaquePointer?, _ index: Int32) -> Int? {
        sqlite3_column_type(statement, index) == SQLITE_NULL ? nil : Int(sqlite3_column_int(statement, index))
    }

    func optionalDouble(_ statement: OpaquePointer?, _ index: Int32) -> Double? {
        sqlite3_column_type(statement, index) == SQLITE_NULL ? nil : sqlite3_column_double(statement, index)
    }

    func encode<T: Encodable>(_ value: T) -> String {
        guard let data = try? encoder.encode(value), let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    func decode<T: Decodable>(_ type: T.Type, from string: String, default defaultValue: T) -> T {
        guard let data = string.data(using: .utf8), let value = try? decoder.decode(type, from: data) else {
            return defaultValue
        }
        return value
    }

    func decodeNote(_ statement: OpaquePointer?) throws -> FieldNote {
        let kind = optionalText(statement, 10).flatMap(BinderKind.init(rawValue:))
        return FieldNote(
            id: try uuid(statement, 0),
            title: text(statement, 1),
            body: text(statement, 2),
            createdAt: date(statement, 3),
            updatedAt: date(statement, 4),
            tags: decode([String].self, from: text(statement, 5), default: []),
            isPinned: bool(statement, 6),
            isUrgent: bool(statement, 7),
            location: text(statement, 8),
            mood: text(statement, 9),
            linkedBinderKind: kind,
            linkedBinderID: optionalUUID(statement, 11),
            checklistItems: decode([ChecklistItem].self, from: text(statement, 12), default: []),
            followUpRequired: bool(statement, 13),
            archivedAt: optionalDate(statement, 14)
        )
    }

    func decodeAttachment(_ statement: OpaquePointer?) throws -> NoteAttachment {
        NoteAttachment(
            id: try uuid(statement, 0),
            ownerKind: AttachmentOwnerKind(rawValue: text(statement, 1)) ?? .note,
            ownerID: try uuid(statement, 2),
            fileName: text(statement, 3),
            relativePath: text(statement, 4),
            mimeType: text(statement, 5),
            createdAt: date(statement, 6),
            searchableText: text(statement, 7)
        )
    }

    func decodeDocument(_ statement: OpaquePointer?) throws -> BinderDocument {
        BinderDocument(
            id: try uuid(statement, 0),
            title: text(statement, 1),
            category: text(statement, 2),
            attachmentID: optionalUUID(statement, 3),
            receivedDate: optionalDate(statement, 4),
            issuingOrganization: text(statement, 5),
            expirationDate: optionalDate(statement, 6),
            submittedTo: text(statement, 7),
            submittedWhen: optionalDate(statement, 8),
            notes: text(statement, 9),
            linkedApplicationID: optionalUUID(statement, 10),
            linkedContactID: optionalUUID(statement, 11),
            sourceNoteID: optionalUUID(statement, 12),
            createdAt: date(statement, 13),
            updatedAt: date(statement, 14),
            archivedAt: optionalDate(statement, 15)
        )
    }

    func decodeContact(_ statement: OpaquePointer?) throws -> BinderContact {
        BinderContact(
            id: try uuid(statement, 0),
            name: text(statement, 1),
            organization: text(statement, 2),
            role: text(statement, 3),
            phone: text(statement, 4),
            email: text(statement, 5),
            officeAddress: text(statement, 6),
            hours: text(statement, 7),
            preferredContactMethod: text(statement, 8),
            relationshipNotes: text(statement, 9),
            lastContactDate: optionalDate(statement, 10),
            nextFollowUpDate: optionalDate(statement, 11),
            sourceNoteID: optionalUUID(statement, 12),
            createdAt: date(statement, 13),
            updatedAt: date(statement, 14),
            archivedAt: optionalDate(statement, 15)
        )
    }

    func decodeApplication(_ statement: OpaquePointer?) throws -> BenefitApplication {
        BenefitApplication(
            id: try uuid(statement, 0),
            programName: text(statement, 1),
            agency: text(statement, 2),
            status: BenefitStatus(rawValue: text(statement, 3)) ?? .unknown,
            applicationDate: optionalDate(statement, 4),
            caseNumber: text(statement, 5),
            loginHint: text(statement, 6),
            assignedWorker: text(statement, 7),
            documentsRequired: text(statement, 8),
            documentsSubmitted: text(statement, 9),
            deadlines: text(statement, 10),
            appointments: text(statement, 11),
            callHistory: text(statement, 12),
            notes: text(statement, 13),
            nextAction: text(statement, 14),
            sourceNoteID: optionalUUID(statement, 15),
            createdAt: date(statement, 16),
            updatedAt: date(statement, 17),
            archivedAt: optionalDate(statement, 18)
        )
    }

    func decodeAppointment(_ statement: OpaquePointer?) throws -> AppointmentRecord {
        AppointmentRecord(
            id: try uuid(statement, 0),
            title: text(statement, 1),
            date: date(statement, 2),
            location: text(statement, 3),
            personOrOrganization: text(statement, 4),
            purpose: text(statement, 5),
            whatToBring: text(statement, 6),
            questionsToAsk: text(statement, 7),
            planningNotes: text(statement, 8),
            callPlan: text(statement, 9),
            complicationNotes: text(statement, 10),
            result: text(statement, 11),
            followUp: text(statement, 12),
            sourceNoteID: optionalUUID(statement, 13),
            isUnscheduled: bool(statement, 14),
            createdAt: date(statement, 15),
            updatedAt: date(statement, 16),
            archivedAt: optionalDate(statement, 17)
        )
    }

    func decodeDailyLog(_ statement: OpaquePointer?) throws -> DailyLog {
        DailyLog(
            id: try uuid(statement, 0),
            logDate: date(statement, 1),
            whereStayed: text(statement, 2),
            majorEvents: text(statement, 3),
            moneySpent: text(statement, 4),
            callsMade: text(statement, 5),
            appointments: text(statement, 6),
            symptomsHealth: text(statement, 7),
            documentsReceived: text(statement, 8),
            peopleContacted: text(statement, 9),
            followUp: text(statement, 10),
            summary: text(statement, 11),
            sourceNoteID: optionalUUID(statement, 12),
            createdAt: date(statement, 13),
            updatedAt: date(statement, 14),
            archivedAt: optionalDate(statement, 15)
        )
    }

    func decodeMoodEntry(_ statement: OpaquePointer?) throws -> MoodEntry {
        MoodEntry(
            id: try uuid(statement, 0),
            entryDate: date(statement, 1),
            stress: Int(sqlite3_column_int(statement, 2)),
            bodyDiscomfort: Int(sqlite3_column_int(statement, 3)),
            hunger: Int(sqlite3_column_int(statement, 4)),
            tiredness: Int(sqlite3_column_int(statement, 5)),
            situationDifficulty: Int(sqlite3_column_int(statement, 6)),
            disregulation: Int(sqlite3_column_int(statement, 7)),
            moneyAvailable: text(statement, 8),
            teslaBatteryPercent: optionalInt(statement, 9),
            weedLeftPercent: optionalInt(statement, 10),
            hoursSlept: optionalDouble(statement, 11),
            waterBottles: optionalInt(statement, 12),
            location: text(statement, 18),
            weatherSnapshot: decode(MoodWeatherSnapshot?.self, from: text(statement, 20), default: nil),
            flags: decode([MoodFlag].self, from: text(statement, 13), default: []),
            tags: decode([String].self, from: text(statement, 14), default: []),
            note: text(statement, 15),
            createdAt: date(statement, 16),
            updatedAt: date(statement, 17),
            archivedAt: optionalDate(statement, 19)
        )
    }

    func decodeTask(_ statement: OpaquePointer?) throws -> TaskItem {
        TaskItem(
            id: try uuid(statement, 0),
            title: text(statement, 1),
            notes: text(statement, 2),
            status: TaskStatus(rawValue: text(statement, 3)) ?? .inbox,
            priority: TaskPriority(rawValue: text(statement, 4)) ?? .normal,
            dueDate: optionalDate(statement, 5),
            completedAt: optionalDate(statement, 6),
            tags: decode([String].self, from: text(statement, 7), default: []),
            owner: optionalText(statement, 8).flatMap { decode(EntityReference?.self, from: $0, default: nil) },
            createdAt: date(statement, 9),
            updatedAt: date(statement, 10),
            archivedAt: optionalDate(statement, 11)
        )
    }

    func decodeReminderRule(_ statement: OpaquePointer?) throws -> ReminderRule {
        guard let targetKind = EntityKind(rawValue: text(statement, 1)) else {
            throw SQLiteStoreError.invalidIdentifier(text(statement, 1))
        }
        return ReminderRule(
            id: try uuid(statement, 0),
            target: EntityReference(kind: targetKind, itemID: try uuid(statement, 2)),
            title: text(statement, 3),
            fireDate: date(statement, 4),
            recurrence: ReminderRecurrence(rawValue: text(statement, 5)) ?? .once,
            startDate: optionalDate(statement, 6),
            endDate: optionalDate(statement, 7),
            selectedWeekdays: decode([Int].self, from: text(statement, 8), default: []),
            isEnabled: bool(statement, 9),
            lastScheduledAt: optionalDate(statement, 10),
            createdAt: date(statement, 11),
            updatedAt: date(statement, 12)
        )
    }

    func decodeNounType(_ statement: OpaquePointer?) throws -> NounType {
        NounType(
            id: try uuid(statement, 0),
            name: text(statement, 1),
            iconName: text(statement, 2),
            accentColor: ItemAccentColor(rawValue: text(statement, 3)) ?? .none,
            summary: text(statement, 4),
            fieldDefinitions: decode([NounFieldDefinition].self, from: text(statement, 5), default: []),
            defaultTags: decode([String].self, from: text(statement, 6), default: []),
            createdAt: date(statement, 7),
            updatedAt: date(statement, 8),
            archivedAt: optionalDate(statement, 9)
        )
    }

    func decodeNoun(_ statement: OpaquePointer?) throws -> NounEntry {
        NounEntry(
            id: try uuid(statement, 0),
            typeID: optionalUUID(statement, 1),
            title: text(statement, 2),
            body: text(statement, 3),
            tags: decode([String].self, from: text(statement, 4), default: []),
            iconName: text(statement, 5),
            accentColor: ItemAccentColor(rawValue: text(statement, 6)) ?? .none,
            fieldValues: decode([NounFieldValue].self, from: text(statement, 7), default: []),
            createdAt: date(statement, 8),
            updatedAt: date(statement, 9),
            archivedAt: optionalDate(statement, 10)
        )
    }

    func decodeReport(_ statement: OpaquePointer?) throws -> ReportEntry {
        ReportEntry(
            id: try uuid(statement, 0),
            title: text(statement, 1),
            body: text(statement, 2),
            reportType: text(statement, 3),
            classification: ReportClassification(rawValue: text(statement, 4)) ?? .general,
            tags: decode([String].self, from: text(statement, 5), default: []),
            sourceURL: text(statement, 6),
            sourceText: text(statement, 7),
            createdAt: date(statement, 8),
            updatedAt: date(statement, 9),
            archivedAt: optionalDate(statement, 10)
        )
    }

    func decodeWebLink(_ statement: OpaquePointer?) throws -> WebLinkMetadata {
        WebLinkMetadata(
            id: try uuid(statement, 0),
            url: text(statement, 1),
            normalizedURL: text(statement, 2),
            title: text(statement, 3),
            summary: text(statement, 4),
            siteName: text(statement, 5),
            imageAttachmentID: optionalUUID(statement, 6),
            faviconAttachmentID: optionalUUID(statement, 7),
            fetchedAt: optionalDate(statement, 8),
            status: WebLinkFetchStatus(rawValue: text(statement, 9)) ?? .pending,
            sourceEntity: optionalText(statement, 10).flatMap { decode(EntityReference?.self, from: $0, default: nil) },
            createdAt: date(statement, 11),
            updatedAt: date(statement, 12),
            archivedAt: optionalDate(statement, 13)
        )
    }

    func decodeTagMetadata(_ statement: OpaquePointer?) -> TagMetadata {
        TagMetadata(
            name: text(statement, 0),
            color: ItemAccentColor(rawValue: text(statement, 1)) ?? .none,
            aliases: decode([String].self, from: text(statement, 2), default: []),
            createdAt: date(statement, 3),
            updatedAt: date(statement, 4)
        )
    }

    func decodeRecordLink(_ statement: OpaquePointer?) throws -> RecordLink {
        guard let sourceKind = EntityKind(rawValue: text(statement, 1)),
              let targetKind = EntityKind(rawValue: text(statement, 3)) else {
            throw SQLiteStoreError.invalidIdentifier("record link entity kind")
        }
        return RecordLink(
            id: try uuid(statement, 0),
            source: EntityReference(kind: sourceKind, itemID: try uuid(statement, 2)),
            target: EntityReference(kind: targetKind, itemID: try uuid(statement, 4)),
            relationship: LinkRelationship(rawValue: text(statement, 5)) ?? .related,
            note: text(statement, 6),
            createdAt: date(statement, 7)
        )
    }

    func decodeDisplayStyle(_ statement: OpaquePointer?) throws -> ItemDisplayStyle {
        guard let kind = EntityKind(rawValue: text(statement, 0)) else {
            throw SQLiteStoreError.invalidIdentifier(text(statement, 0))
        }
        let entity = EntityReference(kind: kind, itemID: try uuid(statement, 1))
        return ItemDisplayStyle(
            entity: entity,
            titleStyle: TitleTextStyle(rawValue: text(statement, 2)) ?? .normal,
            accentColor: ItemAccentColor(rawValue: text(statement, 3)) ?? .none,
            rowDensity: RowDensity(rawValue: text(statement, 4)) ?? .normal,
            systemImageName: text(statement, 5),
            isPinnedToBinderHome: bool(statement, 6),
            isPinnedInSection: bool(statement, 7),
            fancyBackgroundAttachmentID: optionalUUID(statement, 8),
            fancyGradientStart: decode(ColorComponents.self, from: text(statement, 9), default: .defaultStart),
            fancyGradientEnd: decode(ColorComponents.self, from: text(statement, 10), default: .defaultEnd),
            usesFancyGradient: bool(statement, 11),
            updatedAt: date(statement, 12)
        )
    }

    func decodeEntityDateSignal(_ statement: OpaquePointer?) throws -> EntityDateSignal {
        guard let kind = EntityKind(rawValue: text(statement, 1)) else {
            throw SQLiteStoreError.invalidIdentifier(text(statement, 1))
        }
        return EntityDateSignal(
            id: try uuid(statement, 0),
            entity: EntityReference(kind: kind, itemID: try uuid(statement, 2)),
            date: date(statement, 3),
            label: EntityDateLabel(rawValue: text(statement, 4)) ?? .created,
            isCompleted: bool(statement, 5),
            createdAt: date(statement, 6),
            updatedAt: date(statement, 7)
        )
    }

    func decodeSaveEvent(_ statement: OpaquePointer?) throws -> SaveEvent {
        let entity: EntityReference?
        if let kindText = optionalText(statement, 2),
           let kind = EntityKind(rawValue: kindText),
           let idText = optionalText(statement, 3),
           let id = UUID(uuidString: idText) {
            entity = EntityReference(kind: kind, itemID: id)
        } else {
            entity = nil
        }

        return SaveEvent(
            id: try uuid(statement, 0),
            action: text(statement, 1),
            entity: entity,
            detail: text(statement, 4),
            createdAt: date(statement, 5)
        )
    }

    func decodeEmergencyProfile(_ statement: OpaquePointer?) -> EmergencyProfile {
        EmergencyProfile(
            id: text(statement, 0),
            legalName: text(statement, 1),
            preferredName: text(statement, 2),
            allergies: text(statement, 3),
            medications: text(statement, 4),
            conditions: text(statement, 5),
            doctors: text(statement, 6),
            insurance: text(statement, 7),
            accessibilityNeeds: text(statement, 8),
            communicationNotes: text(statement, 9),
            crisisPlan: text(statement, 10),
            importantDocuments: text(statement, 11),
            emergencyContacts: decode([EmergencyContact].self, from: text(statement, 12), default: []),
            updatedAt: date(statement, 13)
        )
    }

    static func ftsQuery(for rawQuery: String) -> String {
        rawQuery
            .lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map { "\($0)*" }
            .joined(separator: " AND ")
    }
}
