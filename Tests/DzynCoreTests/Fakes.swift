@testable import DzynCore

func word(_ t: String) -> Word { Word(text: t, start: 0, end: 0) }
func commit(_ words: String...) -> EngineEvent { .commit(words.map(word)) }

final class FakeSession: SpeechSession {
    var pushResults: [[EngineEvent]] = []
    var finishResult: [EngineEvent] = []
    var failsToPush = false
    var pushes = 0
    var language = "ru"
    func push(_ pcm: [Float]) throws -> [EngineEvent] {
        pushes += 1
        if failsToPush { throw EngineError.session }
        return pushResults.isEmpty ? [] : pushResults.removeFirst()
    }
    func finish() throws -> [EngineEvent] { finishResult }
}

final class FakeEngine: SpeechEngine {
    var sessions: [FakeSession] = []
    var queued: [FakeSession] = []
    var startLanguages: [String?] = []
    var log: (String) -> Void = { _ in }
    var failsToStart = false
    func makeSession(languages: [String], startLanguage: String?) throws -> SpeechSession {
        log("session")
        if failsToStart { throw EngineError.session }
        startLanguages.append(startLanguage)
        let session = queued.isEmpty ? FakeSession() : queued.removeFirst()
        sessions.append(session)
        return session
    }
}

final class FakeMic: MicSource {
    struct Broken: Error {}
    var failsToStart = false
    var running = false
    var log: (String) -> Void = { _ in }
    var samples: [([Float], Float) -> Void] = []
    var failures: [(Error) -> Void] = []
    func start(onSamples: @escaping ([Float], Float) -> Void, onFailure: @escaping (Error) -> Void) throws {
        log("mic")
        if failsToStart { throw Broken() }
        running = true
        samples.append(onSamples)
        failures.append(onFailure)
    }
    func stop() { running = false }
}

final class FakeSink: TextSink {
    var focus = FocusSnapshot(pid: 1, elementID: 1, editable: true, secureInput: false)
    var inserted: [String] = []
    var copied: [String] = []
    var log: (String) -> Void = { _ in }
    func snapshot() -> FocusSnapshot { log("snapshot"); return focus }
    func insert(_ text: String) throws { inserted.append(text) }
    func copyLocally(_ text: String) { copied.append(text) }
}

final class FakeUI: DictationUI {
    var partials: [String] = []
    var committed: [String] = []
    var notices: [Notice] = []
    var hidden = false
    func showListening(committed: String, partial: String, level: Float) {
        self.committed.append(committed); partials.append(partial); hidden = false
    }
    func show(_ n: Notice) { notices.append(n) }
    func hide() { hidden = true }
}

final class Counter {
    var values: [String] = []
    var count: Int { values.count }
    func add(_ v: String) { values.append(v) }
}

struct Rig {
    let engine = FakeEngine(), mic = FakeMic(), sink = FakeSink(), ui = FakeUI()
    let session = FakeSession()
    let aborts = Counter()
    let finished = Counter()
    let controller: DictationController

    init() {
        engine.queued = [session]
        controller = DictationController(engine: engine, mic: mic, sink: sink, ui: ui, languages: { ["ru"] }, queue: { $0() })
        controller.onAbort = { [aborts] in aborts.add("abort") }
        controller.onFinished = { [finished] in finished.add($0) }
    }

    /// Delivers one chunk of audio for which the session answers `events`.
    func hear(_ events: EngineEvent...) {
        session.pushResults.append(events)
        mic.samples.last!([0, 0], 0.5)
    }
}
