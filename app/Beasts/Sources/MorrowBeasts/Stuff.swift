// Things that somebody does something with. Whoever draws the world keeps them in a list, hands that list to everybody who does something
// (`Beast.step(…, &stuff)`), and then lets time go by for what nobody holds (`Stuff.step`). Who holds a thing moves it: where it is and how it lies
// is always in the thing itself.
import Foundation

public struct Stuff: Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Something soft to wrap up in. It has corners of its own in every picture: `cloth`.
        case cloth
        case ball
        /// Something to eat: in one piece, or a few crumbs.
        case food, crumbs
        /// Something with room inside. It opens toward its heading.
        case box
        /// Something high that one can climb onto.
        case high
        case nest
        /// Something alive and quick that nobody ever gets.
        case quick
        /// Anything else there is to sniff at.
        case other
    }
    public var id: Int, kind: Kind
    /// Where its middle is, or of what stands on the ground the middle of its foot. How large: from its middle to its edge. How high, of what stands.
    public var at: V3, size: Double, high: Double
    public var heading = 0.0
    /// How much of it there is, 0 to 1: of food what hasn't been eaten, of a nest how much is done.
    public var much = 1.0
    /// How fast it goes by itself.
    public var speed = V3.zero
    /// Its turn in space, of what rolls and of what is carried.
    var turned = Quat()
    public internal(set) var cloth: Cloth?
    /// Somebody has it, or has it on.
    public internal(set) var held = false

    public init(_ id: Int, _ kind: Kind, at: V3, size: Double, high: Double? = nil, heading: Double = 0, _ ground: Ground) {
        self.id = id; self.kind = kind; self.at = at; self.size = size; self.high = high ?? size; self.heading = heading; turned = Quat(axis: UP, angle: heading)
        if kind == .cloth { cloth = Cloth(size: size * 2, at: at, turned: heading, ground) }
    }

    /// From its mesh, which is about as large as 1, to the world. Food gets smaller as it is eaten. Not for cloth, which has its corners.
    public var place: Rows { Rows(Bone(at: at, turned, size * (kind == .food ? much > 0.01 ? mix(0.35, 1, much) : 0 : 1))) }
    /// The same in two: how it is turned (x, y, z, w), and how large it is by now.
    public var turn: SIMD4<Double> { turned.v }
    public var shown: Double { size * (kind == .food ? much > 0.01 ? mix(0.35, 1, much) : 0 : 1) }
    // A finger. It takes something, goes somewhere with it, and lets go.

    /// A finger takes it there. Whoever had it in their mouth hasn't any more.
    public mutating func take(at p: V3) { finger = p; fingered = p; speed = .zero }
    /// The finger goes there. Ask for it in every picture, also if it rests.
    public mutating func move(to p: V3) { finger = p }
    /// It lets go. What is light flies on as fast as the finger was.
    public mutating func drop() { guard finger != nil else { return }; finger = nil; held = false; let l = length(speed); if l > 6 { speed *= 6 / l } }
    /// Where a finger has it, if one does.
    public private(set) var finger: V3?
    private var fingered = V3.zero
    /// The finger takes it along, before anybody else does something with it.
    mutating func follow(_ dt: Double) { guard let f = finger else { return }; speed = lerp(speed, (f - fingered) / max(dt, 1e-3), 1 - exp(-dt * 18)); fingered = f; if !held { at = f } }

    /// How high it is at a place, for whoever stands on it.
    func top(_ x: Double, _ z: Double, _ ground: Ground) -> Double { let d = hypot(x - at.x, z - at.z), g = ground.y(x, z); return d > size * 1.3 ? g : max(g, mix(g, ground.y(at.x, at.z) + high, smooth(size * 1.18, size * 0.86, d))) }

    /// Time goes by for everything that nobody holds. bodies: who it lies on or runs into (`Beast.balls`).
    public static func step(_ all: inout [Stuff], _ dt: Double, _ t: Double, wind: SIMD2<Double> = .zero, bodies: [SIMD4<Double>] = [], _ ground: Ground) {
        for i in all.indices {
            all[i].follow(dt); if all[i].cloth != nil { all[i].cloth!.step(dt, wind: wind, balls: bodies, ground); all[i].at = all[i].cloth!.middle; if all[i].cloth!.pins.isEmpty { all[i].held = false }; continue }
            if all[i].held || all[i].finger != nil { continue }
            switch all[i].kind {
            case .ball, .food:
                var o = all[i]; let r = o.size * (o.kind == .food ? 0.8 * mix(0.35, 1, o.much) : 1), y = ground.y(o.at.x, o.at.z) + r; o.speed.y -= 9 * dt; o.at += o.speed * dt
                if o.at.y < y {
                    o.at.y = y; o.speed.y = o.speed.y < -0.8 ? -o.speed.y * 0.45 : 0; let e = 0.05, slope = SIMD2(ground.y(o.at.x + e, o.at.z) - ground.y(o.at.x - e, o.at.z), ground.y(o.at.x, o.at.z + e) - ground.y(o.at.x, o.at.z - e)) / (2 * e), rests = hypot(o.speed.x, o.speed.z) < 0.35 && hypot(slope.x, slope.y) < 0.55, k = exp(-dt * (rests ? 7 : o.kind == .food ? 5 : 1.3)), pull = rests ? 0.0 : 5 // what hardly rolls any more stays where it is, unless it is steep there
                    o.speed.x = (o.speed.x - slope.x * pull * dt) * k; o.speed.z = (o.speed.z - slope.y * pull * dt) * k; if o.speed.x * o.speed.x + o.speed.z * o.speed.z < 0.003 { o.speed.x = 0; o.speed.z = 0 }
                }
                let v = hypot(o.speed.x, o.speed.z); if v > 0.01 { o.turned = Quat(axis: V3(o.speed.z / v, 0, -o.speed.x / v), angle: v * dt / max(r, 0.01)) * o.turned }; all[i] = o
            case .quick: // it sits, and is off in leaps as soon as it has been startled
                var o = all[i]; if o.speed != .zero { o.at += o.speed * dt; o.speed *= exp(-dt * 0.5); o.speed.y += sin(t * 17) * dt * 6; o.at.y = max(o.at.y, ground.y(o.at.x, o.at.z) + o.size); o.heading = atan2(o.speed.x, o.speed.z); o.turned = Quat(axis: UP, angle: o.heading); if length(o.speed) < 0.12 { o.speed = .zero } }; all[i] = o
            default: break
            }
        }
    }
}

