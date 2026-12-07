import AppKit
import DzynCore
import SwiftUI

private let windowSize = CGSize(width: 880, height: 270)  // room for the ripple; mostly empty

/// The notch of a screen, or what stands in for it: a stretch of the top edge as high as the menu bar.
private struct Notch: Equatable {
    var width: CGFloat = 160, height: CGFloat

    init(of screen: NSScreen) {
        if screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            width = right.minX - left.maxX
            height = screen.safeAreaInsets.top
        } else {
            height = screen.frame.maxY - screen.visibleFrame.maxY
        }
    }
}

final class CapsuleState: ObservableObject {
    @Published var visible = false
    @Published var topInset: CGFloat = 32  // the notch's height: the words start under it
    @Published var notchWidth: CGFloat = 160
    @Published var committed = ""
    @Published var partial = ""
    @Published var notice = ""
    @Published var level: Float = 0
    @Published var isNotice = false
    @Published var heardText = false
}

struct StripView: View {
    @ObservedObject var state: CapsuleState

    var body: some View {
        ZStack(alignment: .top) {
            if state.isNotice {  // beside the notch, in the black
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 24, height: state.topInset)
                    .offset(x: state.notchWidth / 2 + 22)
                    .transition(.opacity)
            }
            if !state.isNotice {
                VoiceDots(level: CGFloat(state.level))
                    .frame(height: 16)
                    .padding(.top, state.topInset + 4)
                    .transition(.opacity)
            }
            ZStack(alignment: .top) {
                if state.isNotice {
                    Text(state.notice).multilineTextAlignment(.center).lineLimit(3).transition(.blurReplace)
                } else if !state.heardText {
                    Text("Listening…").opacity(0.7).transition(.blurReplace)
                } else {
                    WordsView(committed: state.committed, partial: state.partial).transition(.blurReplace)
                }
            }
            .frame(width: 440, height: 66, alignment: .top)
            .padding(.top, state.topInset + 26)
        }
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(.white)
        // no edge under the letters: only a wide, faint dusk that keeps them readable on white
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 14)
        .animation(.smooth(duration: 0.28), value: state.heardText)
        .animation(.smooth(duration: 0.28), value: state.isNotice)
        // the whole of it comes into focus and goes out of it again
        .blur(radius: state.visible ? 0 : 12)
        .opacity(state.visible ? 1 : 0)
        .scaleEffect(state.visible ? 1 : 0.94)
        .animation(state.visible ? .smooth(duration: 0.4) : .easeOut(duration: 0.22), value: state.visible)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }
}

/// Five dots that stretch into bars as the voice gets louder.
private struct VoiceDots: View {
    private static let swing: [CGFloat] = [7, 11, 14, 10, 6]
    let level: CGFloat

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<5, id: \.self) { i in Capsule().frame(width: 2.5, height: 2.5 + level * Self.swing[i]) }
        }
        .animation(.linear(duration: 0.1), value: level)
    }
}

/// What shows under the notch: the text on a shade pouring out of it, and a ripple through the screen as it comes and
/// goes.
/// There is no panel to see. Never takes focus or clicks.
final class CapsulePanel: DictationUI {
    private let state = CapsuleState()
    private var panel: NSPanel?
    private var blur: ProgressiveBlurView?
    private var wave: WaveView?
    private var notch: Notch?  // the one the panel was built for
    private var noticeUntil: Date?
    private var generation = 0
    private var shown = false
    private var presentations = 0

    /// Builds the panel and draws its pictures ahead of the first dictation.
    func prepare() {
        DispatchQueue.main.async { [self] in
            if !shown, let screen = NSScreen.main { build(for: screen) }
        }
    }

    func showListening(committed: String, partial: String, level: Float) {
        DispatchQueue.main.async { [self] in
            generation += 1
            noticeUntil = nil
            if !shown || state.isNotice { state.heardText = false }
            state.isNotice = false
            state.committed = committed
            state.partial = partial
            if !committed.isEmpty || !partial.isEmpty { state.heardText = true }
            state.level = level
            present()
        }
    }

