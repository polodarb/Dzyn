public enum Notice: Equatable { case held(HoldReason), microphoneFailed(String), engineFailed(String) }

public protocol DictationUI: AnyObject {
    /// `committed` is the dictation's final text, `partial` what may still change.
    func showListening(committed: String, partial: String, level: Float)
    func show(_ n: Notice)
    func hide()
}

/// Connects gestures, microphone, engine and insertion. All state lives on the queue given to `init`;
/// the UI is called from that queue too.
public final class DictationController {
    private struct Dictation {
        let id: Int
        let session: SpeechSession
        let start: FocusSnapshot
        var confirmed = false
        var waiting = ""        // committed before the gesture was confirmed
        var committed = ""      // everything final so far
        var inserted = ""
        var held: HoldReason?
        var unsent = ""         // goes to the clipboard at the end
        var secret = false      // secure input was seen: a password, perhaps
        var partial = ""
    }

    private let engine: SpeechEngine
    private let mic: MicSource
    private let sink: TextSink
    private let ui: DictationUI
    private let languages: () -> [String]
    private let queue: (@escaping () -> Void) -> Void
    private var current: Dictation?
    private var count = 0
    private var lastLanguage: String?
    /// Both are called on the controller's queue. `onAbort`: a dictation ended without a gesture asking for it.
    /// `onFinished`: the whole text of a dictation that may be remembered, so neither a cancelled one nor one made
    /// under secure input.
    public var onAbort: (() -> Void)?
    public var onFinished: ((String) -> Void)?

    public init(engine: SpeechEngine, mic: MicSource, sink: TextSink, ui: DictationUI,
                languages: @escaping () -> [String], queue: @escaping (@escaping () -> Void) -> Void) {
        (self.engine, self.mic, self.sink, self.ui, self.languages, self.queue) = (engine, mic, sink, ui, languages, queue)
    }

    public func handle(_ o: GestureOutput) {
        queue { [self] in
            switch o {
            case .start: begin()
            case .confirm: confirm()
            case .finish: finish()
            case .cancel: cancel()
            case .chord:
                // a key combination, not speech, unless text is already in the field
                if current?.inserted.isEmpty == true { cancel() } else { hold(.userInterfered); finish() }
            case .interrupt: hold(.userInterfered)
            }
        }
    }

    private func begin() {
        if current != nil { finish() }
        count += 1
        let id = count
        // the microphone first, so the first word is not lost; its callbacks queue up behind this method
        do {
            try mic.start(onSamples: { [weak self] samples, level in
                self?.queue { self?.hear(samples, level: level, in: id) }
            }, onFailure: { [weak self] error in
                self?.queue { self?.microphoneFailed(error, in: id) }
            })
        } catch {
            ui.show(.microphoneFailed(error.localizedDescription))
            onAbort?()
            return
        }
        do {
            let session = try engine.makeSession(languages: languages(), startLanguage: lastLanguage)
            current = Dictation(id: id, session: session, start: sink.snapshot())
        } catch {
            mic.stop()
            ui.show(.engineFailed(error.localizedDescription))
            onAbort?()
            return
        }
        ui.showListening(committed: "", partial: "", level: 0)
    }

    private func hear(_ samples: [Float], level: Float, in id: Int) {
        guard let d = current, d.id == id else { return }
        do {
            process(try d.session.push(samples))
            if let now = current { ui.showListening(committed: now.committed, partial: now.partial, level: level) }
        } catch {
            end(failure: .engineFailed(error.localizedDescription))
            onAbort?()
        }
    }

    private func microphoneFailed(_ error: Error, in id: Int) {
        guard current?.id == id else { return }
        finish(failure: .microphoneFailed(error.localizedDescription))
        onAbort?()
    }

    private func process(_ events: [EngineEvent]) {
        for event in events {
            switch event {
            case .commit(let words):
                current?.partial = ""
                let text = assemble(words)
                guard !text.isEmpty else { continue }
                current?.committed += text + " "
                if current?.confirmed == true { emit(text + " ") } else { current?.waiting += text + " " }
            case .partial(let open, let tail):
                current?.partial = assemble(open + tail)
            case .language, .endOfTurn:
                break
            }
        }
    }

    private func confirm() {
        guard let d = current, !d.confirmed else { return }
        current?.confirmed = true
        current?.waiting = ""
        if !d.waiting.isEmpty { emit(d.waiting) }
    }

    /// Types the text into the focused field, or keeps it for the clipboard. Once held, stays held.
    private func emit(_ text: String) {
        guard var d = current else { return }
        if d.held == nil {
            let now = sink.snapshot()
            if now.secureInput { d.secret = true }
            d.held = holdReason(start: d.start, now: now)
        }
        if d.held == nil {
            do {
                try sink.insert(text)
                d.inserted += text
            } catch {
                d.held = .noTarget
            }
        }
        if d.held != nil { d.unsent += text }
        current = d
    }

    private func hold(_ reason: HoldReason) {
        if current?.held == nil { current?.held = reason }
    }

    private func finish(failure: Notice? = nil) {
        guard current != nil else { return }
        mic.stop()
        confirm()
        guard let session = current?.session else { return }
        var failure = failure
        do { process(try session.finish()) } catch { failure = .engineFailed(error.localizedDescription) }
        if current?.committed.isEmpty == false { lastLanguage = session.language }
        end(failure: failure)
    }

    /// Closes the current dictation: text that could not be typed goes to the clipboard, and the user is told once.
    private func end(failure: Notice?) {
        guard let d = current else { return }
        mic.stop()
        current = nil
        if !d.committed.isEmpty, !d.secret, !d.start.secureInput, !sink.snapshot().secureInput {
            onFinished?(String(d.committed.dropLast()))
        }
        let held = d.unsent.isEmpty ? nil : d.held
        if held != nil { sink.copyLocally(d.unsent) }
        switch (failure, held) {
        case (.microphoneFailed(let message)?, .some): ui.show(.microphoneFailed("\(message). The rest is on the clipboard"))
        case (let failure?, _): ui.show(failure)
        case (nil, let held?): ui.show(.held(held))
        case (nil, nil): ui.hide()
        }
    }

    private func cancel() {
        guard current != nil else { return }
        mic.stop()
        current = nil
        ui.hide()
    }
}
