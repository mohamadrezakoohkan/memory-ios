import MemoryCore
import SwiftUI

struct LibraryView: View {
    let journal: Journal
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var searching = false
    #endif

    private var compact: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }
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
                    if compact {
                        welcome
                    } else {
                        Text("No memories yet").foregroundStyle(.secondary)
                    }
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Memories")
            #if os(iOS)
            .searchable(text: $query, isPresented: $searching,
                        placement: .navigationBarDrawer(displayMode: .always), prompt: "Search memories")
            .onChange(of: selection) { _, selected in
                if selected != nil { searching = false }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) { composeButton }
            }
            #else
            .searchable(text: $query, placement: .sidebar, prompt: "Search memories")
            .safeAreaInset(edge: .bottom) {
                HStack { composeButton; Spacer() }
                    .padding(12)
                    .background(.bar)
            }
            .frame(minWidth: 250, idealWidth: 290)
            .navigationSplitViewColumnWidth(min: 250, ideal: 290, max: 420)
            #endif
        } detail: {
            if let selection, let entry = journal.notebook.entry(selection) {
                EntryDetail(journal: journal, entry: entry, open: open)
                    .id(entry.id)
            } else if journal.notebook.entries.isEmpty {
                welcome
            } else {
                ContentUnavailableView {
                    Label("Memory", systemImage: "circle.hexagongrid")
                } description: {
                    Text("Choose a memory to read it and follow its connections.")
                }
            }
        }
        #if os(iOS)
        .navigationSplitViewStyle(.balanced)
        #endif
        .sheet(isPresented: $composing) {
            CaptureSheet(journal: journal, onSave: open)
        }
    }

    private var composeButton: some View {
        Button("New memory", systemImage: "square.and.pencil") { composing = true }
            .keyboardShortcut("m", modifiers: [.command, .shift])
            .accessibilityIdentifier("new-memory")
    }

    private var welcome: some View {
        ContentUnavailableView {
            Label("What’s worth remembering?", systemImage: "book.pages")
        } description: {
            Text("Start with a sentence. Connections can come later.")
        } actions: {
            Button("Write a memory") { composing = true }
                .buttonStyle(.borderedProminent)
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
