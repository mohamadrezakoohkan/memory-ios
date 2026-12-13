import MemoryCore
import SwiftUI

struct ExploreView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationStack {
            List {
                Section("Find") {
                    NavigationLink {
                        AskView(journal: journal, open: reveal)
                    } label: { destination("Ask Memory", "Ask a question and check its sources", "quote.bubble") }
                    .accessibilityIdentifier("show-ask")
                    NavigationLink {
                        MeaningView(journal: journal, open: reveal)
                    } label: { destination("Search by meaning", "Find a note without the exact words", "text.magnifyingglass") }
                    .accessibilityIdentifier("show-meaning")
                }
                Section("Reflect") {
                    NavigationLink {
                        SuggestionsView(journal: journal, open: reveal)
                    } label: { destination("Suggested connections", "Compare two memories you could link", "link") }
                    .accessibilityIdentifier("show-suggestions")
                    NavigationLink {
                        PatternsView(journal: journal, open: reveal)
                    } label: { destination("Thinking patterns", "Revisit recurring thoughts over time", "point.3.connected.trianglepath.dotted") }
                    .accessibilityIdentifier("show-patterns")
                    NavigationLink {
                        ImagineView(journal: journal, open: reveal)
                    } label: { destination("Imagine", "Turn two memories into a new idea", "lightbulb") }
                    .accessibilityIdentifier("show-imagine")
                }
                Section("Notebook") {
                    NavigationLink {
                        InboxView(journal: journal)
                    } label: { destination("Inbox", "Review text and links from other apps", "tray") }
                    .accessibilityIdentifier("show-inbox")
                    NavigationLink {
                        SyncView(journal: journal)
                    } label: { destination("Sync devices", "Review changes in a private folder", "arrow.triangle.2.circlepath") }
                    .accessibilityIdentifier("show-sync")
                }
            }
            .scrollContentBackground(.hidden)
            .background(JournalStyle(scheme).paper)
            .navigationTitle("Explore")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("close-explore")
                }
            }
        }
        #if os(macOS)
        .frame(width: 520, height: 500)
        #endif
    }

    private func destination(_ title: LocalizedStringKey, _ hint: LocalizedStringKey, _ symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 26)
                .foregroundStyle(JournalStyle(scheme).ink)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium))
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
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
