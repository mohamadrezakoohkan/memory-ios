import MemoryCore
import SwiftUI

struct PatternsView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @State private var patterns: [ThinkingPattern]?
    @State private var hidden: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let patterns {
                    if let pattern = patterns.first(where: { !hidden.contains($0.id) }) {
                        Text(pattern.contrasting == nil ? "Recurring wording" : "Possible shift")
                            .font(.headline).foregroundStyle(.teal)
                            .accessibilityIdentifier("pattern-heading")
                        Text("“\(pattern.term)” appears in \(pattern.examples.count) distinct notes across different days.")
                        Text(verbatim: pattern.prompt).font(.title3).bold()
                        if let first = pattern.examples.first {
                            OriginalButton(entry: first, open: open)
                        }
                        if let other = pattern.contrasting ?? pattern.examples.last {
                            if pattern.contrasting != nil {
                                Text("Possible counterexample").font(.caption.bold()).foregroundStyle(.secondary)
                            }
                            OriginalButton(entry: other, open: open)
                        }
                        DisclosureGroup("All supporting notes") {
                            ForEach(pattern.examples) { entry in
                                OriginalButton(entry: entry, open: open)
                            }
                        }
                        Button("Dismiss this comparison") { hidden.insert(pattern.id) }
                            .accessibilityIdentifier("dismiss-pattern")
                    } else {
                        ContentUnavailableView("No more comparisons", systemImage: "text.quote",
                            description: Text("Save distinct notes on different days. Repeated copies only count once."))
                    }
                    if !hidden.isEmpty { Button("Show dismissed comparisons") { hidden.removeAll() } }
                    Text("Based on repeated words and English phrases such as “no longer”. Only you can say what changed.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else { ProgressView() }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .navigationTitle("Thinking patterns")
        .task(id: journal.notebook) {
            patterns = nil
            let book = journal.notebook
            let results = await Task.detached { book.thinkingPatterns() }.value
            if !Task.isCancelled { patterns = results }
        }
    }
}
