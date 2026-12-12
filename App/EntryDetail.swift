import MemoryCore
import SwiftUI

struct EntryDetail: View {
    let journal: Journal
    let entry: Entry
    let open: (UUID) -> Void
    @State private var linking = false
    @State private var pendingRemoval: Connection?
    @State private var removeFailed = false
    @State private var confirmingDelete = false
    @State private var deleteFailed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Label("Original", systemImage: "book")
                        .font(.caption.bold()).foregroundStyle(.secondary)
                    Spacer()
                    Button("Delete memory", systemImage: "trash", role: .destructive) {
                        confirmingDelete = true
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Delete memory")
                    .accessibilityIdentifier("delete-memory")
                    .disabled(journal.isBusy)
                }
                Text(verbatim: entry.text)
                    .accessibilityIdentifier("original-text")
                    .font(.system(.title2, design: .serif))
                    .lineSpacing(6)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(entry.capturedAt, format: .dateTime.weekday().month().day().year().hour().minute())
                    .accessibilityIdentifier("captured-at")
                    .font(.subheadline).foregroundStyle(.secondary)
                if let file = entry.attachment { AttachmentPreview(file: file) }
                Divider()
                connections
            }
            .padding(24)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Memory")
        .alert("Delete this memory?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) {
                Task {
                    do { try await journal.deleteEntry(entry.id) } catch { deleteFailed = true }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the original, all its connections and their reflections. Other memories will stay. This cannot be undone.")
        }
        .alert("Couldn’t delete this memory", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try again.")
        }
        .sheet(isPresented: $linking) {
            LinkSheet(journal: journal, source: entry)
        }
        .alert("Remove this connection?", isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { link in
            Button("Remove", role: .destructive) {
                Task {
                    do { try await journal.unlink(link.id) } catch { removeFailed = true }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This deletes the link and its reflection. Both original memories will stay.")
        }
        .alert("Couldn’t remove the connection", isPresented: $removeFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    @ViewBuilder private var connections: some View {
        let links = journal.notebook.links(for: entry.id)
        let canLink = !journal.notebook.candidates(for: entry.id).isEmpty
        HStack {
            Text("Connections").font(.headline)
            Spacer()
            Button("Link memory", systemImage: "link") { linking = true }
                .disabled(!canLink || journal.isBusy)
                .accessibilityIdentifier("link-memory")
        }
        if links.isEmpty {
            Text(canLink ? "Link a related memory and record what connects them."
                         : "Save another memory to make your first connection.")
                .foregroundStyle(.secondary)
        }
        ForEach(links) { link in
            if let id = link.other(than: entry.id), let related = journal.notebook.entry(id) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        Button { open(id) } label: {
                            Label {
                                Text(verbatim: related.text).lineLimit(3).multilineTextAlignment(.leading)
                            } icon: { Image(systemName: "arrow.up.forward") }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("follow-link")
                        .accessibilityHint("Open linked memory")
                        Spacer()
                        Button("Remove connection", systemImage: "minus.circle") {
                            pendingRemoval = link
                        }
                        .accessibilityIdentifier("remove-link")
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(journal.isBusy)
                    }
                    Divider()
                    Text(link.reflection.isEmpty ? "Linked" : "Reflection")
                        .font(.caption.bold()).foregroundStyle(.secondary)
                    if !link.reflection.isEmpty {
                        Text(verbatim: link.reflection).textSelection(.enabled)
                            .accessibilityIdentifier("reflection-text")
                    }
                    Text(link.createdAt, format: .dateTime.month().day().year().hour().minute())
                        .accessibilityIdentifier("linked-at")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding()
                .background(.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}
