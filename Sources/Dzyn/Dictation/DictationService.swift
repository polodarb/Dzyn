import AppKit
import AVFoundation
import DzynCore

/// Loads the speech engine, listens to the dictation key and shows the dictation under the notch.
final class DictationService {
    private let settings: DzynCore.Settings
    private let history: History
    private let engineQueue = DispatchQueue(label: "dev.dzyn.engine", qos: .userInteractive)
    private let overlay = CapsulePanel()
    private let sink = SystemTextSink()
    private var controller: DictationController?
    private var monitor: HotkeyMonitor?
    private var retry: Timer?
    private var loadError: String?
    private var keyError: String?

    init(settings: DzynCore.Settings, history: History) {
        (self.settings, self.history) = (settings, history)
    }

    /// Why dictation does not work right now, or nil.
    var problem: String? {
        if let loadError { return loadError }
        if controller == nil { return "Loading the speech model…" }
        if monitor == nil { return keyError ?? "Waiting for the Accessibility permission" }
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized { return "No microphone permission" }
        return nil
    }

    func start() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        overlay.prepare()
        loadEngine()
    }

    func stop() {
        monitor?.stop()
    }

    func copy(_ text: String) {
        sink.copyLocally(text)
    }

    /// Retries every two seconds until the Accessibility permission is granted.
    func restartMonitor() {
        retry?.invalidate()
        retry = nil
        monitor?.stop()
        monitor = nil
        guard let controller else { return }
        let next = HotkeyMonitor(key: settings.key) { controller.handle($0) }
        do {
            try next.start()
            monitor = next
            keyError = nil
        } catch {
            keyError = error is HotkeyError ? nil : error.localizedDescription
            if let keyError { overlay.show(.engineFailed(keyError)) }
            if error is KeyRemapError { return }
            retry = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in self?.restartMonitor() }
        }
    }

    private func loadEngine() {
        let settings = settings
        let models = Self.modelsDirectory
        engineQueue.async { [weak self] in
            guard let self else { return }
            do {
                let engine = try TinyASREngine(modelsDirectory: models, threads: engineThreadCount())
                let controller = DictationController(
                    engine: engine, mic: MicCapture(), sink: sink, ui: overlay,
                    languages: { settings.language.codes },
                    queue: { [engineQueue] work in engineQueue.async(execute: work) })
                controller.onAbort = { [weak self] in DispatchQueue.main.async { self?.monitor?.dictationEnded() } }
                controller.onFinished = { [weak self] text in DispatchQueue.main.async { self?.history.add(text) } }
                DispatchQueue.main.async {
                    self.controller = controller
                    self.restartMonitor()
                }
            } catch {
                DispatchQueue.main.async {
                    let message = "Speech model failed to load: \(error)"
                    self.loadError = message
                    self.overlay.show(.engineFailed(message))
                }
            }
        }
    }

    private static var modelsDirectory: URL {
        let bundled = Bundle.main.resourceURL?.appendingPathComponent("models")
        return bundled.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
            ?? URL(fileURLWithPath: "Resources/models")
    }
}
