// What comes to Bone desert: a fish that is mostly ribs, a twig that is a lizard, a red fruit that is mostly water, a flower for one day, and a nest of small bones.
import Foundation

extension Dwelling {
    static let bones = Dwelling(id: "bones", guests: [
        Guest(kind: "ThingKind_Minnow", idea: "mostly ribs, like everything here", living: .swims, mesh: .ribFish, size: 0.24, tones: [("#fffdf0", "#8f97cc"), ("#f5477c", "#a82a78"), ("#d8d2f0", "#7480bc")], high: 0.03),
        Guest(kind: "ThingKind_Lizard", idea: "a small bone, until it blinks", living: .basks, mesh: .boneLizard, size: 0.375, tones: [("#fff6e0", "#9fa4d4"), ("#ffb52e", "#c8653f"), ("#c3b4ee", "#6a6cac")]),
        Guest(kind: "ThingKind_ThornFruit", idea: "red, and mostly water", living: .lies, mesh: .waterFruit, size: 0.195, tones: [("#f0305c", "#86205f"), ("#b8b0c8", "#6068a0"), ("#ffd8cc", "#c07c9c")]),
        Guest(kind: "ThingKind_DesertFlower", idea: "has one day, and has opened", living: .blooms, mesh: .dayFlower, size: 0.52, tones: [("petal", "petal2"), ("stem", "stem2"), ("petalb", "petalb2")]),
        Guest(kind: "ThingKind_Nest", idea: "small bones, in the arms of a large one", living: .built, mesh: .boneNest, size: 0.44, tones: [("#fffdf0", "#8f97cc"), ("#f0e2cc", "#9f9fd2"), ("#d8d2f0", "#7480bc")]),
    ], pools: ["PlaceKind_LastPool": pool, "PlaceKind_StreamBank": pool], beds: ["PlaceKind_SaltThorns": (2.3, 0.9, 0.5)], climate: Climate(rain: .never, snow: .never))
    private static let pool = Pool(x: Bones.pool.x + 0.15, z: Bones.pool.z - 0.1, r: 0.38, level: Bones.level)
}
extension Mesh {
    fileprivate static let ribFish: Mesh = {
        let b = V3(0, 0.02, -0.1); var l = [pod([(0.35, 0.02, 0.1, 0.12), (0.55, 0.05, 0.2, 0.21), (0.8, 0.04, 0.17, 0.15), (1.0, 0, 0.05, 0.05)], around: 7).cut(0), thorn(V3(0, 0.02, 0.4), V3(0, 0.02, -0.8), 0.05, end: 0.03).cut(0, .sway, 0.5, at: V3(0, 0, 0.4)), leaf([V3(0, 0.02, -0.72), V3(0, 0.36, -1.1), V3(0, 0.1, -0.96), V3(0, 0.02, -1.14), V3(0, -0.08, -0.96), V3(0, -0.28, -1.08)]).cut(1, .sway, 0.9, at: b)]
        for i in 0..<5 { let z = 0.2 - Double(i) * 0.2, h = 0.34 - Double(i) * 0.05; for s in [-1.0, 1] { l.append(thorn(V3(0, 0.02, z), V3(s * h * 0.55, 0.02 + h * 0.75, z - 0.08), 0.03).cut(0, .sway, 0.5, at: V3(0, 0, 0.4))); l.append(thorn(V3(0, 0.02, z), V3(s * h * 0.7, 0.02 - h * 0.5, z - 0.08), 0.03).cut(0, .sway, 0.5, at: V3(0, 0, 0.4))) } }; for s in [-1.0, 1] { l += eye(V3(s * 0.16, 0.11, 0.7), 0.09, out: V3(s, 0.3, 0.4)) }; return one(l)
    }()
    /// It has lain so long between them that it has taken on their ways: white, bent, with a comb of ribs along its back.
    fileprivate static let boneLizard: Mesh = {
        let n = V3(0, 0.14, 0.4), t = V3(0, 0.12, -0.3); var l = [pod([(-0.35, 0.12, 0.08, 0.08), (0, 0.15, 0.13, 0.11), (0.35, 0.15, 0.1, 0.09), (0.45, 0.17, 0.07, 0.07)], around: 7).cut(0), pod([(0.42, 0.18, 0.07, 0.07), (0.62, 0.22, 0.14, 0.1), (0.88, 0.19, 0.09, 0.06), (1.02, 0.17, 0.03, 0.03)], around: 7).cut(0, .sway, 0.8, at: n), pod([(-0.85, 0.05, 0.035, 0.035), (-0.32, 0.12, 0.08, 0.08)], around: 6).cut(0, .sway, 1, at: t), pod([(-1.35, 0.05, 0.02, 0.02), (-1.22, 0.05, 0.06, 0.06), (-0.84, 0.05, 0.035, 0.035)], around: 6).cut(0, .sway, 1, at: t)]
        for i in 0..<6 { let z = 0.34 - Double(i) * 0.14, h = 0.3 * sin(Double(i + 1) / 7 * .pi); l.append(thorn(V3(0, 0.22, z), V3(0, 0.24 + h, z - 0.1), 0.035).cut(2)) }; l.append(pod([(0.56, 0.235, 0.145, 0.07), (0.62, 0.24, 0.145, 0.085)], around: 7).cut(1, .sway, 0.8, at: n))
        for s in [-1.0, 1] { l += eye(V3(s * 0.11, 0.28, 0.68), 0.05, out: V3(s, 0.5, 0.3), .sway, 0.8, hinge: n); for (z, f) in [(0.28, 1.0), (-0.24, -1.0)] { let a = V3(s * 0.09, 0.14, z), b = V3(s * 0.32, 0.18, z + 0.04), c = V3(s * 0.42, 0, z + 0.14); l.append(thorn(a, b, 0.04, end: 0.035).cut(0, .sway, s * f * 0.5, at: a)); l.append(thorn(b, c, 0.035, end: 0.025).cut(0, .sway, s * f * 0.5, at: a)) } }; return one(l)
    }()
    /// Eaten, there is half a skin, and it is dry by evening.
    fileprivate static let waterFruit: Mesh = {
        let p = V3(0, 0.4, 0), floor = V3(0, 0.03, 0); var l = [egg(p, V3(0.43, 0.4, 0.43), 13, 9).cut(0, .eaten, 0, at: floor, soft: true), egg(p + V3(0.19, 0.17, 0.3), V3(0.07, 0.09, 0.05), 6, 4).cut(2, .eaten, 0.01, at: floor)]
        for k in 0..<6 { let a = Double(k) * 1.047, t = p + V3(0, 0.36, 0); l.append(leaf([t, t + V3(sin(a - 0.3) * 0.13, 0.02, cos(a - 0.3) * 0.13), t + V3(sin(a) * 0.32, 0.16, cos(a) * 0.32), t + V3(sin(a + 0.3) * 0.13, 0.02, cos(a + 0.3) * 0.13)]).cut(1, .eaten, 0.02, at: t)); let d = V3(sin(a + 0.5), 0.2, cos(a + 0.5)), q = p + d * 0.38; l.append(thorn(q, q + d * 0.24, 0.03).cut(1, .eaten, 0.03, at: q)) }
        for k in 0..<9 { let b = Double(k) * 0.698, c = b + 0.698; func e(_ g: Double, _ r: Double, _ y: Double) -> V3 { V3(sin(g) * r, y, cos(g) * r) }; l.append(leaf([e(b, 0.16, 0.02), e(c, 0.16, 0.02), e(c, 0.4, 0.22 + 0.06 * sin(c * 3)), e(b, 0.4, 0.22 + 0.06 * sin(b * 3))]).cut(0, .bared, 0, at: floor)); l.append(leaf([e(0, 0, 0.03), e(b, 0.16, 0.03), e(c, 0.16, 0.03)]).cut(2, .bared, 0, at: floor)) }; return one(l)
    }()
    /// Larger than those that come up by themselves where somebody has walked.
    fileprivate static let dayFlower: Mesh = {
        let y = 0.92; var l = [thorn(V3(0, 0, 0), V3(0.05, 0.5, 0.02), 0.035, end: 0.03, 5).cut(1), thorn(V3(0.05, 0.5, 0.02), V3(0, y, 0), 0.03, end: 0.035, 5).cut(1), egg(V3(0, y + 0.06, 0), V3(0.1, 0.07, 0.1), 9, 6).cut(2, soft: true)]
        for a in [0.6, 2.7, 4.6] { let d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x) * 0.06; l.append(leaf([V3(0, 0.03, 0), d * 0.2 - s + V3(0, 0.2, 0), d * 0.48 + V3(0, 0.24, 0), d * 0.2 + s + V3(0, 0.2, 0)]).cut(1)) }
        for (n, r, lift, w, shift) in [(7, 0.46, 0.06, 0.17, 0.0), (6, 0.3, 0.16, 0.13, 0.4)] { for k in 0..<n { let a = Double(k) / Double(n) * 2 * .pi + shift, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x) * w, h = d * 0.06 + V3(0, y, 0); func up(_ p: V3) -> V3 { let g = p - h; let t = 1.25; return h + d * (dot(g, d) * cos(t)) + V3(0, dot(g, d) * sin(t) + g.y, 0) + (g - d * dot(g, d) - V3(0, g.y, 0)) }
            l.append(leaf([h, h + d * r * 0.5 - s + V3(0, lift * 0.5, 0), h + d * r + V3(0, lift, 0), h + d * r * 0.5 + s + V3(0, lift * 0.5, 0)].map(up)).cut(n == 7 ? 0 : 0, .open, 1.25 - (n == 6 ? 0.35 : 0), at: h)) } }; return one(l)
    }()
    fileprivate static let boneNest: Mesh = nest(30, high: 0.26, loose: 0.3, seed: 30) { i, r in let l = r.next(0.5, 0.95), w = r.next(0.035, 0.05); return one([thorn(V3(-l / 2, 0, 0), V3(l / 2, 0.02, 0.04), w, end: w, 5)] + [-1.0, 1].flatMap { s in [0.04, -0.04].map { z in egg(V3(s * l / 2, 0.01, z + (s > 0 ? 0.04 : 0)), V3(repeating: w * 1.45), 5, 2) } }).cut(i % 3) }
}