    func show(_ n: Notice) {
        DispatchQueue.main.async { [self] in
            generation += 1
            let mine = generation
            noticeUntil = Date().addingTimeInterval(3)
            state.isNotice = true
            state.notice = Self.message(n)
            present()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
                if generation == mine { dismiss() }
            }
        }
    }

    func hide() {
        DispatchQueue.main.async { [self] in
            if let noticeUntil, noticeUntil > Date() { return }  // let the notice be read
            generation += 1
            dismiss()
        }
    }

    private static func message(_ n: Notice) -> String {
        switch n {
        case .held(let reason):
            let why = switch reason {
            case .appChanged: "The app changed"
            case .fieldChanged: "The text field changed"
            case .secureInput: "Secure input is on"
            case .noTarget: "Nowhere to type"
            case .userInterfered: "You typed or clicked"
            }
            return "\(why). The rest is on the clipboard."
        case .microphoneFailed(let message): return "Microphone: \(message)"
        case .engineFailed(let message): return message
        }
    }

    /// Makes the panel for a screen, if the one there is does not fit it, and puts it in place.
    private func build(for screen: NSScreen) {
        let notch = Notch(of: screen)
        if panel == nil || self.notch != notch {
            panel = makePanel(notch)
            self.notch = notch
        }
        blur?.prepare()
        wave?.prepare(for: screen)
        // from the very top of the screen, over the menu bar, so that the black and the notch are one
        panel?.setFrame(NSRect(x: screen.frame.midX - windowSize.width / 2, y: screen.frame.maxY - windowSize.height,
                               width: windowSize.width, height: windowSize.height), display: true)
    }

    private func present() {
        if panel?.isVisible != true, let screen = NSScreen.main { build(for: screen) }
        guard let panel else { return }  // there is no screen to show it on
        guard !shown else { return }  // an update: ordering the window again would stop for the window server each time
        shown = true
        panel.orderFrontRegardless()
        animate(blurTo: 1, blurDelay: 0, waveTo: 1, waveDuration: 0.75)
        presentations += 1
        let mine = presentations
        DispatchQueue.main.asyncAfter(deadline: .now() + WaveField.pulseDelay) { [self] in
            guard shown, presentations == mine, !state.isNotice,
                  !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
            wave?.pulse()
        }
        // on the next turn of the run loop, once the view is on screen and can animate
        DispatchQueue.main.async { [self] in
            if shown { state.visible = true }
        }
    }

    private func dismiss() {
        guard shown else { return }
        shown = false
        state.visible = false  // the words dissolve first, then the blur and the ripple draw back into the middle
        animate(blurTo: 0, blurDelay: 0.15, waveTo: 0, waveDuration: 0.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [self] in
            if !shown { panel?.orderOut(nil) }
        }
    }

    private func animate(blurTo: Double, blurDelay: Double, waveTo: Double, waveDuration: Double) {
        guard let blur, let wave else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            blur.move(to: blurTo, wholeDuration: 0)
            wave.rest()
            return
        }
        blur.move(to: blurTo, wholeDuration: 0.35, delay: blurDelay)
        wave.move(to: waveTo, wholeDuration: waveDuration)
    }

    private func makePanel(_ notch: Notch) -> NSPanel {
        let frame = NSRect(origin: .zero, size: windowSize)
        state.topInset = notch.height
        state.notchWidth = notch.width
        let panel = TopPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.animationBehavior = .none  // the system's own zoom would run on top of the ripple
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        let root = NSView(frame: frame)
        root.wantsLayer = true
        // from the bottom up: the bent screen, the shade over it, the text
        let wave = WaveView(frame: frame, field: WaveField(width: windowSize.width, height: windowSize.height,
                                                           notchWidth: notch.width, notchHeight: notch.height))
        let blur = ProgressiveBlurView(frame: frame, shade: NotchShade(
            width: windowSize.width, height: windowSize.height, notchWidth: notch.width, notchHeight: notch.height))
        let content = NSHostingView(rootView: StripView(state: state))
        content.sizingOptions = []  // the size is the window's, not the content's
        content.frame = frame
        root.addSubview(wave)
        root.addSubview(blur)
        root.addSubview(content)
        panel.contentView = root
        self.wave = wave
        self.blur = blur
        return panel
    }
}

/// A panel that stays where it is put, over the menu bar and the notch included.
private final class TopPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
