import Foundation

struct WidgetSnapshot: Codable {
    struct Item: Codable, Identifiable {
        var id: String
        var title: String
        var subtitle: String
        var detail: String
        var systemImageName: String
    }

    var generatedAt: Date
    var theme: String
    var appearance: String
    var pinnedItems: [Item]
    var upcomingItems: [Item]
    var emergencySummary: Item?
}

enum WidgetSnapshotService {
    static let appGroupIdentifier = "group.com.codex.Receptacle"
    static let fileName = "WidgetSnapshot.json"

    static func snapshotURL() -> URL? {
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            return groupURL.appendingPathComponent(fileName)
        }
        guard let supportURL = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else {
            return nil
        }
        return supportURL.appendingPathComponent(fileName)
    }

    static func write(_ snapshot: WidgetSnapshot) throws {
        guard let url = snapshotURL() else { return }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.widgetSnapshotEncoder.encode(snapshot)
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            try data.write(to: url, options: [.atomic])
        }
    }

    static func read() -> WidgetSnapshot? {
        guard let url = snapshotURL(),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder.widgetSnapshotDecoder.decode(WidgetSnapshot.self, from: data)
    }
}

extension WidgetSnapshot.Item {
    init(summary: EntitySummary, detail: String = "") {
        self.id = summary.id
        self.title = summary.title
        self.subtitle = summary.subtitle.isEmpty ? summary.reference.kind.displayName : summary.subtitle
        self.detail = detail.isEmpty ? summary.detail : detail
        self.systemImageName = summary.systemImageName
    }
}

private extension JSONEncoder {
    static var widgetSnapshotEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var widgetSnapshotDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
