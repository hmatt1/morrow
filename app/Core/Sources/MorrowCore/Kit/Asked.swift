// What a finger points at, in every country: the nearest thing one sees there, what it is made of, where it is and how large (`World.asked`). How it answers is in
// Answers.swift, and TAPS.md lists all of it.
//
// Nobody lists shapes for this. Each thing that is drawn names the function that colors it (`Way.color`, or `Surface` in Wind country), and `Matter.kinds` says
// what that is made of. Where it is its own triangles say: they lie in small heaps (`Stands`), and a tap looks into the few that are in its way.
import Foundation

/// What something is made of. Its name is also what a sound for it goes by.
enum Matter: String, Sendable, CaseIterable {
    case wood, stone, leaf, flower, reed, mushroom, shell, ice, ember, steam, bone, water, cloud, star, disc, snow, sand, earth, hill, beast

    /// How one gets at it.
    enum How: Sendable {
        /// It stands there, and its triangles say where.
        case body
        /// It grows, and is found by its root.
        case plant
        /// It moves, and the country says where it is now (`Scenery.moving`, or `There` for what life has sent).
        case moves
        /// The country has an answer of its own for it, which was there before (`Scenery.wall`, `under`, `answers(sky:)`).
        case own
        /// It is the land or the water, or so short that a finger is on the ground there: Finger.swift answers.
        case land
        /// Where nothing else is.
        case sky
        /// Air, rain, dust, shadows: a finger goes through it, and what is behind answers.
        case through
    }
    struct Kind: Sendable { let matter: Matter, how: How }

    /// By the function that colors it, or the surface. Whoever draws something new adds it here: a test goes through all that is drawn.
    static let kinds: [String: Kind] = {
        var d: [String: Kind] = [:]
        func put(_ how: How, _ m: Matter, _ names: String) { for n in names.split(separator: " ") { d[String(n)] = Kind(matter: m, how: how) } }
        // Everywhere.
        put(.land, .water, "pool_water still_water water"); put(.moves, .beast, "there_paper flock birds"); put(.through, .earth, "mote there_rain there_flake seeds"); put(.moves, .star, "light")
        put(.sky, .cloud, "sky clouds"); put(.moves, .beast, "ball prop cloth") // the last three belong to a hand, and `Encounter` knows them
        // 1 Wind country. Its tree and its stones are one surface: see `refined`.
        put(.land, .earth, "windGround grass"); put(.body, .hill, "ridge"); put(.body, .stone, "paper"); put(.body, .leaf, "crown")
        // 2 Tidelands.
        put(.land, .sand, "shore"); put(.body, .stone, "tide_rock"); put(.body, .hill, "tide_ridge"); put(.body, .shell, "seastar"); put(.sky, .cloud, "tide_sky"); put(.moves, .leaf, "kelp"); put(.moves, .beast, "crab fish"); put(.moves, .disc, "moon")
        // 3 Lantern marsh.
        put(.land, .earth, "marsh_ground marsh_moss"); put(.body, .reed, "marsh_ridge"); put(.body, .leaf, "marsh_pad marsh_stalk"); put(.own, .flower, "lantern"); put(.plant, .reed, "marsh_reed")
        // 4 Red canyon.
        put(.own, .stone, "canyon_rock"); put(.land, .stone, "canyon_ledge"); put(.land, .earth, "canyon_grass"); put(.body, .sand, "canyon_floor"); put(.body, .water, "canyon_river"); put(.body, .hill, "canyon_tables"); put(.body, .leaf, "canyon_leaf canyon_crown"); put(.body, .wood, "canyon_bough")
        // 5 Snow country.
        put(.land, .snow, "snow_ground straw"); put(.body, .leaf, "snow_thing"); put(.body, .hill, "snow_peak"); put(.sky, .cloud, "snow_sky"); put(.land, .water, "snow_well"); put(.through, .snow, "long_shadow breath flake")
        // 6 Giant wood.
        put(.land, .earth, "wood_ground"); put(.body, .wood, "bark root_bark wood_far"); put(.through, .wood, "bark_curtain root_curtain"); put(.land, .water, "wood_pool"); put(.sky, .leaf, "wood_sky"); put(.through, .earth, "beam dust"); put(.plant, .leaf, "fern sorrel"); put(.plant, .mushroom, "toadstool")
        // 7 Ember heath.
        put(.land, .ember, "heath_ground"); put(.body, .stone, "heath_slab heath_stone"); put(.body, .hill, "heath_mountain"); put(.land, .water, "heath_bowl"); put(.moves, .steam, "heath_steam"); put(.plant, .flower, "heath_heather")
        // 8 Rain terraces.
        put(.land, .earth, "step_earth rim"); put(.land, .water, "step_water"); put(.land, .leaf, "rice"); put(.body, .cloud, "rain_mist"); put(.body, .hill, "rain_ridge"); put(.sky, .cloud, "rain_sky"); put(.body, .leaf, "leaf_stalk leaf_heap"); put(.own, .leaf, "roof_leaf"); put(.through, .water, "rain_line"); put(.moves, .beast, "frog")
        // 9 Bone desert.
        put(.land, .sand, "bones_ground"); put(.body, .hill, "bones_far"); put(.sky, .cloud, "bones_sky"); put(.sky, .star, "bones_star bones_ancient"); put(.body, .bone, "bones_bone"); put(.through, .water, "bones_rain"); put(.land, .flower, "bones_flower")
        // 10 High meadow.
        put(.land, .earth, "high_ground high_grass"); put(.body, .stone, "high_rock high_away"); put(.sky, .cloud, "high_sky"); put(.own, .cloud, "high_sea high_puff"); put(.body, .leaf, "high_cushion"); put(.plant, .flower, "high_flower")
        return d
    }()

