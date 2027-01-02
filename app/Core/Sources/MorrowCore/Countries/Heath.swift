// 7 Ember heath. Black plates under a wide sky, broken like a dish, red heather along the breaks, and steam. What happens there: warmth.
//
// The fire below hasn't gone out. By day one sees only where the heather grows, and that it grows along the cracks. When it gets dark the cracks begin to
// glow, slowly, here more and there less. Called up, a wave of warmth goes out through all of them and ends in one of the flat stones. That one is warm
// now, and whoever lives here can lie on it. When somebody is afraid, all of it goes dark, and only the cracks round where they are keep watch.
import Foundation

/// What the heath's shaders are told. In memory as the struct of the same name in Morrow/Countries/Heath.metal; a test compares the two.
struct HeathTold: Sendable {
    /// The flat stones with how wide and how warm they are; two waves: where from, how far they have come, how strong; the calm round somebody afraid.
    var stone = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero), wave = (F4.zero, F4.zero), calm = F4.zero
    /// The last sip from the bowl: x, z, how long ago. How far each slab is gone, because somebody is behind it.
    var sip = F4.zero, gone = (F4.zero, F4.zero, F4.zero, F4.zero)
    var bell = F4.zero, bell2 = F4.zero, stem = F4.zero, stem2 = F4.zero, steam = F4.zero, steam2 = F4.zero
}

struct Heath: Scenery {
    /// Flat stones to sleep on: x, z, how wide.
    static let stones = [V3(-1.3, -2.75, 0.85), V3(1.45, -3.5, 1.05), V3(2.4, 0.5, 0.85), V3(-2.6, 0.9, 0.9), V3(0.1, -5.6, 1.2)]
    /// Plates on their edge, in companies, all pushed the same way.
    static let slabs: [(x: Double, z: Double, wide: Double, high: Double, lean: Double, turn: Double)] = [(-4.7, -8.4, 2.3, 5.2, 0.42, 0.25), (-3.3, -7.9, 1.5, 2.6, 0.62, 0.4), (-6.3, -7.6, 1.6, 3, 0.3, 0.1), (4.6, -13.5, 2.6, 5.4, 0.5, 0.3),
        (6.6, -13, 1.9, 3.2, 0.66, 0.45), (3, -13.2, 1.3, 1.9, 0.34, 0.1), (-1.6, -24, 2.6, 5, 0.46, 0.3), (0.6, -23.4, 1.8, 2.6, 0.66, 0.4), (-12, -19, 3.6, 7.4, 0.4, 0.25), (12, -25, 4, 8, 0.44, 0.35), (7.5, 2.5, 2.4, 2.8, 0.5, 0.5),
        (-7.6, 4.6, 2.6, 3, 0.55, 0.4), (-5.9, 5.4, 1.4, 1.5, 0.7, 0.6), (5, 9.5, 2.2, 2.6, 0.5, 0.5), (-4, 13, 2.8, 3.2, 0.5, 0.45)]
    /// Where steam comes out: x, z, how much.
    static let vents = [V3(3.1, -6.6, 1.15), V3(-2.5, -11.5, 1.7), V3(-5.4, -3.6, 0.8), V3(8.5, -17, 2.4), V3(-8, -24, 3), V3(5.6, 4.4, 0.9), V3(-5.6, 8.2, 1)]
    /// A hollow stone with warm water in it, which is all there is to drink.
    static let bowl = (x: 1.3, z: -1.75)

