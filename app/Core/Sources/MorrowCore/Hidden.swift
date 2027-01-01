// What may stand between us and whoever lives there: rock, snow and walls, as they really are. Trees are known by their crowns (Place.crown), and some countries
// open what is in the way by themselves, like a curtain.
import Foundation

extension Place {
    /// Of these nobody has to go round: they go out of the way.
    private static let opens: Set<String> = ["root_bark", "heath_slab", "step_earth"]
    /// The same place, knowing what stands round its spots and is higher than somebody small. It takes a moment, so it is done where a place is made.
    func withHiders() -> Place {
        guard let s = setting else { return self }; var p = self, l: [V3] = []; let near = Array(spots.values)
        for q in s.pieces where q.shadow == .still && !Self.opens.contains(q.way.color) { guard case .mesh(let i) = q.of else { continue }; let m = s.meshes[i]
            for t in stride(from: 0, to: m.indices.count, by: 3) {
                let a = m.vertices[Int(m.indices[t])].p, b = m.vertices[Int(m.indices[t + 1])].p, c = m.vertices[Int(m.indices[t + 2])].p, o = (a + b + c) / 3; guard max(a.y, b.y, c.y) > land.y(o.x, o.z) + 0.25, near.contains(where: { ($0.x - o.x) * ($0.x - o.x) + ($0.z - o.z) * ($0.z - o.z) < 16 }) else { continue }; l += [a, b, c]
            }
        }
        p.hiders = l; return p
    }
    /// How many of these points, 0 to 1, something hides from an eye.
    func hides(_ from: V3, _ points: [V3]) -> Double {
        guard !hiders.isEmpty else { return 0 }
        return Double(points.filter { to in
            let d = to - from, l = length(d); guard l > 0.1 else { return false }
            return stride(from: 0, to: hiders.count, by: 3).contains { i in
                let a = hiders[i], e = hiders[i + 1] - a, f = hiders[i + 2] - a, h = cross(d, f), k = dot(e, h); guard abs(k) > 1e-9 else { return false }; let s = from - a, u = dot(s, h) / k; guard u >= 0, u <= 1 else { return false }
                let q = cross(s, e), v = dot(d, q) / k; guard v >= 0, u + v <= 1 else { return false }; let t = dot(f, q) / k; return t > 0.02 && t < 1 - 0.12 / l
            }
        }.count) / Double(max(1, points.count))
    }
}
