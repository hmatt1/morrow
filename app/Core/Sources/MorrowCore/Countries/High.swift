// 10 High meadow. An island of rock with flowers on it, in a white sea of clouds, and other islands nobody has been to. What happens there: cloud.
//
// The cloud rises over the edge and takes everything except whoever lives here. Who is afraid is hidden by it. Who isn't meets somebody there: their own
// shadow, as large as a hill, with rings of light round its head. It does all that they do. It is a shadow in the plainest sense: whoever lives here is
// drawn once more into a shadow map, with our eye in place of the sun, and the cloud's shader reads that (`Setting.Drawn.outline`).
import Foundation

/// What the high meadow's shaders are told. In memory as the struct of the same name in Morrow/Countries/High.metal; a test compares the two.
struct HighTold: Sendable {
    var pond: Pond
    /// Where on the sea of clouds the light ends on each, how far it has risen, and how much there is of the large one.
    var sea_mist_giant = F4.zero
    /// How far the sea has gone. The room it leaves round whoever is there, and how high it stands behind them, in the last two.
    var go = F4.zero, back = F4.zero
    /// The large one: where it stands and how large its picture is; the way across it; and its head in that, with how large.
    var giant = F4.zero, right = F4.zero, head = F4.zero
    var rock = F4.zero, rock2 = F4.zero, rock3 = F4.zero, rock4 = F4.zero, petal = F4.zero, petal2 = F4.zero, gold = F4.zero, gold2 = F4.zero, pale = F4.zero, pale2 = F4.zero, heart = F4.zero, deep = F4.zero
    var halo = F4.zero, halo2 = F4.zero, big = F4.zero, big2 = F4.zero
}

struct High: Scenery {
    static let level = -2.5, pool = (x: 2.05, z: 0.75), middle = (x: 0.5, z: 1.2)
    /// How far the edge of our island is from its middle, in a direction: 0 is towards +z. `edge_of` in High.metal says the same.
    static func edge(_ a: Double) -> Double { 6.5 + 0.9 * sin(a * 2 + 0.9) + 0.55 * sin(a * 3 + 2.1) + 0.3 * sin(a * 7 + 0.4) + 0.15 * sin(a * 13 + 1) + 0.07 * sin(a * 29) }
    /// How far inside the edge a place is.
    static func inside(_ x: Double, _ z: Double) -> Double { let a = x - middle.x, b = z - middle.z; return edge(atan2(a, b)) - (a * a + b * b).squareRoot() }

