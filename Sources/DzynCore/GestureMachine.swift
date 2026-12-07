import Foundation

public enum GestureInput: Equatable { case keyDown, keyUp, otherKey, mouseDown, escape, tick, tapLost }

/// `confirm`: this is certainly a dictation, text may be inserted.
public enum GestureOutput: Equatable { case start, confirm, finish, cancel(silent: Bool), chord, interrupt }

public struct GestureMachine {
    static let tap = 0.3, doubleTap = 0.5, chordWindow = 1.0, recordingLimit = 600.0

    private enum State {
        case idle
        case pressed(Double)    // down, not yet known to be a hold
        case holding(Double)
        case tapped(Double)     // released quickly: waiting for the second press
        case handsFree(Double)
    }

    private var state = State.idle
    private let tapLocks: Bool

    /// `tapLocks`: one quick click records hands-free until the next one, instead of two of them.
    public init(tapLocks: Bool = false) { self.tapLocks = tapLocks }

    public var isActive: Bool {
        if case .idle = state { false } else { true }
    }

    /// The dictation ended by itself.
    public mutating func reset() { state = .idle }

    public mutating func handle(_ input: GestureInput, at t: TimeInterval) -> [GestureOutput] {
        switch (state, input) {
        case (.idle, .keyDown):
            state = .pressed(t)
            return [.start]
        case (.idle, _):
            return []
        case (_, .escape):
            state = .idle
            return [.cancel(silent: false)]

        case (.pressed(let t0), .tick) where t - t0 >= Self.tap:
            state = .holding(t0)
            return [.confirm]
        case (.pressed(let t0), .keyUp):
            if t - t0 < Self.tap && tapLocks {
                state = .handsFree(t0)
                return [.confirm]
            }
            if t - t0 < Self.tap {
                state = .tapped(t0)
                return []
            }
            state = .idle
            return [.confirm, .finish]
        case (.pressed, .tapLost):
            state = .idle
            return [.cancel(silent: true)]

        case (.holding(let t0), .tick) where t - t0 >= Self.recordingLimit:
            state = .idle  // the release was lost
            return [.finish]
        case (.holding, .keyUp), (.holding, .tapLost):
            state = .idle
            return [.finish]
        case (.pressed(let t0), .otherKey), (.holding(let t0), .otherKey):
            if t - t0 > Self.chordWindow { return [.interrupt] }
            state = .idle
            return [.chord]
        case (.pressed, .mouseDown), (.holding, .mouseDown):
            return [.interrupt]

        case (.tapped(let t0), .keyDown):
            if t - t0 <= Self.doubleTap {
                state = .handsFree(t)
                return [.confirm]
            }
            state = .pressed(t)
            return [.cancel(silent: true), .start]
        case (.tapped(let t0), .tick) where t - t0 <= Self.doubleTap:
            return []
        case (.tapped, .tick), (.tapped, .otherKey), (.tapped, .mouseDown), (.tapped, .tapLost):
            state = .idle
            return [.cancel(silent: true)]

        case (.handsFree, .keyDown), (.handsFree, .tapLost):
            state = .idle
            return [.finish]
        case (.handsFree(let since), .tick) where t - since >= Self.recordingLimit:
            state = .idle
            return [.finish]
        case (.handsFree, .otherKey), (.handsFree, .mouseDown):
            return [.interrupt]

        default:
            return []
        }
    }
}
