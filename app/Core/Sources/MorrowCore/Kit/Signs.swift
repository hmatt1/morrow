// How one finds out what a country does under a finger, without being told: now and then it does that by itself, smaller, somewhere one sees it. A head lets three seeds
// go, a wave comes up a little way, a rib hums. Whoever lives there looks over, if they have nothing else to do.
//
// One at a time, never while a finger is down or just was, never beside an egg that is held or a goodbye, and no more once somebody has found it in this country.
// Each country says itself what its sign is (`Scenery.invite`); World.beckon has the clock.
import Foundation

/// What a country has just done by itself: where, how it sounds, how much comes off it, and how many seeds go with the wind. pressed: the ground there answers as if a
/// finger had lain on it.
struct Sign: Sendable { let at: V3, kind: Turf.Kind; var bits = 0, wet = false, note = 1.0, seeds = 0, pressed = false }

/// What somebody sees now, for a country to choose a place by.
struct Sight: Sendable {
    private let follow: Follow, who: V3, tall: Double
    init(_ f: Follow, who: V3, tall: Double) { follow = f; self.who = who; self.tall = tall }
    /// Whether a place is well in the picture, not behind the words or the buttons, and not behind whoever lives there. edge: how near its sides it may be, for something large.
    func sees(_ p: V3, edge: Double = 0.1) -> Bool {
        let q = follow.seen(p), m = follow.seen(who), a = follow.eye.aspect; guard q.far > 1, q.x > edge, q.x < 1 - edge, q.y > 0.2, q.y < 0.86 else { return false }
        let wide = tall * 0.75 / max(0.1, m.far * follow.eye.half * 2); return hypot((q.x - m.x) * a, q.y - m.y) > wide || q.far < m.far - 0.5
    }
    /// The way into the picture there, 0 to 1 from its left and its top, and from where.
    func way(_ x: Double, _ y: Double) -> V3 { follow.ray(x, y) }
    var eye: V3 { follow.eye.at }
    /// Somewhere on the land before them where that is so, each time somewhere else.
    func ground(_ turn: Int, _ land: Land, _ good: (V3) -> Bool) -> V3? { first(turn * 2, [(0.28, 0.79), (0.72, 0.77), (0.5, 0.83), (0.2, 0.7), (0.8, 0.69), (0.36, 0.84), (0.66, 0.84), (0.14, 0.77), (0.86, 0.78), (0.15, 0.62), (0.86, 0.6)]) { way in land.hit(eye, way, far: 20).flatMap { sees($0) && good($0) ? $0 : nil } } }
    /// The first of some places across the picture where something is. Which of them comes first changes from time to time.
    func first<T>(_ turn: Int, _ places: [(Double, Double)], _ find: (V3) -> T?) -> T? { for k in places.indices { let p = places[(k + turn) % places.count]; if let r = find(way(p.0, p.1)) { return r } }; return nil }
}

/// The clock for it.
struct Signs: Sendable {
    /// Seconds until the first, and that a finger has to be gone. After a few of them it is less often.
    static let first = 9.0, rests = 6.0, few = 6
    private(set) var found = false, many = 0, next = Signs.first
    private var idle = 0.0
    mutating func find() { found = true }
    /// Nobody is to see one now: for portraits.
    mutating func never() { found = true }
    /// Whether it is time for one.
    mutating func step(_ dt: Double, touched: Bool, still: Bool) -> Bool { idle = touched ? 0 : idle + dt; guard !found else { return false }; next -= dt; return next < 0 && idle > Self.rests && !still }
    /// One has been, or there was nothing to be seen just then.
    mutating func was(_ shown: Bool) { guard shown else { next = 2.5; return }; many += 1; next = many < Self.few ? 17 + Double(many * 7 % 5) * 2 : 75 }
}
