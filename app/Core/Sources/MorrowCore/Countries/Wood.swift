// 6 Giant wood. Trunks wider than the picture, ferns as high as houses, and next to no sky. What happens there: light.
//
// The land goes up, not away: no hill, no horizon. Everything lies in its second tone, and a shaft of sun comes down through one hole in the leaves.
// That is where whoever lives here wants to be, so the glade is wherever the light is. The word sends it somewhere else. When somebody is afraid it
// steps back behind them, and they are one more dark thing in a dark wood.
import Foundation

/// What the wood's shaders are told. In memory as the struct of the same name in Morrow/Countries/Wood.metal; a test compares the two.
struct WoodTold: Sendable {
    var bark = F4.zero, bark2 = F4.zero, rill = F4.zero, rill2 = F4.zero, fern = F4.zero, fern2 = F4.zero, cap = F4.zero, cap2 = F4.zero
    /// The light as one sees it in the air, and how thick it is.
    var beam_air = F4.zero
    /// How far each trunk and each root has opened, like a curtain with holes, 0 to 1.
    var gone = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
}

struct Wood: Scenery {
    /// A hole in the leaves: where its light comes down, how wide, and how far open it is.
    struct Shaft: Sendable { var x, z, r: Double, on = 1.0 }
    /// What may stand between us and whoever is there: lines of x, z, height and how thick.
    struct Curtain: Sendable { let at: [SIMD4<Double>], trunk: Bool }
    /// How many bits of dust float in each shaft. One sees them only there.
    static let dust = 26

    private(set) var shafts = [Shaft(x: 0, z: -0.8, r: 1.3), Shaft(x: 1.7, z: -9, r: 1.2), Shaft(x: -2.4, z: -15.5, r: 1.7), Shaft(x: -3.9, z: -3.5, r: 0.6)]
    private(set) var goal = (x: 0.0, z: -0.8), gone: [Double], rings = Rings()
    private var x = Spring(0, hz: 0.5, damp: 1), z = Spring(-0.8, hz: 0.5, damp: 1), side = 1.0, drip = 0.4, chance = Chance(11), beams: [F4]?
    /// Whether life says that the sun has found a hole in the leaves (nil: it hasn't said anything yet), whether it just has, and how clear the sky over them is for that.
    /// Life says that the sun gets through just now.
    var sunlit: Bool { found == true }
    private var found: Bool?, due = false, clear = 0.0
    /// For so long what life says may only be what a hand has done.
    private var mine = 0.0
    private let curtains: [Curtain], blocks: [V3], motes: [F4], level: Double

    init(_ curtains: [Curtain], blocks: [V3], level: Double, _ chance: inout Chance) {
        self.curtains = curtains; self.blocks = blocks; self.level = level; gone = curtains.map { _ in 0 }; motes = (0..<(Self.dust * 4)).map { _ in let a = chance.next(-1, 1), b = chance.next(), c = chance.next(-1, 1); return F4(Float(a), Float(b), Float(c), Float(chance.next())) }
    }
    mutating func stand(_ here: [String: [[Double]]]) {
        for (i, s) in (here["shafts"] ?? []).prefix(4).enumerated() { shafts[i] = Shaft(x: s[0], z: s[1], r: s[2]) }
        beams = here["beams"]?.map { F4(SIMD4($0)) }; if let g = here["gone"]?.first { gone = g }; rings.stand(here["rings"] ?? [])
    }

