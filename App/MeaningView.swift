import MemoryCore
import SwiftUI

struct MeaningView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @State private var term = ""
    @State private var query = ""
    @State private var results: [MeaningEngine.Match] = []
    @State private var searching = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Describe what you remember", text: $term)
                    .focused($focused)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(search)
                    .accessibilityIdentifier("meaning-field")
                Button("Search", action: search)
                    .disabled(term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("meaning-search")
            }.padding()
            if searching {
                ProgressView().frame(maxHeight: .infinity)
            } else if results.isEmpty {
                ContentUnavailableView(query.isEmpty ? "Try a different word" : "No close matches",
                    systemImage: "text.magnifyingglass",
                    description: Text("Search originals and reflections. English meaning matches use local vocabulary and the on-device model when available."))
            } else {
                List(results) { match in
                    Button { open(match.id) } label: {
                        SourcePassage(match: match)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("meaning-match")
                }
            }
        }
        .navigationTitle("Search by meaning")
        .onChange(of: journal.notebook) { _, _ in query = ""; results = [] }
        .task(id: query) {
            guard !query.isEmpty else { searching = false; return }
            searching = true
            let book = journal.notebook, request = query
            let hits = await Task.detached { MeaningEngine().search(request, in: book) }.value
            guard !Task.isCancelled, book == journal.notebook else { return }
            results = hits
            searching = false
        }
    }

    private func search() {
        focused = false
        query = term.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct SourcePassage: View {
    let match: MeaningEngine.Match

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(match.reflection == nil ? "Original" : "Reflection").bold()
                Text(match.reflection?.createdAt ?? match.entry.capturedAt, style: .date)
                Spacer()
                Image(systemName: "chevron.right")
            }.font(.caption).foregroundStyle(.secondary)
            Text(verbatim: match.passage).font(.system(.body, design: .serif)).lineLimit(4)
            if match.reflection != nil {
                Text(verbatim: match.entry.text).font(.callout).lineLimit(2)
            }
            Text(verbatim: match.reason).font(.caption).foregroundStyle(.teal)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}
