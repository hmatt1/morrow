// What lies in the hand, as shapes: few planes, two tones, nothing printed on them. Soft is round, hard is cut in planes. wild/pages/things.js of
// the web version. They are about 2 wide, fruit and cheese round
// their middle, and everything else standing on 0. The ball is drawn by its own shader, and isn't here.
import Foundation

extension Mesh {
    /// By the kind a thing has in the ontology, and by the gift for what is none.
    static let gifts: [(String, Mesh)] = [("ThingKind_Apple", apple), ("ThingKind_Cheese", cheese), ("ThingKind_Blanket", blanket), ("ThingKind_Brush", brush), ("Gift_medicine", medicine), ("Gift_broth", broth), ("Gift_dressing", dressing), ("Gift_warmth", hand), ("ThingKind_CardboardBox", cardboard)]

    // How they are put together. Each part is made about 1 wide, as in the web version, and all of it is made larger at the end.

    /// Turned about x, then y, then z as three.js does it, scaled and moved. Colors stay.
    private func set(_ at: V3 = .zero, turn: V3 = .zero, size: V3 = .one) -> Mesh {
        let t = Turn(axis: V3(1, 0, 0), angle: turn.x) * Turn(axis: V3(0, 1, 0), angle: turn.y) * Turn(axis: V3(0, 0, 1), angle: turn.z); var m = self
        for i in m.vertices.indices { m.vertices[i].p = t.apply(m.vertices[i].p * size) + at; m.vertices[i].n = normalize(t.apply(m.vertices[i].n / size)) }; return m
    }
    private func bent(_ f: (V3) -> V3) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].p = f(m.vertices[i].p) }; m.smoothNormals(); return m }
    /// Every triangle looks where its corners look.
    private func outward() -> Mesh {
        var m = self
        for t in stride(from: 0, to: indices.count, by: 3) { let (a, b, c) = (vertices[Int(indices[t])], vertices[Int(indices[t + 1])], vertices[Int(indices[t + 2])]); if dot(cross(b.p - a.p, c.p - a.p), a.n + b.n + c.n) < 0 { m.indices.swapAt(t + 1, t + 2) } }
        return m
    }
    /// Seen from both sides.
    private func both() -> Mesh { var m = self; let n = UInt32(vertices.count); m.vertices += vertices.map { var v = $0; v.n = v.n * -1; return v }; for t in stride(from: 0, to: indices.count, by: 3) { m.indices += [n + indices[t], n + indices[t + 2], n + indices[t + 1]] }; return m }
    /// A line of (how far from the middle, how high) turned round the y axis.
    private static func lathe(_ l: [(Double, Double)], around: Int = 24) -> Mesh {
        var m = Mesh(); let n = l.count, side = (0..<(n - 1)).map { i in normalize(V3(l[i + 1].1 - l[i].1, l[i].0 - l[i + 1].0, 0)) }
        for j in 0...around { let a = Double(j) / Double(around) * .pi * 2; for i in 0..<n { let q = i == 0 ? side[0] : i == n - 1 ? side[n - 2] : normalize(side[i - 1] + side[i]); m.vertices.append(Vertex(V3(l[i].0 * sin(a), l[i].1, l[i].0 * cos(a)), V3(q.x * sin(a), q.y, q.x * cos(a)))) } }
        for j in 0..<around { for i in 0..<(n - 1) { let a = UInt32(j * n + i), b = a + UInt32(n); m.indices += [a, b, a + 1, b, b + 1, a + 1] } }
        return m.outward()
    }
    /// A stick from -l / 2 to l / 2 along y, flat at both ends.
    private static func stick(_ top: Double, _ low: Double, _ l: Double, around: Int = 20) -> Mesh {
        var m = lathe([(low, -l / 2), (top, l / 2)], around: around)
        for (r, y) in [(top, l / 2), (low, -l / 2)] { let o = UInt32(m.vertices.count), n = V3(0, y > 0 ? 1 : -1, 0); m.vertices.append(Vertex(V3(0, y, 0), n)); for j in 0...around { let a = Double(j) / Double(around) * .pi * 2; m.vertices.append(Vertex(V3(r * sin(a), y, r * cos(a)), n)) }; for j in 1...UInt32(around) { m.indices += [o, o + j, o + j + 1] } }
        return m.outward()
    }
    /// A finger: a stick with round ends.
    private static func finger(_ l: Double, _ r: Double) -> Mesh { lathe((0...5).map { i in let a = Double(i) / 10 * .pi; return (r * sin(a), -l / 2 - r * cos(a)) } + (0...5).map { i in let a = Double(i) / 10 * .pi; return (r * cos(a), l / 2 + r * sin(a)) }, around: 12) }
    /// Between two lines from left to right, pushed through from -deep to deep. Its sides are flat.
    private static func slab(_ n: Int, _ from: Double, _ to: Double, deep: Double, low: (Double) -> Double, high: (Double) -> Double, widen: (Double) -> Double = { _ in 1 }) -> Mesh {
        var m = Mesh(); let x = (0...n).map { from + (to - from) * Double($0) / Double(n) }, a = x.map { V3($0 * widen(0), low($0), 0) }, b = x.map { V3($0 * widen(1), high($0), 0) }, z = V3(0, 0, deep)
        func face(_ p: [V3]) { let f = normalize(cross(p[1] - p[0], p[2] - p[0])), i = UInt32(m.vertices.count); m.vertices += p.map { Vertex($0, f) }; m.indices += [i, i + 1, i + 2, i, i + 2, i + 3] }
        for i in 0..<n { face([a[i] + z, a[i + 1] + z, b[i + 1] + z, b[i] + z]); face([a[i + 1] - z, a[i] - z, b[i] - z, b[i + 1] - z]); face([b[i] + z, b[i + 1] + z, b[i + 1] - z, b[i] - z]); face([a[i] - z, a[i + 1] - z, a[i + 1] + z, a[i] + z]) }
        face([a[n] + z, a[n] - z, b[n] - z, b[n] + z]); face([a[0] - z, a[0] + z, b[0] + z, b[0] - z]); return m
    }
    private static func done(_ parts: [Mesh], middle y: Double = 0) -> Mesh { together(parts).set(V3(0, -2 * y, 0), size: V3(2, 2, 2)) }

    private static var apple: Mesh {
        let body = sphere(0.5, 22, 15).bent { p in let r = (p.x * p.x + p.z * p.z).squareRoot(), k = 1 + 0.1 * max(0, p.y); return V3(p.x * k, p.y * 0.9 - 0.2 * exp(-(r / 0.17) * (r / 0.17)) * (p.y > 0 ? 1 : p.y < 0 ? -1 : 0), p.z * k) }
        var leaf = Mesh(); for j in 0...4 { for i in 0...6 { let t = Double(i) / 6, y = 0.5 - Double(j) / 4, w = pow(sin(.pi * min(1, t * 0.92 + 0.08)), 0.9) * 0.36; leaf.vertices.append(Vertex(V3(t - 0.5, 0.16 * sin(t * 2.6) - 0.1 * abs(y), y * w * 2))) } }
        for j in 0..<4 { for i in 0..<6 { let a = UInt32(j * 7 + i), b = a + 7; leaf.indices += [a, b, a + 1, b, b + 1, a + 1] } }; leaf.smoothNormals()
        return done([body.two("#f0406a", "#8c2048", at: V3(0, 0.44, 0)), stick(0.022, 0.034, 0.26, around: 6).two("#7a4a86", "#3a2448").set(V3(0.02, 0.88, 0), turn: V3(0, 0, -0.22)), leaf.both().two("#8dbb48", "#2f6446").set(V3(0.25, 0.92, 0.04), turn: V3(0.35, 0.3, 0.25), size: V3(0.44, 0.5, 0.44))], middle: 0.44)
    }
    private static var cheese: Mesh {
        func hole(_ x: Double, _ y: Double, _ z: Double, _ r: Double) -> Mesh { sphere(r, 12, 8).two("#e2864e", "#b0503c").set(V3(x, y, z), turn: V3(0, 0.3, 0), size: V3(1, 1, 0.25)) }
        return done([block([(-0.56, 0), (0.56, -0.34), (0.56, 0.34)], deep: 0.25).two("#ffd56a", "#e8914a").set(V3(0, 0.25, 0), turn: V3(-.pi / 2, 0, 0)), hole(0.1, 0.3, 0.205, 0.085), hole(0.38, 0.17, 0.285, 0.065), hole(0.36, 0.38, 0.28, 0.045)], middle: 0.25)
    }
    private static var blanket: Mesh {
        var l: [Mesh] = []
        for i in 0..<5 {
            let w = 1.12 - 0.02 * Double(i), q = Double(i), c = i % 2 == 1 ? ("#fff0d0", "#e0a690") : ("#e8385e", "#861c46"), y = 0.06 + q * 0.108, x = 0.016 * sin(q * 2), wave = { (x: Double) in 0.018 * cos(x * 5 + q) }
            l.append(slab(8, -w / 2, w / 2, deep: 0.36, low: { wave($0) - 0.056 }, high: { wave($0) + 0.056 }).two(c.0, c.1, at: V3(x, y, 0))); l.append(stick(0.056, 0.056, 0.74, around: 12).two(c.0, c.1).set(V3((i % 2 == 1 ? 1 : -1) * w * 0.5, y, 0), turn: V3(.pi / 2, 0, 0)))
        }
        return done(l)
    }
    /// A box that somebody has opened at the front as well: three walls, and what was the fourth lies before it. It opens toward z, and is as high as it is wide.
    private static var cardboard: Mesh {
        func sheet(_ a: V3, _ b: V3, _ c: V3, _ d: V3) -> [Mesh] { [leaf([a, b, c, d]).two("#e0a762", "#9a5b42"), leaf([d, c, b, a]).two("#c98c50", "#74423e")] }
        let w = 0.5, h = 0.5, back = V3(0, 0, -w), up = V3(0, h, 0), x = V3(w, 0, 0), z = V3(0, 0, w); var l = sheet(back + x, back - x, back - x + up, back + x + up) + sheet(back - x, z - x, z - x + up, back - x + up) + sheet(z + x, back + x, back + x + up, z + x + up)
        l += sheet(z - x + V3(0, 0.012, 0), back - x + V3(0, 0.012, 0), back + x + V3(0, 0.012, 0), z + x + V3(0, 0.012, 0)) + sheet(z + x + V3(0, 0.02, 0), z - x + V3(0, 0.02, 0), V3(-w * 0.94, 0.035, w * 1.9), V3(w * 0.94, 0.035, w * 1.9))
        for (a, b, o) in [(back + x + up, back - x + up, V3(0, -0.06, -0.24)), (back - x + up, z - x + up, V3(-0.2, 0.1, 0)), (z + x + up, back + x + up, V3(0.22, -0.02, 0))] { let m = (b - a) * 0.05; l += sheet(a, b, b + o - m, a + o + m) }; return done(l)
    }
    private static var brush: Mesh {
        done([sphere(0.5, 22, 15).two("#f7983a", "#a1423c", at: V3(0, 0.42, 0), size: V3(1.05, 0.24, 0.5)), slab(20, -0.42, 0.42, deep: 0.18, low: { -0.15 + 0.03 * sin($0 * 31) }, high: { _ in 0.15 }, widen: { $0 < 0.5 ? 1.07 : 1 }).two("#fff0d0", "#d99a86", at: V3(0, 0.18, 0))])
    }
    private static var medicine: Mesh {
        done([lathe([(0, 0), (0.32, 0), (0.37, 0.06), (0.37, 0.42), (0.28, 0.56), (0.13, 0.64), (0.13, 0.8)], around: 8).two("#46b48c", "#175a57"), stick(0.15, 0.13, 0.2, around: 8).two("#ffd08a", "#b8604a", at: V3(0, 0.88, 0)), lathe([(0.376, -0.1), (0.376, 0.1)], around: 8).two("#fff0d0", "#d9a590", at: V3(0, 0.24, 0))])
    }
    private static var broth: Mesh {
        done([lathe([(0, 0), (0.24, 0), (0.26, 0.05), (0.5, 0.26), (0.58, 0.46), (0.54, 0.47), (0.46, 0.3)]).two("#4aa6c0", "#1d4f70"), disc(r: 0.515, at: V3(0, 0.385, 0), around: 26).outward().two("#ffc766", "#e08a4a"), stick(0.03, 0.045, 0.8, around: 6).two("#fff0d0", "#c98a80").set(V3(0.4, 0.66, -0.05), turn: V3(0, 0, -0.72))])
    }
    private static var dressing: Mesh {
        let lying = V3(0, 0, .pi / 2)
        return done([stick(0.36, 0.36, 0.46, around: 24).two("#fff3da", "#dba292").set(V3(-0.06, 0.36, 0), turn: lying), stick(0.11, 0.11, 0.48, around: 14).two("#d98a86", "#8a4a66").set(V3(-0.055, 0.36, 0), turn: lying),
            slab(10, -0.35, 0.35, deep: 0.23, low: { -0.0175 + 0.03 * sin($0 * 7) }, high: { 0.0175 + 0.03 * sin($0 * 7) }).two("#fff3da", "#dba292").set(V3(-0.06, 0.03, 0.34), turn: V3(0, -.pi / 2, 0))])
    }
    /// One open hand, in a red sleeve.
    private static var hand: Mesh {
        let (a, b) = ("#ffb483", "#c2566a"); func rod(_ x: Double, _ y: Double, _ l: Double, _ r: Double, _ turn: Double, _ z: Double = 0) -> Mesh { finger(l, r).two(a, b).set(V3(x, y, z), turn: V3(-0.16, 0, turn)) }
        return done([sphere(0.5, 22, 15).two(a, b, at: V3(0, 0.46, 0), size: V3(0.66, 0.62, 0.3)), rod(-0.235, 0.82, 0.24, 0.078, 0.2), rod(-0.08, 0.9, 0.3, 0.082, 0.06), rod(0.08, 0.9, 0.28, 0.08, -0.07), rod(0.23, 0.8, 0.2, 0.072, -0.22), rod(-0.36, 0.5, 0.24, 0.088, 0.85, 0.04),
            stick(0.235, 0.3, 0.26).two("#e8385e", "#861c46", at: V3(0, 0.1, 0), size: V3(1, 1, 0.75)), stick(0.26, 0.262, 0.075).two("#fff0d0", "#d99a86", at: V3(0, 0.22, 0), size: V3(1, 1, 0.78))])
    }
}
