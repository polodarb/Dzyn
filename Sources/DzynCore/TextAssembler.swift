public func assemble(_ words: [Word]) -> String {
    words.reduce(into: "") { text, word in
        if !text.isEmpty && !word.join { text += " " }
        text += word.text
    }
}
