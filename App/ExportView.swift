import MemoryCore
import SwiftUI
import UniformTypeIdentifiers

private struct NotebookFile: Transferable {
    let notebook: Notebook

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in
            try file.notebook.exportJSON()
        }
    }
}

struct ExportView: View {
    let journal: Journal
    @Environment(\.dismiss) private var dismiss
    @State private var file: NotebookFile?
    @State private var saving = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.largeTitle)
                        .foregroundStyle(.teal)
                        .accessibilityHidden(true)
                    Text("Save a copy of every memory on this device, including attachments, dates, connections and reflections.")
                    VStack(spacing: 12) {
                        HStack {
                            Text("Memories")
                            Spacer()
                            Text(journal.notebook.entries.count, format: .number)
                                .accessibilityIdentifier("export-entries")
                        }
                        Divider()
                        HStack {
                            Text("Connections")
                            Spacer()
                            Text(journal.notebook.links.count, format: .number)
                                .accessibilityIdentifier("export-links")
                        }
                        Divider()
                        HStack {
                            Text("Format")
                            Spacer()
                            Text("JSON")
                        }
                    }
                    .padding()
                    .background(.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                    Label("This file is unencrypted. Anyone with access can read it. Choose a private location.",
                          systemImage: "lock.open")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        file = NotebookFile(notebook: journal.notebook)
                        saving = true
                    } label: {
                        Text("Choose location…").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(journal.isBusy || journal.notebook.entries.isEmpty)
                    .accessibilityIdentifier("choose-location")
                }
                .padding(24)
                .frame(maxWidth: 520, alignment: .leading)
            }
            .navigationTitle("Export memories")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("close-export")
                }
            }
        }
        #if os(macOS)
        .frame(width: 440, height: 440)
        #endif
        .fileExporter(isPresented: $saving, item: file, contentTypes: [.json],
                      defaultFilename: "Memory") { result in
            file = nil
            switch result {
            case .success: dismiss()
            case .failure: failed = true
            }
        } onCancellation: {
            file = nil
        }
        .alert("Couldn’t save your copy", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your memories are unchanged. Try another location.")
        }
    }
}
