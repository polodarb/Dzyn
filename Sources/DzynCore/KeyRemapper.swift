import Foundation

public struct KeyMapping: Equatable {
    public let src, dst: UInt64
    public init(src: UInt64, dst: UInt64) { (self.src, self.dst) = (src, dst) }
}

/// The microphone key (consumer usage "Voice Command") sends F18 (keycode 79) instead, so system dictation never sees it.
public let micKeyMapping = KeyMapping(src: 0xC000000CF, dst: 0x70000006D)

public func adding(_ m: KeyMapping, to existing: [KeyMapping]) -> [KeyMapping] {
    existing.filter { $0.src != m.src } + [m]
}

public func removing(_ m: KeyMapping, from existing: [KeyMapping]) -> [KeyMapping] {
    existing.filter { $0 != m }
}

/// Parses the output of `hidutil property --get UserKeyMapping`.
public func parseKeyMappings(_ output: String) -> [KeyMapping] {
    func number(_ key: String, in block: Substring) -> UInt64? {
        guard let found = block.range(of: "\(key) = ") else { return nil }
        return UInt64(block[found.upperBound...].prefix { $0.isNumber })
    }
    let all: [KeyMapping] = output.split(separator: "}").compactMap { block in
        guard let src = number("HIDKeyboardModifierMappingSrc", in: block),
              let dst = number("HIDKeyboardModifierMappingDst", in: block) else { return nil }
        return KeyMapping(src: src, dst: dst)
    }
    // one block per HID service: keep each mapping once
    return all.reduce(into: []) { unique, m in if !unique.contains(m) { unique.append(m) } }
}

public enum KeyRemapError: LocalizedError {
    case perKeyboardMappings

    public var errorDescription: String? {
        "Your keyboards have different key remappings, so the microphone key can't be taken over safely. Pick another dictation key."
    }
}

/// The mappings of a `hidutil --get` table, which has one value per HID service. `hidutil --set` writes one list to all
/// of them, so this refuses when keyboards differ in anything but Dzyn's own mapping.
public func commonKeyMappings(_ output: String) throws -> [KeyMapping] {
    let rows = output.components(separatedBy: "UserKeyMapping")
    guard rows.count > 1 else { return parseKeyMappings(output) }
    let foreign = rows.dropFirst().map { removing(micKeyMapping, from: parseKeyMappings($0)) }
    let sorted = foreign.map { $0.sorted { ($0.src, $0.dst) < ($1.src, $1.dst) } }
    guard sorted.allSatisfy({ $0 == sorted[0] }) else { throw KeyRemapError.perKeyboardMappings }
    return parseKeyMappings(output).contains(micKeyMapping) ? foreign[0] + [micKeyMapping] : foreign[0]
}

public protocol HidutilRunner {
    func read() throws -> [KeyMapping]
    func write(_ m: [KeyMapping]) throws
}

public struct SystemHidutil: HidutilRunner {
    public init() {}

    public func read() throws -> [KeyMapping] {
        try commonKeyMappings(try run(["property", "--get", "UserKeyMapping"]))
    }

    public func write(_ m: [KeyMapping]) throws {
        let entries = m.map { "{\"HIDKeyboardModifierMappingSrc\":\($0.src),\"HIDKeyboardModifierMappingDst\":\($0.dst)}" }
        _ = try run(["property", "--set", "{\"UserKeyMapping\":[\(entries.joined(separator: ","))]}"])
    }

    private func run(_ arguments: [String]) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = arguments
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Applies the microphone key mapping while keeping everything else the user has mapped.
public final class KeyRemapper {
    private let runner: HidutilRunner
    private var applied = false
    private var replaced: KeyMapping?

    public init(runner: HidutilRunner = SystemHidutil()) { self.runner = runner }

    public func apply() throws {
        let current = try runner.read()
        if !applied { replaced = current.first { $0.src == micKeyMapping.src && $0 != micKeyMapping } }
        try runner.write(adding(micKeyMapping, to: current))
        applied = true
    }

    /// Removes a mapping a crashed run left behind.
    public func removeLeftover() throws {
        let current = try runner.read()
        if !applied && current.contains(micKeyMapping) { try runner.write(removing(micKeyMapping, from: current)) }
    }

    public func restore() throws {
        guard applied else { return }
        var mappings = removing(micKeyMapping, from: try runner.read())
        if let replaced { mappings = adding(replaced, to: mappings) }
        try runner.write(mappings)
        applied = false
    }
}
