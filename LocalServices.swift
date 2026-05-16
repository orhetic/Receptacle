import Foundation
import LocalAuthentication
import UniformTypeIdentifiers
import UserNotifications
import UIKit
#if canImport(CoreLocation) && canImport(WeatherKit)
import CoreLocation
import WeatherKit
#endif

final class AttachmentStore {
    let rootURL: URL

    init(rootURL: URL) throws {
        self.rootURL = rootURL
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
    }

    static func live(databaseDirectory: URL) throws -> AttachmentStore {
        try AttachmentStore(rootURL: databaseDirectory.appendingPathComponent("Attachments", isDirectory: true))
    }

    static func temporary() throws -> AttachmentStore {
        try AttachmentStore(
            rootURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("ReceptacleAttachments", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
        )
    }

    func save(_ pending: PendingAttachment, ownerKind: AttachmentOwnerKind, ownerID: UUID) throws -> NoteAttachment {
        let id = UUID()
        let safeName = Self.safeFileName(pending.fileName)
        let ownerDirectory = "\(ownerKind.rawValue)/\(ownerID.uuidString)"
        let relativePath = "\(ownerDirectory)/\(id.uuidString)-\(safeName)"
        let directory = rootURL.appendingPathComponent(ownerDirectory, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let url = rootURL.appendingPathComponent(relativePath)
        try pending.data.write(to: url, options: [.atomic])
        protectFileIfPossible(url)

        return NoteAttachment(
            id: id,
            ownerKind: ownerKind,
            ownerID: ownerID,
            fileName: safeName,
            relativePath: relativePath,
            mimeType: pending.mimeType,
            createdAt: Date(),
            searchableText: ""
        )
    }

    func copyFile(from url: URL, ownerKind: AttachmentOwnerKind, ownerID: UUID) throws -> NoteAttachment {
        let data = try Data(contentsOf: url)
        let type = UTType(filenameExtension: url.pathExtension)
        return try save(
            PendingAttachment(
                data: data,
                fileName: url.lastPathComponent,
                mimeType: type?.preferredMIMEType ?? "application/octet-stream"
            ),
            ownerKind: ownerKind,
            ownerID: ownerID
        )
    }

    func url(for attachment: NoteAttachment) -> URL {
        rootURL.appendingPathComponent(attachment.relativePath)
    }

    func restore(_ attachment: NoteAttachment, data: Data) throws {
        let url = self.url(for: attachment)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: [.atomic])
        protectFileIfPossible(url)
    }

    func delete(_ attachment: NoteAttachment) {
        try? FileManager.default.removeItem(at: url(for: attachment))
    }

    private func protectFileIfPossible(_ url: URL) {
        do {
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
        } catch {
            // File protection is best-effort in simulator and tests.
        }
    }

    private static func safeFileName(_ fileName: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let cleaned = fileName
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "attachment" : cleaned
    }
}

struct AppArchiveSummary: Hashable {
    var notes: Int
    var documents: Int
    var contacts: Int
    var applications: Int
    var appointments: Int
    var dailyLogs: Int
    var moodEntries: Int
    var tasks: Int = 0
    var nounTypes: Int = 0
    var nouns: Int = 0
    var reports: Int = 0
    var webLinks: Int = 0
    var attachments: Int
    var links: Int
    var saveEvents: Int

    var totalRecords: Int {
        notes + documents + contacts + applications + appointments + dailyLogs + moodEntries + tasks + nounTypes + nouns + reports + webLinks
    }

    var shortDescription: String {
        "\(Self.unit(totalRecords, "record")), \(Self.unit(attachments, "attachment")), \(Self.unit(links, "link"))"
    }

    private static func unit(_ count: Int, _ singular: String) -> String {
        "\(count) \(singular)\(count == 1 ? "" : "s")"
    }
}

struct AppArchiveImportResult: Hashable {
    var summary: AppArchiveSummary
    var importedAt: Date
}

struct AppArchive: Codable {
    var schemaVersion: Int
    var exportedAt: Date
    var appName: String
    var notes: [FieldNote]
    var documents: [BinderDocument]
    var contacts: [BinderContact]
    var applications: [BenefitApplication]
    var appointments: [AppointmentRecord]
    var dailyLogs: [DailyLog]
    var moodEntries: [MoodEntry]
    var tasks: [TaskItem]
    var reminderRules: [ReminderRule]
    var nounTypes: [NounType]
    var nouns: [NounEntry]
    var reports: [ReportEntry]
    var webLinks: [WebLinkMetadata]
    var tagMetadata: [TagMetadata]
    var customizationSettings: AppCustomizationSettings
    var emergencyProfile: EmergencyProfile
    var attachments: [ArchivedAttachment]
    var recordLinks: [RecordLink]
    var displayStyles: [ItemDisplayStyle]
    var saveEvents: [SaveEvent]
    var lifetimeRecordInputs: Int

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case exportedAt
        case appName
        case notes
        case documents
        case contacts
        case applications
        case appointments
        case dailyLogs
        case moodEntries
        case tasks
        case reminderRules
        case nounTypes
        case nouns
        case reports
        case webLinks
        case tagMetadata
        case customizationSettings
        case emergencyProfile
        case attachments
        case recordLinks
        case displayStyles
        case saveEvents
        case lifetimeRecordInputs
    }