    /// How warm each stone is, which one is the warm one, which one will be and when, and how warm they look.
    private(set) var warm = [0.8, 0, 0, 0, 0], hot = 0, due: (to: Int, left: Double)?, looks = [Double](repeating: 0, count: 5)
    /// Waves that run there: x, z, how far they have come, how strong.
    private(set) var waves = [SIMD4<Double>(0, 0, 99, 0), SIMD4<Double>(0, 0, 99, 0)], gone = [Double](repeating: 0, count: slabs.count)
    /// How hard each vent blows. The last two are the mountain and the bowl, and always the same, unless a finger has woken the mountain.
    private(set) var force = [Double](repeating: 1, count: vents.count + 2), sip = SIMD4<Double>(0, 0, 9, 0), calm = SIMD4<Double>(0, 0, 1.1, 0)
    /// A vent that a finger has touched holds its breath, and then lets go of all of it: how long that still goes on for each.
    private var held = [Double](repeating: 0, count: vents.count), touched = 0
    private var nextWave = 0, drip = 0.4, chance: Chance, sparks = Motes(34, fall: -0.16, reach: 6, high: 2.4)
    /// Whether life says that one of them is getting warm. Nil: it hasn't said anything yet.
    private var heat: Bool?
    /// For so long what life says may only be what a hand has done.
    private var mine = 0.0
    private let crust: Crust
    /// Every ball of steam: where it comes out, and when, how large, from which vent, and which way it leans.
    private let puffs: [(at: F4, when: Float, size: Float, vent: Int, lean: Float)]

    /// vents: where, and how much.
    init(_ crust: Crust, _ vents: [(V3, Double)], _ r: inout Chance) {
        var l: [(at: F4, when: Float, size: Float, vent: Int, lean: Float)] = []
        for (i, v) in vents.enumerated() { for j in 0..<13 { let when = (Double(j) + r.next(0, 0.5)) / 13, size = r.next(0.75, 1.25), lean = r.next(); l.append((row(v.0, v.1), Float(when), Float(size), i, Float(lean))) } }
        self.crust = crust; puffs = l; chance = r
    }

    mutating func stand(_ here: [String: [[Double]]]) {
        func first(_ n: String) -> [Double]? { here[n]?.first }
        looks = first("stones") ?? looks; gone = first("gone") ?? gone; force = first("force") ?? force; if let c = first("calm") { calm = SIMD4(c) }; if let s = first("sip") { sip = SIMD4(s) }
        if let w = here["waves"] { waves = w.map { SIMD4($0) } }; sparks.stand(here["motes"] ?? [])
    }

