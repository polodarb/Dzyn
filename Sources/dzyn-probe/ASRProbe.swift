import AVFoundation
import DzynCore
import Foundation

private func cpuSeconds() -> Double {
    var u = rusage()
    getrusage(RUSAGE_SELF, &u)
    func s(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
    return s(u.ru_utime) + s(u.ru_stime)
}

/// Feeds a session and reports timings, all in seconds of audio.
private final class Report {
    private let session: SpeechSession
    private var position = 0.0
    private var speechStart: Double?
    private var firstPartial: Double?
    private var delays: [Double] = []
    private var shown = ""
    private let cpuStart = cpuSeconds()

    init(session: SpeechSession) { self.session = session }

    func push(_ samples: [Float]) throws {
        position += Double(samples.count) / 16000
        if speechStart == nil, level(of: samples) > 0.08 { speechStart = position }
        handle(try session.push(samples))
    }

    private func handle(_ events: [EngineEvent]) {
        for event in events {
            switch event {
            case .commit(let words):
                let delay = position - (words.last?.end ?? position)
                delays.append(delay)
                print(String(format: "%7.2f  COMMIT (+%.2f s)  %@", position, delay, assemble(words)))
            case .partial(let open, let tail):
                let text = assemble(open + tail)
                if firstPartial == nil, !text.isEmpty { firstPartial = position }
                if text != shown, !text.isEmpty { print(String(format: "%7.2f  partial  %@", position, text)) }
                shown = text
            case .language(let code): print(String(format: "%7.2f  language %@", position, code))
            case .endOfTurn(_, let p): print(String(format: "%7.2f  end of turn p=%.2f", position, p))
            }
        }
    }

    func finish() throws {
        let begun = Date()
        handle(try session.finish())
        let took = Date().timeIntervalSince(begun)
        let first = zip(speechStart, firstPartial).map { String(format: "%.2f s", $1 - $0) } ?? "n/a"
        let commits = delays.map { String(format: "%.2f", $0) }.joined(separator: ", ")
        print("\n--- audio \(String(format: "%.1f", position)) s, language \(session.language)")
        print("first partial after speech start: \(first)")
        print("commit delay after last word (s): \(commits)")
        print(String(format: "finish took: %.3f s", took))
        print(String(format: "CPU time / audio duration: %.1f%%", (cpuSeconds() - cpuStart) / max(position, 0.001) * 100))
    }

    private func zip(_ a: Double?, _ b: Double?) -> (Double, Double)? {
        guard let a, let b else { return nil }
        return (a, b)
    }
}

func probeASR(language: String, wav: String?, models: String?, threads: Int?) throws {
    let directory = URL(fileURLWithPath: models ?? "Resources/models")
    let engine = try TinyASREngine(modelsDirectory: directory, threads: threads ?? engineThreadCount())
    let languages = language == "auto" ? ["en", "ru", "uk"] : language.split(separator: ",").map(String.init)
    let report = Report(session: try engine.makeSession(languages: languages, startLanguage: nil))

    if let wav {
        let audio = try readWav16kMono(URL(fileURLWithPath: wav))
        let begun = Date()
        for start in stride(from: 0, to: audio.count, by: 1600) {  // in real time, as a microphone would
            let due = Double(start) / 16000 - Date().timeIntervalSince(begun)
            if due > 0 { Thread.sleep(forTimeInterval: due) }
            try report.push(Array(audio[start..<min(start + 1600, audio.count)]))
        }
        try report.finish()
        return
    }

    let queue = DispatchQueue(label: "probe.engine", qos: .userInteractive)
    let access = DispatchSemaphore(value: 0)
    var granted = false
    AVCaptureDevice.requestAccess(for: .audio) { granted = $0; access.signal() }
    access.wait()
    guard granted else { fail("No microphone access: allow it for your terminal in System Settings > Privacy & Security") }

    let mic = MicCapture()
    try mic.start(onSamples: { samples, _ in
        queue.async {
            do { try report.push(samples) } catch { fail("error: \(error)") }
        }
    }, onFailure: { fail("microphone: \($0.localizedDescription)") })
    print("Listening (\(language)). Speak, then press Return to finish.")
    _ = readLine()
    mic.stop()
    try queue.sync { try report.finish() }
}
