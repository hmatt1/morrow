// What comes to High meadow: a flower that has let go, a fish that hasn't noticed where the water ends, pale berries, and a wreath.
import Foundation

extension Dwelling {
    static let high = Dwelling(id: "high", guests: [
        Guest(kind: "ThingKind_Butterfly", idea: "a flower that has let go", living: .flies, mesh: .loose, size: 0.195, tones: [("petal", "petal2"), ("gold", "gold2"), ("ground", "ground2")], high: 0.34),
        Guest(kind: "ThingKind_Minnow", idea: "hasn't noticed where the water ends", living: .swims, mesh: .airFish, size: 0.24, tones: [("#fffdf2", "#a9c0ec"), ("#8fd0e8", "#4a7cc0"), ("#ff9a8e", "#a85a9c")], high: 0.34),
        Guest(kind: "ThingKind_Berries", idea: "pale blue, each with its flower still on", living: .lies, mesh: .paleBerries, size: 0.176, tones: [("#a8c8f4", "#5a72b8"), ("#fffbe8", "#b3b6e6"), ("#7fb04a", "#347d70")]),
        Guest(kind: "ThingKind_Nest", idea: "a wreath, for nobody in particular", living: .built, mesh: .wreath, size: 0.44, tones: [("#a6ca57", "#347d70"), ("petal", "petal2"), ("pale", "pale2")]),
    ], pools: ["PlaceKind_CloudPool": pool, "PlaceKind_StreamBank": pool], beds: ["PlaceKind_FlowerMeadow": (0.25, -0.35, 0.95)], grows: true, climate: Climate(rain: .below, snow: .never, only: ["cloud2", "deep", "cloud", "big", "big2"]))
    private static let pool = Pool(x: High.pool.x, z: High.pool.z, r: 0.34, level: 0.28, wide: 2)
}
extension Mesh {
    /// Among the others it is one of them. Then it claps its petals, and goes to stand somewhere else.
    fileprivate static let loose: Mesh = {
        var l = [egg(V3(0, 0.03, 0), V3(0.17, 0.12, 0.17), 9, 6).cut(1, soft: true), thorn(V3(0, -0.05, 0), V3(0.05, -0.85, -0.12), 0.035, end: 0.025).cut(2), thorn(V3(0.05, -0.85, -0.12), V3(0.0, -1.5, 0.02), 0.025, end: 0.015).cut(2)]; for s in [-1.0, 1] { l += eye(V3(s * 0.08, 0.13, 0.1), 0.045, out: V3(s * 0.4, 0.6, 1)) }
        for k in 0..<5 { let a = Double(k) * 1.2566, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x), h = d * 0.13; l.append(leaf([h, h + d * 0.3 - s * 0.26 + V3(0, 0.02, 0), d * 0.85 - s * 0.3 + V3(0, 0.08, 0), d * 1.02 + V3(0, 0.05, 0), d * 0.85 + s * 0.3 + V3(0, 0.08, 0), h + d * 0.3 + s * 0.26 + V3(0, 0.02, 0)]).cut(0, .open, -0.75, at: h)) }; return one(l)
    }()
    /// It swims a hand above the pool, with sails for fins, and is very sure of itself.
    fileprivate static let airFish: Mesh = {
        var l = [pod([(-0.75, 0.02, 0.05, 0.07), (-0.4, 0, 0.15, 0.19), (0.1, 0, 0.23, 0.27), (0.5, 0.01, 0.2, 0.22), (0.76, 0, 0.07, 0.08)], around: 10).cut(0, soft: true), leaf([V3(0, 0.02, -0.68), V3(0, 0.5, -1.2), V3(0, 0.1, -1.0), V3(0, -0.36, -1.15)]).cut(1, .sway, 1, at: V3(0, 0, -0.5)), leaf([V3(0, 0.24, 0.3), V3(0, 0.72, -0.05), V3(0, 0.55, -0.42), V3(0, 0.16, -0.4)]).cut(1, .sway, 0.15)]
        for s in [-1.0, 1] { l += eye(V3(s * 0.17, 0.08, 0.52), 0.08, out: V3(s, 0.2, 0.5)); l.append(leaf([V3(s * 0.2, 0, 0.25), V3(s * 0.75, 0.14, 0.22), V3(s * 1.1, 0.16, -0.18), V3(s * 0.7, 0.04, -0.22), V3(s * 0.2, 0, -0.06)]).cut(1, .wing, s * 1.3, at: V3(s * 0.2, 0, 0))); l.append(egg(V3(s * 0.18, -0.04, 0.42), V3(0.05, 0.05, 0.07), 6, 4).cut(2)) }; return one(l)
    }()
    /// Eaten, the small white flowers lie there. They don't taste of anything.
    fileprivate static let paleBerries: Mesh = {
        var l = [thorn(V3(-0.75, 0.05, -0.1), V3(0.75, 0.12, 0.05), 0.04, end: 0.03, 5).cut(2)]; for (i, p) in [V3(-0.45, 0.26, 0.28), V3(0.08, 0.28, 0.36), V3(0.5, 0.27, -0.24), V3(-0.1, 0.27, -0.3)].enumerated() {
            let o = Double(i) * 0.22, t = p + V3(0, 0.22, 0.06), low = V3(p.x, 0.05, p.z); l.append(egg(p, V3(0.27, 0.26, 0.27)).cut(0, .eaten, o, at: low, soft: true)); for (j, at, b) in [(Joint.eaten, t, 1.0), (.bared, low, 0.9)] { for k in 0..<5 { let a = Double(k) * 1.2566 + Double(i), d = V3(sin(a), 0, cos(a)) * b, s = V3(d.z, 0, -d.x) * 0.1; l.append(leaf([at, at + d * 0.12 - s, at + d * 0.25 + V3(0, 0.05, 0), at + d * 0.12 + s]).cut(1, j, o, at: at)) } }
        }; l.append(leaf([V3(-0.6, 0.08, -0.1), V3(-0.75, 0.24, -0.42), V3(-0.5, 0.3, -0.7), V3(-0.38, 0.18, -0.38)]).cut(2)); return one(l)
    }()
    fileprivate static let wreath: Mesh = { var l = [nest(46, high: 0.28, loose: 0.4, seed: 2) { i, r in let n = r.next(0.7, 1.1), u = r.next(0.04, 0.14); return one([leaf([V3(-n / 2, 0, 0.02), V3(0, u, 0.05), V3(0, u - 0.08, 0.04)]), leaf([V3(n / 2, 0.05, 0.06), V3(0, u, 0.05), V3(0, u - 0.08, 0.04)]), leaf([V3(-n / 2, 0, 0.02), V3(0, u, 0.05), V3(0, u, -0.05)])]).cut(0) }]
        for i in 0..<9 { let a = Double(i) * 0.698, p = V3(sin(a) * 0.9, 0.34 + 0.04 * sin(a * 3), cos(a) * 0.9), o = 0.3 + Double(i) * 0.055; for k in 0..<5 { let b = Double(k) * 1.2566, d = V3(sin(b), 0.15, cos(b)), s = V3(d.z, 0, -d.x) * 0.065; l.append(leaf([p, p + d * 0.09 - s, p + d * 0.19, p + d * 0.09 + s]).cut(i % 2 == 0 ? 1 : 2, .eaten, o, at: p)) } }; return one(l) }()
}
