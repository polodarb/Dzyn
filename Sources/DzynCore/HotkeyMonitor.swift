import Carbon.HIToolbox
import CoreGraphics
import Foundation

public enum DictationKey: String, CaseIterable {
    case microphone, fn, rightOption, rightCommand

    var keyCode: Int64 {
        switch self {
        case .microphone: 79  // F18, see micKeyMapping
        case .fn: 63
        case .rightOption: 61
        case .rightCommand: 54
        }
    }

    /// A modifier gets pressed on its own by accident, so it takes two clicks to lock; the microphone key means one thing.
    public var locksOnClick: Bool { self == .microphone }

    /// The flag bit that is set while this modifier key (and not its left twin) is down.
    var downBit: UInt64 {
        switch self {
        case .microphone: 0
        case .fn: CGEventFlags.maskSecondaryFn.rawValue
        case .rightOption: 0x40
        case .rightCommand: 0x10
        }
    }
}

/// Marks events Dzyn posts itself, so the monitor ignores them.
public let dzynEventTag: Int64 = 0x445A594E

public struct RawKeyEvent {
    public enum Kind { case keyDown, keyUp, flagsChanged, mouseDown }
    public let kind: Kind
    public let keyCode: Int64
    public let flags: CGEventFlags
    public let tag: Int64
    public let isRepeat: Bool

    public init(kind: Kind, keyCode: Int64, flags: CGEventFlags, tag: Int64, isRepeat: Bool) {
        (self.kind, self.keyCode, self.flags, self.tag, self.isRepeat) = (kind, keyCode, flags, tag, isRepeat)
    }
}

public func classify(_ e: RawKeyEvent, key: DictationKey, active: Bool) -> (input: GestureInput?, swallow: Bool) {
    if e.tag == dzynEventTag { return (nil, false) }
    switch e.kind {
    case .mouseDown:
        return (.mouseDown, false)
    case .flagsChanged:
        guard key != .microphone, e.keyCode == key.keyCode else { return (nil, false) }
        return (e.flags.rawValue & key.downBit != 0 ? .keyDown : .keyUp, false)
    case .keyDown:
        if key == .microphone && e.keyCode == key.keyCode { return (e.isRepeat ? nil : .keyDown, true) }
        if key == .fn && e.keyCode == 179 { return (nil, false) }  // the globe key's own key event
        if e.keyCode == 53 && active { return (.escape, true) }
        return (.otherKey, false)
    case .keyUp:
        if key == .microphone && e.keyCode == key.keyCode { return (.keyUp, true) }
        return (nil, false)
    }
}

public enum HotkeyError: Error { case notPermitted }

/// Watches the keyboard and mouse and turns the dictation key into gestures. Use on the main thread.
public final class HotkeyMonitor {
    private let key: DictationKey
    private let onOutput: (GestureOutput) -> Void
    private let remapper = KeyRemapper()
    private var machine: GestureMachine
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var timer: Timer?
    private var secureInput = false

    public init(key: DictationKey, onOutput: @escaping (GestureOutput) -> Void) {
        (self.key, self.onOutput) = (key, onOutput)
        machine = GestureMachine(tapLocks: key.locksOnClick)
    }

    /// Throws `notPermitted` without the Accessibility permission; nothing is changed then.
    public func start() throws {
        stop()
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, info in
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(info!).takeUnretainedValue()
                return monitor.handle(type, event) ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { throw HotkeyError.notPermitted }
        self.tap = tap
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        do {
            if key == .microphone { try remapper.apply() } else { try remapper.removeLeftover() }
        } catch {
            stop()
            throw error
        }
    }

    public func stop() {
        feed(.tapLost)  // never leave a dictation recording
        timer?.invalidate()
        timer = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        (tap, source) = (nil, nil)
        try? remapper.restore()
    }

    /// The dictation ended without a gesture (microphone or engine failure): stop treating keys as part of it.
    public func dictationEnded() {
        machine.reset()
        timer?.invalidate()
        timer = nil
    }

    /// Returns true to swallow the event.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let kind: RawKeyEvent.Kind
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            feed(.tapLost)
            return false
        case .keyDown: kind = .keyDown
        case .keyUp: kind = .keyUp
        case .flagsChanged: kind = .flagsChanged
        default: kind = .mouseDown
        }
        let raw = RawKeyEvent(kind: kind, keyCode: event.getIntegerValueField(.keyboardEventKeycode), flags: event.flags,
                              tag: event.getIntegerValueField(.eventSourceUserData),
                              isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        let result = classify(raw, key: key, active: machine.isActive)
        if let input = result.input { feed(input) }
        return result.swallow
    }

    private func feed(_ input: GestureInput) {
        let wasActive = machine.isActive
        let outputs = machine.handle(input, at: ProcessInfo.processInfo.systemUptime)
        if machine.isActive != wasActive {
            timer?.invalidate()
            timer = nil
            if machine.isActive {
                secureInput = IsSecureEventInputEnabled()
                let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            }
        }
        outputs.forEach(onOutput)
    }

    private func tick() {
        // secure input hides keys from the tap, the release included: finish instead of recording forever
        let secure = IsSecureEventInputEnabled()
        defer { secureInput = secure }
        feed(secure && !secureInput ? .tapLost : .tick)
    }
}
