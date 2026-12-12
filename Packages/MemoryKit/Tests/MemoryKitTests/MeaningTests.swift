import Foundation
import MemoryCore
import Testing

struct MeaningTests {
    @Test func paraphraseRanksBelowExactPhraseAndOpensOriginal() throws {
        let a = try Entry(id: UUID(), text: "A journey", capturedAt: .now)
        let b = try Entry(id: UUID(), text: "Travel plans", capturedAt: .distantPast)
        let link = try Connection(id: UUID(), from: a.id, to: b.id, reflection: "At the coast", createdAt: .now)
        let book = Notebook(entries: [a, b], links: [link])
        let engine = MeaningEngine(vector: { _ in nil })
        #expect(engine.search("travel", in: book).map(\.id) == [b.id, a.id])
        #expect(engine.search("ocean", in: book).map(\.reflection) == [link, link])
        #expect(engine.search("   ", in: book).isEmpty)
        #expect(engine.search("books", in: book).isEmpty)
    }

    @Test func cosineMatchCanRecoverAnUnlistedParaphrase() throws {
        let a = try Entry(id: UUID(), text: "Umbrella", capturedAt: .now)
        let engine = MeaningEngine { $0 == "Rain" ? [1, 0] : [0.9, 0.1] }
        let results = engine.search("Rain", in: Notebook(entries: [a]))
        #expect(results.first?.entry == a)
        #expect(results.first?.reason.contains("model") == true)
    }
}
