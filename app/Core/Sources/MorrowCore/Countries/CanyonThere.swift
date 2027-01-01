// What comes to Red canyon: a thread that feels its way, somebody with a head at both ends, a red fruit, and a nest of stones.
import Foundation

extension Dwelling {
    static let canyon = Dwelling(id: "canyon", guests: [
        Guest(kind: "ThingKind_Minnow", idea: "a thread with whiskers, and no use for eyes", living: .swims, mesh: .thread, size: 0.288, tones: [("#ffe3d2", "#d08a9a"), ("#ffb59c", "#b0567c"), ("#fff6e6", "#d8a8b0")], high: 0.02),
        Guest(kind: "ThingKind_Lizard", idea: "a twig with a head at both ends", living: .basks, mesh: .bothEnds, size: 0.375, tones: [("#5a2c63", "#2c1840"), ("#ffd08a", "#b0607c"), ("#39a08c", "#1f5d70")], high: 0.0),
        Guest(kind: "ThingKind_ThornFruit", idea: "sweet, and it says so with spines", living: .lies, mesh: .pear, size: 0.195, tones: [("#e8304c", "#7d1648"), ("#ffe0a0", "#c07a78"), ("#4fae93", "#1f5d70")]),
        Guest(kind: "ThingKind_Nest", idea: "stones, each one chosen", living: .built, mesh: .stoneNest, size: 0.44, tones: [("#ffc087", "#9c5484"), ("#ee6540", "#7b3a72"), ("#c8412f", "#5c2c63")]),
    ], pools: ["PlaceKind_SeepPool": pool, "PlaceKind_StreamBank": pool], beds: ["PlaceKind_ThornGarden": (-2.75, 4.0, 0.45)], climate: Climate(rain: .dries, snow: .melts))
    private static let pool = Pool(x: Canyon.pool.x + 0.12, z: Canyon.pool.z - 0.1, r: 0.38, level: Canyon.level)
}
extension Mesh {
    /// It has lived in the dark inside the stone for so long that it has given back its eyes.
    fileprivate static let thread: Mesh = {
        let r: [(z: Double, y: Double, wide: Double, high: Double)] = [(-1.5, 0, 0.015, 0.02), (-1.0, 0, 0.05, 0.08), (-0.5, 0, 0.08, 0.1), (0, 0, 0.1, 0.11), (0.5, 0.01, 0.11, 0.11), (0.85, 0.01, 0.09, 0.08), (1.02, 0, 0.03, 0.03)]
        var l = [pod(Array(r[3...6])).cut(0, soft: true), pod(Array(r[1...3])).cut(0, .sway, 1, at: V3(0, 0, 0), soft: true), pod(Array(r[0...1])).cut(0, .sway, 1, at: V3(0, 0, 0), soft: true), leaf([V3(0, 0.1, 0.3), V3(0, 0.3, 0.05), V3(0, 0.24, -0.4), V3(0, 0.08, -0.45)]).cut(1, .sway, 0.35)]
        l.append(leaf([V3(0, 0.03, -1.2), V3(0, 0.25, -1.6), V3(0, 0, -1.75), V3(0, -0.15, -1.55)]).cut(1, .sway, 1)); for s in [-1.0, 1] { for (y, a) in [(0.04, 0.5), (-0.02, 1.0)] { l.append(thorn(V3(s * 0.05, y, 0.98), V3(s * (0.05 + sin(a) * 0.62), y + 0.16, 0.98 + cos(a) * 0.5), 0.022).cut(2, .sway, 0.5 * s, at: V3(s * 0.05, y, 0.98))) }; l.append(leaf([V3(s * 0.1, 0, 0.55), V3(s * 0.34, 0.03, 0.35), V3(s * 0.1, 0, 0.38)]).cut(1, .wing, s, at: V3(s * 0.1, 0, 0.5))) }; return one(l)
    }()
    /// Nobody has found out which of the two decides.
    fileprivate static let bothEnds: Mesh = {
        var l = [pod([(-0.62, 0.13, 0.09, 0.08), (-0.25, 0.13, 0.14, 0.11), (0.25, 0.13, 0.14, 0.11), (0.62, 0.13, 0.09, 0.08)], around: 7).cut(0)]; for k in 0..<3 { let z = (Double(k) - 1) * 0.3; l.append(pod([(z - 0.05, 0.135, 0.143, 0.115), (z + 0.05, 0.135, 0.143, 0.115)], around: 7).cut(1)) }
        for s in [-1.0, 1] {
            let h = V3(0, 0.13, s * 0.6), k = s * 1.0; l.append(pod([(0.55, 0.14, 0.085, 0.075), (0.78, 0.18, 0.13, 0.1), (0.98, 0.17, 0.1, 0.07), (1.14, 0.15, 0.03, 0.03)], around: 7).set(y: s < 0 ? .pi : 0).cut(0, .sway, k, at: h)); for e in [-1.0, 1] { l += eye(V3(e * 0.1, 0.24, s * 0.84), 0.055, out: V3(e, 0.4, s * 0.4), .sway, k, hinge: h); l.append(leaf([V3(e * 0.03, 0.27, s * 0.72), V3(e * 0.1, 0.4, s * 0.62), V3(e * 0.1, 0.25, s * 0.6)]).cut(2, .sway, k, at: h)) }
            for e in [-1.0, 1] { let a = V3(e * 0.1, 0.13, s * 0.36), b = V3(e * 0.32, 0.18, s * 0.42), c = V3(e * 0.4, 0, s * 0.54), w = s * e * 0.5; l.append(thorn(a, b, 0.045, end: 0.035).cut(0, .sway, w, at: a)); l.append(thorn(b, c, 0.035, end: 0.02).cut(0, .sway, w, at: a)) }
        }
        return one(l)
    }()
    /// Eaten, its skin is left, with all its spines. They were never what was good about it.
    fileprivate static let pear: Mesh = {
        let p = V3(0, 0.42, 0); var l = [pod([(-0.55, 0, 0.1, 0.1), (-0.3, 0, 0.3, 0.3), (0.05, 0, 0.44, 0.42), (0.38, 0, 0.36, 0.34), (0.56, 0, 0.2, 0.19)], around: 9).set(p, x: -0.35).cut(0, .eaten, 0.0, at: V3(0, 0.1, 0), soft: true)]
        var r = Chance(4); for _ in 0..<17 { let a = r.next(0, 6.283), b = r.next(-0.8, 1.2), d = V3(cos(b) * sin(a), sin(b) * 0.95, cos(b) * cos(a)), q = p + d * V3(0.38, 0.36, 0.42); l.append(thorn(q, q + d * 0.28, 0.035).cut(1, .eaten, 0.02, at: q)) }
        for k in 0..<6 { let a = Double(k) * 1.047, top = p + V3(0, 0.2, 0.5); l.append(leaf([top, top + V3(sin(a - 0.35) * 0.14, cos(a - 0.35) * 0.14, 0.03), top + V3(sin(a) * 0.28, cos(a) * 0.28, 0.1), top + V3(sin(a + 0.35) * 0.14, cos(a + 0.35) * 0.14, 0.03)]).cut(2, .eaten, 0.01, at: top)) }
        for k in 0..<6 { let a = Double(k) * 1.047, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x) * 0.2, h = V3(0, 0.03, 0); l.append(leaf([h, d * 0.3 - s + V3(0, 0.05, 0), d * 0.62 + V3(0, 0.26, 0), d * 0.3 + s + V3(0, 0.05, 0)]).cut(k % 2, .bared, 0.0, at: h)); l.append(thorn(d * 0.45 + V3(0, 0.14, 0), d * 0.68 + V3(0, 0.06, 0), 0.03).cut(1, .bared, 0, at: h)) }; return one(l)
    }()
    fileprivate static let stoneNest: Mesh = nest(30, high: 0.24, loose: 0.3, seed: 12) { i, r in let s = r.next(0.13, 0.24); return Mesh.sphere(1, 6, 4).set(size: V3(s * 1.3, s * 0.8, s), x: r.next(0, 3), y: r.next(0, 3)).cut(i % 3) }
}
