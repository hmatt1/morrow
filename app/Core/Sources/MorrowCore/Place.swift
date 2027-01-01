// A country as data (Resources/countries.json, written by app/tools/web.mjs), and the place made of it: land, what stands on it, clouds.
import Foundation

public struct Country: Codable, Sendable {
    public struct Look: Codable, Sendable { let colors: [String: String], numbers: [String: Double] }
    /// Its own word at the lower edge, what VoiceOver says for it, and which of the caretaker's actions that is in the ontology.
    public struct Own: Codable, Sendable { public let says, aloud: String, act: Act }
    public let id, name: String, word: Own
    let hours: [Look], air: [Double], cloudy: Double, lamps: Bool, wind: Wind.Kind, sun: [[Double]], shade: [Double]

    public static let all: [Country] = read("countries") + Countries.more
    static func named(_ id: String) -> Country { all.first { $0.id == id } ?? all[0] }
    static func read<T: Decodable>(_ name: String) -> T {
        do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: Bundle.module.url(forResource: name, withExtension: "json")!)) } catch { fatalError("\(name).json: \(error)") }
    }

    /// Day 0, dusk .5, night 1: every color by itself goes from one to the next, mixed as light.
    func at(_ hour: Double) -> Hour {
        let last = Double(hours.count - 1), i = min(hours.count - 2, Int(hour * last)), f = hour * last - Double(i), a = hours[i], b = hours[i + 1]
        func number(_ n: String) -> Float { Float(mix(a.numbers[n] ?? 0, b.numbers[n] ?? 0, f)) }
        func mixed(_ n: String) -> V3? { guard let p = a.colors[n], let q = b.colors[n] else { return nil }; return light(p) + (light(q) - light(p)) * f }
        func full(_ c: V3) -> F4 { F4(Float(c.x), Float(c.y), Float(c.z), 1) }
        func color(_ n: String, or other: String = "ground") -> F4 { full(mixed(n) ?? mixed(other) ?? .zero) }
        var h = Hour(); let sky = mixed("sky") ?? .zero, low = mixed("low") ?? .zero
        h.sky = full(sky); h.low = full(low); h.high = full(mixed("high") ?? sky + (low - sky) * 0.3); h.mid = full(mixed("mid") ?? sky + (low - sky) * 0.62)
        h.far = color("far"); h.cloud = color("cloud"); h.cloud2 = color("cloud2"); h.disc = color("disc")
        h.ground = color("ground"); h.ground2 = color("ground2"); h.root = color("root"); h.root2 = color("root2"); h.flash = color("flash")
        h.ridge = color("slab"); h.ridge2 = color("slab2", or: "ground2"); h.water = color("water"); h.water2 = color("water2"); h.veil = color("veil")
        h.stone = color("stone"); h.stone2 = color("stone2"); h.crack = color("crack"); h.ember = color("ember"); h.gold = color("gold")
        h.dim_moon_heat = F4(number("dim"), number("moon"), number("heat"), 0)
        return h
    }
    func sun(_ hour: Double) -> V3 {
        let s = sun.map { normalize(V3($0[0], $0[1], $0[2])) }, h = hour * 2, i = min(1, Int(h)), f = h - Double(i)
        return normalize(s[i] + (s[i + 1] - s[i]) * f)
    }
}

/// Everything about a country that stays as it is. Takes a while to make, so make it beside the main thread.
public struct Place: Sendable {
    public let country: Country, land: Land, crust: Crust?
    public internal(set) var meshes: [Mesh] = []
    /// What is drawn here always: first solid things, and after whoever is there what can't hide them.
    public internal(set) var solid: [Item] = [], after: [Item] = []
    /// Meshes of things that come and go, by their kind in the ontology.
    public internal(set) var props: [String: Int] = [:]
    /// Where in this country the places of the ontology are: x, z, and for some which way to face and from where to look.
    struct Corner: Sendable { var x, z: Double, face: Double?, side: Double?, r: Double }
    var spots: [String: Corner] = ["PlaceKind_Clearing": .init(x: 0, z: -1, face: nil, side: nil, r: 2)]
    /// Two rows of four for each ball of a cloud: where its cloud is, and the ball in it.
    public internal(set) var clouds: [(F4, F4)] = []
    /// The shapes of plants: `Planting.Range` says which.
    public var shapes: [(corners: [F4], indices: [UInt32])] { planting.shapes.map { ($0.corners, $0.indices) } }
    public internal(set) var planting = Planting([])
    public internal(set) var tracks: Tracks
    /// How high its water stands, if it has some, and between which two places on a bough its blanket hangs.
    var water: Double?, line: (V3, V3)?
    /// What only this country has (Kit/Setting.swift).
    public internal(set) var setting: Setting?
    /// What nobody goes through: x, z, radius.
    var blocks: [V3] = []
    /// Dark leaves that hang high: where, and how far they reach to each side and up. Words in the sky can't be read before them.
    var crown: [(at: V3, wide: Double, high: Double)] = []
    var center = (0.0, 0.0), sky = (0.0, 0.0), band = 0.17, disc = 1.0, pale = 0.14, side = 0.0

