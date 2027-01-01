// Ground that remembers: one picture of it from above, how deep it is pressed at each place. Everybody leaves their own line in it: paws, points of stilts,
// the furrow of whoever has no feet, the hollow somebody slept in. wild/countries/snow/prints.js of the web version, where the graphics card draws it. Here it is
// arithmetic, because a print is small and comes now and then, and only what has changed is handed over (Scenes.swift). `pressed` in Kit.h reads it.
import Foundation

public struct Sheet: Sendable {
    /// So many places each way, and as many smaller pictures of it, each half as large, for looking at it from far off.
    public static let n = 2048, levels = 6
    /// What a print looks like.
    enum Kind: Sendable { case pad, paw, hole, furrow, broom, hollow, fan }
    /// A part of one of the pictures.
    public struct Patch: Sendable { public let level, x, y, width, height: Int; public let bytes: [UInt8] }

    let x, z, wide: Double
    private var pictures: [[UInt8]], dirty: Box? = Box(0, 0, n - 1, n - 1), used: Box?
    private struct Box: Sendable { var x0, y0, x1, y1: Int; init(_ a: Int, _ b: Int, _ c: Int, _ d: Int) { x0 = a; y0 = b; x1 = c; y1 = d }; func with(_ o: Box?) -> Box { guard let o else { return self }; return Box(min(x0, o.x0), min(y0, o.y0), max(x1, o.x1), max(y1, o.y1)) } }
    /// How much has fallen into it since: that much less deep is everything. From 1 on nobody has ever been here.
    private(set) var filled = 0.0

    /// Its middle, and how far it reaches from one side to the other.
    init(x: Double, z: Double, wide: Double) { self.x = x; self.z = z; self.wide = wide; pictures = (0..<Self.levels).map { [UInt8](repeating: 0, count: (Self.n >> $0) * (Self.n >> $0)) } }

    private static func oval(_ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Double { 1 - ((x / a) * (x / a) + (y / b) * (y / b)).squareRoot() }
    /// How deep a print is at a place in it, -1 to 1 each way, y ahead.
    static func depth(_ k: Kind, _ x: Double, _ y: Double) -> Double {
        switch k {
        case .pad: return oval(x, y, 1, 1) * 2.4
        case .paw: return (0..<4).reduce(oval(x, y + 0.26, 0.62, 0.56) * 2) { d, i in let a = (Double(i) - 1.5) * 0.46; return max(d, oval(x - a, y - (0.62 - 0.5 * a * a), 0.2, 0.3) * 1.6) }
        case .hole: return oval(x, y, 1, 1) * 4
        case .furrow: return (1 - abs(x)) * 2.2 * smooth(1, 0.7, abs(y))
        case .broom: let q = x * 3.5; return abs(x) > 1 - 0.3 * abs(y) ? 0 : (1 - abs(q - q.rounded(.down) - 0.5) * 2.6) * 1.5 * smooth(1, 0.6, abs(y))
        case .hollow: let r = 1 + 0.1 * sin(atan2(x, y) * 5); return oval(x, y, r, r) * 3
        case .fan: let a = atan2(x, y + 1), r = (x * x + (y + 1) * (y + 1)).squareRoot(), q = a * 5.2; return abs(a) > 0.62 ? 0 : (1 - abs(q - q.rounded(.down) - 0.5) * 1.7) * smooth(1.95, 1.7, r + 0.25 * abs(a)) * smooth(0.3, 0.6, r) * 1.6
        }
    }
    /// A print: where, which way it looks, half its breadth and half its length, and how deep, 0 to 1.
    mutating func put(_ px: Double, _ pz: Double, _ turn: Double, _ kind: Kind, _ w: Double, _ l: Double, _ deep: Double = 1) {
        let n = Self.n, s = Double(n) / wide, c = cos(turn), q = sin(turn), rx = abs(w * c) + abs(l * q), rz = abs(w * q) + abs(l * c), u = (px - x) * s + Double(n) / 2, v = (pz - z) * s + Double(n) / 2
        let x0 = max(0, Int((u - rx * s).rounded(.down))), x1 = min(n - 1, Int((u + rx * s).rounded(.down))), y0 = max(0, Int((v - rz * s).rounded(.down))), y1 = min(n - 1, Int((v + rz * s).rounded(.down))); guard x0 <= x1, y0 <= y1 else { return }
        for j in y0...y1 { let dz = (Double(j) + 0.5 - v) / s; for i in x0...x1 {
            let dx = (Double(i) + 0.5 - u) / s, a = (dx * c - dz * q) / w, b = (dx * q + dz * c) / l; if abs(a) > 1 || abs(b) > 1 { continue }
            let d = clamp(Self.depth(kind, a, b)) * deep; if d <= 0 { continue }; let t = UInt8(min(255, (d + filled) * 255 + 0.5)), k = j * n + i; if t > pictures[0][k] { pictures[0][k] = t }
        } }
        let b = Box(x0, y0, x1, y1); dirty = b.with(dirty); used = b.with(used)
    }
    /// Snow falls into it: so much of its depth. Once it is full it is new.
    mutating func fill(_ much: Double) {
        guard let u = used else { filled = 0; return }; filled += much; guard filled >= 1 else { return }
        for j in u.y0...u.y1 { for k in (j * Self.n + u.x0)...(j * Self.n + u.x1) { pictures[0][k] = 0 } }; filled = 0; used = nil; dirty = u.with(dirty)
    }
    func deep(_ px: Double, _ pz: Double) -> Double { let n = Self.n, i = Int((px - x) / wide * Double(n) + Double(n) / 2), j = Int((pz - z) / wide * Double(n) + Double(n) / 2); return i < 0 || j < 0 || i >= n || j >= n ? 0 : max(0, Double(pictures[0][j * n + i]) / 255 - filled) }

    /// What has changed, once, in each of its sizes.
    mutating func taken() -> [Patch] {
        guard var b = dirty else { return [] }; dirty = nil; var out: [Patch] = []
        for l in 0..<Self.levels {
            let w = Self.n >> l
            if l > 0 {
                b = Box(b.x0 / 2, b.y0 / 2, b.x1 / 2, b.y1 / 2); let from = pictures[l - 1], f = w * 2
                for j in b.y0...b.y1 { for i in b.x0...b.x1 { let k = j * 2 * f + i * 2; pictures[l][j * w + i] = UInt8((Int(from[k]) + Int(from[k + 1]) + Int(from[k + f]) + Int(from[k + f + 1]) + 2) / 4) } }
            }
            var bytes: [UInt8] = []; bytes.reserveCapacity((b.x1 - b.x0 + 1) * (b.y1 - b.y0 + 1)); for j in b.y0...b.y1 { bytes += pictures[l][(j * w + b.x0)...(j * w + b.x1)] }
            out.append(Patch(level: l, x: b.x0, y: b.y0, width: b.x1 - b.x0 + 1, height: b.y1 - b.y0 + 1, bytes: bytes))
        }
        return out
    }
    /// For its shader: where its middle is, how far it reaches, and how much has fallen into it.
    var told: F4 { F4(Float(x), Float(z), Float(wide), Float(filled)) }
}

/// Who leaves a line in it. It asks a body only for what touches the ground, never who it is.
struct Trail: Sendable {
    private var feet: [(at: V3, put: V3?, still: Double)] = [], ball: V3?, lain = 0.0, hollow = false

