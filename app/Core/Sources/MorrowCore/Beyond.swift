// From one country to another. The ten lie in a ring, like a map one learns: from one place of each a way leads out to the next, and from another one back to the one
// before. Flat stones go on from there, and end between two that stand upright. Every country can also be gone to from the page in the ground.
//
//   Ring                        which country lies beside which, at which of its places one goes out, and to which country a place belongs
//   World.borders               where that is on this land
//   Encounter.setsOutFor()      somebody has tapped on such a way; Game.swift goes there, as it does from the page
//   Encounter.leaves(to:)       the eye sets out, and life is told where one is from now on
//   Encounter.arrives(from:)    it comes in over there, and stands where that way ends
//
// Whoever lives there isn't taken along. Life says whether they come (`Action_ComeAlong`), and if they do they come in by the same way, after one.
import Foundation

public enum Ring {
    /// on: the place from which one goes on to the next one in this list. back: from which one goes back to the one before.
    struct Country: Sendable { let id, on, back: String }
    /// The coast, the wet lowlands, up through the wood to the snow and the high meadow, and down by the canyon through the dry lands to the wind again.
    static let all: [Country] = [
        .init(id: "wind", on: "PlaceKind_Tarn", back: "PlaceKind_Den"), .init(id: "tide", on: "PlaceKind_SeaArch", back: "PlaceKind_TidalFlats"),
        .init(id: "marsh", on: "PlaceKind_BlackWater", back: "PlaceKind_LanternFlowers"), .init(id: "rain", on: "PlaceKind_BigLeaf", back: "PlaceKind_DryMound"),
        .init(id: "wood", on: "PlaceKind_RootArch", back: "PlaceKind_Rill"), .init(id: "snow", on: "PlaceKind_Firs", back: "PlaceKind_IceHole"),
        .init(id: "high", on: "PlaceKind_MeadowEdge", back: "PlaceKind_CloudPool"), .init(id: "canyon", on: "PlaceKind_StoneSteps", back: "PlaceKind_Overhang"),
        .init(id: "bones", on: "PlaceKind_RibHall", back: "PlaceKind_SaltThorns"), .init(id: "heath", on: "PlaceKind_TiltedSlab", back: "PlaceKind_HeatherBank"),
    ]
    static func of(_ id: String) -> Country? { all.first { $0.id == id } }
    private static func beside(_ id: String, _ n: Int) -> String { guard let i = all.firstIndex(where: { $0.id == id }) else { return id }; return all[(i + n + all.count) % all.count].id }
    public static func next(_ id: String) -> String { beside(id, 1) }
    public static func before(_ id: String) -> String { beside(id, -1) }
    /// Where one comes in: by the way that leads to where one comes from, and from anywhere else by the one that leads back.
    public static func entrance(_ id: String, from: String) -> String { of(id).map { next(id) == from ? $0.on : $0.back } ?? "PlaceKind_Clearing" }
    private static let places: [String: String] = Dictionary(Nature.all.homes.flatMap { id, h in h.places.keys.map { ($0, id) } }) { a, _ in a }
    /// To which country a place belongs, by its name in the ontology. Each belongs to one only.
    public static func country(of place: String) -> String? { places[place] }
}

/// Where a way leads out of a country. at: its end, between the two stones. out: which way that is.
struct Border: Sendable {
    let to, place: String, at, out: V3
    /// Before the name of a country, where else a place would be meant (`World.meant`).
    static let mark = "to:"
    /// How far each of its two stones is from the middle: even the largest goes through between them.
    static let half = 0.95
}

