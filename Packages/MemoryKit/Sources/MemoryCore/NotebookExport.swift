import Foundation

extension Notebook {
    /// Export the complete saved graph, independent of filters or window selection.
    public func exportJSON() throws -> Data {
        struct Archive: Encodable {
            let formatVersion = 1
            let entries: [Entry]
            let connections: [Connection]
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .secondsSince1970
        return try encoder.encode(Archive(entries: entries, connections: links))
    }
}
