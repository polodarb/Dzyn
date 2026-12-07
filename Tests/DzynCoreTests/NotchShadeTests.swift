import Testing
@testable import DzynCore

private let shade = NotchShade(width: 880, height: 270, notchWidth: 185, notchHeight: 32)

@Test func notchSinksIntoPureBlack() {
    #expect(shade.strength(x: 440, y: 0, spread: 1).dim == 1)
    #expect(shade.strength(x: 440 + 90, y: 12, spread: 1).dim == 1)
    #expect(shade.strength(x: 440, y: 16, spread: 1).blur == 1)
}

@Test func fadesWithNoStepToBeSeen() {
    for (dx, dy) in [(0.0, 4.0), (4.0, 0.0), (3.0, 3.0)] {
        var last = shade.strength(x: 440, y: 0, spread: 1)
        for step in 1...120 {
            let next = shade.strength(x: 440 + dx * Double(step), y: dy * Double(step), spread: 1)
            #expect(next.blur <= last.blur && next.dim <= last.dim)
            #expect(last.blur - next.blur < 0.06 && last.dim - next.dim < 0.06)
            last = next
        }
    }
    // a long faint tail, which is what makes it read as progressive
    let tail = shade.strength(x: 440, y: 150, spread: 1).blur
    #expect(tail > 0.02 && tail < 0.4)
}

@Test func nothingReachesTheWindowEdges() {
    for (x, y) in [(0.0, 0.0), (880, 0), (440, 270), (0, 270)] {
        let s = shade.strength(x: x, y: y, spread: 1)
        #expect(s.blur == 0 && s.dim == 0)
    }
}

@Test func shadeGrowsOutOfTheNotch() {
    let none = shade.strength(x: 440, y: 0, spread: 0)
    #expect(none.blur == 0 && none.dim == 0)
    let half = shade.strength(x: 440, y: 100, spread: 0.5), full = shade.strength(x: 440, y: 100, spread: 1)
    #expect(half.blur < full.blur && half.dim < full.dim)
    #expect(shade.strength(x: 240, y: 60, spread: 0.7).dim == shade.strength(x: 640, y: 60, spread: 0.7).dim)
}

@Test func darkWhereTheWordsAreAndGoneSoonAfter() {
    #expect(shade.strength(x: 440, y: 124, spread: 1).dim > 0.62)       // the third line, under the notch
    #expect(shade.strength(x: 440 + 200, y: 98, spread: 1).dim > 0.57)   // the end of the second
    #expect(shade.strength(x: 440, y: 235, spread: 1).dim == 0)
    #expect(shade.strength(x: 440 + 385, y: 0, spread: 1).dim == 0)
}
