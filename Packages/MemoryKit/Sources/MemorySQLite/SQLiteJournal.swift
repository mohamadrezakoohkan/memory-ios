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
                try db.execute(
                    sql: "INSERT INTO entry (id, body, captured) VALUES (?, ?, ?)",
                    arguments: [entry.id, entry.text, entry.capturedAt.timeIntervalSinceReferenceDate]
                )
            case let .connect(link):
                try db.execute(
                    sql: "INSERT INTO connection (id, a, b, reflection, created) VALUES (?, ?, ?, ?, ?)",
                    arguments: [link.id, link.first, link.second, link.reflection,
                                link.createdAt.timeIntervalSinceReferenceDate]
                )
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
            let entries = try Row.fetchAll(db, sql: "SELECT * FROM entry ORDER BY captured DESC, rowid DESC")
            let links = try Row.fetchAll(db, sql: "SELECT * FROM connection ORDER BY created DESC, rowid DESC")
            return try Notebook(
                entries: entries.map { row in
                    try Entry(id: row.decode(forColumn: "id"), text: row.decode(forColumn: "body"),
                              capturedAt: Date(timeIntervalSinceReferenceDate: row.decode(forColumn: "captured")))
                },
                links: links.map { row in
                    try Connection(id: row.decode(forColumn: "id"), from: row.decode(forColumn: "a"),
                                   to: row.decode(forColumn: "b"), reflection: row.decode(forColumn: "reflection"),
                                   createdAt: Date(timeIntervalSinceReferenceDate: row.decode(forColumn: "created")))
                }
            )
        }
    }
}
