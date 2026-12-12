import Foundation

/// A one-file handoff keeps the extension out of the notebook database.
public struct ShareInbox: Sendable {
    public struct Item: Identifiable, Codable, Sendable {
        public let id: UUID
        public let text: String
        public let date: Date
    }

    private let folder: URL

    public init(folder: URL) { self.folder = folder }

    #if canImport(Darwin)
    public static var shared: Self? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.mohamadrezakoohkan.memory")
            .map { Self(folder: $0.appendingPathComponent("Inbox")) }
    }
    #endif

    private func url(_ id: UUID) -> URL {
        folder.appendingPathComponent(id.uuidString + ".json")
    }

    public func enqueue(_ text: String, date: Date = Date()) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.utf8.count <= 1_000_000 else { throw CocoaError(.fileWriteInvalidFileName) }
        let item = Item(id: UUID(), text: text, date: date)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(item).write(to: url(item.id), options: .atomic)
    }

    public func pending() throws -> [Item] {
        let manager = FileManager.default
        guard manager.fileExists(atPath: folder.path) else { return [] }
        return try manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .compactMap { file -> Item? in
                let item = try JSONDecoder().decode(Item.self, from: Data(contentsOf: file))
                return file.lastPathComponent == url(item.id).lastPathComponent ? item : nil
            }.sorted { $0.date > $1.date }
    }

    public func remove(_ item: Item) throws { try FileManager.default.removeItem(at: url(item.id)) }
}
