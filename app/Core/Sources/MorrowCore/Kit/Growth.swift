// Plants by the thousand, of any shape, that grow where a country says: wild/kit/plants.js of the web version. Wind country's grass has the same
// of its own (Planting.swift), for one shape and everywhere.
//
// The land is planted in squares, each once by chance with its own seed. A square keeps its place in the one buffer of its kind until it hasn't been
// seen for the longest time and another needs it, and a picture only says which ranges to draw.
import Foundation

/// A plant from its root: x, y, z, and in one number how high on the plant a corner is (0 to 2) and which part of it that is (`part` in Kit.h takes
/// them apart again).
public struct Sprout: Sendable {
    public private(set) var corners: [F4] = [], indices: [UInt32] = []
    init() {}
    /// Blades from one root. bend: 1 for a straight one (1 triangle), 2 or 3 for a curved one (3 or 5).
    init(blades n: Int, bend: Int, wide: Double = 0.03, spread: Double = 0.13, lean: (Double, Double) = (0.1, 0.4), long: (Double, Double) = (0.65, 1.2), seed: UInt32 = 1) {
        var r = Chance(seed)
        for b in 0..<n {
            let a = r.next() * 6.283, d = r.next() * spread, l = r.next(long.0, long.1), o = r.next(lean.0, lean.1), kind = Double(b) / Double(n)
            let x = cos(a) * d, z = sin(a) * d, dx = cos(a + 1.57), dz = sin(a + 1.57), i0 = corners.count, m = bend - 1
            for i in 0...m {
                let t = Double(i) / Double(bend), w = wide * (1 - t * 0.5) * (bend == 1 ? 1.25 : 1), q = o * t * t
                add(V3(x + cos(a) * q - dx * w, t * l, z + sin(a) * q - dz * w), t, kind); add(V3(x + cos(a) * q + dx * w, t * l, z + sin(a) * q + dz * w), t, kind)
                if i > 0 { let q = i0 + i * 2; join([q - 2, q - 1, q, q - 1, q + 1, q]) }
            }
            add(V3(x + cos(a) * o, l, z + sin(a) * o), 1, kind); join([i0 + m * 2, i0 + m * 2 + 1, i0 + m * 2 + 2])
        }
    }
    @discardableResult mutating func add(_ p: V3, _ high: Double, _ kind: Double) -> Int { corners.append(row(p, high + 4 * (kind * 64 + 0.5).rounded(.down))); return corners.count - 1 }
    mutating func join(_ i: [Int]) { indices += i.map(UInt32.init) }
}

public struct Growth: Sendable {
    /// One step of detail: a shape, up to how far it is used, how many to a square unit, and how many squares are kept.
    struct Lod: Sendable { let shape: Sprout, to, per: Double, kept: Int }
    struct Key: Hashable { let lod, i, j: Int }
    private struct Spot { let start, count: Int; var seen: Int }

    let lods: [Lod], square: Double, seed: UInt32
    /// How tall and how thick it grows at this time of the year, as a share of how it was drawn.
    var tall = 1.0, dense = 1.0
    /// How readily it grows at a place, 0 to 1.
    private let keep: @Sendable (Double, Double) -> Double
    /// Or exactly here, and nowhere else: what stands in each square.
    private var set: [SIMD2<Int>: [F4]]?
    private var spots: [Key: Spot] = [:], empty: [[Int]], now = 0, fresh: [Planting.Fresh] = []

