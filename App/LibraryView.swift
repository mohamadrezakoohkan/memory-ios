import MemoryCore
import SwiftUI

struct LibraryView: View {
    let journal: Journal
    @State private var selection: UUID?
    @State private var visibility: NavigationSplitViewVisibility = .all
    @State private var column: NavigationSplitViewColumn = .sidebar
    @State private var query = ""
    @State private var composing = false
    @State private var loadFailed = false

    var body: some View {
        Group {
            if journal.isReady {
                library
            } else if loadFailed {
                ContentUnavailableView {
                    Label("Couldn’t open your memories", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Check available storage and try again.")
                } actions: {
                    Button("Try again") { Task { await load() } }
                }
            } else {
                ProgressView("Opening memories…")
            }
        }
        .task { await load() }
    }

    private func load() async {
        loadFailed = false
        do { try await journal.load() } catch { loadFailed = true }
    }

    private func open(_ id: UUID) {
        query = ""
        selection = id
        column = .detail
    }

    private var library: some View {
        let results = journal.notebook.search(query)
        return NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $column) {
            List(selection: $selection) {
                ForEach(results) { entry in
                    NavigationLink(value: entry.id) {
                        EntryRow(entry: entry, count: journal.notebook.links(for: entry.id).count)
                    }
                    .accessibilityIdentifier("memory-row")
                }
            }
            .overlay {
                if journal.notebook.entries.isEmpty {
                    ContentUnavailableView {
                        Label("What’s worth remembering?", systemImage: "book.pages")
                    } description: {
                        Text("Start with a sentence. Connections can come later.")
                    } actions: {
                        Button("Write a memory") { composing = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Memories")
            #if os(iOS)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search memories")
            #else
            .searchable(text: $query, placement: .sidebar, prompt: "Search memories")
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New memory", systemImage: "square.and.pencil") { composing = true }
                        .keyboardShortcut("m", modifiers: [.command, .shift])
                        .accessibilityIdentifier("new-memory")
                }
            }
        } detail: {
            if let selection, let entry = journal.notebook.entry(selection) {
                EntryDetail(journal: journal, entry: entry, open: open)
                    .id(entry.id)
            } else {
                ContentUnavailableView {
                    Label("Memory", systemImage: "circle.hexagongrid")
                } description: {
                    Text("Choose a memory to read it and follow its connections.")
                }
            }
        }
        .sheet(isPresented: $composing) {
            CaptureSheet(journal: journal, onSave: open)
        }
    }
}

private struct EntryRow: View {
    let entry: Entry
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(verbatim: entry.text)
                .font(.system(.body, design: .serif))
                .lineLimit(2)
            HStack {
                Text(entry.capturedAt, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                Spacer()
                if count > 0 { Label("\(count)", systemImage: "link") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }
}
