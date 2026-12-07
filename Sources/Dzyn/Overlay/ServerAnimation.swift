import AppKit

/// Plays pictures into one property of a layer. The whole row is handed to the window server at once and it plays them
/// by itself: while a microphone is starting, the app's own thread cannot be counted on to deliver frame after frame.
/// The layer should already hold the last picture, which is what stays when the playing is over.
func play(_ pictures: [CGImage], on layer: CALayer, keyPath: String, duration: Double, delay: Double = 0) {
    layer.removeAnimation(forKey: keyPath)
    guard pictures.count > 1, duration > 0 else { return }
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = pictures
    animation.calculationMode = .discrete
    animation.duration = duration
    if delay > 0 {
        animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
        animation.fillMode = .backwards  // the first picture until it begins
    }
    layer.add(animation, forKey: keyPath)
}
