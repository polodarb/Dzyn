import Testing
@testable import DzynCore

private func run(_ steps: [(GestureInput, Double)]) -> (outputs: [GestureOutput], machine: GestureMachine) {
    var machine = GestureMachine()
    let outputs = steps.flatMap { machine.handle($0.0, at: $0.1) }
    return (outputs, machine)
}

private let held: [(GestureInput, Double)] = [(.keyDown, 0), (.tick, 0.31)]
private let handsFree: [(GestureInput, Double)] = [(.keyDown, 0), (.keyUp, 0.1), (.keyDown, 0.3), (.keyUp, 0.4)]

@Test func holdAndRelease() { #expect(run(held + [(.keyUp, 2)]).outputs == [.start, .confirm, .finish]) }
@Test func releaseBeforeAnyTickStillConfirms() { #expect(run([(.keyDown, 0), (.keyUp, 2)]).outputs == [.start, .confirm, .finish]) }
@Test func singleTapDiscards() { #expect(run([(.keyDown, 0), (.keyUp, 0.1), (.tick, 0.51)]).outputs == [.start, .cancel(silent: true)]) }
@Test func doubleTapHandsFree() { #expect(run(handsFree + [(.tick, 5), (.keyDown, 8), (.keyUp, 8.1)]).outputs == [.start, .confirm, .finish]) }
@Test func chordEarly() {
    let r = run([(.keyDown, 0), (.otherKey, 0.5), (.keyUp, 0.7)])
    #expect(r.outputs == [.start, .chord])
    #expect(!r.machine.isActive)
}
@Test func keyLateWhileHeld() { #expect(run(held + [(.otherKey, 3), (.keyUp, 4)]).outputs == [.start, .confirm, .interrupt, .finish]) }
@Test func mouseWhileActive() { #expect(run(held + [(.mouseDown, 0.6)]).outputs == [.start, .confirm, .interrupt]) }
@Test func escapeCancels() { #expect(run([(.keyDown, 0), (.escape, 1), (.keyUp, 1.5)]).outputs == [.start, .cancel(silent: false)]) }
@Test func idleIgnores() {
    let r = run([(.escape, 0), (.otherKey, 1), (.mouseDown, 2), (.keyUp, 3), (.tick, 4), (.tapLost, 5)])
    #expect(r.outputs == [])
    #expect(!r.machine.isActive)
}
@Test func tapLostFinishes() { #expect(run(held + [(.tapLost, 4)]).outputs == [.start, .confirm, .finish]) }
@Test func handsFreeTimeout() { #expect(run(handsFree + [(.tick, 600.4)]).outputs == [.start, .confirm, .finish]) }
@Test func slowSecondTapStartsOver() {
    #expect(run([(.keyDown, 0), (.keyUp, 0.1), (.keyDown, 0.9)]).outputs == [.start, .cancel(silent: true), .start])
}

@Test func aVeryLongHoldFinishes() { #expect(run(held + [(.tick, 600.1)]).outputs == [.start, .confirm, .finish]) }

@Test func resetReturnsToIdle() {
    var machine = run(handsFree).machine
    machine.reset()
    #expect(!machine.isActive)
    #expect(machine.handle(.keyDown, at: 5) == [.start])
}

private func runLocking(_ steps: [(GestureInput, Double)]) -> (outputs: [GestureOutput], machine: GestureMachine) {
    var machine = GestureMachine(tapLocks: true)
    let outputs = steps.flatMap { machine.handle($0.0, at: $0.1) }
    return (outputs, machine)
}

@Test func oneClickLocksTheRecording() {
    let r = runLocking([(.keyDown, 0), (.keyUp, 0.1), (.tick, 0.7), (.tick, 5)])
    #expect(r.outputs == [.start, .confirm])
    #expect(r.machine.isActive)
}
@Test func theNextClickFinishes() {
    let r = runLocking([(.keyDown, 0), (.keyUp, 0.1), (.keyDown, 6), (.keyUp, 6.1)])
    #expect(r.outputs == [.start, .confirm, .finish])
    #expect(!r.machine.isActive)
}
@Test func holdingStillWorksWhenClicksLock() {
    #expect(runLocking(held + [(.keyUp, 2)]).outputs == [.start, .confirm, .finish])
}
@Test func onlyTheMicrophoneKeyLocksOnOneClick() {
    #expect(DictationKey.microphone.locksOnClick)
    #expect(![DictationKey.fn, .rightOption, .rightCommand].contains { $0.locksOnClick })
}
