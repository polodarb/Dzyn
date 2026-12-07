import Foundation

public struct Word: Decodable, Equatable {
    public let text: String
    public let start, end: Double
    /// Written without a space before it (Chinese, Khmer).
    public let join: Bool

    public init(text: String, start: Double, end: Double, join: Bool = false) {
        (self.text, self.start, self.end, self.join) = (text, start, end, join)
    }

    private enum Key: String, CodingKey { case text, start, end, join }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        text = try c.decode(String.self, forKey: .text)
        start = try c.decode(Double.self, forKey: .start)
        end = try c.decode(Double.self, forKey: .end)
        join = try c.decodeIfPresent(Bool.self, forKey: .join) ?? false
    }
}

public enum EngineEvent: Equatable {
    case commit([Word])
    case partial(open: [Word], tail: [Word])
    case language(String)
    case endOfTurn(at: Double, p: Double)
}

private struct RawEvent: Decodable {
    let type: String
    let words, open, tail: [Word]?
    let lang: String?
    let at, p: Double?

    var event: EngineEvent? {
        switch type {
        case "commit": return words.map { .commit($0) }
        case "partial": return .partial(open: open ?? [], tail: tail ?? [])
        case "language": return lang.map { .language($0) }
        case "eou":
            guard let at, let p else { return nil }
            return .endOfTurn(at: at, p: p)
        default: return nil
        }
    }
}

/// Decodes the JSON array a tinyasr session returns. Event types this version does not know are skipped.
public func decodeEvents(_ json: String) throws -> [EngineEvent] {
    try JSONDecoder().decode([RawEvent].self, from: Data(json.utf8)).compactMap(\.event)
}
