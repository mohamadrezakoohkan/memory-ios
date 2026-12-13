import Foundation

/// Extractive answers only. A follow-up operates on the last topic's actual source set.
public struct Conversation: Sendable {
    public struct Turn: Identifiable, Sendable {
        public let id = UUID()
        public let question: String
        public let period: String?
        public let answer: String
        public let sources: [MeaningEngine.Match]
        /// When present, source 1 is the decision note and the remaining sources were saved later.
        public let decisionSentence: String?
    }

    public private(set) var turns: [Turn] = []
    private var matches: [MeaningEngine.Match] = []
    private var offset = 0
    private var dates: Range<Date>?
    private var period: String?
    private var topic = ""

    public init() {}

    public mutating func ask(_ input: String, in book: Notebook, engine: MeaningEngine,
                             now: Date = Date(), calendar: Calendar = .current) {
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
            let query = RecallQuery(question, now: now, calendar: calendar)
            if query.invalidPeriod {
                matches = []
                topic = ""
                dates = nil
                period = nil
                turns.append(Turn(question: question, period: nil,
                                  answer: "Try one time period, such as last month or March 2024.", sources: [], decisionSentence: nil))
                return
            }
            dates = query.dates
            period = query.label
            if query.dates == nil {
                topic = query.topic
            } else if !["", "what about", "how about", "and"].contains(query.topic) {
                // Keep short subjects like “AI” searchable. Only known date-only requests
                // can list every passage in a period.
                let dateOnly = ["what did i save", "what did i write", "what did i record",
                                "what was saved", "what did i capture", "show my memories", "show memories"]
                topic = dateOnly.contains(query.topic) ? "" : query.topic
            }
            matches = engine.matches(topic, in: book, dates: query.dates)
        }
        let available = matches.filter { hit in
            book.entry(hit.id) == hit.entry && (hit.reflection.map { book.links.contains($0) } ?? true)
        }
        if why, let evidence = DecisionEvidence.review(topic: topic, matches: available, book: book, dates: dates) {
            matches = evidence.sources
            offset = matches.count
            turns.append(Turn(question: question, period: period, answer: evidence.answer,
                              sources: evidence.sources, decisionSentence: evidence.sentence))
            return
        }
        let sources: [MeaningEngine.Match]
        let answer: String
        if available.isEmpty {
            sources = []
            answer = period == nil
                ? "I couldn’t find supporting passages. Try a name or a phrase from a memory."
                : "No matching passages were saved in this period. Try a different date or topic."
        } else if when || normalized == "which came first" {
            let dated = available.sorted { $0.savedAt < $1.savedAt }
            let last = words.contains("latest")
            let hit = dated[last ? dated.count - 1 : 0]
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateStyle = .long
            let date = formatter.string(from: hit.savedAt)
            let label = last ? "latest" : "earliest"
            answer = "The \(label) match was saved on \(date) [1]. The event itself may have happened earlier."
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
        turns.append(Turn(question: question, period: period, answer: answer, sources: sources, decisionSentence: nil))
    }
}
