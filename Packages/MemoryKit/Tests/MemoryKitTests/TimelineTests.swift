import Foundation
import MemoryCore
import Testing

struct TimelineTests {
    private func original(_ text: String, _ instant: String) throws -> Entry {
        try Entry(id: UUID(), text: text, capturedAt: Date(instant, strategy: .iso8601))
    }

    @Test func localDaysAreNewestFirstAndCountEachOriginalOnce() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let old = try original("Old year", "2024-12-31T22:59:00Z")
        let first = try original("First", "2024-12-31T23:00:00Z")
        let latest = try original("Latest", "2025-01-01T22:59:00Z")
        let next = try original("Next", "2025-01-01T23:00:00Z")
        let notebook = Notebook(entries: [old, latest, first, next])
        let months = notebook.timeline(calendar: calendar)
        #expect(months.map { $0.days.count } == [2, 1])
        let days = months.flatMap(\.days)
        #expect(days.map(\.latest) == [next, latest, old])
        #expect(days.map(\.count) == [1, 2, 1])
        #expect(Notebook().timeline(calendar: calendar).isEmpty)
    }

    @Test func repeatedHourIsOneDayAndReflectionDatesDoNotMoveOriginals() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let first = try original("Early", "2025-10-26T00:30:00Z")
        let repeated = try original("Late", "2025-10-26T01:30:00Z")
        let evening = try original("Evening", "2025-10-26T22:45:00Z")
        let next = try original("Tomorrow", "2025-10-26T23:00:00Z")
        let link = try Connection(id: UUID(), from: first.id, to: next.id,
                                  reflection: "Apple blossom", createdAt: next.capturedAt)
        let notebook = Notebook(entries: [next, evening, repeated, first], links: [link])
        let days = notebook.timeline(calendar: calendar).flatMap(\.days)
        #expect(days.map(\.count) == [1, 3])
        let result = notebook.search("blossom", on: repeated.capturedAt, calendar: calendar)
        #expect(result.map(\.entry) == [first])
        #expect(result.first?.reflectionExcerpt == link.reflection)
        #expect(notebook.search("tomorrow", on: first.capturedAt, calendar: calendar).isEmpty)
        #expect(notebook.search("", on: first.capturedAt, calendar: calendar).count == 3)
    }
}
