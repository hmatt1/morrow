// What comes to Snow country: a face in the ice hole, a snowball with a beak, what the firs let go of, and a nest in the snow. Its weather is its own (Snow.swift).
import Foundation

extension Dwelling {
    static let snow = Dwelling(id: "snow", guests: [
        Guest(kind: "ThingKind_Minnow", idea: "a face that comes up to see whether it is still winter", living: .swims, mesh: .face, size: 0.228, tones: [("#bfe6ee", "#5a8cc4"), ("#fff6ea", "#a9c4ea"), ("#ff9c86", "#b0608c")], high: 0.02),
        Guest(kind: "ThingKind_Bird", idea: "a snowball with a beak", living: .hops, mesh: .snowball, size: 0.26, tones: [("#fffaf2", "#a4c0ee"), ("#f09a3e", "#a8505e"), ("#d6e6fa", "#86a6de")]),
        Guest(kind: "ThingKind_Seeds", idea: "they came down turning, and are still a little dizzy", living: .lies, mesh: .firSeeds, size: 0.216, tones: [("#a8604e", "#5c3352"), ("#e8b878", "#a0687c"), ("#8a5064", "#48305a")]),
        Guest(kind: "ThingKind_Nest", idea: "fir twigs, with the cold left outside", living: .built, mesh: .firNest, size: 0.45, tones: [("#2f7a78", "#1c4468"), ("#3f9080", "#225672"), ("#fffaf2", "#a4c0ee")]),
    ], pools: ["PlaceKind_IceHole": hole, "PlaceKind_StreamBank": hole], beds: ["PlaceKind_Firs": (-1.6, -3.4, 0.5)], climate: Climate(rain: .own, snow: .never))
    private static let hole = Pool(x: 2.5, z: 1.0, r: 0.2, level: -0.235)
}
extension Mesh {
    /// Round, and it looks up.
    fileprivate static let face: Mesh = {
        var l = [egg(V3(0, -0.12, 0), V3(0.74, 0.34, 0.7), 14, 8).cut(0, soft: true), egg(V3(0, 0.0, -0.06), V3(0.56, 0.27, 0.48), 12, 7).cut(1, soft: true), pod([(-0.14, 0, 0.03, 0.03), (0, -0.01, 0.06, 0.05), (0.14, 0, 0.03, 0.03)], around: 6).set(V3(0, 0.2, -0.28), y: .pi / 2).cut(3, soft: true)]
        for s in [-1.0, 1] { l += eye(V3(s * 0.26, 0.22, 0.08), 0.13, out: V3(s * 0.1, 1, 0.1)); l.append(egg(V3(s * 0.4, 0.14, -0.16), V3(0.1, 0.05, 0.08), 8, 5).cut(2, soft: true)); l.append(leaf([V3(s * 0.62, -0.05, 0.1), V3(s * 1.05, 0.1, 0.22), V3(s * 1.1, 0.12, -0.08), V3(s * 0.66, -0.05, -0.16)]).cut(0, .wing, s * 1.2, at: V3(s * 0.62, -0.05, 0))) }; return one(l)
    }()
    /// One takes it for the snow until the snow hops.
    fileprivate static let snowball: Mesh = {
        var l = [egg(V3(0, 0.5, 0), V3(0.5, 0.47, 0.5), 14, 9).cut(0, soft: true), thorn(V3(0, 0.56, 0.44), V3(0, 0.5, 0.74), 0.085, end: 0.005, 4).cut(1, .nod, -0.25, at: V3(0, 0.56, 0.44)), leaf([V3(-0.1, 0.42, -0.44), V3(-0.13, 0.66, -0.82), V3(0.13, 0.66, -0.82), V3(0.1, 0.42, -0.44)]).cut(2), egg(V3(0.05, 0.99, 0.04), V3(0.16, 0.07, 0.14), 7, 4).cut(0, soft: true)]
        for s in [-1.0, 1] { l += eye(V3(s * 0.2, 0.66, 0.4), 0.065, out: V3(s * 0.4, 0.1, 1)); l.append(thorn(V3(s * 0.15, 0.1, 0), V3(s * 0.17, 0, 0.08), 0.04, end: 0.03).cut(1)); l.append(thorn(V3(s * 0.17, 0.02, 0), V3(s * 0.2, 0.01, 0.28), 0.045).cut(1)); l.append(leaf([V3(s * 0.46, 0.66, 0.08), V3(s * 0.62, 0.34, -0.3), V3(s * 0.5, 0.3, 0)]).cut(2, .wing, s * 1.5, at: V3(s * 0.44, 0.66, 0))) }; return one(l)
    }()
    /// A seed and one wing each. Eaten, the wings are left, which are no good to anybody now.
    fileprivate static let firSeeds: Mesh = {
        var l: [Mesh] = []; for (i, (x, z, a)) in [(-0.5, -0.1, 0.4), (0.35, -0.4, 2.3), (0.45, 0.4, 4.1), (-0.3, 0.55, 5.4)].enumerated() { let p = V3(x, 0.07, z), d = V3(sin(a), 0.1, cos(a)), s = V3(cos(a), 0, -sin(a)); l.append(egg(p, V3(0.12, 0.09, 0.12), 7, 5).cut(0, .eaten, Double(i) * 0.22, at: p, soft: true)); l.append(leaf([p, p + d * 0.3 + s * 0.2, p + d * 0.72 + s * 0.22, p + d * 0.9 + s * 0.02, p + d * 0.5 - s * 0.1]).cut(1)); l.append(thorn(p, p + d * 0.84, 0.025).cut(2)) }; return one(l)
    }()
    fileprivate static let firNest: Mesh = nest(34, high: 0.3, loose: 0.3, seed: 5) { i, r in
        if i % 6 == 5 { return egg(V3(0, 0.08, 0), V3(0.2, 0.09, 0.14), 7, 4).cut(2) }; let l = r.next(0.8, 1.2); return one([thorn(V3(-l / 2, 0, 0), V3(l / 2, 0.05, 0), 0.03, end: 0.015)] + (0..<7).flatMap { k -> [Mesh] in let x = (Double(k) / 7 - 0.5) * l, h = 0.2 * (1 - Double(k) / 9); return [-1.0, 1].map { s in leaf([V3(x, 0.01, 0), V3(x + 0.05, 0.02, 0), V3(x + 0.16, 0.05 + s * 0.04, s * h)]) } }).cut(i % 2)
    }
}
