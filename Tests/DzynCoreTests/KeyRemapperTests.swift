import Testing
@testable import DzynCore

private let foreign = KeyMapping(src: 0x700000039, dst: 0x700000029)
private let sameSource = KeyMapping(src: 0xC000000CF, dst: 0x70000003E)

private final class FakeHidutil: HidutilRunner {
    var mappings: [KeyMapping]
    init(_ m: [KeyMapping]) { mappings = m }
    func read() throws -> [KeyMapping] { mappings }
    func write(_ m: [KeyMapping]) throws { mappings = m }
}

@Test func addingKeepsForeignMappings() {
    #expect(adding(micKeyMapping, to: [foreign]) == [foreign, micKeyMapping])
}

@Test func addingTwiceDoesNotDuplicate() {
    #expect(adding(micKeyMapping, to: [micKeyMapping]) == [micKeyMapping])
}

@Test func removingKeepsForeignMappings() {
    #expect(removing(micKeyMapping, from: [foreign, micKeyMapping]) == [foreign])
}

@Test func restoreBringsBackReplacedMappingOfSameSource() throws {
    let hid = FakeHidutil([foreign, sameSource])
    let remapper = KeyRemapper(runner: hid)
    try remapper.apply()
    #expect(hid.mappings == [foreign, micKeyMapping])
    try remapper.apply()
    try remapper.restore()
    #expect(hid.mappings == [foreign, sameSource])
}

@Test func restoreWithoutApplyWritesNothing() throws {
    let hid = FakeHidutil([sameSource])
    try KeyRemapper(runner: hid).restore()
    #expect(hid.mappings == [sameSource])
}

@Test func leftoverFromACrashIsRemovedOnRestore() throws {
    let hid = FakeHidutil([micKeyMapping])
    let remapper = KeyRemapper(runner: hid)
    try remapper.apply()
    try remapper.restore()
    #expect(hid.mappings.isEmpty)
}

@Test func parsesHidutilOutput() {
    #expect(parseKeyMappings("(null)\n") == [])
    let two = """
    (
            {
            HIDKeyboardModifierMappingDst = 30064771181;
            HIDKeyboardModifierMappingSrc = 51539607759;
        },
            {
            HIDKeyboardModifierMappingSrc = 30064771129;
            HIDKeyboardModifierMappingDst = 30064771113;
        }
    )
    """
    #expect(parseKeyMappings(two) == [micKeyMapping, foreign])
}

@Test func repeatedBlocksPerDeviceAreReadOnce() {
    let block = "{ HIDKeyboardModifierMappingSrc = 51539607759; HIDKeyboardModifierMappingDst = 30064771181; }"
    #expect(parseKeyMappings("100000a23 UserKeyMapping (\(block))\n1000008d2 UserKeyMapping (\(block))") == [micKeyMapping])
}

@Test func removeLeftoverOnlyWritesWhenPresent() throws {
    let hid = FakeHidutil([foreign, micKeyMapping])
    try KeyRemapper(runner: hid).removeLeftover()
    #expect(hid.mappings == [foreign])
}

private let table = { (rows: [String]) in "RegistryID  Key                   Value\n" + rows.map { "100000a23   UserKeyMapping   \($0)" }.joined(separator: "\n") }
private let foreignBlock = "( { HIDKeyboardModifierMappingSrc = 30064771129; HIDKeyboardModifierMappingDst = 30064771113; } )"
private let micBlock = "( { HIDKeyboardModifierMappingSrc = 51539607759; HIDKeyboardModifierMappingDst = 30064771181; } )"
private let bothBlock = "( { HIDKeyboardModifierMappingSrc = 30064771129; HIDKeyboardModifierMappingDst = 30064771113; }, { HIDKeyboardModifierMappingSrc = 51539607759; HIDKeyboardModifierMappingDst = 30064771181; } )"

@Test func sameMappingsOnEveryKeyboardAreAccepted() throws {
    #expect(try commonKeyMappings(table([foreignBlock, foreignBlock])) == [foreign])
    #expect(try commonKeyMappings(table(["(null)", "(null)"])) == [])
    #expect(try commonKeyMappings(table([micBlock, "(null)"])) == [micKeyMapping])
    #expect(try commonKeyMappings(table([bothBlock, foreignBlock])) == [foreign, micKeyMapping])
}

@Test func perKeyboardMappingsAreNeverRewritten() {
    #expect(throws: KeyRemapError.perKeyboardMappings) { try commonKeyMappings(table([foreignBlock, "(null)"])) }
}
