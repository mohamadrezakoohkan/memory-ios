import Foundation

/// Extractive answers only. A follow-up operates on the last topic's actual source set.
public struct Conversation: Sendable {
    public struct Turn: Identifiable, Sendable {
        public let id = UUID()
        public let question: String
        public let answer: String
        public let sources: [MeaningEngine.Match]
    }

    public private(set) var turns: [Turn] = []
    private var matches: [MeaningEngine.Match] = []
    private var offset = 0

    public init() {}

    public mutating func ask(_ input: String, in book: Notebook, engine: MeaningEngine) {
        let question = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        let words = question.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        let normalized = words.joined(separator: " ")
        let more = ["more", "what else", "show more", "anything else"].contains(normalized)
        let when = words.first == "when" || words.contains("earliest") || words.contains("latest")
        let why = words.first == "why"
        let follow = more || ["when", "when was that", "when was it", "which came first", "why",
                              "why was that", "earliest", "latest"].contains(normalized)
        if !follow {
            offset = 0
            var seen = Set<UUID>()
            matches = engine.search(question, in: book).filter { hit in
                guard let link = hit.reflection else { return true }
                return seen.insert(link.id).inserted
            }
        }
        let available = matches.filter { hit in
            book.entry(hit.id) == hit.entry && (hit.reflection.map { book.links.contains($0) } ?? true)
        }
        let sources: [MeaningEngine.Match]
        let answer: String
        if available.isEmpty {
            sources = []
            answer = "I couldn’t find supporting passages. Try a name or a phrase from a memory."
        } else if when || normalized == "which came first" {
            let dated = available.sorted {
                ($0.reflection?.createdAt ?? $0.entry.capturedAt) < ($1.reflection?.createdAt ?? $1.entry.capturedAt)
            }
            let last = words.contains("latest")
            let hit = dated[last ? dated.count - 1 : 0]
            let date = hit.reflection?.createdAt ?? hit.entry.capturedAt
            let label = last ? "latest" : "earliest"
            answer = "The \(label) match was saved on \(date.formatted(date: .long, time: .omitted)) [1]. The event itself may have happened earlier."
            sources = [hit]
        } else if why {
            let reasons = available.filter {
                let text = $0.passage.lowercased()
                return text.contains("because ") || text.contains("so that ") || text.contains("reason was ")
            }
            if reasons.isEmpty {
                answer = "I couldn’t establish a reason from these passages."
                sources = Array(available.prefix(2))
            } else {
                answer = "These passages mention a reason. Check whether it answers your question."
                sources = Array(reasons.prefix(3))
            }
        } else {
            sources = Array(available.dropFirst(offset).prefix(3))
            offset += sources.count
            if let first = sources.first {
                let text = first.passage
                let excerpt = String(text.prefix(160)) + (text.count > 160 ? "…" : "")
                answer = "“\(excerpt)” [1]"
            } else {
                answer = "There are no more matches for this question."
            }
        }
        turns.append(Turn(question: question, answer: answer, sources: sources))
    }
}
