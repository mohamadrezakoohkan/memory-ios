import MemoryCore
import SwiftUI

struct ExploreView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    InboxView(journal: journal)
                } label: { Label("Inbox", systemImage: "tray") }
                .accessibilityIdentifier("show-inbox")
                NavigationLink {
                    ImagineView(journal: journal, open: reveal)
                } label: { Label("Imagine", systemImage: "lightbulb") }
                .accessibilityIdentifier("show-imagine")
                NavigationLink {
                    PatternsView(journal: journal, open: reveal)
                } label: { Label("Thinking patterns", systemImage: "point.3.connected.trianglepath.dotted") }
                .accessibilityIdentifier("show-patterns")
                NavigationLink {
                    AskView(journal: journal, open: reveal)
                } label: { Label("Ask Memory", systemImage: "quote.bubble") }
                .accessibilityIdentifier("show-ask")
                NavigationLink {
                    SuggestionsView(journal: journal, open: reveal)
                } label: { Label("Suggested connections", systemImage: "link.badge.plus") }
                .accessibilityIdentifier("show-suggestions")
                NavigationLink {
                    MeaningView(journal: journal, open: reveal)
                } label: { Label("Search by meaning", systemImage: "text.magnifyingglass") }
                .accessibilityIdentifier("show-meaning")
                NavigationLink {
                    SyncView(journal: journal)
                } label: { Label("Sync devices", systemImage: "arrow.triangle.2.circlepath") }
                .accessibilityIdentifier("show-sync")
            }
            .navigationTitle("Explore")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("close-explore")
                }
            }
        }
        #if os(macOS)
        .frame(width: 520, height: 420)
        #endif
    }

    private func reveal(_ id: UUID) {
        dismiss()
        open(id)
    }
}

private struct InboxView: View {
    let journal: Journal
    @State private var pending: [ShareInbox.Item] = []
    @State private var failed = false
    @State private var inbox: ShareInbox?

    var body: some View {
        List {
            if pending.isEmpty {
                ContentUnavailableView("Inbox is empty", systemImage: "tray",
                    description: Text("Share text or a web link from another app with Save to Memory."))
                    .accessibilityIdentifier("empty-inbox")
            }
            ForEach(pending) { item in
                VStack(alignment: .leading, spacing: 12) {
                    Text(item.date, format: .dateTime).font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: item.text).font(.system(.body, design: .serif))
                        .accessibilityIdentifier("inbox-text")
                    HStack {
                        Button("Save memory") { process(item, save: true) }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("accept-share")
                        Spacer()
                        Button("Discard", role: .destructive) { process(item, save: false) }
                            .buttonStyle(.borderless)
                    }
                    .disabled(journal.isBusy)
                }
                .padding(.vertical, 8)
            }
        }
        .navigationTitle("Inbox")
        .task {
            do {
                #if DEBUG
                if let run = ProcessInfo.processInfo.environment["MEMORY_TEST_RUN"], UUID(uuidString: run) != nil {
                    let test = ShareInbox(folder: .temporaryDirectory.appending(path: "MemoryTests/\(run)/Inbox"))
                    inbox = test
                    if ProcessInfo.processInfo.environment["MEMORY_TEST_SHARE"] == "yes",
                       try test.pending().isEmpty {
                        try test.enqueue("https://example.org/orchard")
                    }
                } else { inbox = ShareInbox.shared }
                #else
                inbox = ShareInbox.shared
                #endif
                guard let inbox else { throw CocoaError(.fileReadNoPermission) }
                pending = try inbox.pending()
            } catch { failed = true }
        }
        .alert("Couldn’t update the inbox", isPresented: $failed) { Button("OK") {} }
    }

    private func process(_ item: ShareInbox.Item, save: Bool) {
        guard let inbox else { return }
        Task {
            do {
                if save { try await journal.receive(item, from: inbox) }
                else { try inbox.remove(item) }
                pending = try inbox.pending()
            } catch { failed = true }
        }
    }
}