    /// Tests ask for the crust of the heath alone.
    public static func make(_ id: String) -> Place {
        let c = Country.named(id)
        return Countries.all.first { $0.id == id }?.make(c) ?? (c.id == "heath" ? heath(c) : wind(c))
    }
    init(_ c: Country, _ land: Land, _ crust: Crust? = nil) { country = c; self.land = land; self.crust = crust; tracks = Tracks(size: land.size) }

    private mutating func add(_ s: Surface, _ m: Mesh, shadow: Item.Shadow = .none) { solid.append(Item(s, meshes.count, shadow: shadow)); meshes.append(m) }

    // 1 Wind country.
    static let tarn = (x: 14.0, z: -11.0, level: -1.55)
    private static func wind(_ c: Country) -> Place {
        let land = Land(size: 176, cells: 352) { x, z in
            func round(_ a: Double, _ b: Double) -> Double { (a * a + b * b).squareRoot() }
            let d = round((x - tarn.x) * 0.9, z - tarn.z), far = smooth(30, 80, round(x - 13, z + 8))
            let low = 2.1 * hills(x * 0.04 + 1.7, z * 0.04 + 5, 3) + 0.28 * hills(x * 0.17, z * 0.17, 2)
            let mounds = 1.5 * exp(-((x * x + z * z) / 60)) + 2.1 * exp(-(((x - 28) * (x - 28) + (z + 14) * (z + 14)) / 70))
            let h = low + mounds + far * (5 * (0.35 + hills(x * 0.022 + 9, z * 0.022, 2)) + 2.2)
            return mix(tarn.level - 0.75 + 0.05 * d, h, smooth(3.6, 7.6, d + 0.7 * hills(x * 0.3, z * 0.3, 2)))
        }
        var p = Place(c, land); p.center = (13, -7); p.sky = p.center; p.side = -0.08
        p.spots = ["PlaceKind_Clearing": .init(x: 0.4, z: -1.2, face: nil, side: nil, r: 3.2), "PlaceKind_StreamBank": .init(x: 8.84, z: -8.23, face: 1.98, side: 2.8, r: 0), "PlaceKind_Tarn": .init(x: 8.84, z: -8.23, face: 1.98, side: 2.8, r: 0),
            "PlaceKind_Thicket": .init(x: -3.2, z: -2.4, face: nil, side: nil, r: 0.5), "PlaceKind_Den": .init(x: -4.6, z: -3.2, face: nil, side: nil, r: 0)]
        p.tracks.wear([(-4.6, -3.2), (-2, -1.6), (0.4, -1.2), (2.6, -2), (3.4, -2.6), (6, -5.6), (9, -8.6)], 0.3); p.tracks.wear([(8.4, -8.4), (10, -8.9)], 1.2); p.tracks.wear([(-4.9, -3.2), (-4.3, -3.2)], 0.85)

        p.add(.windGround, land.mesh(rings: 104, around: 168, far: 86, center: p.center))
        for (r, h, s) in [(104.0, 9.0, 1.0), (140, 15, 4), (190, 23, 8)] { p.add(.ridge, .ridge(r: r, center: p.center) { _, x, z in h * (0.62 + hills(x * 2.6 + s, z * 2.6 - s, 3) * 1.15) }) }

        // One tree, and it has always been windy.
        let sun = "#8a4a3c", dim = "#4a2a3c", tx = -5.7, tz = -5.8, ty = land.y(tx, tz) - 0.1
        func bend(_ t: Double) -> V3 { V3(tx + 0.25 * sin(t * 5) + 2.5 * t * t, ty + 4.3 * t - 0.7 * t * t, tz + 0.3 * sin(t * 4)) }
        var once = [
            Mesh.limb([0, 0.2, 0.42, 0.66, 0.85, 1].map(bend), 0.34, 0.09, n: 18).two(sun, dim),
            Mesh.limb([bend(0.5), bend(0.62) + V3(0.7, 0.25, 0.25), bend(0.7) + V3(1.7, 0.2, 0.6), bend(0.72) + V3(2.5, 0.35, 0.7)], 0.15, 0.04, n: 10).two(sun, dim),
            Mesh.limb([bend(0.36), bend(0.42) + V3(0.9, 0.12, -0.1), bend(0.44) + V3(2, 0.25, 0.1)], 0.12, 0.035, n: 10).two(sun, dim),
        ]
        for i in 0..<5 {
            let a = Double(i) * 1.26, out = { (r: Double, y: Double) in V3(tx + sin(a) * r, ty + y, tz + cos(a) * r) }
            once.append(Mesh.limb([out(0, 0.35), out(0.45, 0.12), out(0.95, -0.1)], 0.2, 0.05, n: 6).two(sun, dim))
        }
        let stones: [(x: Double, z: Double, a: Double, b: Double, c: Double, seed: Double)] = [(3.4, -3.55, 0.8, 0.62, 0.7, 1), (4.5, -2.9, 0.42, 0.3, 0.4, 4), (2.2, 2.9, 0.3, 0.22, 0.34, 7), (10.4, -5.4, 0.7, 0.5, 0.6, 9),
            (22.4, -20.8, 1.7, 1.5, 1.4, 12), (17.4, -6.4, 0.55, 0.45, 0.5, 21), (-9, -9, 1.3, 1.1, 1.2, 24), (6, 6, 0.5, 0.36, 0.44, 27)]
        for s in stones {
            once.append(Mesh.stone(s.a, s.b, s.c, s.seed).two("#efe0c0", "#7d8f94", at: V3(s.x, land.y(s.x, s.z) + s.b * 0.2, s.z), turnY: s.seed * 1.3))
            p.blocks.append(V3(s.x, s.z, s.a * 0.95))
        }
        p.blocks += [V3(tx, tz, 0.6), V3(tarn.x, tarn.z, 4.2)]
        p.add(.paper, .together(once), shadow: .still)
        let crown: [(t: Double, x: Double, y: Double, z: Double, r: Double)] = [(1, 0.3, 0.2, 0, 0.95), (1, 1.35, 0.1, 0.3, 0.85), (0.85, 0.9, 0.45, -0.5, 0.8), (1, 2.3, -0.12, 0.05, 0.62),
            (0.72, 2.3, 0.45, 0.7, 0.62), (0.72, 3, 0.42, 0.75, 0.42), (0.9, -0.35, 0.35, 0.35, 0.62), (0.44, 2, 0.42, 0.1, 0.42)]
        p.add(.crown, .together(crown.map { Mesh.sphere(1, 18, 12).two("#2f9a7c", "#1b5a63", at: bend($0.t) + V3($0.x, $0.y, $0.z), turnZ: 0.1, size: V3($0.r * 1.5, $0.r * 0.62, $0.r * 0.95)) }), shadow: .still)
        p.crown = crown.map { (bend($0.t) + V3($0.x, $0.y, $0.z), $0.r * 1.5, $0.r * 0.75) }
        p.add(.water, .disc(r: 11, at: V3(tarn.x, tarn.level, tarn.z))); p.water = tarn.level
        p.line = (bend(0.42) + V3(0.95, 0.02, -0.1), bend(0.44) + V3(1.95, 0.12, 0.1))

        // Grass: whole tufts near by, then fewer blades of one triangle each.
        p.planting = Planting([
            .init(shape: Blades(n: 6, bend: 3), to: 7.2, per: 37, kept: 64),
            .init(shape: Blades(n: 6, bend: 1, wide: 0.042, seed: 5), to: 18, per: 16, kept: 160),
            .init(shape: Blades(n: 5, bend: 1, wide: 0.07, spread: 0.3, long: (0.8, 1.5), seed: 9), to: 46, per: 4.2, kept: 400),
        ], close: Blades(n: 6, bend: 6), near: 4.5)
        p.finish([[-0.2, 330, 62, 62, 46], [0.34, 380, 104, 58, 36], [-0.62, 350, 84, 70, 46], [1.1, 340, 60, 70, 46], [2.0, 360, 70, 80, 52], [3.0, 330, 66, 74, 50], [4.1, 350, 80, 80, 50], [5.0, 340, 62, 70, 46],
            [0.06, 440, 40, 90, 24], [-0.42, 440, 34, 70, 22], [0.62, 430, 44, 80, 26]], grass: true)
        return p
    }

