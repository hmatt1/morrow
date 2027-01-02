// 3 Lantern marsh. Evening reeds, black water one can wade in, big pale flowers that open at dusk. What happens there: lights.
//
// The lights have a reason. By day they sleep in the flowers. When it gets dark each flower opens and lets its own out, and they go to whoever is alone
// in the dark. They keep watch over a sleeper, and when somebody is afraid they hide in the flowers, which shut, all but one. It stays. And every
// step in the water makes a ring of light.
import Foundation

/// What the marsh's shaders are told. In memory as the struct of the same name in Morrow/Countries/Marsh.metal; a test compares the two.
struct MarshTold: Sendable { var pond: Pond, petal = F4.zero, petal2 = F4.zero, heart = F4.zero, reed = F4.zero, reed2 = F4.zero, head = F4.zero }

struct Marsh: Scenery {
    struct Flower: Sendable {
        let top, rest: V3, size: Double
        /// How dark it has to be for it to open. Each has its own mind about that.
        let mood: Double
        var open = 0.0, quick = 0.0, lit = 0.0, turn: Turn
        /// How long it still stays shut because somebody touched it.
        var shut = 0.0
        init(top: V3, rest: V3, size: Double, mood: Double) { self.top = top; self.rest = rest; self.size = size; self.mood = mood; turn = Self.turned(rest) }
        static func turned(_ v: V3) -> Turn { Turn(axis: V3(0, 1, 0), angle: v.y) * Turn(axis: V3(1, 0, 0), angle: v.x) * Turn(axis: V3(0, 0, 1), angle: v.z) }
    }
    private(set) var flowers: [Flower], lights: Lights, motes = Motes(16, fall: 0.01, reach: 6, high: 2.2), rings = Rings()
    /// One of them that a finger has called, where to and for how long; for how long all of them stay dark; and how often a finger has asked.
    private var lured: (which: Int, at: V3, left: Double)?, hush = 0.0, touched = 0
    /// How long the lights still gather because somebody called them, and until the next ring where somebody walks or drinks.
    private var gather = 0.0, drip = 0.4, ball: V3?, still = false, out = false, eggs = 0.0

    /// Somebody has called the lights, or life says that they are out, and they come.
    var gathers: Bool { gather > 0 || out }
    mutating func hear(_ signal: String, _ level: Double) { if signal == "Signal_Fireflies" { out = level > 0.1 } }

    init(_ flowers: [Flower], _ chance: inout Chance) { self.flowers = flowers; lights = Lights(34, size: 0.026, speed: 1.3, &chance) }

    mutating func stand(_ here: [String: [[Double]]]) {
        still = true; lights.stand(here["lights"] ?? []); motes.stand(here["motes"] ?? []); rings.stand(here["rings"] ?? [])
        for (i, f) in (here["flowers"] ?? []).enumerated() { flowers[i].open = f[0]; flowers[i].lit = f[1]; flowers[i].turn = Turn(SIMD4(f[2], f[3], f[4], f[5])) }
    }

