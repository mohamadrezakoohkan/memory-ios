import MemoryCore
import SwiftUI

struct AskView: View {
    let journal: Journal
    let open: (UUID) -> Void
    @State private var conversation = Conversation()
    @State private var input = ""
    @State private var request: Task<Void, Never>?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Ask about your memories", text: $input)
                    .focused($focused)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("ask-field")
                    .onSubmit { ask(input) }
                Button("Ask") { ask(input) }
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("ask-submit")
            }.padding()
            if request != nil {
                ProgressView().frame(maxHeight: .infinity)
            } else if conversation.turns.isEmpty {
                ContentUnavailableView("What do you remember?", systemImage: "quote.bubble",
                    description: Text("Try “What did I write about travel last month?” Answers cite your saved passages. This conversation stays in this view."))
            } else {
                HStack {
                    Button("Earliest") { ask("Earliest") }.accessibilityIdentifier("ask-earliest")
                    Button("Why?") { ask("Why?") }.accessibilityIdentifier("ask-why")
                    Button("More") { ask("More") }
                    Spacer()
                    Button("Clear") { clear() }
                }
                .buttonStyle(.bordered).padding(.horizontal)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(conversation.turns.reversed()) { turn in
                            Text(verbatim: turn.question).font(.headline)
                            if let period = turn.period {
                                Label("Saved \(period)", systemImage: "calendar")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityIdentifier("ask-period")
                            }
                            Text(verbatim: turn.answer).accessibilityIdentifier("ask-answer")
                            if let sentence = turn.decisionSentence {
                                DecisionSources(sentence: sentence, sources: turn.sources, open: open)
                            } else {
                                citations(turn.sources)
                            }
                            Divider()
                        }
                    }.padding()
                }
                .id(conversation.turns.count)
            }
        }
        .navigationTitle("Ask Memory")
        .onChange(of: journal.notebook) { _, _ in clear() }
        .onDisappear { clear() }
    }

    private func citations(_ sources: [MeaningEngine.Match]) -> some View {
        ForEach(Array(sources.enumerated()), id: \.offset) { index, hit in
            Button { open(hit.id) } label: {
                HStack(alignment: .top) {
                    Text("[\(index + 1)]").font(.caption.bold()).padding(.top, 8)
                    SourcePassage(match: hit)
                }
                .padding(10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ask-citation")
        }
    }

    private func clear() {
        request?.cancel()
        request = nil
        input = ""
        conversation = Conversation()
    }

    private func ask(_ question: String) {
        guard request == nil, !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        focused = false
        input = ""
        let book = journal.notebook, previous = conversation
        request = Task {
            let next = await Task.detached {
                var history = previous
                history.ask(question, in: book, engine: MeaningEngine())
                return history
            }.value
            guard !Task.isCancelled else { return }
            if journal.notebook == book { conversation = next }
            request = nil
        }
    }
}

private struct DecisionSources: View {
    let sentence: String
    let sources: [MeaningEngine.Match]
    let open: (UUID) -> Void

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(sources.enumerated()), id: \.offset) { index, hit in
                let original = index == 0
                let label = original ? "Decision note" : (hit.reflection == nil ? "Later note" : "Later reflection")
                Button { open(hit.id) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("[\(index + 1)] \(label)").bold()
                            Spacer(minLength: 4)
                            Text(hit.savedAt, style: .date).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        Text(verbatim: original ? sentence : hit.passage)
                            .font(.system(.body, design: .serif))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(12)
                    .background((original ? Color.teal : Color.indigo).opacity(0.10),
                                in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(original ? "decision-note" : "decision-later")
            }
            Text("Dates show when each passage was saved.")
                .font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