    /// Each foot leaves a print where it has come down; whoever lies down leaves a hollow; the ball a furrow.
    mutating func step(_ a: Around, _ s: inout Sheet) {
        let down = a.feet.filter { $0.w < 0.3 && $0.y - a.land.y($0.x, $0.z) < 0.2 && ($0.x != a.ball?.x || $0.z != a.ball?.z) }.map { V3($0.x, 0, $0.z) }
        if down.count != feet.count { feet = down.map { ($0, nil, 0) } }
        for (i, p) in down.enumerated() {
            var f = feet[i]; f.still = length(p - f.at) < 0.25 * a.dt ? f.still + a.dt : 0; f.at = p // it stands when it goes slower than a hand's breadth a second
            if f.still > 0.03, f.put.map({ length(p - $0) > 0.07 }) ?? true { let w = clamp(a.feet[0].w * 0.55, 0.055, 0.12); s.put(p.x, p.z, a.heading, .paw, w, w * 1.3); f.put = p }
            feet[i] = f
        }
        lain = a.asleep && a.speed < 0.05 ? lain + a.dt : 0; if lain > 0.6, !hollow { hollow = true; s.put(a.at.x, a.at.z, a.heading, .hollow, 0.2 + a.size * 0.32, 0.22 + a.size * 0.42, 0.95) }; if lain == 0 { hollow = false }
        if let b = a.ball, b.y - a.land.y(b.x, b.z) < 0.3 { let w = ball ?? b, d = V3(b.x - w.x, 0, b.z - w.z), l = length(d); if l > 0.06 { if l < 0.5 { s.put(b.x, b.z, atan2(d.x, d.z), .furrow, 0.085, 0.07, 0.9) }; ball = b } else if ball == nil { ball = b } }
    }
    /// What somebody would have left who came along here on four feet: a smooth way through points.
    static func came(_ points: [(Double, Double)], _ s: inout Sheet) {
        var way: [(Double, Double)] = []
        for i in 0..<(points.count - 1) {
            let q = [points[max(0, i - 1)], points[i], points[i + 1], points[min(points.count - 1, i + 2)]]; func f(_ c: KeyPath<(Double, Double), Double>, _ t: Double) -> Double { let (a, b, d, e) = (q[0][keyPath: c], q[1][keyPath: c], q[2][keyPath: c], q[3][keyPath: c]); return 0.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - e) * t * t + (3 * b - a - 3 * d + e) * t * t * t) }
            for j in 0..<24 { let t = Double(j) / 24; way.append((f(\.0, t), f(\.1, t))) }
        }
        for (i, (side, lag)) in [(-1.0, 0.0), (1, 0.27), (-1, 0.2), (1, 0.47)].enumerated() {
            var left = 0.0, n = 0
            for (a, b) in zip(way, way.dropFirst()) { let dx = b.0 - a.0, dz = b.1 - a.1, l = (dx * dx + dz * dz).squareRoot(), h = atan2(dx, dz); while left < l { let t = left / l, e = 0.03 * sin(Double(n) * 7.3 + Double(i) * 3), o = side * 0.1 + e; s.put(a.0 + dx * t + cos(h) * o + sin(h) * lag, a.1 + dz * t - sin(h) * o + cos(h) * lag, h + e * 2, .paw, 0.075, 0.0975); left += 0.54; n += 1 }; left -= l }
        }
    }
}
