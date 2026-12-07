import Testing
@testable import DzynCore

private func w(_ text: String, join: Bool = false) -> Word { Word(text: text, start: 0, end: 0, join: join) }

@Test func decodesCommitAndPartial() throws {
    let e = try decodeEvents(#"[{"type":"commit","words":[{"text":"Привет,","start":0.5,"end":0.9}]},{"type":"partial","open":[],"tail":[{"text":"как","start":1.0,"end":1.2}]},{"type":"eou","at":3.1,"p":0.93},{"type":"language","lang":"uk"}]"#)
    #expect(e.count == 4)
    #expect(e[0] == .commit([Word(text: "Привет,", start: 0.5, end: 0.9)]))
    #expect(e[1] == .partial(open: [], tail: [Word(text: "как", start: 1.0, end: 1.2)]))
    #expect(e[2] == .endOfTurn(at: 3.1, p: 0.93))
    #expect(e[3] == .language("uk"))
}

@Test func skipsUnknownEventType() throws { #expect(try decodeEvents(#"[{"type":"future"}]"#).isEmpty) }

@Test func assemblesWithJoin() {
    #expect(assemble([w("Hi"), w("there")]) == "Hi there")
    #expect(assemble([w("你"), w("好", join: true)]) == "你好")
    #expect(assemble([]) == "")
}
