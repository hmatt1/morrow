// Seed heads that stand over the grass: Wind country's own thing to touch. A finger on one, or drawn through it, or a strong gust, and it bursts; the wind takes
// the seeds along (Finger.scatter), and a bare knob stays behind until new ones have grown. They nod in the wind, and lean away from whoever goes by.
import Foundation

struct Heads: Sendable {
    struct Head: Sendable {
        let root: V3, size: Double
        /// How much of its seeds it has, and for how long it has been as it is.
        var left = 1.0, since = 99.0
        /// It has burst under this finger, and nobody has been told yet.
        var fresh = false
        var leans = (x: Spring(hz: 1.3, damp: 0.16), z: Spring(hz: 1.15, damp: 0.16))
        var turn: Turn { let l = hypot(leans.x.x, leans.z.x); return l < 1e-6 ? Turn() : Turn(axis: V3(leans.z.x / l, 0, -leans.x.x / l), angle: min(l, 1.1)) }
        /// The middle of its ball.
        var top: V3 { root + turn.apply(V3(0, size, 0)) }
        var full: Bool { left > 0.55 }
    }
    /// How long it stays bare, and how long new seeds take.
    static let bare = 25.0, grows = 14.0
    private(set) var all: [Head]
    /// Those that have burst since this was last asked: where, and which way the seeds go.
    private var flown: [(at: V3, way: V3)] = []

    init(_ places: [(x: Double, z: Double, size: Double)], _ land: Land) { all = places.map { Head(root: V3($0.x, land.y($0.x, $0.z) - 0.02, $0.z), size: $0.size) } }

    mutating func step(_ a: Around) {
        for i in all.indices {
            var h = all[i]; h.since += a.dt; if h.left < 1, h.since > Self.bare { h.left = min(1, h.left + a.dt / Self.grows) }; if h.since > 1.5 { h.fresh = false }
            let w = a.wind.at(h.root.x, h.root.z), q = hypot(w.x, w.z); var to = (x: w.x * 0.42, z: w.z * 0.42)
            for f in a.feet { let d = V3(h.root.x - f.x, 0, h.root.z - f.z), l = length(d), r = f.w + 0.22; if l < r, f.y < h.root.y + h.size { let k = 0.9 * (1 - l / r) / max(l, 1e-4); to.x += d.x * k; to.z += d.z * k } }
            h.leans.x.step(a.dt, clamp(to.x, -0.9, 0.9)); h.leans.z.step(a.dt, clamp(to.z, -0.9, 0.9)); all[i] = h
            if q > 1.05, h.full { burst(i, V3(w.x, 0, w.z) / q, by: false) }
        }
    }
    /// The nearest that still has its seeds. near: how far a place is from the finger, in points.
    func under(_ near: (V3) -> Double) -> Int? { all.indices.filter { all[$0].full || all[$0].fresh }.map { ($0, near(all[$0].top)) }.filter { $0.1 < 34 }.min { $0.1 < $1.1 }?.0 }
    mutating func burst(_ i: Int, _ way: V3, by finger: Bool) {
        guard all[i].full else { return }; flown.append((all[i].top, way)); all[i].left = 0; all[i].since = 0; all[i].fresh = finger; all[i].leans.x.v += way.x * 7; all[i].leans.z.v += way.z * 7
    }
    /// It nods, as if somebody had blown at it, and loses hardly any.
    mutating func nod(_ i: Int, _ way: V3) { all[i].leans.x.v += way.x * 6; all[i].leans.z.v += way.z * 6 }
    /// A finger has come and gone: whether that was what made it burst.
    mutating func told(_ i: Int) -> Bool { guard all.indices.contains(i) else { return false }; defer { all[i].fresh = false }; return all[i].fresh || all[i].full }
    mutating func taken() -> [(at: V3, way: V3)] { defer { flown = [] }; return flown }

    static let tones = [("#fffdf4", "#d4d2d8"), ("#a9bc52", "#4f8a68"), ("#d8a860", "#8c5c50")]
    /// Four rows each, as `There.rows`. Nothing stands right before the lens.
    func rows(_ set: Int, _ eye: V3) -> [F4] { all.flatMap { h -> [F4] in let s = h.size * smooth(0.5, 1.4, length(h.top - eye)); return s < 0.01 ? [] : [row(h.root, s), F4(h.turn.v), F4(Float(h.left), 0, 0, 0), F4(Float(set), 0, 0, 0)] } }
}

extension Mesh {
    /// Its stalk is 1 long, and the ball stands on it. Each seed has its turn to go.
    static let clock: Mesh = {
        let c = V3(0, 1, 0), n = 38; var l = [thorn(.zero, c, 0.014, end: 0.011, 4).cut(1, soft: true), egg(c, V3(0.042, 0.038, 0.042), 7, 5).cut(2, soft: true)]
        for i in 0..<n {
            let y = 1 - 2 * (Double(i) + 0.5) / Double(n), r = (1 - y * y).squareRoot(), g = Double(i) * 2.39996, d = V3(cos(g) * r, y, sin(g) * r), u = normalize(cross(d, abs(y) < 0.9 ? V3(0, 1, 0) : V3(1, 0, 0))), v = cross(d, u)
            var parts = [thorn(c + d * 0.03, c + d * 0.16, 0.004, end: 0.003, 3)]
            for k in 0..<5 { let a = Double(k) / 5 * 2 * .pi, q = u * cos(a) + v * sin(a), s = u * -sin(a) + v * cos(a); parts.append(leaf([c + d * 0.15, c + d * 0.2 + q * 0.062 - s * 0.017, c + d * 0.2 + q * 0.062 + s * 0.017])) }
            var m = one(parts); for j in m.vertices.indices { m.vertices[j].n = d } // it is lit as the ball it is part of
            l.append(m.cut(0, .eaten, Double((i * 17) % n) / Double(n) * 0.8, at: c, soft: true))
        }
        return one(l)
    }()
}
