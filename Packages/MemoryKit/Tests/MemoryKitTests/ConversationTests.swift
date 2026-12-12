import Foundation
import MemoryCore
import Testing

struct ConversationTests {
    @Test func followUpsKeepContextAndDiscardDeletedSources() throws {
        let a = try Entry(id: UUID(), text: "A train trip", capturedAt: .init(timeIntervalSince1970: 20))
        let b = try Entry(id: UUID(), text: "A train journey because I wanted to sketch", capturedAt: .init(timeIntervalSince1970: 10))
        let book = Notebook(entries: [a, b])
        let engine = MeaningEngine(vector: { _ in nil })
        var chat = Conversation()
        for question in ["What about travel?", "Earliest", "Why?", "More"] {
            chat.ask(question, in: book, engine: engine)
        }
        #expect(chat.turns[0].sources.count == 2)
        #expect(chat.turns[1].sources.map(\.id) == [b.id])
        #expect(chat.turns[2].sources.map(\.id) == [b.id])
        #expect(chat.turns[3].sources.isEmpty)
        chat.ask("When?", in: Notebook(), engine: engine)
        #expect(chat.turns.last?.sources.isEmpty == true)
    }

    @Test func citationsKeepReflectionTimeAndAcknowledgeMissingEvidence() throws {
        let a = try Entry(id: UUID(), text: "Roof", capturedAt: .now)
        let b = try Entry(id: UUID(), text: "Stairs", capturedAt: .now)
        let link = try Connection(id: UUID(), from: a.id, to: b.id, reflection: "Sunrise", createdAt: .now)
        let book = Notebook(entries: [a, b], links: [link])
        let engine = MeaningEngine(vector: { _ in nil })
        var chat = Conversation()
        chat.ask("Why sunrise?", in: book, engine: engine)
        #expect(chat.turns.first?.sources.map(\.reflection) == [link])
        #expect(chat.turns.first?.answer.contains("couldn’t establish") == true)
        chat.ask("Volcano?", in: book, engine: engine)
        #expect(chat.turns.last?.sources.isEmpty == true)
    }
}
