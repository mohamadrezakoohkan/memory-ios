import MemoryCore
import SwiftUI

struct LibraryView: View {
    let journal: Journal
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    private var style: JournalStyle { JournalStyle(scheme) }
    private var isEmpty: Bool { journal.notebook.entries.isEmpty }
    @State private var exploring = false
    @State private var browsingDates = false
    @State private var selectedDay: Date?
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
    @State private var reviewingExport = false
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
        .tint(style.ink)
        .task { await load() }
        .onChange(of: journal.notebook.entries) { _, entries in
            if let day = selectedDay, !entries.contains(where: { calendar.isDate($0.capturedAt, inSameDayAs: day) }) {
                selectedDay = nil
            }
            // A different window may have deleted the selected original.
            guard let id = selection, !entries.contains(where: { $0.id == id }) else { return }
            selection = nil
            column = .sidebar
        }
    }

    private func load() async {
        loadFailed = false
        do { try await journal.load() } catch { loadFailed = true }
    }

    private func open(_ id: UUID) {
        query = ""
        if let day = selectedDay, let entry = journal.notebook.entry(id),
           !calendar.isDate(entry.capturedAt, inSameDayAs: day) {
            selectedDay = nil
        }
        selection = id
        column = .detail
    }

    private var library: some View {
        let results = journal.notebook.search(query, on: selectedDay, calendar: calendar)
        return NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $column) {
            Group {
                if isEmpty && compact {
                    FirstMemory { composing = true }
                } else {
                    entries(results)
                }
            }
            .background(style.paper.ignoresSafeArea())
            .navigationTitle("Memories")
            #if os(iOS)
            .toolbarBackground(style.paper, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { exploreButton }
                ToolbarItem(placement: .topBarTrailing) { files }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !isEmpty && !searching {
                    WriteButton { composing = true }
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(style.paper)
                }
            }
            #else
            .safeAreaInset(edge: .bottom) {
                HStack {
                    if !isEmpty {
                        Button("New memory", systemImage: "square.and.pencil") { composing = true }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut("m", modifiers: [.command, .shift])
                            .accessibilityIdentifier("new-memory")
                    }
                    Spacer()
                    files
                }
                .padding(12)
                .background(.bar)
            }
            .frame(minWidth: 250, idealWidth: 290)
            .navigationSplitViewColumnWidth(min: 250, ideal: 290, max: 420)
            #endif
        } detail: {
            Group {
                if let selection, let entry = journal.notebook.entry(selection) {
                    EntryDetail(journal: journal, entry: entry, open: open)
                        .id(entry.id)
                } else if isEmpty {
                    FirstMemory { composing = true }
                } else if let result = results.first {
                    readingPrompt(result)
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
            .background(style.paper.ignoresSafeArea())
        }
        #if os(iOS)
        .navigationSplitViewStyle(.balanced)
        #endif
        .sheet(isPresented: $exploring) {
            ExploreView(journal: journal, open: open)
        }
        .sheet(isPresented: $browsingDates) {
            TimelineView(notebook: journal.notebook, selectedDay: selectedDay) { day in
                selectedDay = day
                if let day, let id = selection, let entry = journal.notebook.entry(id),
                   !calendar.isDate(entry.capturedAt, inSameDayAs: day) {
                    selection = nil
                    column = .sidebar
                }
            }
        }
        .sheet(isPresented: $reviewingExport) {
            ExportView(journal: journal)
        }
        .sheet(isPresented: $composing) {
            CaptureSheet(journal: journal, onSave: open)
        }
    }

    private func entries(_ results: [Notebook.SearchResult]) -> some View {
        List(selection: $selection) {
            if query.isEmpty && selectedDay == nil {
                let sections = Dictionary(grouping: results) { calendar.startOfDay(for: $0.entry.capturedAt) }
                ForEach(sections.keys.sorted(by: >), id: \.self) { day in
                    Section {
                        rows(sections[day] ?? [])
                    } header: {
                        dayLabel(day).font(.subheadline.weight(.semibold))
                            .foregroundStyle(style.ink)
                            .textCase(nil)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .listRowBackground(style.paper)
                }
            } else {
                // Keep search ranking intact, including matches from other days.
                rows(results)
            }
        }
        #if os(iOS)
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $query, isPresented: $searching,
                    placement: .navigationBarDrawer(displayMode: .always), prompt: "Memories and reflections")
        .onChange(of: selection) { _, selected in
            if selected != nil { searching = false }
        }
        #else
        .searchable(text: $query, placement: .sidebar, prompt: "Memories and reflections")
        #endif
        .overlay {
            if isEmpty {
                Text("Your memories will appear here.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(24)
            } else if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            #if os(macOS)
            timelineBar
            #else
            if !isEmpty && !searching { timelineBar }
            #endif
        }
    }

    private func rows(_ results: [Notebook.SearchResult]) -> some View {
        ForEach(results) { result in
            NavigationLink(value: result.id) {
                EntryRow(result: result, showDate: !query.isEmpty)
            }
            .accessibilityIdentifier("memory-row")
            #if os(iOS)
            .listRowBackground(result.id == selection && !compact ? style.wash : style.paper)
            #endif
        }
    }

    private func dayLabel(_ day: Date) -> Text {
        if calendar.isDateInToday(day) { return Text("Today") }
        if calendar.isDateInYesterday(day) { return Text("Yesterday") }
        return Text(day, format: .dateTime.month(.abbreviated).day().year())
    }

    private var timelineBar: some View {
        HStack(spacing: 8) {
            if !isEmpty {
                Button { browsingDates = true } label: {
                    Label {
                        if let day = selectedDay {
                            Text(day, format: .dateTime.month(.abbreviated).day().year())
                        } else {
                            Text("Timeline")
                        }
                    } icon: { Image(systemName: "calendar") }
                    .frame(minHeight: 44)
                }
                .accessibilityIdentifier("timeline-button")
            }
            Spacer(minLength: 0)
            if selectedDay != nil {
                Button("All dates") { selectedDay = nil }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("clear-day")
            } else {
                #if os(macOS)
                exploreButton
                #else
                if !isEmpty {
                    let count = journal.notebook.entries.count
                    Group {
                        if count == 1 { Text("1 memory") }
                        else { Text("\(count) memories") }
                    }
                    .font(.subheadline).foregroundStyle(.secondary)
                }
                #endif
            }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16)
        .background(style.paper)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var files: some View {
        NotebookFiles(journal: journal, didImport: {
            query = ""
            selectedDay = nil
        }, export: { reviewingExport = true })
    }

    private var exploreButton: some View {
        Button { exploring = true } label: {
            Label("Explore", systemImage: "square.grid.2x2")
                .labelStyle(.titleAndIcon)
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("explore-library")
    }

    private func readingPrompt(_ result: Notebook.SearchResult) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                MemoryPrint()
                VStack(spacing: 10) {
                    Text(query.isEmpty ? "Most recent" : "First match")
                        .font(.headline).foregroundStyle(style.ink)
                    Text(verbatim: result.entry.displayText)
                        .font(.system(.title, design: .serif))
                        .lineLimit(4)
                    Text(result.entry.capturedAt, style: .date)
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Button("Open memory", systemImage: "arrow.up.forward") { open(result.id) }
                    .buttonStyle(.bordered).controlSize(.large)
                    .accessibilityIdentifier("open-recent")
            }
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center)
        .scrollBounceBehavior(.basedOnSize)
    }
}

private struct EntryRow: View {
    let result: Notebook.SearchResult
    let showDate: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if result.entry.idea != nil {
                Label("Imagined", systemImage: "lightbulb")
                    .font(.caption.bold()).foregroundStyle(.secondary)
            }
            Text(verbatim: result.entry.text)
                .font(.system(.title3, design: .serif))
                .multilineTextAlignment(.leading)
                .lineLimit(3)
            if let excerpt = result.reflectionExcerpt {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Reflection", systemImage: "quote.bubble")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Text(verbatim: excerpt)
                        .font(.subheadline)
                        .lineLimit(3)
                }
                .padding(.leading, 9)
                .overlay(alignment: .leading) {
                    Capsule().fill(JournalStyle(scheme).ink.opacity(0.7)).frame(width: 2)
                }
            }
            HStack {
                if showDate {
                    Text(result.entry.capturedAt, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                } else {
                    Text(result.entry.capturedAt, style: .time)
                }
                Spacer()
                if result.entry.attachment != nil { Image(systemName: "paperclip").accessibilityLabel("Attachment") }
                if result.connectionCount > 0 { Label("\(result.connectionCount)", systemImage: "link") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 10)
    }
}
