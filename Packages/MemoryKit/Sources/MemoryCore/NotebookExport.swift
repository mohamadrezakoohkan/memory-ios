import Foundation

extension Notebook {
    /// Export the complete saved graph, independent of filters or window selection.
    public func exportJSON() throws -> Data {
        try archiveJSON(referenceDates: false)
    }

    func archiveJSON(referenceDates: Bool) throws -> Data {
        struct Archive: Encodable {
            let formatVersion: Int
            let entries: [Entry]
            let connections: [Connection]
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = referenceDates ? .deferredToDate : .secondsSince1970
        let version = entries.contains { $0.idea != nil } ? 3 : (entries.contains { $0.attachment != nil } ? 2 : 1)
        return try encoder.encode(Archive(formatVersion: version, entries: entries, connections: links))
    }
}
