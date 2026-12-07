import AppKit
import DzynCore
import QuartzCore

/// One time for every part of the demo, so that the key, the screen and the words move together.
final class DemoClock {
    private static let stillMoment = 3.7  // mid-dictation: what the demo shows when motion is reduced

    let script: DemoScript
    private let start = CACurrentMediaTime()

    init(script: DemoScript) { self.script = script }

    var time: Double {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? Self.stillMoment : CACurrentMediaTime() - start
    }

    var frame: DemoScript.Frame { script.frame(at: time) }
}
