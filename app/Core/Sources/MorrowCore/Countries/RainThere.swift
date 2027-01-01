// What comes to the Rain terraces: a fish that has found its feet, and a nest of one leaf. Its rain is its own (Rain.swift).
import Foundation

extension Dwelling {
    static let rain = Dwelling(id: "rain", guests: [
        Guest(kind: "ThingKind_Minnow", idea: "has found its feet, and stands on them", living: .swims, mesh: .onFeet, size: 0.228, tones: [("#6f86d0", "#383f8c"), ("#ffd2c0", "#b0789c"), ("#ff7f92", "#9c3f78")], high: 0.06),
        Guest(kind: "ThingKind_Nest", idea: "one leaf, folded until it gave in", living: .built, mesh: .foldedNest, size: 0.46, tones: [("#3fa564", "#155a62"), ("#b6dc62", "#3c9468"), ("#a9d873", "#2f8273")]),
    ], pools: ["PlaceKind_Terraces": step, "PlaceKind_Paddies": step, "PlaceKind_StreamBank": step], beds: ["PlaceKind_Paddies": (0.75, -0.55, 0.4)], sea: 0, climate: Climate(rain: .own, snow: .never))
    private static let step = Pool(x: 1.35, z: 0.6, r: 0.4, level: 0)
}
extension Mesh {
    fileprivate static let onFeet: Mesh = {
        var l = [pod([(-0.9, -0.05, 0.04, 0.06), (-0.5, 0, 0.13, 0.15), (0, 0.06, 0.21, 0.21), (0.4, 0.13, 0.24, 0.2), (0.68, 0.13, 0.16, 0.12)], around: 9).cut(0, soft: true), egg(V3(0, 0.05, 0.36), V3(0.19, 0.13, 0.28), 9, 6).cut(1, soft: true), leaf([V3(0, 0.0, -0.8), V3(0, 0.3, -1.15), V3(0, 0, -1.3), V3(0, -0.16, -1.08)]).cut(2, .sway, 1, at: V3(0, 0, -0.5)), leaf([V3(0, 0.25, 0.1), V3(0, 0.7, -0.1), V3(0, 0.56, -0.36), V3(0, 0.15, -0.4)]).cut(2, .sway, 0.15)]
        for s in [-1.0, 1] { l.append(egg(V3(s * 0.11, 0.36, 0.5), V3(0.1, 0.1, 0.1), 8, 6).cut(0, soft: true)); l += eye(V3(s * 0.13, 0.41, 0.54), 0.08, out: V3(s * 0.5, 0.4, 0.9)); let a = V3(s * 0.2, 0.08, 0.2); l.append(thorn(a, V3(s * 0.42, -0.02, 0.34), 0.06, end: 0.05, 5).cut(1, .nod, s * 0.9, at: a)); l.append(leaf([V3(s * 0.4, 0, 0.3), V3(s * 0.62, -0.1, 0.5), V3(s * 0.5, -0.12, 0.62), V3(s * 0.34, -0.1, 0.52)]).cut(1, .nod, s * 0.9, at: a)) }; return one(l)
    }()
    fileprivate static let foldedNest: Mesh = {
        var l: [Mesh] = []; for i in 0..<14 { let a = Double(i) / 14 * 2 * .pi, b = a + 2 * .pi / 14, o = Double(i) * 0.055; func e(_ g: Double, _ r: Double, _ y: Double) -> V3 { V3(sin(g) * r, y, cos(g) * r) }; let m = (a + b) / 2, h = e(a, 0.4, 0); l.append(leaf([e(a, 0.42, 0.03), e(b, 0.42, 0.03), e(b, 0.86, 0.1), e(a, 0.86, 0.1)]).cut(1, .eaten, o, at: h)); l.append(leaf([e(a, 0.86, 0.1), e(b, 0.86, 0.1), e(b, 1.0, 0.42), e(m, 1.06 + 0.1 * sin(a * 3), 0.6 + 0.08 * sin(a * 2)), e(a, 1.0, 0.42)]).cut(i % 2 == 0 ? 0 : 2, .eaten, o, at: h)) }
        for i in 0..<9 { let a = Double(i) / 9 * 2 * .pi; l.append(leaf([V3(0, 0.02, 0), V3(sin(a) * 0.45, 0.04, cos(a) * 0.45), V3(sin(a + 0.7) * 0.45, 0.04, cos(a + 0.7) * 0.45)]).cut(1, .eaten, 0, at: .zero)) }; return one(l)
    }()
}