    mutating func step(_ a: Around) {
        let dt = a.dt, dark = a.hour, afraid = a.fear > 0.35, n = flowers.count, every = (a.cradle?.bright ?? 0) > 0.05, near = every ? Array(flowers.indices) : []; gather = max(0, gather - dt)
        for i in flowers.indices {
            var f = flowers[i]; f.shut = max(0, f.shut - dt); f.quick += ((((dark > f.mood || near.contains(i)) && f.shut == 0 && a.fear <= 0.4 ? 1 : 0) - f.open) * 5 - f.quick * 3.6) * dt; f.open = clamp(f.open + f.quick * dt, 0, 1.04)
            let home = stride(from: i, to: lights.list.count, by: n).filter { length(lights.list[$0].p - f.top) < 1 }.count; f.lit += (min(1, Double(home) / 2) * f.open - f.lit) * (1 - exp(-dt * 2))
            let w = a.wind.at(f.top.x, f.top.z), k = Double(i); f.turn = Flower.turned(f.rest + V3(0.03 * sin(a.t * 0.8 + k) + w.z * 0.25, 0, 0.03 * sin(a.t * 0.7 + k * 2) - w.x * 0.25)); flowers[i] = f
        }
        if let l = lured { lured = l.left < dt ? nil : (l.which, l.at, l.left - dt) }; hush = max(0, hush - dt); let lure = lured, quiet = hush
        let all = flowers, s = a.size, called = gathers, shell = a.cradle?.born.map { $0 > 3 } ?? false, half = Beginning.of("marsh").goes!; eggs = a.cradle?.bright ?? 0
        lights.step(a, goal: { i in
            let home = all[i % n]; if let l = lure, l.which == i { return .init(at: l.at, r: 0.05) }
            // One of them is always there, whatever happens.
            if i == 0 { return .init(at: V3(a.at.x + 0.1, a.at.y + s * (afraid ? 0.55 : 0.8), a.at.z + 0.15), r: afraid ? 0.16 : s * 0.7) }
            if i == 1, shell { return .init(at: V3(half[0], 0.13, half[1]), r: 0.05) } // one of them has moved into half a shell
            if home.open < 0.35 { return .init(at: home.top + V3(0, home.size * 0.3, 0), r: 0.05) }
            if afraid { return .init(at: home.top + V3(0, 0.05, 0), r: 0.06) }
            if i % 3 == 0 || called || a.asleep { return .init(at: V3(a.at.x, a.at.y + s * (a.asleep ? 0.55 : 0.35), a.at.z), r: s * (0.75 + Double(i % 5) * 0.14) + 0.25) }
            return .init(at: home.top + V3(0, 0.12, 0), r: home.size * 1.5 + 0.15)
        }, on: { i in if i == lure?.which { return 1 }; if quiet > Double(i % 7) * 0.25 { return 0 }; return i == 0 ? smooth(0.3, 0.45, dark) : i == 1 && shell ? 1 : all[i % n].open < 0.3 || a.fear > 0.4 ? 0 : 1 })
        motes.step(a); rings.step(dt); touch(a)
    }
    /// Where its feet, its nose or the ball touch the water, there are rings.
    private mutating func touch(_ a: Around) {
        func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
        drip -= a.dt
        if drip < 0 {
            drip = 0.46; if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.65) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * a.nose, a.at.z + cos(a.heading) * a.nose, 0.8) }
        }
        if let b = a.ball, let was = ball, was.y > 0.3, b.y <= 0.3, b.y < was.y { ring(b.x, b.z, 0.6) }
        ball = a.ball
    }
    func water(_ x: Double, _ z: Double) -> Double? { 0 }
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard land.y(x, z) < -0.005 else { return false }; rings.add(x, z, k); return true }
    /// A flower that is touched shuts for a while, and its lights go in. Touched again, it opens.
    func under(_ near: (V3) -> Double, _ on: Spot?) -> Int? { flowers.firstIndex { near($0.top) < 34 } }
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { flowers[thing].shut = flowers[thing].shut > 0 ? 0 : 5; return false }
    private var pads = Seldom(), drowned = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    /// A light that is touched comes up to the glass. The next time all of them go out, and come on again one after the other.
    func moving(_ a: Around) -> [Moving] { lights.list.indices.filter { lights.list[$0].on > 0.3 }.map { Moving(at: lights.list[$0].p, size: 0.12, matter: .star, name: "light", which: $0) } }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch (q.name, q.matter) {
        case ("marsh_pad", _): // somebody was sitting on it, and jumps into the water
            rings.add(q.at.x, q.at.z, 1.1); guard pads.comes() else { return false }
            gives.append(Thrown(q.at, .leaf, [Answers.Part(.runner, .falls, 1, 0.055, .beast, wide: 0.04, quick: 1.35), Answers.Part(.chip, .falls, 4, 0.014, .water, late: 0.55)])); return true
        case ("marsh_stalk", _): // its flower stirs, and the water round its foot
            func off(_ f: Flower) -> Double { hypot(f.top.x - q.at.x, f.top.z - q.at.z) }; guard let i = flowers.indices.min(by: { off(flowers[$0]) < off(flowers[$1]) }) else { return false }; flowers[i].quick += flowers[i].open < 0.4 ? 7 : -6; rings.add(q.at.x, q.at.z, 0.8); return false
        case ("marsh_ridge", .wood): // a light goes on in one of the drowned trees, and out again
            guard drowned.comes() else { return false }; gives.append(Thrown(q.at, .ember, [Answers.Part(.puff, .drifts, 1, 0.045, .spark, wide: 0, quick: 0.1)])); return true
        case ("light", _): break
        default: return false
        }
        touched += 1; let way = a.eye.at - q.at
        if touched % 2 == 1 { lured = (q.which, q.at + way * 0.35, 2.4) } else { hush = 2.6 }; return true
    }
    /// One of them stirs, as if somebody had touched it: a shut one opens a little, an open one shuts a little. The water under it says so, too.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        let l = flowers.indices.filter { s.sees(flowers[$0].top, edge: 0.04) && length(flowers[$0].top - s.eye) < 16 }.sorted { length(flowers[$0].top - s.eye) / flowers[$0].size < length(flowers[$1].top - s.eye) / flowers[$1].size }; guard !l.isEmpty else { return nil }; let i = l[turn % min(2, l.count)], f = flowers[i]; flowers[i].quick += f.open < 0.4 ? 7 : -6; flowers[i].lit = 1; rings.add(f.top.x, f.top.z + 0.25, 0.7); return Sign(at: f.top, kind: .light)
    }
    /// They all come. Flowers that are still shut stir, and the water says where.
    mutating func happen(at p: V3, way: Double?, _ a: Around) {
        gather = 9; for i in flowers.indices { flowers[i].shut = 0 }; for i in flowers.indices where a.hour <= flowers[i].mood { flowers[i].quick += 2 }
        lights.lift(1.2); for i in 0..<3 { let k = Double(i); rings.add(p.x + sin(k * 2) * 0.4, p.z + cos(k * 2) * 0.4, 1.2 + k * 0.4) }
    }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> V3 { c.color(n, a.hour) }; let heart = color("heart"), disc = color("disc"), dark = still ? 1 : max(eggs, smooth(0.3, 0.5, a.hour))
        let pond = Pond(wind: 0.32, clear: 1, glow: disc + (heart - disc) * 0.35, rings, a.eye, 0)
        d.told = Setting.rows(MarshTold(pond: pond, petal: row(color("petal"), 1), petal2: row(color("petal2"), 1), heart: row(heart, 1), reed: row(color("reed"), 1), reed2: row(color("reed2"), 1), head: row(color("head"), 1)))
        d.lists = [flowers.flatMap { [row($0.top, $0.open), F4($0.turn.v), F4(Float($0.size), Float($0.lit * dark), 0, 0)] }, lights.drawn(heart), motes.drawn(color("flash"), a.eye.at)]
        // The nearest flowers are lamps, too, and so is the light that stays: what is near them gets a rim of light.
        let round = V3(a.at.x, 0, a.at.z), near = flowers.sorted { length($0.top - round) < length($1.top - round) }.prefix(4), one = lights.list[0]
        f.lamps(near.map { SIMD4($0.top.x, $0.top.y + 0.1, $0.top.z, $0.lit * dark * (1.1 + $0.size * 1.6)) } + [SIMD4(one.p.x, one.p.y, one.p.z, one.on * max(eggs, smooth(0.3, 0.5, a.hour)) * (0.7 + a.size * 0.7))], [V3](repeating: heart, count: 5), pools: true)
    }
}

