import Foundation
import Observation

@MainActor @Observable
public final class Journal {
    public private(set) var notebook = Notebook()
    public private(set) var isReady = false
    public private(set) var isBusy = false
    private let store: any JournalStore
    private let now: () -> Date
    private let newID: () -> UUID

    public init(store: any JournalStore, now: @escaping () -> Date = Date.init,
                newID: @escaping () -> UUID = UUID.init) {
        self.store = store
        self.now = now
        self.newID = newID
    }

    public func load() async throws {
        guard !isReady, !isBusy else { return }
        try await apply(.load)
    }

    @discardableResult
    public func capture(_ text: String, attachment: Attachment? = nil) async throws -> UUID {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? attachment?.name ?? text : text
        let entry = try Entry(id: newID(), text: body, capturedAt: now(), attachment: attachment)
        try await apply(.capture(entry))
        return entry.id
    }

    public func saveIdea(_ draft: Possibility) async throws -> UUID {
        let origin = draft.origin
        guard let a = notebook.entry(origin.first), let b = notebook.entry(origin.second),
              a.idea == nil, b.idea == nil else { throw JournalError.missingEntry }
        let idea = try Entry(id: newID(), text: draft.text, capturedAt: now(), idea: origin)
        try await apply(.capture(idea))
        return idea.id
    }

    public func receive(_ item: ShareInbox.Item, from inbox: ShareInbox) async throws {
        guard try inbox.pending().contains(where: { $0.id == item.id }) else { throw JournalError.missingEntry }
        let entry = try Entry(id: item.id, text: item.text, capturedAt: item.date)
        if let prior = notebook.entry(item.id) {
            guard prior.text.utf8.elementsEqual(entry.text.utf8), prior.attachment == nil,
                  prior.capturedAt.timeIntervalSince1970 == entry.capturedAt.timeIntervalSince1970
            else { throw ImportError.conflict }
        } else {
            try await apply(.capture(entry))
        }
        try inbox.remove(item)
    }

    public func connect(_ from: UUID, to: UUID, reflection: String) async throws {
        let link = try Connection(id: newID(), from: from, to: to, reflection: reflection, createdAt: now())
        guard notebook.entry(from) != nil, notebook.entry(to) != nil else { throw JournalError.missingEntry }
        guard !notebook.links(for: from).contains(where: { $0.other(than: from) == to }) else {
            throw JournalError.duplicateLink
        }
        try await apply(.connect(link))
    }

    public func unlink(_ linkID: UUID) async throws {
        try await apply(.unlink(linkID))
    }

    public func deleteEntry(_ id: UUID) async throws {
        guard notebook.entry(id) != nil else { throw JournalError.missingEntry }
        try await apply(.deleteEntry(id))
    }

    public func restore(_ preview: NotebookImport) async throws {
        try preview.validate(against: notebook)
        guard !preview.isEmpty else { return }
        try await apply(.restore(preview))
    }

    public func synchronize(_ plan: FolderSync) async throws {
        guard !isBusy else { throw JournalError.busy }
        try plan.validate(against: notebook)
        isBusy = true
        defer { isBusy = false }
        notebook = try await store.perform(.sync(plan))
        // Publish only committed changes. A failed write is safe to retry.
        try await Task.detached { try plan.publish() }.value
    }

    private func apply(_ action: JournalAction) async throws {
        // A second window cannot publish an older snapshot over a newer write.
        guard !isBusy else { throw JournalError.busy }
        isBusy = true
        defer { isBusy = false }
        notebook = try await store.perform(action)
        isReady = true
    }
}
