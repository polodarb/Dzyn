import CoreGraphics
import Testing
@testable import DzynCore

private func event(_ kind: RawKeyEvent.Kind, _ code: Int64 = 0, flags: CGEventFlags = [], tag: Int64 = 0, isRepeat: Bool = false) -> RawKeyEvent {
    RawKeyEvent(kind: kind, keyCode: code, flags: flags, tag: tag, isRepeat: isRepeat)
}

private func expect(_ e: RawKeyEvent, _ key: DictationKey = .microphone, active: Bool = false,
                    input: GestureInput?, swallow: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
    let r = classify(e, key: key, active: active)
    #expect(r.input == input, sourceLocation: sourceLocation)
    #expect(r.swallow == swallow, sourceLocation: sourceLocation)
}

@Test func micKeyIsSwallowed() {
    expect(event(.keyDown, 79), input: .keyDown, swallow: true)
    expect(event(.keyUp, 79), active: true, input: .keyUp, swallow: true)
    expect(event(.keyDown, 79, isRepeat: true), active: true, input: nil, swallow: true)
}

@Test func fnIsReadFromFlagsAndPassesThrough() {
    expect(event(.flagsChanged, 63, flags: .maskSecondaryFn), .fn, input: .keyDown, swallow: false)
    expect(event(.flagsChanged, 63), .fn, active: true, input: .keyUp, swallow: false)
    expect(event(.keyDown, 179), .fn, active: true, input: nil, swallow: false)
}

@Test func rightModifiersUseTheirDeviceBits() {
    let rightOption = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x40)
    let leftOption = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20)
    let rightCommand = CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x10)
    expect(event(.flagsChanged, 61, flags: rightOption), .rightOption, input: .keyDown, swallow: false)
    expect(event(.flagsChanged, 61, flags: leftOption), .rightOption, active: true, input: .keyUp, swallow: false)
    expect(event(.flagsChanged, 54, flags: rightCommand), .rightCommand, input: .keyDown, swallow: false)
    expect(event(.flagsChanged, 54), .rightCommand, active: true, input: .keyUp, swallow: false)
}

@Test func escapeIsTakenOnlyWhileDictating() {
    expect(event(.keyDown, 53), active: true, input: .escape, swallow: true)
    expect(event(.keyDown, 53), input: .otherKey, swallow: false)
}

@Test func otherInputPassesThrough() {
    expect(event(.keyDown, 0), active: true, input: .otherKey, swallow: false)
    expect(event(.keyUp, 0), active: true, input: nil, swallow: false)
    expect(event(.flagsChanged, 56, flags: .maskShift), active: true, input: nil, swallow: false)
    expect(event(.mouseDown), active: true, input: .mouseDown, swallow: false)
}

@Test func ownSyntheticEventsAreIgnored() {
    expect(event(.keyDown, 0, tag: dzynEventTag), active: true, input: nil, swallow: false)
}
