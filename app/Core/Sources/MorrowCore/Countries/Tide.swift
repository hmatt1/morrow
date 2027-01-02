// 2 Tidelands. The floor of the sea, lent out twice a day: wet sand that is a mirror, one arch too large for the picture, and a plain moon that is there by
// day as well. What happens there: the tide.
//
// The moon is the clock. It climbs, and the sea comes in over the bars and takes the tracks; it sinks, and the sea goes out and leaves pools, stars and
// crabs. The word calls one wave up over the sand, and it runs back. While the sea is in there is one dry place, and that is where one is then.
import Foundation

/// What the tidelands' shaders are told. In memory as the struct of the same name in Morrow/Countries/Tide.metal; a test compares the two.
struct TideTold: Sendable {
    /// From the world into the mirror's picture.
    var to_mirror = Columns()
    /// How high the sea stands, how far up the sand is still wet, and a 1 while it comes in.
    var sea = F4.zero
    /// One wave that comes to a finger: its x, how far up it is now (z), how far up the sand is still wet from it, and how much of it there is.
    var lap = F4.zero
    /// Pools: x, z, how wide, how high their water stands.
    var pool = (F4.zero, F4.zero, F4.zero, F4.zero)
    /// The two flat rocks: x, z, how wide.
    var dry = F4.zero, off = F4.zero
    /// Which way the moon is, and how large.
    var moon = F4.zero
    var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    var film = F4.zero, foam = F4.zero, rock = F4.zero, rock2 = F4.zero, shell = F4.zero, shell2 = F4.zero, weed = F4.zero, weed2 = F4.zero, cap = F4.zero, luna = F4.zero, luna2 = F4.zero, kelp = F4.zero, kelp2 = F4.zero, star = F4.zero, star2 = F4.zero, fish = F4.zero
}

struct Tide: Scenery {
    /// The sea when it is out, and when it is in.
    static let out = -0.29, full = 0.2
    /// x, z, how wide, how high its water stands.
    static let pools: [(x: Double, z: Double, r: Double, y: Double)] = [(1.75, -1.5, 0.95, 0.02), (-3.9, 0.9, 0.8, 0.03), (1.2, -6.4, 0.9, -0.02), (5.2, -4.4, 1.1, 0.02)]
    /// A flat rock that stays dry, and one further out.
    static let dry = (x: -2.9, z: -3.1, r: 2.1), off = (x: 3.1, z: -9.0, r: 1.7)