    /// The cloud: how long it still stays, how far it has risen and how quickly, and how much of the large one there is.
    private(set) var left = 0.0, up = 0.0, giant = 0.0
    private var quick = 0.0, go = (x: 0.0, z: 0.0), rings = Rings(), birds: Flock, motes = Motes(14, fall: 0.02, reach: 5, high: 2), drip = 0.4, looksOver = false, sees: V3?
    /// Whether life says that the clouds have risen. Nil: it hasn't said anything yet.
    private var risen: Bool?
    /// As it was in the web version, for one moment.
    private var still: [String: [Double]]?
    /// One cloud that comes up to a finger: where, how broad, how high it gets, how far it has come, and for how long it still stays.
    private var lump = (x: 0.0, z: 0.0, r: 1.0, high: 0.0, up: Spring(hz: 1.1, damp: 0.5), stays: 0.0, mine: false)
    private(set) var asked = false
    /// How high it stands over the sea now.
    var lifted: Double { lump.high * lump.up.x }
    /// The sea beside the island: only what a finger can reach, and nothing where the meadow is before it.
    func wall(_ o: V3, _ d: V3, _ land: Land) -> Upright? {
        guard d.y < -0.02, up < 0.5 else { return nil }; var t = 0.6
        while t < 75 { let q = o + d * t; if Self.inside(q.x, q.z) > 0 { if q.y < land.y(q.x, q.z) { return nil } } else if q.y < -1.7 { return Upright(at: q, kind: .cloud, bits: 0) }; t += 0.12 + t * 0.012 }
        return nil
    }
    /// A cloud comes up to the finger, over the edge if it is near that. Touched once more while one is there, all of them come, and life is told.
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        let i = Self.inside(p.x, p.z); asked = on == .wall && lump.stays > 0 && lump.mine; guard on == .wall || on == .ground && i < 1 else { return }
        let b = atan2(p.x - Self.middle.x, p.z - Self.middle.z), e = Self.edge(b) + 4.2, near = i > -4.2, x = near ? Self.middle.x + sin(b) * e : p.x, z = near ? Self.middle.z + cos(b) * e : p.z, far = length(V3(x - a.eye.at.x, 0, z - a.eye.at.z))
        if lump.up.x < 0.1 || hypot(x - lump.x, z - lump.z) > lump.r { lump.up.x = 0; lump.up.v = 2 }; lump.x = x; lump.z = z; lump.r = max(1.3, 0.13 * far); lump.high = (near ? 2.3 : 1.4) + 0.1 * far; lump.stays = 4; lump.mine = true
    }
    /// One cloud puts its head up, and sinks again.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        guard up < 0.05, lump.up.x < 0.05, let w = s.first(turn, [(0.3, 0.5), (0.72, 0.53), (0.5, 0.48), (0.2, 0.55), (0.85, 0.5)], { wall(s.eye, $0, a.land) }) else { return nil }; down(w.at, on: .wall, a); asked = false; lump.mine = false; lump.high *= 0.85; lump.r *= 0.75; lump.stays = 1.8; return Sign(at: w.at, kind: .cloud)
    }
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { guard thing == World.wall, asked else { return false }; asked = false; left = 15; return true }

    func moving(_ a: Around) -> [Moving] { birds.moving }
    private var islands = Seldom(), crag = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "flock": birds.startle(); return true
        case "high_away": // a stone falls off another island, and the cloud under it jumps
            guard islands.comes() else { return false }; gives.append(Thrown(q.at, .stone, [Answers.Part(.chip, .falls, 1, 0.06, quick: 0.8), Answers.Part(.chip, .falls, 5, 0.022, late: 0.1), Answers.Part(.wings, .flies, 2, 0.07, .beast, wide: 0.25, late: 0.2)]))
            if up < 0.05 { down(V3(q.at.x, Self.level, q.at.z), on: .wall, a); lump.mine = false; lump.stays = 1.8 }; asked = false; return true
        case "high_rock" where hypot(q.at.x + 3.1, q.at.z + 2.9) < 1.8: // somebody lives in the crag
            guard crag.comes() else { return false }; gives.append(Thrown(q.at, .stone, [Answers.Part(.eyes, .looks, 1, 0.06, .pale, wide: 0, late: 0.3), Answers.Part(.chip, .falls, 3, 0.016)])); return true
        default: return false
        }
    }
    init(_ r: inout Chance) { birds = Flock(5, high: (1.2, 4.5), away: 15, &r) }
    var mist: Double { still?["cloud"]?[0] ?? smooth(0, 1, up) }

    mutating func stand(_ here: [String: [[Double]]]) {
        still = here.compactMapValues(\.first); giant = still?["cloud"]?[1] ?? 0; if let g = still?["go"] { go = (g[0], g[1]) }
        rings.stand(here["rings"] ?? []); birds.stand(here["birds"] ?? []); motes.stand(here["motes"] ?? [])
    }
    mutating func step(_ a: Around) {
        let dt = a.dt, want = max(left > 0 || risen == true ? 1 : 0, a.fear > 0.5 ? 0.86 : 0.2 * (a.cradle?.held ?? 0)); left = max(0, left - dt); quick += ((want - up) * 1.3 - quick * 1.9) * dt; up = clamp(up + quick * dt, 0, 1.05); if up < 0.003, want == 0 { up = 0 }
        // It looks over the edge when somebody taps an egg. Whoever is afraid is only hidden: then there is nobody else in it.
        let see = (left > 1.5 || risen == true) && a.fear < 0.25 && up > 0.72; giant += ((see ? 1 : 0) - giant) * (1 - exp(-dt * (see ? 1.1 : 2.4))); if giant < 0.01 { giant = 0 }
        lump.stays = max(0, lump.stays - dt); lump.up.step(dt, lump.stays > 0 ? 1 : 0); if lump.stays == 0, abs(lump.up.x) < 0.003, abs(lump.up.v) < 0.01 { lump.up.set(0) }
        go.x += a.wind.way.x * dt * 0.34; go.z += a.wind.way.z * dt * 0.34; birds.step(a); motes.step(a); rings.step(dt); drip -= dt
        if drip < 0 {
            drip = 0.46; func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
            if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.6) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * a.nose, a.at.z + cos(a.heading) * a.nose, 0.5) }
        }
        looksOver = a.doing == nil && a.speed < 0.1 && Self.inside(a.at.x, a.at.z) < 2.3; let us = a.us; sees = giant > 0.5 ? V3(a.at.x - sin(us) * 10, a.at.y + a.size * 2, a.at.z - cos(us) * 10) : looksOver ? V3(a.at.x - sin(us) * 30, a.at.y, a.at.z - cos(us) * 30) : nil
    }
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard (x - Self.pool.x) * (x - Self.pool.x) + (z - Self.pool.z) * (z - Self.pool.z) < 0.49 else { return false }; rings.add(x, z, k); return true }
    mutating func happen(at p: V3, way: Double?, _ a: Around) { left = 15 }
    /// It rises and stays for as long as life says. If it was there before anybody looked, it is there already.
    mutating func hear(_ signal: String, _ level: Double) { guard signal == "Signal_Cloud" else { return }; let now = level > 0.1; if now, risen == nil { up = 1 }; risen = now }
    /// To meet somebody as large as a hill, or to look over the edge.
    var news: String? { giant > 0.5 ? "Action_GreetTheGiant" : looksOver ? "PlaceKind_MeadowEdge" : nil }
    var sight: V3? { sees }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; func flat(_ v: V3) -> V3 { normalize(V3(v.x, 0, v.z)) }
        let m = mist, s = a.size * 0.7, right = flat(a.eye.right), back = flat(a.eye.back)
        // Its air comes near, and distance turns into cloud.
        f.air_clouds.y = Float(mix(c.air[1], 0.05, m)); if still == nil { f.air_clouds.x = Float(mix(c.air[0], length(a.eye.at - a.at) + s * 1.3, m)) }
        let cloud = c.color("cloud2", a.hour) + (c.color("cloud", a.hour) - c.color("cloud2", a.hour)) * 0.42, far = c.color("far", a.hour); f.hour.far = row(far + (cloud - far) * (m * 0.8), 1)
        if m >= 0.97 { d.hides = ["high_away"]; f.center.y = -9999 } // and the clouds of the sky go far down
        // The large one. Its picture is so broad that whoever it is has room in it from nose to tail, and stands in the cloud almost three times as large.
        let wide = max(1.2, a.size * 2.6, a.nose * 4), ahead = V3(sin(a.heading), 0, cos(a.heading)), head = a.at + ahead * (a.nose * 0.75), at = a.at + (head - a.at) * 0.45, y0 = a.land.y(a.at.x, a.at.z); var g = still?["giant"].map { F4(SIMD4($0)) }, r = still?["right"].map { F4(SIMD4($0)) }, h = still?["head"].map { F4(SIMD4($0)) }
        var mid = at, broad = wide
        if g == nil, let q = a.head { // as it is: all of it is in the picture of it, and its head is in ours, below the words, however long they are
            let to = V3(q.x, q.y, q.z), D = length(a.eye.at - a.at) + (1.5 + s * 1.5) * 1.1, c = a.eye.at - a.eye.back * D, high = a.eye.half * D, off = high * a.eye.aspect; mid = a.at; broad = max(1.2, a.reach * 2)
            let k = clamp((c.y + high * 0.5 - y0) / max(0.1, to.y - y0), 1.5, 2.8), x = dot(to - mid, right), from = dot(mid, right), view = dot(c, right), goal = clamp(from + x * k, view - off * 0.36, view + off * 0.36)
            g = row(V3(mid.x, y0 - 0.1, mid.z) + right * (goal - x * k - from), broad * k); r = row(right, 0); h = F4(Float(x / broad), Float((to.y - y0 + 0.02) / broad), Float(max(0.06, min(q.w * 1.3, off * 0.33 / k)) / broad), 0) // the rings are never broader than the picture
        }
        if g == nil { g = row(V3(at.x, y0 - 0.1, at.z) + right * (s * 0.45), wide * 2.8); r = row(right, 0); h = F4(Float(dot(head - at, right) / wide), Float(a.size * 0.66 / wide), Float(max(0.1, 0.3 * s / wide * 1.35)), 0) }
        if giant > 0.01 { var o = f; o.to_own = Columns(.outline(at: V3(mid.x, y0 - 0.02, mid.z), right: right, back: back, size: broad)); d.outline = o }
        d.told = Setting.rows(HighTold(pond: Pond(wind: 0.5, clear: 0, glow: c.color("water2", a.hour), rings, a.eye, 0), sea_mist_giant: F4(Float(c.number("sea", a.hour)), Float(m), Float(giant), 0), go: F4(Float(go.x), Float(go.z), 0, 0),
            back: F4(0, 0, Float(still?["back"]?[2] ?? 1.5 + s * 1.5), Float(still?["back"]?[3] ?? 1.6 + s * 3.4)), giant: g!, right: r!, head: h!, rock: color("rock"), rock2: color("rock2"), rock3: color("rock3"), rock4: color("rock4"), petal: color("petal"), petal2: color("petal2"),
            gold: color("gold"), gold2: color("gold2"), pale: color("pale"), pale2: color("pale2"), heart: color("heart"), deep: color("deep"), halo: color("halo"), halo2: color("halo2"), big: color("big"), big2: color("big2")))
        d.lists = [motes.drawn(c.color("pale", a.hour), a.eye.at), birds.drawn(c.color("rock2", a.hour)), puffs(a.t)]
    }
    /// The balls of the one cloud: a broad foot, and fewer and smaller ones the higher up. Each gets there a little later than the one below it.
    private static let balls: [(x: Double, y: Double, z: Double, r: Double)] = [(0, 0, 0, 0.72), (0.72, -0.08, 0.1, 0.56), (-0.74, -0.06, 0.06, 0.58), (0.25, -0.05, 0.66, 0.54), (-0.35, -0.08, -0.62, 0.52), (1.25, -0.16, -0.1, 0.38), (-1.28, -0.15, 0.1, 0.4), (0.34, 0.42, 0.12, 0.54), (-0.36, 0.38, 0.14, 0.52), (0.02, 0.45, -0.3, 0.5), (0.78, 0.3, 0.16, 0.36), (-0.84, 0.26, 0.1, 0.36), (0.1, 0.8, 0.05, 0.46), (-0.3, 0.76, 0.02, 0.33), (0.44, 0.74, 0.0, 0.3)]
    private func puffs(_ t: Double) -> [F4] {
        guard lump.up.x > 0.004, up < 0.9 else { return [] }; return Self.balls.enumerated().map { i, b in
            let k = Double(i), s = lump.up.x * (1 - 0.12 * b.y) + (lump.up.x < 0.9 ? -0.1 * b.y : 0), r = lump.r * b.r * smooth(0, 0.35, lump.up.x) * (1 + 0.03 * sin(t * 1.1 + k * 1.7)); return row(V3(lump.x + b.x * lump.r, Self.level - 0.35 * lump.r + (lump.high + 0.1 * lump.r) * s * (0.55 + 0.45 * b.y) + b.y * lump.r * 0.25, lump.z + b.z * lump.r), max(0, r))
        }
    }
}