extension Place {
    /// x, z, half as wide, half as deep.
    private static let isles: [(x: Double, z: Double, a: Double, b: Double)] = [(-1.9, -1.5, 1.7, 1.1), (-6.2, -5.6, 2.6, 1.9), (6.4, -7.6, 2.2, 2.8), (-3.6, -13.5, 3, 2), (9.5, -1.5, 1.7, 1.5), (-9.5, 1.5, 2, 2.4), (3, 6.5, 2.4, 1.6)]
    /// Where flowers stand: x, z, how tall, how large, which way they nod.
    private static let lanterns: [(x: Double, z: Double, tall: Double, size: Double, nod: Double)] = [(1.75, -1.7, 1.12, 0.46, 0.5), (2.35, -2.35, 0.7, 0.3, -0.6), (-2.5, -2.7, 1.5, 0.58, 0.9), (-3.2, -2.1, 0.84, 0.34, -0.4),
        (4.4, -5.4, 1.9, 0.7, -0.7), (-0.9, -6.2, 1.35, 0.52, 0.3), (-6.9, -7.2, 2.2, 0.78, 1.2), (1.5, -10.8, 1.8, 0.66, -0.2), (7.4, -10.4, 2.3, 0.8, 0.4)]

    static func marsh(_ c: Country) -> Place {
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        @Sendable func wall(_ x: Double, _ z: Double) -> Double { smooth(13, 21, (x * x * 1.3225 + (z + 4) * (z + 4)).squareRoot() + 2.5 * hills(x * 0.12, z * 0.12, 2)) }
        let land = Land(size: 96, cells: 320) { x, z in
            let isle = isles.reduce(0) { m, i in max(m, 1 - smooth(0.55, 1.25, far((x - i.x) / i.a, (z - i.z) / i.b) + 0.35 * hills(x * 0.7 + i.x, z * 0.7, 2))) }
            return -0.13 + 0.05 * hills(x * 0.5, z * 0.5, 2) + 0.42 * isle + 0.55 * wall(x, z) + 0.05 * hills(x * 1.3, z * 1.3, 2) * isle
        }
        var r = Chance(7), meshes: [Mesh] = [], pieces: [Piece] = []
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        add(land.mesh(rings: 84, around: 150, far: 47, center: (0, -4)), Way("thing_corner", "marsh_ground"))
        // Behind the reeds more reeds, as if cut from paper, and further off trees that have drowned.
        func comb(_ h: Double, _ n: Double, _ s: Double) -> (Double, Double, Double) -> Double {
            { f, _, _ in h * (0.7 + 0.5 * hills(f * 23 + s, s, 2)) + h * 0.5 * abs((f * n).truncatingRemainder(dividingBy: 1) - 0.5) * (0.4 + 0.9 * abs(sin(f * n * 1.7 + s))) }
        }
        for (i, m) in [Mesh.ridge(r: 27, center: (0, -4), foot: -2, steps: 760, height: comb(2.1, 190, 3)), .ridge(r: 40, center: (0, -4), foot: -2, steps: 520, height: comb(3.6, 130, 7)),
            .ridge(r: 62, center: (0, -4), foot: -3, steps: 160) { f, _, _ in 4 + 4.6 * hills(f * 14, 3, 3) + 2 }].enumerated() { add(m.marked(Double(i)), Way("thing_corner", "marsh_ridge", both: true)) }
        add(.disc(r: 34, at: V3(0, 0, -4), around: 72), Way("thing_corner", "still_water"))

        // Leaves on the water, round, with a cut.
        var pads: [Mesh] = []
        for i in 0..<46 {
            let g = r.next(0, 6.283), d = 2.4 + r.next() * 8, by = lanterns[i % lanterns.count], x, z: Double
            if i < 27 { x = by.x + cos(g) * r.next(0.3, 1.1); z = by.z + sin(g) * r.next(0.3, 1) } else { x = cos(g) * d; z = sin(g) * d - 3 }
            let s = r.next(0.13, 0.34); if land.y(x, z) > -0.03 || far(x - 0.3, z + 0.2) < 1.5 { continue }
            pads.append(.leaf(s, from: g).two("#ffffff", "#ffffff", at: V3(x, 0.012 + 0.002 * Double(i % 4), z)))
        }
        var stalks: [Mesh] = [], flowers: [Marsh.Flower] = []
        for f in lanterns {
            let y = land.y(f.x, f.z), top = V3(f.x + sin(f.nod * 2) * f.tall * 0.22, y + f.tall, f.z + cos(f.nod * 2) * f.tall * 0.1)
            stalks.append(Mesh.limb([V3(f.x, y - 0.1, f.z), V3(f.x - f.nod * 0.06, y + f.tall * 0.5, f.z), top], 0.024 * (0.6 + f.tall), 0.014 * (0.6 + f.tall), n: 9, around: 5, knots: 0).two("#ffffff", "#ffffff"))
            flowers.append(.init(top: top, rest: V3(cos(f.nod * 2) * 0.3 + 0.2, f.nod, sin(f.nod * 2) * -0.4), size: f.size, mood: r.next(0.36, 0.52)))
        }
        add(.together(pads), Way("thing_corner", "marsh_pad"), mirrored: true); add(.together(stalks), Way("thing_corner", "marsh_stalk"), mirrored: true)
        // These move, and there are several of each: their places come with every picture, in the order of `lists` in `tell`.
        var lists = 0; func each(_ m: Mesh, _ w: Way, _ rows: Int, shadow: Item.Shadow = .none, mirrored: Bool) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows), shadow: shadow, mirrored: mirrored)); meshes.append(m); lists += 1 }
        each(.lantern, Way("lantern_corner", "lantern", shadow: "lantern_shadow", both: true), 3, shadow: .living, mirrored: true)
        each(.square, Lights.way, 2, mirrored: true); each(Motes.mesh(0.012), Motes.way, 3, mirrored: false)

        var s = Setting(Marsh(flowers, &r)); s.mirror = 0; s.tilt = 0.025; s.over = 0.4; s.meshes = meshes
        // Reeds stand together, and between their groups there is nothing. None grow where one would like to look. Then moss and short grass on the islands.
        s.growths = [
            Growth([.init(shape: .reeds(4, 2, 0.017, 2, heads: true), to: 13, per: 15, kept: 220), .init(shape: .reeds(4, 1, 0.026, 6, heads: false), to: 34, per: 7, kept: 420)], square: 2.6) { x, z in
                let n = hills(x * 0.23 + 3, z * 0.23 + 9, 2), lane = smooth(1.6, 3.4, abs(x - 0.4 - 0.12 * z) + max(0, -z - 7) * 0.4), near = smooth(2.6, 4.2, (x * x + z * z).squareRoot())
                return clamp(smooth(0.06, 0.22, n) * 0.9 * lane * near + wall(x, z) * 0.9) * (land.y(x, z) > -0.4 ? 1 : 0)
            },
            Growth([.init(shape: Sprout(blades: 5, bend: 2, wide: 0.022, spread: 0.16, seed: 4), to: 9, per: 30, kept: 140), .init(shape: Sprout(blades: 4, bend: 1, wide: 0.05, spread: 0.25, seed: 8), to: 20, per: 9, kept: 260)], square: 2.6, seed: 9) { x, z in
                smooth(0.05, 0.16, land.y(x, z)) * (1 - wall(x, z))
            },
        ]
        s.pieces = pieces + [Piece(Way("marsh_reed_corner", "marsh_reed", both: true), .plants(0), mirrored: true), Piece(Way("marsh_moss_corner", "marsh_moss", both: true), .plants(1))]

        var p = Place(c, land, s, heal: 6); p.center = (0, -4); p.band = 0.2; p.disc = 1.35; p.side = 0.12; p.blocks = lanterns.map { V3($0.x, $0.z, 0.12) }
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let water = Corner(x: 0, z: -0.6, face: nil, side: nil, r: 2.1), moss = Corner(x: -1.7, z: -1.4, face: nil, side: nil, r: 0.5), by = Corner(x: 1.3, z: -1.2, face: nil, side: nil, r: 0.5), nest = Corner(x: -5.6, z: -5, face: nil, side: nil, r: 0.3)
        p.spots = ["PlaceKind_BlackWater": water, "PlaceKind_MossIsland": moss, "PlaceKind_LanternFlowers": by, "PlaceKind_ReedNest": nest,
            "PlaceKind_Clearing": water, "PlaceKind_StreamBank": .init(x: 1.3, z: 0.5, face: 0.9, side: nil, r: 0), "PlaceKind_Thicket": by, "PlaceKind_Den": moss]
        return p
    }
}