    /// The light goes to another place by itself, and as long as it stands there no cloud goes over the others. If that was so before anybody looked, it is there already.
    mutating func hear(_ signal: String, _ level: Double) { guard signal == "Signal_Sunshaft" else { return }; let now = level > 0.1; if now, found == false, mine <= 0 { due = true }; found = now }
    mutating func step(_ a: Around) {
        mine = max(0, mine - a.dt); if due { due = false; happen(at: a.at, way: nil, a); mine = 0 }; clear = clamp(clear + (found == true ? a.dt : -a.dt) / 4)
        let held = a.cradle?.held ?? 0, bright = a.cradle?.bright ?? 0; if a.cradle != nil { goal = (a.at.x, a.at.z) }
        // Afraid: the light is behind it, and one sees only that somebody is there.
        let dt = a.dt, fear = smooth(0.25, 0.7, a.fear), r = clamp(0.75 + a.size * 0.95, 1, 2.3), c = cos(a.us), s = sin(a.us); var to = goal
        if fear > 0 { let d = (r * 1.25 + a.size * 0.4 + 0.25) * fear; to = (mix(to.x, a.at.x - s * d + c * d * 0.2, fear), mix(to.z, a.at.z - c * d, fear)) }
        sincePulled += dt; let hz = mix(1.7, 0.5, smooth(0.8, 2, sincePulled)); x.hz = hz; z.hz = hz
        shafts[0].x = x.step(dt, to.x + 0.1 * wander(a.t * 0.08, 3)); shafts[0].z = z.step(dt, to.z + 0.1 * wander(a.t * 0.07, 4)); shafts[0].r = r * (1 + 0.05 * sin(a.t * 0.4)) * (1 - 0.25 * held) * (1 + 0.9 * bright)
        tug.x.step(dt, 0); tug.z.step(dt, 0); shafts[0].x += tug.x.x; shafts[0].z += tug.z.x
        for i in 1..<4 { shafts[i].on = max(bright, clear, smooth(-0.75, -0.35, wander(a.t * 0.045, Double(i) * 7 + 1))) } // clouds go over the others
        open(a); rings.step(dt); touch(a)
    }
    /// What is between us and whoever we look at opens like a curtain with holes.
    private mutating func open(_ a: Around) {
        let e = a.eye.at, dx = a.at.x - e.x, dz = a.at.z - e.z, l = max(1e-6, dx * dx + dz * dz)
        for (i, c) in curtains.enumerated() {
            let hides = c.at.contains { q in
                let along = ((q.x - e.x) * dx + (q.y - e.z) * dz) / l, k = c.trunk ? clamp(along, 0, 0.95) : along, x = e.x + dx * k - q.x, z = e.z + dz * k - q.y, off = (x * x + z * z).squareRoot()
                return c.trunk ? off < q.w * 1.18 + 0.5 : along > 0 && along < 0.93 && off < a.size * 0.7 + q.w + 0.2 && q.z + q.w > mix(e.y, a.at.y, along) - 0.3
            }
            gone[i] = clamp(gone[i] + (hides ? 1 : -1) * a.dt * 1.6)
        }
    }
    /// Where its feet, its nose or the ball touch the water, there are rings.
    private mutating func touch(_ a: Around) {
        drip -= a.dt; guard drip < 0 else { return }; drip = 0.46; func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
        if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.5) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * 0.55, a.at.z + cos(a.heading) * 0.55, 0.5) }
    }
    /// The light goes a few steps to one side, and further off or nearer, but never out of the wood, and never to where nobody could lie.
    mutating func happen(at p: V3, way: Double?, _ a: Around) {
        mine = 6; side = way ?? -side; let d = 1.3 + a.size * 1.1, f = -0.5 - 0.5 * chance.next(), c = cos(a.us), s = sin(a.us)
        send(goal.x + c * side * d + s * d * f, goal.z - s * side * d + c * d * f, a.size)
    }
    private mutating func send(_ x: Double, _ z: Double, _ size: Double) {
        var x = clamp(x, -4, 4), z = clamp(z, -6, 4.5); let r = size * 0.45 + 0.15
        for _ in 0..<6 { for b in blocks { let dx = x - b.x, dz = z - b.y, l = max(1e-6, (dx * dx + dz * dz).squareRoot()), m = b.z + r; if l < m { x = b.x + dx / l * m; z = b.y + dz / l * m } } }
        goal = (x, z)
    }
    /// Where a finger taps near it, the light comes: how long ago that was.
    private var sincePulled = 9.0
    var discovered: Bool { sincePulled < 0.5 }
    /// The light goes a step to one side, as if somebody had pulled at it, and comes back.
    private var tug = (x: Spring(hz: 0.42, damp: 0.5), z: Spring(hz: 0.42, damp: 0.5))
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        let to = (turn % 2 == 0 ? 1.0 : -1) * shafts[0].r * 3.4, c = cos(a.us), i = sin(a.us); tug.x.v += c * to; tug.z.v -= i * to; let x = shafts[0].x + c * to * 0.35, z = shafts[0].z - i * to * 0.35; return Sign(at: V3(x, a.land.y(x, z), z), kind: .moss, bits: 4)
    }
    mutating func down(_ p: V3, on: Beneath, _ a: Around) { if on != .wall, a.cradle == nil, hypot(p.x - shafts[0].x, p.z - shafts[0].z) < shafts[0].r + 2.5 { send(p.x, p.z, a.size); mine = 6; sincePulled = 0 } }
    mutating func born(at p: V3, _ a: Around) {}
    private var bark = Seldom(), gate = Seldom(), fern = Seldom(), roof = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    /// The root that has let go of the ground: where its points are, as in `Place.roots`.
    private var arch: [V3] { curtains.filter { !$0.trunk }.dropFirst().first?.at.map { V3($0.x, $0.z, $0.y) } ?? [] }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "bark": // somebody looks out of a fold
            guard bark.comes() else { return false }; gives.append(Thrown(q.at, .wood, [Answers.Part(.eyes, .looks, 1, 0.08, .pale, wide: 0, late: 0.3), Answers.Part(.chip, .falls, 3, 0.018)])); return true
        case "root_bark": // moss comes off the gate, from one end to the other
            let l = arch; guard l.contains(where: { length($0 - q.at) < 1.5 }), gate.comes() else { return false }
            for (i, p) in l.dropLast().enumerated() { let late = 0.14 * Double(i); gives.append(Thrown(p, .leaf, [Answers.Part(.chip, .falls, 4, 0.02, wide: 0.35, quick: 0.5, late: late), Answers.Part(.leaf, .flutters, 2, 0.045, wide: 0.35, late: late)])) }; return true
        case "fern": // under a tall one somebody has been all the time
            guard q.size > 1.4, let root = q.root, fern.comes() else { return false }; gives.append(Thrown(root + V3(0, 0.45, 0), .leaf, [Answers.Part(.eyes, .looks, 1, 0.07, .pale, wide: 0, late: 0.35)])); gives.append(Thrown(q.at, .leaf, [Answers.Part(.leaf, .flutters, 3, 0.05, wide: 0.3)])); return true
        case "sky": // the roof lets go of a whole year
            guard roof.comes() else { return false }; gives.append(Thrown(q.at, .leaf, [Answers.Part(.leaf, .flutters, 14, 0.055, wide: 0.9), Answers.Part(.cone, .falls, 2, 0.045, .leaf, up: 0.4, wide: 0.5, late: 0.3)])); return true
        default: return false
        }
    }
    func water(_ x: Double, _ z: Double) -> Double? { level }
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard land.y(x, z) < level else { return false }; rings.add(x, z, k); return true }
    /// The glade is where the light is.
    func spot(_ name: String) -> Place.Corner? { ["PlaceKind_Glade", "PlaceKind_Clearing"].contains(name) ? .init(x: goal.x, z: goal.z, face: nil, side: nil, r: shafts[0].r * 0.6) : nil }

    /// Two rows for each shaft as one sees it in the air, a flat band that faces us: where it comes down and how wide, and which way its breadth lies.
    private func seen(_ a: Around, _ sun: V3) -> [F4] {
        shafts.flatMap { s -> [F4] in
            let y = a.land.y(s.x, s.z), e = V3(a.eye.at.x - s.x, a.eye.at.y - y, a.eye.at.z - s.z), f = max(1e-6, (e.x * e.x + e.z * e.z).squareRoot()), r = max(0.01, s.r * clamp(s.on)), side = normalize(cross(e, sun))
            return [row(V3(s.x + sun.x * (y / sun.y) - e.x / f * r * 0.9, y, s.z + sun.z * (y / sun.y) - e.z / f * r * 0.9), r), row(side, clamp(s.on))]
        }
    }
    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; let g = (gone + [0, 0]).map(Float.init), r = rings.list.map { F4($0) }, sun = V3(Double(f.sun.x), Double(f.sun.y), Double(f.sun.z)), beams = beams ?? seen(a, sun)
        func four(_ i: Int) -> F4 { F4(g[i * 4], g[i * 4 + 1], g[i * 4 + 2], g[i * 4 + 3]) }
        d.told = Setting.rows(WoodTold(bark: color("bark"), bark2: color("bark2"), rill: color("rill"), rill2: color("rill2"), fern: color("fern"), fern2: color("fern2"), cap: color("cap"), cap2: color("cap2"), beam_air: row(c.color("beam", a.hour), c.number("air", a.hour)),
            gone: (four(0), four(1), four(2), four(3), four(4)), ring: (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])))
        d.lists = [beams, motes.enumerated().flatMap { [$1, beams[$0 % 4 * 2], beams[$0 % 4 * 2 + 1]] }]
        let s = shafts.map { F4(Float($0.x), Float($0.z), Float($0.r * $0.on), 1) }; f.shaft = (s[0], s[1], s[2], s[3]); f.roof = color("roof")
    }
}

