import SwiftUI

@main
struct DzynApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        // The delegate decides when the window opens: a launch at login keeps it closed.
        let _ = appDelegate.attach { [openWindow] in openWindow(id: MainView.windowID) }

        Window("Dzyn", id: MainView.windowID) {
            MainView(model: appDelegate.model)
        }
        .defaultSize(width: 980, height: 740)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Dzyn") {
                    NSApp.orderFrontStandardAboutPanel(options: [.credits: Credits.panel])
                    NSApp.activate()
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { appDelegate.showWindow(at: .settings) }
                    .keyboardShortcut(",")
            }
        }
    }
}
