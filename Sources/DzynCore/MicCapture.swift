import AVFoundation

public protocol MicSource: AnyObject {
    func start(onSamples: @escaping ([Float], _ level: Float) -> Void, onFailure: @escaping (Error) -> Void) throws
    func stop()
}

public enum MicError: LocalizedError {
    case noInput, changed

    public var errorDescription: String? {
        switch self {
        case .noInput: "No microphone available"
        case .changed: "The microphone changed or disappeared"
        }
    }
}

/// The default input device as mono 16 kHz Float32. Callbacks arrive on audio threads.
public final class MicCapture: MicSource {
    private var engine: AVAudioEngine?
    private var observer: NSObjectProtocol?

    public init() {}

    public func start(onSamples: @escaping ([Float], Float) -> Void, onFailure: @escaping (Error) -> Void) throws {
        stop()
        // a new engine every time picks up the current default device
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw MicError.noInput }
        let resampler = try Resampler(from: format)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            do {
                let samples = try resampler.convert(buffer)
                if !samples.isEmpty { onSamples(samples, level(of: samples)) }
            } catch {
                onFailure(error)
            }
        }
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak engine] _ in
            if engine?.isRunning != true { onFailure(MicError.changed) }
        }
        self.engine = engine
        do {
            engine.prepare()
            try engine.start()
        } catch {
            stop()
            throw error
        }
    }

    public func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }
}

/// Loudness of a chunk, 0...1 (RMS, scaled so that normal speech fills most of the range).
public func level(of samples: [Float]) -> Float {
    guard !samples.isEmpty else { return 0 }
    let rms = (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    return min(1, rms * 8)
}
