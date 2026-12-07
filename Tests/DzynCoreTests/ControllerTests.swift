import Testing
@testable import DzynCore

@Test func commitBeforeConfirmIsBuffered() {
    let r = Rig()
    r.controller.handle(.start)
    r.hear(commit("Привет."))
    #expect(r.sink.inserted == [])
    r.controller.handle(.confirm)
    #expect(r.sink.inserted == ["Привет. "])
}

@Test func finishInsertsRemainderWithTrailingSpace() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit("Привет."))
    r.session.finishResult = [commit("Пока.")]
    r.controller.handle(.finish)
    #expect(r.sink.inserted == ["Привет. ", "Пока. "])
    #expect(r.finished.values == ["Привет. Пока."])
    #expect(!r.mic.running)
    #expect(r.ui.hidden)
}

@Test func silentCancelInsertsNothing() {
    let r = Rig()
    r.controller.handle(.start)
    r.hear(commit("Да."))
    r.controller.handle(.cancel(silent: true))
    #expect(r.sink.inserted == [] && r.sink.copied == [])
    #expect(r.finished.values == [])
    #expect(!r.mic.running && r.ui.hidden)
}

@Test func escapeKeepsInsertedDropsRest() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit("Привет."))
    r.session.finishResult = [commit("Лишнее.")]
    r.controller.handle(.cancel(silent: false))
    #expect(r.sink.inserted == ["Привет. "] && r.sink.copied == [])
    #expect(r.finished.values == [])
}

@Test func chordWithNothingInsertedCancels() {
    let r = Rig()
    r.controller.handle(.start)
    r.hear(commit("Да."))
    r.controller.handle(.chord)
    #expect(r.sink.inserted == [] && r.sink.copied == [])
    #expect(!r.mic.running)
}

@Test func chordAfterInsertionFinishesHeld() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit("Привет."))
    r.session.finishResult = [commit("Пока.")]
    r.controller.handle(.chord)
    #expect(r.sink.inserted == ["Привет. "] && r.sink.copied == ["Пока. "])
    #expect(r.ui.notices == [.held(.userInterfered)])
    #expect(!r.mic.running)
}

@Test func interruptHoldsAndCopiesRemainderOnFinish() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit("Привет."))
    r.controller.handle(.interrupt)
    r.session.finishResult = [commit("Пока.")]
    r.controller.handle(.finish)
    #expect(r.sink.inserted == ["Привет. "] && r.sink.copied == ["Пока. "])
    #expect(r.ui.notices == [.held(.userInterfered)])
}

@Test func appChangeHoldsAndStaysHeld() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.sink.focus.pid = 2
    r.hear(commit("Раз."))
    r.sink.focus.pid = 1
    r.hear(commit("Два."))
    r.controller.handle(.finish)
    #expect(r.sink.inserted == [] && r.sink.copied == ["Раз. Два. "])
    #expect(r.ui.notices == [.held(.appChanged)])
}

@Test func secureInputCopies() {
    let r = Rig()
    r.sink.focus.secureInput = true
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.session.finishResult = [commit("Секрет.")]
    r.controller.handle(.finish)
    #expect(r.sink.inserted == [] && r.sink.copied == ["Секрет. "])
    #expect(r.ui.notices == [.held(.secureInput)])
}

@Test func partialGoesOnlyToUI() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(.partial(open: [word("давай")], tail: [word("созвон")]))
    #expect(r.ui.partials.last == "давай созвон")
    #expect(r.sink.inserted == [])
}

@Test func committedTextStaysOnScreen() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit("привет"))
    r.hear(.partial(open: [word("давай")], tail: []))
    #expect(r.ui.committed.last == "привет ")
    #expect(r.ui.partials.last == "давай")
}

@Test func silenceInsertsNothing() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.hear(commit())
    r.session.finishResult = [commit()]
    r.controller.handle(.finish)
    #expect(r.sink.inserted == [] && r.sink.copied == [])
    #expect(r.finished.values == [])
}

@Test func staleCallbacksDoNotLeakIntoNextDictation() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm); r.controller.handle(.finish)
    r.controller.handle(.start)
    r.mic.samples[0]([1], 1)
    r.mic.failures[0](FakeMic.Broken())
    #expect(r.engine.sessions[1].pushes == 0)
    #expect(r.mic.running && r.ui.notices == [])
}

@Test func micFailureFinishesKeepsTextAndNotifies() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.session.finishResult = [commit("Хвост.")]
    r.mic.failures.last!(MicError.changed)
    #expect(r.sink.inserted == ["Хвост. "])
    #expect(r.ui.notices == [.microphoneFailed("The microphone changed or disappeared")])
    #expect(r.aborts.count == 1)
    r.controller.handle(.finish)
    #expect(r.sink.inserted == ["Хвост. "])
}

@Test func micStartFailureNotifies() {
    let r = Rig()
    r.mic.failsToStart = true
    r.controller.handle(.start); r.controller.handle(.confirm); r.controller.handle(.finish)
    #expect(r.ui.notices.count == 1)
    #expect(r.sink.inserted == [])
}

@Test func detectedLanguageBecomesNextStartLanguage() {
    let r = Rig()
    r.session.language = "uk"
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.session.finishResult = [commit("Так.")]
    r.controller.handle(.finish)
    r.controller.handle(.start)
    #expect(r.engine.startLanguages == [nil, "uk"])
}

@Test func microphoneStartsBeforeSessionAndSnapshot() {
    let r = Rig()
    let order = Counter()
    r.mic.log = order.add; r.engine.log = order.add; r.sink.log = order.add
    r.controller.handle(.start)
    #expect(order.values == ["mic", "session", "snapshot"])
}

@Test func failedStartsAbortTheGesture() {
    let r = Rig()
    r.mic.failsToStart = true
    r.controller.handle(.start)
    r.mic.failsToStart = false
    r.engine.failsToStart = true
    r.controller.handle(.start)
    #expect(r.aborts.count == 2)
    #expect(!r.mic.running)
}

@Test func engineFailureKeepsHeldTextAndAborts() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.controller.handle(.interrupt)
    r.hear(commit("Раз."))
    r.session.failsToPush = true
    r.mic.samples.last!([0], 0)
    #expect(r.sink.copied == ["Раз. "])
    #expect(r.aborts.count == 1 && !r.mic.running)
    #expect(r.ui.notices.count == 1)
}

@Test func microphoneFailureStillSaysTextIsOnTheClipboard() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.controller.handle(.interrupt)
    r.session.finishResult = [commit("Хвост.")]
    r.mic.failures.last!(MicError.changed)
    #expect(r.ui.notices == [.microphoneFailed("The microphone changed or disappeared. The rest is on the clipboard")])
}

@Test func heldDictationIsStillReported() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.controller.handle(.interrupt)
    r.session.finishResult = [commit("Пока.")]
    r.controller.handle(.finish)
    #expect(r.finished.values == ["Пока."])
}

@Test func dictationUnderSecureInputIsNeverReported() {
    let r = Rig()
    r.sink.focus.secureInput = true
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.session.finishResult = [commit("Пароль.")]
    r.controller.handle(.finish)
    #expect(r.finished.values == [])
}

@Test func secureInputPartWayThroughKeepsTheWholeDictationOut() {
    let r = Rig()
    r.controller.handle(.start); r.controller.handle(.confirm)
    r.controller.handle(.interrupt)
    r.hear(commit("Раз."))
    r.sink.focus.secureInput = true
    r.session.finishResult = [commit("Пароль.")]
    r.controller.handle(.finish)
    #expect(r.finished.values == [])
}
