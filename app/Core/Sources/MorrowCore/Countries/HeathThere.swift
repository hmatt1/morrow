// What comes to Ember heath: ash that hasn't gone out, somebody who is mostly bubble, berries with a spark in them, and a nest of heather.
import Foundation

extension Dwelling {
    static let heath = Dwelling(id: "heath", guests: [
        Guest(kind: "ThingKind_Butterfly", idea: "ash that hasn't gone out", living: .flies, mesh: .ash, size: 0.195, tones: [("#3a2f48", "#171222"), ("#ff8a3c", "#ff8a3c"), ("#6b5b76", "#2f263e")], glows: [1], high: 0.36),
        Guest(kind: "ThingKind_Minnow", idea: "mostly bubble", living: .swims, mesh: .bubble, size: 0.18, tones: [("#ffe9e0", "#c79aae"), ("#ff8a80", "#a0405c"), ("#fffaf0", "#e0c4cc")], high: 0.06),
        Guest(kind: "ThingKind_Berries", idea: "dark, with a spark in each", living: .lies, mesh: .sparkBerries, size: 0.176, tones: [("#33244a", "#150e24"), ("#ffa24a", "#ffa24a"), ("#9a8a6a", "#4a3c4c")], glows: [1]),
        Guest(kind: "ThingKind_Nest", idea: "heather, and it is warm from below", living: .built, mesh: .heatherNest, size: 0.45, tones: [("#5d5a52", "#2d2a38"), ("#e2375f", "#8a1f4d"), ("#ffb3ac", "#b04a68")]),
    ], pools: ["PlaceKind_SteamPool": bowl, "PlaceKind_StreamBank": bowl], beds: ["PlaceKind_HeatherBank": (-2.75, -1.35, 0.5)], climate: Climate(rain: .steams, snow: .melts, carries: .init(mesh: .flake, size: 0.075, tones: [("slab", "crack")])))
    private static let bowl = Pool(x: Heath.bowl.x, z: Heath.bowl.z, r: 0.26, level: 0.2, bowl: true)
}
extension Mesh {
    /// Four burnt corners of something, and an edge of each that still glows.
    fileprivate static let ash: Mesh = {
        var l = [pod([(-0.4, 0, 0.02, 0.02), (-0.1, 0, 0.08, 0.07), (0.25, 0, 0.07, 0.07), (0.4, 0, 0.02, 0.02)], around: 5).cut(0), egg(V3(0, 0.02, 0.1), V3(0.05, 0.1, 0.05), 6, 4).cut(1)]
        let fore = [V3(0.05, 0, 0.2), V3(0.35, 0.04, 0.75), V3(0.72, 0.02, 0.62), V3(0.8, 0.05, 0.9), V3(1.2, 0, 0.5), V3(0.98, 0, 0.3), V3(1.12, 0.02, 0.06), V3(0.5, 0, 0.02)], hind = [V3(0.05, 0, -0.02), V3(0.7, 0.02, -0.06), V3(0.62, 0, -0.3), V3(0.84, 0.03, -0.5), V3(0.42, 0, -0.66), V3(0.34, 0, -0.45), V3(0.14, 0, -0.5)]
        for s in [-1.0, 1] { for w in [fore, hind] { let m = w.reduce(V3.zero, +) / Double(w.count), h = V3(s * 0.05, 0, 0); func side(_ k: Double, _ y: Double) -> [V3] { w.map { let q = m + ($0 - m) * k; return V3(s * q.x, q.y + y, q.z) } }; l.append(leaf(side(1, 0)).cut(1, .wing, s * 0.9, at: h)); for y in [0.012, -0.012] { l.append(leaf(side(0.84, y)).cut(0, .wing, s * 0.9, at: h)) } } }; return one(l)
    }()
    fileprivate static let bubble: Mesh = {
        var l = [egg(V3(0, 0.05, 0), V3(0.55, 0.5, 0.56), 14, 9).cut(0, soft: true), egg(V3(0, 0.0, 0.5), V3(0.13, 0.12, 0.1), 8, 5).cut(1, soft: true), egg(V3(0, 0.0, 0.57), V3(0.06, 0.055, 0.05), 6, 4).cut(3), leaf([V3(0, 0.05, -0.5), V3(0, 0.3, -0.78), V3(0, 0.05, -0.68), V3(0, -0.2, -0.78)]).cut(1, .sway, 1.3, at: V3(0, 0, -0.5))]
        for s in [-1.0, 1] { l += eye(V3(s * 0.34, 0.27, 0.35), 0.11, out: V3(s * 0.8, 0.4, 0.8)); l.append(leaf([V3(s * 0.52, 0, 0.05), V3(s * 0.86, 0.12, -0.08), V3(s * 0.84, -0.08, -0.1)]).cut(1, .wing, s * 1.6, at: V3(s * 0.52, 0, 0))) }; for (x, y, z, r) in [(0.1, 0.66, -0.1, 0.1), (-0.12, 0.84, 0.05, 0.07), (0.05, 1.0, 0.0, 0.045)] { l.append(egg(V3(x, y, z), V3(repeating: r), 7, 5).cut(2, soft: true)) }; return one(l)
    }()
    /// Eaten, there is a grey stalk. The spark goes along.
    fileprivate static let sparkBerries: Mesh = {
        var l = [thorn(V3(-0.8, 0.05, 0.1), V3(0, 0.42, 0), 0.05, end: 0.04, 5).cut(2), thorn(V3(0, 0.42, 0), V3(0.7, 0.3, -0.2), 0.04, end: 0.03, 5).cut(2)]
        for (i, p) in [V3(-0.35, 0.28, 0.36), V3(0.2, 0.3, 0.4), V3(0.1, 0.34, -0.34), V3(0.68, 0.28, 0.08)].enumerated() { let o = Double(i) * 0.22, top = p + V3(0, 0.24, 0); l.append(egg(p, V3(0.28, 0.27, 0.28)).cut(0, .eaten, o, at: top, soft: true)); l.append(egg(p + V3(0.1, 0.1, 0.19), V3(0.09, 0.12, 0.08), 7, 5).cut(1, .eaten, o, at: top)); l.append(thorn(top, V3(mix(p.x, 0, 0.45), 0.44, mix(p.z, 0, 0.5)), 0.03, end: 0.03).cut(2)) }; return one(l)
    }()
    fileprivate static let flake: Mesh = leaf([V3(-1, 0, 0.1), V3(-0.3, 0.1, 0.6), V3(0.7, 0, 0.5), V3(0.9, 0.05, -0.4), V3(-0.2, 0, -0.6)]).cut(0)
    fileprivate static let heatherNest: Mesh = nest(38, high: 0.3, loose: 0.4, seed: 17) { i, r in
        let l = r.next(0.8, 1.2); return one([thorn(V3(-l / 2, 0, 0), V3(l / 2, 0.06, 0), 0.03, end: 0.015).cut(0)] + (0..<6).map { k in let x = (Double(k) / 12 + 0.04) * l, s = k % 2 == 0 ? 1.0 : -1; return leaf([V3(x, 0.04, 0), V3(x + 0.03, 0.15, s * 0.07), V3(x + 0.1, 0.13, s * 0.09), V3(x + 0.09, 0.03, s * 0.02)]).cut(i % 3 == 0 ? 2 : 1) })
    }
}