    mutating func step(_ a: Around) {
        let dt = a.dt, fear = smooth(0.25, 0.7, a.fear); mine = max(0, mine - dt); func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        for i in waves.indices { waves[i].z += dt * 3.2; waves[i].w *= exp(-dt * 0.24) }
        calm = SIMD4(a.at.x, a.at.z, max(1.1, a.size * 1.25), max(fear, 0.85 * (a.cradle?.held ?? 0))) // and it keeps watch over an egg that somebody taps
        if let d = due { due = d.left < dt ? nil : (d.to, d.left - dt); if due == nil { hot = d.to } }
        for (i, s) in Self.stones.enumerated() {
            warm[i] += ((i == hot ? 1 : 0) - warm[i]) * (1 - exp(-dt * (i == hot ? 1.6 : 0.5)))
            looks[i] = warm[i] * (i == hot ? 0.25 + 0.75 * a.hour : 1) * (0.9 + 0.1 * sin(a.t * 0.9)) * (1 - (far(a.at.x - s.x, a.at.z - s.y) > 1.6 ? fear : 0))
        }
        for (i, v) in Self.vents.enumerated() {
            var f = waves.reduce(0.75 + 0.25 * sin(a.t * 0.3 + Double(i) * 2)) { f, w in let d = (far(v.x - w.x, v.y - w.y) - w.z) / 2.2; return f + 1.1 * w.w * exp(-d * d) }
            let asked = held[i] > 0; if asked { held[i] = max(0, held[i] - dt); f = held[i] > Self.blows ? 0.02 : 2.4 }
            force[i] += (f - force[i]) * (1 - exp(-dt * (asked ? 7 : 2.5)))
        }
        if erupts < 3 { erupts += dt; force[Self.vents.count] = erupts < 3 ? 1 + 1.6 * sin(.pi * erupts / 3) : 1 }
        // A slab that stands between us and whoever we look at goes away for as long as it does.
        let e = a.eye.at, dx = a.at.x - e.x, dz = a.at.z - e.z, l = max(1e-6, dx * dx + dz * dz)
        for (i, s) in Self.slabs.enumerated() {
            let hides = [0.2, 0.7].contains { h in
                let x = s.x + sin(s.lean) * s.high * h, k = clamp(((x - e.x) * dx + (s.z - e.z) * dz) / l, 0, 0.93); return far(e.x + dx * k - x, e.z + dz * k - s.z) < s.wide * 0.5 + 0.35 + a.size * 0.5 * k
            }
            gone[i] = clamp(gone[i] + (hides ? 1 : -1) * dt * 1.6)
        }
        sip.z += dt; drip -= dt
        if drip < 0 {
            drip = 0.46; let x = a.at.x + sin(a.heading) * a.nose - Self.bowl.x, z = a.at.z + cos(a.heading) * a.nose - Self.bowl.z, d = far(x, z)
            if a.doing == "Action_Paddle", a.speed < 0.1, d < 0.9 { let k = min(1, 0.26 / max(d, 1e-6)); sip = SIMD4(Self.bowl.x + x * k, Self.bowl.z + z * k, 0, 0) }
        }
        sparks.step(a)
    }
    private mutating func go(from x: Double, _ z: Double, to i: Int) {
        waves[nextWave % 2] = SIMD4(x, z, 0, 1.25); nextWave += 1; due = (i, length(V3(x - Self.stones[i].x, 0, z - Self.stones[i].y)) / 3.2 + 0.25)
    }
    /// Out from there, and into one of the two nearest stones that isn't warm yet.
    mutating func happen(at p: V3, way: Double?, _ a: Around) { mine = 6; on(from: p.x, p.z) }
    private mutating func on(from x: Double, _ z: Double) {
        func off(_ i: Int) -> Double { let s = Self.stones[i]; return (s.x - x) * (s.x - x) + (s.y - z) * (s.y - z) }
        let l = Self.stones.indices.filter { $0 != hot }.sorted { off($0) < off($1) }; go(from: x, z, to: l[Int(chance.next() * 2)])
    }
    /// A stone gets warm by itself: the warmth goes on from where it was. If that was so before anybody looked, it is there already. The land alone is never so warm.
    mutating func hear(_ signal: String, _ level: Double) { guard signal == "Signal_Heat" else { return }; let now = level > 0.3; if now, heat == false, mine <= 0 { on(from: Self.stones[hot].x, Self.stones[hot].y) }; heat = now }
    /// The cracks glow up to a place as if a finger lay there, and go out again, and with them the stone nearest to it.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        guard let p = s.ground(turn, a.land, { crust.at($0.x, $0.z).d < 0.5 }) ?? s.ground(turn, a.land, { _ in true }) else { return nil }; func off(_ i: Int) -> Double { hypot(Self.stones[i].x - p.x, Self.stones[i].y - p.z) }
        if let i = Self.stones.indices.min(by: { off($0) < off($1) }), i != hot, off(i) < 2.4 { warm[i] = max(warm[i], 0.9) }; return Sign(at: p, kind: .ember, bits: 9, pressed: true)
    }
    private static let blows = 1.1
    /// How long ago the mountain was touched.
    private var erupts = 9.0, mountain = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    /// For a finger: the vents, as far as one sees their steam.
    func moving(_ a: Around) -> [Moving] { Self.vents.enumerated().map { i, v in Moving(at: V3(v.x, a.land.y(v.x, v.y) + 0.9 * v.z, v.y), size: 1.1 * v.z, matter: .steam, name: "heath_steam", which: i) } }
    /// The next time it blows at once, and the others after it, the nearest first.
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        if q.name == "heath_mountain" { // it clears its throat: more smoke for a moment, some of it in a ring, and a few sparks
            guard mountain.comes() else { return false }; erupts = 0
            gives.append(Thrown(V3(23.5, 18.5, -104), .ember, [Answers.Part(.puff, .drifts, 8, 0.06, .dust, wide: 0.35, quick: 0.5), Answers.Part(.chip, .falls, 6, 0.016, .spark, wide: 0.1, quick: 1.3, late: 0.2)])); return true
        }
        guard q.name == "heath_steam", held.indices.contains(q.which) else { return false }; touched += 1; if touched % 2 == 1 { held[q.which] = Self.blows + 1.1; return false }
        func off(_ i: Int) -> Double { hypot(Self.vents[i].x - q.at.x, Self.vents[i].y - q.at.z) }; let l = Self.vents.indices.sorted { off($0) < off($1) }; for (k, i) in l.enumerated() { held[i] = Self.blows + 0.3 * Double(k) }; return false
    }
    /// Which one is the warm one a finger may say.
    func under(_ near: (V3) -> Double, _ on: Spot?) -> Int? { on.flatMap { o in Self.stones.firstIndex { (o.x - $0.x) * (o.x - $0.x) + (o.z - $0.y) * (o.z - $0.y) < $0.z * $0.z } } }
    mutating func ring(_ x: Double, _ z: Double, _ strength: Double, _ land: Land) -> Bool { guard hypot(x - Self.bowl.x, z - Self.bowl.z) < 0.32 else { return false }; sip = SIMD4(x, z, 0, 0); return true }
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { mine = 6; go(from: a.at.x, a.at.z, to: thing); return true }
    func spot(_ place: String) -> Place.Corner? { place == "PlaceKind_WarmStones" || place == "PlaceKind_Den" ? .init(x: Self.stones[hot].x, z: Self.stones[hot].y, face: nil, side: nil, r: 0) : nil }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; func g(_ i: Int) -> Float { i < gone.count ? Float(gone[i]) : 0 }
        let s = Self.stones.indices.map { row(Self.stones[$0], looks[$0]) }, w = waves.map { w -> F4 in F4(Float(w.x), Float(w.y), Float(w.z), w.z > 26 ? 0 : Float(w.w)) }
        d.told = Setting.rows(HeathTold(stone: (s[0], s[1], s[2], s[3], s[4]), wave: (w[0], w[1]), calm: F4(calm), sip: F4(sip), gone: (F4(g(0), g(1), g(2), g(3)), F4(g(4), g(5), g(6), g(7)), F4(g(8), g(9), g(10), g(11)), F4(g(12), g(13), g(14), g(15))),
            bell: color("bell"), bell2: color("bell2"), stem: color("stem"), stem2: color("stem2"), steam: color("steam"), steam2: color("steam2")))
        d.lists = [puffs.flatMap { [$0.at, F4($0.when, $0.size, Float(force[$0.vent]), $0.lean)] }, a.hour > 0.3 ? sparks.drawn(c.color("gold", a.hour), a.eye.at) : []]
        // What glows lights whoever stands by it: the warm stone, and the nearest cracks.
        let glow = smooth(0.25, 0.8, a.hour), h = Self.stones[hot], fear = calm.w
        f.lamps([SIMD4(h.x, a.land.y(h.x, h.y) - 0.5, h.y, glow * warm[hot] * (1 - fear) * h.z * 1.7)] + crust.near(a.at.x, a.at.z).prefix(4).map {
            SIMD4($0.x, a.land.y($0.x, $0.y) - 0.3, $0.y, glow * (0.5 + 0.5 * a.size + 0.4 * fear) * (1 - smooth(1.1, 2.1 + a.size * 0.4, $0.z)))
        }, [V3](repeating: c.color("ember", a.hour), count: 6), pools: false)
    }
}


