import AppKit
import ApplicationServices
import Carbon.HIToolbox

public protocol TextSink: AnyObject {
    func snapshot() -> FocusSnapshot
    func insert(_ text: String) throws
    func copyLocally(_ text: String)
}

public enum InsertError: Error { case notPermitted, noEvent }

public final class SystemTextSink: TextSink {
    public init() {}

    public func snapshot() -> FocusSnapshot {
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        let element = focusedElement()
        return FocusSnapshot(pid: pid, elementID: element.map { Int(bitPattern: CFHash($0)) },
                             editable: element.flatMap(editability), secureInput: IsSecureEventInputEnabled())
    }

    public func insert(_ text: String) throws {
        guard AXIsProcessTrusted() else { throw InsertError.notPermitted }
        let source = CGEventSource(stateID: .privateState)
        for var chunk in textChunks(text) {
            for down in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { throw InsertError.noEvent }
                event.flags = []  // the dictation key may still be held
                event.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                event.setIntegerValueField(.eventSourceUserData, value: dzynEventTag)
                event.post(tap: .cgSessionEventTap)
            }
        }
    }

    /// Puts text on this Mac's clipboard only (no Universal Clipboard).
    public func copyLocally(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.setString(text, forType: .string)
    }

    private func focusedElement() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    /// true / false only when certain.
    private func editability(_ element: AXUIElement) -> Bool? {
        var settable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(element, kAXSelectedTextRangeAttribute as CFString, &settable) == .success,
           settable.boolValue { return true }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value) == .success,
              let role = value as? String else { return nil }
        if [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) { return true }
        let never = [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, kAXMenuItemRole, kAXImageRole,
                     kAXOutlineRole, kAXTableRole, kAXListRole]
        return never.contains(role) ? false : nil
    }
}
