// How small animals and small things are cut from paper: a few plain shapes, each in one of four pairs of tones, and joints at which they move. One shader bends
// all of them (Morrow/Kit/There.metal), so a new animal needs a shape and no shader.
import Foundation

/// How a part moves. Each has a number of its own in `There.Visit.move`, and how much of it a part takes is the part's own.
enum Joint: Double, Sendable {
    case fixed = 0
    /// About the line from tail to nose: wings, and legs that are lifted. The first number.
    case wing
    /// About the upright: tails, and bodies that wind. The second.
    case sway
    /// About the line from side to side: beaks, lids, arms. The third.
    case nod
    /// Outwards from the middle, like a flower. The fourth.
    case open
    /// It gets less: there as long as more is left than its share, and then gone into its hinge. A nest comes together the same way. The first number.
    case eaten
    /// It is seen only once that is gone: stones, husks, an empty stalk.
    case bared
}

extension Mesh {
    /// As a part of somebody: in which pair of tones, and how it moves, how much, and round where. soft: round, and else in planes.
    func cut(_ tone: Int, _ joint: Joint = .fixed, _ much: Double = 0, at hinge: V3 = .zero, soft: Bool = false) -> Mesh {
        var m = Mesh(); m.vertices = indices.map { vertices[Int($0)] }; m.indices = m.vertices.indices.map(UInt32.init)
        if !soft { for t in stride(from: 0, to: m.vertices.count, by: 3) { let a = m.vertices[t].p, n = normalize(cross(m.vertices[t + 1].p - a, m.vertices[t + 2].p - a)); for i in t..<(t + 3) { m.vertices[i].n = n } } }
        for i in m.vertices.indices { m.vertices[i].r = Float(tone); m.vertices[i].g = Float(much); m.vertices[i].b = Float(joint.rawValue); m.vertices[i].r2 = Float(hinge.x); m.vertices[i].g2 = Float(hinge.y); m.vertices[i].b2 = Float(hinge.z) }
        return m
    }
    /// Several in one, whatever corners each of them shares.
    static func one(_ l: [Mesh]) -> Mesh { var m = Mesh(); for q in l { m.vertices += q.indices.map { q.vertices[Int($0)] } }; m.indices = m.vertices.indices.map(UInt32.init); return m }
    /// Somewhere else, larger and turned: first about x, then y, then z. Normals go along.
    func set(_ at: V3 = .zero, size: V3 = .one, x: Double = 0, y: Double = 0, z: Double = 0) -> Mesh {
        let t = Turn(axis: V3(0, 0, 1), angle: z) * Turn(axis: V3(0, 1, 0), angle: y) * Turn(axis: V3(1, 0, 0), angle: x); var m = self
        for i in m.vertices.indices { m.vertices[i].p = t.apply(m.vertices[i].p * size) + at; m.vertices[i].n = normalize(t.apply(m.vertices[i].n / size)) }; return m
    }
    /// A ball, or an egg.
    static func egg(_ at: V3, _ r: V3, _ across: Int = 10, _ down: Int = 7) -> Mesh { Mesh.sphere(1, across, down).set(at, size: r) }
    /// Something long, from its tail to its nose: where each ring lies, how wide it is and how high.
    static func pod(_ rings: [(z: Double, y: Double, wide: Double, high: Double)], around n: Int = 7) -> Mesh {
        var m = Mesh()
        for r in rings { for j in 0..<n { let a = (Double(j) + 0.5) / Double(n) * 2 * .pi, d = V3(sin(a), cos(a), 0); m.vertices.append(Vertex(V3(d.x * r.wide, r.y + d.y * r.high, r.z), normalize(V3(d.x / max(r.wide, 1e-3), d.y / max(r.high, 1e-3), 0)))) } }
        for i in 1..<rings.count { for j in 0..<n { let a = UInt32((i - 1) * n + j), b = UInt32((i - 1) * n + (j + 1) % n), w = UInt32(n); m.indices += [a, b, a + w, b, b + w, a + w] } }
        for (i, out) in [(0, -1.0), (rings.count - 1, 1)] { let r = rings[i], o = UInt32(i * n), c = UInt32(m.vertices.count); m.vertices.append(Vertex(V3(0, r.y, r.z), V3(0, 0, out))); for j in 0..<UInt32(n) { let k = (j + 1) % UInt32(n); m.indices += out < 0 ? [c, o + k, o + j] : [c, o + j, o + k] } }
        return m
    }
    /// A sheet of paper: corners that go round, seen from the first.
    static func leaf(_ round: [V3]) -> Mesh { var m = Mesh(); let n = normalize(cross(round[1] - round[0], round[2] - round[0])); m.vertices = round.map { Vertex($0, n) }; for i in 2..<round.count { m.indices += [0, UInt32(i - 1), UInt32(i)] }; return m }
    /// From one point to another, thick at the first: thorns, legs, beaks, stalks. end: how thick it still is there.
    static func thorn(_ a: V3, _ b: V3, _ thick: Double, end: Double = 0, _ sides: Int = 4) -> Mesh {
        let d = normalize(b - a), u = abs(d.y) < 0.9 ? V3(0, 1, 0) : V3(1, 0, 0), x = normalize(cross(u, d)), y = cross(d, x); var m = Mesh()
        for (c, r) in [(a, thick), (b, max(end, 1e-4))] { for j in 0..<sides { let g = Double(j) / Double(sides) * 2 * .pi, n = x * cos(g) + y * sin(g); m.vertices.append(Vertex(c + n * r, n)) } }
        for j in 0..<sides { let p = UInt32(j), q = UInt32((j + 1) % sides), w = UInt32(sides); m.indices += [p, q, p + w, q, q + w, p + w] }
        if end > 0 { for j in 2..<sides { m.indices += [UInt32(sides), UInt32(sides + j - 1), UInt32(sides + j)] } }
        return m
    }
    /// An eye: ink with one light in it, which is always the third pair of tones and the last one. out: which way it looks.
    static func eye(_ at: V3, _ r: Double, out: V3, _ joint: Joint = .fixed, _ much: Double = 0, hinge: V3 = .zero) -> [Mesh] {
        let d = normalize(out); return [egg(at, V3(repeating: r), 8, 6).cut(3, joint, much, at: hinge, soft: true), egg(at + d * (r * 0.72) + V3(0, r * 0.42, 0), V3(repeating: r * 0.3), 5, 4).cut(4, joint, much, at: hinge, soft: true)]
    }
    /// A nest: strands laid round in a ring, one after the other, and what lies in the middle. strand: one piece, along x and about 1 long, for each number.
    static func nest(_ n: Int, high: Double = 0.34, loose: Double = 0.25, seed: UInt32, _ strand: (Int, inout Chance) -> Mesh) -> Mesh {
        var r = Chance(seed), l: [Mesh] = []
        for i in 0..<n {
            let t = Double(i) / Double(n), a = Double(i) * 2.399 + r.next(-0.2, 0.2), y = high * pow(t, 0.8), far = 0.78 + 0.16 * sin(t * 3) + r.next(-0.5, 0.5) * loose * 0.4, c = V3(sin(a) * far, y + 0.05, cos(a) * far), tilt = r.next(-1, 1) * loose, lean = r.next(-0.3, 0.3)
            var m = strand(i, &r).set(c, y: a + lean, z: tilt); let order = Float(t * 0.85), k = m.vertices.indices; for j in k { m.vertices[j].g = order; m.vertices[j].b = Float(Joint.eaten.rawValue); m.vertices[j].r2 = Float(c.x); m.vertices[j].g2 = 0; m.vertices[j].b2 = Float(c.z) }; l.append(m)
        }
        return one(l)
    }
}
