import ImageIO
import AVFoundation
import MemoryCore
import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct MediaControls: View {
    @Binding var attachment: Attachment?
    @Binding var working: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var choosing = false
    @State private var photo: PhotosPickerItem?
    @State private var recorder: AVAudioRecorder?
    @State private var failed = false
    @State private var recordingTask: Task<Void, Never>?

    var body: some View {
        HStack {
            if let attachment {
                Label(attachment.name, systemImage: "paperclip").lineLimit(1)
                Spacer()
                Button("Remove", role: .destructive) { self.attachment = nil }
                    .accessibilityIdentifier("remove-attachment")
            } else if recorder != nil {
                Button("Stop recording", systemImage: "stop.circle.fill", action: finish)
                    .tint(.red)
            } else if working {
                ProgressView()
            } else {
                PhotosPicker(selection: $photo, matching: .images) {
                    mediaLabel("Photo", symbol: "photo")
                }
                Button {
                    #if DEBUG
                    let env = ProcessInfo.processInfo.environment
                    if UUID(uuidString: env["MEMORY_TEST_RUN"] ?? "") != nil,
                       env["MEMORY_TEST_FILE"] == "picnic.txt" {
                        attachment = try? Attachment(name: "picnic.txt", bytes: Data("Bring lunch".utf8))
                        return
                    }
                    #endif
                    choosing = true
                } label: { mediaLabel("File", symbol: "paperclip") }
                .accessibilityIdentifier("attach-file")
                Button(action: record) { mediaLabel("Record", symbol: "mic") }
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.image, .audio, .pdf, .plainText, .rtf, .init(filenameExtension: "docx") ?? .rtf]) { result in
            guard case let .success(url) = result else { failed = true; return }
            working = true
            Task {
                defer { working = false }
                do { attachment = try await Task.detached { try Attachment.read(url) }.value }
                catch { failed = true }
            }
        }
        .onChange(of: photo) { _, selected in
            guard let selected else { return }
            working = true
            Task {
                defer { working = false; photo = nil }
                do {
                    guard let data = try await selected.loadTransferable(type: Data.self),
                          let source = CGImageSourceCreateWithData(data as CFData, nil),
                          let type = CGImageSourceGetType(source),
                          let ext = UTType(type as String)?.preferredFilenameExtension else {
                        throw JournalError.invalidAttachment
                    }
                    attachment = try Attachment(name: "Photo.\(ext)", bytes: data)
                } catch { failed = true }
            }
        }
        .onDisappear {
            recordingTask?.cancel()
            if let recorder {
                recorder.stop()
                recorder.deleteRecording()
                self.recorder = nil
                deactivate()
            }
        }
        .alert("Couldn’t attach this file", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check microphone access for recording, or choose a supported photo, audio file or document up to 10 MB.")
        }
    }

    private func mediaLabel(_ title: LocalizedStringKey, symbol: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
            if typeSize <= .large { Text(title).lineLimit(1) }
        }
        .font(.subheadline.weight(.medium))
        .frame(minWidth: 26, minHeight: 30)
        .accessibilityLabel(Text(title))
        .help(Text(title))
    }

    private func record() {
        working = true
        recordingTask = Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .audio)
            guard !Task.isCancelled else { return }
            do {
                guard allowed else { throw JournalError.invalidAttachment }
                #if os(iOS)
                try AVAudioSession.sharedInstance().setCategory(.playAndRecord, options: [.defaultToSpeaker])
                try AVAudioSession.sharedInstance().setActive(true)
                #endif
                let url = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
                let audio = try AVAudioRecorder(url: url, settings: [
                    AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64000
                ])
                guard audio.record() else { audio.deleteRecording(); throw JournalError.invalidAttachment }
                recorder = audio
            } catch {
                deactivate()
                working = false
                failed = true
            }
        }
    }

    private func deactivate() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func finish() {
        guard let recorder else { return }
        recorder.stop()
        defer {
            recorder.deleteRecording()
            self.recorder = nil
            working = false
            deactivate()
        }
        do {
            let recording = try Attachment.read(recorder.url)
            attachment = try Attachment(name: "Voice note.m4a", bytes: recording.bytes)
        } catch { failed = true }
    }
}

struct AttachmentPreview: View {
    let file: Attachment
    @State private var url: URL?
    @State private var failed = false

    var body: some View {
        Button {
            do {
                let folder = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let copy = folder.appendingPathComponent(file.name)
                try file.bytes.write(to: copy, options: .atomic)
                url = copy
            } catch { failed = true }
        } label: {
            Label(file.name, systemImage: "paperclip").lineLimit(2)
        }
        .accessibilityIdentifier("preview-file")
        .quickLookPreview($url)
        .onChange(of: url) { old, new in
            if let old, new == nil { try? FileManager.default.removeItem(at: old.deletingLastPathComponent()) }
        }
        .onDisappear {
            if let url { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        }
        .alert("Couldn’t open this attachment", isPresented: $failed) { Button("OK") {} }
    }
}