    // 7 Ember heath: its ground, which is the most expensive there is, under its own sky. Heather, slabs and steam come later.
    /// Flat stones to sleep on: x, z, how wide.
    static let stones = [V3(-1.3, -2.75, 0.85), V3(1.45, -3.5, 1.05), V3(2.4, 0.5, 0.85), V3(-2.6, 0.9, 0.9), V3(0.1, -5.6, 1.2)]
    private static func heath(_ c: Country) -> Place {
        let crust = Crust()
        func dome(_ x: Double, _ z: Double) -> Double {
            stones.reduce(0) { m, s in let d = ((x - s.x) * (x - s.x) + (z - s.y) * (z - s.y)).squareRoot() / (s.z * 1.06); return d < 1 ? max(m, 0.24 * s.z * (1 - d * d * d * d).squareRoot()) : m }
        }
        let land = Land(size: 120, cells: 512) { x, z in
            let q = crust.at(x, z), far = smooth(18, 46, (x * x + z * z).squareRoot())
            return 0.13 * (q.id - 0.5) * smooth(0.02, 0.3, q.d) - 0.05 * (1 - smooth(0, 0.16, q.d)) + 0.35 * hills(x * 0.07 + 3, z * 0.07, 2) + dome(x, z) + far * 1.2 * hills(x * 0.05, z * 0.05 + 8, 2)
        }
        var p = Place(c, land, crust); p.center = (0, -4); p.band = 0.15; p.disc = 1.5; p.pale = 0.2; p.side = 0.06
        p.add(.heathGround, land.mesh(rings: 110, around: 150, far: 59, center: p.center))
        for (r, h, s) in [(62.0, 2.2, 2.0), (88, 4.5, 5)] {
            p.add(.ridge, .ridge(r: r, center: p.center, foot: -6, steps: 260) { f, _, _ in
                let q = (f * 46 + s).truncatingRemainder(dividingBy: 1)
                return h * (0.3 + 0.5 * hills(f * 16 + s, s, 2) + 0.42 * max(0, q < 0.72 ? q / 0.72 : (1 - q) / 0.28) * (0.3 + abs(sin(f * 90 + s))))
            })
        }
        p.finish([[0.12, 380, 120, 120, 20], [-0.34, 360, 92, 90, 16], [0.5, 400, 150, 130, 22], [-0.9, 350, 110, 120, 20], [1.5, 360, 100, 120, 22], [2.6, 370, 120, 130, 20], [3.7, 360, 90, 110, 18], [4.6, 380, 130, 140, 22]], grass: false)
        return p
    }