extension World {
    /// Looks for both ways out: from their places as far as one can walk, away from all the other places.
    func outs() -> [Border] {
        guard let ring = Ring.of(place.country.id) else { return [] }
        let scenery = theScenery, land = place.land, flat = place.water, void = place.setting?.void, all = ownPlaces.compactMap { n in place.spots[n].map { (name: n, x: $0.x, z: $0.z) } }; var found: [Border] = []
        /// How high one stands there, if one can get there from that height.
        func stands(_ x: Double, _ z: Double, from y: Double?) -> Double? {
            if void?(x, z) == true { return nil }; let g = land.y(x, z), w = scenery?.water(x, z) ?? flat ?? -.infinity, h = max(g, w), q = free(x, z, 0.3)
            return g > w - 0.45 && hypot(q.x - x, q.z - z) < 0.05 && y.map({ abs(h - $0) < 0.2 }) != false ? h : nil
        }
        for (to, name) in [(Ring.next(ring.id), ring.on), (Ring.before(ring.id), ring.back)] {
            guard let c = all.first(where: { $0.name == name }) else { continue }; var best = Border(to: to, place: name, at: V3(c.x, 0, c.z + 1), out: V3(0, 0, 1)), most = -Double.infinity
            for k in 0..<36 {
                let a = Double(k) * .pi / 18, way = V3(sin(a), 0, cos(a)); var far = 0.0, y: Double?, r = 0.25
                // Right at the place itself something may stand, or there is water. One goes round that.
                while r <= 6 { if let h = stands(c.x + way.x * r, c.z + way.z * r, from: y) ?? (r < 2 ? stands(c.x + way.x * r, c.z + way.z * r, from: nil).flatMap { h in y.map { $0 - h > 0 && $0 - h < 0.6 } == true ? h : nil } : nil) /* down from a slab that it lies on */ { y = h; far = r } else if r > 1.2 { break } else { y = nil }; r += 0.25 }
                guard far > 0 else { continue }; let at = V3(c.x + way.x * far, 0, c.z + way.z * far), apart = all.filter { $0.name != name }.map { hypot($0.x - at.x, $0.z - at.z) }.min() ?? 6, other = found.first.map { hypot($0.at.x - at.x, $0.at.z - at.z) } ?? 8
                // Whoever stands at the place and looks that way is to see both stones, and nothing large right before them.
                let open = far + 0.35 * min(apart, 6) + 0.25 * min(other, 8); guard open > most else { continue }
                let eye = V3(c.x - way.x * Away.near, (y ?? 0) + 1.35, c.z - way.z * Away.near), ends = [-1.0, 1].map { s in V3(at.x + way.z * Border.half * s, (y ?? 0) + 0.45, at.z - way.x * Border.half * s) }, hidden = place.hides(eye, ends) + ends.reduce(0.0) { n, e in n + (asked(from: eye, to: e) ? 1 : 0) }
                let good = open - 1.6 * hidden; if good > most { most = good; best = Border(to: to, place: name, at: at, out: way) }
            }
            found.append(best)
        }
        return found
    }
    /// Whether something of the land stands between the eye and there: a rib, a trunk, a fern.
    private func asked(from eye: V3, to p: V3) -> Bool {
        let d = p - eye, l = length(d), way = d / l, until = l - 0.3; if let q = theScenery?.wall(eye, way, place.land), length(q.at - eye) < until { return true }
        if stands.hit(eye, way, until: until, place.setting?.meshes ?? place.meshes) != nil { return true }; return place.setting.map { stands.plant(eye, way, until: until, $0.growths, place.land) != nil } ?? false
    }
    /// The way towards a country, or for one that isn't beside this one, the one by which one comes in from there.
    func border(toward id: String) -> Border? { borders.first { $0.to == id } ?? borders.first { $0.to == Ring.before(place.country.id) } ?? borders.first }
}

extension Treads {
    /// Two at the end of each way out, as high as a knee, and higher where plants are.
    mutating func stands(_ borders: [Border], _ id: String, lies: (Double, Double) -> Double?) {
        let t = Self.tone[id] ?? (5, 0), plants: [String: Double] = ["heath": 1.9, "wood": 1.9, "marsh": 1.5, "wind": 1.25], high = plants[id] ?? 1, tone = Float(Double(t.set * There.tones + t.pair) / Double(There.tones)); var l: [F4] = []
        for (i, b) in borders.enumerated() { for s in [-1.0, 1] {
            let x = b.at.x + b.out.z * Border.half * s - b.out.x * 0.2, z = b.at.z - b.out.x * Border.half * s - b.out.z * 0.2, y = lies(x, z) ?? lies(b.at.x, b.at.z) ?? 0, turn = Turn(axis: V3(0, 1, 0), angle: atan2(b.out.x, b.out.z) + s * 0.25 + Double(i))
            l += [row(V3(x, y, z), (s < 0 ? 0.62 : 0.5) * high), F4(turn.v), .zero, F4(tone, 0, 0, 0)]
        } }
        posts = l
    }
}
extension Mesh {
    /// A stone that somebody has set up: 1 high, narrower at its top, and not quite straight.
    static let post: Mesh = {
        let r = [0.24, 0.2, 0.25, 0.19, 0.23]; func at(_ i: Int, _ k: Double, _ y: Double, _ off: Double) -> V3 { let a = Double(i % 5) / 5 * 2 * .pi, far = r[i % 5] * k; return V3(sin(a) * far + off, y, cos(a) * far * 0.7) }
        var l = [leaf((0..<5).map { at($0, 0.62, 1, 0.07) }).cut(0)]; for i in 0..<5 { l.append(leaf([at(i, 1, -0.3, 0), at(i + 1, 1, -0.3, 0), at(i + 1, 0.62, 1, 0.07), at(i, 0.62, 1, 0.07)]).cut(0)) }; return one(l)
    }()
}