    init(
        schemaVersion: Int,
        exportedAt: Date,
        appName: String,
        notes: [FieldNote],
        documents: [BinderDocument],
        contacts: [BinderContact],
        applications: [BenefitApplication],
        appointments: [AppointmentRecord],
        dailyLogs: [DailyLog],
        moodEntries: [MoodEntry],
        tasks: [TaskItem] = [],
        reminderRules: [ReminderRule] = [],
        nounTypes: [NounType] = [],
        nouns: [NounEntry] = [],
        reports: [ReportEntry] = [],
        webLinks: [WebLinkMetadata] = [],
        tagMetadata: [TagMetadata] = [],
        customizationSettings: AppCustomizationSettings = .default,
        emergencyProfile: EmergencyProfile,
        attachments: [ArchivedAttachment],
        recordLinks: [RecordLink],
        displayStyles: [ItemDisplayStyle],
        saveEvents: [SaveEvent],
        lifetimeRecordInputs: Int
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.appName = appName
        self.notes = notes
        self.documents = documents
        self.contacts = contacts
        self.applications = applications
        self.appointments = appointments
        self.dailyLogs = dailyLogs
        self.moodEntries = moodEntries
        self.tasks = tasks
        self.reminderRules = reminderRules
        self.nounTypes = nounTypes
        self.nouns = nouns
        self.reports = reports
        self.webLinks = webLinks
        self.tagMetadata = tagMetadata
        self.customizationSettings = customizationSettings
        self.emergencyProfile = emergencyProfile
        self.attachments = attachments
        self.recordLinks = recordLinks
        self.displayStyles = displayStyles
        self.saveEvents = saveEvents
        self.lifetimeRecordInputs = lifetimeRecordInputs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        appName = try container.decode(String.self, forKey: .appName)
        notes = try container.decode([FieldNote].self, forKey: .notes)
        documents = try container.decode([BinderDocument].self, forKey: .documents)
        contacts = try container.decode([BinderContact].self, forKey: .contacts)
        applications = try container.decode([BenefitApplication].self, forKey: .applications)
        appointments = try container.decode([AppointmentRecord].self, forKey: .appointments)
        dailyLogs = try container.decode([DailyLog].self, forKey: .dailyLogs)
        moodEntries = try container.decodeIfPresent([MoodEntry].self, forKey: .moodEntries) ?? []
        tasks = try container.decodeIfPresent([TaskItem].self, forKey: .tasks) ?? []
        reminderRules = try container.decodeIfPresent([ReminderRule].self, forKey: .reminderRules) ?? []
        nounTypes = try container.decodeIfPresent([NounType].self, forKey: .nounTypes) ?? []
        nouns = try container.decodeIfPresent([NounEntry].self, forKey: .nouns) ?? []
        reports = try container.decodeIfPresent([ReportEntry].self, forKey: .reports) ?? []
        webLinks = try container.decodeIfPresent([WebLinkMetadata].self, forKey: .webLinks) ?? []
        tagMetadata = try container.decodeIfPresent([TagMetadata].self, forKey: .tagMetadata) ?? []
        customizationSettings = try container.decodeIfPresent(AppCustomizationSettings.self, forKey: .customizationSettings) ?? .default
        emergencyProfile = try container.decode(EmergencyProfile.self, forKey: .emergencyProfile)
        attachments = try container.decode([ArchivedAttachment].self, forKey: .attachments)
        recordLinks = try container.decode([RecordLink].self, forKey: .recordLinks)
        displayStyles = try container.decode([ItemDisplayStyle].self, forKey: .displayStyles)
        saveEvents = try container.decodeIfPresent([SaveEvent].self, forKey: .saveEvents) ?? []
        lifetimeRecordInputs = try container.decodeIfPresent(Int.self, forKey: .lifetimeRecordInputs)
            ?? notes.count + documents.count + contacts.count + applications.count + appointments.count + dailyLogs.count + moodEntries.count + tasks.count + nounTypes.count + nouns.count + reports.count + webLinks.count
    }

