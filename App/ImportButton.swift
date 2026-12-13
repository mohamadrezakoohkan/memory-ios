import MemoryCore
import SwiftUI
import UniformTypeIdentifiers

struct NotebookFiles: View {
    let journal: Journal
    let didImport: () -> Void
    let export: () -> Void
    @State private var choosing = false
    @State private var reading = false
    @State private var preview: NotebookImport?
    @State private var message: String?

    var body: some View {
        Group {
            #if os(iOS)
            Menu {
                actions
            } label: {
                Label("Notebook files", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("notebook-files")
            #else
            HStack(spacing: 10) { actions }.labelStyle(.iconOnly)
            #endif
        }
        .disabled(reading || journal.isBusy)
        .overlay { if reading { ProgressView().controlSize(.small) } }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
            switch result {
            case let .success(url): read(url)
            case .failure: message = "Couldn’t open the file. Check access and try again."
            }
        }
        .sheet(item: $preview) { plan in
            ImportReview(journal: journal, plan: plan, didImport: didImport)
        }
        .alert("Couldn’t import memories", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    @ViewBuilder private var actions: some View {
        Button("Import memories", systemImage: "square.and.arrow.down") {
            #if DEBUG
            // Only a test with an isolated database may substitute the file selection.
            let env = ProcessInfo.processInfo.environment
            if UUID(uuidString: env["MEMORY_TEST_RUN"] ?? "") != nil,
               let fixture = env["MEMORY_IMPORT_JSON"] {
                let url = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
                do {
                    try Data(fixture.utf8).write(to: url)
                    read(url, temporary: true)
                } catch { message = "Couldn’t open the test file." }
                return
            }
            #endif
            choosing = true
        }
        .help("Import memories")
        .accessibilityIdentifier("import-memories")
        Button("Export memories", systemImage: "square.and.arrow.up", action: export)
            .help("Export memories")
            .accessibilityIdentifier("export-memories")
            .disabled(journal.notebook.entries.isEmpty)
    }

    private func read(_ url: URL, temporary: Bool = false) {
        reading = true
        let current = journal.notebook
        Task {
            defer { reading = false }
            do {
                preview = try await Task.detached(priority: .userInitiated) {
                    let access = url.startAccessingSecurityScopedResource()
                    defer {
                        if access { url.stopAccessingSecurityScopedResource() }
                        if temporary { try? FileManager.default.removeItem(at: url) }
                    }
                    return try NotebookImport(data: Data(contentsOf: url), current: current)
                }.value
            } catch ImportError.unsupportedVersion {
                message = "This export uses an unsupported format version. Choose a version 1, 2 or 3 file."
            } catch ImportError.conflict {
                message = "A memory or connection conflicts with a saved one. Nothing was changed."
            } catch ImportError.invalidArchive {
                message = "Choose a complete Memory JSON export. Nothing was changed."
            } catch {
                message = "Couldn’t read this file. Check access and try again."
            }
        }
    }
}

private struct ImportReview: View {
    let journal: Journal
    let plan: NotebookImport
    let didImport: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false
    @State private var saving = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: plan.isEmpty ? "checkmark.circle" : "square.and.arrow.down")
                        .font(.largeTitle).foregroundStyle(.teal)
                        .accessibilityHidden(true)
                    if plan.isEmpty {
                        Text("Nothing new to import").font(.headline)
                            .accessibilityIdentifier("nothing-new")
                    } else {
                        Text("Only missing memories and connections will be added. Your saved memories will stay unchanged.")
                    }
                    VStack(spacing: 12) {
                        count("New memories", plan.entries.count, "import-entries")
                        Divider()
                        count("New connections", plan.links.count, "import-links")
                        Divider()
                        count("Already saved", plan.skipped, "import-skipped")
                    }
                    .padding()
                    .background(.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                    if !plan.isEmpty {
                        Label("This can bring back memories and connections you previously deleted.",
                              systemImage: "clock.arrow.circlepath")
                            .font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(action: restore) {
                            Text("Import").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(saving || journal.isBusy)
                        .accessibilityIdentifier("confirm-import")
                    }
                }
                .padding(24)
                .frame(maxWidth: 520, alignment: .leading)
            }
            .navigationTitle("Review import")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(plan.isEmpty ? "Done" : "Cancel") { dismiss() }
                        .disabled(saving)
                        .accessibilityIdentifier("cancel-import")
                }
            }
        }
        #if os(macOS)
        .frame(width: 440, height: 440)
        #endif
        .interactiveDismissDisabled(saving)
        .alert("Import stopped", isPresented: $failed) {
            Button("Close") { dismiss() }
        } message: {
            Text("No changes were made. Check your notebook and available storage, then reopen the file.")
        }
    }

    private func count(_ title: LocalizedStringKey, _ number: Int, _ identifier: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(number, format: .number).accessibilityIdentifier(identifier)
        }
    }

    private func restore() {
        saving = true
        Task {
            defer { saving = false }
            do {
                try await journal.restore(plan)
                didImport()
                dismiss()
            } catch { failed = true }
        }
    }
}
