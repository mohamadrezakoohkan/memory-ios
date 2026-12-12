import Foundation

public struct Attachment: Codable, Equatable, Sendable {
    public static let limit = 10_000_000
    public let name: String
    public let bytes: Data

    public init(name: String, bytes: Data) throws {
        let suffix = (name as NSString).pathExtension.lowercased()
        guard ["jpg","jpeg","heic","png","gif","webp","m4a","mp3","wav","aiff","caf","pdf","txt","md","rtf","docx"].contains(suffix),
              !name.contains("/"), !name.contains("\\"), name.utf8.count <= 200,
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              (1...Self.limit).contains(bytes.count) else { throw JournalError.invalidAttachment }
        self.name = name
        self.bytes = bytes
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: values.decode(String.self, forKey: .name),
                      bytes: values.decode(Data.self, forKey: .bytes))
    }

    public static func read(_ url: URL) throws -> Attachment {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        return try Attachment(name: url.lastPathComponent, bytes: file.read(upToCount: limit + 1) ?? Data())
    }
}
