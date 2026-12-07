import Foundation

/// A word of the dictation and where it stands under the notch.
public struct FlowWord: Equatable, Identifiable {
    public let id: Int          // its place in the dictation
    public let text: String
    public let settled: Bool    // final: it is in the field and will not change
    public let line: Int        // 0 is the top line shown; -1 the one that has just risen out of it
    public let x: CGFloat
}

/// Writes a dictation a few lines at a time. The first line stands in the centre while it is the only one; from two on,
/// lines start at the left, a word keeps its place while others are added after it, and when the lines are full the
/// oldest rises out.
public struct TextFlow {
    private let maxWidth, spacing: CGFloat
    private let lines: Int
    private var top = 0  // the first line shown; it does not come back down when the recognizer takes words back

    public init(maxWidth: CGFloat, spacing: CGFloat, lines: Int) {
        (self.maxWidth, self.spacing, self.lines) = (maxWidth, spacing, lines)
    }

    public mutating func place(committed: String, partial: String, width: (String) -> CGFloat) -> [FlowWord] {
        let settled = committed.split(separator: " ").map(String.init)
        let words = settled + partial.split(separator: " ").map(String.init)
        let widths = words.map(width)
        let wrapped = wrapLines(widths: widths, spacing: spacing, maxWidth: maxWidth)
        top = wrapped.isEmpty ? 0 : max(min(top, wrapped.count - 1), wrapped.count - lines)
        return wrapped.enumerated().dropFirst(max(top - 1, 0)).flatMap { number, line in
            // while there is only the one line it grows out of the centre, under the notch
            let spare = maxWidth - line.reduce(-spacing) { $0 + widths[$1] + spacing }
            var x: CGFloat = wrapped.count == 1 ? max(spare / 2, 0) : 0
            return line.map { index in
                defer { x += widths[index] + spacing }
                return FlowWord(id: index, text: words[index], settled: index < settled.count, line: number - top, x: x)
            }
        }
    }
}
