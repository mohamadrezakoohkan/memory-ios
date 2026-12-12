import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct MediaTests {
    @Test func attachmentSurvivesReopeningExportDeletionAndRestore() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("media.sqlite")
        let journal = Journal(store: SQLiteJournal(file: url))
        let file = try Attachment(name: "garden.txt", bytes: Data("A walk".utf8))
        let id = try await journal.capture("Visit", attachment: file)
        let reopened = Journal(store: SQLiteJournal(file: url))
        try await reopened.load()
        #expect(reopened.notebook.search("garden").first?.entry.attachment == file)
        let data = try reopened.notebook.exportJSON()
        let repeatPlan = try NotebookImport(data: data, current: reopened.notebook)
        #expect(repeatPlan.isEmpty)
        try await reopened.deleteEntry(id)
        #expect(reopened.notebook.entries.isEmpty)
        let plan = try NotebookImport(data: data, current: reopened.notebook)
        try await reopened.restore(plan)
        #expect(reopened.notebook.entry(id)?.attachment == file)
    }

    @Test func restrictAttachmentNamesAndSizes() throws {
        for name in ["../../x.pdf", "shell.command", "file\n.txt"] {
            #expect(throws: JournalError.invalidAttachment) { try Attachment(name: name, bytes: Data([1])) }
        }
        #expect(throws: JournalError.invalidAttachment) {
            try Attachment(name: "large.pdf", bytes: Data(count: Attachment.limit + 1))
        }
        for name in ["example.m4a", "sample.jpg", "book.pdf"] {
            _ = try Attachment(name: name, bytes: Data([1]))
        }
    }
}