    var summary: AppArchiveSummary {
        AppArchiveSummary(
            notes: notes.count,
            documents: documents.count,
            contacts: contacts.count,
            applications: applications.count,
            appointments: appointments.count,
            dailyLogs: dailyLogs.count,
            moodEntries: moodEntries.count,
            tasks: tasks.count,
            nounTypes: nounTypes.count,
            nouns: nouns.count,
            reports: reports.count,
            webLinks: webLinks.count,
            attachments: attachments.count,
            links: recordLinks.count,
            saveEvents: saveEvents.count
        )
    }
}

struct ArchivedAttachment: Codable {
    var metadata: NoteAttachment
    var data: Data
}

struct AppArchiveService {
    enum ArchiveError: LocalizedError {
        case unsupportedSchema(Int)

        var errorDescription: String? {
            switch self {
            case .unsupportedSchema(let version):
                return "This archive uses unsupported schema version \(version)."
            }
        }
    }

    let schemaVersion = 2
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    func makeArchive(
        notes: [FieldNote],
        documents: [BinderDocument],
        contacts: [BinderContact],
        applications: [BenefitApplication],
        appointments: [AppointmentRecord],
        dailyLogs: [DailyLog],
        moodEntries: [MoodEntry],
        tasks: [TaskItem],
        reminderRules: [ReminderRule],
        nounTypes: [NounType],
        nouns: [NounEntry],
        reports: [ReportEntry],
        webLinks: [WebLinkMetadata],
        tagMetadata: [TagMetadata],
        customizationSettings: AppCustomizationSettings,
        emergencyProfile: EmergencyProfile,
        attachments: [NoteAttachment],
        recordLinks: [RecordLink],
        displayStyles: [ItemDisplayStyle],
        saveEvents: [SaveEvent],
        lifetimeRecordInputs: Int,
        attachmentURL: (NoteAttachment) -> URL
    ) throws -> AppArchive {
        let archivedAttachments = try attachments.compactMap { attachment -> ArchivedAttachment? in
            let url = attachmentURL(attachment)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return ArchivedAttachment(metadata: attachment, data: try Data(contentsOf: url))
        }

        return AppArchive(
            schemaVersion: schemaVersion,
            exportedAt: Date(),
            appName: "Receptacle",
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
            attachments: archivedAttachments,
            recordLinks: recordLinks,
            displayStyles: displayStyles,
            saveEvents: saveEvents,
            lifetimeRecordInputs: lifetimeRecordInputs
        )
    }

    func encode(_ archive: AppArchive) throws -> Data {
        try encoder.encode(archive)
    }

    func decode(_ data: Data) throws -> AppArchive {
        let archive = try decoder.decode(AppArchive.self, from: data)
        guard archive.schemaVersion <= schemaVersion else {
            throw ArchiveError.unsupportedSchema(archive.schemaVersion)
        }
        return archive
    }

    func write(_ archive: AppArchive, to outputDirectory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let stamp = DateFormatter.archiveStamp.string(from: archive.exportedAt)
        let url = outputDirectory.appendingPathComponent("Receptacle-\(stamp).occarchive")
        try encode(archive).write(to: url, options: [.atomic])
        return url
    }

    func importArchive(
        _ archive: AppArchive,
        into store: SQLiteStore,
        attachmentStore: AttachmentStore
    ) throws -> AppArchiveImportResult {
        guard archive.schemaVersion <= schemaVersion else {
            throw ArchiveError.unsupportedSchema(archive.schemaVersion)
        }

        for note in archive.notes {
            try store.upsertNote(note)
        }
        for document in archive.documents {
            try store.upsertDocument(document)
        }
        for contact in archive.contacts {
            try store.upsertContact(contact)
        }
        for application in archive.applications {
            try store.upsertApplication(application)
        }
        for appointment in archive.appointments {
            try store.upsertAppointment(appointment)
        }
        for log in archive.dailyLogs {
            try store.upsertDailyLog(log)
        }
        for entry in archive.moodEntries {
            try store.upsertMoodEntry(entry)
        }
        for task in archive.tasks {
            try store.upsertTask(task)
        }
        for rule in archive.reminderRules {
            try store.upsertReminderRule(rule)
        }
        for type in archive.nounTypes {
            try store.upsertNounType(type)
        }
        for noun in archive.nouns {
            try store.upsertNoun(noun)
        }
        for report in archive.reports {
            try store.upsertReport(report)
        }
        for link in archive.webLinks {
            try store.upsertWebLink(link)
        }
        for tag in archive.tagMetadata {
            try store.upsertTagMetadata(tag)
        }
        try store.saveCustomizationSettings(archive.customizationSettings)

        try store.upsertEmergencyProfile(archive.emergencyProfile)

        for attachment in archive.attachments {
            try attachmentStore.restore(attachment.metadata, data: attachment.data)
            try store.upsertAttachment(attachment.metadata)
        }
        for link in archive.recordLinks {
            try store.upsertRecordLink(link)
        }
        for style in archive.displayStyles {
            try store.upsertDisplayStyle(style)
        }
        for event in archive.saveEvents {
            try store.insertSaveEvent(event)
        }

        return AppArchiveImportResult(summary: archive.summary, importedAt: Date())
    }
}