    /// Some things of several kinds are one mesh, and their corners say which of them is meant. mark: what stands in place of a color there.
    static func refined(_ name: String, _ mark: V3, _ m: Matter) -> Matter {
        switch name {
        case "paper": mark.x < 0.5 ? .wood : .stone
        case "snow_thing": mark.x < 0.5 ? (mark.z > 0.5 ? .stone : .leaf) : mark.y < 0.5 ? .wood : .snow
        case "marsh_ridge": mark.x > 1.5 ? .wood : .reed
        default: m
        }
    }

    /// The nearest of what a ground can be. What it sounds like its name says (`Tone.init(matter:)`).
    var sounds: Turf.Kind {
        switch self {
        case .wood: .rock
        case .stone, .shell, .ice: .stone
        case .leaf, .flower, .reed, .beast: .grass
        case .mushroom, .earth, .hill: .moss
        case .ember: .ember
        case .steam, .cloud: .cloud
        case .bone: .bone
        case .water: .water
        case .star, .disc: .light
        case .snow: .snow
        case .sand: .sand
        }
    }
}

/// What a finger has found.
struct Asked: Sendable {
    let matter: Matter
    /// The function that colors it, or the surface, or what life calls it.
    let name: String
    /// Where the finger meets it, how far that is from the eye, and about how large the whole of it is.
    let at: V3, far: Double, size: Double
    /// Where a plant stands.
    var root: V3?
    /// Which one it is, if the country has said so or life has sent it.
    var which = -1, id: EntityID?
}

/// Something that moves and that a finger can meet: where it is now, how far it reaches to each side, and which one it is.
struct Moving: Sendable { let at: V3, size: Double, matter: Matter, name: String; var which = -1 }

/// All that stands in a country, for a finger: its triangles in small heaps with a box round each. They stay in the country's own meshes.
struct Stands: Sendable {
    /// Triangles that touch one another, from one number on.
    private struct Heap: Sendable { let mesh, first: Int; var count: Int, low, high: V3; let name: Int }
    private struct Plants: Sendable { let growth: Int, name: String, matter: Matter, scale: Double }
    struct Hit: Sendable { let at: V3, far, size: Double, name: String, matter: Matter }

