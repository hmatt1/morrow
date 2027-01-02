// Nothing goes through anybody. Where a body is, for all that is hard and for everything that runs into it: tubes along its trunk, its neck and its head, its legs, and whatever it has that hangs
// on. A ball or an apple is moved out of them along its whole way, and not only where it is in each picture; and whoever walks, turns, leaps or lies down where it lies moves it aside.
import Foundation

/// A piece of a body: from one place to another, and how thick it is at each.
public struct Tube: Sendable {
    public var a: V3, b: V3, ra: Double, rb: Double
    public init(_ a: V3, _ b: V3, _ ra: Double, _ rb: Double) { self.a = a; self.b = b; self.ra = ra; self.rb = rb }
    /// How deep a ball there is in it, or less than 0: how far off. And which way is out.
    func deep(_ p: V3, _ r: Double) -> (much: Double, out: V3) {
        let v = b - a, l = dot(v, v), t = l > 1e-12 ? clamp(dot(p - a, v) / l) : 0, d = p - (a + v * t), q = length(d); return (r + ra + (rb - ra) * t - q, q > 1e-9 ? d / q : UP)
    }
}

extension Beast {
    /// It has come up to a ball with its face, whichever part of that was there first.
    mutating func touches(_ p: V3, _ r: Double) -> Bool { guard gap(rig.pos, p) < rig.nosing * 1.3 + r, dot(way(rig.pos, p), ahead) > 0.85, Solid.worst(p, r * 1.1 + 0.02, tubes).much > 0 else { return false }; rig.stop(); performing.target = nil; return true }
    /// All of it that one can run into. Its webs are thin.
    public var tubes: [Tube] { tubes(soft: true) }
    /// soft: also what gives way by itself, such as ears and tails.
    func tubes(soft: Bool) -> [Tube] {
        let P = rig.P; var l: [Tube] = []; l.reserveCapacity(64)
        func r(_ s: Int) -> Double { P.r[min(s, P.r.count - 1)] * rig.thin[min(s, rig.thin.count - 1)] * 1.06 + shell * 0.5 }
        for s in 0..<P.N { l.append(Tube(rig.spine[s], rig.spine[s + 1], r(s), r(s + 1))) }
        l.append(Tube(rig.head, rig.head, P.headR * 1.1, P.headR * 1.1)); l.append(Tube(rig.head, lerp(rig.head, front, 0.9), P.headR * 0.7, P.headR * 0.42))
        // Eyes stand out of a face, and out of a newborn's by a lot.
        for e in seen.eyes { let r = Double(length(V3(Double(e.x.x), Double(e.x.y), Double(e.x.z)))), at = V3(Double(e.at.x), Double(e.at.y), Double(e.at.z)); if r > 0.02 * P.S { l.append(Tube(at, at, r * 0.9, r * 0.9)) } }
        // Whatever else sits fast on a head: a hood, a cap, a beak.
        for k in P.knobs { let at = rig.head + rig.headM.turn(k.at); l.append(Tube(at, at, k.r, k.r)) }
        // Who is one shape has no neck: its head flows into its trunk.
        if P.one { l.append(Tube(rig.head, rig.spine[P.NT], P.headR * 1.14, max(r(P.NT) * 1.15, P.headR * 0.8))) }
        for h in rig.hanging where (soft || h.q.hardness > 0.6) && h.q.drawn && h.pts.count > 1 && !P.eyes.contains(where: { $0.part == h.n }) {
            let q = h.q, n = Double(h.pts.count - 1), thin = q.way == .spread ? mix(0.3, 0.035, smooth(0.1, 0.8, q.flatness)) : mix(1, 0.14, pow(q.flatness, 0.8)) // as in Form.swift
            // Its end frays in a few broad tufts (Form.swift), and those reach out past it.
            if q.plume > 0.3 || (q.way == .cover && q.down > 0.3), q.way != .spread { let L = min(q.rad * 1.5, q.len * 0.5), w = h.W.last!, a = h.pts.last! - w * (0.2 * q.len); l.append(Tube(a, a + w * (L * 0.95), q.rad * 0.95, q.rad * 0.72 + L * 0.34)) }
            func broad(_ k: Int) -> Double { max(0.006 * P.S, q.broad(min(0.88, Double(k) / n)) * 1.04) }
            for k in 1..<h.pts.count {
                let a = h.pts[k - 1], b = h.pts[k], ra = broad(k - 1), rb = broad(k); if thin > 0.6 { l.append(Tube(a, b, ra, rb)); continue }
                // A leaf, a fan or a petal: one tube down its middle and one along each edge, as thick as it is, or nearly.
                let m = max(thin, 0.22), x = cross(h.W[k - 1], h.U[k - 1]); for s in [-1.0, 0, 1] { l.append(Tube(a + x * (s * ra * (1 - m)), b + x * (s * rb * (1 - m)), ra * m, rb * m)) }
            }
        }
        // From joint to joint, as it is drawn, and a foot at the end.
        for g in rig.legs {
            if let m = g.limb { let q = P.pool[m], n = q.bones.count; guard n > 1 else { continue }; func broad(_ k: Int) -> Double { q.broad(min(0.9, Double(k) / Double(n))) * 1.05 }
                for k in 0..<(n - 1) { l.append(Tube(rig.bones[q.bones[k]].at, rig.bones[q.bones[k + 1]].at, broad(k), broad(k + 1))) }; let e = rig.bones[q.bones[n - 1]]; l.append(Tube(e.at, e.at + e.y * (q.len / Double(n)), broad(n - 1), broad(n))); continue }
            let w = P.legs.first { $0.i == g.i && $0.s == g.s }?.rad ?? P.legs.first?.rad ?? 0.05 * P.S; for k in 1..<g.bones.count { let a = rig.bones[g.bones[k - 1]].at, b = rig.bones[g.bones[k]].at; if length(b - a) > 1e-6 { l.append(Tube(a, b, w * (k == 1 ? 1.85 : 1.45), w * (k == 1 ? 1.45 : 1.3))) } }
            let e = rig.bones[g.bones.last!]; l.append(Tube(e.at + UP * (w * 0.7), e.at + e.z * (w * 1.1) + UP * (w * 0.7), w * 1.3, w * 1.3))
        }
        return l
    }
}

