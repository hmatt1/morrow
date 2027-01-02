// Somebody. `Grown` is what a body has become at its age: meshes and everything about it that doesn't move. It is made by a function without
// side effects, so it can be made anywhere, and off the main thread it should be. `Beast` is one of them alive.
//
//     let grown = Grown(body, day: 3)                                 // takes some hundredths of a second
//     var beast = Beast(grown, ground); beast.rig.put(x, z, ground)
//     beast.step(dt, t, now, ground); draw(grown, beast.seen)         // every picture
import Foundation

/// A class, because it is large and never changes.
public final class Grown: Sendable {
    let plan: Plan, inverse: [Bone]
    /// What one sees of it, and what one sees through.
    public let solid: Mesh, clear: Mesh?
    /// What the corners of all its meshes, its hair and its webs are pieces of.
    public let pieces: [Piece]
    /// What the shaders are told about it once.
    public let look: Look
    /// For its hair and its webs: which corners are triangles, and what each corner is that doesn't move. Where they are is in `Seen`.
    public let hair: Ribbons, webs: Ribbons, clearWebs: Ribbons
    /// How high it is, how large for a camera, and half as broad as its trunk.
    public let tall: Double, size: Double, broad: Double
    public var triangles: Int { (solid.indices.count + (clear?.indices.count ?? 0) + hair.indices.count + webs.indices.count + clearWebs.indices.count) / 3 }

    /// day: how many days ago it hatched; nil for who it is when grown. detail: 0.5 is a third of the triangles, for when there are several.
    public convenience init(_ body: Body, day: Double? = nil, detail: Double = 1) {
        let who = Plan(body), age = day.map { Age(day: $0) } ?? Age(); self.init(age.grown ? who : Plan(MorrowBeasts.grown(body, day: day!, ref: who), age: age, ref: who), detail: detail)
    }

    init(_ P: Plan, detail: Double = 1) {
        P.detail = detail; let m = P.build(), flat = Ground { _, _ in 0 }; var rand = Chance(7), pieces = m.solid.pieces + m.clear.pieces; let rig = Rig(P, flat, &rand); plan = P; inverse = rig.inverse
        solid = m.solid.mesh(from: 0); clear = m.clear.n > 0 ? m.clear.mesh(from: m.solid.pieces.count) : nil; P.knobs = Solid.knobs(solid, P)
        func piece(_ p: Piece) -> UInt32 { if let i = pieces.lastIndex(of: p) { return UInt32(i) }; pieces.append(p); return UInt32(pieces.count - 1) }
        var h = Ribbons(); if let hair = Hair(P) {
            let n = hair.n; for l in hair.locks { let p = piece(Piece(paint: l.paint, mark: l.paint, much: 0, kind: 0)), v = UInt32(h.corners.count); for k in 0..<n { let c = Ribbons.Corner(along: Float(k) / Float(n - 1), around: 0, piece: p); h.corners += [c, c]; if k > 0 { let v = v + UInt32(k) * 2; h.indices += [v - 2, v - 1, v, v - 1, v + 1, v] } } }
        }
        hair = h; var solidWebs = Ribbons(), glass = Ribbons()
        for w in Web.between(rig) {
            let p = rig.hanging[w.a].q, q = rig.hanging[w.b].q, c = max(p.clearness, q.clearness), i = piece(Piece(paint: p.paint, mark: p.mark, much: max(0.12, p.pattern), kind: Marks.ribs, glow: p.glow, clearness: c)), I = Web.I, J = Web.J
            func add(_ r: inout Ribbons) {
                let v = UInt32(r.corners.count), row = UInt32(J + 1); for i_ in 0...I { for j in 0...J { r.corners.append(.init(along: Float(i_) / Float(I), around: Float(j) / Float(J) * 1.2 - 0.6, piece: i)) } }
                for a in 0..<UInt32(I) { for b in 0..<UInt32(J) { let a = v + a * row + b; r.indices += [a, a + row, a + 1, a + 1, a + row, a + row + 1] } }
            }
            if c > 0.35 && clear != nil { add(&glass) } else { add(&solidWebs) }
        }
        webs = solidWebs; clearWebs = glass; self.pieces = pieces; look = Look(P); tall = P.tall; broad = P.R; size = max(P.tall, P.R * 1.5, (P.rest.p[P.N].y + P.headR) * 0.5)
    }
}

