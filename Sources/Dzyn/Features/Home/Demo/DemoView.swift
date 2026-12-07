import DzynCore
import SwiftUI

/// The dictation key going down on the left, the overlay at work under the notch on the right.
struct DemoView: View {
    static let height: CGFloat = 352

    let key: DictationKey

    @Environment(\.colorScheme) private var colorScheme
    @State private var clock: DemoClock
    @StateObject private var strip = CapsuleState()
    @State private var typed = ""

    init(key: DictationKey) {
        self.key = key
        _clock = State(initialValue: DemoClock(script: DemoScript(holdsKey: !key.locksOnClick)))
    }

    var body: some View {
        GeometryReader { geometry in
            let keyboardWidth = (geometry.size.width * 0.38).rounded()
            let screenWidth = geometry.size.width - keyboardWidth
            let scale = screenWidth / ScreenScene.shownWidth
            HStack(spacing: 0) {
                MetalView { [clock, key, colorScheme] in KeyboardScene(clock: clock, key: key, dark: colorScheme == .dark) }
                    .id(colorScheme)
                    .frame(width: keyboardWidth)
                MetalView { [clock] in ScreenScene(clock: clock) }
                    .overlay(alignment: .topLeading) {
                        StripView(state: strip)
                            .frame(width: ScreenScene.window.width, height: ScreenScene.window.height)
                            .scaleEffect(scale, anchor: .topLeading)
                            .offset(x: -(ScreenScene.window.width - ScreenScene.shownWidth) / 2 * scale)
                    }
                    .overlay(alignment: .bottom) { TypedNote(text: typed).padding(22) }
                    .frame(width: screenWidth)
                    .clipped()
            }
        }
        .frame(height: Self.height)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.separator))
        .accessibilityElement()
        .accessibilityLabel("A dictation playing: the key goes down, the words appear under the notch and are typed into a note.")
        .task { await play() }
    }

    private func play() async {
        strip.topInset = ScreenScene.notch.height
        strip.notchWidth = ScreenScene.notch.width
        while !Task.isCancelled {
            show(clock.frame)
            try? await Task.sleep(for: .milliseconds(33))
        }
    }

    private func show(_ frame: DemoScript.Frame) {
        let heard = !frame.committed.isEmpty || !frame.partial.isEmpty
        if strip.visible != frame.overlayVisible { strip.visible = frame.overlayVisible }
        if strip.committed != frame.committed { strip.committed = frame.committed }
        if strip.partial != frame.partial { strip.partial = frame.partial }
        if strip.heardText != heard { strip.heardText = heard }
        if strip.level != frame.level { strip.level = frame.level }
        if typed != frame.typed { typed = frame.typed }
    }
}

private struct TypedNote: View {
    let text: String

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.53)) { context in
            let caretShown = Int(context.date.timeIntervalSinceReferenceDate / 0.53) % 2 == 0
            (Text(text.isEmpty ? "" : text + " ") + Text("|").foregroundColor(caretShown ? .accentColor : .clear))
                .font(.system(size: 13.5))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 18, y: 12)
        .accessibilityHidden(true)
    }
}
