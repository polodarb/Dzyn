import Foundation
import Testing
@testable import DzynCore

/// Ten points a letter, five between words, room for ten letters and a bit.
private func place(_ flow: inout TextFlow, _ committed: String, _ partial: String = "") -> [FlowWord] {
    flow.place(committed: committed, partial: partial) { CGFloat($0.count) * 10 }
}

private func flow() -> TextFlow { TextFlow(maxWidth: 110, spacing: 5, lines: 3) }

@Test func wordsAreWrittenFromTheStartOfTheLine() {
    var f = flow()
    let words = place(&f, "", "aaa bbbb ccccc")
    #expect(words.map(\.x) == [0, 35, 0])
    #expect(words.map(\.line) == [0, 0, 1])
}

@Test func theFirstLineGrowsOutOfTheCentre() {
    var f = flow()
    #expect(place(&f, "", "aaa").map(\.x) == [40])
    #expect(place(&f, "", "aaa bbbb").map(\.x) == [17.5, 52.5])
}

@Test func onceThereAreTwoLinesNewWordsDoNotMoveTheOnesWritten() {
    var f = flow()
    let before = place(&f, "", "aaa bbbb ccccc")
    let after = place(&f, "", "aaa bbbb ccccc dd eeee")
    #expect(Array(after.prefix(3)) == before)
}

@Test func committingAWordOnlySettlesIt() {
    var f = flow()
    let pale = place(&f, "", "aaa bbbb")
    let bright = place(&f, "aaa ", "bbbb")
    #expect(pale.map(\.settled) == [false, false])
    #expect(bright.map(\.settled) == [true, false])
    #expect(bright.map(\.id) == pale.map(\.id))
    #expect(bright.map(\.x) == pale.map(\.x))
}

@Test func fullLinesRiseAndOnlyTheOneJustGoneIsKept() {
    var f = flow()
    // five lines of one word each
    let words = place(&f, "aaaaaaaa bbbbbbbb cccccccc dddddddd eeeeeeee ")
    #expect(words.map(\.id) == [1, 2, 3, 4])
    #expect(words.map(\.line) == [-1, 0, 1, 2])
}

@Test func aRewrittenTailDoesNotBringLinesBack() {
    var f = flow()
    _ = place(&f, "aaaaaaaaaa bbbbbbbbbb cccccccccc ", "dddddddd")
    let shorter = place(&f, "aaaaaaaaaa bbbbbbbbbb cccccccccc ", "d")
    let evenShorter = place(&f, "aaaaaaaaaa bbbbbbbbbb cccccccccc ")
    #expect(shorter.map(\.line) == [-1, 0, 1, 2])
    #expect(evenShorter.map(\.line) == [-1, 0, 1])
}

@Test func theNextDictationStartsAtTheTop() {
    var f = flow()
    _ = place(&f, "aaaaaaaa bbbbbbbb cccccccc dddddddd ")
    #expect(place(&f, "") == [])
    #expect(place(&f, "", "aaa").map(\.line) == [0])
}
