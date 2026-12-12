import Foundation
import GRDB
import MemoryCore

public actor SQLiteJournal: JournalStore {
    private let file: URL
    private var queue: DatabaseQueue?

    public init(file: URL) {
        self.file = file
    }

    private func open() throws -> DatabaseQueue {
        if let queue { return queue }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        var configuration = Configuration()
        configuration.foreignKeysEnabled = true
        let database = try DatabaseQueue(path: file.path, configuration: configuration)
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(sql: """
                CREATE TABLE entry (
                    id BLOB NOT NULL PRIMARY KEY,
                    body TEXT NOT NULL,
                    captured REAL NOT NULL
                );
                CREATE TABLE connection (
                    id BLOB NOT NULL PRIMARY KEY,
                    a BLOB NOT NULL REFERENCES entry(id),
                    b BLOB NOT NULL REFERENCES entry(id),
                    reflection TEXT NOT NULL,
                    created REAL NOT NULL,
                    CHECK (a < b),
                    UNIQUE (a, b)
                );
                """)
        }
        migrator.registerMigration("v2-media") { db in
            try db.execute(sql: "ALTER TABLE entry ADD COLUMN attachmentName TEXT")
            try db.execute(sql: "ALTER TABLE entry ADD COLUMN attachmentData BLOB")
        }
        migrator.registerMigration("v3-imagination") { db in
            try db.execute(sql: "ALTER TABLE entry ADD COLUMN ideaOrigin BLOB")
        }
        try migrator.migrate(database)
        queue = database
        return database
    }

    public func perform(_ action: JournalAction) async throws -> Notebook {
        let database = try open()
        return try await database.write { db in
            switch action {
            case .load:
                break
            case let .capture(entry):
                try Self.insert(entry, in: db)
            case let .connect(link):
                try Self.insert(link, in: db)
            case let .sync(plan):
                try plan.validate(against: Self.snapshot(in: db))
                for id in plan.removedLinks {
                    try db.execute(sql: "DELETE FROM connection WHERE id = ?", arguments: [id])
                }
                for id in plan.removedEntries {
                    try db.execute(sql: "DELETE FROM entry WHERE id = ?", arguments: [id])
                }
                for entry in plan.additions.entries.reversed() { try Self.insert(entry, in: db) }
                for link in plan.additions.links.reversed() { try Self.insert(link, in: db) }
            case let .restore(preview):
                try preview.validate(against: Self.snapshot(in: db))
                // Export order is newest first. Preserve the rowid tie-breaker for equal dates.
                for entry in preview.entries.reversed() { try Self.insert(entry, in: db) }
                for link in preview.links.reversed() { try Self.insert(link, in: db) }
            case let .deleteEntry(id):
                // Both statements and the resulting snapshot share this write transaction.
                try db.execute(sql: "DELETE FROM connection WHERE a = ? OR b = ?", arguments: [id, id])
                try db.execute(sql: "DELETE FROM entry WHERE id = ?", arguments: [id])
                guard db.changesCount == 1 else { throw JournalError.missingEntry }
            case let .unlink(id):
                try db.execute(sql: "DELETE FROM connection WHERE id = ?", arguments: [id])
                guard db.changesCount == 1 else { throw JournalError.missingLink }
            }

            // Read in the transaction so a decoding failure also rolls back the edit.
            return try Self.snapshot(in: db)
        }
    }

    private static func insert(_ entry: Entry, in db: Database) throws {
        try db.execute(
            sql: "INSERT INTO entry (id, body, captured, attachmentName, attachmentData, ideaOrigin) VALUES (?, ?, ?, ?, ?, ?)",
            arguments: [entry.id, entry.text, entry.capturedAt.timeIntervalSinceReferenceDate,
                        entry.attachment?.name, entry.attachment?.bytes,
                        try entry.idea.map { try JSONEncoder().encode($0) }]
        )
    }

    private static func insert(_ link: Connection, in db: Database) throws {
        try db.execute(
            sql: "INSERT INTO connection (id, a, b, reflection, created) VALUES (?, ?, ?, ?, ?)",
            arguments: [link.id, link.first, link.second, link.reflection,
                        link.createdAt.timeIntervalSinceReferenceDate]
        )
    }

    private static func snapshot(in db: Database) throws -> Notebook {
        let entries = try Row.fetchAll(db, sql: "SELECT * FROM entry ORDER BY captured DESC, rowid DESC")
        let links = try Row.fetchAll(db, sql: "SELECT * FROM connection ORDER BY created DESC, rowid DESC")
        return try Notebook(
            entries: entries.map { row in
                let originData: Data? = row["ideaOrigin"]
                let origin = try originData.map { try JSONDecoder().decode(IdeaOrigin.self, from: $0) }
                let name: String? = row["attachmentName"]
                let data: Data? = row["attachmentData"]
                guard (name == nil) == (data == nil) else { throw JournalError.invalidAttachment }
                let media = try name.map { try Attachment(name: $0, bytes: data ?? Data()) }
                return try Entry(id: row.decode(forColumn: "id"), text: row.decode(forColumn: "body"),
                          capturedAt: Date(timeIntervalSinceReferenceDate: row.decode(forColumn: "captured")), attachment: media, idea: origin)
            },
            links: links.map { row in
                try Connection(id: row.decode(forColumn: "id"), from: row.decode(forColumn: "a"),
                               to: row.decode(forColumn: "b"), reflection: row.decode(forColumn: "reflection"),
                               createdAt: Date(timeIntervalSinceReferenceDate: row.decode(forColumn: "created")))
            }
        )
    }
}
