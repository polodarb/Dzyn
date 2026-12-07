import AppKit
import ApplicationServices
import AVFoundation

struct Permission: Identifiable {
    let id: String
    let purpose: String
    let isGranted: () -> Bool
    private let settingsPane: String
    private let request: () -> Void

    static let all = [
        Permission(
            id: "Microphone", purpose: "Needed to hear you", isGranted: { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized },
            settingsPane: "Privacy_Microphone", request: { AVCaptureDevice.requestAccess(for: .audio) { _ in } }),
        Permission(
            id: "Accessibility", purpose: "Needed to see the dictation key and type text", isGranted: { AXIsProcessTrusted() },
            settingsPane: "Privacy_Accessibility",
            request: { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary) }),
    ]

    static var allGranted: Bool { all.allSatisfy { $0.isGranted() } }

    func openSystemSettings() {
        request()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(settingsPane)")!)
    }
}