extension Grown {
    /// How large a blanket is that fits it, from its middle to its edge: it reaches from its neck over its rump and down both its sides. For `Stuff(…, .cloth, size:)`.
    public var blanket: Double { let P = plan, all = P.len[..<P.NT].reduce(0, +), round = P.R * (P.pool[P.parts].contains { $0.plate } ? 1.5 : 1.15); return P.long ? max(0.5 * size, round * 2.8) : max(0.5 * size, round * 1.95, all * 0.62) }
}

extension Bone { init(at p: V3, _ q: Quat, _ s: Double) { self.init(x: q.apply(V3(s, 0, 0)), y: q.apply(V3(0, s, 0)), z: q.apply(V3(0, 0, s)), at: p) } }

/// A square of cloth that is dragged, dropped, lain on and worn. base/cloth.js of the web version, and more at home on a body.
public struct Cloth: Sendable {
    /// So many points along each edge.
    public static let n = 13
    /// Corner by corner, row by row: which are triangles. Seen from above counter-clockwise.
    public static let indices: [UInt32] = (0..<(n - 1)).flatMap { j in (0..<(n - 1)).flatMap { i -> [UInt32] in let a = UInt32(j * n + i), b = a + 1, c = a + UInt32(n), d = c + 1; return [a, c, b, b, c, d] } }
    /// Where on the cloth a corner is, 0 to 1 across and along: for stripes and a hem.
    public static let marks: [SIMD2<Float>] = (0..<(n * n)).map { SIMD2(Float($0 % n) / Float(n - 1), Float($0 / n) / Float(n - 1)) }
    private(set) var p: [V3], o: [V3]
    let d: Double
    /// Which points somebody holds, and where.
    var pins: [(i: Int, at: V3)] = []
    private var rest = 0.0
    /// Hands have it, so that it catches on nobody.
    private var lifted = false

    init(size: Double, at: V3, turned a: Double, _ ground: Ground) {
        d = size / Double(Self.n - 1); p = []; let c = cos(a), s = sin(a), m = Double(Self.n - 1) / 2
        for j in 0..<Self.n { for i in 0..<Self.n { let u = (Double(i) - m) * d * 0.93, v = (Double(j) - m) * d * 0.93, x = at.x + u * c + v * s, z = at.z - u * s + v * c; p.append(V3(x, ground.y(x, z) + 0.02 + 0.05 * size * (1 + sin(u / size * 15 + 1) * cos(v / size * 11)) * 0.5, z)) } }
        o = p
    }
    public var middle: V3 { p[Self.n * Self.n / 2] }
    /// For a buffer: where each corner is, and which way it looks. Draw both sides.
    public var corners: [Seen.Place] {
        let n = Self.n; func at(_ i: Int, _ j: Int) -> V3 { p[min(n - 1, max(0, j)) * n + min(n - 1, max(0, i))] }
        return (0..<(n * n)).map { k in let i = k % n, j = k / n, q = p[k], o = normalize(cross(at(i, j + 1) - at(i, j - 1), at(i + 1, j) - at(i - 1, j))); return Seen.Place(x: Float(q.x), y: Float(q.y), z: Float(q.z), nx: Float(o.x), ny: Float(o.y), nz: Float(o.z)) }
    }
    /// The point nearest to there; `edge`: one of its rim, where one gets hold of it.
    func nearest(_ q: V3, edge: Bool = false) -> Int { let n = Self.n; return p.indices.filter { !edge || $0 % n == 0 || $0 % n == n - 1 || $0 / n == 0 || $0 / n == n - 1 }.min { let a = p[$0] - q, b = p[$1] - q; return dot(a, a) < dot(b, b) }! }