    init(_ lods: [Lod], square: Double = 3.2, seed: UInt32 = 3, keep: @escaping @Sendable (Double, Double) -> Double) {
        self.lods = lods; self.square = square; self.seed = seed; self.keep = keep; var start = 0
        empty = lods.map { l in let most = Self.most(l, square); defer { start += most * l.kept }; return (0..<l.kept).reversed().map { start + $0 * most } }
    }
    /// Plants that stand just where one says: x, z, size, turn 0..1. per has to allow for as many as stand in one square.
    init(_ lods: [Lod], square: Double = 3.2, at list: [(x: Double, z: Double, size: Double, turn: Double)]) {
        self.init(lods, square: square) { _, _ in 0 }; var by: [SIMD2<Int>: [F4]] = [:]
        for p in list { by[[Int((p.x / square).rounded(.down)), Int((p.z / square).rounded(.down))], default: []].append(F4(Float(p.x), Float(p.z), Float(p.turn), Float(p.size))) }
        set = by; precondition(by.values.allSatisfy { l in lods.allSatisfy { l.count <= Self.most($0, square) } }, "more plants in a square than there is room for")
    }
    private static func most(_ l: Lod, _ s: Double) -> Int { Int((l.per * s * s).rounded(.up)) }
    public var shapes: [Sprout] { lods.map(\.shape) }
    /// How many plants the buffer has to hold, four floats each.
    public var capacity: Int { lods.reduce(0) { $0 + Self.most($1, square) * $1.kept } }

    /// What grows in a square: x, z, turn 0..1, size.
    func plant(_ k: Key) -> [F4] {
        if let set { return (set[[k.i, k.j]] ?? []).map { F4($0.x, $0.y, $0.z, $0.w * Float(tall)) } }
        func whole(_ a: Int, _ b: Int) -> UInt32 { UInt32(truncatingIfNeeded: a &* b) }
        var r = Chance(whole(k.i, 73_856_093) ^ whole(k.j, 19_349_663) ^ whole(k.lod, 83_492_791) ^ seed), out: [F4] = [], q = 0.0; let n = lods[k.lod].per * square * square
        while q < n {
            if q > n - 1, r.next() > n.truncatingRemainder(dividingBy: 1) { break }
            let x = (Double(k.i) + r.next()) * square, z = (Double(k.j) + r.next()) * square, turn = r.next(), size = r.next(), e = r.next(); q += 1
            if e < keep(x, z) * dense { out.append(F4(Float(x), Float(z), Float(turn), Float((0.62 + 0.75 * size) * tall))) }
        }
        return out
    }
    /// Which squares are in the picture, each with its step of detail.
    func seen(_ eye: Eye, _ land: Land) -> [Key] {
        guard let far = lods.last?.to else { return [] }
        let s = square, sides = Eye.Sides(eye.matrix), R = Int((far / s).rounded(.up)), ci = Int((eye.at.x / s).rounded(.down)), cj = Int((eye.at.z / s).rounded(.down)); var out: [Key] = []
        for j in (cj - R)...(cj + R) { for i in (ci - R)...(ci + R) {
            let x = (Double(i) + 0.5) * s, z = (Double(j) + 0.5) * s, dx = x - eye.at.x, dz = z - eye.at.z, d = (dx * dx + dz * dz).squareRoot() - s * 0.35
            guard d <= far else { continue }
            let y = land.y(x, z); guard sides.see(V3(x - s / 2, y - 1.2, z - s / 2), V3(x + s / 2, y + 1.6, z + s / 2)), let lod = lods.firstIndex(where: { d < $0.to }) else { continue }
            out.append(Key(lod: lod, i: i, j: j))
        } }
        return out
    }
    /// Ranges to draw. Squares seen for the first time are planted, and wait in `taken()`.
    mutating func look(_ eye: Eye, _ land: Land) -> [Planting.Range] {
        now += 1; var out: [Planting.Range] = []
        for k in seen(eye, land) {
            if spots[k] == nil {
                if empty[k.lod].isEmpty { // not one that a picture still on its way to the screen may read
                    guard let old = spots.filter({ $0.key.lod == k.lod && $0.value.seen < now - 4 }).min(by: { $0.value.seen < $1.value.seen }) else { continue }
                    empty[k.lod].append(old.value.start); spots[old.key] = nil
                }
                let start = empty[k.lod].removeLast(), plants = plant(k); spots[k] = Spot(start: start, count: plants.count, seen: now)
                if !plants.isEmpty { fresh.append(Planting.Fresh(start: start, plants: plants)) }
            }
            spots[k]!.seen = now; let s = spots[k]!; if s.count > 0 { out.append(Planting.Range(shape: k.lod, start: s.start, count: s.count)) }
        }
        return out
    }
    mutating func taken() -> [Planting.Fresh] { defer { fresh = [] }; return fresh }
}