    private var heaps: [Heap] = [], plants: [Plants] = []
    private(set) var names: [String] = []
    /// What is over all this: a sky, or a roof of leaves.
    private(set) var over = Matter.cloud

    /// How large a plant of size 1 is drawn, for those that are found by themselves: the number in its corner function.
    static let scale: [String: Double] = ["marsh_reed_corner": 1.75, "fern_corner": 3.1, "undergrowth_corner": 0.62, "sorrel_corner": 0.15, "toadstool_corner": 0.46, "heath_heather_corner": 0.36, "high_flower_corner": 0.27]
    private static let most = 24

    init() {}
    init(_ s: Setting) {
        var done = Set<Int>()
        for p in s.pieces {
            guard let k = Matter.kinds[p.way.color] else { continue }
            if k.how == .sky, p.way.corner == "sky_corner" { over = k.matter }
            switch p.of {
            case .mesh(let i): if k.how == .body, done.insert(i).inserted { add(s.meshes[i], i, p.way.color) }
            case .plants(let i): if k.how == .plant, let n = Self.scale[p.way.corner] { plants.append(Plants(growth: i, name: p.way.color, matter: k.matter, scale: n)) }
            default: break
            }
        }
    }
    /// Wind country has no setting.
    init(_ items: [Item], _ meshes: [Mesh]) {
        for q in items { let n = String(describing: q.surface); if let i = q.mesh, let k = Matter.kinds[n], k.how == .body { add(meshes[i], i, n) } }
    }

