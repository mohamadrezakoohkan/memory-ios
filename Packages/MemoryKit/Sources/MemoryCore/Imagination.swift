import Foundation

public struct IdeaOrigin: Codable, Equatable, Sendable {
    public enum Method: String, Codable, Sendable { case prompt, onDeviceModel }
    public let method: Method
    public let first: UUID
    public let second: UUID
}

public struct Possibility: Sendable {
    public let text: String
    public let origin: IdeaOrigin

    public init?(first: Entry, second: Entry, variation: Int, modelText: String? = nil) {
        guard first.id != second.id, first.idea == nil, second.idea == nil else { return nil }
        origin = IdeaOrigin(method: modelText == nil ? .prompt : .onDeviceModel,
                            first: first.id, second: second.id)
        if let modelText {
            guard !modelText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            text = modelText
            return
        }
        let left = Self.keyword(first, excluding: second)
        let right = Self.keyword(second, excluding: first)
        switch variation % 4 {
        case 0:
            text = "Make a two-page zine called “\(left) / \(right)”. Tell the same story twice, once through each word. What changes?"
        case 1:
            text = "What if “\(right)” became the rule for a walk about “\(left)”? Collect three details you would usually pass by."
        case 2:
            text = "Design a tiny museum of “\(left)”. Which object from the world of “\(right)” would be the most surprising exhibit?"
        default:
            text = "Imagine a letter from someone who solved a problem about “\(left)” by borrowing one detail from “\(right)”. What did they try first?"
        }
    }

    private static func keyword(_ entry: Entry, excluding other: Entry) -> String {
        let avoid: Set<String> = ["prefer", "longer", "like", "time", "want", "really", "gave", "people", "think"]
        let terms = MeaningEngine.terms(entry.text).subtracting(avoid)
        let unique = terms.subtracting(MeaningEngine.terms(other.text))
        let candidates = unique.isEmpty ? terms : unique
        let term = candidates.sorted { a, b in
            a.count == b.count ? a < b : a.count > b.count
        }.first
        return String((term ?? entry.text).prefix(36))
    }
}

extension Entry {
    public var displayText: String { idea == nil ? text : "Imagined · " + text }
}
