import Testing
@testable import DzynCore

private func snap(pid: Int32 = 1, element: Int? = 10, editable: Bool? = true, secure: Bool = false) -> FocusSnapshot {
    FocusSnapshot(pid: pid, elementID: element, editable: editable, secureInput: secure)
}

@Test func holdReasons() {
    #expect(holdReason(start: snap(), now: snap()) == nil)
    #expect(holdReason(start: snap(), now: snap(pid: 2)) == .appChanged)
    #expect(holdReason(start: snap(), now: snap(element: 11)) == .fieldChanged)
    #expect(holdReason(start: snap(), now: snap(element: nil)) == nil)
    #expect(holdReason(start: snap(element: nil), now: snap()) == nil)
    #expect(holdReason(start: snap(), now: snap(editable: false)) == .noTarget)
    #expect(holdReason(start: snap(), now: snap(editable: nil)) == nil)
    #expect(holdReason(start: snap(), now: snap(pid: 2, editable: false, secure: true)) == .secureInput)
}

@Test func chunksDoNotSplitSurrogates() {
    let text = String(repeating: "a", count: 19) + "👋" + "конец"
    let chunks = textChunks(text)
    #expect(chunks.allSatisfy { $0.count <= 20 })
    #expect(chunks[0].count == 19)
    #expect(chunks.map { String(decoding: $0, as: UTF16.self) }.joined() == text)
}

@Test func newlinesAreNeverSent() {
    #expect(textChunks("a\nb\r\nc").map { String(decoding: $0, as: UTF16.self) }.joined() == "a b c")
}