extension Matrix {
    /// Into a square picture of something that stands there, as one sees it from far away: its foot at the lower edge, and as broad as high.
    static func outline(at p: V3, right r: V3, back b: V3, size: Double) -> Matrix {
        let k = 2 / size; return Matrix([r.x * k, 0, -b.x / 60, 0], [0, k, 0, 0], [r.z * k, 0, -b.z / 60, 0], [-dot(p, r) * k, -p.y * k - 1, (20 + dot(p, b)) / 60, 1])
    }
}

/// Islands of rock. Each is an outline with a meadow on it and a cliff under it that gets narrower the further it goes down, until the clouds take it. The one we
/// are on and all the others are made by the same rule. Marked: 1 rock, 0 meadow.
private enum Island {
    /// Triangles of their own corners, each a plane.
    static func planes(_ p: [V3], _ mark: Double) -> Mesh { var m = Mesh(); m.vertices = p.map { Vertex($0) }; m.indices = p.indices.map(UInt32.init); return m.flat().marked(mark) }
    /// The cliff below an edge, from the left to the right; rows: how deep, how far in.
    static func cliff(_ rim: [V3], _ mid: (x: Double, z: Double), _ rows: [(Double, Double)], seed: UInt32, rough: Double) -> Mesh {
        var q = Chance(seed); let n = rim.count, jag = (0..<n).map { _ in q.next(-1, 1) }; var p: [V3] = []
        let at = rim.enumerated().map { i, r in rows.enumerated().map { j, w -> V3 in
            let k = w.1 * (j > 0 ? 1 + jag[(i + (j >> 1) * 3) % n] * rough * (j % 2 == 1 ? 1 : 0.55) : 1); return V3(mid.x + (r.x - mid.x) * k, r.y - w.0 * (j > 0 ? 1 + 0.16 * jag[(i * 3 + j) % n] : 1), mid.z + (r.z - mid.z) * k)
        } }
        for i in 0..<n { let a = at[i], b = at[(i + 1) % n]; for j in 1..<rows.count { p += [a[j - 1], a[j], b[j - 1], b[j - 1], a[j], b[j]] } }; return planes(p, 1)
    }
    static func ours(_ height: (Double, Double) -> Double) -> Mesh {
        let n = 120, rim = (0..<n).map { i -> V3 in let a = Double(i) / Double(n) * 6.2832, e = High.edge(a) + 0.03, x = High.middle.x + sin(a) * e, z = High.middle.z + cos(a) * e; return V3(x, height(x, z) + 0.01, z) }
        return cliff(rim, High.middle, [(0, 1), (0.1, 1.012), (0.5, 1), (0.62, 0.95), (1.3, 0.93), (1.5, 0.87), (2.6, 0.83), (3, 0.74), (6, 0.6)], seed: 5, rough: 0.028)
    }
    /// Another one: x, z, how broad, how high above the clouds, which one, how slim.
    static func other(_ x: Double, _ z: Double, _ r: Double, _ top: Double, _ seed: Double, _ slim: Double) -> [Mesh] {
        var q = Chance(UInt32(seed * 91 + 3)); let n = Int((mix(14, 22, smooth(2, 14, r)) + 0.5).rounded(.down)), a0 = q.next() * 6, tilt = q.next(-0.16, 0.16), tilt2 = q.next(-0.1, 0.1)
        let rim = (0..<n).map { i -> V3 in let a = Double(i) / Double(n) * 6.2832, e = r * (1 + 0.2 * sin(a * 2 + a0) + 0.12 * sin(a * 3 + a0 * 2) + 0.07 * q.next(-1, 1)); return V3(x + sin(a) * e, top + sin(a) * e * tilt + cos(a) * e * tilt2, z + cos(a) * e) }
        let deep = top - High.level + 6, w4 = mix(0.74, 0.9, q.next()), w5 = mix(0.55, 0.75, q.next()), rows = [(0, 1), (0.05, 1.03), (0.16, 1), (0.2, 0.86), (0.42, w4), (0.47, w5), (0.75, mix(0.9, 0.42, slim)), (1, mix(1, 0.34, slim))].map { ($0.0 * deep, $0.1) }
        let crown = top + r * 0.16, c = V3(x, crown, z); var cap: [V3] = []
        for i in 0..<n { let a = rim[i], b = rim[(i + 1) % n]; func up(_ p: V3) -> V3 { V3(mix(p.x, c.x, 0.45), mix(p.y, crown, 0.72), mix(p.z, c.z, 0.45)) }; cap += [a, b, up(a), b, up(b), up(a), up(a), up(b), c] }
        return [cliff(rim, (x, z), rows, seed: UInt32(seed + 7), rough: 0.1), planes(cap, 0)]
    }
    /// A crag: a few slabs that lean the same way.
    static func crag(_ x: Double, _ y: Double, _ z: Double, _ size: Double, _ seed: Double, _ lean: Double) -> [Mesh] {
        var q = Chance(UInt32(seed * 17 + 1))
        return [(1, 0.34, 0, 0), (0.72, 0.36, 0.42, 0.16), (0.5, 0.3, -0.34, 0.2), (0.34, 0.26, 0.66, 0.4)].map { k, b, ox, oz in
            let h = size * k, w = size * b, n = 5, at = V3(x + ox * size, y, z + oz * size), tx = lean * h * 0.9 + q.next(-0.1, 0.1) * h, tip = V3(tx, h, q.next(-0.1, 0.1) * h); var lo: [V3] = [], hi: [V3] = [], p: [V3] = []
            for j in 0..<n { let a = Double(j) / Double(n) * 6.2832 + q.next(-0.3, 0.3); lo.append(V3(sin(a) * w * 1.15, -0.5 * size, cos(a) * w * 1.15)); hi.append(V3(sin(a) * w * 0.86 + lean * h * 0.5, h * q.next(0.5, 0.76), cos(a) * w * 0.86)) }
            for j in 0..<n { let a = lo[j], b = lo[(j + 1) % n], c = hi[j], d = hi[(j + 1) % n]; p += [a, b, c, b, d, c, c, d, tip] }; return planes(p.map { $0 + at }, 1)
        }
    }
}

