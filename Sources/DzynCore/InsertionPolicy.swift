/// Where text would go right now. `nil` fields mean Accessibility does not say.
public struct FocusSnapshot: Equatable {
    public var pid: Int32
    public var elementID: Int?
    public var editable: Bool?
    public var secureInput: Bool

    public init(pid: Int32, elementID: Int?, editable: Bool?, secureInput: Bool) {
        (self.pid, self.elementID, self.editable, self.secureInput) = (pid, elementID, editable, secureInput)
    }
}

public enum HoldReason: Equatable { case appChanged, fieldChanged, secureInput, noTarget, userInterfered }

/// Why text must not be typed now, or nil if it may.
public func holdReason(start: FocusSnapshot, now: FocusSnapshot) -> HoldReason? {
    if now.secureInput { return .secureInput }
    if now.pid != start.pid { return .appChanged }
    if let was = start.elementID, let element = now.elementID, was != element { return .fieldChanged }
    if now.editable == false { return .noTarget }
    return nil
}

/// UTF-16 pieces small enough for one synthetic key event, never splitting a character.
/// Newlines become spaces: a Return could send a message or run a command.
public func textChunks(_ text: String, limit: Int = 20) -> [[UInt16]] {
    var chunks: [[UInt16]] = []
    var current: [UInt16] = []
    for character in text {
        let units = character.isNewline ? [32] : Array(String(character).utf16)
        // a character longer than a whole event is split between its scalars
        let pieces = units.count <= limit ? [units] : String(character).unicodeScalars.map { Array(String($0).utf16) }
        for piece in pieces {
            if current.count + piece.count > limit {
                chunks.append(current)
                current = []
            }
            current += piece
        }
    }
    if !current.isEmpty { chunks.append(current) }
    return chunks
}
