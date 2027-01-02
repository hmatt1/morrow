// A visit, as far as the `Encounter` has to know of it: somebody is here from elsewhere, or signs stand in the grass for a friend to see. The guest is
// one of those who are there, like everybody else (`Encounter.guests`). Whoever plays the visit (Morrow/VisitStage.swift) only says here what each of
// them is to do, and what else the picture has to hold. Nil is an ordinary day.
import Foundation
import MorrowBeasts

public struct Beside: Sendable {
    /// What one of them is to do now, in place of what life says.
    public struct Cue: Sendable {
        /// By its name in the ontology, and with whom. Nil: nothing that has a name there.
        public var action: String?, with: EntityID?, thing: EntityID?
        /// Whether it does that itself, or the other one does it with it.
        public var itself = true
        /// The place that belongs to it, such as the end of a race, and for how many more seconds it goes on, if anybody knows.
        public var spot: V3?, left: Double?
        /// Where it is to be and how fast it goes there, and which way it looks then.
        public var go: (x: Double, z: Double, speed: Double)?, face: Double?
        /// What it looks at and where its nose is, and which way it looks out for somebody.
        public var see: V3?, nose: V3?, outlook: Double?
        /// The small things in between that have no name in the ontology, for how long already, and how it feels besides what life says.
        public var doing: Doing?, age = 0.0, feel = Feelings()
        /// Where it stands as it comes to be there.
        public var from: (x: Double, z: Double, heading: Double)?
        public init() {}
    }
    public var cues: [EntityID: Cue] = [:]
    /// What else the picture is to hold: where it is, and how far it reaches round that.
    public var also: [SIMD4<Double>] = []
    /// How much from above all of it is seen, if not as always.
    public var pitch: Double?
    /// Something small is what it is all about, and the camera goes there: to what, from how far off, and how much higher the eye looks. Then nobody
    /// else has to be in the picture as a whole.
    public var close: (at: V3, far: Double, rise: Double)?
    /// Whoever comes or goes is waited for as soon as they are this near to the middle of the clearing, and no longer. Ours always is.
    public var waits = 4.2
    /// Something that wants to be tapped. If nobody does, a paper hand comes and shows it, as with an egg (Hint.swift).
    public var shows: V3?
    /// The ball isn't drawn: signs are compared, and it could be taken for one.
    public var hidesBall = false
    /// What moves plants aside, and what presses them down, as in `Cast`.
    public var push: [SIMD4<Double>] = [], press: [(Double, Double, Double)] = []
    public init() {}

    /// Somebody as they are in this: what they do is what they are told here.
    func played(_ b: Being, _ now: Second) -> Being {
        guard let c = cues[b.id], b.hatched != nil, b.death == nil else { return b }
        var b = b; b.activity = c.action.map { MorrowCore.Activity(id: -1 - $0.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0xffff }, action: $0, doer: c.itself ? b.id : c.with ?? b.id, other: c.itself ? c.with : b.id, thing: c.thing, began: now, ends: now + Second(max(0, c.left ?? 99).rounded())) }; return b
    }
}

extension Feelings {
    /// Of each feeling as much as there is in one of the two.
    func most(_ o: Feelings) -> Feelings { var f = self; for x in Feeling.allCases { f[x] = max(f[x], o[x]) }; return f }
}
extension Figure {
    mutating func follow(_ c: Beside.Cue) {
        // Somebody broad can't turn on the spot. Sent to a point they would run round it, so for them it is enough to be about there.
        let least = max(0.3, room * 0.9); if let g = c.go, hypot(g.x - at.x, g.z - at.z) > least { go(g.x, g.z, speed: g.speed, near: least > 0.3 ? least * 0.9 : 0.15, face: c.face); return }
        if going { stop() }; if let f = c.face { turn(f) }
    }
}

extension Encounter {
    /// Out of the way of stones, trees and water, and all that stands there: x, z, how wide.
    public func clear(_ x: Double, _ z: Double, _ r: Double) -> (x: Double, z: Double) { world.free(x, z, r) }
    /// The middle of the clearing, and from which side one looks at it.
    public var clearing: (x: Double, z: Double, side: Double) { let s = world.spot("PlaceKind_Clearing")!; return (s.x, s.z, world.place.side) }
    /// Where in the picture something is, 0..1 from its left and its top, and how far off.
    public func seen(_ p: V3) -> (x: Double, y: Double, far: Double) { world.follow.seen(p) }

    /// The camera goes back as far as it has to, so that all of it is in the picture. Whoever is still at its edge, or there again, isn't waited for.
    func hold(_ b: Beside, _ c: inout Cast) {
        if let k = b.close {
            c.focus = k.at; c.wide = 1; c.reach = 2.4; c.speed = 0; c.lens = .init(near: k.far, pitch: b.pitch ?? 0.12, slack: 0.05, lead: 0, rise: k.rise, side: world.place.side, aside: 0); return
        }
        var top = -Double.infinity
        let e = world.eye, o = clearing, all = b.also + crowd.enumerated().flatMap { i, f -> [SIMD4<Double>] in
            if i == 0 || hypot(f.at.x - o.x, f.at.z - o.z) <= b.waits { top = max(top, f.at.y + f.tall) }
            if i == 0 { return [SIMD4(f.at.x, f.at.y + f.tall * 0.4, f.at.z, max(f.front, -f.behind) * 0.9)] }; if hypot(f.at.x - o.x, f.at.z - o.z) > b.waits { return [] }
            let r = min((f.right - f.left) / 2, f.tall * 0.5) * 0.8; return [f.front - r * 0.6, f.behind + r * 0.6].map { SIMD4(f.at.x + sin(f.heading) * $0, f.at.y + f.tall * 0.4, f.at.z + cos(f.heading) * $0, r) }
        }
        func far(_ way: V3) -> (Double, Double) { let l = all.map { dot(V3($0.x, $0.y, $0.z), way) }; return (zip(l, all).map { $0 - $1.w }.min()!, zip(l, all).map { $0 + $1.w }.max()!) }
        let x = far(e.right), flat = normalize(V3(e.back.x, 0, e.back.z)), z = far(flat), wide = x.1 - x.0 + 0.3, mid = c.focus + e.right * ((x.0 + x.1) / 2 - dot(c.focus, e.right)) + flat * ((z.0 + z.1) / 2 - dot(c.focus, flat))
        c.focus = V3(mid.x, world.place.land.y(mid.x, mid.z) + 0.45, mid.z); c.wide = wide / 2; c.reach = max(1.9, max(wide, z.1 - z.0) / 2 + 0.7)
        // And nobody has their horns behind the words: between those and the lower fifth there is room for all of them. The eye looks higher first, and then stands further off.
        let high = top - c.focus.y + 0.45, words = wordsReach + 0.03
        // What is nearer than the middle is larger in the picture, so the eye stands further off for it.
        let off = clamp(max(wide / (2 * e.half * e.aspect * 0.92) + (z.1 - z.0) * 0.25, high / (2 * e.half * max(0.2, 0.8 - words))), 5.4, 28)
        c.lens = .init(near: off, pitch: b.pitch ?? 0.1, slack: 0.3, lead: 0.2, rise: max(0.7, high - 0.45 - 2 * e.half * off * (0.5 - words)), side: world.place.side, aside: 0)
    }
}
