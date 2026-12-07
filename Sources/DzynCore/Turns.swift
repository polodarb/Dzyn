/// What makes a word the same word: its letters and digits. The recognizer adds and takes marks and capitals all the
/// time, and that is no reason to write the word again.
public func core(_ word: String) -> String {
    let letters = word.lowercased().filter { $0.isLetter || $0.isNumber }
    return letters.isEmpty ? word : letters
}

/// When a word starts forming, counted from the update that brought it, and the time between its letters.
public struct Turn: Equatable {
    public let delay, perLetter: Double
}

/// Words that come together are written as one wave, letter by letter from the first to the last. A long arrival makes
/// a quicker wave, so that it does not fall behind the speech.
public struct Turns {
    private let first, perLetter, longest: Double
    private var known: [Int: (core: String, turn: Turn)] = [:]

    /// `first`: the wait before the first new word, while the others make room. `longest`: every new word has started
    /// by then.
    public init(first: Double, perLetter: Double, longest: Double) {
        (self.first, self.perLetter, self.longest) = (first, perLetter, longest)
    }

    public mutating func turns(for words: [FlowWord]) -> [Int: Turn] {
        let arrived = words.filter { known[$0.id]?.core != core($0.text) }
        let places = arrived.reduce(0) { $0 + $1.text.count + 1 }  // a word and the gap after it
        let step = places == 0 ? perLetter : min(perLetter, (longest - first) / Double(places))
        var wait = first
        var now: [Int: (core: String, turn: Turn)] = [:]
        for word in words {
            if let before = known[word.id], before.core == core(word.text) {
                now[word.id] = before
            } else {
                now[word.id] = (core(word.text), Turn(delay: wait, perLetter: step))
                wait += Double(word.text.count + 1) * step
            }
        }
        known = now
        return now.mapValues(\.turn)
    }
}
