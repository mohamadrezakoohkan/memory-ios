import Foundation
import MemoryCore
import Testing

struct NotebookExportTests {
    private struct Archive: Decodable {
        struct Original: Decodable {
            let id: UUID
            let text: String
            let capturedAt: Double
        }

        struct Link: Decodable {
            let id: UUID
            let first: UUID
            let second: UUID
            let reflection: String
            let createdAt: Double
        }

        let formatVersion: Int
        let entries: [Original]
        let connections: [Link]
    }

    @Test func exportedFilePreservesTheGraphAndExactText() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000.25)
        let a = try Entry(id: UUID(), text: "  من\n\"River\" 🌱  ", capturedAt: start)
        let b = try Entry(id: UUID(), text: "Library", capturedAt: start.addingTimeInterval(60))
        let link = try Connection(id: UUID(), from: b.id, to: a.id, reflection: "A / B\n  ",
                                  createdAt: start.addingTimeInterval(95))
        let book = Notebook(entries: [b, a], links: [link])
        let data = try book.exportJSON()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        try data.write(to: file, options: .atomic)
        let archive = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: file))
        #expect(archive.formatVersion == 1)
        #expect(archive.entries.map(\.id) == [b.id, a.id])
        #expect(archive.entries.map(\.text) == [b.text, a.text])
        #expect(archive.entries.map(\.capturedAt) == [b.capturedAt.timeIntervalSince1970, start.timeIntervalSince1970])
        #expect(archive.connections.count == 1)
        let saved = try #require(archive.connections.first)
        #expect(saved.id == link.id)
        #expect(Set([saved.first, saved.second]) == Set([a.id, b.id]))
        #expect(saved.reflection == link.reflection)
        #expect(saved.createdAt == link.createdAt.timeIntervalSince1970)
        let repeated = try book.exportJSON()
        #expect(repeated == data)
    }

    @Test func emptyNotebookExportsValidArrays() throws {
        let data = try Notebook().exportJSON()
        let archive = try JSONDecoder().decode(Archive.self, from: data)
        #expect(archive.entries.isEmpty)
        #expect(archive.connections.isEmpty)
    }
}
