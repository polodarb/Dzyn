import DzynCore
import SwiftUI

/// A word coming up into its place letter by letter: each rises out of a blur, small, and settles on a spring.
@available(macOS 15, *)
struct FormingText: View {
    let text: String
    let turn: Turn
    @State private var elapsed = 0.0

    var body: some View {
        let whole = Rise.duration + Double(text.count) * turn.perLetter
        Text(text)
            .textRenderer(Rise(elapsed: elapsed, perLetter: turn.perLetter))
            .onAppear { withAnimation(.linear(duration: whole).delay(turn.delay)) { elapsed = whole } }
            .onChange(of: text) { _, _ in elapsed = whole }  // only its marks changed: they are just there
    }
}

@available(macOS 15, *)
private struct Rise: TextRenderer {
    static let duration = 0.45  // of one letter

    var elapsed: Double
    let perLetter: Double
    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }
    var displayPadding: EdgeInsets { EdgeInsets(top: 30, leading: 30, bottom: 30, trailing: 30) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    let t = min(max((elapsed - Double(index) * perLetter) / Self.duration, 0), 1)
                    index += 1
                    if t >= 1 { context.draw(glyph) }
                    guard t > 0, t < 1 else { continue }
                    let out = 1 - pow(1 - t, 3)                  // fast at first, settling softly
                    let spring = 1 - exp(-7 * t) * cos(7 * t)    // barely past, and back
                    let box = glyph.typographicBounds.rect
                    let scale = 0.85 + 0.15 * spring
                    var letter = context
                    letter.translateBy(x: box.midX, y: box.midY + 7 * (1 - spring))  // a short way up: many letters are on theirs at once
                    letter.scaleBy(x: scale, y: scale)
                    letter.translateBy(x: -box.midX, y: -box.midY)
                    letter.opacity = min(t * 2.5, 1)
                    letter.addFilter(.blur(radius: 5 * (1 - out)))
                    letter.draw(glyph, options: .disablesSubpixelQuantization)
                }
            }
        }
    }
}

enum FormingTiming {
    static let first = 0.08  // the others make room first
    static let perLetter = 0.02
    static let longest = 0.6
}
