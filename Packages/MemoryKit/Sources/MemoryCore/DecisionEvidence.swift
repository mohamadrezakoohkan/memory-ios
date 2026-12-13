import Foundation

/// A decision note is evidence of what was written. Its timestamp is never treated
/// as the date the person actually made the decision.
struct DecisionEvidence {
    typealias Match = MeaningEngine.Match
    let answer: String
    let sources: [Match]
    let sentence: String?

    private static let decisionWords: Set<String> = [
        "decide", "decided", "decision", "choose", "chose", "choice", "opt", "opted"
    ]

    private static func subject(_ text: String) -> Set<String> {
        let terms = MeaningEngine.terms(text).subtracting(decisionWords)
            .subtracting(["make", "made", "write", "wrote", "reason", "reasons", "our"])
        let ignored: Set<Substring> = ["we", "my", "me", "us", "an", "to", "of", "at", "on", "in", "it", "or", "do", "is", "by"]
        let short = text.lowercased().split { !$0.isLetter && !$0.isNumber }
            .filter { $0.count == 2 && !ignored.contains($0) }
        return MeaningEngine.canonicalTerms(terms).union(short.map(String.init))
    }

    static func review(topic: String, matches: [Match], book: Notebook, dates: Range<Date>?) -> Self? {
        let negated = topic.lowercased().split { !$0.isLetter }.contains("not")
        let explicit = !MeaningEngine.terms(topic).isDisjoint(with: decisionWords)
        let focus = subject(topic)
        guard !focus.isEmpty else {
            guard explicit else { return nil }
            return Self(answer: "Which decision do you mean? Add a subject or action.", sources: [], sentence: nil)
        }

        // A shared word like "decided" or an embedding match alone cannot establish
        // which decision a person meant. Match the action before its explanation.
        let candidates = matches.compactMap { hit -> (Match, String, Bool)? in
            guard hit.reflection == nil else { return nil }
            let passages = sentences(in: hit.passage)
            for (index, sentence) in passages.enumerated() {
                guard let action = decisionAction(String(sentence)) else { continue }
                let parts = reasonParts(action)
                let actionNegated = parts.action.split { !$0.isLetter }.prefix(3).contains("not")
                if negated == actionNegated, focus.isSubset(of: subject(parts.action)) {
                    if !parts.hasReason, index + 1 < passages.count {
                        let next = passages[index + 1]
                        let markers = ["my reason was ", "our reason was ", "the reason was ", "because "]
                        if markers.contains(where: { next.lowercased().hasPrefix($0) }) {
                            return (hit, String(hit.passage[sentence.startIndex..<next.endIndex]), true)
                        }
                    }
                    return (hit, String(sentence), parts.hasReason)
                }
            }
            return nil
        }

        guard let (note, sentence, hasReason) = candidates.first else {
            guard explicit else { return nil }
            let context = matches.filter { focus.isSubset(of: subject($0.passage)) }
            return Self(answer: "I couldn’t find a matching decision note. I can’t establish the original reason.",
                        sources: Array(context.prefix(3)), sentence: nil)
        }
        guard candidates.count == 1 else {
            return Self(answer: "Several notes describe that choice. Add a month or more detail to narrow it down.",
                        sources: candidates.prefix(3).map { $0.0 }, sentence: nil)
        }

        // Scan actual links, even when the reflection never repeats the topic.
        // Keep the citation on the decision end regardless of UUID ordering.
        var later = book.links(for: note.id).compactMap { link -> Match? in
            guard link.createdAt > note.savedAt, dates?.contains(link.createdAt) != false,
                  !link.reflection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let id = link.other(than: note.id), let other = book.entry(id), other.idea == nil else { return nil }
            return Match(entry: note.entry, reflection: link, reason: "Linked to the decision note", score: note.score)
        }
        later += matches.filter { hit in
            guard hit.reflection == nil, hit.savedAt > note.savedAt,
                  focus.isSubset(of: subject(hit.passage)) else { return false }
            let text = hit.passage.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            return ["looking back", "in hindsight", "in retrospect"].contains { text.hasPrefix($0) }
        }
        later.sort { lhs, rhs in
            if lhs.savedAt != rhs.savedAt { return lhs.savedAt < rhs.savedAt }
            return (lhs.reflection?.id ?? lhs.id).uuidString < (rhs.reflection?.id ?? rhs.id).uuidString
        }
        let answer = hasReason
            ? "The decision note gives a reason [1]."
            : "I found the decision [1], but couldn’t establish the reason from that note."
        return Self(answer: answer, sources: [note] + later, sentence: sentence)
    }

    // Keep indices into the original for verbatim quotes spanning sentence boundaries.
    private static func sentences(in text: String) -> [Substring] {
        var result: [Substring] = []
        var start = text.startIndex
        for index in text.indices {
            let character = text[index]
            if start == index && character.isWhitespace {
                start = text.index(after: index)
            } else if character.isNewline || ".!?".contains(character) {
                let end = character.isNewline ? index : text.index(after: index)
                result.append(text[start..<end])
                start = text.index(after: index)
            }
        }
        if start < text.endIndex { result.append(text[start...]) }
        return result
    }

    private static func decisionAction(_ sentence: String) -> String? {
        guard !sentence.hasSuffix("?") else { return nil }
        let text = sentence.lowercased().replacingOccurrences(of: "’", with: "'")
        let prefixes = ["i decided ", "we decided ", "i chose ", "we chose ", "i opted ", "we opted ",
                        "i've decided ", "we've decided ", "i have decided ", "we have decided ",
                        "i made the decision ", "we made the decision "]
        guard let prefix = prefixes.first(where: { text.hasPrefix($0) }) else { return nil }
        return String(text.dropFirst(prefix.count))
    }

    private static func reasonParts(_ action: String) -> (action: String, hasReason: Bool) {
        let markers = [" because ", " so that ", " due to ", " in order to "]
        guard let range = markers.compactMap({ action.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound })
        else { return (action, false) }
        let choice = String(action[..<range.lowerBound])
        let explanation = action[range.upperBound...]
        return (choice, !choice.hasSuffix(" not") && explanation.contains { $0.isLetter || $0.isNumber })
    }
}