private extension DateFormatter {
    static let archiveStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()
}

enum ReminderScheduler {
    static func schedule(_ rule: ReminderRule) {
        guard rule.isEnabled else {
            cancel(id: rule.id)
            return
        }
        Task {
            let center = UNUserNotificationCenter.current()
            let granted = await requestPermission(center: center)
            guard granted else { return }

            center.removePendingNotificationRequests(withIdentifiers: identifiers(for: rule))

            let content = UNMutableNotificationContent()
            content.title = rule.displayTitle
            content.body = rule.target.kind.displayName
            content.sound = .default
            content.userInfo = [
                "entityKind": rule.target.kind.rawValue,
                "entityID": rule.target.itemID.uuidString,
                "reminderID": rule.id.uuidString
            ]

            for request in requests(for: rule, content: content) {
                try? await center.add(request)
            }
        }
    }

    static func cancel(id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            id.uuidString,
            "\(id.uuidString)-daily",
            "\(id.uuidString)-weekdays",
            "\(id.uuidString)-weekday-1",
            "\(id.uuidString)-weekday-2",
            "\(id.uuidString)-weekday-3",
            "\(id.uuidString)-weekday-4",
            "\(id.uuidString)-weekday-5",
            "\(id.uuidString)-weekday-6",
            "\(id.uuidString)-weekday-7"
        ])
    }

    private static func requestPermission(center: UNUserNotificationCenter) async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    private static func requests(for rule: ReminderRule, content: UNNotificationContent) -> [UNNotificationRequest] {
        let now = Date()
        if let endDate = rule.endDate, endDate < now {
            return []
        }

        switch rule.recurrence {
        case .once:
            guard rule.fireDate > now else { return [] }
            return [
                UNNotificationRequest(
                    identifier: rule.id.uuidString,
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: calendarComponents(for: rule.fireDate), repeats: false)
                )
            ]
        case .daily:
            guard reminderWindowAllowsRecurringRequest(rule, now: now) else { return [] }
            return [
                UNNotificationRequest(
                    identifier: "\(rule.id.uuidString)-daily",
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: timeComponents(for: rule.fireDate), repeats: true)
                )
            ]
        case .weekly:
            guard reminderWindowAllowsRecurringRequest(rule, now: now) else { return [] }
            let weekday = Calendar.current.component(.weekday, from: rule.fireDate)
            return weekdayRequests(rule: rule, content: content, weekdays: [weekday])
        case .weekdays:
            guard reminderWindowAllowsRecurringRequest(rule, now: now) else { return [] }
            return weekdayRequests(rule: rule, content: content, weekdays: [2, 3, 4, 5, 6])
        case .customWeekdays:
            guard reminderWindowAllowsRecurringRequest(rule, now: now) else { return [] }
            let weekdays = rule.selectedWeekdays.isEmpty ? [Calendar.current.component(.weekday, from: rule.fireDate)] : rule.selectedWeekdays
            return weekdayRequests(rule: rule, content: content, weekdays: weekdays)
        }
    }

    private static func weekdayRequests(rule: ReminderRule, content: UNNotificationContent, weekdays: [Int]) -> [UNNotificationRequest] {
        weekdays.map { weekday in
            var components = timeComponents(for: rule.fireDate)
            components.weekday = weekday
            return UNNotificationRequest(
                identifier: "\(rule.id.uuidString)-weekday-\(weekday)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            )
        }
    }

    private static func identifiers(for rule: ReminderRule) -> [String] {
        [
            rule.id.uuidString,
            "\(rule.id.uuidString)-daily",
            "\(rule.id.uuidString)-weekdays"
        ] + (1...7).map { "\(rule.id.uuidString)-weekday-\($0)" }
    }

    private static func reminderWindowAllowsRecurringRequest(_ rule: ReminderRule, now: Date) -> Bool {
        if let endDate = rule.endDate, endDate < now {
            return false
        }
        if let startDate = rule.startDate, let endDate = rule.endDate, endDate < startDate {
            return false
        }
        return true
    }

    private static func calendarComponents(for date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    private static func timeComponents(for date: Date) -> DateComponents {
        Calendar.current.dateComponents([.hour, .minute], from: date)
    }
}

enum DeviceWeatherSnapshotService {
    @MainActor
    static func currentSnapshot(entryDate: Date = Date()) async -> MoodWeatherSnapshot? {
        await withTaskGroup(of: MoodWeatherSnapshot?.self) { group in
            group.addTask {
                await fetchSnapshot(entryDate: entryDate)
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                return nil
            }
            let snapshot = await group.next() ?? nil
            group.cancelAll()
            return snapshot
        }
    }

    @MainActor
    private static func fetchSnapshot(entryDate: Date) async -> MoodWeatherSnapshot? {
        #if canImport(CoreLocation) && canImport(WeatherKit)
        guard let location = await CurrentLocationProvider().currentLocation() else { return nil }
        do {
            let weather = try await WeatherService.shared.weather(for: location)
            let current = weather.currentWeather
            let conditionText = String(describing: current.condition)
            return MoodWeatherSnapshot(
                icon: MoodWeatherIcon(conditionText: conditionText, symbolName: current.symbolName, isDaylight: current.isDaylight, entryDate: entryDate),
                temperatureFahrenheit: current.temperature.converted(to: .fahrenheit).value,
                conditionDescription: conditionText,
                fetchedAt: Date()
            )
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}

#if canImport(CoreLocation) && canImport(WeatherKit)
@MainActor
private final class CurrentLocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    }

    func currentLocation() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                self?.finish(nil)
            }
            switch manager.authorizationStatus {
            case .notDetermined:
                manager.requestWhenInUseAuthorization()
            case .authorizedAlways, .authorizedWhenInUse:
                manager.requestLocation()
            case .denied, .restricted:
                finish(nil)
            @unknown default:
                finish(nil)
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                manager.requestLocation()
            case .denied, .restricted:
                finish(nil)
            case .notDetermined:
                break
            @unknown default:
                finish(nil)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            finish(locations.last)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            finish(nil)
        }
    }

    private func finish(_ location: CLLocation?) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: location)
    }
}
#endif

