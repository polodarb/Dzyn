import Foundation
import Testing
@testable import DzynCore

private func word(_ id: Int, _ text: String) -> FlowWord { FlowWord(id: id, text: text, settled: false, line: 0, x: 0) }

private func delays(_ turns: [Int: Turn]) -> [Int: Double] { turns.mapValues(\.delay) }

private func close(_ a: [Double], _ b: [Double]) -> Bool { a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 1e-9 } }

@Test func wordsBroughtTogetherTakeTurns() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    let turn = turns.turns(for: [word(0, "ab"), word(1, "cde"), word(2, "f")])
    let delays = delays(turn)
    #expect(close([delays[0]!, delays[1]!, delays[2]!], [0.1, 0.16, 0.24]))
}

@Test func aWordAlreadyThereKeepsItsTurnAndANewOneStartsOver() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    _ = turns.turns(for: [word(0, "ab"), word(1, "cde")])
    let turn = turns.turns(for: [word(0, "ab"), word(1, "cde"), word(2, "f")])
    let delays = delays(turn)
    #expect(close([delays[1]!, delays[2]!], [0.16, 0.1]))
}

@Test func aRewrittenWordFormsAnew() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    _ = turns.turns(for: [word(0, "ab"), word(1, "cde")])
    #expect(close([turns.turns(for: [word(0, "ab"), word(1, "cdx")])[1]!.delay], [0.1]))
}

@Test func aLongArrivalIsOneQuickerWaveNotAPile() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    let turn = turns.turns(for: (0..<20).map { word($0, "abcdefgh") })
    let starts = (0..<20).map { turn[$0]!.delay }
    #expect(zip(starts, starts.dropFirst()).allSatisfy { $0 < $1 })  // no two words start together
    #expect(starts.last! < 0.5)
    // the letters keep the pace of the words
    #expect(close([turn[1]!.delay - turn[0]!.delay], [turn[0]!.perLetter * 9]))
}

@Test func aShortArrivalKeepsItsPace() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    #expect(turns.turns(for: [word(0, "ab")])[0]!.perLetter == 0.02)
}

@Test func marksAndCapitalsDoNotMakeANewWord() {
    var turns = Turns(first: 0.1, perLetter: 0.02, longest: 0.5)
    _ = turns.turns(for: [word(0, "ab"), word(1, "cde")])
    let turn = turns.turns(for: [word(0, "Ab,"), word(1, "cde..."), word(2, "f")])
    let delays = delays(turn)
    #expect(close([delays[0]!, delays[1]!, delays[2]!], [0.1, 0.16, 0.1]))
}