extension Beast {
    /// How far the first would have to go aside so that nothing hard of it is in the other: trunk, head, legs, horns and shell. Over the ground, and nothing if they only touch.
    public static func apart(_ one: Beast, _ other: Beast) -> V3 {
        let far = hypot(one.rig.mid.x - other.rig.mid.x, one.rig.mid.z - other.rig.mid.z), a = one.tubes(soft: false), b = other.tubes(soft: false); func reach(_ l: [Tube], _ m: V3) -> Double { l.reduce(0) { max($0, max(hypot($1.a.x - m.x, $1.a.z - m.z) + $1.ra, hypot($1.b.x - m.x, $1.b.z - m.z) + $1.rb)) } }; if far > reach(a, one.rig.mid) + reach(b, other.rig.mid) { return .zero }
        var most = 0.0, way = V3.zero; let between = V3(one.rig.mid.x - other.rig.mid.x, 0, one.rig.mid.z - other.rig.mid.z), usual = length(between) > 1e-6 ? normalize(between) : V3(1, 0, 0)
        for p in a { let pl = pointwiseMin(p.a, p.b) - V3(repeating: max(p.ra, p.rb)), ph = pointwiseMax(p.a, p.b) + V3(repeating: max(p.ra, p.rb)); for q in b {
            let r = max(q.ra, q.rb), ql = pointwiseMin(q.a, q.b) - V3(repeating: r), qh = pointwiseMax(q.a, q.b) + V3(repeating: r); if pl.x > qh.x || ph.x < ql.x || pl.y > qh.y || ph.y < ql.y || pl.z > qh.z || ph.z < ql.z { continue }
            let (s, t) = Solid.nearest(p.a, p.b, q.a, q.b), d = lerp(p.a, p.b, s) - lerp(q.a, q.b, t), l = length(d), deep = mix(p.ra, p.rb, s) + mix(q.ra, q.rb, t) - l; if deep <= most { continue }
            // By the shortest way over the ground, but never through the middle of the other.
            var w = V3(d.x, 0, d.z); let e = length(w); w = e > 0.25 * max(l, 1e-6) && e > 1e-4 ? w / e : usual; if dot(w, usual) < -0.2 { w = usual }; most = deep; way = w
        } }
        return way * most
    }
}