    /// Solid things first, then the sky behind them, then clouds, which say their own depth.
    private mutating func finish(_ list: [[Double]], grass: Bool) {
        for (kind, mesh) in Mesh.things + Mesh.gifts + [("Cloth", .sheet(Cloth.n)), ("Seed", .seed), ("Bird", .bird), ("Sitting", .sitting)] { props[kind] = meshes.count; meshes.append(mesh) }
        if grass { after.append(Item(.grass)) }
        after += [Item(.sky), Item(.clouds)]
        // Heaps of balls with a flat floor. Each: where round us, how far, how high, how broad, how tall.
        var r = Chance(7)
        for q in list {
            let (w, h) = (q[3], q[4]), at = F4(Float(q[0]), Float(q[1]), Float(q[2]), Float(h * 0.2))
            func put(_ x: Double, _ y: Double, _ z: Double, _ r: Double) { clouds.append((at, F4(Float(x), Float(y), Float(z), Float(r)))) }
            for i in 0..<13 {
                let t = (Double(i) + 0.5) / 13, x = (t - 0.5) * w * 1.75, hump = pow(sin(.pi * t), 0.8) * (0.6 + 0.4 * sin(t * 9 + w))
                let R = h * (0.26 + 0.4 * hump) * (0.8 + r.next() * 0.4), y = h * hump * 0.7 * (0.6 + 0.5 * r.next())
                put(x, y, r.next(-0.35, 0.35) * h, R)
                if hump > 0.5 { let a = r.next(-0.4, 0.4); put(x + a * R, y + R * 0.72, r.next(-0.3, 0.3) * h, R * 0.7) }
                if hump > 0.7 { let a = r.next(-0.6, 0.6); put(x + a * R, y + R * 0.9, r.next(-0.5, 0.1) * h, R * 0.45) }
            }
        }
    }
}
