// Shapes that stand on the ground, as plain lists of numbers: wild/kit/ground.js, and the few shapes it takes from three.js.
import Foundation

/// As the shaders read it: 12 floats in a row (`Corner` in Look.h).
public struct Vertex: Sendable {
    public var x, y, z, nx, ny, nz: Float
    /// The color in the light and out of it. White where the country colors the surface.
    public var r: Float = 1, g: Float = 1, b: Float = 1, r2: Float = 1, g2: Float = 1, b2: Float = 1
    init(_ p: V3, _ n: V3 = .zero) { x = Float(p.x); y = Float(p.y); z = Float(p.z); nx = Float(n.x); ny = Float(n.y); nz = Float(n.z) }
    var p: V3 { get { V3(Double(x), Double(y), Double(z)) } set { x = Float(newValue.x); y = Float(newValue.y); z = Float(newValue.z) } }
    var n: V3 { get { V3(Double(nx), Double(ny), Double(nz)) } set { nx = Float(newValue.x); ny = Float(newValue.y); nz = Float(newValue.z) } }
}

/// '#7fcfcb' as light: what is mixed and multiplied everywhere. Only the last step of a shader turns it into what a screen wants.
func light(_ hex: String) -> V3 {
    let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
    func c(_ s: UInt32) -> Double { let x = Double((v >> s) & 255) / 255; return x < 0.04045 ? x * 0.0773993808 : pow(x * 0.9478672986 + 0.0521327014, 2.4) }
    return V3(c(16), c(8), c(0))
}

public struct Mesh: Sendable {
    public internal(set) var vertices: [Vertex] = [], indices: [UInt32] = []