extension Mesh {
    /// Which of several this is, for a shader that has a color for each: `mark` in Kit.h.
    func marked(_ n: Double) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].r = Float(n) }; return m }
    /// A round leaf that lies flat, with a cut in it. from: where round it that begins. open: how far round it goes until the cut.
    static func leaf(_ r: Double, from a: Double, around: Int = 16, open: Double = 5.75) -> Mesh {
        var m = Mesh(); let up = V3(0, 1, 0); m.vertices = [Vertex(.zero, up)]
        for i in 0...around { let b = a + Double(i) / Double(around) * open; m.vertices.append(Vertex(V3(cos(b) * r, 0, -sin(b) * r), up)) }
        for i in 1...around { m.indices += [UInt32(i), UInt32(i + 1), 0] }
        return m
    }
    /// A flower of one unit's size: six petals round five. Each is a broad leaf with a keel, that turns round its foot as the flower opens (Marsh.metal). In
    /// place of a color: how far along the petal, which of the two rings, and which way the petal stands.
    static let lantern: Mesh = {
        var m = Mesh()
        func ring(_ n: Int, _ long: Double, _ wide: Double, _ off: Double, _ kind: Double) {
            for i in 0..<n {
                let a = (Double(i) + off) / Double(n) * 6.2832, i0 = UInt32(m.vertices.count)
                for j in 0...5 {
                    let t = Double(j) / 5, w = wide * pow(sin(.pi * min(1, 0.16 + t * 0.84)), 0.75)
                    for s in [-1.0, 0, 1] { var v = Vertex(V3(s * w, t * long, 0.12 * long * sin(t * 2.6) - (s != 0 ? 0 : 0.12 * w))); v.r = Float(t); v.g = Float(kind); v.b = Float(a); m.vertices.append(v) }
                    if j > 0 { for c in [0, 1] as [UInt32] { let q = i0 + UInt32(j) * 3 + c; m.indices += [q - 3, q - 2, q, q - 2, q + 1, q] } }
                }
            }
        }
        ring(6, 1, 0.42, 0, 0); ring(5, 0.74, 0.32, 0.5, 1); return m
    }()
}

extension Sprout {
    /// A reed: a long blade or two, and now and then a dark head.
    static func reeds(_ n: Int, _ bend: Int, _ wide: Double, _ seed: UInt32, heads: Bool) -> Sprout {
        var s = Sprout(blades: n, bend: bend, wide: wide, spread: 0.16, lean: (0.02, 0.24), long: (0.6, 1.15), seed: seed); guard heads else { return s }
        let x = 0.05, z = -0.04, r = 0.015, y0 = 0.95, y1 = 1.13; func at(_ a: Double, _ y: Double, _ r: Double) -> Int { s.add(V3(x + cos(a) * r, y, z + sin(a) * r), y, 2) }
        for i in 0..<3 { let a = Double(i) * 2.094, b = a + 2.094, q = [at(a, y0, r), at(b, y0, r), at(a, y1, r * 0.8), at(b, y1, r * 0.8)]; s.join([q[0], q[1], q[2], q[1], q[3], q[2]]) }
        let o = s.add(V3(x - 0.006, 0, z), 0, 1); s.add(V3(x + 0.006, 0, z), 0, 1); s.add(V3(x, 1.24, z), 1, 1); s.join([o, o + 1, o + 2]); return s
    }
}
