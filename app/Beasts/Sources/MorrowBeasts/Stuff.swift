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

    /// A cloth that hangs somewhere already, by all of its corners, row by row.
    public init(_ id: Int, hangs p: [V3], size: Double, _ ground: Ground) { self.init(id, .cloth, at: p[p.count / 2], size: size, ground); cloth!.hangs(p) }

    /// From its mesh, which is about as large as 1, to the world. Food gets smaller as it is eaten. Not for cloth, which has its corners.
    public var place: Rows { Rows(Bone(at: at, turned, size * (kind == .food ? much > 0.01 ? mix(0.35, 1, much) : 0 : 1))) }
    /// The same in two: how it is turned (x, y, z, w), and how large it is by now.
    public var turn: SIMD4<Double> { turned.v }
    public var shown: Double { size * (kind == .food ? much > 0.01 ? mix(0.35, 1, much) : 0 : 1) }
    /// How far off it is along a ray from somebody's eye, such as through a finger: nil if that misses it. Only for cloth, so that a blanket can be taken off whoever has it on (`Beast.unwrap`).
    public func hit(from eye: V3, along way: V3) -> Double? {
        guard let p = cloth?.p else { return nil }; var best: Double?; for t in stride(from: 0, to: Cloth.indices.count, by: 3) { let a = p[Int(Cloth.indices[t])], u = p[Int(Cloth.indices[t + 1])] - a, v = p[Int(Cloth.indices[t + 2])] - a, h = cross(way, v), k = dot(u, h); if abs(k) < 1e-12 { continue }; /* a little over its edges, or a ray could slip through a seam */ let s = eye - a, x = dot(s, h) / k, e = 1e-6; if x < -e || x > 1 + e { continue }; let q = cross(s, u), y = dot(way, q) / k; if y < -e || x + y > 1 + e { continue }; let l = dot(v, q) / k; if l > 0, l < best ?? 1e18 { best = l } }; return best
    }
    /// A blanket becomes as large as it is for whoever it is for (`Grown.blanket`), little by little: so it is neither a tent over somebody small, nor a rag on somebody large.
    public mutating func fits(_ half: Double, _ dt: Double) { guard cloth != nil, cloth?.isWorn != true else { return }; size += (half - size) * (1 - exp(-3.5 * dt)); cloth!.resize(2 * size) }
    // A finger. It takes something, goes somewhere with it, and lets go. Cloth hangs from there by the corner that was taken; anything else is simply where the finger is.

    /// A finger takes it there: cloth at the corner or the place of its edge that is nearest. Whoever has it on or in their mouth notices.
    public mutating func take(at p: V3) { if cloth != nil { cloth!.take(p) }; finger = p; fingered = p; speed = .zero }
    /// The finger goes there. Ask for it in every picture, also if it rests. Once `finger` is nil although nobody called `drop`, somebody has pulled it out of the hand.
    public mutating func move(to p: V3) { if finger != nil { finger = p } }
    /// It lets go. What is light flies on as fast as the finger was. Cloth that is over somebody then is laid over them (`Beast.step` does that).
    public mutating func drop() { guard finger != nil else { return }; finger = nil; if cloth != nil { cloth!.from = cloth!.finger?.at; cloth!.finger = nil; cloth!.dropped = true } else { let l = length(speed); if l > 6 { speed *= 6 / l }; thrown = l > 1 } }
    /// It flies because a finger has thrown it, and has hit somebody there.
    var thrown = false
    /// Somebody has their mouth at it, and eats.
    var eaten = false
    var bumped: V3?
    /// Where a finger has it, if one does.
    public private(set) var finger: V3?
    private var fingered = V3.zero
    /// How hard whoever has the other end pulls at it now, 0 to 1: for a tap that one feels.
    public internal(set) var tug = 0.0
    /// The finger takes it along, before anybody else does something with it.
    mutating func follow(_ dt: Double) {
        guard let f = finger else { return }; let v = (f - fingered) / max(dt, 1e-3); speed = lerp(speed, v, 1 - exp(-dt * 18)); fingered = f; if cloth != nil { cloth!.move(f, dt) }
    }

    /// How high it is at a place, for whoever stands on it.
    func top(_ x: Double, _ z: Double, _ ground: Ground) -> Double { let d = hypot(x - at.x, z - at.z), g = ground.y(x, z); return d > size * 1.3 ? g : max(g, mix(g, ground.y(at.x, at.z) + high, smooth(size * 1.18, size * 0.86, d))) }

    /// Time goes by for everything that nobody holds. bodies: who cloth lies on (`Beast.balls`). tubes: who everything else runs into (`Beast.tubes`): nothing goes through them (Solid.swift).
    public static func step(_ all: inout [Stuff], _ dt: Double, _ t: Double, wind: SIMD2<Double> = .zero, bodies: [SIMD4<Double>] = [], tubes: [Tube] = [], _ ground: Ground) {
        for i in all.indices {
            all[i].follow(dt); if all[i].cloth?.isWorn == true { all[i].at = all[i].cloth!.middle; continue }; if all[i].cloth != nil { all[i].cloth!.step(dt, wind: wind, balls: bodies, ground); all[i].at = all[i].cloth!.middle; if all[i].cloth!.pins.isEmpty { all[i].held = false; all[i].tug = 0 }; all[i].cloth!.dropped = false; continue }
            if let f = all[i].finger, !all[i].held { all[i].slides(to: f, tubes, ground) }; if all[i].held || all[i].finger != nil { continue }
            switch all[i].kind {
            case .ball, .food:
                var o = all[i]; let r = o.round; o.bumped = nil; let near = tubes, bitten = o.eaten; o.eaten = false; if !near.isEmpty { o.givesWay(dt, near, ground, bitten: bitten) }; o.speed.y -= 9 * dt; o.flies(dt, bitten ? [] : near, ground); if length(o.speed) < 0.5 { o.thrown = false }; let y = ground.y(o.at.x, o.at.z) + r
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
    /// How far it is from one corner to the next, across and along. Whoever puts it on makes it their size.
    private(set) var d: Double, e: Double
    /// Somebody has it on, and lays it anew in every picture.
    public private(set) var isWorn = false
    /// The corner that a finger has, and where that is by now: a cloth comes after a finger as quickly as it can without tearing. And a finger has just let go of it.
    var finger: (i: Int, at: V3)?, dropped = false
    /// Which points somebody holds, and where.
    var pins: [(i: Int, at: V3)] = []
    private var rest = 0.0
    /// How long ago somebody last did something with it.
    private var stirred = 0.0
    /// How firmly its threads hold: on a body it lies as that is, and when it comes off it finds its own shape within half a second and not at once.
    private var firm = 1.0
    /// Hands have it, so that it catches on nobody.
    private var lifted = false
    /// For so long it catches on nobody, because it has just come off them.
    var free = 0.0

    init(size: Double, at: V3, turned a: Double, _ ground: Ground) {
        d = size / Double(Self.n - 1); e = d; p = []; let c = cos(a), s = sin(a), m = Double(Self.n - 1) / 2
        for j in 0..<Self.n { for i in 0..<Self.n { let u = (Double(i) - m) * d * 0.93, v = (Double(j) - m) * d * 0.93, x = at.x + u * c + v * s, z = at.z - u * s + v * c; p.append(V3(x, ground.y(x, z) + 0.02 + 0.05 * size * (1 + sin(u / size * 15 + 1) * cos(v / size * 11)) * 0.5, z)) } }
        o = p
    }
    public var middle: V3 { p[Self.n * Self.n / 2] }
    public var points: [V3] { p }
    mutating func resize(_ side: Double) { d = side / Double(Self.n - 1); e = d; rest = 0 }
    mutating func hangs(_ q: [V3]) { if q.count == p.count { p = q; o = q; rest = 0; stirred = 0 } }
    /// For a buffer: where each corner is, and which way it looks. Draw both sides.
    public var corners: [Seen.Place] {
        let n = Self.n; func at(_ i: Int, _ j: Int) -> V3 { p[min(n - 1, max(0, j)) * n + min(n - 1, max(0, i))] }
        return (0..<(n * n)).map { k in let i = k % n, j = k / n, q = p[k], o = normalize(cross(at(i, j + 1) - at(i, j - 1), at(i + 1, j) - at(i - 1, j))); return Seen.Place(x: Float(q.x), y: Float(q.y), z: Float(q.z), nx: Float(o.x), ny: Float(o.y), nz: Float(o.z)) }
    }
    /// The point nearest to there; `edge`: one of its rim, where one gets hold of it.
    func nearest(_ q: V3, edge: Bool = false) -> Int { let n = Self.n; return p.indices.filter { !edge || $0 % n == 0 || $0 % n == n - 1 || $0 / n == 0 || $0 / n == n - 1 }.min { let a = p[$0] - q, b = p[$1] - q; return dot(a, a) < dot(b, b) }! }

    /// A finger gets hold of it: at a corner if that is near, or else at its edge. In its middle it would hang like a ghost.
    mutating func take(_ q: V3) { let n = Self.n, c = [0, n - 1, n * (n - 1), n * n - 1].min { length(p[$0] - q) < length(p[$1] - q) }!, r = nearest(q, edge: true); let i = length(p[c] - q) < length(p[r] - q) + 3 * max(d, e) ? c : r; finger = (i, p[i]); dropped = false; rest = 0 }
    /// The end of it that drags: the corner farthest from the finger.
    /// Where it was let go.
    var from: V3?
    var trail: V3 { let n = Self.n, f = finger?.at ?? middle; return [0, n - 1, n * n - n, n * n - 1].map { p[$0] }.max { length($0 - f) < length($1 - f) }! }
    mutating func move(_ q: V3, _ dt: Double) { guard let f = finger else { return }; let v = q - f.at, l = length(v), most = 5 * dt * max(1, l / 0.25); finger!.at = l > most ? f.at + v * (most / l) : q; rest = 0 }
    /// How far the finger pulls away from whoever holds the other end: how much farther that is than it is long, as a part of a corner's size, and which way.
    var pull: (much: Double, way: V3) { guard let f = finger, let q = pins.first else { return (0, .zero) }; let n = Self.n, a = SIMD2(Double(f.i % n), Double(f.i / n)), b = SIMD2(Double(q.i % n), Double(q.i / n)), long = hypot((a.x - b.x) * d, (a.y - b.y) * e), v = f.at - q.at, l = length(v); return (clamp((l - 0.9 * long) / max(0.15 * long, d)), l > 1e-6 ? v / l : .zero) }

    /// It lies there, on somebody, with so much from one corner to the next.
    mutating func worn(_ q: [V3], _ cell: SIMD2<Double>) { o = isWorn ? p : q; p = q; d = cell.x; e = cell.y; pins = []; isWorn = true; rest = 0 }
    /// Nobody has it on any more.
    mutating func lies() { isWorn = false; stirred = 0; firm = finger == nil ? 0.02 : 0.6; for k in p.indices { let v = p[k] - o[k], l = length(v); o[k] = p[k] - v * min(1, 0.02 / max(l, 1e-6)) * 0.3 }; rest = 0 }

    mutating func step(_ dt: Double, wind: SIMD2<Double>, balls: [SIMD4<Double>], _ ground: Ground) {
        let balls = lifted || free > 0 ? [] : balls; lifted = false; free -= dt; firm = min(1, firm * exp(dt * 9)); let n = Self.n, e = self.e, thick = min(d, e) * 0.16, near = balls.filter { b in let c = V3(b.x, b.y, b.z), q = c - middle; return dot(q, q) < (b.w + d * Double(n)) * (b.w + d * Double(n)) }; if pins.isEmpty && finger == nil && rest > 1.5 && near.isEmpty { return }; stirred = finger != nil || !pins.isEmpty ? 0 : stirred + dt; if stirred < 4 { keepApart(smooth(4, 2, stirred) * firm) }
        let h = min(dt, 1 / 30) / 3, most = d * 0.9; let air = mix(0.985, 0.75, smooth(4, 7, stirred)); var moved = 0.0, floor = p.map { ground.y($0.x, $0.z) + 0.012 }
        for _ in 0..<3 {
            for k in p.indices {
                let low = p[k].y - floor[k] < thick * 1.6; var v = (p[k] - o[k]) * (low ? 0.72 : air); let l = length(v); if l > most { v *= most / l }; o[k] = p[k]; p[k] += v; p[k].y -= 8 * h * h; if !low { p[k].x += wind.x * h * h * 7; p[k].z += wind.y * h * h * 7 }; moved = max(moved, l)
            }
            func tie(_ a: Int, _ b: Int, _ l: Double, _ soft: Double) { let v = p[b] - p[a], q = length(v); if q < 1e-9 || (soft < 1 && q > l) { return }; let m = v * ((q - l) / q * 0.5 * min(1, soft) * firm); p[a] += m; p[b] -= m }
            for _ in 0..<5 {
                for j in 0..<n { for i in 0..<n {
                    let k = j * n + i; if i < n - 1 { tie(k, k + 1, d, 1) }; if j < n - 1 { tie(k, k + n, e, 1) }
                    if i < n - 1 && j < n - 1 { diagonal(k, k + n + 1); diagonal(k + 1, k + n) }; if i < n - 2 { tie(k, k + 2, d * 1.7, 0.12) }; if j < n - 2 { tie(k, k + 2 * n, e * 1.7, 0.12) }
                } }
                for k in p.indices {
                    // Who steps on it stands on it, and doesn't push it along.
                    let lies = p[k].y - floor[k] < thick * 1.6; for b in near { let c = V3(b.x, b.y, b.z), v = p[k] - c; if lies && v.y < 0 { continue }; let r = b.w + thick, q = dot(v, v); if q < r * r { if pins.isEmpty && v.y < 0 && p[k].y - floor[k] < b.w * 0.6 { /* a crease under a belly is pressed flat, and not pushed along before it */ p[k].y = max(floor[k], p[k].y - 2 * h); o[k] = p[k]; continue }; /* it holds while it is slow, and slides once it is quick */ let quick = smooth(0.004, 0.03, length(p[k] - o[k]) / d), u = v + (o[k] - p[k]) * (0.9 * (1 - quick)); p[k] = c + u * (r / max(1e-6, length(u))); o[k] = lerp(o[k], p[k], mix(1, 0.4, quick)) } }
                    if p[k].y < floor[k] { p[k].y = floor[k] }
                }
                for q in pins { p[q.i] = V3(q.at.x, max(q.at.y, floor[q.i]), q.at.z) }; if let f = finger { p[f.i] = V3(f.at.x, max(f.at.y, floor[f.i]), f.at.z) }
            }
            floor = p.map { ground.y($0.x, $0.z) + 0.012 }
        }
        rest = moved < d * 0.006 ? rest + dt : 0; if moved > d * 0.12 { stirred = min(stirred, 1) }
    }
    /// Two places of it that aren't neighbors don't get into each other, or its folds would flicker.
    private mutating func keepApart(_ much: Double) {
        let n = Self.n, least = min(d, e) * 0.45
        // Along one side only, in order: whoever plays the same again sees the same.
        let l = p.indices.sorted { p[$0].x != p[$1].x ? p[$0].x < p[$1].x : $0 < $1 }; for a in l.indices { let i = l[a]; var b = a + 1; while b < l.count, p[l[b]].x - p[i].x < least { let j = l[b]; b += 1; if abs(i % n - j % n) < 2 && abs(i / n - j / n) < 2 { continue }; let v = p[j] - p[i], q = length(v); if q >= least { continue }; let m = (q > 1e-6 ? v / q : UP) * ((least - q) * 0.2 * much); p[i] -= m; p[j] += m; o[i] -= m; o[j] += m } }
    }
    private mutating func diagonal(_ a: Int, _ b: Int) { let v = p[b] - p[a], q = length(v), l = hypot(d, e); if q < 1e-9 { return }; let m = v * ((q - l) / q * 0.22 * firm); p[a] += m; p[b] -= m }
    /// All of it flies there in a bow, about so high, and the air holds it back.
    mutating func toss(to q: V3, high: Double) { let up = (16 * high).squareRoot(), T = up / 4, air = 2.7, d = q - middle, v = V3(d.x, 0, d.z) * (air / (1 - exp(-air * T))) + UP * (up + 2.5 * T); for k in p.indices { o[k] = p[k] - v / 180 }; rest = 0; stirred = 0 }
    /// Takes it up and lets it hang in the air over somebody, as hands do that wrap somebody up.
    mutating func spread(over c: V3, along f: V3, high: Double, _ k: Double, _ cell: SIMD2<Double>? = nil) {
        if let cell { d += (cell.x - d) * k; e += (cell.y - e) * k }; isWorn = false; firm = 1; let n = Self.n, m = Double(n - 1) / 2, x = cross(UP, f); for q in p.indices { let u = (Double(q % n) - m) * d * 0.96, v = (m - Double(q / n)) * e * 0.96, to = c + x * u + f * v + UP * (high - 0.25 * (u * u + v * v) / (max(d, e) * Double(n))); p[q] = lerp(p[q], to, k); o[q] = p[q] }; rest = 0; stirred = 0; lifted = true
    }
}
