import Testing
@testable import DzynCore

@Test func sequencePlaysFromItsStartToItsEnd() {
    var playback = Playback(last: 90)
    #expect(playback.position(now: 5) == 0)
    let run = playback.move(to: 90, wholeDuration: 0.75, now: 10)
    #expect(run.pictures == Array(0...90) && run.duration == 0.75)
    #expect(playback.position(now: 10.375) == 45)
    #expect(playback.position(now: 12) == 90)
}

@Test func turningBackHalfwayStartsWhereItGot() {
    var playback = Playback(last: 90)
    _ = playback.move(to: 90, wholeDuration: 0.75, now: 10)
    let back = playback.move(to: 0, wholeDuration: 0.5, now: 10.375)
    #expect(back.pictures == Array((0...45).reversed()) && back.duration == 0.25)
}

@Test func nothingMovesBeforeTheDelayIsOver() {
    var playback = Playback(last: 40)
    _ = playback.move(to: 40, wholeDuration: 0.4, now: 0)
    _ = playback.move(to: 0, wholeDuration: 0.4, delay: 0.2, now: 1)
    #expect(playback.position(now: 1.1) == 40)
    #expect(playback.position(now: 1.4) == 20)
}

@Test func movingToWhereItAlreadyIsTakesNoTime() {
    var playback = Playback(last: 40)
    let run = playback.move(to: 0, wholeDuration: 0.4, now: 3)
    #expect(run.pictures == [0] && run.duration == 0)
    #expect(playback.position(now: 4) == 0)
}