    static func sphere(_ r: Double, _ across: Int, _ down: Int) -> Mesh {
        var m = Mesh()
        for j in 0...down { for i in 0...across {
            let phi = Double(i) / Double(across) * .pi * 2, theta = Double(j) / Double(down) * .pi
            let n = V3(-cos(phi) * sin(theta), cos(theta), sin(phi) * sin(theta)); m.vertices.append(Vertex(n * r, n))
        } }
        let w = across + 1
        for j in 0..<down { for i in 0..<across {
            let a = UInt32(j * w + i + 1), b = UInt32(j * w + i), c = UInt32((j + 1) * w + i), d = UInt32((j + 1) * w + i + 1)
            if j != 0 { m.indices += [a, b, d] }
            if j != down - 1 { m.indices += [b, c, d] }
        } }
        return m
    }
    /// Normals from the triangles that meet at each vertex.
    mutating func smoothNormals() {
        var n = [V3](repeating: .zero, count: vertices.count)
        for t in stride(from: 0, to: indices.count, by: 3) {
            let (a, b, c) = (Int(indices[t]), Int(indices[t + 1]), Int(indices[t + 2])), f = cross(vertices[c].p - vertices[b].p, vertices[a].p - vertices[b].p)
            n[a] += f; n[b] += f; n[c] += f
        }
        for i in vertices.indices { vertices[i].n = normalize(n[i]) }
    }
    /// A stone cut by weather: smooth above, broken at one side.
    static func stone(_ rx: Double, _ ry: Double, _ rz: Double, _ seed: Double, cut: Double = 0.72, rough: Double = 0.4) -> Mesh {
        var m = sphere(1, 20, 13)
        for i in m.vertices.indices {
            let p = m.vertices[i].p, n = 1 + rough * hills(p.x * 1.1 + seed + p.y, p.z * 1.1 - seed, 2)
            m.vertices[i].p = V3(min(p.x * n, cut + 0.1 * p.y) * rx, max(p.y * n, -0.5) * ry, p.z * n * rz)
        }
        m.smoothNormals(); return m
    }
    /// A trunk, a root, a stalk: along points, from one thickness to another.
    static func limb(_ points: [V3], _ r0: Double, _ r1: Double, n: Int, around: Int = 8, knots: Double = 0.12) -> Mesh {
        let curve = Curve(points), frames = curve.frames(n); var m = Mesh()
        for i in 0...n {
            let t = Double(i) / Double(n), o = curve.at(t), r = mix(r0, r1, pow(t, 0.8)) * (1 + knots * sin(Double(i) * 1.7))
            for j in 0...around { let v = Double(j) / Double(around) * .pi * 2; m.vertices.append(Vertex(o + normalize(frames[i].0 * -cos(v) + frames[i].1 * sin(v)) * r)) }
        }
        let w = around + 1
        for j in 1...n { for i in 1...around {
            let a = UInt32(w * (j - 1) + i - 1), b = UInt32(w * j + i - 1), c = UInt32(w * j + i), d = UInt32(w * (j - 1) + i)
            m.indices += [a, b, d, b, c, d]
        } }
        m.smoothNormals(); return m
    }
    /// Somewhere, turned about z, y or x, in two colors, and every corner by itself, so that parts can be put into one list.
    func two(_ lit: String, _ dim: String, at: V3 = .zero, turnX: Double = 0, turnY: Double = 0, turnZ: Double = 0, size: V3 = .one) -> Mesh {
        let a = light(lit), b = light(dim), turn = Turn(axis: V3(1, 0, 0), angle: turnX) * Turn(axis: V3(0, 1, 0), angle: turnY) * Turn(axis: V3(0, 0, 1), angle: turnZ); var m = Mesh()
        m.vertices = indices.map { i in
            var v = vertices[Int(i)]
            v.p = turn.apply(v.p * size) + at; v.n = normalize(turn.apply(v.n / size))
            v.r = Float(a.x); v.g = Float(a.y); v.b = Float(a.z); v.r2 = Float(b.x); v.g2 = Float(b.y); v.b2 = Float(b.z)
            return v
        }
        return m
    }
    static func together(_ parts: [Mesh]) -> Mesh { var m = Mesh(); m.vertices = parts.flatMap(\.vertices); m.indices = m.vertices.indices.map(UInt32.init); return m }
    /// What lies too far off to go there: a line of hills round everything, cut from paper.
    static func ridge(r: Double, center: (Double, Double), foot: Double = -12, steps: Int = 200, lean: Double = 0.4, height: (Double, Double, Double) -> Double) -> Mesh {
        var m = Mesh()
        for i in 0...steps {
            let t = Double(i) / Double(steps), a = t * 6.2832, x = sin(a), z = cos(a), n = V3(-x * lean, 0.9, -z * lean)
            m.vertices.append(Vertex(V3(center.0 + x * r, height(t, x, z), center.1 + z * r), n))
            m.vertices.append(Vertex(V3(center.0 + x * r * 0.94, foot, center.1 + z * r * 0.94), n))
            if i > 0 { let q = UInt32(i * 2); m.indices += [q - 2, q - 1, q, q - 1, q + 1, q] }
        }
        return m
    }
    /// Flat sides and sharp edges: a shape of corners (x, y) pushed through from -deep to deep along z.
    static func block(_ shape: [(Double, Double)], deep: Double) -> Mesh {
        var m = Mesh(); let n = shape.count
        func side(_ p: [V3]) { let f = normalize(cross(p[1] - p[0], p[2] - p[0])), i = UInt32(m.vertices.count); m.vertices += p.map { Vertex($0, f) }; for k in 1..<(p.count - 1) { m.indices += [i, i + UInt32(k), i + UInt32(k) + 1] } }
        side(shape.map { V3($0.0, $0.1, deep) }); side(shape.reversed().map { V3($0.0, $0.1, -deep) })
        for i in 0..<n { let a = shape[i], b = shape[(i + 1) % n]; side([V3(a.0, a.1, deep), V3(a.0, a.1, -deep), V3(b.0, b.1, -deep), V3(b.0, b.1, deep)]) }
        return m
    }
    /// Things of the ontology that somebody can have, each about as large as 1. The ball gets its bands from its shader.
    static let things: [(String, Mesh)] = {
        var apple = sphere(1, 16, 12)
        for i in apple.vertices.indices { let p = apple.vertices[i].p, r = (p.x * p.x + p.z * p.z).squareRoot(); apple.vertices[i].p = V3(p.x, p.y * 0.9 - 0.3 * exp(-r * r * 9) * (p.y > 0 ? 1 : 0.5), p.z) }
        apple.smoothNormals()
        let stalk = limb([V3(0, 0.55, 0), V3(0.05, 0.95, 0), V3(0.16, 1.25, 0)], 0.07, 0.05, n: 5, around: 5), leaf = block([(0, 0), (0.35, 0.16), (0.7, 0.02), (0.32, -0.1)], deep: 0.02)
        let fruit = together([apple.two("#e8453c", "#98204a"), stalk.two("#6d4a3a", "#3f2a3c"), leaf.two("#8dbb48", "#2f6446", at: V3(0.08, 1.0, 0), turnZ: 0.3)])
        let cheese = together([block([(-1, -0.5), (1, -0.5), (1, 0.15), (-1, 0.55)], deep: 0.55).two("#f6cf62", "#c98749"), block([(0.98, -0.5), (1.08, -0.5), (1.08, 0.13), (0.98, 0.15)], deep: 0.55).two("#d9654a", "#8a2f45")])
        func layer(_ y: Double, _ w: Double, _ lit: String, _ dim: String) -> Mesh { block([(-w, y), (w, y), (w + 0.05, y + 0.07), (w, y + 0.14), (-w, y + 0.14), (-w - 0.05, y + 0.07)], deep: 0.66).two(lit, dim) }
        let blanket = together([layer(0, 1, "#fff0d0", "#cf9a86"), layer(0.14, 0.98, "#d6365c", "#7d1648"), layer(0.28, 0.99, "#fff0d0", "#cf9a86"), layer(0.42, 0.96, "#d6365c", "#7d1648")])
        return [("Ball", sphere(1, 20, 14)), ("ThingKind_Apple", fruit), ("ThingKind_Cheese", cheese), ("ThingKind_Blanket", blanket)]
    }()
    /// A flat disc that looks up, for still water.
    static func disc(r: Double, at: V3, around: Int = 64) -> Mesh {
        var m = Mesh(); m.vertices = [Vertex(at, V3(0, 1, 0))]
        for i in 0...around { let a = Double(i) / Double(around) * .pi * 2; m.vertices.append(Vertex(at + V3(cos(a) * r, 0, -sin(a) * r), V3(0, 1, 0))) }
        for i in 1...around { m.indices += [UInt32(i), UInt32(i + 1), 0] }
        return m
    }
}

