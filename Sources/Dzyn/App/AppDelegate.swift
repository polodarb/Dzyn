import AppKit
import DzynCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: AppModel
    private let dictation: DictationService
    private var openWindow: (() -> Void)?
    private var launchedAtLogin = false
    private var signalSources: [DispatchSourceSignal] = []

    override init() {
        let settings = DzynCore.Settings()
        let history = History(file: .applicationSupportDirectory.appending(path: "Dzyn/history.json"), settings: settings)
        dictation = DictationService(settings: settings, history: history)
        model = AppModel(settings: settings, history: history, dictation: dictation)
    }

    func attach(openWindow: @escaping () -> Void) {
        self.openWindow = openWindow
    }

    func showWindow(at page: Page? = nil) {
        if let page { model.page = page }
        openWindow?()
        NSApp.activate()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Takes the event over from SwiftUI, which only reads it to present windows; the window opens below instead.
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleOpenApplication(_:reply:)),
            forEventClass: AEEventClass(kCoreEventClass), andEventID: AEEventID(kAEOpenApplication))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        restoreKeyOnTerminationSignals()
        dictation.start()
        if !Permission.allGranted {
            showWindow(at: .settings)
        } else if !launchedAtLogin {
            showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        dictation.stop()
    }

    @objc private func handleOpenApplication(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        let launch = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        launchedAtLogin = launch == OSType(keyAELaunchedAsLogInItem)
    }

    private func restoreKeyOnTerminationSignals() {
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signalSources.append(source)
        }
    }
}
