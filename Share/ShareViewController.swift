import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
typealias ShareHost = UIViewController
#else
import AppKit
typealias ShareHost = NSViewController
#endif

@MainActor
final class ShareViewController: ShareHost {
    override func loadView() {
        let content = SharePreview(controller: self)
        #if os(iOS)
        let host = UIHostingController(rootView: content)
        addChild(host)
        view = host.view
        host.didMove(toParent: self)
        #else
        view = NSHostingView(rootView: content)
        preferredContentSize = NSSize(width: 440, height: 320)
        #endif
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let input = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem }.first
        let providers = input?.attachments ?? []
        for type in [UTType.url, .plainText] {
            guard let source = providers.first(where: { $0.hasItemConformingToTypeIdentifier(type.identifier) }) else { continue }
            source.loadItem(forTypeIdentifier: type.identifier, options: nil) { [weak self] value, _ in
                let text: String?
                if let url = value as? URL {
                    text = ["http", "https"].contains(url.scheme?.lowercased() ?? "") ? url.absoluteString : nil
                } else {
                    text = (value as? String) ?? (value as? Data).flatMap { String(data: $0, encoding: .utf8) }
                }
                Task { @MainActor in self?.draft.text = text ?? "" }
            }
            return
        }
        draft.text = input?.attributedContentText?.string ?? ""
    }

    let draft = ShareDraft()
}

@MainActor @Observable
final class ShareDraft {
    var text: String?
}

private struct SharePreview: View {
    weak var controller: ShareViewController?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Save to Memory").font(.title2.bold())
            if let text = controller?.draft.text {
                ScrollView {
                    Text(verbatim: text.isEmpty ? "Choose a web link or plain text." : text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else { ProgressView() }
            Spacer()
            Text(failed ? "Couldn’t save. Check the app group and share up to 1 MB of text." :
                    "Review this in Memory under Explore → Inbox.").font(.callout)
            HStack {
                Button("Cancel") {
                    controller?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
                }
                Spacer()
                Button("Send to Inbox") {
                    guard let text = controller?.draft.text, let inbox = ShareInbox.shared else { failed = true; return }
                    do {
                        try inbox.enqueue(text)
                        controller?.extensionContext?.completeRequest(returningItems: nil)
                    } catch { failed = true }
                }
                .buttonStyle(.borderedProminent)
                .disabled(controller?.draft.text?.isEmpty != false)
            }
        }
        .padding(24)
    }
}