extension Place {
    static func high(_ c: Country) -> Place {
        typealias H = High
        @Sendable func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        @Sendable func top(_ x: Double, _ z: Double) -> Double { 0.24 + 0.028 * z + 0.2 * hills(x * 0.3 + 2, z * 0.3 + 4, 2) + 0.24 * exp(-((x * x + (z + 0.5) * (z + 0.5)) / 5)) + 0.5 * smooth(-2.2, -5.5, x) + 0.05 * hills(x * 1.3, z * 1.3, 2) }
        @Sendable func dry(_ x: Double, _ z: Double) -> Double { top(x, z) - 0.24 * smooth(0.85, 0.3, far(x - H.pool.x, (z - H.pool.z) * 1.25)) }
        let land = Land(size: 36, cells: 440) { x, z in dry(x, z) - 9 * smooth(0.35, 0.95, -H.inside(x, z)) }
        var meshes: [Mesh] = [], pieces: [Piece] = [], lists = 0
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        func each(_ m: Mesh, _ w: Way, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows))); meshes.append(m); lists += 1 }
        add(land.mesh(rings: 84, around: 150, far: 10.5, near: 0.2, power: 1.25, center: (0, -0.6)).cut { H.inside($0.x, $0.z) }, Way("thing_corner", "high_ground"))

        // Rock: our own cliff, a crag to sleep under, stones, and the others, out there.
        add(.joined([Island.ours(dry)] + [(-3.1, -2.9, 1.5, 3, 0.45), (3.7, -2.7, 0.62, 8, -0.3), (-1.9, 2.9, 0.4, 5, 0.3), (3.3, 2.5, 0.5, 11, 0.3)].flatMap { x, z, s, i, l in Island.crag(x, dry(x, z), z, s, i, l) }), Way("thing_corner", "high_rock", shadow: "paper_shadow", both: true), shadow: .still)
        add(.joined([(4.6, -22, 1.7, 0.1, 1, 1), (-8.6, -38, 2.9, 2.4, 2, 1), (6.6, -84, 2.7, 7.4, 3, 1), (-13, -150, 8, 8, 5, 0.8), (40, -130, 13, 16, 8, 0.7), (-60, -140, 15, 12, 9, 0.7), (24, 20, 6, 4, 10, 0.7), (-22, 14, 6, 3, 11, 0.7), (-30, -20, 7, 6, 12, 0.8), (30, -14, 6, 7, 13, 0.9), (4, 40, 9, 5, 14, 0.6)]
            .flatMap { x, z, r, y, s, slim in Island.other(x, z, r, y, s, slim) }), Way("thing_corner", "high_away", both: true))
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "high_sky", both: true))
        var r = Chance(7); let heaps = heaps([[-0.3, 15, -3.2, 6, 1.9], [0.34, 19, -3.3, 8, 2.3], [0.03, 29, -3.5, 10, 2.5], [-0.3, 40, -3.7, 15, 3.6], [0.27, 52, -3.9, 20, 4], [-0.08, 74, -4.2, 26, 4.6], [0.2, 110, -5, 38, 7], [-0.24, 150, -6, 46, 10], [0.02, 210, -7, 70, 12], [0.5, 240, -8, 70, 26],
            [-0.55, 260, -8, 80, 30], [0.14, 330, -9, 60, 30], [1.2, 60, -4, 22, 5], [-1.3, 50, -4, 20, 5], [2.3, 40, -4, 16, 4], [3.3, 46, -4, 18, 5], [4.1, 70, -4, 26, 6]], &r)
        add(.sea(), Way("high_sea_corner", "high_sea", both: true))

        // Cushions: round, green, and full of the smallest flowers.
        add(.together([(1.25, -2.35, 0.36), (1.75, -2.6, 0.24), (-1.15, -2.9, 0.3), (-2.1, 0.7, 0.4), (-1.55, 1.05, 0.25), (2.95, -0.9, 0.34), (1.1, 2.3, 0.33), (-3.7, -0.9, 0.42), (-0.4, -4, 0.34), (2.5, -3.6, 0.3)].enumerated().map { i, q in
            Mesh.cushion.two("#ffffff", "#ffffff", at: V3(q.0, land.y(q.0, q.1) - 0.03, q.1), turnY: Double(i), size: V3(q.2, q.2 * 0.55, q.2 * 0.9))
        }), Way("thing_corner", "high_cushion", shadow: "paper_shadow"), shadow: .still, mirrored: true)
        add(.disc(r: 0.95, at: V3(H.pool.x, top(H.pool.x, H.pool.z) - 0.1, H.pool.z), around: 30), Way("thing_corner", "pool_water", clear: true))
        each(Motes.mesh(0.011), Motes.way, 3); each(.bird, Flock.way, 3); each(.square, Way("high_puff_corner", "high_puff", both: true, soft: true), 1)

        // Short grass in mats, and small flowers that stand together by their kind.
        @Sendable func mats(_ x: Double, _ z: Double) -> Double { smooth(0.12, 0.7, H.inside(x, z)) * (far(x - H.pool.x, z - H.pool.z) > 0.62 ? 1 : 0) }
        var s = Setting(High(&r)); s.far = 42; s.tilt = 0.045; s.over = 0.3; s.chart = .heaps(); s.void = { x, z in High.inside(x, z) < -0.3 }
        s.growths = [
            Growth([.init(shape: Sprout(blades: 6, bend: 2, wide: 0.02, spread: 0.13, lean: (0.15, 0.6), seed: 4), to: 9, per: 62, kept: 240), .init(shape: Sprout(blades: 5, bend: 1, wide: 0.04, spread: 0.2, lean: (0.1, 0.5), seed: 8), to: 22, per: 26, kept: 620)], square: 1.6) { x, z in
                mats(x, z) * (0.35 + 0.65 * smooth(-0.15, 0.1, hills(x * 0.8, z * 0.8, 2)))
            },
            Growth([.init(shape: .flowers(3, 77, wide: 0.2), to: 8, per: 15, kept: 200), .init(shape: .flowers(2, 31, wide: 0.26), to: 22, per: 12, kept: 620)], square: 1.6, seed: 12) { x, z in
                smooth(0.08, 0.24, hills(x * 0.55 + 7, z * 0.55 + 1, 2)) * mats(x, z) * (far(x, z + 0.6) > 0.95 ? 1 : 0.1)
            },
        ]
        s.meshes = meshes; s.pieces = pieces + [Piece(Way("high_grass_corner", "high_grass", both: true), .plants(0)), Piece(Way("high_flower_corner", "high_flower", both: true), .plants(1))]

        var p = Place(c, land, s, heal: 8, clouds: heaps); p.after = [Item(.clouds)]; p.band = 0.15; p.disc = 1.2; p.pale = 0.05; p.side = 0.04 // its sky is its own: the cloud rises in it, too
        p.tracks.wear([(-2.4, -1.9), (-1.1, -1.5), (0.2, -0.7), (1.2, 0.1), (1.7, 0.5)], 0.17); p.tracks.wear([(0.2, -0.7), (0.5, -2.1), (0.9, -3.3)], 0.16)
        p.blocks = [V3(-3, -2.8, 0.95), V3(3.7, -2.6, 0.5), V3(-1.9, 2.9, 0.3), V3(3.3, 2.5, 0.35)]
        // Nobody falls off, and the ball neither.
        p.hold = { x, z, r in let i = H.inside(x, z), want = r + 0.35; if i >= want { return (x, z) }; let a = x - H.middle.x, b = z - H.middle.z, q = max(1e-6, (a * a + b * b).squareRoot()), k = (q + i - want) / q; return (H.middle.x + a * k, H.middle.z + b * k) }
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let meadow = Corner(x: 0.1, z: -0.7, face: nil, side: nil, r: 1.5), pool = Corner(x: 1.52, z: 0.48, face: 1.1, side: nil, r: 0), edge = Corner(x: 1, z: -3.9, face: nil, side: nil, r: 0.3), crag = Corner(x: -1.7, z: -1.9, face: nil, side: nil, r: 0.2)
        p.spots = ["PlaceKind_FlowerMeadow": meadow, "PlaceKind_CloudPool": pool, "PlaceKind_MeadowEdge": edge, "PlaceKind_Crag": crag, "PlaceKind_Clearing": meadow, "PlaceKind_StreamBank": pool, "PlaceKind_Thicket": edge, "PlaceKind_Den": crag]
        return p
    }
}

