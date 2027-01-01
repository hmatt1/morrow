// What comes to Lantern marsh: petals that have got up, two lamps with somebody in the dark between them, a reed with a beak, seeds, and a raft.
import Foundation

extension Dwelling {
    static let marsh = Dwelling(id: "marsh", guests: [
        Guest(kind: "ThingKind_Butterfly", idea: "three petals that have got up", living: .flies, mesh: .threePetals, size: 0.195, tones: [("#f7f2cc", "#9db79a"), ("#ffcf66", "#ffcf66"), ("#a9ac62", "#557a66")], glows: [1], high: 0.62, spins: true),
        Guest(kind: "ThingKind_Minnow", idea: "two lamps, and somebody in the dark between them", living: .swims, mesh: .twoLamps, size: 0.228, tones: [("#2c5560", "#122c3a"), ("#ffd977", "#ffd977"), ("#4f8078", "#234650")], glows: [1], high: 0.03),
        Guest(kind: "ThingKind_Bird", idea: "a reed, until it hops", living: .hops, mesh: .reedBird, size: 0.325, tones: [("#c9a65a", "#6d5a4c"), ("#7a4a4a", "#3c2638"), ("#f4ecc8", "#a0a88c")]),
        Guest(kind: "ThingKind_Seeds", idea: "each has brought its own umbrella", living: .lies, mesh: .fluff, size: 0.216, tones: [("#7a4a4a", "#3c2638"), ("#fbf4dc", "#a9b79c"), ("#c9a65a", "#6d5a4c")]),
        Guest(kind: "ThingKind_Nest", idea: "a raft that isn't going anywhere", living: .built, mesh: .raft, size: 0.46, tones: [("#b9b46a", "#56704e"), ("#8d8a52", "#3f5c50"), ("#e4e0a0", "#8c9a78")]),
    ], pools: ["PlaceKind_BlackWater": water, "PlaceKind_StreamBank": water], beds: ["PlaceKind_LanternFlowers": (1.25, -1.1, 0.5)], sea: 0, grows: true, climate: Climate(rain: .falls, snow: .lies, white: (["ground": 1, "root": 0.7, "flash": 1, "reed": 0.45], ["ground2": 0.9, "root2": 0.5]), carries: .init(mesh: .plume, size: 0.105, tones: [("flash", "reed")])))
    private static let water = Pool(x: 0.5, z: 0.5, r: 0.75, level: 0)
}
extension Mesh {
    /// Round and round, with a light in the middle: what has come out of one of the flowers isn't always only a light.
    fileprivate static let threePetals: Mesh = {
        var l = [egg(.zero, V3(0.15, 0.17, 0.15)).cut(1, soft: true), thorn(V3(0, -0.1, 0), V3(0.06, -0.6, 0.04), 0.03, end: 0.02).cut(2)]
        for i in 0..<3 { let a = Double(i) * 2.094, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x), h = d * 0.12; l.append(leaf([h, h + d * 0.35 + s * 0.3 + V3(0, 0.06, 0), d * 1.0 + s * 0.3 + V3(0, 0.08, 0), d * 1.35 + V3(0, 0.02, 0), d * 1.0 - s * 0.26 + V3(0, -0.02, 0), h + d * 0.35 - s * 0.22]).cut(0, .open, 0.9, at: h)) }; return one(l)
    }()
    fileprivate static let twoLamps: Mesh = {
        var l: [Mesh] = []; let r: [(z: Double, y: Double, wide: Double, high: Double)] = [(-1.05, 0, 0.05, 0.06), (-0.7, 0, 0.11, 0.13), (-0.2, 0, 0.16, 0.2), (0.35, 0, 0.17, 0.19), (0.75, 0, 0.1, 0.12)]; l.append(pod(Array(r[0...2])).cut(0, .sway, 0.8, at: V3(0, 0, -0.2), soft: true)); l.append(pod(Array(r[2...4])).cut(0, soft: true))
        l.append(egg(V3(0, 0.05, -1.14), V3(0.13, 0.13, 0.13)).cut(1, .sway, 0.8, at: V3(0, 0, -0.2), soft: true)); l.append(thorn(V3(0, 0.12, 0.6), V3(0, 0.42, 1.0), 0.035, end: 0.02).cut(2)); l.append(egg(V3(0, 0.46, 1.07), V3(repeating: 0.15)).cut(1, soft: true))
        l.append(leaf([V3(0, 0.16, 0.1), V3(0, 0.46, -0.2), V3(0, 0.36, -0.5), V3(0, 0.15, -0.35)]).cut(2)); for s in [-1.0, 1] { l.append(leaf([V3(s * 0.15, 0, 0.3), V3(s * 0.55, 0.02, 0.05), V3(s * 0.15, 0, 0.05)]).cut(2, .wing, s, at: V3(s * 0.15, 0, 0.2))); l += eye(V3(s * 0.11, 0.07, 0.62), 0.06, out: V3(s, 0.2, 0.6)) }; return one(l)
    }()
    /// One leg, one beak, and a little between the two.
    fileprivate static let reedBird: Mesh = {
        var l = [thorn(V3(0, 0, 0), V3(0, 0.72, -0.03), 0.045, end: 0.05, 5).cut(1), thorn(V3(0, 0.02, -0.02), V3(0, 0.02, 0.24), 0.04).cut(1), thorn(V3(0, 0.02, 0.02), V3(0.1, 0.02, -0.16), 0.035).cut(1), egg(V3(0, 0.98, -0.02), V3(0.26, 0.33, 0.28)).cut(0, soft: true), egg(V3(0, 0.9, 0.1), V3(0.2, 0.22, 0.2)).cut(2, soft: true), thorn(V3(0, 1.1, 0.16), V3(0, 0.94, 1.0), 0.085, end: 0.01, 4).cut(1, .nod, -0.35, at: V3(0, 1.1, 0.16)), thorn(V3(0, 1.04, 0.18), V3(0, 0.9, 0.85), 0.05, end: 0.01, 4).cut(1)]
        for k in 0..<3 { let x = (Double(k) - 1) * 0.07; l.append(thorn(V3(x, 1.25, -0.06), V3(x * 2.4, 1.62 + 0.1 * Double(k % 2), -0.2), 0.045).cut(0)) }; for s in [-1.0, 1] { l += eye(V3(s * 0.19, 1.1, 0.14), 0.07, out: V3(s, 0.1, 0.6)); l.append(leaf([V3(s * 0.22, 1.1, 0.02), V3(s * 0.34, 0.82, -0.28), V3(s * 0.22, 0.78, -0.1)]).cut(1, .wing, s * 1.4, at: V3(s * 0.2, 1.1, 0))) }; return one(l)
    }()
    private static func tuft(_ at: V3, _ up: V3, _ size: Double, _ order: Double) -> [Mesh] { (0..<6).map { i in let a = Double(i) * 1.047, x = normalize(cross(up, V3(0.3, 0.1, 1))), y = cross(up, x), d = x * cos(a) + y * sin(a), e = x * -sin(a) + y * cos(a); return leaf([at, at + (up * 0.55 + d * 0.75 + e * 0.13) * size, at + (up * 0.75 + d * 0.95) * size, at + (up * 0.55 + d * 0.75 - e * 0.13) * size]).cut(1, .eaten, order, at: at) } }
    /// Seeds of the reeds. Eaten, a few husks lie there.
    fileprivate static let fluff: Mesh = {
        var l: [Mesh] = []; for (i, (x, z, a)) in [(-0.6, 0.1, 0.5), (0.1, -0.45, -0.3), (0.55, 0.3, -0.9), (-0.1, 0.55, 0.9)].enumerated() { let p = V3(x, 0.08, z), up = normalize(V3(sin(a) * 0.6, 1, cos(a * 3) * 0.4)), o = Double(i) * 0.22; l.append(egg(p, V3(0.1, 0.09, 0.17), 7, 5).cut(0, .eaten, o, at: p, soft: true)); l.append(thorn(p, p + up * 0.42, 0.025, end: 0.015).cut(2, .eaten, o, at: p)); l += tuft(p + up * 0.42, up, 0.42, o); l.append(pod([(-0.15, 0, 0.02, 0.01), (0, 0.02, 0.09, 0.04), (0.16, 0, 0.02, 0.01)], around: 5).set(p, y: a * 2).cut(2, .bared, o, at: p)) }; return one(l)
    }()
    fileprivate static let plume: Mesh = one([egg(.zero, V3(0.2, 0.2, 0.3), 6, 4).cut(0)] + tuft(V3(0, 0.2, 0), V3(0, 1, 0), 1, 0).map { var m = $0; for i in m.vertices.indices { m.vertices[i].b = 0; m.vertices[i].r = 0 }; return m })
    fileprivate static let raft: Mesh = nest(40, high: 0.26, loose: 0.16, seed: 21) { i, r in let l = r.next(1.0, 1.5); return thorn(V3(-l / 2, 0, 0), V3(l / 2, r.next(-0.04, 0.1), 0.06), r.next(0.045, 0.07), end: 0.035, 5).cut(i % 5 == 0 ? 2 : i % 2) }
}
