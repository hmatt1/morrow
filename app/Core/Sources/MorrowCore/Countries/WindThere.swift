// What comes to Wind country: ears with nobody between them, eyes that swim, berries, and a nest of grass.
import Foundation

extension Dwelling {
    static let wind = Dwelling(id: "wind", guests: [
        Guest(kind: "ThingKind_Butterfly", idea: "two ears, and hardly anybody between them", living: .flies, mesh: .ears, size: 0.221, tones: [("#fff4e6", "#b9a2d8"), ("#ff9f7c", "#b04f86"), ("#6d5a9c", "#3b2f66")], high: 0.34),
        Guest(kind: "ThingKind_Minnow", idea: "an eye that swims", living: .swims, mesh: .eyeFish, size: 0.204, tones: [("#fff6dc", "#8fb9c4"), ("#f2b33d", "#b5652e"), ("#2f6f78", "#173f4c")], high: 0.02),
        Guest(kind: "ThingKind_Berries", idea: "three dark ones on a twig", living: .lies, mesh: .berries, size: 0.176, tones: [("#5a3f86", "#2a1c50"), ("#a8553f", "#5b2a3e"), ("#6fa845", "#2f6446")]),
        Guest(kind: "ThingKind_Nest", idea: "grass, gone round until it stayed", living: .built, mesh: .grassNest, size: 0.44, tones: [("#f0dd86", "#8d8a58"), ("#c9b552", "#5d7a52"), ("#fff3c4", "#a8a37c")]),
    ], pools: ["PlaceKind_Tarn": tarn, "PlaceKind_StreamBank": tarn], beds: ["PlaceKind_Thicket": (-3.0, -1.7, 0.55)], grows: true, climate: Climate(rain: .falls, snow: .lies, white: (["ground": 0.8, "root": 0.25, "flash": 1], ["ground2": 0.75, "root2": 0.3]),
        carries: .init(mesh: .blade, size: 0.18, tones: [("flash", "ground"), ("ground", "ground2")])),
        // Round the clearing, and two at each of the other places.
        heads: [(-0.35, -2.0, 0.66), (-0.62, -1.75, 0.54), (1.3, -2.15, 0.7), (1.28, -0.35, 0.6), (-0.5, -0.1, 0.56), (2.5, -1.3, 0.62), (-1.7, -2.6, 0.68), (0.5, 1.5, 0.5), (8.2, -7.2, 0.6), (9.0, -6.9, 0.52), (-2.5, -2.9, 0.62), (-3.9, -1.9, 0.56), (-4.2, -2.2, 0.66), (-3.7, -1.1, 0.58), (-2.6, -1.0, 0.64), (-5.3, -2.1, 0.6)])
    /// Off its bank, where somebody who drinks looks in.
    private static let tarn = Pool(x: 10.1, z: -8.85, r: 0.55, level: Place.tarn.level)
}
extension Mesh {
    /// Ears as long as it is small, and it flies with them.
    fileprivate static let ears: Mesh = {
        let out = [V3(0, 0, 0.05), V3(0.3, 0.02, 0.24), V3(0.95, 0.06, 0.42), V3(1.5, 0.05, 0.36), V3(1.72, 0, 0.14), V3(1.4, 0, -0.1), V3(0.7, 0, -0.16)]; var l = [pod([(-0.55, 0, 0.02, 0.02), (-0.25, 0, 0.1, 0.1), (0.1, 0.02, 0.13, 0.12), (0.3, 0.04, 0.08, 0.08)]).cut(0, soft: true), egg(V3(0, 0.1, 0.42), V3(0.2, 0.18, 0.19)).cut(0, soft: true)]
        for s in [-1.0, 1] { func wing(_ k: Double, _ y: Double) -> [V3] { out.map { V3(s * (0.06 + (k < 1 ? 0.2 : 0) + $0.x * k), $0.y + y, $0.z * k + (k < 1 ? 0.07 : 0)) } }; for (k, y, t) in [(1.0, 0.0, 0), (0.66, 0.02, 1), (0.66, -0.02, 1)] { l.append(leaf(wing(k, y)).cut(t, .wing, s, at: V3(s * 0.05, 0.05, 0))) }; l += eye(V3(s * 0.13, 0.14, 0.54), 0.06, out: V3(s, 0.2, 0.9)) }
        return one(l)
    }()
    /// One large eye, seen from either side, with a tail to it.
    fileprivate static let eyeFish: Mesh = {
        var l = [egg(V3(0, 0, 0.1), V3(0.4, 0.5, 0.52), 12, 8).cut(0, soft: true), leaf([V3(0, 0, -0.34), V3(0, 0.42, -0.95), V3(0, 0.12, -0.78), V3(0, -0.3, -0.98)]).cut(1, .sway, 1.2, at: V3(0, 0, -0.34)), leaf([V3(0, 0.4, 0.25), V3(0, 0.86, -0.12), V3(0, 0.42, -0.2)]).cut(1, .sway, 0.2)]
        for s in [-1.0, 1] { l.append(egg(V3(s * 0.25, 0.07, 0.2), V3(0.19, 0.31, 0.31)).cut(1, soft: true)); l += eye(V3(s * 0.33, 0.08, 0.23), 0.19, out: V3(s, 0.15, 0.5)); l.append(leaf([V3(s * 0.3, -0.1, -0.1), V3(s * 0.75, -0.16, -0.3), V3(s * 0.34, -0.14, -0.3)]).cut(2, .wing, s, at: V3(s * 0.3, -0.1, -0.1))) }; return one(l)
    }()
    /// Three berries on what is left of their twig. Eaten, there is the twig, and three small stars where they sat.
    fileprivate static let berries: Mesh = {
        var l = [thorn(V3(-0.9, 0.06, -0.3), V3(0.1, 0.34, 0), 0.07, end: 0.05, 5).cut(1), thorn(V3(0.1, 0.34, 0), V3(0.75, 0.2, 0.3), 0.05, end: 0.04, 5).cut(1), leaf([V3(-0.45, 0.2, -0.15), V3(-0.55, 0.42, -0.62), V3(-0.2, 0.45, -1.0), V3(-0.08, 0.34, -0.5)]).cut(2), leaf([V3(0.1, 0.34, 0), V3(0.35, 0.5, -0.4), V3(0.8, 0.44, -0.55), V3(0.55, 0.36, -0.15)]).cut(2)]
        for (i, p) in [V3(-0.25, 0.33, 0.35), V3(0.36, 0.36, 0.42), V3(0.85, 0.32, 0.02)].enumerated() { let k = Double(i) * 0.3, top = p + V3(0, 0.3, 0); l.append(egg(p, V3(repeating: 0.36)).cut(0, .eaten, k, at: top, soft: true)); for j in 0..<5 { let a = Double(j) * 1.257; l.append(leaf([top, top + V3(sin(a - 0.3) * 0.1, 0.02, cos(a - 0.3) * 0.1), top + V3(sin(a) * 0.24, 0.05, cos(a) * 0.24), top + V3(sin(a + 0.3) * 0.1, 0.02, cos(a + 0.3) * 0.1)]).cut(2)) } }; return one(l)
    }()
    fileprivate static let grassNest: Mesh = nest(64, high: 0.36, loose: 0.5, seed: 3) { i, r in let l = r.next(0.7, 1.15), u = r.next(0.05, 0.22); return one([leaf([V3(-l / 2, -0.02, 0.03), V3(0, u, 0.05), V3(0, u - 0.07, 0.05)]), leaf([V3(l / 2, r.next(-0.05, 0.2), 0.1), V3(0, u, 0.05), V3(0, u - 0.07, 0.05)]), leaf([V3(-l / 2, -0.02, 0.03), V3(0, u, 0.05), V3(0, u, -0.05)])]).cut(i % 3 == 0 ? 2 : i % 2) }
    /// A blade that a gust has torn off.
    fileprivate static let blade: Mesh = leaf([V3(-1, 0, 0), V3(-0.2, 0.06, 0.1), V3(1, -0.1, 0.3), V3(0, -0.05, -0.08)]).cut(0)
}
