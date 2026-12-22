import CoreGraphics

/// The displays drawn standing on a desk: where each goes in the picture,
/// to one scale and in the places macOS has them.
public struct DeskLayout: Equatable, Sendable {
    /// Points of the picture for one point of display.
    public var scale: CGFloat
    /// Where the displays' origin is in the picture.
    public var offset: CGPoint

    /// Fits `frames` in a picture `size` with the lowest edge on `ground`,
    /// centered, none drawn taller than `tallest`, so that a single display
    /// doesn't fill the desk.
    public static func fit(_ frames: [CGRect], in size: CGSize, ground: CGFloat, margin: CGSize, tallest: CGFloat) -> DeskLayout {
        guard let first = frames.first else { return DeskLayout(scale: 1, offset: .zero) }
        let bounds = frames.dropFirst().reduce(first) { $0.union($1) }
        let height = frames.map(\.height).max() ?? 0
        guard bounds.width > 0, bounds.height > 0, height > 0 else { return DeskLayout(scale: 1, offset: .zero) }
        let scale = max(0.001, min((size.width - 2 * margin.width) / bounds.width, (ground - margin.height) / bounds.height, tallest / height))
        return DeskLayout(scale: scale, offset: CGPoint(x: size.width / 2 - bounds.midX * scale, y: ground - bounds.maxY * scale))
    }

    public func place(_ frame: CGRect) -> CGRect {
        CGRect(x: frame.minX * scale + offset.x, y: frame.minY * scale + offset.y, width: frame.width * scale, height: frame.height * scale)
    }

    /// Whether a display stands on the desk itself: nothing is under its
    /// middle, where its stand goes.
    public static func stands(_ frame: CGRect, among others: [CGRect]) -> Bool {
        !others.contains { $0.minY >= frame.maxY - 1 && $0.minX < frame.midX && frame.midX < $0.maxX }
    }
}