    mutating func step(_ dt: Double, wind: SIMD2<Double>, balls: [SIMD4<Double>], _ ground: Ground) {
        let balls = lifted ? [] : balls; lifted = false; let n = Self.n, thick = d * 0.16, near = balls.filter { b in let c = V3(b.x, b.y, b.z), q = c - middle; return dot(q, q) < (b.w + d * Double(n)) * (b.w + d * Double(n)) }; if pins.isEmpty && rest > 1.5 && near.isEmpty { return }
        let h = min(dt, 1 / 30) / 3, most = d * 0.9; var moved = 0.0, floor = p.map { ground.y($0.x, $0.z) + 0.012 }
        for _ in 0..<3 {
            for k in p.indices {
                let low = p[k].y - floor[k] < thick * 1.6; var v = (p[k] - o[k]) * (low ? 0.72 : 0.985); let l = length(v); if l > most { v *= most / l }; o[k] = p[k]; p[k] += v; p[k].y -= 8 * h * h; if !low { p[k].x += wind.x * h * h * 7; p[k].z += wind.y * h * h * 7 }; moved = max(moved, l)
            }
            func tie(_ a: Int, _ b: Int, _ l: Double, _ soft: Double) { let v = p[b] - p[a], q = length(v); if q < 1e-9 || (soft < 1 && q > l) { return }; let m = v * ((q - l) / q * 0.5 * min(1, soft)); p[a] += m; p[b] -= m }
            for _ in 0..<5 {
                for j in 0..<n { for i in 0..<n {
                    let k = j * n + i; if i < n - 1 { tie(k, k + 1, d, 1) }; if j < n - 1 { tie(k, k + n, d, 1) }
                    if i < n - 1 && j < n - 1 { diagonal(k, k + n + 1); diagonal(k + 1, k + n) }; if i < n - 2 { tie(k, k + 2, d * 1.7, 0.12) }; if j < n - 2 { tie(k, k + 2 * n, d * 1.7, 0.12) }
                } }
                for k in p.indices {
                    // Who steps on it stands on it, and doesn't push it along.
                    let lies = p[k].y - floor[k] < thick * 1.6; for b in near { let c = V3(b.x, b.y, b.z), v = p[k] - c; if lies && v.y < 0 { continue }; let r = b.w + thick, q = dot(v, v); if q < r * r { if pins.isEmpty && v.y < 0 && p[k].y - floor[k] < b.w * 0.6 { /* a crease under a belly is pressed flat, and not pushed along before it */ p[k].y = max(floor[k], p[k].y - 2 * h); o[k] = p[k]; continue }; p[k] = c + v * (r / (q + 1e-9).squareRoot()); /* it holds while it is slow, and slides once it is quick */ o[k] = lerp(o[k], p[k], mix(0.96, 0.4, smooth(0.004, 0.03, length(p[k] - o[k]) / d))) } }
                    if p[k].y < floor[k] { p[k].y = floor[k] }
                }
                for q in pins { p[q.i] = q.at }
            }
            floor = p.map { ground.y($0.x, $0.z) + 0.012 }
        }
        rest = moved < d * 0.006 ? rest + dt : 0
    }
    private mutating func diagonal(_ a: Int, _ b: Int) { let v = p[b] - p[a], q = length(v), l = d * 1.414; if q < 1e-9 { return }; let m = v * ((q - l) / q * 0.22); p[a] += m; p[b] -= m }
    /// All of it flies there in a bow, about so high, and the air holds it back.
    mutating func toss(to q: V3, high: Double) { let up = (16 * high).squareRoot(), T = up / 4, air = 2.7, d = q - middle, v = V3(d.x, 0, d.z) * (air / (1 - exp(-air * T))) + UP * (up + 2.5 * T); for k in p.indices { o[k] = p[k] - v / 180 }; rest = 0 }
    /// Takes it up and lets it hang in the air over somebody, as hands do that wrap somebody up.
    mutating func spread(over c: V3, along f: V3, high: Double, _ k: Double) {
        let n = Self.n, m = Double(n - 1) / 2, x = cross(UP, f); for q in p.indices { let u = (Double(q % n) - m) * d * 0.96, v = (Double(q / n) - m) * d * 0.96, to = c + x * u + f * v + UP * (high - 0.25 * (u * u + v * v) / (d * Double(n))); p[q] = lerp(p[q], to, k); o[q] = p[q] }; rest = 0; lifted = true
    }
}
