import Foundation
import MemoryCore
import Testing

struct SuggestionTests {
    @Test func pairsAreUndirectedAndNeverAutomaticallySaved() throws {
        let a = try Entry(id: UUID(), text: "Morning journey", capturedAt: .now)
        let b = try Entry(id: UUID(), text: "Rail trip", capturedAt: .now)
        let book = Notebook(entries: [a, b])
        let engine = MeaningEngine(vector: { _ in nil })
        let pairs = engine.suggestions(in: book)
        #expect(pairs.count == 1)
        #expect(book.links.isEmpty)
        let reversed = Notebook(entries: [b, a])
        #expect(engine.suggestions(in: reversed, dismissals: [pairs[0].id]).isEmpty)
        let link = try Connection(id: UUID(), from: b.id, to: a.id, reflection: "", createdAt: .now)
        #expect(engine.suggestions(in: Notebook(entries: [a, b], links: [link])).isEmpty)
    }

    @Test func modelOnlyPairHasAnExplanation() throws {
        let a = try Entry(id: UUID(), text: "Rain", capturedAt: .now)
        let b = try Entry(id: UUID(), text: "Umbrella", capturedAt: .now)
        let book = Notebook(entries: [a, b])
        let engine = MeaningEngine { _ in [0.2, 0.8] }
        #expect(engine.suggestions(in: book).first?.reason.contains("model") == true)
        #expect(MeaningEngine(vector: { _ in nil }).suggestions(in: book).isEmpty)
    }
}
