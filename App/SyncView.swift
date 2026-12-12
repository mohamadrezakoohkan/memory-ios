import MemoryCore
import SwiftUI
import UniformTypeIdentifiers

struct SyncView: View {
    let journal: Journal
    @AppStorage("sync.replica") private var replica = ""
    @State private var choosing = false
    @State private var working = false
    @State private var plan: FolderSync?
    @State private var folder: URL?
    @State private var message = ""

    var body: some View {
        Form {
            Section {
                Text("Choose the same private folder on each device. Wait for your file provider to finish transferring changes, then sync again on other devices.")
                Label("Every device writes a full, unencrypted copy including attachments.", systemImage: "lock.open")
                    .foregroundStyle(.secondary)
                if let plan, let folder {
                    LabeledContent("Folder", value: folder.lastPathComponent)
                    LabeledContent("Add here", value: "\(plan.additions.entries.count) memories · \(plan.additions.links.count) links")
                    LabeledContent("Remove here", value: "\(plan.removedEntries.count) memories · \(plan.removedLinks.count) links")
                    Text("Publish notebook · Memories \(plan.total) · Deletion markers \(plan.publishedRemovals)")
                        .accessibilityIdentifier("sync-count")
                    if !plan.removedEntries.isEmpty || !plan.removedLinks.isEmpty {
                        Text("Deletions take priority, even for restored items. Export a backup before continuing.")
                            .foregroundStyle(.red)
                    }
                    Button("Apply and publish") { apply(plan, at: folder) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("apply-sync")
                    Button("Cancel") { self.plan = nil; self.folder = nil }
                } else if working {
                    ProgressView()
                } else {
                    Button("Choose folder") {
                        #if DEBUG
                        if let run = ProcessInfo.processInfo.environment["MEMORY_TEST_RUN"], UUID(uuidString: run) != nil {
                            let url = URL.temporaryDirectory.appending(path: "MemoryTests/\(run)/Personal")
                            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                            review(url)
                            return
                        }
                        #endif
                        choosing = true
                    }
                    .accessibilityIdentifier("choose-sync")
                    if !message.isEmpty {
                        Text(verbatim: message).accessibilityIdentifier("sync-result")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .disabled(working || journal.isBusy)
        .navigationTitle("Sync devices")
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { review(url) }
            else { message = "Couldn’t open this folder." }
        }
    }

    private func review(_ url: URL) {
        let device = UUID(uuidString: replica) ?? UUID()
        replica = device.uuidString
        let book = journal.notebook
        working = true
        message = ""
        Task {
            defer { working = false }
            do {
                plan = try await Task.detached {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    return try FolderSync(folder: url, device: device, local: book)
                }.value
                folder = url
            } catch {
                message = "Couldn’t merge the files. Check folder access, unfinished downloads or conflicting versions. Nothing was changed."
            }
        }
    }

    private func apply(_ preview: FolderSync, at url: URL) {
        working = true
        plan = nil
        Task {
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
                working = false
            }
            do {
                try await journal.synchronize(preview)
                message = "Published to \(url.lastPathComponent). Sync your other devices after the files arrive."
            } catch {
                message = "Sync was interrupted. Local changes may have been saved. Review this folder again to retry."
            }
        }
    }
}