extension Place {
    static func heath(_ c: Country) -> Place {
        let crust = Crust()
        @Sendable func dome(_ x: Double, _ z: Double) -> Double {
            Heath.stones.reduce(0) { m, s in let d = ((x - s.x) * (x - s.x) + (z - s.y) * (z - s.y)).squareRoot() / (s.z * 1.06); return d < 1 ? max(m, 0.24 * s.z * (1 - d * d * d * d).squareRoot()) : m }
        }
        let land = Land(size: 120, cells: 512) { x, z in
            let q = crust.at(x, z), far = smooth(18, 46, (x * x + z * z).squareRoot())
            return 0.13 * (q.id - 0.5) * smooth(0.02, 0.3, q.d) - 0.05 * (1 - smooth(0, 0.16, q.d)) + 0.35 * hills(x * 0.07 + 3, z * 0.07, 2) + dome(x, z) + far * 1.2 * hills(x * 0.05, z * 0.05 + 8, 2)
        }
        var meshes: [Mesh] = [], pieces: [Piece] = [], lists = 0
        func add(_ m: Mesh, _ ways: Way..., shadow: Item.Shadow = .none) { for w in ways { pieces.append(Piece(w, .mesh(meshes.count), shadow: w.shadow == nil ? .none : shadow)) }; meshes.append(m) }
        func each(_ m: Mesh, _ w: Way, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows))); meshes.append(m); lists += 1 }
        add(land.mesh(rings: 110, around: 150, far: 59, center: (0, -4)), Way("thing_corner", "heath_ground"))
        for (r, h, s) in [(62.0, 2.2, 2.0), (88, 4.5, 5)] {
            add(.ridge(r: r, center: (0, -4), foot: -6, steps: 260) { f, _, _ in
                let q = (f * 46 + s).truncatingRemainder(dividingBy: 1)
                return h * (0.3 + 0.5 * hills(f * 16 + s, s, 2) + 0.42 * max(0, q < 0.72 ? q / 0.72 : (1 - q) / 0.28) * (0.3 + abs(sin(f * 90 + s))))
            }, Way("land_corner", "ridge", both: true))
        }
        // All slabs are one mesh, and each corner knows whose it is. Those that are going away are drawn once more, as something one sees through.
        add(.together(Heath.slabs.enumerated().map { i, s in Mesh.slab(wide: s.wide, high: s.high, thick: 0.16 + s.high * 0.09, seed: UInt32(i + 3)).two("#ffffff", "#ffffff", at: V3(s.x, land.y(s.x, s.z) - 0.1, s.z), turnX: -0.16, turnY: s.turn, turnZ: -s.lean).marked(Double(i)) }),
            Way("heath_slab_corner", "heath_slab", shadow: "paper_shadow"), Way("heath_going_corner", "heath_slab", clear: true), shadow: .still)
        add(.crater(22, -104, wide: 36, high: 21), Way("thing_corner", "heath_mountain"))

        // It stands on the ground as it is: nothing in the land knows of it.
        let b = Heath.bowl, by = land.y(b.x, b.z) - 0.03
        add(.hollow(at: V3(b.x, by, b.z)), Way("thing_corner", "heath_stone", shadow: "paper_shadow"), shadow: .still)
        var water = Mesh.disc(r: 0.4, at: .zero, around: 24); for i in water.vertices.indices { let p = water.vertices[i].p; water.vertices[i].p = V3(p.x + b.x, by + 0.125, p.z * 0.9 + b.z) }
        add(water, Way("thing_corner", "heath_bowl"))

        var r = Chance(7); let clouds = heaps([[0.12, 380, 120, 120, 20], [-0.34, 360, 92, 90, 16], [0.5, 400, 150, 130, 22], [-0.9, 350, 110, 120, 20], [1.5, 360, 100, 120, 22], [2.6, 370, 120, 130, 20], [3.7, 360, 90, 110, 18], [4.6, 380, 130, 140, 22]], &r)
        var s = Setting(Heath(crust, Heath.vents.map { (V3($0.x, land.y($0.x, $0.y) - 0.05, $0.y), $0.z) } + [(V3(23.5, 18.5, -104), 13), (V3(b.x, by + 0.1, b.z - 0.1), 0.3)], &r))
        each(.square, Way("heath_steam_corner", "heath_steam", both: true, soft: true), 2); each(Motes.mesh(0.011), Motes.way, 3)
        // Heather, along the breaks and thick where it is warm below. None on the plates where somebody wants to walk.
        s.growths = [Growth([.init(shape: .heather(7, bells: 5, 2), to: 9, per: 9, kept: 120), .init(shape: .heather(6, bells: 3, 4), to: 20, per: 6, kept: 240), .init(shape: .heather(4, bells: 2, 6), to: 44, per: 3, kept: 620)], square: 2.6, seed: 5) { x, z in
            let q = crust.at(x, z), n = hills(x * 0.16 + 4, z * 0.16 + 1, 2), lane = smooth(1.3, 2.6, (x * x + (z + 0.9) * (z + 0.9) * 0.81).squareRoot())
            return (1 - dome(x, z) * 9) * lane * clamp(smooth(0.3, 0.06, q.d) * smooth(-0.02, 0.1, n) + smooth(0.16, 0.24, n))
        }]
        s.meshes = meshes; s.pieces = pieces + [Piece(Way("heath_heather_corner", "heath_heather", both: true), .plants(0))]

        var p = Place(c, land, s, crust: crust, clouds: clouds); p.center = (0, -4); p.band = 0.15; p.disc = 1.5; p.pale = 0.2; p.side = 0.06; p.blocks = Heath.slabs.map { V3($0.x, $0.z, $0.wide * 0.5) } + [V3(b.x, b.z, 0.34)]
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let plates = Corner(x: 0, z: -0.9, face: nil, side: nil, r: 1.8), bank = Corner(x: -3.3, z: -1.6, face: nil, side: nil, r: 0.4), stone = Corner(x: Heath.stones[0].x, z: Heath.stones[0].y, face: nil, side: nil, r: 0), pool = Corner(x: b.x - 0.72, z: b.z - 0.08, face: 1.45, side: nil, r: 0)
        p.spots = ["PlaceKind_BlackPlates": plates, "PlaceKind_HeatherBank": bank, "PlaceKind_WarmStones": stone, "PlaceKind_SteamPool": pool, "PlaceKind_TiltedSlab": .init(x: -2.3, z: -6.9, face: nil, side: nil, r: 0.3),
            "PlaceKind_Clearing": plates, "PlaceKind_StreamBank": pool, "PlaceKind_Thicket": bank, "PlaceKind_Den": stone]
        return p
    }
}