private extension MoodWeatherIcon {
    init(conditionText: String, symbolName: String, isDaylight: Bool, entryDate: Date) {
        let haystack = "\(conditionText) \(symbolName)".lowercased()
        if haystack.contains("thunder") || haystack.contains("bolt") || haystack.contains("lightning") {
            self = .lightning
        } else if haystack.contains("snow") || haystack.contains("sleet") || haystack.contains("hail") {
            self = .snowy
        } else if haystack.contains("rain") || haystack.contains("drizzle") || haystack.contains("shower") {
            self = .rainy
        } else if haystack.contains("fog") || haystack.contains("haze") || haystack.contains("smoke") {
            self = .foggy
        } else if haystack.contains("partly") || haystack.contains("mostly") || haystack.contains("cloud.sun") || haystack.contains("sun.cloud") {
            self = .partlyCloudy
        } else if haystack.contains("cloud") || haystack.contains("overcast") {
            self = .cloudy
        } else if !isDaylight || Calendar.current.component(.hour, from: entryDate) >= 19 || Calendar.current.component(.hour, from: entryDate) < 6 {
            self = .moon
        } else {
            self = .sunny
        }
    }
}

protocol AssistiveOrganizingService {
    var sendsDataOffDevice: Bool { get }
    func suggestTags(for noteText: String) -> [String]
    func checklistItems(from noteText: String) -> [ChecklistItem]
    func formalSummary(from noteText: String) -> String
    func callScript(from noteText: String) -> String
    func documentDraft(from note: FieldNote, attachmentID: UUID?) -> BinderDocument
    func contactDraft(from note: FieldNote) -> BinderContact
    func applicationDraft(from note: FieldNote) -> BenefitApplication
    func appointmentDraft(from note: FieldNote) -> AppointmentRecord
    func dailyLogDraft(from note: FieldNote) -> DailyLog
}

struct LocalRulesAssistiveService: AssistiveOrganizingService {
    let sendsDataOffDevice = false

    func suggestTags(for noteText: String) -> [String] {
        let lower = noteText.lowercased()
        let rules: [(String, [String])] = [
            ("dta", ["DTA", "benefits"]),
            ("snap", ["SNAP", "benefits"]),
            ("ssi", ["SSI", "benefits"]),
            ("masshealth", ["MassHealth", "health"]),
            ("housing", ["housing"]),
            ("shelter", ["shelter", "housing"]),
            ("caseworker", ["caseworker", "follow-up"]),
            ("appointment", ["appointment"]),
            ("deadline", ["deadline", "urgent"]),
            ("upload", ["documents", "proof"]),
            ("proof", ["proof"]),
            ("doctor", ["health"]),
            ("allerg", ["medical", "allergies"]),
            ("car", ["car"])
        ]

        var tags: [String] = []
        for (needle, matches) in rules where lower.contains(needle) {
            tags.append(contentsOf: matches)
        }
        return Array(NSOrderedSet(array: tags)) as? [String] ?? tags
    }

