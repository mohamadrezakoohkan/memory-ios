import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct ShareTests {
    @Test func onlyReviewedItemsAreSaved() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let inbox = ShareInbox(folder: root.appending(path: "Inbox"))
        let db = root.appending(path: "journal.sqlite")
        let journal = Journal(store: SQLiteJournal(file: db))
        let date = Date(timeIntervalSinceReferenceDate: 750)
        try inbox.enqueue("  Orchard\n", date: date)
        try inbox.enqueue("https://example.org")
        #expect(throws: CocoaError.self) { try inbox.enqueue("  ") }
        try await journal.load()
        #expect(journal.notebook.entries.isEmpty)
        let items = try inbox.pending()
        try inbox.remove(items[0])
        try await journal.receive(items[1], from: inbox)
        #expect(try inbox.pending().isEmpty)
        let reopened = Journal(store: SQLiteJournal(file: db))
        try await reopened.load()
        #expect(reopened.notebook.entries.count == 1)
        #expect(reopened.notebook.entries.first?.text == "  Orchard\n")
        #expect(reopened.notebook.entries.first?.capturedAt == date)
    }
}