    private mutating func add(_ m: Mesh, _ mesh: Int, _ name: String) {
        let n = names.count; names.append(name); var now: Heap?
        for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
            let a = m.vertices[Int(m.indices[t])].p, b = m.vertices[Int(m.indices[t + 1])].p, c = m.vertices[Int(m.indices[t + 2])].p
            let low = pointwiseMin(a, pointwiseMin(b, c)), high = pointwiseMax(a, pointwiseMax(b, c))
            if var h = now, h.count < Self.most, Self.touch(h.low, h.high, low, high, 0.02) {
                h.count += 1; h.low = pointwiseMin(h.low, low); h.high = pointwiseMax(h.high, high); now = h
            } else { if let h = now { heaps.append(h) }; now = Heap(mesh: mesh, first: t, count: 1, low: low, high: high, name: n) }
        }
        if let h = now { heaps.append(h) }
    }
    private static func touch(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ near: Double) -> Bool {
        a.x <= d.x + near && c.x <= b.x + near && a.y <= d.y + near && c.y <= b.y + near && a.z <= d.z + near && c.z <= b.z + near
    }

    /// The nearest thing from a place along a way, and not farther than that.
    func hit(_ o: V3, _ d: V3, until: Double, _ meshes: [Mesh]) -> Hit? {
        func safe(_ x: Double) -> Double { abs(x) < 1e-9 ? 1e-9 : x }
        let over = V3(1 / safe(d.x), 1 / safe(d.y), 1 / safe(d.z)); var far = until, found: (heap: Int, corner: Int)?
        for (i, h) in heaps.enumerated() {
            let p = (h.low - o) * over, q = (h.high - o) * over, near = pointwiseMin(p, q), away = pointwiseMax(p, q)
            guard max(near.x, near.y, near.z, 0.3) <= min(away.x, away.y, away.z, far) else { continue }
            let m = meshes[h.mesh]
            for t in stride(from: h.first, to: h.first + h.count * 3, by: 3) {
                let a = m.vertices[Int(m.indices[t])].p, e = m.vertices[Int(m.indices[t + 1])].p - a, f = m.vertices[Int(m.indices[t + 2])].p - a
                let n = cross(d, f), k = dot(e, n); guard abs(k) > 1e-12 else { continue }
                let s = o - a, u = dot(s, n) / k; guard u >= 0, u <= 1 else { continue }
                let w = cross(s, e), v = dot(d, w) / k; guard v >= 0, u + v <= 1 else { continue }
                let l = dot(f, w) / k; if l > 0.3, l < far { far = l; found = (i, t) }
            }
        }
        guard let g = found else { return nil }
        let h = heaps[g.heap], name = names[h.name], c = meshes[h.mesh].vertices[Int(meshes[h.mesh].indices[g.corner])], mark = V3(Double(c.r), Double(c.g), Double(c.b))
        return Hit(at: o + d * far, far: far, size: size(g.heap), name: name, matter: Matter.refined(name, mark, Matter.kinds[name]?.matter ?? .stone))
    }
    /// How large the thing is to which a heap belongs: with all before and after it that touch it.
    private func size(_ i: Int) -> Double {
        var low = heaps[i].low, high = heaps[i].high; let mesh = heaps[i].mesh
        for way in [1, -1] {
            var k = i + way, n = 0
            while heaps.indices.contains(k), n < 120, heaps[k].mesh == mesh, Self.touch(low, high, heaps[k].low, heaps[k].high, 0.05) { low = pointwiseMin(low, heaps[k].low); high = pointwiseMax(high, heaps[k].high); k += way; n += 1 }
        }
        let d = high - low; return max(d.x, d.y, d.z)
    }

    /// How high and how wide a shape is drawn at size 1.
    private static func reach(_ s: Sprout, _ scale: Double) -> (high: Double, wide: Double) {
        var high = 0.0, wide = 0.0; for c in s.corners { high = max(high, Double(c.y)); wide = max(wide, hypot(Double(c.x), Double(c.z))) }; return (high * scale, wide * scale)
    }
    /// The nearest plant that stands in the way. Only those that are tall enough to be one by themselves.
    func plant(_ o: V3, _ d: V3, until: Double, _ growths: [Growth], _ land: Land) -> Asked? {
        let flat = d.x * d.x + d.z * d.z; guard flat > 1e-6 else { return nil }; var best: Asked?
        for p in plants {
            let g = growths[p.growth], ends = min(until, g.lods.last?.to ?? 0, 30); guard ends > 0.6 else { continue }
            let reach = g.lods.map { Self.reach($0.shape, p.scale) }; var tallest = 0.0; for r in reach { tallest = max(tallest, r.high * 1.5) }
            var seen = Set<SIMD2<Int>>(), t = 0.6
            while t < ends {
                let q = o + d * t; t += g.square * 0.45
                if q.y - land.y(q.x, q.z) > tallest + 0.3 { continue }
                let k = SIMD2(Int((q.x / g.square).rounded(.down)), Int((q.z / g.square).rounded(.down))); guard seen.insert(k).inserted else { continue }
                let x = (Double(k.x) + 0.5) * g.square - o.x, z = (Double(k.y) + 0.5) * g.square - o.z, off = (x * x + z * z).squareRoot() - g.square * 0.35
                guard let lod = g.lods.firstIndex(where: { off < $0.to }) else { continue }
                for w in g.plant(Growth.Key(lod: lod, i: k.x, j: k.y)) {
                    let rx = Double(w.x), rz = Double(w.y), size = Double(w.w), along = ((rx - o.x) * d.x + (rz - o.z) * d.z) / flat; guard along > 1.6 /* what is right before the eye one looks past */, along < ends, along < best?.far ?? .infinity else { continue }
                    let at = o + d * along, foot = land.y(rx, rz), high = reach[lod].high * size, up = at.y - foot
                    // A large one is mostly air between its leaves: a finger has to be near its middle. And whoever stands in one looks through it.
                    let wide = reach[lod].wide * size; guard up > -0.03, up < high + 0.01 * along, hypot(at.x - rx, at.z - rz) < min(wide * 0.6, 0.3, 0.045 * along) + 0.006 * along, hypot(rx - o.x, rz - o.z) > min(wide, 1.2) else { continue }
                    best = Asked(matter: p.matter, name: p.name, at: V3(rx, foot + clamp(up, high * 0.4, high), rz), far: along, size: high, root: V3(rx, foot, rz))
                }
            }
        }
        return best
    }
}
