import Foundation

public enum ImportError: Error, Equatable {
    case unsupportedVersion, invalidArchive, conflict, stalePreview
}

/// A validated, additive change set bound to the notebook that was previewed.
public struct NotebookImport: Sendable, Identifiable {
    public let id = UUID()
    public let entries: [Entry]
    public let links: [Connection]
    public let skipped: Int
    public var isEmpty: Bool { entries.isEmpty && links.isEmpty }
    private let baseline: Notebook

    private struct Header: Decodable { let formatVersion: Int }

    private struct Archive: Decodable {
        struct Original: Decodable {
            let id: UUID
            let text: String
            let capturedAt: Double
            let attachment: Attachment?
            let idea: IdeaOrigin?
        }
        struct Link: Decodable {
            let id, first, second: UUID
            let reflection: String
            let createdAt: Double
        }
        let entries: [Original]
        let connections: [Link]
    }

    private struct Pair: Hashable {
        let first, second: UUID

        init(_ link: Connection) {
            first = link.first
            second = link.second
        }
    }

    public init(data: Data, current: Notebook) throws {
        try self.init(data: data, current: current, referenceDates: false)
    }

    init(data: Data, current: Notebook, referenceDates: Bool) throws {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else {
            throw ImportError.invalidArchive
        }
        guard [1, 2, 3].contains(header.formatVersion) else { throw ImportError.unsupportedVersion }
        guard let archive = try? decoder.decode(Archive.self, from: data) else {
            throw ImportError.invalidArchive
        }

        // Validate the file independently. A local entry cannot repair a broken archive.
        var ids = Set<UUID>()
        var linkIDs = Set<UUID>()
        var pairs = Set<Pair>()
        var additions: [Entry] = []
        var connections: [Connection] = []
        var originals: [UUID: Entry] = [:]
        var existing: [UUID: Connection] = [:]
        for entry in current.entries { originals[entry.id] = entry }
        for link in current.links { existing[link.id] = link }
        let occupied = Set(current.links.map(Pair.init))

        for row in archive.entries {
            guard ids.insert(row.id).inserted, header.formatVersion >= 2 || row.attachment == nil,
                  header.formatVersion == 3 || row.idea == nil,
                  let entry = try? Entry(id: row.id, text: row.text, capturedAt: Self.date(row.capturedAt, referenceDates), attachment: row.attachment, idea: row.idea)
            else { throw ImportError.invalidArchive }
            if let saved = originals[row.id] {
                // Compare at the export's Unix precision, without normalizing Unicode.
                guard saved.idea == row.idea, saved.attachment == row.attachment, saved.text.utf8.elementsEqual(row.text.utf8),
                      (referenceDates ? saved.capturedAt.timeIntervalSinceReferenceDate : saved.capturedAt.timeIntervalSince1970) == row.capturedAt
                else { throw ImportError.conflict }
            } else {
                additions.append(entry)
            }
        }
        for row in archive.connections {
            guard linkIDs.insert(row.id).inserted,
                  ids.contains(row.first), ids.contains(row.second),
                  let link = try? Connection(id: row.id, from: row.first, to: row.second,
                                             reflection: row.reflection, createdAt: Self.date(row.createdAt, referenceDates)),
                  pairs.insert(Pair(link)).inserted
            else { throw ImportError.invalidArchive }
            if let saved = existing[row.id] {
                guard Pair(saved) == Pair(link), saved.reflection.utf8.elementsEqual(row.reflection.utf8),
                      (referenceDates ? saved.createdAt.timeIntervalSinceReferenceDate : saved.createdAt.timeIntervalSince1970) == row.createdAt
                else { throw ImportError.conflict }
            } else {
                guard !occupied.contains(Pair(link)) else { throw ImportError.conflict }
                connections.append(link)
            }
        }
        baseline = current
        entries = additions
        links = connections
        skipped = ids.count + linkIDs.count - additions.count - connections.count
    }

    public func validate(against notebook: Notebook) throws {
        guard baseline == notebook else { throw ImportError.stalePreview }
    }

    private static func date(_ seconds: Double, _ referenceDates: Bool) throws -> Date {
        let date = referenceDates ? Date(timeIntervalSinceReferenceDate: seconds) : Date(timeIntervalSince1970: seconds)
        guard date >= .distantPast, date <= .distantFuture else { throw ImportError.invalidArchive }
        return date
    }
}