extension Place {
    /// x, z, how thick, how many folds. The first two make the picture: one goes out of it on the left, one on the right, and between them it goes on.
    private static let trunks: [Mesh.Trunk] = [(-4.7, -7.4, 3.0, 9), (6.1, -12, 3.3, 10), (-1.6, -22, 2.7, 9), (9.5, -27, 4, 11), (-12.5, -19, 4, 11), (3.4, -36, 3.2, 9), (9.4, 0.6, 3.5, 10), (-10, 2.4, 3.4, 10), (-7.6, 14, 3, 9), (8.6, 14.5, 3.2, 9), (0.5, 27, 4, 11), (-17, -6, 3.5, 9), (17.5, -12, 4, 10)]
        .enumerated().map { i, t in .init(x: t.0, z: t.1, r: t.2, folds: t.3, seed: 1.7 + Double(i) * 2.31) }
    /// Ferns as high as houses.
    private static let ferns: [(x: Double, z: Double, size: Double, turn: Double)] = [(-2.9, -3.9, 1.0, 0.16), (4.0, -5.4, 1.15, 0.45), (4.4, -2.6, 0.8, 0.8), (-5.6, -1.9, 1, 0.3), (1.2, -11.5, 0.9, 0.2), (-2.3, -12.5, 1.15, 0.7), (-0.4, -16, 1.2, 0.9), (4.4, -16, 1.3, 0.55),
        (5.4, 3.4, 1, 0.4), (-5.2, 4.4, 1.1, 0.65), (-4.6, 8.5, 1, 0.15), (5, 9, 1.1, 0.95), (1.8, -19, 1.2, 0.35), (-6.5, -14, 1.2, 0.5)]
    /// Roots: points, x, how high over the ground, z, and how thick they begin and end. The second one has let go of the ground: that is the gate.
    static let roots: [(at: [V3], from: Double, to: Double)] = [([V3(-3.4, 0.9, -5.2), V3(-2.6, 0.5, -3.9), V3(-2.3, 0.26, -2.7), V3(-3.0, 0.12, -1.5), V3(-3.6, -0.2, -0.6)], 0.46, 0.14),
        ([V3(4.3, 0.9, -9.6), V3(3.3, 1.9, -8.4), V3(2.2, 2.05, -7.3), V3(1.2, 1.5, -6.6), V3(0.65, 0.5, -6.2), V3(0.5, -0.4, -6.1)], 0.5, 0.3), ([V3(4.2, 0.5, -11), V3(2.6, 0.45, -11.4), V3(1.0, 0.3, -10.8), V3(-0.4, -0.25, -11)], 0.45, 0.14),
        ([V3(6.6, 0.9, -0.2), V3(5.2, 0.5, 0.4), V3(4.1, 0.25, 1.4), V3(3.2, -0.2, 1.9)], 0.5, 0.12), ([V3(-7.2, 0.8, 2.6), V3(-5.9, 0.45, 2.3), V3(-4.6, 0.25, 2.8), V3(-3.5, -0.2, 2.6)], 0.45, 0.12)]
    /// Where rain has stayed: x, z, how wide. Somebody drinks there, and the wood hangs in it upside down.
    static let woodPool = (x: -1.75, z: 0.95, r: 0.82)

