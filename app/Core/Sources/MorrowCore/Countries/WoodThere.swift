// What comes to Giant wood: last year's leaf that swims, a beak with a bird behind it, nuts, and a nest of leaves.
import Foundation

extension Dwelling {
    static let wood = Dwelling(id: "wood", guests: [
        Guest(kind: "ThingKind_Minnow", idea: "last year's leaf, and it swims against the stream", living: .swims, mesh: .leafFish, size: 0.24, tones: [("#f2a04a", "#8f4b52"), ("#ffd98a", "#b87862"), ("#c85a3e", "#5f2f48")], high: 0.02),
        Guest(kind: "ThingKind_Bird", idea: "a beak for nuts, and a bird to go with it", living: .hops, mesh: .nutcracker, size: 0.273, tones: [("#4fa6ac", "#2f7488"), ("#ffbf4a", "#d08a46"), ("#ffe9b4", "#a9c6a0")]),
        Guest(kind: "ThingKind_Seeds", idea: "three nuts from very far above", living: .lies, mesh: .nuts, size: 0.23, tones: [("#d98648", "#713c46"), ("#8a5a48", "#43303f"), ("#ffe9c0", "#b59a8c")]),
        Guest(kind: "ThingKind_Nest", idea: "leaves, the soft side up", living: .built, mesh: .leafNest, size: 0.46, tones: [("#f0a850", "#8f5a54"), ("#9ecb4e", "#1f5f52"), ("#d3dc62", "#4f8a60")]),
    ], pools: ["PlaceKind_Rill": rill, "PlaceKind_StreamBank": rill], beds: ["PlaceKind_FernHall": (-0.6, -3.7, 0.55)], climate: Climate(rain: .drips, snow: .melts))
    private static let rill = Pool(x: -1.7, z: 0.95, r: 0.34, level: 0)
}
extension Mesh {
    private static func vein(_ r: [V3], _ tone: Int, _ j: Joint = .fixed, _ much: Double = 0, at h: V3 = .zero) -> Mesh { leaf(r).cut(tone, j, much, at: h) }
    /// Seen from above it is a leaf. Seen from the side it is annoyed.
    fileprivate static let leafFish: Mesh = {
        let side: [(Double, Double)] = [(0.95, 0), (0.6, 0.24), (0.2, 0.36), (-0.25, 0.3), (-0.6, 0.12)], h = V3(0, 0, -0.1); var l: [Mesh] = []
        for s in [-1.0, 1] { l.append(vein([V3(0, 0.12, 0.2)] + side.map { V3(s * $0.1, 0.0, $0.0) }, s > 0 ? 0 : 2)); l.append(vein([V3(0, 0.12, 0.2), V3(0, 0.02, -0.6), V3(s * 0.12, 0, -0.6)], s > 0 ? 0 : 2)); for k in 0..<3 { let z = 0.55 - Double(k) * 0.32; l.append(vein([V3(0, 0.125, z - 0.02), V3(s * 0.22, 0.085, z + 0.1), V3(s * 0.22, 0.085, z + 0.06)], 1)) }; l += eye(V3(s * 0.15, 0.13, 0.62), 0.075, out: V3(s * 0.7, 0.7, 0.4)) }
        l.append(thorn(V3(0, 0.03, -0.55), V3(0.05, 0.06, -1.15), 0.045, end: 0.03).cut(1, .sway, 0.9, at: h)); l.append(vein([V3(0, 0.1, 0.6), V3(0, 0.15, 0.2), V3(0, 0.05, -0.6), V3(0, 0.02, -0.6)], 1)); return one(l)
    }()
    fileprivate static let nutcracker: Mesh = {
        let j = V3(0, 0.74, 0.16); var l = [egg(V3(0, 0.52, -0.08), V3(0.32, 0.36, 0.36)).cut(0, soft: true), egg(V3(0, 0.44, 0.08), V3(0.24, 0.25, 0.24)).cut(2, soft: true), egg(V3(0, 0.84, 0.06), V3(0.25, 0.22, 0.25)).cut(0, soft: true)]
        l.append(pod([(0.1, 0.1, 0.2, 0.15), (0.45, 0.12, 0.18, 0.17), (0.78, 0.02, 0.09, 0.09), (0.94, -0.12, 0.02, 0.03)], around: 6).set(V3(0, 0.74, 0.1)).cut(1, .nod, -0.45, at: j)); l.append(pod([(0.1, -0.06, 0.17, 0.09), (0.45, -0.08, 0.14, 0.09), (0.74, -0.06, 0.03, 0.03)], around: 6).set(V3(0, 0.74, 0.1)).cut(1, .nod, 0.3, at: j)); l.append(leaf([V3(-0.1, 0.4, -0.38), V3(-0.14, 0.3, -0.85), V3(0.14, 0.3, -0.85), V3(0.1, 0.4, -0.38)]).cut(0))
        for s in [-1.0, 1] { l += eye(V3(s * 0.19, 0.93, 0.17), 0.075, out: V3(s, 0.2, 0.5)); l.append(thorn(V3(s * 0.12, 0.2, -0.04), V3(s * 0.14, 0, 0), 0.035, end: 0.03).cut(1)); l.append(thorn(V3(s * 0.14, 0.02, -0.06), V3(s * 0.17, 0.01, 0.2), 0.04).cut(1)); l.append(leaf([V3(s * 0.3, 0.68, 0.02), V3(s * 0.44, 0.36, -0.44), V3(s * 0.32, 0.3, -0.1)]).cut(2, .wing, s * 1.5, at: V3(s * 0.28, 0.68, 0))) }; return one(l)
    }()
    /// Eaten, there are half shells, each as good as a cup.
    fileprivate static let nuts: Mesh = {
        var l: [Mesh] = []; for (i, (x, z, a)) in [(-0.45, 0, 0.5), (0.35, -0.3, 2.6), (0.25, 0.48, 4.4)].enumerated() {
            let p = V3(x, 0.27, z), o = Double(i) * 0.3, at = V3(x, 0.02, z); func lie(_ m: Mesh) -> Mesh { m.set(p, x: 0.9, y: a) }
            l.append(lie(egg(.zero, V3(0.25, 0.32, 0.25), 9, 7)).cut(0, .eaten, o, at: at, soft: true)); l.append(lie(Mesh.sphere(1, 9, 6).set(V3(0, 0.1, 0), size: V3(0.29, 0.26, 0.29))).top(lie: p, a).cut(1, .eaten, o, at: at)); l.append(lie(thorn(V3(0, 0.33, 0), V3(0.03, 0.5, 0), 0.04, end: 0.03)).cut(1, .eaten, o, at: at))
            for k in 0..<7 { let b = Double(k) * 0.898, c = b + 0.898; func e(_ g: Double, _ r: Double, _ y: Double) -> V3 { V3(x + sin(g) * r, y, z + cos(g) * r) }; l.append(leaf([e(b, 0.1, 0.02), e(c, 0.1, 0.02), e(c, 0.24, 0.17 + 0.03 * sin(c * 3)), e(b, 0.24, 0.17 + 0.03 * sin(b * 3))]).cut(k % 2 == 0 ? 0 : 2, .bared, o, at: at)) }
        }
        return one(l)
    }()
    /// Only its upper part: the cap.
    private func top(lie p: V3, _ a: Double) -> Mesh { let up = (Turn(axis: V3(0, 1, 0), angle: a) * Turn(axis: V3(1, 0, 0), angle: 0.9)).apply(V3(0, 1, 0)); var m = self; m.indices = stride(from: 0, to: indices.count, by: 3).filter { t in (0..<3).allSatisfy { dot(vertices[Int(indices[t + $0])].p - p, up) > 0.06 } }.flatMap { Array(indices[$0..<($0 + 3)]) }; return m }
    fileprivate static let leafNest: Mesh = nest(40, high: 0.32, loose: 0.6, seed: 8) { i, r in let s = r.next(0.34, 0.52); return one([-1.0, 1].map { k in leaf([V3(-s, 0, 0), V3(-s * 0.3, 0.1, k * s * 0.42), V3(s * 0.45, 0.08, k * s * 0.36), V3(s, 0.02, 0), V3(0, -0.03, 0)]) }).cut(i % 3) }
}
