import Foundation

extension Notebook {
    /// Export the complete saved graph, independent of filters or window selection.
    public func exportJSON() throws -> Data {
        struct Archive: Encodable {
            let formatVersion: Int
            let entries: [Entry]
            let connections: [Connection]
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .secondsSince1970
        return try encoder.encode(Archive(formatVersion: entries.contains { $0.attachment != nil } ? 2 : 1, entries: entries, connections: links))
    }
}
