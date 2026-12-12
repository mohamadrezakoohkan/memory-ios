import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct NotebookImportTests {
    private let file = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString).appendingPathComponent("memory.sqlite")
    private let time = Date(timeIntervalSince1970: 1_755_123_456.375)

    private func open() async throws -> Journal {
        let journal = Journal(store: SQLiteJournal(file: file), now: { time })
        try await journal.load()
        return journal
    }

    private func fixture() throws -> Notebook {
        let a = try Entry(id: UUID(), text: "  کتاب\n🌱  ", capturedAt: time)
        let b = try Entry(id: UUID(), text: "Garden", capturedAt: time)
        let link = try Connection(id: UUID(), from: b.id, to: a.id, reflection: "Reading group\n",
                                  createdAt: time.addingTimeInterval(30))
        return Notebook(entries: [a, b], links: [link])
    }

    @Test func roundTripPreservesTiesAndDoesNotDuplicate() async throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let source = try fixture()
        let data = try source.exportJSON()
        let journal = try await open()
        let preview = try NotebookImport(data: data, current: journal.notebook)
        #expect(journal.notebook == Notebook())
        try await journal.restore(preview)
        let reopened = try await open()
        #expect(reopened.notebook == source)
        let repeatPlan = try NotebookImport(data: data, current: reopened.notebook)
        #expect(repeatPlan.isEmpty)
        #expect(repeatPlan.skipped == 3)
        try await reopened.restore(repeatPlan)
        #expect(reopened.notebook == source)
    }

    @Test func restoreOnlyMissingRecordsAndKeepUnrelatedEntries() async throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let journal = try await open()
        let a = try await journal.capture("Garden")
        let b = try await journal.capture("Bridge")
        try await journal.connect(a, to: b, reflection: "Reading group")
        let data = try journal.notebook.exportJSON()
        try await journal.deleteEntry(a)
        let unrelated = try await journal.capture("Garden")
        let preview = try NotebookImport(data: data, current: journal.notebook)
        #expect(preview.skipped == 1)
        #expect(preview.entries.map(\.id) == [a])
        #expect(preview.links.count == 1)
        try await journal.restore(preview)
        let disk = try await open()
        #expect(disk.notebook.entry(unrelated) != nil)
        #expect(disk.notebook.entries.count == 3)
        #expect(disk.notebook.links(for: a).first?.other(than: a) == b)
    }

    @Test func stalePreviewCannotWriteEvenThroughAnotherDatabaseConnection() async throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let journal = try await open()
        let other = try await open()
        let preview = try NotebookImport(data: fixture().exportJSON(), current: journal.notebook)
        try await other.capture("Saved after preview")
        await #expect(throws: ImportError.stalePreview) { try await journal.restore(preview) }
        #expect(!journal.isBusy)
        let reopened = try await open()
        #expect(reopened.notebook == other.notebook)
    }

    @Test func malformedAndIncompleteFilesAreRejected() throws {
        let source = try fixture()
        let entry = source.entries[0]
        let link = source.links[0]
        for invalid in [Notebook(entries: [entry, entry]),
                        Notebook(entries: [entry], links: [link]),
                        Notebook(entries: source.entries, links: [link, link])] {
            let bytes = try invalid.exportJSON()
            #expect(throws: ImportError.invalidArchive) { try NotebookImport(data: bytes, current: source) }
        }
        let newer = Data(#"{"formatVersion":4}"#.utf8)
        #expect(throws: ImportError.unsupportedVersion) { try NotebookImport(data: newer, current: source) }
        #expect(throws: ImportError.invalidArchive) { try NotebookImport(data: Data(), current: source) }
    }

    @Test func conflictingTextAndExistingPairAreNeverOverwritten() throws {
        let source = try fixture()
        let bytes = try source.exportJSON()
        let entry = try Entry(id: source.entries[0].id, text: "Changed", capturedAt: time)
        let old = source.links[0]
        let other = try Connection(id: UUID(), from: old.second, to: old.first,
                                   reflection: "Different", createdAt: time)
        for current in [Notebook(entries: [entry]), Notebook(entries: source.entries, links: [other])] {
            #expect(throws: ImportError.conflict) { try NotebookImport(data: bytes, current: current) }
        }
    }
}
