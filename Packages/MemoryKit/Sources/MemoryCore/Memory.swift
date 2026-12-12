import Foundation

public struct Entry: Identifiable, Equatable, Sendable, Encodable {
    public let id: UUID
    public let text: String
    public let capturedAt: Date

    public let attachment: Attachment?
    public let idea: IdeaOrigin?

    public init(id: UUID, text: String, capturedAt: Date, attachment: Attachment? = nil,
                idea: IdeaOrigin? = nil) throws {
        if let idea {
            guard idea.first != idea.second, idea.first != id, idea.second != id, attachment == nil
            else { throw ImportError.invalidArchive }
        }
        self.idea = idea
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw JournalError.emptyEntry
        }
        self.id = id
        self.attachment = attachment
        self.text = text
        self.capturedAt = capturedAt
    }
}

public struct Connection: Identifiable, Equatable, Sendable, Encodable {
    public let id: UUID
    public let first: UUID
    public let second: UUID
    public let reflection: String
    public let createdAt: Date

    public init(id: UUID, from: UUID, to: UUID, reflection: String, createdAt: Date) throws {
        guard from != to else { throw JournalError.selfLink }
        // Both directions describe the same pair, including in the database.
        (first, second) = from.uuidString < to.uuidString ? (from, to) : (to, from)
        self.id = id
        self.reflection = reflection
        self.createdAt = createdAt
    }

    public func other(than id: UUID) -> UUID? {
        if first == id { return second }
        if second == id { return first }
        return nil
    }
}

public enum JournalError: Error, Equatable {
    case invalidAttachment, emptyEntry, selfLink, duplicateLink, missingEntry, missingLink, busy
}

public struct Notebook: Equatable, Sendable {
    public let entries: [Entry]
    public let links: [Connection]

    public init(entries: [Entry] = [], links: [Connection] = []) {
        self.entries = entries
        self.links = links
    }

    public func entry(_ id: UUID) -> Entry? {
        entries.first { $0.id == id }
    }

    public func links(for id: UUID) -> [Connection] {
        links.filter { $0.other(than: id) != nil }
    }

    public func candidates(for id: UUID) -> [Entry] {
        let linked = Set(links.compactMap { $0.other(than: id) })
        return entries.filter { $0.id != id && !linked.contains($0.id) }
    }

    public struct SearchResult: Identifiable, Equatable, Sendable {
        public let entry: Entry
        public let connectionCount: Int
        /// Present only when a connection explains why this original was returned.
        public let reflectionExcerpt: String?
        public var id: UUID { entry.id }
    }

    public func search(_ query: String, on day: Date? = nil, calendar: Calendar = .current) -> [SearchResult] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var counts: [UUID: Int] = [:]
        var excerpts: [UUID: String] = [:]
        // The store returns newest links first. Keep one explanation per original.
        for link in links {
            counts[link.first, default: 0] += 1
            counts[link.second, default: 0] += 1
            guard !term.isEmpty,
                  let match = link.reflection.localizedStandardRange(of: term) else { continue }
            let excerpt = Self.excerpt(in: link.reflection, around: match)
            for id in [link.first, link.second] where excerpts[id] == nil {
                excerpts[id] = excerpt
            }
        }

        var direct: [SearchResult] = []
        var related: [SearchResult] = []
        for entry in entries {
            if let day, !calendar.isDate(entry.capturedAt, inSameDayAs: day) { continue }
            let count = counts[entry.id, default: 0]
            if term.isEmpty || entry.text.localizedStandardContains(term) || entry.attachment?.name.localizedStandardContains(term) == true {
                direct.append(SearchResult(entry: entry, connectionCount: count, reflectionExcerpt: nil))
            } else if let excerpt = excerpts[entry.id] {
                related.append(SearchResult(entry: entry, connectionCount: count, reflectionExcerpt: excerpt))
            }
        }
        return direct + related
    }

    private static func excerpt(in text: String, around match: Range<String.Index>) -> String {
        let start = text.index(match.lowerBound, offsetBy: -18, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(match.upperBound, offsetBy: 32, limitedBy: text.endIndex) ?? text.endIndex
        let snippet = text[start..<end].split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return (start == text.startIndex ? "" : "…") + snippet + (end == text.endIndex ? "" : "…")
    }
}

public enum JournalAction: Sendable {
    case load
    case restore(NotebookImport)
    case sync(FolderSync)
    case capture(Entry)
    case connect(Connection)
    case unlink(UUID)
    case deleteEntry(UUID)
}

public protocol JournalStore: Sendable {
    /// Return the consistent snapshot resulting from a successful operation.
    func perform(_ action: JournalAction) async throws -> Notebook
}
