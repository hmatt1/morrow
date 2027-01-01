// What goes on beside an ordinary day: somebody is here on a visit, or signs stand in the grass for a friend to see. Whoever plays that
// (Morrow/VisitStage.swift) says through `Encounter.beside` where ours is to go and what else the picture has to hold. Nil is an ordinary day.
// Once several beings live in one `Encounter`, the guest can be one of them, and only the signs and the nest are left for this.
import Foundation

public struct Beside: Sendable {
    /// What ours does, in place of what life says, by its name in the ontology. Nil: it stands there.
    public var action: String?
    /// For how many seconds it has been doing that.
    public var age = 0.0
    /// Where it is to be and whether it runs there, which way it looks then, and what at.
    public var go: (x: Double, z: Double, quick: Bool)?, face: Double?, see: V3?
    /// What else the picture is to hold: where it is, and how far it reaches round that.
    public var also: [SIMD4<Double>] = []
    /// How much from above all of it is seen, if not as always.
    public var pitch: Double?
    /// Something small is what it is all about, and the camera goes there: to what, from how far off, and how much higher the eye looks. Then nobody
    /// else has to be in the picture as a whole.
    public var close: (at: V3, far: Double, rise: Double)?
    /// The ball isn't drawn: signs are compared, and it could be taken for one.
    public var hidesBall = false
    /// What moves plants aside, and what presses them down, as in `Cast`.
    public var push: [SIMD4<Double>] = [], press: [(Double, Double, Double)] = []
    public init() {}

    func lead(_ f: inout any Figure) {
        if let g = go, hypot(g.x - f.at.x, g.z - f.at.z) > 0.3 { f.go(g.x, g.z, quick: g.quick, near: 0.15, face: face); return }
        if f.going { f.stop() }; if let face { f.turn(face) }
    }
    func activity(_ doer: EntityID, _ now: Second) -> Activity? { action.map { Activity(id: -1 - $0.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0xffff }, action: $0, doer: doer, began: now - Second(age), ends: now + 99) } }
}

extension Encounter {
    /// Out of the way of stones, trees and water, and all that stands there: x, z, how wide.
    public func clear(_ x: Double, _ z: Double, _ r: Double) -> (x: Double, z: Double) { world.free(x, z, r) }
    public var stones: [V3] { world.place.blocks }
    /// The middle of the clearing, and from which side one looks at it.
    public var clearing: (x: Double, z: Double, side: Double) { let s = world.place.spots["PlaceKind_Clearing"]!; return (s.x, s.z, world.place.side) }
    /// Where in the picture something is, 0..1 from its left and its top, and how far off.
    public func seen(_ p: V3) -> (x: Double, y: Double, far: Double) { world.follow.seen(p) }

    /// The camera goes back as far as it has to, so that all of it is in the picture.
    func hold(_ b: Beside, _ c: inout Cast) {
        defer { c.push += b.push; c.press += b.press }
        if let k = b.close {
            c.focus = k.at; c.wide = 1; c.reach = 2.4; c.speed = 0; c.lens = .init(near: k.far, pitch: b.pitch ?? 0.12, slack: 0.05, lead: 0, rise: k.rise, side: world.place.side, aside: 0); return
        }
        let e = world.eye, f = figure, way = V3(sin(f.heading), 0, cos(f.heading)), me = [f.front, f.behind].map { let p = f.at + way * $0; return SIMD4(p.x, p.y + f.tall * 0.4, p.z, 0.35) }, all = me + b.also
        func reach(_ way: V3) -> (Double, Double) { let l = all.map { dot(V3($0.x, $0.y, $0.z), way) }; return (zip(l, all).map { $0 - $1.w }.min()!, zip(l, all).map { $0 + $1.w }.max()!) }
        let x = reach(e.right), flat = normalize(V3(e.back.x, 0, e.back.z)), z = reach(flat), wide = x.1 - x.0 + 0.4, mid = c.focus + e.right * ((x.0 + x.1) / 2 - dot(c.focus, e.right)) + flat * ((z.0 + z.1) / 2 - dot(c.focus, flat))
        c.focus = V3(mid.x, world.place.land.y(mid.x, mid.z) + 0.45, mid.z); c.wide = wide / 2; c.reach = max(1.9, max(wide, z.1 - z.0) / 2 + 0.7)
        // What is nearer than the middle is larger in the picture, so the eye stands further off for it.
        c.lens = .init(near: clamp(wide / (2 * e.half * e.aspect * 0.92) + (z.1 - z.0) * 0.3, 5.4, 17), pitch: b.pitch ?? 0.1, slack: 0.3, lead: 0.2, rise: 0.7, side: world.place.side, aside: 0)
    }
}
