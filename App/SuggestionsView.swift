import MemoryCore
import SwiftUI

struct SuggestionsView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @AppStorage("suggestions.dismissed") private var hidden = ""
    @State private var choices: [ProposedLink]?
    @State private var failed = false
    @State private var linked = false

    private var excluded: Set<String> { Set(hidden.split(separator: ",").map(String.init)) }

    var body: some View {
        Group {
            if let choices {
                let visible = choices.filter { !excluded.contains($0.id) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if linked {
                            Label("Connection saved", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green).accessibilityIdentifier("suggestion-saved")
                        }
                        if let pair = visible.first {
                            Label("Possible connection", systemImage: "sparkles").font(.headline)
                            Text(verbatim: pair.reason).foregroundStyle(.secondary)
                            OriginalButton(entry: pair.first, open: open)
                            OriginalButton(entry: pair.second, open: open)
                            HStack {
                                Button("Link memories") { accept(pair) }
                                    .buttonStyle(.borderedProminent)
                                    .accessibilityIdentifier("accept-pair")
                                Spacer()
                                Button("Dismiss") {
                                    hidden = excluded.union([pair.id]).sorted().joined(separator: ",")
                                    linked = false
                                }
                                .accessibilityIdentifier("dismiss-pair")
                            }
                            .disabled(journal.isBusy)
                        } else {
                            Text("No more suggestions").font(.headline)
                        }
                        Text("Compares your latest 100 originals locally. Similar wording can express opposite views.")
                            .font(.footnote).foregroundStyle(.secondary)
                        if !hidden.isEmpty {
                            Button("Show dismissed pairs") { hidden = "" }
                                .accessibilityIdentifier("reset-pairs")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
            } else { ProgressView() }
        }
        .navigationTitle("Suggested connections")
        .task(id: journal.notebook) {
            let book = journal.notebook
            choices = nil
            let result = await Task.detached { MeaningEngine().suggestions(in: book) }.value
            if !Task.isCancelled { choices = result }
        }
        .alert("Couldn’t save this connection", isPresented: $failed) { Button("OK") {} }
    }

    private func accept(_ pair: ProposedLink) {
        Task {
            do {
                try await journal.connect(pair.first.id, to: pair.second.id, reflection: "")
                linked = true
            } catch { failed = true }
        }
    }
}

struct OriginalButton: View {
    let entry: Entry
    let open: (UUID) -> Void

    var body: some View {
        Button { open(entry.id) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Original").bold()
                    Text(entry.capturedAt, style: .date)
                    Spacer()
                    Image(systemName: "chevron.right")
                }.font(.caption).foregroundStyle(.secondary)
                Text(verbatim: entry.text).font(.system(.body, design: .serif))
                    .multilineTextAlignment(.leading).lineLimit(4)
            }
            .padding(12)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("open-source")
    }
}