    static func wood(_ c: Country) -> Place {
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        let trunks = trunks, pool = woodPool
        @Sendable func bank(_ x: Double, _ z: Double) -> Double { trunks.reduce(0) { m, t in let a = x - t.x, b = z - t.z; return max(m, exp(-max(0, (a * a + b * b).squareRoot() - t.r) / 1.5)) } }
        func floor(_ x: Double, _ z: Double) -> Double { 0.3 * hills(x * 0.2 + 4, z * 0.2, 2) + 0.07 * hills(x * 0.9, z * 0.9, 2) + 0.95 * bank(x, z) + 0.5 * smooth(5, 12, abs(x)) }
        @Sendable func toPool(_ x: Double, _ z: Double) -> Double { let a = (x - pool.x) * 0.86, b = z - pool.z; return ((a * a + b * b).squareRoot() + 0.12 * hills(x * 2.1, z * 2.1, 2)) / pool.r }
        let level = (0..<12).map { floor(pool.x + sin(Double($0) * 0.5236) * pool.r * 1.15, pool.z + cos(Double($0) * 0.5236) * pool.r) }.min()! - 0.05
        let land = Land(size: 110, cells: 600) { x, z in let q = toPool(x, z); return q > 1.3 ? floor(x, z) : mix(level - 0.24, floor(x, z), smooth(0.5, 1.3, q)) }

        var meshes: [Mesh] = [], pieces: [Piece] = [], blocks = trunks.map { V3($0.x, $0.z, $0.r * 1.12) }
        func add(_ m: Mesh, _ ways: Way..., shadow: Item.Shadow = .none) { for (i, w) in ways.enumerated() { pieces.append(Piece(w, .mesh(meshes.count), shadow: i == 0 ? shadow : .none)) }; meshes.append(m) }
        add(land.mesh(rings: 88, around: 144, far: 54, center: (0, -5)), Way("thing_corner", "wood_ground"))
        // Each trunk and each root knows its number. Those that hide somebody are left out of the first way, and drawn in the second one, with holes.
        add(.together(trunks.enumerated().map { i, t in Mesh.trunk(t, land, around: i < 2 ? 96 : 56, rings: i < 2 ? 26 : 16).numbered(i) }), Way("bark_corner", "bark"), Way("curtain_corner", "bark_curtain", clear: true))
        let lines = roots.map { q in (at: q.at.map { V3($0.x, land.y($0.x, $0.z) + $0.y, $0.z) }, from: q.from, to: q.to) }
        add(.together(lines.enumerated().map { i, q in Mesh.root(q.at, q.from, q.to).numbered(trunks.count + i) }), Way("bark_corner", "root_bark", shadow: "paper_shadow"), Way("curtain_corner", "root_curtain", clear: true), shadow: .still)
        for q in roots { for (i, p) in q.at.enumerated() {
            if p.y - q.from < 0.5 { blocks.append(V3(p.x, p.z, q.from * 1.1)) }
            if i + 1 < q.at.count { let o = q.at[i + 1]; if (p.y + o.y) / 2 - q.from < 0.5 { blocks.append(V3((p.x + o.x) / 2, (p.z + o.z) / 2, q.from * 1.1)) } }
        } }
        add(.crowd(r: 44, 26, wide: (1.4, 3.4), seed: 5), Way("thing_corner", "wood_far", both: true)); add(.crowd(r: 66, 30, wide: (2, 5), seed: 8), Way("thing_corner", "wood_far", both: true))
        add(.disc(r: pool.r * 1.5, at: V3(pool.x, level, pool.z)), Way("thing_corner", "wood_pool"))
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "wood_sky", both: true)) // three corners that know where they belong by their number

        // Toadstools: the only pale things.
        var stools: [(x: Double, z: Double, size: Double, turn: Double)] = []
        for (x, z, n, seed) in [(1.9, -3.3, 5, 1), (-2.1, -3.1, 4, 2), (2.7, 0.9, 4, 3), (-2.8, 1.6, 3, 4), (-0.3, -7.4, 4, 5), (2.9, -7.6, 3, 6)] as [(Double, Double, Int, Int)] {
            for i in 0..<n { let a = Double(i) * 2.4 + Double(seed), d = Double(i) * 0.1; stools.append((x + cos(a) * d * 1.8, z + sin(a) * d, [1, 0.62, 0.8, 0.42, 0.5][i] * (0.85 + 0.12 * Double(seed % 3)), 0)) }
            blocks.append(V3(x, z, 0.24))
        }
        let holds = trunks.map { Wood.Curtain(at: [SIMD4($0.x, $0.z, 0, $0.r)], trunk: true) } + lines.map { q in Wood.Curtain(at: q.at.map { SIMD4($0.x, $0.z, $0.y, q.from) }, trunk: false) }; var r = Chance(7)
        var s = Setting(Wood(holds, blocks: blocks + [V3(pool.x, pool.z, pool.r)], level: level, &r))
        func each(_ m: Mesh, _ w: Way, _ list: Int, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: list, rows: rows))); meshes.append(m) }
        each(.beam, Way("beam_corner", "beam", both: true, clear: true), 0, 2); each(.speck, Way("dust_corner", "dust", both: true), 1, 3)
        s.meshes = meshes

        // Ferns, folded along their ribs; small ones, where one doesn't stand; sorrel in companies; toadstools.
        @Sendable func open(_ x: Double, _ z: Double) -> Double { let b = (z + 0.8) * 0.8; return smooth(1.5, 2.6, (x * x + b * b).squareRoot()) * (1 - smooth(0.9, 0.99, bank(x, z))) }
        s.growths = [
            Growth([.init(shape: .fern(fronds: 9, pairs: 13, wide: 0.25, seed: 3), to: 16, per: 0.1, kept: 120), .init(shape: .fern(fronds: 8, pairs: 8, wide: 0.24, seed: 5, rib: false), to: 40, per: 0.1, kept: 300)], square: 4, at: ferns),
            Growth([.init(shape: .fern(fronds: 6, pairs: 8, wide: 0.24, seed: 9, rib: false), to: 9, per: 1.5, kept: 120), .init(shape: .fern(fronds: 5, pairs: 5, wide: 0.3, seed: 11, rib: false), to: 24, per: 0.9, kept: 260)], square: 3, seed: 12) { x, z in
                open(x, z) * smooth(1.35, 1.7, toPool(x, z)) * smooth(0.12, 0.3, hills(x * 0.42 + 2, z * 0.42 + 7, 2))
            },
            Growth([.init(shape: .sorrel(3, 2), to: 8, per: 6, kept: 160), .init(shape: .sorrel(2, 5), to: 16, per: 3, kept: 260)], square: 2.2, seed: 31) { x, z in
                smooth(1.05, 1.2, toPool(x, z)) * smooth(0.1, 0.16, hills(x * 0.8 + 11, z * 0.8 + 3, 2)) * smooth(0.5, 1.1, (x * x + (z + 0.8) * (z + 0.8)).squareRoot())
            },
            Growth([.init(shape: .toadstool, to: 30, per: 0.7, kept: 360)], square: 3, at: stools),
        ]
        s.pieces = pieces + [("fern_corner", "fern"), ("undergrowth_corner", "fern"), ("sorrel_corner", "sorrel"), ("toadstool_corner", "toadstool")].enumerated().map { Piece(Way($1.0, $1.1, both: true), .plants($0)) }

        var p = Place(c, land, s); p.center = (0, -5); p.band = 0.15; p.disc = 0; p.side = 0.02; p.blocks = blocks; p.after = [] // its sky is its own: a roof of leaves
        // The ontology's places here. The glade goes along with the light. The four of Wind country have a place as well, until life itself knows that there are others.
        let glade = Corner(x: 0, z: -0.8, face: nil, side: nil, r: 0.8), ferns = Corner(x: -0.9, z: -4.3, face: nil, side: nil, r: 0.5), rill = Corner(x: -0.94, z: 0.66, face: -1.15, side: -0.45, r: 0), under = Corner(x: -1.7, z: -2.3, face: nil, side: nil, r: 0.2)
        p.spots = ["PlaceKind_Glade": glade, "PlaceKind_FernHall": ferns, "PlaceKind_RootArch": .init(x: 2.3, z: -5.6, face: nil, side: nil, r: 0.4), "PlaceKind_Rill": rill, "PlaceKind_UnderRoots": under,
            "PlaceKind_Clearing": glade, "PlaceKind_StreamBank": rill, "PlaceKind_Thicket": ferns, "PlaceKind_Den": under]
        return p
    }
}

