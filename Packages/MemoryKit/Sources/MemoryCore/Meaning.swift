import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// Create one engine per background query so model objects never cross isolation boundaries.
public struct MeaningEngine {
    public struct Match: Identifiable, Sendable {
        public let entry: Entry
        public let reflection: Connection?
        public let reason: String
        public let score: Double
        public var id: UUID { entry.id }
        public var passage: String { reflection?.reflection ?? entry.text }
    }

    private let vector: (String) -> [Double]?

    public init(vector: @escaping (String) -> [Double]?) { self.vector = vector }

    public init() {
        #if canImport(NaturalLanguage)
        let model = NLEmbedding.sentenceEmbedding(for: .english)
        vector = { model?.vector(for: String($0.prefix(2_000))) }
        #else
        vector = { _ in nil }
        #endif
    }

    private static let ignored: Set<String> = Set("""
    the and but are for was were this there that about what when where how why did have has with from
    into could should would who which can you your any had they then now more show find tell remember
    saved memories memory does not because only also out other
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    static func terms(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            .filter { $0.count > 2 && !ignored.contains($0) })
    }

    private static let concepts = [
        "travel trip journey vacation holiday voyage travelling traveling",
        "train railway rail trains railroad", "sea beach coast ocean seaside shore",
        "garden gardening orchard plants flowers", "books book reading library novels",
        "work job career employment office", "company startup business venture",
        "idea concept proposal brainstorm invention", "home house apartment flat housing",
        "move moving relocation relocate moved", "money budget finance savings expenses cost",
        "sleep rest tired fatigue exhausted", "friends friend friendship social",
        "family parents siblings relatives", "meeting discussion conversation talk",
        "exercise sport training workout fitness", "walk walking hike hiking stroll",
        "learn study learning education course school", "food meal cooking dinner lunch",
        "decision decided choice choose chose", "problem issue difficulty obstacle challenge",
        "plan plans planning goal goals", "happy joy happiness joyful delighted",
        "stress anxiety worry worried anxious", "music song melody concert"
    ].map { $0.split(separator: " ").map(String.init) }

    struct Features {
        let terms: Set<String>
        let concepts: Set<String>
        let embedding: [Double]?
    }

    func features(_ text: String) -> Features {
        let terms = Self.terms(text)
        let topics = Self.concepts.filter { !terms.isDisjoint(with: $0) }.compactMap(\.first)
        return Features(terms: terms, concepts: Set(topics), embedding: vector(text))
    }

    func similarity(_ lhs: Features, _ rhs: Features) -> (Double, String)? {
        let overlap = lhs.terms.intersection(rhs.terms)
        let related = lhs.concepts.intersection(rhs.concepts)
        var best: (Double, String)?
        if let word = overlap.sorted().first {
            best = (0.85 + min(0.13, Double(overlap.count - 1) * 0.04), "Shared wording · \(word)")
        } else if let topic = related.sorted().first {
            best = (0.78 + min(0.06, Double(related.count - 1) * 0.03), "Related words · \(topic)")
        }
        if let a = lhs.embedding, let b = rhs.embedding, a.count == b.count {
            let dot = zip(a, b).reduce(0.0) { $0 + $1.0 * $1.1 }
            let norm = (a.reduce(0.0) { $0 + $1 * $1 } * b.reduce(0.0) { $0 + $1 * $1 }).squareRoot()
            if norm > 0, dot / norm >= 0.62, dot / norm > (best?.0 ?? 0) {
                best = (dot / norm, "Similar meaning · on-device model")
            }
        }
        return best
    }

    public func search(_ query: String, in book: Notebook) -> [Match] {
        let phrase = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !phrase.isEmpty else { return [] }
        let target = features(phrase)
        var hits: [UUID: Match] = [:]
        func consider(_ text: String, entries: [Entry], link: Connection?) {
            guard !text.isEmpty else { return }
            let rank = text.localizedStandardContains(phrase)
                ? (1.1, "Exact phrase") : similarity(target, features(text))
            guard let (score, reason) = rank else { return }
            for entry in entries where score > (hits[entry.id]?.score ?? 0) {
                hits[entry.id] = Match(entry: entry, reflection: link, reason: reason, score: score)
            }
        }
        for entry in book.entries where entry.idea == nil { consider(entry.text, entries: [entry], link: nil) }
        for link in book.links {
            guard book.entry(link.first)?.idea == nil, book.entry(link.second)?.idea == nil else { continue }
            consider(link.reflection, entries: [link.first, link.second].compactMap { book.entry($0) }, link: link)
        }
        return hits.values.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.entry.capturedAt != $1.entry.capturedAt { return $0.entry.capturedAt > $1.entry.capturedAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }
}