enum Solid {
    /// Where on two lines they are nearest to each other, each from 0 to 1.
    static func nearest(_ a: V3, _ b: V3, _ c: V3, _ d: V3) -> (Double, Double) {
        let u = b - a, v = d - c, w = a - c, uu = dot(u, u), vv = dot(v, v), uv = dot(u, v), uw = dot(u, w), vw = dot(v, w); if uu < 1e-12 { return (0, vv < 1e-12 ? 0 : clamp(vw / vv)) }; if vv < 1e-12 { return (clamp(-uw / uu), 0) }
        let D = uu * vv - uv * uv; var s = D > 1e-12 ? clamp((uv * vw - vv * uw) / D) : 0, t = (uv * s + vw) / vv; if t < 0 { t = 0; s = clamp(-uw / uu) } else if t > 1 { t = 1; s = clamp((uv - uw) / uu) }; return (s, t)
    }
    /// What of a head reaches out of it, covered with as few balls as need be: where they are from its middle, and how large. Measured once, by the skin, as somebody is grown.
    static func knobs(_ m: Mesh, _ P: Plan) -> [(at: V3, r: Double)] {
        let p = m.corners.filter { Int($0.bones[0]) == P.N && $0.weights[0] > 0.97 }.map { V3(Double($0.x), Double($0.y), Double($0.z)) - P.headC }, R = P.headR; var l: [(at: V3, r: Double)] = []; let mouth = (P.mouthAt ?? V3(P.headC.x, P.headC.y - R * 0.3, P.headC.z + R * 0.95)) - P.headC
        func out(_ q: V3) -> Double { var d = min(length(q) - R * 1.1, Tube(.zero, mouth * 0.9, R * 0.7, R * 0.42).deep(q, 0).much * -1); for k in l { d = min(d, length(q - k.at) - k.r) }; return d }
        for _ in 0..<10 { guard let far = p.max(by: { out($0) < out($1) }), out(far) > 0.05 * R else { break }; let r = min(0.55 * R, length(far) * 0.5); l.append((far * (1 - r / max(1e-9, length(far))), r)) }; return l
    }
    /// The deepest that a ball there is in anything.
    static func worst(_ p: V3, _ r: Double, _ tubes: [Tube]) -> (much: Double, out: V3) { var best = (much: -1e9, out: UP); for t in tubes { let d = t.deep(p, r); if d.much > best.much { best = d } }; return best }

    /// The nearest place beside all of that. What can't go down, because there is the ground, goes aside.
    static func out(_ p: V3, _ r: Double, _ tubes: [Tube], _ ground: Ground) -> V3 {
        var q = p; func low(_ q: V3) -> Double { ground.y(q.x, q.z) + r }
        for _ in 0..<24 {
            let w = worst(q, r, tubes); if w.much < 1e-5 { return q }
            if q.y + w.out.y * w.much < low(q) - 1e-6, w.out.y < 0 { var h = V3(w.out.x, 0, w.out.z); let l = length(h); h = l > 0.05 ? h / l : V3(1, 0, 0); q += h * (w.much / max(0.3, l)) } else { q += w.out * (w.much + 1e-5) }
            q.y = max(q.y, low(q))
        }
        // Between two of them, or under a belly that comes down: the nearest place on the ground that is free.
        if worst(q, r, tubes).much < 0.02 * r { return q }
        for k in 1...40 { for a in 0..<16 { let w = Double(a) * .pi / 8 + Double(k % 2) * 0.2, x = p.x + sin(w) * Double(k) * 0.35 * r, z = p.z + cos(w) * Double(k) * 0.35 * r, s = V3(x, ground.y(x, z) + r, z); if worst(s, r, tubes).much < 1e-3 { return s } } }
        return q
    }
}

extension Stuff {
    /// How large it is as a ball.
    var round: Double { size * (kind == .food ? 0.8 * mix(0.35, 1, much) : 1) }
    /// Who moves moves it aside, and it goes off that way: never faster than somebody can push.
    mutating func givesWay(_ dt: Double, _ tubes: [Tube], _ ground: Ground, bitten: Bool = false) {
        let r = round * (bitten ? 0.8 : 1) /* teeth go in a little */, q = Solid.out(at, r, tubes, ground), d = q - at, l = length(d); if l < 1e-6 { return }; at += d * min(1, max(12 * dt, 0.5 * r) / l); if bitten { return }
        let n = d / l, fast = min(l / max(dt, 1e-3), 2.2), along = dot(speed, n); if along < fast { speed += n * ((fast - along) * 0.6) }
    }
    /// So far by itself, in steps that are smaller than it is. What it runs into it bounces off, softly.
    mutating func flies(_ dt: Double, _ tubes: [Tube], _ ground: Ground) {
        let r = round, n = min(40, max(1, Int((length(speed) * dt / (0.35 * r)).rounded(.up)))), h = dt / Double(n)
        for _ in 0..<n {
            at += speed * h; let w = Solid.worst(at, r, tubes); if w.much <= 0 { continue }; let into = dot(speed, w.out); at = Solid.out(at, r, tubes, ground)
            if into < 0 { if thrown, into < -0.8 { bumped = at - w.out * r; thrown = false; speed = (speed - w.out * (1.4 * into)) * 0.6 } else { speed -= w.out * (1.15 * into) } }
        }
    }
    /// A finger has it. It slides over whoever is in between.
    mutating func slides(to p: V3, _ tubes: [Tube], _ ground: Ground) {
        let r = round, n = min(60, max(1, Int((length(p - at) / (0.35 * r)).rounded(.up)))); for k in 0..<n { at += (p - at) / Double(n - k); at = Solid.out(at, r, tubes, ground) }
    }
}
