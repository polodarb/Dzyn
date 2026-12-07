import Testing
@testable import DzynCore

@Test func wrapsWordsIntoLines() {
    #expect(wrapLines(widths: [40, 40, 40], spacing: 5, maxWidth: 90) == [[0, 1], [2]])
    #expect(wrapLines(widths: [200, 10], spacing: 5, maxWidth: 90) == [[0], [1]])
    #expect(wrapLines(widths: [], spacing: 5, maxWidth: 90) == [])
}
