import Foundation
import MemoryCore
import Testing

struct DatedRecallTests {
    private let engine = MeaningEngine(vector: { _ in nil })

    private func madrid() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        return calendar
    }

    private func note(_ text: String, _ instant: String) throws -> Entry {
        try Entry(id: UUID(), text: text, capturedAt: Date(instant, strategy: .iso8601))
    }

    @Test func paraphraseThreeMonthsAgoExcludesNewerLiteralMatch() throws {
        let calendar = try madrid()
        let now = try Date("2024-05-31T12:00:00Z", strategy: .iso8601)
        let before = try note("Business idea for a gallery", "2024-01-31T22:59:59Z")
        let start = try note("Startup proposal for a mobile library", "2024-01-31T23:00:00Z")
        let end = try note("A new venture renting tools", "2024-02-29T22:59:59Z")
        let after = try note("Business idea for a bakery", "2024-02-29T23:00:00Z")
        let book = Notebook(entries: [after, end, start, before])
        var chat = Conversation()
        for question in ["What was that business idea I had three months ago?", "Earliest", "Latest", "More"] {
            chat.ask(question, in: book, engine: engine, now: now, calendar: calendar)
        }
        #expect(chat.turns[0].sources.map(\.entry) == [start, end])
        #expect(chat.turns[1].sources.map(\.entry) == [start])
        #expect(chat.turns[2].sources.map(\.entry) == [end])
        #expect(chat.turns[3].sources.isEmpty)
        #expect(chat.turns[0].period != nil)
        #expect(chat.turns.allSatisfy { $0.period == chat.turns[0].period })
    }

    @Test func dateChangesKeepTheTopicAndNewTopicResetsThePeriod() throws {
        let now = try Date("2025-01-03T08:00:00Z", strategy: .iso8601)
        let last = try note("A train trip", "2024-12-20T08:00:00Z")
        let recent = try note("Journey to Seville", "2025-01-02T18:00:00Z")
        let unrelated = try note("A reading group", "2024-12-22T11:00:00Z")
        let book = Notebook(entries: [last, unrelated, recent])
        var chat = Conversation()
        for question in ["Travel this year", "What about last month?", "November 2024", "Earliest", "Books"] {
            chat.ask(question, in: book, engine: engine, now: now, calendar: try madrid())
        }
        #expect(chat.turns[0].sources.map(\.id) == [recent.id])
        #expect(chat.turns[1].sources.map(\.id) == [last.id])
        #expect(chat.turns[2].sources.isEmpty)
        #expect(chat.turns[2].answer.contains("No matching passages"))
        #expect(chat.turns[3].sources.isEmpty)
        #expect(chat.turns[4].sources.map(\.id) == [unrelated.id])
        #expect(chat.turns[4].period == nil)
    }

    @Test func reflectionUsesItsOwnDateAndIsCitedOnce() throws {
        let a = try note("Travel", "2023-10-10T00:00:00Z")
        let b = try note("Travel", "2023-11-02T00:00:00Z")
        let link = try Connection(id: UUID(), from: a.id, to: b.id, reflection: "A journey because we needed rest",
                                  createdAt: Date("2023-12-04T20:00:00Z", strategy: .iso8601))
        let book = Notebook(entries: [a, b], links: [link])
        var chat = Conversation()
        for question in ["Travel in December 2023", "Why?", "Travel in November 2023", "Travel", "Latest"] {
            chat.ask(question, in: book, engine: engine, calendar: try madrid())
        }
        #expect(chat.turns[0].sources.map(\.reflection) == [link])
        #expect(chat.turns[1].sources.map(\.savedAt) == [link.createdAt])
        #expect(chat.turns[2].sources.map(\.entry) == [b])
        #expect(chat.turns[3].sources.count == 3)
        #expect(chat.turns[4].sources.map(\.reflection) == [link])
        #expect(engine.search("Travel", in: book).count == 2)
    }

    @Test func localDayAndWeekIncludeTheRepeatedHourButExcludeMidnight() throws {
        let calendar = try madrid()
        let now = try Date("2025-10-27T10:00:00Z", strategy: .iso8601)
        let first = try note("Sketch at dawn", "2025-10-26T00:30:00Z")
        let repeated = try note("Another sketch", "2025-10-26T01:30:00Z")
        let late = try note("Sketch at night", "2025-10-26T22:59:59Z")
        let monday = try note("Sketch at midnight", "2025-10-26T23:00:00Z")
        let book = Notebook(entries: [first, repeated, late, monday])
        for question in ["Sketch yesterday", "Sketch 1 day ago", "Sketch last week", "What did I save yesterday?"] {
            var chat = Conversation()
            chat.ask(question, in: book, engine: engine, now: now, calendar: calendar)
            #expect(chat.turns[0].sources.map(\.entry) == [late, repeated, first])
        }
    }

    @Test func aShortTopicStillRestrictsDateMatches() throws {
        let now = try Date("2025-03-05T13:00:00Z", strategy: .iso8601)
        let short = try note("AI workshop", "2025-03-05T08:00:00Z")
        let unrelated = try note("Coffee", "2025-03-05T10:00:00Z")
        var chat = Conversation()
        chat.ask("AI today", in: Notebook(entries: [short, unrelated]), engine: engine, now: now, calendar: try madrid())
        #expect(chat.turns[0].sources.map(\.entry) == [short])
    }

    @Test func ambiguousPeriodsAskForClarificationInsteadOfSearchingAllTime() throws {
        let book = Notebook(entries: [try note("Travel", "2024-01-01T10:00:00Z")])
        for question in ["Travel last month or this month", "Travel since yesterday", "Travel many days ago"] {
            var chat = Conversation()
            chat.ask(question, in: book, engine: engine)
            #expect(chat.turns[0].sources.isEmpty)
            #expect(chat.turns[0].answer.contains("one time period"))
        }
    }
}