extension Mesh {
    /// Several in one, each with the corners it has.
    static func joined(_ l: [Mesh]) -> Mesh { var m = Mesh(); for q in l { let n = UInt32(m.vertices.count); m.vertices += q.vertices; m.indices += q.indices.map { $0 + n } }; return m }
    /// Only what of it is inside: where that is above 0. Triangles on the edge are cut along it, in smaller pieces, so that no pixel has to be thrown away.
    func cut(finer n: Int = 3, _ inside: (V3) -> Double) -> Mesh {
        var m = Mesh(); let d = vertices.map { inside($0.p) }; typealias At = (v: Vertex, d: Double)
        func between(_ a: Vertex, _ b: Vertex, _ t: Double) -> Vertex { var v = a; v.p = a.p + (b.p - a.p) * t; v.n = a.n + (b.n - a.n) * t; return v }
        var kept = [UInt32?](repeating: nil, count: vertices.count) // whole triangles go on sharing their corners
        func keep(_ i: Int) { if kept[i] == nil { kept[i] = UInt32(m.vertices.count); m.vertices.append(vertices[i]) }; m.indices.append(kept[i]!) }
        func put(_ v: Vertex) { m.indices.append(UInt32(m.vertices.count)); m.vertices.append(v) }
        for t in stride(from: 0, to: indices.count, by: 3) {
            let i = (0..<3).map { Int(indices[t + $0]) }, v = i.map { vertices[$0] }, e = i.map { d[$0] }, long = max(length(v[0].p - v[1].p), length(v[1].p - v[2].p), length(v[2].p - v[0].p))
            if e.min()! > long { i.forEach(keep); continue }; if e.max()! < -long { continue }
            func at(_ a: Int, _ b: Int) -> At { let x = Double(a) / Double(n), y = Double(b) / Double(n); var q = v[0]; q.p = v[0].p + (v[1].p - v[0].p) * x + (v[2].p - v[0].p) * y; q.n = v[0].n + (v[1].n - v[0].n) * x + (v[2].n - v[0].n) * y; return (q, inside(q.p)) }
            func clip(_ l: [At]) {
                var out: [Vertex] = []
                for k in 0..<3 {
                    let a = l[k], b = l[(k + 1) % 3]; if a.d >= 0 { out.append(a.v) }; guard (a.d >= 0) != (b.d >= 0) else { continue }
                    var lo = 0.0, hi = 1.0; for _ in 0..<24 { let q = (lo + hi) / 2; if (inside(between(a.v, b.v, q).p) >= 0) == (a.d >= 0) { lo = q } else { hi = q } }; out.append(between(a.v, b.v, (lo + hi) / 2))
                }
                if out.count > 2 { for k in 2..<out.count { put(out[0]); put(out[k - 1]); put(out[k]) } }
            }
            for a in 0..<n { for b in 0..<(n - a) { clip([at(a, b), at(a + 1, b), at(a, b + 1)]); if a + b < n - 1 { clip([at(a + 1, b), at(a + 1, b + 1), at(a, b + 1)]) } } }
        }
        return m
    }
    /// The white sea before anything lifts it: rings round us, close together near by.
    static func sea() -> Mesh {
        let rings = 78, n = 150; var m = Mesh()
        for i in 0...rings { let r = 0.6 + 420 * pow(Double(i) / Double(rings), 2.7); for j in 0..<n {
            let a = (Double(j) + Double(i % 2) * 0.5) / Double(n) * 6.2832; m.vertices.append(Vertex(V3(sin(a) * r, 0, cos(a) * r), V3(0, 1, 0)))
            if i > 0 { let q = UInt32((i - 1) * n + j), k = UInt32((i - 1) * n + (j + 1) % n), w = UInt32(n); m.indices += [q, q + w, k, k, q + w, k + w] }
        } }
        return m
    }
    /// The upper half of a ball, and a little more.
    static let cushion: Mesh = {
        var m = Mesh(); let w = 21
        for j in 0...10 { for i in 0...20 { let a = Double(i) / 20 * 6.283, b = Double(j) / 10 * 1.6, n = V3(-cos(a) * sin(b), cos(b), sin(a) * sin(b)); m.vertices.append(Vertex(n, n)) } }
        for j in 0..<10 { for i in 0..<20 { let b = UInt32(j * w + i), a = b + 1, c = b + UInt32(w), d = c + 1; if j > 0 { m.indices += [a, b, d] }; m.indices += [b, c, d] } }; return m
    }()
}

