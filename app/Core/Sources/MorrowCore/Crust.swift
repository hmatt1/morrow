// The heath's crust, cooled and broken: plates, and cracks between them. wild/countries/heath/crust.js of the web version.
import Foundation

public struct Crust: Sendable {
    public static let wide = 60.0, n = 26, texels = 512
    private static let s = wide / Double(n)
    /// Middle of each plate and a chance of its own.
    private let plates: [V3]

    init() {
        var r = Chance(4); let n = Self.n, loose = 0.34
        plates = (0..<(n * n)).map { i in
            let x = Double(i % n), z = i / n
            return V3((x + Double(z % 2) * 0.5 + r.next(-loose, loose)) * Self.s, (Double(z) + r.next(-loose, loose)) * Self.s, r.next())
        }
    }

    /// Calls f for the 25 plates round a place: their middles there, and their chance.
    @inline(__always) private func around(_ x: Double, _ z: Double, _ f: (Double, Double, Double) -> Void) {
        let n = Self.n, h = Self.wide / 2, a = Int(((x + h) / Self.s).rounded(.down)), b = Int(((z + h) / Self.s).rounded(.down))
        func wrap(_ i: Int) -> Int { let m = i % n; return m < 0 ? m + n : m }
        for j in (b - 2)...(b + 2) { for i in (a - 2)...(a + 2) {
            let p = plates[wrap(j) * n + wrap(i)]
            f(p.x + Double((i - wrap(i)) / n) * Self.wide - h, p.y + Double((j - wrap(j)) / n) * Self.wide - h, p.z)
        } }
    }
    /// How far to the nearest crack, the plate's own chance, and its middle.
    func at(_ x: Double, _ z: Double) -> (d: Double, id: Double, x: Double, z: Double) {
        var m = 1e9, b = (0.0, 0.0, 0.0)
        around(x, z) { px, pz, id in let d = (px - x) * (px - x) + (pz - z) * (pz - z); if d < m { m = d; b = (px, pz, id) } }
        var e = 9.0
        around(x, z) { px, pz, _ in
            let w = ((px - b.0) * (px - b.0) + (pz - b.1) * (pz - b.1)).squareRoot()
            if w > 1e-6 { e = min(e, ((px - x) * (px - x) + (pz - z) * (pz - z) - m) / (2 * w)) }
        }
        return (e, b.2, b.0, b.1)
    }
    /// The middles of the cracks round a place, the nearest first, and how far off they are.
    func near(_ x: Double, _ z: Double) -> [V3] {
        let c = at(x, z); var l: [V3] = []
        around(x, z) { px, pz, _ in
            let mx = (px + c.x) / 2, mz = (pz + c.z) / 2, dx = px - c.x, dz = pz - c.z
            if dx * dx + dz * dz > 1e-12, at(mx, mz).d < 0.05 { l.append(V3(mx, mz, ((mx - x) * (mx - x) + (mz - z) * (mz - z)).squareRoot())) }
        }
        return l.sorted { $0.z < $1.z }
    }
    /// For shaders, two bytes a texel: how far to the crack, and the plate's chance.
    public func map() -> [UInt8] {
        let t = Self.texels; var d = [UInt8](repeating: 0, count: t * t * 2)
        for j in 0..<t { for i in 0..<t {
            let q = at(((Double(i) + 0.5) / Double(t) - 0.5) * Self.wide, ((Double(j) + 0.5) / Double(t) - 0.5) * Self.wide), k = (j * t + i) * 2
            d[k] = UInt8(min(255, q.d * 255)); d[k + 1] = UInt8(q.id * 255)
        } }
        return d
    }
    /// For shaders, the plates themselves, in units of a plate: to work the distance out exactly close to a crack.
    public func points() -> [Float] { plates.flatMap { [Float($0.x / Self.s), Float($0.y / Self.s), Float($0.z), 1] } }
}
