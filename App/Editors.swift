import MemoryCore
import SwiftUI

struct CaptureSheet: View {
    let journal: Journal
    let onSave: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var attachment: Attachment?
    @State private var working = false
    @State private var failed = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("What do you want to remember?")
                    .font(.system(.title2, design: .serif))
                TextEditor(text: $draft)
                    .focused($focused)
                    .accessibilityLabel("Memory text")
                    .accessibilityIdentifier("memory-text")
                    .font(.body)
                MediaControls(attachment: $attachment, working: $working)
                Label("Stored on this device", systemImage: "internaldrive")
                    .foregroundStyle(.secondary).font(.caption)
            }
            .padding(20)
            .navigationTitle("New memory")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            do {
                                let id = try await journal.capture(draft, attachment: attachment)
                                dismiss()
                                onSave(id)
                            } catch { failed = true }
                        }
                    }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(working || (attachment == nil && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                    .accessibilityIdentifier("save-memory")
                }
            }
        }
        .editorFrame()
        .disabled(journal.isBusy)
        .interactiveDismissDisabled(!draft.isEmpty || attachment != nil || working || journal.isBusy)
        .onAppear { focused = true }
        .alert("Couldn’t save this memory", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your draft is still here. Check available storage and try again.")
        }
    }
}

struct LinkSheet: View {
    let journal: Journal
    let source: Entry
    @Environment(\.dismiss) private var dismiss
    @State private var target: UUID?
    @State private var reflection = ""
    @State private var failed = false

    var body: some View {
        let options = journal.notebook.candidates(for: source.id)
        NavigationStack {
            Form {
                Section("From") {
                    Text(verbatim: source.displayText).lineLimit(3)
                }
                Section("Link to") {
                    ForEach(options) { entry in
                        Button {
                            target = entry.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(verbatim: entry.displayText).lineLimit(2)
                                    Text(entry.capturedAt, style: .date).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: target == entry.id ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(Color.accentColor)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("link-candidate")
                        .accessibilityAddTraits(target == entry.id ? .isSelected : [])
                    }
                }
                Section("Reflection") {
                    TextField("What connects them? (optional)", text: $reflection, axis: .vertical)
                        .lineLimit(3...8)
                        .accessibilityIdentifier("reflection")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Link memories")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Link") {
                        guard let target else { return }
                        Task {
                            do {
                                try await journal.connect(source.id, to: target, reflection: reflection)
                                dismiss()
                            } catch { failed = true }
                        }
                    }
                    .disabled(!options.contains { $0.id == target })
                    .accessibilityIdentifier("save-link")
                }
            }
        }
        .editorFrame()
        .disabled(journal.isBusy)
        .interactiveDismissDisabled(!reflection.isEmpty || journal.isBusy)
        .alert("Couldn’t save this connection", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
    }
}

private extension View {
    @ViewBuilder func editorFrame() -> some View {
        #if os(macOS)
        frame(width: 490, height: 440)
        #else
        self
        #endif
    }
}