extension Mesh {
    struct Trunk: Sendable {
        let x, z, r: Double, folds: Int, seed: Double
        /// How far out it reaches, that way and that high: folds, which at its foot become roots like walls.
        func girth(_ a: Double, _ y: Double) -> Double {
            let low = exp(-max(0, y) / (r * 0.62)), f = abs(sin(a * Double(folds) * 0.5 + seed + 0.35 * sin(a * 2 + seed))), root = pow(1 - f, 1.6)
            return r * (0.9 - 0.09 * f + low * (0.16 + 0.92 * root * (0.7 + 0.5 * hills(cos(a) * 1.3 + seed, sin(a) * 1.3, 2))))
        }
    }
    /// A trunk from below the ground to above the picture. In place of a color: how far round it and how high a corner is, for its bark.
    static func trunk(_ t: Trunk, _ land: Land, around: Int, rings: Int, top: Double = 26) -> Mesh {
        var m = Mesh(); let w = around + 1, foot = land.y(t.x, t.z), lean = (sin(t.seed * 3) * 0.05, cos(t.seed * 5) * 0.03)
        for i in 0...rings { let y = top * pow(Double(i) / Double(rings), 2.1); for j in 0...around {
            let a = Double(j) / Double(around) * .pi * 2, r = t.girth(a, y), x = t.x + sin(a) * r + lean.0 * y, z = t.z + cos(a) * r + lean.1 * y
            var v = Vertex(V3(x, i > 0 ? foot + y - 0.35 : min(land.y(x, z), foot) - 0.6, z)); v.r = Float(a / (.pi * 2) * Double(t.folds) + t.seed); v.g = Float(y); m.vertices.append(v)
            if i > 0, j > 0 { let q = UInt32(i * w + j), o = UInt32(w); m.indices += [q - o - 1, q - o, q - 1, q - o, q, q - 1] }
        } }
        m.smoothNormals()
        for i in 0...rings { let a = i * w, b = a + around, n = normalize(m.vertices[a].n + m.vertices[b].n); m.vertices[a].n = n; m.vertices[b].n = n } // no seam
        return m.apart
    }
    /// A root, or a bough: a limb with bark that runs along it.
    static func root(_ points: [V3], _ r0: Double, _ r1: Double, n: Int = 22, around: Int = 10) -> Mesh {
        var m = limb(points, r0, r1, n: n, around: around, knots: 0.05); let c = Curve(points), long = (1...200).reduce(0) { $0 + length(c.point(Double($1) / 200) - c.point(Double($1 - 1) / 200)) }, w = around + 1
        for k in m.vertices.indices { m.vertices[k].r = Float(Double(k % w) / Double(around) * 3 + r0 * 7); m.vertices[k].g = Float(Double(k / w) / Double(n) * long * 1.4) }
        return m.apart
    }
    /// Every corner by itself, so that parts can be put into one list.
    var apart: Mesh { var m = Mesh(); m.vertices = indices.map { vertices[Int($0)] }; m.indices = m.vertices.indices.map(UInt32.init); return m }
    /// Which of several trunks this is: so that each has bark of its own, and can open by itself.
    func numbered(_ n: Int) -> Mesh { var m = self; for i in m.vertices.indices { m.vertices[i].r += Float(n * 64); m.vertices[i].b = Float(n) }; return m }

