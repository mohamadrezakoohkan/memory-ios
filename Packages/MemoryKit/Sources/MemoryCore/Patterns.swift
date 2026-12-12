import Foundation

public struct ThinkingPattern: Identifiable, Sendable {
    public let term: String
    public let examples: [Entry]
    public let contrasting: Entry?
    public var id: String { examples.map(\.id.uuidString).joined(separator: "/") }

    public var prompt: String {
        if contrasting != nil { return "Did your view change, or were the circumstances different?" }
        return "What keeps bringing this up? Can you recall a time when it was different?"
    }
}

extension Notebook {
    /// Describe repeated language. A contrast marker is a reason to inspect a passage.
    public func thinkingPatterns(calendar: Calendar = .current) -> [ThinkingPattern] {
        var seen = Set<String>()
        var index: [String: [Entry]] = [:]
        let excluded = Set(["longer", "just", "really", "still", "always", "sometimes", "often",
                            "would", "like", "want", "feel", "think", "again", "today", "yesterday"])
        for entry in entries.sorted(by: {
            if $0.capturedAt == $1.capturedAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.capturedAt < $1.capturedAt
        }) {
            guard entry.idea == nil else { continue }
            let normalized = entry.text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard seen.insert(normalized).inserted else { continue }
            let terms = MeaningEngine.terms(normalized).subtracting(excluded)
            for word in terms where word.count >= 4 {
                index[word, default: []].append(entry)
            }
        }
        var groups: [String: ThinkingPattern] = [:]
        for term in index.keys.sorted() {
            guard let records = index[term], let first = records.first, let last = records.last,
                  !calendar.isDate(first.capturedAt, inSameDayAs: last.capturedAt) else { continue }
            let contrast = records.dropFirst().last { entry in
                let phrase = " " + entry.text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ") + " "
                return [" no longer ", " instead ", " changed my mind", " unlike ", " used to ",
                        " stopped ", " reconsidered ", " but now "].contains { phrase.contains($0) }
            }
            let pattern = ThinkingPattern(term: term, examples: records, contrasting: contrast)
            if groups[pattern.id] == nil { groups[pattern.id] = pattern }
        }
        return groups.values.sorted {
            if ($0.contrasting != nil) != ($1.contrasting != nil) { return $0.contrasting != nil }
            if $0.examples.count != $1.examples.count { return $0.examples.count > $1.examples.count }
            return $0.term < $1.term
        }
    }
}
