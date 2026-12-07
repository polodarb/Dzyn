import Foundation
import Testing
@testable import DzynCore

let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let modelsDirectory = packageRoot.appendingPathComponent("Resources/models")

/// Spoken by a system voice when the tests run: recordings of Apple's voices are not ours to publish.
private func spoken(_ text: String, voice: String) throws -> [Float] {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("dzyn-\(UUID().uuidString).wav")
    defer { try? FileManager.default.removeItem(at: file) }
    let say = Process()
    say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    say.arguments = ["-v", voice, "-o", file.path, "--file-format=WAVE", "--data-format=LEI16@16000", text]
    try say.run()
    say.waitUntilExit()
    return try readWav16kMono(file)
}

private let engine = Result { try TinyASREngine(modelsDirectory: modelsDirectory, threads: performanceCoreCount()) }

@Suite(.serialized) struct EngineTests {
    @Test func languagesContainEnRuUk() throws {
        #expect(Set(["en", "ru", "uk"]).isSubset(of: try engine.get().languages))
    }

    @Test func missingModelThrowsLoad() {
        #expect { try TinyASREngine(modelsDirectory: URL(fileURLWithPath: "/nonexistent"), threads: 1) } throws: {
            if case EngineError.load = $0 { return true }
            return false
        }
    }

    @Test func russianSpeechProducesCommit() throws {
        try check("Привет, давай созвонимся завтра.", voice: "Milena", language: "ru", expected: "завтра")
    }

    @Test func englishSpeechProducesCommit() throws {
        try check("Hello, let's meet tomorrow.", voice: "Samantha", language: "en", expected: "tomorrow")
    }

    private func check(_ text: String, voice: String, language: String, expected: String) throws {
        let session = try engine.get().makeSession(languages: [language], startLanguage: nil)
        let audio = try spoken(text, voice: voice)
        var events: [EngineEvent] = []
        for start in stride(from: 0, to: audio.count, by: 1600) {
            events += try session.push(Array(audio[start..<min(start + 1600, audio.count)]))
        }
        events += try session.finish()
        let committed = events.compactMap { if case .commit(let words) = $0 { assemble(words) } else { nil } }
        #expect(committed.joined(separator: " ").lowercased().contains(expected))
        let firstPartial = events.firstIndex { if case .partial = $0 { true } else { false } }
        let firstCommit = events.firstIndex { if case .commit = $0 { true } else { false } }
        #expect(firstPartial != nil && firstCommit != nil && firstPartial! < firstCommit!)
        #expect(try session.finish().isEmpty)
        #expect(session.language == language)
    }
}

@Test func engineThreadsAreCappedAtFour() {
    #expect(engineThreadCount(performanceCores: 10) == 4)
    #expect(engineThreadCount(performanceCores: 2) == 2)
}
