import Foundation

/// The arithmetic of the brightness dial: three quarters of a circle, open
/// at the bottom, filled clockwise from the lower left.
public enum HelmDial {
    /// Where the arc starts, in degrees clockwise from the top.
    public static let start = -135.0
    public static let sweep = 270.0
    /// The spokes, from one end of the arc to the other.
    public static let ticks = 9

    /// The angle a share of the range sits at, in degrees clockwise from the top.
    public static func angle(of share: Double) -> Double {
        start + sweep * min(1, max(0, share))
    }

    /// The share a point asks for, `x` right and `y` down from the middle.
    /// In the opening at the bottom it is the nearer end.
    public static func share(x: Double, y: Double) -> Double {
        let angle = atan2(x, -y) * 180 / .pi
        return min(1, max(0, (angle - start) / sweep))
    }

    /// The share after dragging on from `previous`: carried across the
    /// opening at the bottom, the knob stays at the end it came to, or full
    /// brightness would turn into none.
    public static func dragged(from previous: Double, to next: Double) -> Double {
        guard abs(next - previous) > 0.5 else { return next }
        return previous > 0.5 ? 1 : 0
    }

    /// Whether a spoke is inside the filled part.
    public static func isLit(tick: Int, share: Double) -> Bool {
        Double(tick) / Double(ticks - 1) <= share + 0.0001
    }
}