    /// Trunks too far off to walk to: strips with a foot, all round.
    static func crowd(r: Double, _ n: Int, wide: (Double, Double), seed: UInt32, center: (Double, Double) = (0, -4), foot: Double = -2, top: Double = 40) -> Mesh {
        var c = Chance(seed), m = Mesh()
        for i in 0..<n {
            let a = (Double(i) + c.next(-0.3, 0.3)) / Double(n) * .pi * 2, d = r * c.next(0.9, 1.12), w = c.next(wide.0, wide.1), x = center.0 + sin(a) * d, z = center.1 + cos(a) * d, s = (cos(a), -sin(a)), lean = c.next(-1, 1) * 0.03
            for (j, q) in [(foot, 1.7), (1.2, 1.32), (3.2, 1.08), (8, 0.96), (top, 0.86)].enumerated() {
                for k in [-1.0, 1] { let o = k * w * q.1 + lean * q.0; m.vertices.append(Vertex(V3(x + s.0 * o, q.0, z + s.1 * o))) }
                if j > 0 { let b = UInt32(m.vertices.count - 1); m.indices += [b - 3, b - 2, b - 1, b - 2, b, b - 1] }
            }
        }
        m.smoothNormals(); return m.apart
    }
    /// A band of light: across it, and how far up it.
    static let beam: Mesh = { var m = Mesh(); m.vertices = [V3(-1, 0, 0), V3(1, 0, 0), V3(-1, 1, 0), V3(1, 1, 0)].map { Vertex($0) }; m.indices = [0, 1, 2, 1, 3, 2]; return m }()
    static let speck: Mesh = { var m = Mesh(); m.vertices = [V3(0, -1, 0), V3(0.8, 0, 0), V3(-0.8, 0, 0), V3(0, 1, 0)].map { Vertex($0) }; m.indices = [0, 1, 2, 1, 3, 2]; return m }()
}

