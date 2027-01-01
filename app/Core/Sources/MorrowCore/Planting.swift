// Plants by the thousand. The land is planted in squares, each once by chance with its own seed, and only squares that are in the picture are
// drawn: near ones as whole plants, far ones as fewer and simpler plants. wild/kit/plants.js of the web version.
//
// All plants lie in one buffer. A square keeps its place there until it hasn't been seen for the longest time and another needs it, so
// a frame only says which ranges to draw.
import Foundation

/// Blades from one root. Each corner: x, y, z from the root, and how high on the plant it is, 0..1.
struct Blades: Sendable {
    private(set) var corners: [SIMD4<Float>] = [], indices: [UInt32] = []
    /// bend: 1 for a straight one (1 triangle), 2 or 3 for a curved one (3 or 5).
    init(n: Int, bend: Int, wide: Double = 0.03, spread: Double = 0.13, long: (Double, Double) = (0.65, 1.2), seed: UInt32 = 1) {
        var r = Chance(seed)
        for _ in 0..<n {
            let a = r.next() * 6.283, d = r.next() * spread, l = r.next(long.0, long.1), lean = r.next(0.1, 0.4)
            let x = cos(a) * d, z = sin(a) * d, dx = cos(a + 1.57), dz = sin(a + 1.57), i0 = UInt32(corners.count), m = bend - 1
            func put(_ x: Double, _ y: Double, _ z: Double, _ h: Double) { corners.append(SIMD4(Float(x), Float(y), Float(z), Float(h))) }
            for i in 0...m {
                let t = Double(i) / Double(bend), w = wide * (1 - t * 0.5) * (bend == 1 ? 1.25 : 1), o = lean * t * t
                put(x + cos(a) * o - dx * w, t * l, z + sin(a) * o - dz * w, t); put(x + cos(a) * o + dx * w, t * l, z + sin(a) * o + dz * w, t)
                if i > 0 { let q = i0 + UInt32(i * 2); indices += [q - 2, q - 1, q, q - 1, q + 1, q] }
            }
            put(x + cos(a) * lean, l, z + sin(a) * lean, 1)
            let q = i0 + UInt32(m * 2); indices += [q, q + 1, q + 2]
        }
    }
    /// The same blades, lying over outwards: 0 not at all, 1 flat.
    func lying(_ k: Double) -> Blades { var b = self; for i in b.corners.indices { let h = b.corners[i].w * Float(k); b.corners[i].y *= 1 - 0.62 * h; b.corners[i].x *= 1 + 1.5 * h; b.corners[i].z *= 1 + 1.5 * h }; return b }
}

public struct Planting: Sendable {
    /// One step of detail: a shape, up to how far it is used, how many to a square unit, and how many squares are kept.
    struct Lod: Sendable { let shape: Blades, to: Double, per: Double, kept: Int }
    /// Plants to be drawn with one of `shapes`: `count` of them from `start` on in the buffer.
    public struct Range: Sendable, Equatable { public let shape, start, count: Int }
    public struct Fresh: Sendable { public let start: Int; public let plants: [SIMD4<Float>] }
    struct Key: Hashable { let lod, i, j: Int }
    private struct Place { var start: Int, count: Int, seen: Int }

    static let square = 3.2
    let lods: [Lod], seed: UInt32
    /// How tall and how thick it grows at this time of the year, as a share of how it was drawn, and how far it has lain down.
    var tall = 1.0, dense = 1.0, flat = 0.0
    /// The nearest plants once more, with more joints, for squares whose middle is nearer than that: what bends there is seen from close by.
    let close: Blades?
    var near: Double
    private var places: [Key: Place] = [:], empty: [[Int]], now = 0
    /// Planted since the buffer was last written.
    private var fresh: [Fresh] = []