extension Mesh {
    /// Every corner by itself, and every face flat. What has no area is left out.
    func flat() -> Mesh {
        var m = Mesh()
        for t in stride(from: 0, to: indices.count, by: 3) {
            let p = (0..<3).map { vertices[Int(indices[t + $0])] }, n = cross(p[1].p - p[0].p, p[2].p - p[0].p), l = length(n); guard l > 1e-9 else { continue }
            for var v in p { v.n = n / l; m.indices.append(UInt32(m.vertices.count)); m.vertices.append(v) }
        }
        return m
    }
    /// A plate that the ground has pushed up on its edge: a cut slab, with one corner higher than the rest.
    static func slab(wide: Double, high: Double, thick: Double, seed: UInt32) -> Mesh {
        var r = Chance(seed); let a = 0.3 + r.next(-0.06, 0.1), b = (0.27 + r.next(-0.05, 0.05), 0.55 + r.next(-0.05, 0.08)), c = 0.16 + r.next(-0.06, 0.1), d = (-0.2 + r.next(-0.05, 0.05), 0.72 + r.next(-0.06, 0.06)), e = 0.34 + r.next(-0.1, 0.06)
        return block([(-0.62, -0.25), (0.62, -0.25), (0.5, a), b, (c, 1), d, (-0.46, e)].map { ($0.0 * wide, $0.1 * high) }, deep: thick / 2) // from the corner from where one sees all others
    }
    /// The mountain it all came from: a cone that has lost its top, and one side of it.
    static func crater(_ x: Double, _ z: Double, wide: Double, high: Double) -> Mesh {
        let n = 22; var m = Mesh()
        for (j, (r, h)) in [(1.0, 0.0), (0.62, 0.3), (0.38, 0.66), (0.25, 0.97)].enumerated() { for i in 0...n {
            let a = Double(i) / Double(n) * 6.2832, no = j == 3 ? 0.16 * exp(-((a - 0.5) / 0.5) * ((a - 0.5) / 0.5)) + 0.03 * sin(Double(i) * 2.7) : 0, k = 1 + 0.07 * sin(Double(i) * 1.9 + Double(j))
            m.vertices.append(Vertex(V3(x + sin(a) * r * wide * k, (h - no) * high, z + cos(a) * r * wide * k)))
            if j > 0, i > 0 { let q = UInt32(j * (n + 1) + i), w = UInt32(n); m.indices += [q - w - 2, q - w - 1, q - 1, q - w - 1, q, q - 1] }
        } }
        m.smoothNormals(); return m
    }
    /// A stone with a hollow in it: a few rings, nine corners round, none of them quite where it should be.
    static func hollow(at: V3) -> Mesh {
        let rings = [(0.0, 0.05), (0.33, 0.06), (0.37, 0.15), (0.45, 0.185), (0.53, 0.14), (0.57, -0.12)], n = rings.count; var m = Mesh()
        for i in 0...9 { for (r, y) in rings { let a = Double(i) / 9 * .pi * 2, k = r * (1 + 0.09 * sin(a * 2 + 1) + 0.05 * sin(a * 5)); m.vertices.append(Vertex(V3(sin(a) * k, y, cos(a) * k * 0.9) + at)) } }
        for i in 0..<9 { for j in 0..<(n - 1) { let a = UInt32(j + i * n), b = a + UInt32(n); m.indices += [a, b, a + 1, b + 1, a + 1, b] } }
        return m.flat()
    }
}

