import Foundation

public struct ProposedLink: Identifiable, Sendable {
    public let first: Entry
    public let second: Entry
    public let reason: String
    public let score: Double

    static func key(_ a: UUID, _ b: UUID) -> String {
        [a.uuidString, b.uuidString].sorted().joined(separator: "/")
    }

    public var id: String { Self.key(first.id, second.id) }
}

extension MeaningEngine {
    /// Keep pairwise comparison bounded. Only featurize each original once.
    public func suggestions(in book: Notebook, dismissals: Set<String> = []) -> [ProposedLink] {
        let saved = Set(book.links.map { ProposedLink.key($0.first, $0.second) })
        let entries = Array(book.entries.lazy.filter { $0.idea == nil }.prefix(100))
        let inputs = entries.map { features($0.text) }
        var pairs: [ProposedLink] = []
        for i in entries.indices {
            if Task.isCancelled { return [] }
            for j in entries.indices where j > i {
                let key = ProposedLink.key(entries[i].id, entries[j].id)
                guard !saved.contains(key), !dismissals.contains(key),
                      entries[i].text != entries[j].text,
                      let (score, reason) = similarity(inputs[i], inputs[j]), score >= 0.72 else { continue }
                pairs.append(ProposedLink(first: entries[i], second: entries[j], reason: reason, score: score))
            }
        }
        return pairs.sorted { $0.score == $1.score ? $0.id < $1.id : $0.score > $1.score }
    }
}