    struct Crab: Sendable { var x, z: Double, home: (x: Double, z: Double), a, up, want, v, t, run, s, claws, far: Double, hides = 0.0 }
    struct Fish: Sendable { var x, z, a, v, s: Double }
    private(set) var level = out, tide = 0.0, film = -0.02, crabs: [Crab] = [], fish: [Fish] = [], rings = Rings()
    private var from = out, to = out, gone = 0.0, time = 1.0, hold = Double.infinity, mirror = -0.05, moon: F4?, birds: Flock, drip = 0.4, shoal = (x: 0.0, z: -9.0, t: 0.0), chance: Chance, crabRows: [F4]?, fishRows: [F4]?
    private let kelp: [F4]
    /// One wave that runs up over the sand to a place, and back: where to, where from, for how long, how far up it is, how far up it is wet, and how much of it there is.
    private struct Lap: Sendable { var x = 0.0, z = 0.0, from = 0.0, age = 99.0, front = -99.0, wet = -99.0, much = 0.0, asked = false }
    var discovered: Bool { lap.asked && lap.age < 1 }
    /// Something stirs in the sand, and a wave comes up to there.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        guard let p = s.ground(turn, a.land, { $0.y < 0.13 && $0.z > -12 && $0.z < 7 && surface($0.x, $0.z) < $0.y }) else { return nil }; down(p, on: .ground, a); lap.asked = false; rings.add(p.x, p.z, 0.3); return Sign(at: p, kind: .sand, bits: 5)
    }
    private var lap = Lap()
    /// How far the wave is beyond a place. Below 0: it isn't there.
    private func beyond(_ front: Double, _ x: Double, _ z: Double) -> Double { front - 0.07 * min((x - lap.x) * (x - lap.x), 40) - z }
    func lapped(_ x: Double, _ z: Double, _ land: Land) -> Bool { lap.much > 0.3 && beyond(lap.front, x, z) > 0 && land.y(x, z) < 0.15 }
    /// How long it takes to come, stays, and takes to go.
    private static let comesIn = 1.9, stays = 0.35, goes = 3.4, way = 7.5
    private mutating func run(_ dt: Double) {
        lap.age += dt; let t = lap.age
        if t < Self.comesIn { let k = t / Self.comesIn; lap.front = mix(lap.from, lap.z, 1 - (1 - k) * (1 - k)); lap.much = min(1, lap.much + dt * 4) }
        else if t < Self.comesIn + Self.stays { lap.front = lap.z }
        else if t < Self.comesIn + Self.stays + Self.goes { let k = (t - Self.comesIn - Self.stays) / Self.goes; lap.front = lap.z - Self.way * k * k; lap.much = 1 - smooth(0.6, 1, k) } else { lap.much = 0; lap.front = -99 }
        lap.wet = max(lap.wet - dt * (t > 9 ? 0.55 : 0), lap.front); if t > 30 { lap.wet = -99 }
    }
    /// One wave comes up to the finger, and no farther.
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        guard on == .ground, p.y < 0.14, p.z > -12, p.z < 7 else { return }; lap.from = lap.much > 0.2 ? min(lap.front, p.z) : p.z - Self.way; if lap.much <= 0.2 { lap.much = 0; lap.wet = -99 }; lap.x = p.x; lap.z = p.z + 0.06; lap.age = 0; lap.asked = true
    }

    init(kelp: [F4], _ c: inout Chance) {
        self.kelp = kelp
        for (x, z) in [(1, 1.1), (-1.5, 0.5), (2.9, 0.4), (-0.9, -2.3), (0.6, -3.9), (3.2, -4.9), (-5.2, -0.6), (1.5, 2.3)] { let a = c.next(0, 6), t = c.next(0, 4); crabs.append(Crab(x: x, z: z, home: (x, z), a: a, up: 0, want: 0, v: 0, t: t, run: 0, s: c.next(0.042, 0.066), claws: 0, far: 0)) }
        for _ in 0..<16 { let x = c.next(-3, 3), z = -9 + c.next(-2, 2), a = c.next(0, 6); fish.append(Fish(x: x, z: z, a: a, v: 0.5, s: c.next(0.08, 0.13))) }
        birds = Flock(5, high: (2.6, 5), away: 26, &c); chance = c
    }
    mutating func stand(_ here: [String: [[Double]]]) {
        if let s = here["sea"]?.first { level = s[0]; film = s[1]; to = s[2] > 0 ? Self.full : Self.out; gone = s[2] > 0 ? 0.5 : 1; mirror = s[3] }
        func rows(_ n: String) -> [F4]? { here[n]?.map { F4(SIMD4($0)) } }; moon = rows("moon")?.first; rings.stand(here["rings"] ?? []); birds.stand(here["birds"] ?? []); crabRows = rows("crabs"); fishRows = rows("fish")
    }

    /// It comes in or goes out. The last bit of a way takes as long as a third of all of it.
    private mutating func turn(_ to: Double, _ time: Double) { from = level; self.to = to; gone = 0; self.time = time * max(0.35, abs(to - level) / (Self.full - Self.out)); hold = .infinity }
    /// Where the sea stands by itself, between low and high water, as life says it. Until it does, it is out.
    var low: Double { max(mix(Self.out, Self.full, tide), mix(Self.out, -0.03, looks)) }
    /// How far it has come to look at an egg that somebody holds.
    private var looks = 0.0
    private var told = false
    mutating func hear(_ signal: String, _ much: Double) { guard signal == "Signal_Tide" else { return }; tide = clamp(much); if !told { told = true; level = low; from = low; to = low } }
    var comes: Bool { gone < 1 ? to > from : level < low - 1e-3 }
    /// How high the water stands at a place, in a pool or not.
    func surface(_ x: Double, _ z: Double) -> Double { Self.pools.reduce(level) { l, p in let a = x - p.x, b = z - p.z; return (a * a + b * b).squareRoot() < p.r * 1.06 ? max(l, p.y) : l } }

    mutating func step(_ a: Around) {
        let dt = a.dt
        if gone < 1 { gone = min(1, gone + dt / time); let s = gone; level = mix(from, to, s * s * (3 - 2 * s) * 0.45 + s * 0.55); if gone >= 1 { hold = to > low ? 12 : .infinity } } else if hold < .infinity { hold -= dt; if hold < 0 { turn(low, 17) } } else { level += clamp(low - level, -0.01 * dt, (0.01 + 0.03 * looks) * dt) }; looks = a.cradle?.held ?? 0
        film = max(-0.03, level + 0.012, film - dt * 0.0075); if lap.age < 40 { run(dt) }
        // The mirror lies where whoever we look at stands, if that is wet.
        let g = a.land.y(a.at.x, a.at.z); mirror = toward(mirror, max(level, g < film + 0.03 || beyond(lap.wet, a.at.x, a.at.z) > 0 && g < 0.15 ? g : -0.06), 7.7, dt)
        if var s = slap { s.ago += dt; slap = s.ago > 2.8 ? nil : s }; dipped = min(9, dipped + dt)
        birds.step(a); rings.step(dt); touch(a); crawl(a); swim(a)
    }
    /// Crabs come up when the sand is bare, go about sideways, and are gone before anybody arrives. When somebody is afraid, so are they, all at once.
    private mutating func crawl(_ a: Around) {
        let dt = a.dt, big = a.size
        for i in crabs.indices {
            var c = crabs[i]; c.hides = max(0, c.hides - dt); let dx = c.x - a.at.x, dz = c.z - a.at.z, d = (dx * dx + dz * dz).squareRoot(), near = d < 0.55 + big * 0.9 || a.fear > 0.35 || c.hides > 0, dry = a.land.y(c.x, c.z) > level + 0.015 && !lapped(c.x, c.z, a.land)
            c.t -= dt; c.claws += ((d < 1.1 + big * 1.5 && !near ? 1 : 0) - c.claws) * (1 - exp(-dt * 7)); c.want = dry && !near ? 1 : 0
            if !dry || near { c.t = max(c.t, 1.5 + Double(i % 3)) } else if c.t < 0 {
                c.run = c.run != 0 ? 0 : chance.next() < 0.5 ? -1 : 1; let hx = c.home.x - c.x, hz = c.home.z - c.z
                if (hx * hx + hz * hz).squareRoot() > 1.1 { c.a = atan2(-hz, hx); c.run = 1 } else if c.run != 0 { c.a += chance.next(-0.7, 0.7) }
                c.t = c.run != 0 ? chance.next(0.3, 1.1) : chance.next(0.8, 3.5)
            }
            c.up += (c.want - c.up) * (1 - exp(-dt * (c.want > 0 ? 1.6 : 9))); c.v += ((c.run != 0 && c.up > 0.8 ? c.run * 0.62 : 0) - c.v) * (1 - exp(-dt * 12))
            let x = c.x + cos(c.a) * c.v * dt, z = c.z - sin(c.a) * c.v * dt; if a.land.y(x, z) > level + 0.02 { c.x = x; c.z = z } else { c.run = 0 }
            c.far += abs(c.v) * dt; crabs[i] = c
        }
    }
    /// For a finger: those that are out of the sand, the fish if there is water enough for them, and the birds.
    func moving(_ a: Around) -> [Moving] {
        var l = birds.moving; for (i, c) in crabs.enumerated() where c.up > 0.5 { l.append(Moving(at: V3(c.x, a.land.y(c.x, c.z) + c.s, c.z), size: c.s * 3.5, matter: .beast, name: "crab", which: i)) }
        if level > -0.1 { for (i, f) in fish.enumerated() where level > a.land.y(f.x, f.z) + 0.04 { l.append(Moving(at: V3(f.x, level, f.z), size: f.s * 2, matter: .water, name: "fish", which: i)) } }
        for i in stride(from: 0, to: kelp.count - 1, by: 2) { let p = V3(Double(kelp[i].x), Double(kelp[i].y), Double(kelp[i].z)); if surface(p.x, p.z) < p.y + 0.03 { l.append(Moving(at: p + V3(0, 0.05, 0), size: 0.5, matter: .leaf, name: "kelp", which: i / 2)) } }
        l.append(Moving(at: a.eye.at + moonWay() * 300, size: 36, matter: .disc, name: "moon")); return l
    }
    /// Kelp that has been slapped over to its other side: where, how long ago, and which way.
    private var slap: (x: Double, z: Double, ago: Double, way: Double)?
    private func lying() -> [F4] {
        guard let s = slap else { return kelp }; var l = kelp; let turn = Float(2.2 * s.way * smooth(0, 0.3, s.ago) * (1 - smooth(1.8, 2.8, s.ago)))
        for i in stride(from: 0, to: l.count - 1, by: 2) where hypot(Double(l[i].x) - s.x, Double(l[i].z) - s.z) < 0.7 { l[i + 1].x += turn }; return l
    }
    /// How long ago the moon was touched. It dips for that, and one wave comes.
    private var dipped = 9.0
    private func moonWay() -> V3 { let up = smooth(0, 1, (level - Self.out) / (Self.full - Self.out)), dip = dipped < 1.6 ? sin(.pi * dipped / 1.6) : 0, el = mix(0.058, 0.118, up) - 0.02 * dip, az = -0.06 - 0.02 * up; return V3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)) }
    private var arch = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    private static func isArch(_ q: Asked) -> Bool { q.name == "tide_rock" && q.at.z < -17 && q.at.z > -25 && abs(q.at.x - 2.1) < 6.5 }
    /// How often a crab has been touched: it goes under the sand, and the next time it only gets out of the way.
    private var touched = 0
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "flock": birds.startle(); return true
        case "crab":
            guard crabs.indices.contains(q.which) else { return false }; touched += 1
            if touched % 2 == 1 { crabs[q.which].hides = 2.6 } else { let way = chance.next() < 0.5 ? -1.0 : 1; crabs[q.which].v = 3.4 * way; crabs[q.which].run = way; crabs[q.which].t = 0.9 }
            for i in crabs.indices where i != q.which { crabs[i].claws = 1 }; return false // all the others put their claws up, and sand flies
        case "fish": // all at once, and away from there
            for i in fish.indices { let x = fish[i].x - q.at.x, z = fish[i].z - q.at.z; if hypot(x, z) < 1.8 { fish[i].a = atan2(x, z); fish[i].v = 2.6 } }; rings.add(q.at.x, q.at.z, 1.1); return false
        case "kelp": slap = (q.at.x, q.at.z, 0, chance.next() < 0.5 ? -1 : 1); return false
        case "moon": // the sea takes one step, up to whoever is there
            dipped = 0; let z = min(a.at.z + 1.2, 6.5); down(V3(a.at.x, a.land.y(a.at.x, z), z), on: .ground, a); lap.asked = false; return true
        default: break
        }
        // A row of birds leaves the arch, one after the other, and a little of it comes down.
        guard Self.isArch(q), arch.comes() else { return false }; let way = chance.next() < 0.5 ? -1.0 : 1; birds.startle()
        gives.append(Thrown(q.at, .stone, (0..<7).map { Answers.Part(.wings, .flies, 1, 0.09, .beast, up: 0.2, wide: 0.08, late: 0.13 * Double($0), side: way) } + [Answers.Part(.chip, .falls, 4, 0.02)])); return true
    }
    /// When the sea is in, so are they: shadows that turn all at once, and part round whoever stands there.
    private mutating func swim(_ a: Around) {
        let dt = a.dt, p = a.at, big = a.size + (a.fear > 0.35 ? 0.8 : 0); shoal.t -= dt
        if shoal.t < 0 { shoal.t = chance.next(3, 7); let g = chance.next(0, 6.28), r = chance.next(1.4, 4.5); shoal.x = p.x + cos(g) * r; shoal.z = p.z + sin(g) * r - 1 }
        for i in fish.indices {
            var f = fish[i]; let n = Double(i); var dx = shoal.x + sin(n * 2.4) * 0.8 - f.x, dz = shoal.z + cos(n * 1.7) * 0.7 - f.z; if level - a.land.y(f.x, f.z) <= 0.1 { dx = -f.x * 0.2; dz = -14 - f.z }
            let px = f.x - p.x, pz = f.z - p.z, d = max(1e-6, (px * px + pz * pz).squareRoot()), shy = clamp((0.8 + big - d) * 2); dx += px / d * shy * 9; dz += pz / d * shy * 9
            let to = atan2(dx, dz), off = atan2(sin(to - f.a), cos(to - f.a)); f.a += clamp(off * 3, -3.4, 3.4) * dt; f.v += (0.35 + 0.25 * sin(a.t * 0.9 + n) + shy * 1.4 - f.v) * (1 - exp(-dt * 3)); f.x += sin(f.a) * f.v * dt; f.z += cos(f.a) * f.v * dt; fish[i] = f
        }
    }
    /// Where its feet or its nose touch the water, or only the wet sand, there are rings.
    private mutating func touch(_ a: Around) {
        drip -= a.dt; guard drip < 0 else { return }; drip = 0.46
        func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
        if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.6) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * 0.55, a.at.z + cos(a.heading) * 0.55, 0.8) }
    }
    /// One wave comes up over the sand, and runs back.
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { let y = land.y(x, z), wet = surface(x, z) > y || lapped(x, z, land); guard wet || y < film else { return false }; rings.add(x, z, k * (wet ? 1 : 0.35)); return true }
    mutating func happen(at p: V3, way: Double?, _ a: Around) { turn(Self.full, 15); rings.add(p.x, p.z, 1.1) }
    /// Where the flats are now: while the sea is on them, one is on the rock that stays dry.
    func spot(_ place: String) -> Place.Corner? {
        level > (comes ? -0.12 : 0) && ["PlaceKind_TidalFlats", "PlaceKind_Clearing", "PlaceKind_TidePools", "PlaceKind_StreamBank"].contains(place) ? .init(x: Self.dry.x + 0.2, z: Self.dry.z + 0.2, face: nil, side: nil, r: 0.4) : nil
    }
    /// The sea takes the tracks with it.
    func washes(_ land: Land) -> ((Double, Double) -> Double)? { level > -0.2 || lap.much > 0.3 ? { [self] x, z in land.y(x, z) < level || lapped(x, z, land) ? 5 : 0 } : nil }
    /// How much of the sea there is to be heard, 0 to 1.
    var heard: Double { max(clamp((level - Self.out) / (Self.full - Self.out)), 0.75 * lap.much * smooth(-7, 0, lap.front - lap.z)) }
    var mirrors: Double? { mirror }
    func water(_ x: Double, _ z: Double) -> Double? { surface(x, z) }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; let r = rings.list.map { F4($0) }, p = Self.pools.map { F4(Float($0.x), Float($0.z), Float($0.r), Float($0.y)) }, low = moonWay()
        d.told = Setting.rows(TideTold(to_mirror: Columns(a.eye.below(mirror).matrix), sea: F4(Float(level), Float(film), comes ? 1 : 0, 0), lap: F4(Float(lap.x), Float(lap.front), Float(lap.wet), Float(lap.much)), pool: (p[0], p[1], p[2], p[3]), dry: F4(Float(Self.dry.x), Float(Self.dry.z), Float(Self.dry.r), 0), off: F4(Float(Self.off.x), Float(Self.off.z), Float(Self.off.r), 0),
            moon: moon ?? row(low, 0.06), ring: (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]), film: color("film"), foam: color("foam"), rock: color("rock"), rock2: color("rock2"), shell: color("shell"), shell2: color("shell2"),
            weed: color("weed"), weed2: color("weed2"), cap: color("cap"), luna: color("luna"), luna2: color("luna2"), kelp: color("kelp"), kelp2: color("kelp2"), star: color("star"), star2: color("star2"), fish: color("fish")))
        let up_ = V3(0, 1, 0)
        d.lists = [lying(), crabRows ?? crabs.flatMap { c in [row(V3(c.x, a.land.y(c.x, c.z) - c.s * 2.2 * (1 - c.up), c.z), c.s), F4(Turn(axis: up_, angle: c.a).v), F4(Float(c.far), Float(clamp(abs(c.v) * 3)), Float(c.claws), 0)] },
            fishRows ?? (level > -0.1 ? fish.flatMap { [row(V3($0.x, level + 0.004, $0.z), $0.s), F4(Turn(axis: up_, angle: $0.a).v)] } : []), birds.drawn(c.color("rock2", a.hour))]
    }
}