    func checklistItems(from noteText: String) -> [ChecklistItem] {
        let lines = noteText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let actionLines = lines.filter {
            let lower = $0.lowercased()
            return lower.contains("need") ||
                lower.contains("follow") ||
                lower.contains("deadline") ||
                lower.contains("bring") ||
                lower.contains("upload") ||
                lower.contains("call") ||
                lower.contains("ask")
        }

        let source: [String] = actionLines.isEmpty ? Array(lines.prefix(5)) : actionLines
        return source.map { ChecklistItem(title: $0) }
    }

    func formalSummary(from noteText: String) -> String {
        """
        On [date], I recorded the following issue:

        \(noteText)

        Follow-up is needed to confirm the exact next step, responsible person, deadline, and any required documents.
        """
    }

    func callScript(from noteText: String) -> String {
        """
        Goal of call:
        Confirm what is needed and what the next step is.

        Script:
        Hi, my name is ____. I am calling about my case or request. I have a note that says:
        "\(noteText)"

        Could you please confirm exactly what is still needed, whether anything has already been received, and the deadline?

        Before hanging up:
        - Ask for the person's name.
        - Ask for a confirmation number if available.
        - Repeat the next step and deadline back to them.
        """
    }

    func documentDraft(from note: FieldNote, attachmentID: UUID?) -> BinderDocument {
        BinderDocument(
            title: note.displayTitle,
            category: documentCategory(from: note),
            attachmentID: attachmentID,
            receivedDate: note.createdAt,
            notes: note.body,
            sourceNoteID: note.id
        )
    }

    func contactDraft(from note: FieldNote) -> BinderContact {
        BinderContact(
            name: extractedName(from: note.body) ?? note.displayTitle,
            organization: extractedOrganization(from: note.body),
            role: note.tags.contains(where: { $0.localizedCaseInsensitiveContains("caseworker") }) ? "Caseworker" : "",
            phone: extractedPhone(from: note.body) ?? "",
            email: extractedEmail(from: note.body) ?? "",
            relationshipNotes: note.body,
            lastContactDate: note.createdAt,
            sourceNoteID: note.id
        )
    }

    func applicationDraft(from note: FieldNote) -> BenefitApplication {
        BenefitApplication(
            programName: programName(from: note),
            agency: agency(from: note),
            status: status(from: note),
            applicationDate: note.createdAt,
            caseNumber: extractedCaseNumber(from: note.body) ?? "",
            assignedWorker: extractedName(from: note.body) ?? "",
            documentsRequired: note.body.lowercased().contains("proof") ? "Proof requested in source note" : "",
            deadlines: deadlineSnippet(from: note.body),
            callHistory: note.body.lowercased().contains("call") ? note.body : "",
            notes: note.body,
            nextAction: nextAction(from: note.body),
            sourceNoteID: note.id
        )
    }

    func appointmentDraft(from note: FieldNote) -> AppointmentRecord {
        AppointmentRecord(
            title: note.displayTitle,
            date: note.createdAt,
            location: note.location,
            personOrOrganization: extractedOrganization(from: note.body),
            purpose: note.body,
            followUp: nextAction(from: note.body),
            sourceNoteID: note.id
        )
    }

    func dailyLogDraft(from note: FieldNote) -> DailyLog {
        DailyLog(
            logDate: note.createdAt,
            whereStayed: lineValue(in: note.body, labels: ["where am i / where did i sleep", "where did i sleep", "where"]) ?? "",
            majorEvents: lineValue(in: note.body, labels: ["major events", "events"]) ?? note.body,
            moneySpent: lineValue(in: note.body, labels: ["money spent"]) ?? "",
            callsMade: lineValue(in: note.body, labels: ["calls made", "calls"]) ?? "",
            appointments: lineValue(in: note.body, labels: ["appointments"]) ?? "",
            symptomsHealth: lineValue(in: note.body, labels: ["symptoms/health", "symptoms", "health"]) ?? "",
            documentsReceived: lineValue(in: note.body, labels: ["documents received", "documents"]) ?? "",
            peopleContacted: lineValue(in: note.body, labels: ["people contacted", "people"]) ?? "",
            followUp: lineValue(in: note.body, labels: ["follow-up", "follow up"]) ?? nextAction(from: note.body),
            summary: lineValue(in: note.body, labels: ["one sentence summary", "summary"]) ?? note.displayTitle,
            sourceNoteID: note.id
        )
    }

