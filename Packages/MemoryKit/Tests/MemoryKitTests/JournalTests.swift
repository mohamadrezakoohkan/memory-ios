import Foundation
import MemoryCore
import MemorySQLite
import Testing

@MainActor
struct JournalTests {
    private let file = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString).appendingPathComponent("memory.sqlite")
    private let start = Date(timeIntervalSinceReferenceDate: 700_000_000.25)

    private func cleanUp() {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    private func reopen() async throws -> Journal {
        let journal = Journal(store: SQLiteJournal(file: file), now: { start })
        try await journal.load()
        return journal
    }

    @Test func firstMilestoneSurvivesReopening() async throws {
        defer { cleanUp() }
        let original = "  Friday at the bridge.\nA spot for our reading group?  "
        let bridge = try await reopen().capture(original)
        let journal = try await reopen()
        let saved = try #require(journal.notebook.entry(bridge))
        #expect(saved.text == original)
        #expect(saved.capturedAt == start)
        let courtyard = try await journal.capture("Library courtyard")
        let originals = journal.notebook.entries
        let later = start.addingTimeInterval(3600)
        let writer = Journal(store: SQLiteJournal(file: file), now: { later })
        try await writer.load()
        try await writer.connect(bridge, to: courtyard, reflection: "Both have benches.")
        let reader = try await reopen()
        let link = try #require(reader.notebook.links(for: courtyard).first)
        #expect(link.createdAt == later)
        #expect(link.reflection == "Both have benches.")
        #expect(link.other(than: courtyard) == bridge)
        #expect(reader.notebook.links(for: bridge).first?.other(than: bridge) == courtyard)
        #expect(reader.notebook.candidates(for: bridge).isEmpty)
        #expect(reader.notebook.search(" READING Group ").map(\.entry) == [saved])
        let matches = reader.notebook.search(" BENCHES ")
        #expect(matches.map(\.id) == [courtyard, bridge])
        #expect(matches.allSatisfy { $0.reflectionExcerpt == link.reflection })
        try await reader.unlink(link.id)
        let final = try await reopen()
        #expect(final.notebook.links.isEmpty)
        #expect(final.notebook.search("benches").isEmpty)
        #expect(final.notebook.entries == originals)
        #expect(final.notebook.candidates(for: bridge).map(\.id) == [courtyard])
    }

    @Test func searchPrioritizesOriginalsAndExplainsEachOtherMatchOnce() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        let direct = try await journal.capture("Benches in the park")
        let bridge = try await journal.capture("Bridge")
        let plaza = try await journal.capture("Plaza")
        _ = try await journal.capture("Unrelated")
        try await journal.connect(direct, to: bridge, reflection: "More benches")
        try await journal.connect(bridge, to: plaza, reflection: "New benches")
        let results = journal.notebook.search("benches")
        #expect(results.map(\.id) == [direct, plaza, bridge])
        #expect(results.map(\.reflectionExcerpt) == [nil, "New benches", "New benches"])
        #expect(results.map(\.connectionCount) == [1, 1, 2])
        #expect(journal.notebook.search("  ").allSatisfy { $0.reflectionExcerpt == nil })
    }

    @Test func longReflectionShowsMatchingPassageWithoutChangingItsSource() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        let a = try await journal.capture("A")
        let b = try await journal.capture("B")
        let padding = String(repeating: "🌱", count: 60)
        let reflection = padding + "\nمن ۱۰۰٪ آماده‌ام\n" + padding
        try await journal.connect(a, to: b, reflection: reflection)
        let result = try #require(journal.notebook.search("۱۰۰٪").first)
        let excerpt = try #require(result.reflectionExcerpt)
        #expect(excerpt.hasPrefix("…") && excerpt.hasSuffix("…"))
        #expect(excerpt.contains("من ۱۰۰٪ آماده‌ام"))
        #expect(journal.notebook.links.first?.reflection == reflection)
    }

    @Test func deletingOneEntryPreservesOtherOriginalsAndTheirConnection() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        let left = try await journal.capture("Library")
        let middle = try await journal.capture("Picnic")
        let right = try await journal.capture("River")
        try await journal.connect(left, to: middle, reflection: "Shared lunch")
        try await journal.connect(middle, to: right, reflection: "Lunch outside")
        try await journal.connect(right, to: left, reflection: "Evening walk")
        let before = journal.notebook
        try await journal.deleteEntry(middle)
        let disk = try await reopen()
        #expect(disk.notebook == journal.notebook)
        #expect(disk.notebook.entries == before.entries.filter { $0.id != middle })
        #expect(disk.notebook.links == before.links.filter { $0.reflection == "Evening walk" })
        #expect(disk.notebook.search("lunch").isEmpty)
        #expect(disk.notebook.search("walk").map(\.id) == [right, left])
    }

    @Test func deletingLastEntryAndRetryingFromStaleSnapshot() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        let only = try await journal.capture("A single thought")
        let stale = try await reopen()
        let previous = stale.notebook
        try await journal.deleteEntry(only)
        #expect(journal.notebook == Notebook())
        await #expect(throws: JournalError.missingEntry) { try await stale.deleteEntry(only) }
        #expect(stale.notebook == previous)
        #expect(!stale.isBusy)
        let disk = try await reopen()
        #expect(disk.notebook == Notebook())
    }

    @Test func invalidInputDoesNotChangeTheSnapshot() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        await #expect(throws: JournalError.emptyEntry) { try await journal.capture(" \n\t") }
        let a = try await journal.capture("A")
        let b = try await journal.capture("B")
        try await journal.connect(a, to: b, reflection: "")
        let before = journal.notebook
        await #expect(throws: JournalError.selfLink) { try await journal.connect(a, to: a, reflection: "") }
        await #expect(throws: JournalError.missingEntry) { try await journal.connect(a, to: UUID(), reflection: "") }
        await #expect(throws: JournalError.duplicateLink) { try await journal.connect(b, to: a, reflection: "") }
        await #expect(throws: JournalError.missingLink) { try await journal.unlink(UUID()) }
        #expect(journal.notebook == before)
        #expect(!journal.isBusy)
        let disk = try await reopen()
        #expect(disk.notebook == before)
    }

    @Test func searchIsLiteralAndPreservesUnicode() async throws {
        defer { cleanUp() }
        let journal = try await reopen()
        let a = try await journal.capture("من ۱۰۰٪ آماده‌ام")
        let b = try await journal.capture("That's 100%_certain 🪴")
        #expect(journal.notebook.search("%_").map(\.id) == [b])
        #expect(journal.notebook.search("من").map(\.id) == [a])
        #expect(journal.notebook.search("  ").map(\.id) == [b, a])
    }

    @Test func failedWriteKeepsPreviousSnapshot() async throws {
        defer { cleanUp() }
        let fixedID = UUID()
        let journal = Journal(store: SQLiteJournal(file: file), newID: { fixedID })
        try await journal.capture("First")
        await #expect(throws: (any Error).self) { try await journal.capture("Collision") }
        #expect(!journal.isBusy)
        #expect(journal.notebook.entries.map(\.text) == ["First"])
        let disk = try await reopen()
        #expect(disk.notebook == journal.notebook)
    }
}