extension Place {
    static func tide(_ c: Country) -> Place {
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        func rocky(_ x: Double, _ z: Double, _ p: (x: Double, z: Double, r: Double)) -> Double { far(x - p.x, (z - p.z) * 1.15) + 0.34 * hills(x * 0.9 + p.x, z * 0.9, 2) }
        // Bars and hollows, hardly a hand high: that is all the land there is. A flat rock that stays dry, one further out, and pools with a rim.
        let land = Land(size: 110, cells: 560) { x, z in
            let sea = z < -20 ? (z + 20) * 0.032 : 0, shore = max(0, z - 7) * 0.05 + 2.2 * smooth(14, 40, z) * (0.6 + hills(x * 0.07, z * 0.07, 2)); var h = 0.015 + sea + shore + 0.15 * hills(x * 0.1 + 3, z * 0.36 + 1, 2) + 0.03 * hills(x * 0.5, z * 1.3, 2)
            let a = z - 3.4 - 1.6 * sin(x * 0.28 + 1) + 0.25 * x; h -= 0.16 * exp(-(a * a) / 1.2); let b = z + 6.4 + 1.3 * sin(x * 0.35); h -= 0.11 * exp(-(b * b) / 0.9)
            h = mix(-0.055 + 0.012 * hills(x * 0.9, z * 0.9, 2), h, smooth(1.5, 2.9, far(x * 0.8, z * (z > 0 ? 0.72 : 1.15))))
            for p in Tide.pools { let q = (far(x - p.x, (z - p.z) * 1.1) + 0.14 * hills(x * 1.6 + p.x, z * 1.6, 2)) / p.r; if q < 1.5 { h = q < 1 ? min(p.y - 0.34 * (1 - q * q * q) + 0.02, p.y + 0.05) : mix(p.y + 0.06, h, smooth(1.02, 1.45, q)) } }
            for (p, t) in [(Tide.dry, 0.44), (Tide.off, 0.5)] { h = mix(t + 0.05 * hills(x * 0.8, z * 0.8, 2), h, smooth(0.8, 1.06, rocky(x, z, p) / p.r)) }
            return h
        }
        var meshes: [Mesh] = [], pieces: [Piece] = [], blocks: [V3] = [], r = Chance(7)
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        // Sand and sea are one surface: it stands as high as the higher of the two, and every pixel knows which it is.
        add(land.mesh(rings: 120, around: 168, far: 300, near: 0.3, power: 2.3, center: (0, -3)), Way("shore_corner", "shore"))

        // Rock, cut in planes: two slabs, the arch, three that stand far out, and boulders.
        func slab(_ p: (x: Double, z: Double, r: Double), _ seed: Double) -> Mesh {
            func at(_ g: Double, _ q: Double) -> (Double, Double) { var lo = 0.0, hi = p.r * 1.8; for _ in 0..<18 { let m = (lo + hi) / 2; if rocky(p.x + cos(g) * m, p.z + sin(g) * m, p) < q * p.r { lo = m } else { hi = m } }; return (p.x + cos(g) * lo, p.z + sin(g) * lo) }
            let n = 15, top = land.y(p.x, p.z); var m = Mesh()
            for (i, (q, h)) in [(1.2, 0), (1.06, 0.46), (0.94, 0.84), (0.8, 1.01)].enumerated() { for j in 0..<n {
                let k = Double(j), g = (k + 0.5 * Double(i % 2)) / Double(n) * 6.2832, (x, z) = at(g, q * (1 + (i < 3 ? 0.05 * sin(k * 7.3 + Double(i) * 3 + seed) : 0))); m.vertices.append(Vertex(V3(x, i == 3 ? land.y(x, z) + 0.012 : mix(-0.34, top, h) + 0.03 * sin(k * 5.1 + Double(i) + seed), z)))
                if i > 0 { let u = i * n + j, v = i * n + (j + 1) % n; m.indices += (i % 2 == 1 ? [u - n, v - n, u, v - n, v, u] : [u - n, v, u, u - n, v - n, v]).map(UInt32.init) }
            } }
            m.vertices.append(Vertex(V3(p.x, top + 0.012, p.z))); for j in 0..<n { m.indices += [3 * n + j, 3 * n + (j + 1) % n, 4 * n].map(UInt32.init) }; m.indices.reverse(); return m.planes
        }
        var rocks = [slab(Tide.dry, 1), slab(Tide.off, 4),
            Mesh.crag([[-4.4, -1.2, 0, 1.9, 2], [-4.1, 1.3, 0, 1.5, 1.7], [-3, 3.1, 0, 1.35, 1.6], [-0.4, 4.15, 0.1, 0.98, 1.4], [2.6, 3.7, 0.1, 0.86, 1.3], [4.4, 2.2, 0, 0.8, 1.1], [4.9, -1.2, 0, 1.15, 1.3]], n: 15, around: 8, seed: 3).moved { $0 + V3(2.1, 0, -21) },
            Mesh.crag([[0, -1, 0, 1.5, 1.4], [0.2, 2.4, 0, 1.15, 1.1], [0, 5.6, 0, 0.85, 0.8], [0.3, 7.4, 0, 0.3, 0.3]], n: 7, seed: 8).moved { $0 + V3(-12.5, 0, -36) }, Mesh.crag([[0, -1, 0, 2.6, 2], [-0.2, 2.2, 0, 2.1, 1.8], [0.3, 4.2, 0, 1.6, 1.4]], n: 5, seed: 5).moved { $0 + V3(17, 0, -44) },
            Mesh.crag([[0, -1, 0, 1, 1], [0.1, 2.8, 0, 0.7, 0.7], [0, 4.6, 0, 0.25, 0.3]], n: 5, seed: 12).moved { $0 + V3(13.2, 0, -41) }]
        for q in [[-4.9, -4.3, 0.5, 0.42, 0.5, 1], [-5.3, -3.5, 0.32, 0.3, 0.3, 2], [4.5, -9.9, 0.7, 0.62, 0.6, 3], [4.9, -9, 0.4, 0.3, 0.4, 4], [2.85, -1.95, 0.3, 0.2, 0.26, 5], [-4.9, 1.2, 0.3, 0.2, 0.3, 6], [6.5, -4.9, 0.5, 0.36, 0.44, 7], [-0.5, -19.4, 0.8, 0.5, 0.7, 8], [5.6, -19.2, 0.6, 0.4, 0.5, 9], [-7, -14, 0.8, 0.5, 0.6, 10]] {
            if q[1] > -12 { blocks.append(V3(q[0], q[1], q[2] * 0.9)) }; rocks.append(.boulder(at: V3(q[0], land.y(q[0], q[1]), q[1]), V3(q[2], q[3], q[4]), seed: q[5]))
        }
        add(.together(rocks), Way("thing_corner", "tide_rock", shadow: "paper_shadow", both: true), shadow: .still, mirrored: true)
        blocks += Tide.pools.map { V3($0.x, $0.z, $0.r * 0.62) }
        add(.ridge(r: 120, center: (0, -3), foot: -3, steps: 160) { _, x, z in z > 0.15 ? (5 + 5 * hills(x * 5, z * 5, 3)) * smooth(0.15, 0.6, z) : -2 }, Way("thing_corner", "tide_ridge", both: true))
        // Stars lie where the sea left them, and don't mind.
        add(.together([(2.45, -0.72, 0.13), (-1.3, -1.35, 0.11), (0.95, 0.9, 0.1), (-4.4, 2, 0.12), (2.9, -3.2, 0.15), (-0.9, -5.1, 0.13), (4.2, -6.6, 0.14), (-2.1, 1.9, 0.1), (0.4, -7.7, 0.15)].enumerated().map { i, q in
            let t = Turn(axis: V3(0, 1, 0), angle: Double(i) * 2.3); return Mesh.seastar.moved { t.apply($0) * q.2 + V3(q.0, land.y(q.0, q.1) + 0.005, q.1) }.planes
        }), Way("thing_corner", "seastar"))
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "tide_sky", both: true))

        // Kelp holds on to rock. Nothing else grows here. Two rows for each ribbon: where, and how long; which way it lies, how wide, and two chances of its own.
        var kelp: [F4] = []
        for (x, z, n, d, long, way) in [(-1.15, -4.1, 16, 0.4, 1.3, 0.3), (-4.6, -1.5, 14, 0.4, 1.2, 2), (-3.5, -5.3, 12, 0.5, 1.4, -1.8), (4.9, -8.6, 14, 0.4, 1.5, 0.9), (2, -7.6, 12, 0.35, 1.3, 2.4), (2.85, -1.7, 9, 0.22, 0.9, 0.6), (-4.8, 1.5, 8, 0.25, 0.9, 2.6), (6.3, -4.2, 10, 0.3, 1.1, 1.2),
            (-2, -19.6, 16, 0.9, 2.4, 1.4), (6.9, -19.4, 14, 0.8, 2.2, 1.9), (-7, -13.3, 9, 0.5, 1.6, 1)] as [(Double, Double, Int, Double, Double, Double)] {
            for _ in 0..<n {
                let g = r.next(0, 6.283), e = d * r.next().squareRoot(), px = x + cos(g) * e, pz = z + sin(g) * e, l = long * r.next(0.6, 1.2), w = way + r.next(-0.55, 0.55), i = Double(kelp.count / 2)
                kelp.append(row(V3(px, land.y(px, pz), pz), l)); kelp.append(F4(Float(w), Float(r.next(0.03, 0.062)), Float((i * 0.618).truncatingRemainder(dividingBy: 1)), Float((i * 0.377).truncatingRemainder(dividingBy: 1))))
            }
        }
        var s = Setting(Tide(kelp: kelp, &r)); var lists = 0
        func each(_ m: Mesh, _ w: Way, _ rows: Int, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows), shadow: shadow, mirrored: mirrored)); meshes.append(m); lists += 1 }
        each(.ribbon, Way("kelp_corner", "kelp", both: true), 2); each(.crab, Way("crab_corner", "crab", shadow: "crab_shadow", both: true), 3, shadow: .living, mirrored: true); each(.flatfish, Way("fish_corner", "fish", both: true, clear: true), 2); each(.bird, Flock.way, 3)
        s.meshes = meshes; s.pieces = pieces; s.mirror = -0.05; s.tilt = 0.01; s.over = 0.3; s.far = 46

        var p = Place(c, land, s, heal: 40); p.center = (0, -3); p.band = 0.19; p.disc = 1.1; p.side = 0.03; p.blocks = blocks; p.after = [] // its sky is its own: there is a moon in it
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let flats = Corner(x: 0, z: 0, face: nil, side: nil, r: 2.4), pools = Corner(x: 0.62, z: -2.12, face: 0.95, side: 0.1, r: 0), rock = Corner(x: Tide.dry.x + 0.2, z: Tide.dry.z + 0.2, face: nil, side: nil, r: 0.3), arch = Corner(x: Tide.off.x, z: Tide.off.z, face: nil, side: nil, r: 0.3)
        p.spots = ["PlaceKind_TidalFlats": flats, "PlaceKind_TidePools": pools, "PlaceKind_DryRock": rock, "PlaceKind_SeaArch": arch, "PlaceKind_Clearing": flats, "PlaceKind_StreamBank": pools, "PlaceKind_Thicket": .init(x: -1, z: -2.6, face: nil, side: nil, r: 0.5), "PlaceKind_Den": rock]
        return p
    }
}

