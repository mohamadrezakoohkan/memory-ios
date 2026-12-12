import Foundation
import MemoryCore
import Testing

struct PatternTests {
    private func note(_ text: String, day: Int) throws -> Entry {
        try Entry(id: UUID(), text: text, capturedAt: Date(timeIntervalSince1970: Double(day) * 86400))
    }

    @Test func preserveContrastingNoteEvenWithLaterAgreement() throws {
        let first = try note("A quiet train", day: 1)
        let later = try note("I no longer enjoy a quiet train", day: 3)
        let other = try note("A quiet train works again", day: 5)
        let repeated = try note(" A QUIET  train ", day: 6)
        let results = Notebook(entries: [repeated, other, first, later]).thinkingPatterns()
        #expect(results.count == 1)
        #expect(results.first?.examples == [first, later, other])
        #expect(results.first?.contrasting == later)
    }

    @Test func singleDayAndDuplicatesAreInsufficient() throws {
        let a = try note("Drawing in the garden", day: 2)
        let b = try note("Drawing on the train", day: 2)
        let c = try note("Drawing in the garden", day: 4)
        #expect(Notebook(entries: [a, b, c]).thinkingPatterns().isEmpty)
    }
}
