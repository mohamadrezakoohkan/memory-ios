import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct ImaginationTests {
    @Test func ideasKeepOriginThroughReopenSyncExportAndSourceDeletion() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let db = root.appending(path: "memo.sqlite")
        let journal = Journal(store: SQLiteJournal(file: db))
        let a = try await journal.capture("A walking book club")
        let b = try await journal.capture("Drawing at lunch")
        let first = try #require(journal.notebook.entry(a))
        let second = try #require(journal.notebook.entry(b))
        let draft = try #require(Possibility(first: first, second: second, variation: 0))
        #expect(draft.text != Possibility(first: first, second: second, variation: 1)?.text)
        let id = try await journal.saveIdea(draft)
        let other = Journal(store: SQLiteJournal(file: db))
        try await other.load()
        let saved = try #require(other.notebook.entry(id))
        #expect(saved.idea?.first == a)
        #expect(saved.idea?.second == b)
        #expect(saved.idea?.method == .prompt)
        #expect(Possibility(first: first, second: saved, variation: 0) == nil)
        #expect(MeaningEngine(vector: { _ in nil }).search("zine", in: other.notebook).isEmpty)
        #expect(other.notebook.search("zine").first?.id == id)
        try await other.deleteEntry(a)
        #expect(other.notebook.entry(id) == saved)
        let restore = try NotebookImport(data: other.notebook.exportJSON(), current: Notebook())
        #expect(restore.entries.first { $0.id == id }?.idea == saved.idea)
        try await other.synchronize(FolderSync(folder: root, device: UUID(), local: other.notebook))
        let replica = try FolderSync(folder: root, device: UUID(), local: Notebook())
        #expect(replica.additions.entries.first { $0.id == id } == saved)
    }

    @Test func modelTextIsAttributedAndRequiresDistinctSources() throws {
        let a = try Entry(id: UUID(), text: "Books", capturedAt: .now)
        let b = try Entry(id: UUID(), text: "A walk", capturedAt: .now)
        let proposal = try #require(Possibility(first: a, second: b, variation: 0, modelText: "What if we read as we walk?"))
        #expect(proposal.origin.method == .onDeviceModel)
        #expect(Possibility(first: a, second: a, variation: 0) == nil)
        #expect(Possibility(first: a, second: b, variation: 0, modelText: " ") == nil)
    }
}