    init(_ lods: [Lod], close: Blades? = nil, near: Double = 0, seed: UInt32 = 3) {
        self.lods = lods; self.close = close; self.near = near; self.seed = seed; var start = 0
        empty = lods.map { l in let most = Self.most(l); defer { start += most * l.kept }; return (0..<l.kept).reversed().map { start + $0 * most } }
    }
    private static func most(_ l: Lod) -> Int { Int((l.per * square * square).rounded(.up)) }
    /// One for each step of detail, and the close one last.
    var shapes: [Blades] { (lods.map(\.shape) + (close.map { [$0] } ?? [])).map { flat > 0 ? $0.lying(flat) : $0 } }
    /// How many plants the buffer has to hold, four floats each.
    public var capacity: Int { lods.reduce(0) { $0 + Self.most($1) * $1.kept } }

    /// What grows in a square: x, z, turn 0..1, size.
    func plant(_ k: Key) -> [SIMD4<Float>] {
        func whole(_ a: Int, _ b: Int) -> UInt32 { UInt32(truncatingIfNeeded: a &* b) }
        var r = Chance(whole(k.i, 73_856_093) ^ whole(k.j, 19_349_663) ^ whole(k.lod, 83_492_791) ^ seed), out: [SIMD4<Float>] = []
        let n = lods[k.lod].per * Self.square * Self.square
        var q = 0.0
        while q < n {
            if q > n - 1, r.next() > n.truncatingRemainder(dividingBy: 1) { break }
            let x = (Double(k.i) + r.next()) * Self.square, z = (Double(k.j) + r.next()) * Self.square, turn = r.next(), size = r.next()
            let e = r.next(); q += 1 // whether it grows here; in Wind country it always does but in winter, and the land makes it small
            if e < dense { out.append(SIMD4(Float(x), Float(z), Float(turn), Float((0.62 + 0.75 * size) * tall))) }
        }
        return out
    }
    /// Which squares are in the picture, each with its step of detail.
    func seen(_ eye: Eye, _ land: Land) -> [Key] {
        guard let far = lods.last?.to else { return [] }
        let s = Self.square, sides = Eye.Sides(eye.matrix), R = Int((far / s).rounded(.up)), ci = Int((eye.at.x / s).rounded(.down)), cj = Int((eye.at.z / s).rounded(.down))
        var out: [Key] = []
        for j in (cj - R)...(cj + R) { for i in (ci - R)...(ci + R) {
            let x = (Double(i) + 0.5) * s, z = (Double(j) + 0.5) * s, dx = x - eye.at.x, dz = z - eye.at.z, d = (dx * dx + dz * dz).squareRoot() - s * 0.35
            guard let lod = lods.firstIndex(where: { d < $0.to }) else { continue }
            let y = land.y(x, z); guard sides.see(V3(x - s / 2, y - 1.2, z - s / 2), V3(x + s / 2, y + 1.6, z + s / 2)) else { continue }
            out.append(Key(lod: lod, i: i, j: j))
        } }
        return out
    }
    /// Ranges to draw. Squares seen for the first time are planted, and wait in `taken()`.
    mutating func look(_ eye: Eye, _ land: Land) -> [Range] {
        now += 1; var out: [Range] = []
        for k in seen(eye, land) {
            if places[k] == nil {
                if empty[k.lod].isEmpty { // not one that a picture still on its way to the screen may read
                    guard let old = places.filter({ $0.key.lod == k.lod && $0.value.seen < now - 4 }).min(by: { $0.value.seen < $1.value.seen }) else { continue }
                    empty[k.lod].append(old.value.start); places[old.key] = nil
                }
                let start = empty[k.lod].removeLast(), plants = plant(k)
                places[k] = Place(start: start, count: plants.count, seen: now); fresh.append(Fresh(start: start, plants: plants))
            }
            places[k]!.seen = now
            let dx = (Double(k.i) + 0.5) * Self.square - eye.at.x, dz = (Double(k.j) + 0.5) * Self.square - eye.at.z, isClose = close != nil && k.lod == 0 && dx * dx + dz * dz < near * near
            out.append(Range(shape: isClose ? lods.count : k.lod, start: places[k]!.start, count: places[k]!.count))
        }
        return out
    }
    mutating func taken() -> [Fresh] { defer { fresh = [] }; return fresh }
}
