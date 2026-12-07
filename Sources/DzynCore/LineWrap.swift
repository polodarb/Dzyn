import CoreGraphics

/// Greedy line breaking: the indices of the words on each line.
public func wrapLines(widths: [CGFloat], spacing: CGFloat, maxWidth: CGFloat) -> [[Int]] {
    var lines: [[Int]] = []
    var used: CGFloat = 0
    for (index, width) in widths.enumerated() {
        if !lines.isEmpty && used + spacing + width <= maxWidth {
            lines[lines.count - 1].append(index)
            used += spacing + width
        } else {
            lines.append([index])
            used = width
        }
    }
    return lines
}