    private func documentCategory(from note: FieldNote) -> String {
        let lower = (note.body + " " + note.tags.joined(separator: " ")).lowercased()
        if lower.contains("id") { return "Identity" }
        if lower.contains("medical") || lower.contains("doctor") { return "Medical" }
        if lower.contains("benefit") || lower.contains("dta") || lower.contains("snap") { return "Benefits" }
        if lower.contains("car") || lower.contains("registration") || lower.contains("insurance") { return "Vehicle" }
        return "Proof"
    }

    private func programName(from note: FieldNote) -> String {
        let lower = note.body.lowercased()
        let tagText = note.tags.joined(separator: " ").lowercased()
        let combined = lower + " " + tagText
        if combined.contains("masshealth") { return "MassHealth" }
        if combined.contains("snap") { return "SNAP" }
        if combined.contains("ssi") { return "SSI" }
        if combined.contains("raft") { return "RAFT" }
        if combined.contains("housing") { return "Housing" }
        if combined.contains("dta") { return "DTA Benefits" }
        return note.displayTitle
    }

    private func agency(from note: FieldNote) -> String {
        let lower = note.body.lowercased()
        if lower.contains("dta") { return "DTA" }
        if lower.contains("masshealth") { return "MassHealth" }
        if lower.contains("social security") || lower.contains("ssa") { return "SSA" }
        return extractedOrganization(from: note.body)
    }

    private func status(from note: FieldNote) -> BenefitStatus {
        let lower = note.body.lowercased()
        if lower.contains("approved") { return .approved }
        if lower.contains("denied") { return .denied }
        if lower.contains("appeal") { return .appealNeeded }
        if lower.contains("interview") { return .interviewScheduled }
        if lower.contains("missing") || lower.contains("upload") || lower.contains("proof") { return .needsDocuments }
        if lower.contains("submitted") { return .submitted }
        if lower.contains("waiting") { return .waiting }
        return .unknown
    }

