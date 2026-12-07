import Testing
@testable import DzynCore

private let wave = WaveField(width: 880, height: 270, notchWidth: 185, notchHeight: 32)

private func strongest(_ progress: Double, alongX range: ClosedRange<Double>) -> Double {
    stride(from: range.lowerBound, through: range.upperBound, by: 2)
        .map { abs(wave.displacement(x: $0, y: 16, progress: progress).x) }.max()!
}

@Test func screenIsUntouchedBeforeAndAfterTheWave() {
    for progress in [0.0, 1.0] { #expect(strongest(progress, alongX: 0...880) == 0) }
}

@Test func ringTravelsOutFromTheNotch() {
    #expect(strongest(0.2, alongX: 600...720) > 5)
    #expect(strongest(0.2, alongX: 800...880) < 1)
    #expect(strongest(0.7, alongX: 780...860) > 2)
    #expect(strongest(0.7, alongX: 540...580) < 1)
}

@Test func ringLeavesFromTheWholeNotchNotFromAPoint() {
    for y in stride(from: 40.0, through: 200, by: 10) {
        let middle = wave.displacement(x: 440, y: y, progress: 0.2)
        let aside = wave.displacement(x: 500, y: y, progress: 0.2)
        #expect(middle.y == aside.y && aside.x == 0)
    }
}

@Test func contentIsPushedAwayFromTheNotch() {
    // each pixel shows what lies nearer the notch than itself
    let right = (533...880).map { wave.displacement(x: Double($0), y: 16, progress: 0.3).x }.min()!
    #expect(right < -6)
    #expect(wave.displacement(x: 700, y: 60, progress: 0.3).x == -wave.displacement(x: 180, y: 60, progress: 0.3).x)
    let below = (16...270).map { wave.displacement(x: 440, y: Double($0), progress: 0.2).y }.max()!
    #expect(below > 4)  // below the notch the sample comes from higher up: positive, y up
}

@Test func windowEdgesStayStill() {
    for step in 1..<20 {
        for edge in [(0.0, 16.0), (880, 16), (440, 270), (300, 0)] {
            let d = wave.displacement(x: edge.0, y: edge.1, progress: Double(step) / 20)
            #expect(d.x == 0 && d.y == 0)
        }
    }
}

@Test func shiftStaysWithinWhatTheMapCanHold() {
    for step in 1..<20 {
        for x in stride(from: 0.0, through: 880, by: 10) {
            for y in stride(from: 0.0, through: 270, by: 10) {
                let d = wave.displacement(x: x, y: y, progress: Double(step) / 20)
                #expect(abs(d.x) <= WaveField.maximumShift && abs(d.y) <= WaveField.maximumShift)
            }
        }
    }
}

/// The largest shift anywhere in the window at a moment of the wave.
private func peak(_ progress: Double) -> Double {
    var most = 0.0
    for x in stride(from: 0.0, through: 880, by: 4) {
        for y in stride(from: 0.0, through: 270, by: 4) {
            let d = wave.displacement(x: x, y: y, progress: progress)
            most = max(most, (d.x * d.x + d.y * d.y).squareRoot())
        }
    }
    return most
}

@Test func waveSetsOffGently() {
    for progress in [0.02, 0.05, 0.1] { #expect(peak(progress) < 5) }
    #expect(peak(0.05) < peak(0.15))
    #expect(peak(0.15) < peak(0.3))
}

@Test func waveNeverBendsHard() {
    // the height of a line of text is about all it may move anything
    for step in 1..<40 { #expect(peak(Double(step) / 40) < 12) }
}

@Test func contentIsNeverSquashedIntoItself() {
    // a shift changing by nearly a point per point folds the picture over, which reads as tearing
    var worst = 0.0
    for step in 1..<40 {
        let progress = Double(step) / 40
        for x in stride(from: 0.0, to: 880, by: 3) {
            for y in stride(from: 0.0, to: 270, by: 3) {
                let here = wave.displacement(x: x, y: y, progress: progress)
                let across = wave.displacement(x: x + 1, y: y, progress: progress)
                let down = wave.displacement(x: x, y: y + 1, progress: progress)
                worst = max(worst, abs(across.x - here.x), abs(down.y - here.y))
            }
        }
    }
    #expect(worst < 0.4)
}