private func chip(_ i: Double, _ j: Double, _ s: Double) -> Double { sinChance(i * 127.1 + j * 311.7 + s * 74.7) }

extension Mesh {
    /// Rock along a line, in planes: points x, y, z, how thick, how deep.
    static func crag(_ points: [[Double]], n: Int = 12, around: Int = 7, seed: Double = 1, rough: Double = 0.24) -> Mesh {
        let c = Curve(points.map { V3($0[0], $0[1], $0[2]) }), last = Double(points.count - 1); var m = Mesh()
        for i in 0...n {
            let t = Double(i) / Double(n), x = min(last - 1e-4, t * last), a = Int(x), f = x - Double(a), e = f * f * (3 - 2 * f), rn = mix(points[a][3], points[a + 1][3], e), rb = mix(points[a][4], points[a + 1][4], e), o = c.point(t), T = normalize(c.point(min(1, t + 0.0001)) - c.point(max(0, t - 0.0001))), N = normalize(V3(T.y, -T.x, 0))
            for j in 0..<around {
                let g = (Double(j) + 0.35 * Double(i % 2)) / Double(around) * 6.2832, k = 1 + rough * (chip(Double(i), Double(j), seed) - 0.5) * 2; m.vertices.append(Vertex(V3(o.x + N.x * cos(g) * rn * k, o.y + N.y * cos(g) * rn * k, o.z + sin(g) * rb * k)))
                if i > 0 { let q = i * around + j, r = i * around + (j + 1) % around; m.indices += [q - around, r - around, q, r - around, r, q].map(UInt32.init) }
            }
        }
        for (i, y) in [(0, 0), (n, 1)] { let k = m.vertices.count; m.vertices.append(Vertex(c.point(Double(y)))); for j in 0..<around { let q = i * around + j, r = i * around + (j + 1) % around; m.indices += (y == 1 ? [q, r, k] : [r, q, k]).map(UInt32.init) } }
        return m.planes
    }
    /// A boulder in planes.
    static func boulder(at: V3, _ size: V3, seed: Double) -> Mesh {
        func whole(_ x: Double) -> Double { (x + 0.5).rounded(.down) }
        return crystal(cut: 1).moved { u in let k = 0.86 + 0.3 * chip(whole(u.x * 9), whole(u.y * 9 + u.z * 31), seed); return at + V3(u.x * size.x * k, min(u.y, 0.62) * size.y * k, u.z * size.z * k) }.planes
    }
    /// A ribbon: how far to its side, and how far along it.
    static let ribbon: Mesh = {
        var m = Mesh(); for i in 0...12 { let t = Double(i) / 12, q = UInt32(i * 3); m.vertices += [-1.0, 1, 0].map { Vertex(V3($0, t, 0)) }; if i > 0 { m.indices += [q - 3, q - 1, q, q - 1, q + 2, q, q - 1, q - 2, q + 2, q - 2, q + 1, q + 2] } }; return m
    }()
    /// Five broad arms with a ridge.
    static let seastar: Mesh = {
        var m = Mesh(); for i in 0..<5 { let a = Double(i) / 5 * 6.2832, d = 0.6283; func at(_ g: Double, _ r: Double, _ y: Double) -> V3 { V3(cos(g) * r, y, sin(g) * r) }; let tip = at(a, 1, 0.02), top = V3(0, 0.24, 0); m.vertices += [top, tip, at(a - d, 0.4, 0), top, at(a + d, 0.4, 0), tip].map { Vertex($0) } }
        m.indices = m.vertices.indices.map(UInt32.init); m.smoothNormals(); return m
    }()
    /// A crab that never saw the reason for forwards. In place of a color: which leg (or 4, a claw) and on which side, and 1 if it is one; 2 for an eye.
    static let crab: Mesh = {
        var parts = [dome(1, 9, 5, until: 1.9).moved { $0 * V3(1, 0.62, 0.7) + V3(0, 0.62, 0) }.planes.marked(0, 0)]
        for s in [-1.0, 1] {
            parts.append(dome(0.14, 6, 4).moved { $0 + V3(s * 0.3, 1.42, 0.45) }.planes.marked(0, 2)); parts.append(cylinder(0.05, 0.06, 0.4, 4).moved { $0 + V3(s * 0.3, 1.2, 0.45) }.planes.marked(0, 0))
            for i in 0..<3 {
                let k = Double(i), z = (k - 1) * 0.42 - 0.1, x0 = s * 0.75, x1 = s * (1.4 + 0.1 * k), x2 = s * (1.75 + 0.1 * k), w = 0.11; var m = Mesh(); m.vertices = [V3(x0, 0.55, z - w), V3(x0, 0.55, z + w), V3(x1, 0.95, z * 1.5 - w), V3(x1, 0.95, z * 1.5 + w), V3(x2, 0, z * 1.9)].map { Vertex($0) }
                m.indices = [0, 1, 2, 1, 3, 2, 2, 3, 4]; parts.append(m.planes.marked(s * (k + 1), 1))
            }
            parts.append(crystal().moved { $0 * 0.42 * V3(1, 0.8, 0.62) + V3(s * 1.05, 0.72, 0.95) }.planes.marked(s * 4, 1)); let t = Turn(axis: V3(1, 0, 0), angle: 0.5); parts.append(cylinder(0, 0.2, 0.55, 4).moved { t.apply($0) + V3(s * 0.95, 1.12, 1.15) }.planes.marked(s * 4, 1))
        }
        return together(parts)
    }()
    /// A flat fish as one sees it from above: a shape under the skin of the water.
    static let flatfish = flat([(0, 1), (0.24, 0.55), (0.3, 0.1), (0.16, -0.45), (0.05, -0.72), (0.26, -1.1), (0, -0.95), (-0.26, -1.1), (-0.05, -0.72), (-0.16, -0.45), (-0.3, 0.1), (-0.24, 0.55)], [1, 0, 11, 11, 10, 9, 8, 7, 6, 6, 5, 4, 4, 3, 2, 2, 1, 11, 11, 9, 8, 8, 6, 4, 4, 2, 11, 11, 8, 4])
}
