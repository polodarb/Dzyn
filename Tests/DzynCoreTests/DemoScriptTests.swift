import Testing
@testable import DzynCore

private let click = DemoScript(holdsKey: false)
private let hold = DemoScript(holdsKey: true)

@Test func nothingShowsBeforeTheKeyIsPressed() {
    let frame = click.frame(at: 0.3)
    #expect(frame.spread == 0 && frame.wave == 0 && !frame.overlayVisible)
    #expect(frame.committed.isEmpty && frame.partial.isEmpty && frame.typed.isEmpty)
    #expect(frame.keyDepth == 0)
}

@Test func theShadeGrowsLikeTheOverlay() {
    #expect(abs(click.frame(at: DemoScript.firstPress + 0.175).spread - 0.5) < 1e-9)
    #expect(click.frame(at: DemoScript.firstPress + 0.35).spread == 1)
    #expect(abs(click.frame(at: DemoScript.firstPress + 0.375).wave - 0.5) < 1e-9)
    #expect(click.frame(at: DemoScript.firstPress + 1).wave == 1)
}

@Test func theSecondClickTakesItAllBack() {
    let end = click.frame(at: DemoScript.secondPress + 0.6)
    #expect(end.spread == 0 && !end.overlayVisible)
    #expect(abs(click.frame(at: DemoScript.secondPress + 0.25).wave - 0.5) < 1e-9)
}

@Test func wordsArriveAsTheRecognizerSendsThem() {
    #expect(click.frame(at: 1.2).partial == "Let\u{2019}s")
    let corrected = click.frame(at: 3.0)
    #expect(corrected.committed == "Let\u{2019}s move the release to Thursday.")
    #expect(corrected.partial == "I\u{2019}ll sent the")
    #expect(click.frame(at: 3.3).partial == "I\u{2019}ll send the notes")
}

@Test func finishedSentencesAreTyped() {
    #expect(click.frame(at: 2.0).typed.isEmpty)
    #expect(click.frame(at: 2.4).typed == "Let\u{2019}s move the release to Thursday.")
    #expect(click.frame(at: 5).typed == "Let\u{2019}s move the release to Thursday. I\u{2019}ll send the notes tonight.")
}

@Test func aClickedKeyComesBackUpAndAHeldOneStaysDown() {
    #expect(click.frame(at: DemoScript.firstPress + 0.1).keyDepth > 0.5)
    #expect(click.frame(at: 3).keyDepth == 0)
    #expect(hold.frame(at: 3).keyDepth > 0.5)
    #expect(hold.frame(at: DemoScript.secondPress + 0.7).keyDepth == 0)
}

@Test func theKeyLightsUpWhileListening() {
    #expect(click.frame(at: 3).keyLight > click.frame(at: 0.2).keyLight)
}

@Test func theDemoRepeats() {
    #expect(click.frame(at: 3) == click.frame(at: 3 + DemoScript.cycle))
}

@Test func aFainterRippleKeepsLeavingTheNotchWhileListening() {
    let first = DemoScript.firstPress + DemoScript.pulseDelay
    let midway = click.frame(at: first + DemoScript.pulseDuration / 2)
    #expect(midway.wave > 0 && midway.wave < 1)
    #expect(midway.waveStrength == DemoScript.pulseStrength)
    let next = click.frame(at: first + DemoScript.pulsePeriod + DemoScript.pulseDuration / 2)
    #expect(abs(next.wave - midway.wave) < 1e-9)
}

@Test func theFirstRippleIsFullStrengthAndNothingPulsesAfterTheEnd() {
    #expect(click.frame(at: DemoScript.firstPress + 0.3).waveStrength == 1)
    #expect(click.frame(at: DemoScript.secondPress + 1).wave == 0)
}
