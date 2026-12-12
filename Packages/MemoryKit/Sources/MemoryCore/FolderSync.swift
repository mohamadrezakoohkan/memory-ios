import Foundation

/// Every installation owns one file. Different devices never update the same file.
public struct FolderSync: Sendable {
    private struct Replica: Codable {
        let version: Int
        let archive: Data
        let removedEntries: Set<UUID>
        let removedLinks: Set<UUID>
    }

    private let baseline: Notebook
    private let destination: URL
    private let previousData: Data?
    private let publication: Data
    public let additions: NotebookImport
    public let removedEntries: Set<UUID>
    public let removedLinks: Set<UUID>
    public let total: Int
    public let publishedRemovals: Int

    public init(folder: URL, device: UUID, local: Notebook) throws {
        baseline = local
        let own = folder.appendingPathComponent(device.uuidString + ".memorysync")
        destination = own
        var replicas: [Notebook] = []
        var deleted = Set<UUID>()
        var unlinked = Set<UUID>()
        var prior: Data?
        let originals = Set(local.entries.map(\.id))
        let connections = Set(local.links.map(\.id))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension == "memorysync" {
            guard UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil,
                  try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]).isRegularFile == true,
                  try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
            else { throw ImportError.invalidArchive }
            let data = try Data(contentsOf: file)
            let replica = try JSONDecoder().decode(Replica.self, from: data)
            guard replica.version == 1 else { throw ImportError.unsupportedVersion }
            let source = try NotebookImport(data: replica.archive, current: Notebook(), referenceDates: true)
            deleted.formUnion(replica.removedEntries)
            unlinked.formUnion(replica.removedLinks)
            if file.lastPathComponent == own.lastPathComponent {
                prior = data
                // Only infer local removals for IDs we previously published to this folder.
                deleted.formUnion(Set(source.entries.map(\.id)).subtracting(originals))
                unlinked.formUnion(Set(source.links.map(\.id)).subtracting(connections))
            } else {
                replicas.append(Notebook(entries: source.entries, links: source.links))
            }
        }
        previousData = prior
        publishedRemovals = deleted.count + unlinked.count
        func surviving(_ book: Notebook) -> Notebook {
            Notebook(entries: book.entries.filter { !deleted.contains($0.id) }, links: book.links.filter {
                !unlinked.contains($0.id) && !deleted.contains($0.first) && !deleted.contains($0.second)
            })
        }
        let kept = surviving(local)
        removedEntries = originals.intersection(deleted)
        removedLinks = connections.subtracting(kept.links.map(\.id))
        var merged = kept
        for replica in replicas {
            let delta = try NotebookImport(data: surviving(replica).archiveJSON(referenceDates: true), current: merged, referenceDates: true)
            merged = Notebook(entries: merged.entries + delta.entries, links: merged.links + delta.links)
        }
        total = merged.entries.count
        let archive = try merged.archiveJSON(referenceDates: true)
        additions = try NotebookImport(data: archive, current: kept, referenceDates: true)
        publication = try JSONEncoder().encode(Replica(version: 1, archive: archive,
                                                       removedEntries: deleted, removedLinks: unlinked))
    }

    public func validate(against book: Notebook) throws {
        guard baseline == book else { throw ImportError.stalePreview }
    }

    func publish() throws {
        let exists = FileManager.default.fileExists(atPath: destination.path)
        let current = exists ? try Data(contentsOf: destination) : nil
        guard current == previousData else { throw ImportError.stalePreview }
        try publication.write(to: destination, options: .atomic)
    }
}