/// Ribbons of hair, or skin between two parts: what of them doesn't move.
public struct Ribbons: Sendable {
    public struct Corner: Sendable, Equatable { public var along: Float, around: Float, piece: UInt32 }
    public internal(set) var corners: [Corner] = [], indices: [UInt32] = []
}

public struct Beast: Sendable {
    public private(set) var grown: Grown
    private let byAddress = ByAddress()
    var rig: Rig, senses: Senses, hair: Hair?, webs: [Web], rand: Chance
    var breath = Breath(), blinks: Blinks, glances = Glances(), wide = Spring(1, hz: 3, damp: 0.55), mouth = Spring(0, hz: 3, damp: 0.7), smile = Spring(0.3, hz: 2, damp: 0.8)
    var poked = 99.0, touched = false, shut = 0.0, breathed = 0.0, was = 0.0, fell = false, puffs: [Cloud] = [], skin = SkinNow(), performing = Performing()
    /// It has teeth to show. It has sheets to lie under.
    let fierce: Bool, sheets: Bool
    /// Where it looks out to when it longs for somebody, as a heading. Nil: it picks a way, and always the same.
    public var outlook: Double?
    /// What a renderer gets of this moment.
    public internal(set) var seen = Seen()

    public init(_ grown: Grown, _ ground: Ground, seed: UInt32 = 7) {
        let P = grown.plan; self.grown = grown; var r = Chance(seed); rig = Rig(P, ground, &r); hair = Hair(P); webs = Web.between(rig); blinks = Blinks(&r, eyes: max(1, P.eyes.count)); rand = r; senses = Senses(Chance(3), heavy: P.heavy)
        // Its own moments, or a whole family would yawn at the same second.
        performing.chance = Chance(seed &* 2_654_435_761 ^ UInt32(truncatingIfNeeded: (P.S + P.R * 7.3).bitPattern >> 20))
        let parts = P.pool[P.parts]; fierce = parts.contains { $0.region == .muzzle && $0.hardness > 0.5 && $0.length > 0.2 }; sheets = parts.contains { $0.region == .back && $0.way == .spread }
    }

    // What it can be told.
    /// Stands it here, from one moment to the next.
    public mutating func put(_ x: Double, _ z: Double, heading: Double = 0, _ ground: Ground) { rig.put(x, z, heading: heading, ground) }
    /// Sends it there. `speed` 1 is as it likes to walk, and `face` is which way it is to look then.
    public mutating func go(_ x: Double, _ z: Double, speed: Double = 0.8, near: Double = 0.15, face: Double? = nil) { rig.go(x, z, speed: speed, near: near, face: face) }
    public mutating func stop() { rig.stop() }
    /// Something hard is there: it is moved aside, and its feet follow.
    public mutating func shifts(_ d: V3) { rig.shift(d) }
    /// A hand on it.
    public mutating func touch() { poked = 0; touched = true }

    // What one may ask.
    public var at: V3 { rig.pos }
    public var heading: Double { rig.heading }
    public var speed: Double { rig.speed }
    /// It is on its way somewhere.
    public var going: Bool { rig.goal != nil }
    public var middle: V3 { rig.mid }
    public var head: V3 { rig.head }
    /// How far ahead of where it stands its nose comes when it bends down: so far off is where it stands to drink.
    public var reach: Double { rig.noseReach }
    /// How much room it needs to each side.
    public var room: Double { rig.wide }

    public mutating func step(_ dt: Double, _ t: Double, _ now: Now, _ ground: Ground) {
        var none: [Stuff] = []; step(dt, t, now, ground, &none)
    }

    /// It has grown. Goes on where it stands and as it feels, in its new body.
    public mutating func become(_ g: Grown, _ ground: Ground) {
        var b = Beast(g, ground); b.rig.put(rig.pos.x, rig.pos.z, heading: rig.heading, ground); b.rig.goOn(from: rig); b.senses = senses; b.breath = breath; b.wide = wide; b.mouth = mouth; b.smile = smile; b.poked = poked; b.shut = shut; b.was = was; b.fell = fell; b.puffs = puffs; b.skin = skin; b.outlook = outlook; b.performing = performing; if let k = performing.cape { var c = Cape(k.id, g, b.hair, from: k.was); c.on = 0.5; c.worn = k.worn; c.side = k.side; c.off = k.off; c.slid = k.slid; c.pulled = k.pulled; b.performing.cape = c }; self = b
    }
}
