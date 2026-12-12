import MemoryCore
import MemorySQLite
import SwiftUI

@main
struct MemoryApp: App {
    @State private var journal = Journal(store: SQLiteJournal(file: databaseURL))

    private static var databaseURL: URL {
        #if DEBUG
        if let run = ProcessInfo.processInfo.environment["MEMORY_TEST_RUN"],
           let id = UUID(uuidString: run) {
            return URL.temporaryDirectory.appending(path: "MemoryTests/\(id)/journal.sqlite")
        }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Memory/journal.sqlite")
    }

    var body: some Scene {
        WindowGroup {
            LibraryView(journal: journal)
                #if os(macOS)
                .frame(minWidth: 700, minHeight: 470)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 940, height: 660)
        #endif
    }
}