extension Sprout {
    /// Fronds from one root, each a bow with leaflets to both sides, folded along its rib like a paper boat. Its parts: the side (0 or 1, one and a half for the
    /// rib) and 2 more for each frond. How high: how far along the frond.
    static func fern(fronds: Int, pairs: Int, wide: Double, seed: UInt32, rib: Bool = true) -> Sprout {
        var s = Sprout(), r = Chance(seed); let droop = 0.55, out = 0.95
        for f in 0..<fronds {
            let a = (Double(f) + r.next(-0.25, 0.25)) / Double(fronds) * .pi * 2, L = r.next(0.78, 1.08), H = L * r.next(0.86, 1.05), O = out * L, ca = cos(a), sa = sin(a), n = Double(f * 2)
            func at(_ t: Double) -> V3 { let o = O * (0.1 * t + 0.9 * pow(t, 1.7)); return V3(ca * o, H * (1.28 * sin(min(1.9, t * 2.05)) - droop * pow(t, 3.2)) * 0.9, sa * o) }
            if rib { for i in 0..<6 {
                let t = [Double(i) / 6, Double(i + 1) / 6], q = t.flatMap { t -> [Int] in let c = at(t), w = 0.014 * (1 - t * 0.8), o = V3(-sa * w, 0, ca * w); return [s.add(c + o, t, n + 1.5), s.add(c - o, t, n + 1.5)] }
                s.join([q[0], q[1], q[2], q[1], q[3], q[2]])
            } }
            for i in 0..<pairs {
                let t = mix(0.16, 0.98, Double(i) / Double(pairs - 1)), step = 0.82 / Double(pairs) * 0.44, c = at(t), c0 = at(t - step), c1 = at(min(1, t + step)), w = wide * L * pow(sin(.pi * clamp(0.16 + (t - 0.16))), 0.8) + 0.012, ahead = at(min(1, t + 0.05)); _ = c
                for side in [-1.0, 1] {
                    func go(_ q: V3, _ l: Double, _ d: Double) -> V3 { V3(q.x - sa * side * w * l, q.y - w * d, q.z + ca * side * w * l) }
                    let q = [c0, c1, go(c0, 0.46, 0.28), go(at(min(1, t + step * 1.7)), 0.5, 0.36), go(ahead, 0.8, 0.85)].map { s.add($0, t, n + (side > 0 ? 1 : 0)) }
                    s.join([q[0], q[2], q[1], q[1], q[2], q[3], q[2], q[4], q[3]])
                }
            }
        }
        return s
    }
    /// Wood sorrel: three hearts on a stalk, several together, flat like a table. Its parts: the two halves of a heart, and the stalk.
    static func sorrel(_ n: Int, _ seed: UInt32) -> Sprout {
        var s = Sprout(), r = Chance(seed)
        for _ in 0..<n {
            let a = r.next() * 6.28, d = r.next(0.1, 0.9), x = cos(a) * d, z = sin(a) * d, y = r.next(0.5, 1), t0 = r.next() * 6.28, l = r.next(0.42, 0.62)
            s.join([s.add(V3(x - 0.02, 0, z), 0, 2), s.add(V3(x + 0.02, 0, z), 0, 2), s.add(V3(x, y, z), 0.9, 2)])
            for j in 0..<3 { let t = t0 + Double(j) * 2.094; for o in [-1.0, 1] {
                let part = o > 0 ? 1.0 : 0, c = s.add(V3(x, y, z), 1, part); for (w, q, up) in [(0.8, 0.5, 0.0), (0.66, 0.92, -0.05), (0.3, 1.06, -0.05), (0, 0.88, 0.04)] { s.add(V3(x + cos(t + w * o) * q * l, y + up, z + sin(t + w * o) * q * l), 1, part) }
                s.join([c, c + 1, c + 2, c, c + 2, c + 3, c, c + 3, c + 4])
            } }
        }
        return s
    }
    /// A stalk and a cap with a flat floor. Its parts: 2 for each of these three, and how far its skin looks to the right, 0 to 1.
    static let toadstool: Sprout = {
        var t = Sprout(); let s = 0.46, lean = 0.12
        func add(_ corners: [(V3, V3)], _ w: Int, _ h: Int, _ part: Double, top: Bool, foot: Bool) { // rows of corners, each w + 1 wide, as triangles
            for y in 0..<h { for x in 0..<w {
                let a = y * (w + 1) + x, b = a + w + 1; for i in (top ? [] : [a, b, a + 1]) + (foot ? [] : [b, b + 1, a + 1]) { one(corners[i], part) }
            } }
        }
        func one(_ c: (V3, V3), _ part: Double) { let p = c.0; t.join([t.add(V3(p.x + lean * p.y * p.y, p.y, p.z), clamp(p.y) * 0.9, part * 2 + clamp(c.1.x * 0.5 + 0.5, 0.01, 0.99))]) }
        let r0 = 0.15 * s, r1 = 0.23 * s; var stalk: [(V3, V3)] = []
        for y in 0...1 { for x in 0...7 { let a = Double(x) / 7 * .pi * 2, r = y == 0 ? r0 : r1; stalk.append((V3(r * sin(a), y == 0 ? 1 : 0, r * cos(a)), normalize(V3(sin(a), r1 - r0, cos(a))))) } }
        add(stalk, 7, 1, 0, top: false, foot: false)
        var cap: [(V3, V3)] = []
        for y in 0...6 { for x in 0...14 { let a = Double(x) / 14 * .pi * 2, b = Double(y) / 6 * .pi * 0.55, n = V3(-cos(a) * sin(b), cos(b), sin(a) * sin(b)); cap.append((V3(n.x * s, n.y * s * 0.74 + 1 - s * 0.1, n.z * s), normalize(V3(n.x, n.y / 0.74, n.z)))) } }
        for y in 0..<6 { for x in 0..<14 { let a = y * 15 + x, b = a + 15; for i in (y == 0 ? [] : [a + 1, a, b + 1]) + [a, b, b + 1] { one(cap[i], 1) } } }
        func rim(_ i: Int) -> V3 { let a = Double(i - 1) / 12 * .pi * 2; return i == 0 ? V3(0, 1 - s * 0.14, 0) : V3(s * 0.97 * cos(a), 1 - s * 0.14, s * 0.97 * sin(a)) }
        for i in 1...12 { for j in [i, i + 1, 0] { one((rim(j), V3(0, -1, 0)), 2) } }
        return t
    }()
}
