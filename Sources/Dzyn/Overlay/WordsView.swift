import AppKit
import DzynCore
import SwiftUI

private let column: CGFloat = 440, rowHeight: CGFloat = 22, lineCount = 3
private let textSize: CGFloat = 16

/// The text under the notch, written from the start of the line. Final words are bright, those that may still change
/// are pale; a changed word dissolves while the new one forms in its place. Full, the lines glide up and the top one
/// dissolves.
struct WordsView: View {
    let committed, partial: String

    @State private var words: [FlowWord] = []
    @State private var timing: [Int: Turn] = [:]
    @State private var flow = TextFlow(maxWidth: column, spacing: 5, lines: lineCount)
    @State private var turns = Turns(first: FormingTiming.first, perLetter: FormingTiming.perLetter,
                                     longest: FormingTiming.longest)
    @State private var widths = WordWidths()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Letters that form one by one need the text renderer of macOS 15; before it, and with reduced motion, a word
    /// comes into focus whole.
    private var forms: Bool {
        if #available(macOS 15, *) { !reduceMotion } else { false }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(words) { word in
                // a word that comes in whole waits for the others to make room: the centred line shifts under every one
                WordView(word: word, turn: forms ? timing[word.id] : nil).transition(.asymmetric(
                    insertion: forms ? .identity : AnyTransition(.blurReplace).animation(.smooth(duration: 0.24).delay(0.12)),
                    removal: AnyTransition(.blurReplace)))
            }
        }
        .frame(width: column, height: rowHeight * CGFloat(lineCount), alignment: .topLeading)
        .onAppear { place() }
        .onChange(of: [committed, partial]) { _, _ in
            withAnimation(.smooth(duration: 0.28)) { place() }
        }
    }

    private func place() {
        words = flow.place(committed: committed, partial: partial) { widths.of($0) }
        timing = turns.turns(for: words)
    }
}

private struct WordView: View {
    let word: FlowWord
    let turn: Turn?  // nil: it comes in whole

    var body: some View {
        let gone = word.line < 0  // risen out of the lines: dissolving
        ZStack(alignment: .leading) {
            if #available(macOS 15, *), let turn {
                FormingText(text: word.text, turn: turn).id(core(word.text))
                    .transition(.asymmetric(insertion: .identity, removal: AnyTransition(.blurReplace)))
            } else {
                Text(word.text).id(word.text).transition(.blurReplace)
            }
        }
        .fixedSize()
        .frame(height: rowHeight)
        .opacity(gone ? 0 : word.settled ? 1 : 0.5)
        .blur(radius: gone ? 6 : 0)
        // half a row up is enough to leave by: further and it would cross the microphone level
        .offset(x: word.x, y: gone ? -rowHeight / 2 : CGFloat(word.line) * rowHeight)
    }
}

/// How wide words come out in the strip's font, remembered: the whole dictation is laid out anew on every change.
private final class WordWidths {
    private let font: NSFont = {
        let plain = NSFont.systemFont(ofSize: textSize, weight: .medium)
        return plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: textSize) } ?? plain
    }()
    private var known: [String: CGFloat] = [:]

    func of(_ word: String) -> CGFloat {
        if let width = known[word] { return width }
        let width = ceil((word as NSString).size(withAttributes: [.font: font]).width)
        known[word] = width
        return width
    }
}