/// A smooth line through points (centripetal Catmull-Rom), walked by its length, with a frame that doesn't twist.
struct Curve {
    let p: [V3]
    private var lengths: [Double] = [0]
    init(_ points: [V3]) {
        p = points; var before = point(0)
        for i in 1...200 { let q = point(Double(i) / 200); lengths.append(lengths[i - 1] + length(q - before)); before = q }
    }
    func point(_ t: Double) -> V3 {
        let l = p.count, s = Double(l - 1) * t; var i = Int(s), w = s - Double(i)
        if w == 0, i == l - 1 { i = l - 2; w = 1 }
        let p0 = i > 0 ? p[i - 1] : p[0] * 2 - p[1], p1 = p[i], p2 = p[i + 1], p3 = i + 2 < l ? p[i + 2] : p[l - 1] * 2 - p[l - 2]
        func gap(_ a: V3, _ b: V3) -> Double { pow(dot(a - b, a - b), 0.25) }
        var d0 = gap(p0, p1), d1 = gap(p1, p2), d2 = gap(p2, p3); if d1 < 1e-4 { d1 = 1 }; if d0 < 1e-4 { d0 = d1 }; if d2 < 1e-4 { d2 = d1 }
        let a = (p1 - p0) / d0 - (p2 - p0) / (d0 + d1), t0 = (a + (p2 - p1) / d1) * d1
        let b = (p2 - p1) / d1 - (p3 - p1) / (d1 + d2), t1 = (b + (p3 - p2) / d2) * d1
        let c2 = p2 * 3 - p1 * 3 - t0 * 2 - t1, c3 = p1 * 2 - p2 * 2 + t0 + t1
        return p1 + t0 * w + c2 * (w * w) + c3 * (w * w * w)
    }
    private func along(_ u: Double) -> Double {
        let want = u * lengths[200]; var low = 0, high = 200
        while low <= high { let i = low + (high - low) / 2; if lengths[i] < want { low = i + 1 } else if lengths[i] > want { high = i - 1 } else { return Double(i) / 200 } }
        let i = max(0, min(high, 199)); return (Double(i) + (want - lengths[i]) / (lengths[i + 1] - lengths[i])) / 200
    }
    func at(_ u: Double) -> V3 { point(along(u)) }
    private func tangent(_ u: Double) -> V3 { let t = along(u); return normalize(point(min(1, t + 0.0001)) - point(max(0, t - 0.0001))) }
    func frames(_ n: Int) -> [(V3, V3)] {
        let t = (0...n).map { tangent(Double($0) / Double(n)) }, a = V3(abs(t[0].x), abs(t[0].y), abs(t[0].z))
        var least = Double.infinity, first = V3.zero
        if a.x <= least { least = a.x; first = V3(1, 0, 0) }; if a.y <= least { least = a.y; first = V3(0, 1, 0) }; if a.z <= least { first = V3(0, 0, 1) }
        var normal = cross(t[0], normalize(cross(t[0], first))), out = [(normal, cross(t[0], normal))]
        for i in 1...n {
            let v = cross(t[i - 1], t[i]), l = length(v)
            if l > .ulpOfOne { normal = Turn(axis: v / l, angle: acos(clamp(dot(t[i - 1], t[i]), -1, 1))).apply(normal) }
            out.append((normal, cross(t[i], normal)))
        }
        return out
    }
}
