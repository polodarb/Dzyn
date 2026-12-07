import AppKit
import DzynCore
import Observation
import ServiceManagement

@Observable
final class AppModel {
    var page: Page = .home
    var historyQuery = ""
    private(set) var problem: String?
    private(set) var grantedPermissions: Set<Permission.ID> = []
    private(set) var launchesAtLogin = false

    var language: LanguageChoice {
        didSet { settings.language = language }
    }

    var key: DictationKey {
        didSet {
            guard key != oldValue else { return }
            settings.key = key
            dictation.restartMonitor()
        }
    }

    var keepsHistory: Bool {
        didSet { settings.keepHistory = keepsHistory }
    }

    var retention: Retention {
        didSet {
            settings.retention = retention
            history.prune()
        }
    }

    @ObservationIgnored let history: History
    @ObservationIgnored private let settings: DzynCore.Settings
    @ObservationIgnored private let dictation: DictationService

    init(settings: DzynCore.Settings, history: History, dictation: DictationService) {
        (self.settings, self.history, self.dictation) = (settings, history, dictation)
        language = settings.language
        key = settings.key
        keepsHistory = settings.keepHistory
        retention = settings.retention
    }

    /// Reads again what can change outside the app.
    func refresh() {
        problem = dictation.problem
        grantedPermissions = Set(Permission.all.filter { $0.isGranted() }.map(\.id))
        launchesAtLogin = SMAppService.mainApp.status == .enabled
        history.prune()
    }

    func copy(_ text: String) {
        dictation.copy(text)
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
        refresh()
    }
}
