import AVFoundation
import CTinyASR

public enum TinyASR {
    public static var version: UInt32 { tinyasr_version() }
}

public protocol SpeechSession: AnyObject {
    func push(_ pcm: [Float]) throws -> [EngineEvent]
    func finish() throws -> [EngineEvent]
    var language: String { get }
}

public protocol SpeechEngine: AnyObject {
    /// An empty `languages` means all of the model's.
    func makeSession(languages: [String], startLanguage: String?) throws -> SpeechSession
}

public enum EngineError: Error { case load(String), session }

public func performanceCoreCount() -> Int {
    var count: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard sysctlbyname("hw.perflevel0.physicalcpu", &count, &size, nil, 0) == 0, count > 0 else { return 1 }
    return Int(count)
}

/// Four threads finish fastest; more only burn CPU while spinning between steps (measured on an M4 Max).
public func engineThreadCount(performanceCores: Int = performanceCoreCount()) -> Int { min(4, performanceCores) }

/// Not thread-safe: call the engine and its sessions from one serial queue.
public final class TinyASREngine: SpeechEngine {
    fileprivate let models: OpaquePointer

    public init(modelsDirectory: URL, threads: Int) throws {
        let asr: Data, vad: Data
        do {
            asr = try Data(contentsOf: modelsDirectory.appendingPathComponent("en-ru-uk.tzf"))
            vad = try Data(contentsOf: modelsDirectory.appendingPathComponent("silero_vad.onnx"))
        } catch {
            throw EngineError.load(error.localizedDescription)
        }
        var message = [CChar](repeating: 0, count: 512)
        let loaded = asr.withUnsafeBytes { a in
            vad.withUnsafeBytes { v in
                tinyasr_load(a.bindMemory(to: UInt8.self).baseAddress, a.count,
                             v.bindMemory(to: UInt8.self).baseAddress, v.count, &message, message.count)
            }
        }
        guard let loaded else { throw EngineError.load(String(cString: message)) }
        models = loaded
        tinyasr_set_threads(models, UInt32(max(1, threads)))
    }

    deinit { tinyasr_free(models) }

    public var languages: [String] {
        (0..<tinyasr_lang_count(models)).compactMap { tinyasr_lang(models, $0).map { String(cString: $0) } }
    }

    public func makeSession(languages: [String], startLanguage: String?) throws -> SpeechSession {
        func withOptionalCString<R>(_ s: String?, _ body: (UnsafePointer<CChar>?) -> R) -> R {
            guard let s else { return body(nil) }
            return s.withCString { body($0) }
        }
        let session = withOptionalCString(languages.isEmpty ? nil : languages.joined(separator: ",")) { langs in
            withOptionalCString(startLanguage) { start in
                tinyasr_session_new(models, langs, start, { ProcessInfo.processInfo.systemUptime }, 0)
            }
        }
        guard let session else { throw EngineError.session }
        return TinyASRSession(engine: self, session: session)
    }
}

private final class TinyASRSession: SpeechSession {
    private let engine: TinyASREngine  // the models must outlive the session
    private let session: OpaquePointer

    init(engine: TinyASREngine, session: OpaquePointer) {
        (self.engine, self.session) = (engine, session)
    }

    deinit { tinyasr_session_free(session) }

    func push(_ pcm: [Float]) throws -> [EngineEvent] {
        try events(pcm.withUnsafeBufferPointer { tinyasr_session_push(session, $0.baseAddress, $0.count) })
    }

    func finish() throws -> [EngineEvent] { try events(tinyasr_session_finish(session)) }

    var language: String { tinyasr_session_lang(session).map { String(cString: $0) } ?? "" }

    private func events(_ json: UnsafePointer<CChar>?) throws -> [EngineEvent] {
        guard let json else { throw EngineError.session }
        return try decodeEvents(String(cString: json))
    }
}

/// Reads an audio file as mono 16 kHz samples.
public func readWav16kMono(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
    else { return [] }
    try file.read(into: input)
    return try Resampler(from: file.processingFormat).convert(input, endOfStream: true)
}

/// Converts buffers of one input format to mono 16 kHz Float32.
final class Resampler {
    private let converter: AVAudioConverter?
    private let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    private let ratio: Double

    init(from format: AVAudioFormat) throws {
        ratio = 16000 / format.sampleRate
        if format.sampleRate == 16000 && format.channelCount == 1 && format.commonFormat == .pcmFormatFloat32 {
            converter = nil
        } else {
            guard let c = AVAudioConverter(from: format, to: output) else { throw EngineError.load("unsupported audio format") }
            converter = c
        }
    }

    func convert(_ input: AVAudioPCMBuffer, endOfStream: Bool = false) throws -> [Float] {
        var buffer = input
        if let converter {
            let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 1024
            guard let converted = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return [] }
            var given = false
            var error: NSError?
            converter.convert(to: converted, error: &error) { _, status in
                if given {
                    status.pointee = endOfStream ? .endOfStream : .noDataNow
                    return nil
                }
                given = true
                status.pointee = .haveData
                return input
            }
            if let error { throw error }
            buffer = converted
        }
        guard let data = buffer.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
    }
}