extension Sprout {
    /// Heather: stalks with small bells to both sides, several from one root. Part 1 are the bells.
    static func heather(_ n: Int, bells: Int, _ seed: UInt32) -> Sprout {
        var r = Chance(seed), s = Sprout(); let many = n > 4
        for i in 0..<n {
            let a = Double(i) / Double(n) * 6.28 + r.next(-0.3, 0.3), d = r.next(0.02, 0.2), le = r.next(0.2, 0.62), l = r.next(0.7, 1.05) * (1.1 - le * 0.5), x = cos(a), z = sin(a), w = 0.022
            func at(_ t: Double) -> V3 { V3(x * (d + le * t * t), l * t, z * (d + le * t * t)) }
            s.join([s.add(V3(x * d - z * w, 0, z * d + x * w), 0, 0), s.add(V3(x * d + z * w, 0, z * d - x * w), 0, 0), s.add(at(1), 1, 0)])
            for q in many ? [a + 1.2, a + 2.9] : [a + 1.57] { for b in 0..<bells {
                let step = 0.76 / Double(bells), t = 0.22 + Double(b) * step, c = at(t), e = at(t + step * 0.55), f = at(min(1.08, t + step * 1.45)), w = (many ? 0.19 : 0.26) * (1.1 - t * 0.75)
                for side in [-1.0, 1] { s.join([s.add(c, t, 1), s.add(e + V3(cos(q) * w * side, w * 0.5, sin(q) * w * side), t + step * 0.5, 1), s.add(f, t + step, 1)]) }
            } }
        }
        return s
    }
}
