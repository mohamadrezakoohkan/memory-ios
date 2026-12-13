import Foundation
import MemoryCore
import Testing

struct DecisionEvidenceTests {
    private let engine = MeaningEngine(vector: { _ in nil })
    private let question = "Why did I decide to move?"

    private func note(_ text: String, _ day: Int, id: UUID = UUID()) throws -> Entry {
        try Entry(id: id, text: text, capturedAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(day * 86400)))
    }

    private func link(_ a: Entry, _ b: Entry, _ text: String, days: Int) throws -> Connection {
        try Connection(id: UUID(), from: a.id, to: b.id, reflection: text,
                       createdAt: a.capturedAt.addingTimeInterval(Double(days * 86400)))
    }

    @Test func separatesDecisionAndHindsightWithoutDependingOnLinkDirection() throws {
        let a = try note("A busy week. I decided to move because I could walk to work.", 0,
                         id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000022")))
        let b = try note("The new flat", 1, id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000021")))
        let c = try note("In hindsight, moving helped me make friends.", 12)
        let d = try note("I decided to take a bus because of the move.", 14)
        let later = try link(a, b, "I wanted a fresh start.", days: 30)
        let book = Notebook(entries: [d, c, b, a], links: [later])
        var chat = Conversation()
        chat.ask(question, in: book, engine: engine)
        let turn = try #require(chat.turns.last)
        #expect(turn.decisionSentence == "I decided to move because I could walk to work.")
        #expect(turn.sources.map(\.passage) == [a.text, c.text, later.reflection])
        #expect(turn.sources.last?.id == a.id)
        #expect(turn.sources.last?.savedAt == later.createdAt)
        chat.ask("Latest", in: book, engine: engine)
        #expect(chat.turns.last?.sources.first?.reflection == later)
    }

    @Test func laterReasonCannotBecomeTheOriginalReason() throws {
        let a = try note("I decided to move. I bought boots because it rained.", 0)
        let b = try note("A walk", 1)
        let hindsight = try link(a, b, "I moved because I missed my family.", days: 2)
        let book = Notebook(entries: [a, b], links: [hindsight])
        var chat = Conversation()
        chat.ask("What about moving?", in: book, engine: engine)
        chat.ask("Why?", in: book, engine: engine)
        let turn = try #require(chat.turns.last)
        #expect(turn.answer.contains("couldn’t establish"))
        #expect(turn.decisionSentence == "I decided to move.")
        #expect(turn.sources.map(\.reflection) == [nil, hindsight])
    }

    @Test func dateScopeAppliesToBothDecisionAndReflection() throws {
        let a = try note("We chose to relocate so that we could cycle to work.", 0)
        let b = try note("Cycling", 1)
        let later = try link(a, b, "Moving now feels like a chance to explore.", days: 40)
        let book = Notebook(entries: [a, b], links: [later])
        var chat = Conversation()
        chat.ask("Why did we choose to move in November 2023?", in: book, engine: engine)
        #expect(chat.turns.last?.decisionSentence == a.text)
        #expect(chat.turns.last?.sources.map(\.id) == [a.id])
        chat.ask("Why did we choose to move in December 2023?", in: book, engine: engine)
        #expect(chat.turns.last?.decisionSentence == nil)
        #expect(chat.turns.last?.answer.contains("can’t establish") == true)
        #expect(chat.turns.last?.sources.map(\.reflection) == [later])
    }

    @Test func competingDecisionsPromptForMoreDetail() throws {
        let a = try note("I decided to move to Madrid because of work.", 0)
        let b = try note("I decided to move to Toledo because of the rent.", 45)
        let book = Notebook(entries: [a, b])
        var chat = Conversation()
        chat.ask(question, in: book, engine: engine)
        #expect(chat.turns.last?.answer.contains("Several notes") == true)
        #expect(chat.turns.last?.decisionSentence == nil)
        chat.ask("Why did I decide to move to Toledo?", in: book, engine: engine)
        #expect(chat.turns.last?.decisionSentence == b.text)
    }

    @Test func excludesEarlierReflectionsGeneratedIdeasAndRemovedLinks() throws {
        let a = try note("I decided to move because the rent rose.", 0)
        let b = try note("First visit", -1)
        let c = try note("Last visit", 1)
        let draft = try #require(Possibility(first: a, second: b, variation: 0))
        let idea = try Entry(id: UUID(), text: "I decided to move because I wanted a garden.",
                             capturedAt: c.capturedAt, idea: draft.origin)
        let earlier = try link(a, b, "A thought before the decision.", days: -1)
        let imagined = try link(a, idea, "An imagined explanation.", days: 2)
        let later = try link(a, c, "I miss the garden.", days: 3)
        var chat = Conversation()
        chat.ask(question, in: Notebook(entries: [a, b, c, idea], links: [earlier, imagined, later]), engine: engine)
        #expect(chat.turns.last?.sources.map(\.reflection) == [nil, later])
        chat.ask("Why?", in: Notebook(entries: [a, b, c, idea], links: [earlier, imagined]), engine: engine)
        #expect(chat.turns.last?.sources.map(\.entry) == [a])
    }

    @Test func shortSubjectAndAdjacentReasonPreserveOriginalWording() throws {
        let b = try note("I chose art because I liked painting.", 1)
        for separator in [" ", "\n", "\r\n", "\n\n  "] {
            let a = try note("I chose AI.\(separator)My reason was curiosity.", 0)
            var chat = Conversation()
            chat.ask("Why did I choose AI?", in: Notebook(entries: [a, b]), engine: engine)
            #expect(chat.turns.last?.decisionSentence == a.text)
            #expect(chat.turns.last?.answer.contains("gives a reason") == true)
        }
    }

    @Test func missingOrOppositeDecisionDoesNotLicenseAReason() throws {
        let a = try note("I decided not to move because I love my garden.", 0)
        let b = try note("Looking back, I moved because of the weather.", 1)
        let c = try note("We decided to wait because the move was difficult.", 2)
        let book = Notebook(entries: [a, b, c])
        var chat = Conversation()
        chat.ask(question, in: book, engine: engine)
        #expect(chat.turns.last?.decisionSentence == nil)
        #expect(chat.turns.last?.answer.contains("can’t establish") == true)
        chat.ask("Why did I decide not to move?", in: book, engine: engine)
        #expect(chat.turns.last?.decisionSentence == a.text)
    }
}