extension Chart {
    /// Clouds from above, heap beside heap: how high each place is, and which way it falls off.
    static func heaps() -> Chart {
        let n = 768, tile = 46.0, s = tile / Double(n); var q = Chance(31), d = [Float](repeating: 0, count: n * n * 4), l: [(Double, Double, Double)] = []
        for (many, lo, hi) in [(16, 4.0, 6.0), (34, 2.2, 3.4), (80, 1, 1.9), (70, 0.5, 0.9)] { for _ in 0..<many { let x = q.next() * tile, z = q.next() * tile; l.append((x, z, q.next(lo, hi))) } }
        for (x, z, r) in l {
            let k = Int((r / s).rounded(.up)), a = Int((x / s + 0.5).rounded(.down)), b = Int((z / s + 0.5).rounded(.down)), sink = r * 0.34
            for j in -k...k { for i in -k...k {
                let u = Double(i) * s, v = Double(j) * s, m = r * r - u * u - v * v; guard m > 0 else { continue }; let w = m.squareRoot(), h = w * 0.86 - sink; guard h > 0 else { continue }
                let o = ((((b + j) % n) + n) % n * n + (((a + i) % n) + n) % n) * 4, e = max(w, r * 0.18); if h > Double(d[o]) { d[o] = Float(h); d[o + 1] = Float(-u / e * 0.86); d[o + 2] = Float(-v / e * 0.86) }
            } }
        }
        return Chart(n, d)
    }
}

