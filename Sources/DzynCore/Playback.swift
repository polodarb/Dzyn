/// Which of a row of pictures, 0 to `last`, a running animation has got to. The window server plays them on its own;
/// this keeps count on the app's side, so that turning back halfway starts from what is on screen.
public struct Playback {
    public let last: Int
    private var from = 0, to = 0
    private var begins = 0.0, lasts = 0.0

    public init(last: Int) { self.last = last }

    public func position(now: Double) -> Int {
        let part = lasts > 0 ? min(max((now - begins) / lasts, 0), 1) : 1
        return from + Int((Double(to - from) * part).rounded())
    }

    /// Heads for a picture from wherever it is. Gives the pictures to play, in order, and how long they take: the whole
    /// row takes `wholeDuration`.
    public mutating func move(to target: Int, wholeDuration: Double, delay: Double = 0, now: Double)
        -> (pictures: [Int], duration: Double) {
        let here = position(now: now)
        let duration = wholeDuration * Double(abs(target - here)) / Double(last)
        (from, to, begins, lasts) = (here, target, now + delay, duration)
        return (Array(stride(from: here, through: target, by: target < here ? -1 : 1)), duration)
    }
}
