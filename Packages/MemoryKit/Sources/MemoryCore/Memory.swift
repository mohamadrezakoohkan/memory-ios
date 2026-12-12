import Foundation

public struct Entry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let capturedAt: Date

    public init(id: UUID, text: String, capturedAt: Date) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw JournalError.emptyEntry
        }
        self.id = id
        self.text = text
        self.capturedAt = capturedAt
    }
}

public struct Connection: Identifiable, Equatable, Sendable {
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
    case emptyEntry, selfLink, duplicateLink, missingEntry, missingLink, busy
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

    public func search(_ query: String) -> [Entry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return entries }
        return entries.filter { $0.text.localizedStandardContains(term) }
    }
}

public enum JournalAction: Sendable {
    case load
    case capture(Entry)
    case connect(Connection)
    case unlink(UUID)
}

public protocol JournalStore: Sendable {
    /// Return the consistent snapshot resulting from a successful operation.
    func perform(_ action: JournalAction) async throws -> Notebook
}
