// Silently a little less when the phone gets warm or saves its battery: fewer pixels first, then fewer pictures. Nobody is told.

/// How warm the phone is. iOS gives four steps and no degrees.
public enum Warmth: Int, Sendable, Comparable {
    case cool, warm, hot, tooHot
    public static func < (a: Warmth, b: Warmth) -> Bool { a.rawValue < b.rawValue }
}

public struct Pace: Sendable, Equatable {
    /// The share of the screen's breadth and height in pixels, and pictures a second.
    public private(set) var sharpness = 1.0, rate = 60
    private var late = 0.0, calm = 0.0
    public init() {}

    /// Once a second. kept: the share of pictures that came in time.
    public mutating func second(_ warmth: Warmth, saving: Bool, kept: Double) {
        // Down after three seconds that were too slow, up again only after two minutes that weren't, so that it never goes to and fro.
        late = kept < 0.9 ? late + 1 : max(0, late - 0.5); calm = kept > 0.98 ? calm + 1 : 0
        var s = sharpness; if late >= 3 { s -= 0.15; late = 0; calm = 0 }; if calm >= 120 { s += 0.15; calm = 0 }
        let most = switch warmth { case .cool, .warm: 1.0; case .hot: 0.8; case .tooHot: 0.6 }
        sharpness = min(most, max(0.55, s)); rate = saving || warmth >= .hot ? 30 : 60
    }
}