    private func nextAction(from text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        return lines.first(where: {
            let lower = $0.lowercased()
            return lower.contains("need") || lower.contains("follow") || lower.contains("call") || lower.contains("upload")
        })?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func deadlineSnippet(from text: String) -> String {
        text.components(separatedBy: .newlines).first {
            let lower = $0.lowercased()
            return lower.contains("deadline") || lower.contains("by ") || lower.contains("due")
        }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func lineValue(in text: String, labels: [String]) -> String? {
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            for label in labels where lower.hasPrefix(label.lowercased()) {
                let parts = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
                if parts.count == 2 {
                    let value = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty { return value }
                }
            }
        }
        return nil
    }

    private func extractedPhone(from text: String) -> String? {
        firstMatch(in: text, pattern: #"\+?1?[\s.-]?\(?\d{3}\)?[\s.-]?\d{3}[\s.-]?\d{4}"#)
    }

    private func extractedEmail(from text: String) -> String? {
        firstMatch(in: text, pattern: #"[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#)
    }

    private func extractedCaseNumber(from text: String) -> String? {
        firstCapturedGroup(in: text, pattern: #"(?i)\b(?:case|client|confirmation)\b\s*(?:number|#|no\.)?\s*[:#]?\s*([A-Z0-9-]{4,})"#, group: 1)
    }

    private func extractedName(from text: String) -> String? {
        firstCapturedGroup(in: text, pattern: #"(?i)(?:named|name was|person was|caseworker(?: named)?)\s+([A-Z][A-Za-z.'-]+)"#, group: 1)
    }

    private func extractedOrganization(from text: String) -> String {
        let lower = text.lowercased()
        if lower.contains("housing") { return "Housing Office" }
        if lower.contains("dta") { return "DTA" }
        if lower.contains("masshealth") { return "MassHealth" }
        if lower.contains("social security") { return "Social Security" }
        return ""
    }

    private func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let swiftRange = Range(match.range, in: text) else { return nil }
        return String(text[swiftRange])
    }

    private func firstCapturedGroup(in text: String, pattern: String, group: Int) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > group,
              let swiftRange = Range(match.range(at: group), in: text) else { return nil }
        return String(text[swiftRange])
    }
}

protocol OCRService {
    func searchableText(for fileURL: URL) async throws -> String
}

struct ManualOCRService: OCRService {
    func searchableText(for fileURL: URL) async throws -> String {
        ""
    }
}

struct PDFExportService {
    func export(
        kind: ExportPacketKind,
        notes: [FieldNote],
        documents: [BinderDocument],
        contacts: [BinderContact],
        applications: [BenefitApplication],
        dailyLogs: [DailyLog],
        emergencyProfile: EmergencyProfile,
        outputDirectory: URL
    ) throws -> URL {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let url = outputDirectory.appendingPathComponent(kind.fileName)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))

        try renderer.writePDF(to: url) { context in
            var y: CGFloat = 44
            let margin: CGFloat = 48
            let width: CGFloat = 612 - margin * 2

            func beginPageIfNeeded(_ needed: CGFloat) {
                if y + needed > 744 {
                    context.beginPage()
                    y = 44
                }
            }

            func draw(_ text: String, font: UIFont, color: UIColor = .label, spacing: CGFloat = 8) {
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color
                ]
                let rect = (text as NSString).boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                beginPageIfNeeded(rect.height + spacing)
                (text as NSString).draw(
                    with: CGRect(x: margin, y: y, width: width, height: ceil(rect.height)),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                y += ceil(rect.height) + spacing
            }

            func section(_ title: String, _ body: String) {
                draw(title, font: .boldSystemFont(ofSize: 16), spacing: 4)
                draw(body.isEmpty ? "None recorded." : body, font: .systemFont(ofSize: 11), color: .darkGray, spacing: 14)
            }

            context.beginPage()
            draw(kind.title, font: .boldSystemFont(ofSize: 24), spacing: 6)
            draw("Generated \(Date().formatted(date: .abbreviated, time: .shortened))", font: .systemFont(ofSize: 10), color: .secondaryLabel, spacing: 18)

            switch kind {
            case .emergencyCard:
                section("Name", [emergencyProfile.legalName, emergencyProfile.preferredName].filter { !$0.isEmpty }.joined(separator: " / "))
                section("Emergency Contacts", emergencyProfile.emergencyContacts.map { "\($0.name) \($0.relationship) \($0.phone)\n\($0.notes)" }.joined(separator: "\n\n"))
                section("Allergies", emergencyProfile.allergies)
                section("Medications", emergencyProfile.medications)
                section("Conditions", emergencyProfile.conditions)
                section("Doctors", emergencyProfile.doctors)
                section("Insurance", emergencyProfile.insurance)
                section("Accessibility / Communication", [emergencyProfile.accessibilityNeeds, emergencyProfile.communicationNotes].joined(separator: "\n"))
                section("Crisis Plan", emergencyProfile.crisisPlan)

            case .benefitPacket:
                section("Applications", applications.map {
                    """
                    \($0.programName) - \($0.status.rawValue)
                    Agency: \($0.agency)
                    Case: \($0.caseNumber)
                    Worker: \($0.assignedWorker)
                    Deadline: \($0.deadlines)
                    Next action: \($0.nextAction)
                    Notes: \($0.notes)
                    """
                }.joined(separator: "\n\n"))
                section("Contacts", contacts.map { "\($0.name), \($0.organization), \($0.role)\n\($0.phone) \($0.email)\n\($0.relationshipNotes)" }.joined(separator: "\n\n"))
                section("Documents", documents.map { "\($0.title) - \($0.category)\nIssued by: \($0.issuingOrganization)\nSubmitted to: \($0.submittedTo)\n\($0.notes)" }.joined(separator: "\n\n"))

            case .noteSummary:
                section("Notes", notes.map {
                    """
                    \($0.displayTitle)
                    \($0.createdAt.formatted(date: .abbreviated, time: .shortened))
                    Tags: \($0.tags.joined(separator: ", "))
                    \($0.body)
                    """
                }.joined(separator: "\n\n"))

            case .documentChecklist:
                section("Documents Checklist", documents.map {
                    "[ ] \($0.title) - \($0.category)\nSubmitted to: \($0.submittedTo)\nNotes: \($0.notes)"
                }.joined(separator: "\n\n"))

            case .dailyTimeline:
                section("Timeline", dailyLogs.sorted { $0.logDate < $1.logDate }.map {
                    """
                    \($0.logDate.formatted(date: .abbreviated, time: .omitted)): \($0.summary)
                    Events: \($0.majorEvents)
                    Calls: \($0.callsMade)
                    Appointments: \($0.appointments)
                    Documents: \($0.documentsReceived)
                    Follow-up: \($0.followUp)
                    """
                }.joined(separator: "\n\n"))
            }
        }

        return url
    }
}

final class AppLockService {
    func authenticate() async -> Bool {
        await withCheckedContinuation { continuation in
            let context = LAContext()
            var error: NSError?
            guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
                continuation.resume(returning: false)
                return
            }

            context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Unlock Receptacle"
            ) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}
