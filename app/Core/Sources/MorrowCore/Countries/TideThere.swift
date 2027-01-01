// What comes to the Tidelands: somebody who is mostly claw, somebody who stands in the pools and looks out, mussels, and a nest of what the sea brought.
import Foundation

extension Dwelling {
    static let tide = Dwelling(id: "tide", guests: [
        Guest(kind: "ThingKind_Crab", idea: "one claw, and somebody to carry it", living: .runs, mesh: .oneClaw, size: 0.176, tones: [("#3f6f8c", "#22355c"), ("#ff8a5c", "#a83f63"), ("#ffe9c9", "#b58ea6")]),
        Guest(kind: "ThingKind_Minnow", idea: "stands upright in the water, and looks out", living: .swims, mesh: .upright, size: 0.288, tones: [("#f0a24a", "#a04b55"), ("#ffe6ba", "#c78b86"), ("#2f8a8c", "#1a4a62")], high: 0.05),
        Guest(kind: "ThingKind_Mussels", idea: "three that haven't shut quite", living: .lies, mesh: .mussels, size: 0.176, tones: [("#4a5f9c", "#1f2850"), ("#f3ead8", "#a59cb8"), ("#ff9a4f", "#b34c4a")], falls: false),
        Guest(kind: "ThingKind_Nest", idea: "weed, and one shell that is for show", living: .built, mesh: .weedNest, size: 0.44, tones: [("#3f7a6a", "#23485a"), ("#dc9f38", "#96504c"), ("#eadfc6", "#9d93ae")]),
    ], pools: ["PlaceKind_TidePools": pool, "PlaceKind_StreamBank": pool], beds: ["PlaceKind_TidePools": (0.35, -2.75, 0.4)], climate: Climate(rain: .falls, snow: .melts))
    private static let pool = Pool(x: 1.62, z: -1.62, r: 0.42, level: 0.02)
}
extension Mesh {
    /// Its claw is larger than it is, and it waves with it.
    fileprivate static let oneClaw: Mesh = {
        var l = [dome_(V3(0.78, 0.5, 0.6), 0.42).cut(0), egg(V3(0, 0.36, 0.1), V3(0.62, 0.2, 0.5), 8, 5).cut(2)]
        for s in [-1.0, 1] {
            l.append(thorn(V3(s * 0.2, 0.75, 0.36), V3(s * 0.26, 1.18, 0.46), 0.05, end: 0.05).cut(0)); l += eye(V3(s * 0.27, 1.24, 0.47), 0.12, out: V3(s * 0.3, 0, 1))
            for i in 0..<3 { let z = Double(i) * 0.36 - 0.4, a = V3(s * 0.6, 0.45, z), b = V3(s * 1.15, 0.72, z * 1.35), c = V3(s * 1.42, 0, z * 1.6), k = (i % 2 == 0 ? 1.0 : -1) * 0.5; l.append(thorn(a, b, 0.1, end: 0.07).cut(0, .wing, k, at: a)); l.append(thorn(b, c, 0.07).cut(0, .wing, k, at: a)) }
        }
        let at = V3(0.75, 0.55, 0.5); l.append(thorn(at, V3(1.05, 0.85, 0.75), 0.13, end: 0.16, 5).cut(1, .nod, -1, at: at)); l.append(pod([(0, 0, 0.16, 0.2), (0.35, 0.05, 0.3, 0.44), (0.8, 0.14, 0.24, 0.34), (1.3, 0.42, 0.04, 0.06)], around: 6).set(V3(1.08, 0.95, 0.72), x: -0.9).cut(1, .nod, -1, at: at)); l.append(pod([(0.3, -0.1, 0.16, 0.12), (0.8, -0.28, 0.13, 0.1), (1.15, -0.12, 0.03, 0.03)], around: 5).set(V3(1.08, 0.95, 0.72), x: -0.9).cut(2, .nod, -1.35, at: at))
        l.append(pod([(0, 0, 0.07, 0.09), (0.25, 0, 0.1, 0.12), (0.45, 0.05, 0.02, 0.02)], around: 5).set(V3(-0.62, 0.42, 0.5), y: 0.3).cut(1)); return one(l)
    }()
    /// The upper part of a ball, in planes, with its floor at y.
    private static func dome_(_ r: V3, _ y: Double) -> Mesh { Mesh.sphere(1, 9, 6).moving { V3($0.x * r.x, max($0.y, -0.35) * r.y + y, $0.z * r.z) } }
    private func moving(_ f: (V3) -> V3) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].p = f(m.vertices[i].p) }; return m }
    /// Only its head is over the water.
    fileprivate static let upright: Mesh = {
        var l = [pod([(-1, 0, 0.03, 0.03), (-0.6, 0, 0.14, 0.13), (-0.1, 0.03, 0.2, 0.19), (0.2, 0.05, 0.17, 0.16), (0.42, 0.08, 0.1, 0.1)], around: 9).set(x: -1.35).cut(0, soft: true), egg(V3(0, 0.48, 0.06), V3(0.25, 0.2, 0.26)).cut(0, soft: true), pod([(0, 0, 0.1, 0.07), (0.26, -0.03, 0.05, 0.04), (0.38, -0.02, 0.07, 0.06)]).set(V3(0, 0.42, 0.24)).cut(1, soft: true)]
        for s in [-1.0, 1] { l += eye(V3(s * 0.2, 0.55, 0.16), 0.1, out: V3(s * 0.8, 0.2, 0.8)); l.append(leaf([V3(s * 0.17, 0.12, 0.05), V3(s * 0.62, 0.34, -0.05), V3(s * 0.7, 0.08, -0.06), V3(s * 0.5, -0.1, 0)]).cut(2, .wing, s * 1.3, at: V3(s * 0.17, 0.1, 0))) }
        for i in 0..<4 { let k = Double(i), y = 0.66 - k * 0.19; l.append(leaf([V3(0, y, -0.06 - k * 0.03), V3(0, y + 0.18, -0.34 - k * 0.02), V3(0, y - 0.13, -0.16 - k * 0.02)]).cut(2, .sway, 0.5, at: V3(0, 0, -0.1))) }; return one(l)
    }()
    /// Blue outside and light inside. Eaten, they stand open and are empty.
    fileprivate static let mussels: Mesh = {
        var l: [Mesh] = []
        for (i, (x, z, turn, lean)) in [(-0.45, 0.1, 0.5, 0.3), (0.35, -0.2, -0.7, -0.25), (0.25, 0.62, 2.2, 0.35)].enumerated() {
            func half(_ up: Double) -> Mesh { var m = pod([(-0.55, 0, 0.02, 0.01), (-0.3, 0.02, 0.17, 0.11), (0.05, 0.04, 0.29, 0.17), (0.35, 0.03, 0.25, 0.13), (0.56, 0, 0.06, 0.03)], around: 8); for i in m.vertices.indices { m.vertices[i].p.y = max(0, m.vertices[i].p.y) * up }; return m }
            func put(_ m: Mesh, _ tone: Int, _ much: Double) -> Mesh { let at = V3(x, 0.24, z), t = Turn(axis: V3(0, 1, 0), angle: turn) * Turn(axis: V3(0, 0, 1), angle: lean); return m.set(at, y: turn, z: lean).cut(tone, .nod, much, at: at + t.apply(V3(0, 0, -0.5)), soft: tone == 0) }
            l.append(put(half(1.5).set(V3(0, 0.05, 0), x: -0.16), 0, -0.9)); l.append(put(half(-1.2), 0, 0)); let floor = leaf((0..<8).map { k in let a = Double(k) / 8 * 2 * .pi; return V3(sin(a) * 0.23, 0.01, cos(a) * 0.42 + 0.03) }); l.append(put(floor, 1, 0)); l.append(egg(V3(x, 0.27, z), V3(0.17, 0.09, 0.2), 8, 5).cut(2, .eaten, Double(i) * 0.3, at: V3(x, 0.2, z), soft: true))
        }
        return one(l)
    }()
    fileprivate static let weedNest: Mesh = { var l = [nest(44, high: 0.34, loose: 0.35, seed: 9) { i, r in let w = r.next(0.05, 0.1), l = r.next(0.8, 1.3); return one((0..<4).map { k in let x0 = (Double(k) / 4 - 0.5) * l, x1 = x0 + l / 4, a = 0.07 * sin(Double(k) * 2 + Double(i)), b = 0.07 * sin(Double(k + 1) * 2 + Double(i)); return leaf([V3(x0, a - w, 0.04), V3(x1, b - w, 0.04), V3(x1, b + w, 0), V3(x0, a + w, 0)]) }).cut(i % 4 == 0 ? 1 : 0) }]
        for (a, s) in [(0.7, 0.3), (3.4, 0.2), (4.6, 0.24)] { let p = V3(sin(a) * 0.88, 0.36, cos(a) * 0.88); for k in 0..<5 { let b = (Double(k) - 2) * 0.34, c = b + 0.34; l.append(leaf([p, p + V3(sin(b) * s, cos(b) * s, 0.05), p + V3(sin((b + c) / 2) * s * 1.12, cos((b + c) / 2) * s * 1.12, 0.09), p + V3(sin(c) * s, cos(c) * s, 0.05)]).cut(2, .eaten, 0.8, at: p)) } }; return one(l) }()
}
