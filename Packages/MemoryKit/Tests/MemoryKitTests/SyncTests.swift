import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct SyncTests {
    @Test func independentDevicesConvergeWithoutResurrectingRemovedItems() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let a = Journal(store: SQLiteJournal(file: root.appending(path: "a.sqlite")))
        // This representable reference-date value loses a bit if converted to Unix time.
        let b = Journal(store: SQLiteJournal(file: root.appending(path: "b.sqlite")),
                        now: { Date(timeIntervalSinceReferenceDate: Double(800_000_000).nextUp) })
        let first = UUID(), second = UUID()
        let x = try await a.capture("Bridge", attachment: Attachment(name: "plan.txt", bytes: Data([65])))
        let y = try await b.capture("Park")
        func sync(_ journal: Journal, _ device: UUID) async throws {
            let plan = try FolderSync(folder: root, device: device, local: journal.notebook)
            try await journal.synchronize(plan)
        }
        try await sync(a, first)
        try await sync(b, second)
        #expect(b.notebook.entry(x)?.attachment?.bytes == Data([65]))
        try await b.connect(x, to: y, reflection: "A walk")
        try await sync(b, second)
        try await sync(a, first)
        #expect(a.notebook.links.first?.reflection == "A walk")
        try await a.unlink(try #require(a.notebook.links.first?.id))
        try await sync(a, first)
        try await sync(b, second)
        #expect(b.notebook.links.isEmpty)
        try await b.deleteEntry(x)
        try await sync(b, second)
        try await sync(a, first)
        try await sync(b, second)
        #expect(a.notebook == b.notebook)
        #expect(a.notebook.entries.map(\.id) == [y])
    }

    @Test func stalePreviewAndCorruptReplicaDoNotPublish() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = Journal(store: SQLiteJournal(file: root.appending(path: "a.sqlite")))
        try await journal.load()
        let device = UUID()
        let plan = try FolderSync(folder: root, device: device, local: journal.notebook)
        try await journal.capture("Park")
        do {
            try await journal.synchronize(plan)
            Issue.record("Expected a stale preview")
        } catch ImportError.stalePreview {}
        try Data([0]).write(to: root.appending(path: UUID().uuidString + ".memorysync"))
        #expect(throws: (any Error).self) { try FolderSync(folder: root, device: device, local: journal.notebook) }
        #expect(journal.notebook.entries.count == 1)
    }
}