extension Sprout {
    /// Flowers from one root: each a stalk and a flat face of five petals, a little tipped. Part 1 is the stalk, 2 the petals, 3 the heart.
    static func flowers(_ n: Int, _ seed: Int, wide: Double) -> Sprout {
        var s = Sprout(), now = seed; func r() -> Double { now = now * 16807 % 2147483647; return Double(now) / 2147483647 }
        for _ in 0..<n {
            let a = r() * 6.283, d = r() * 0.5, x = cos(a) * d, z = sin(a) * d, t = 0.55 + r() * 0.5, tip = 0.15 + r() * 0.35, ta = r() * 6.283, w = wide * (0.8 + r() * 0.5)
            func put(_ x: Double, _ y: Double, _ z: Double, _ k: Double) -> Int { s.add(V3(x, y, z), min(1, y), k) }
            func at(_ b: Double, _ q: Double, _ up: Double, _ k: Double) -> Int { put(x + cos(b) * q, t + up + cos(b - ta) * q * tip, z + sin(b) * q, k) }
            s.join([put(x - 0.014, 0, z, 1), put(x + 0.014, 0, z, 1), put(x, t, z, 1)]); let c = at(0, 0, 0.012, 2)
            for j in 0..<5 { let b = Double(j) / 5 * 6.283, l = at(b - 0.5, w * 0.74, w * 0.3, 2), m = at(b, w, w * 0.5, 2), q = at(b + 0.5, w * 0.74, w * 0.3, 2); s.join([c, l, m, c, m, q]) }
            let e = (0..<4).map { at(Double($0) * 1.571, w * 0.3, w * 0.2, 3) }; s.join([e[0], e[1], e[2], e[0], e[2], e[3]])
        }
        return s
    }
}
