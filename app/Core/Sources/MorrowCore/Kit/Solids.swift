// Solids that things are put together from, with the corners and triangles that three.js gives them, so that what is built of them comes to the same numbers as
// in the web version. And what one does with them: a mesh somewhere, in flat planes, or with a number in place of its color.
import Foundation

extension Mesh {
    /// A round stalk about the y axis, its middle at 0. top and foot: how thick. open: without lids.
    static func cylinder(_ top: Double, _ foot: Double, _ high: Double, _ around: Int, rows: Int = 1, open: Bool = false) -> Mesh {
        var m = Mesh(); let slope = (foot - top) / high, w = UInt32(around + 1)
        for y in 0...rows { let v = Double(y) / Double(rows), r = v * (foot - top) + top; for x in 0...around { let a = Double(x) / Double(around) * .pi * 2; m.vertices.append(Vertex(V3(r * sin(a), high / 2 - v * high, r * cos(a)), normalize(V3(sin(a), slope, cos(a))))) } }
        for x in 0..<UInt32(around) { for y in 0..<UInt32(rows) {
            let a = y * w + x, b = a + w; if top > 0 || y != 0 { m.indices += [a, b, a + 1] }; if foot > 0 || y != UInt32(rows) - 1 { m.indices += [b, b + 1, a + 1] }
        } }
        func lid(_ r: Double, _ s: Double) {
            guard r > 0 else { return }; let i0 = UInt32(m.vertices.count), n = UInt32(around)
            for _ in 0..<around { m.vertices.append(Vertex(V3(0, high / 2 * s, 0), V3(0, s, 0))) }
            for x in 0...around { let a = Double(x) / Double(around) * .pi * 2; m.vertices.append(Vertex(V3(r * sin(a), high / 2 * s, r * cos(a)), V3(0, s, 0))) }
            for x in 0..<n { m.indices += s > 0 ? [i0 + n + x, i0 + n + x + 1, i0 + x] : [i0 + n + x + 1, i0 + n + x, i0 + x] }
        }
        if !open { lid(top, 1); lid(foot, -1) }; return m
    }
    /// A ball, or the upper part of one: until says how far down it goes, pi for all of it.
    static func dome(_ r: Double, _ across: Int, _ down: Int, until: Double = .pi) -> Mesh {
        var m = Mesh(); let w = across + 1
        for j in 0...down { for i in 0...across { let a = Double(i) / Double(across) * .pi * 2, b = Double(j) / Double(down) * until, n = V3(-cos(a) * sin(b), cos(b), sin(a) * sin(b)); m.vertices.append(Vertex(n * r, n)) } }
        for j in 0..<down { for i in 0..<across {
            let b = UInt32(j * w + i), a = b + 1, c = b + UInt32(w), d = c + 1; if j != 0 { m.indices += [a, b, d] }; if j != down - 1 || until < .pi { m.indices += [b, c, d] }
        } }
        return m
    }
    /// Twenty planes, each cut into as many as (cut + 1) squared, on a ball of 1.
    static func crystal(cut: Int = 0) -> Mesh {
        let t = (1 + 5.0.squareRoot()) / 2, p = [V3(-1, t, 0), V3(1, t, 0), V3(-1, -t, 0), V3(1, -t, 0), V3(0, -1, t), V3(0, 1, t), V3(0, -1, -t), V3(0, 1, -t), V3(t, 0, -1), V3(t, 0, 1), V3(-t, 0, -1), V3(-t, 0, 1)]
        let f = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1], n = cut + 1; var m = Mesh()
        func put(_ v: V3) { m.vertices.append(Vertex(normalize(v))) }
        for k in stride(from: 0, to: f.count, by: 3) {
            let (a, b, c) = (p[f[k]], p[f[k + 1]], p[f[k + 2]]); var v: [[V3]] = []
            for i in 0...n { let u = a + (c - a) * (Double(i) / Double(n)), w = b + (c - b) * (Double(i) / Double(n)), rows = n - i; v.append((0...rows).map { $0 == 0 && i == n ? u : u + (w - u) * (Double($0) / Double(max(1, rows))) }) }
            for i in 0..<n { for j in 0..<(2 * (n - i) - 1) { let q = j / 2; if j % 2 == 0 { put(v[i][q + 1]); put(v[i + 1][q]); put(v[i][q]) } else { put(v[i][q + 1]); put(v[i + 1][q + 1]); put(v[i + 1][q]) } } }
        }
        m.indices = m.vertices.indices.map(UInt32.init); m.smoothNormals(); return m
    }
    /// Flat outlines of corners (x, z) that go round once, as triangles: for shapes that one sees from above.
    static func flat(_ shape: [(Double, Double)], _ triangles: [Int]) -> Mesh { var m = Mesh(); m.vertices = shape.map { Vertex(V3($0.0, 0, $0.1), V3(0, 1, 0)) }; m.indices = triangles.map(UInt32.init); return m }

    /// Moved, each corner by itself. Normals go along only if nothing but size and place changes: else ask for `planes`.
    func moved(_ f: (V3) -> V3) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].p = f(m.vertices[i].p) }; return m }
    /// Every triangle a plane of its own.
    var planes: Mesh { var m = Mesh(); m.vertices = indices.map { Vertex(vertices[Int($0)].p) }; m.indices = m.vertices.indices.map(UInt32.init); m.smoothNormals(); return m }
    /// In place of a color: two numbers that a shader reads (`mark` in Kit.h).
    func marked(_ a: Double, _ b: Double) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].r = Float(a); m.vertices[i].g = Float(b) }; return m }
}
