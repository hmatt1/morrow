// What is there in a country besides whoever lives there: berries, seeds, nests, and small animals that come for a while. Life decides which of them there are, at
// which place, and when they are gone; nothing here does. What it makes up is how that looks: where at that place, how they come and go, how they get out of
// the way of somebody who leaps at them, and what is left of what has been eaten.
//
//   Dwelling.of("marsh")       the list for a country: what each kind of thing looks like there, its water, its weather
//   Place.there()              all of it as a `Setting`, drawn like one, in every country, whether or not it has a setting of its own
//   world.tell(seen)           what life says: the things that are here, and how much there is of each signal, for the weather and for the country itself
//   world.thing(id)            where one of them is, so that whoever goes there to eat eats it; world.leap(at: id) makes it get away
//
// A country's own animals are in Countries/<Country>There.swift, and its weather is played by Weather.swift.
import Foundation

/// How something there lives. Each of these is one way to come, to stay and to go.
enum Living: Sendable {
    /// It falls or is washed up, lies, and gets eaten.
    case lies
    /// It sits on flowers, and goes from one to the next.
    case flies
    /// It stands in the water, and darts.
    case swims
    /// It hops about after something.
    case hops
    /// It comes out of the sand, runs sideways, and waves.
    case runs
    /// It lies in the sun until somebody comes.
    case basks
    /// It opens, and is gone after its day.
    case blooms
    /// Somebody has made it.
    case built
}

/// Where something is that has come there by itself, for whoever does something with it.
struct Laid: Sendable { let id: EntityID?, kind: String, at: V3, turn: Turn, size: Double, left: Double, living: Living }

/// What one kind of thing looks like in one country.
struct Guest: Sendable {
    /// By its name in the ontology, and in a line what it is here.
    let kind, idea: String, living: Living
    /// About 1 large, its nose towards z, its feet at 0; of parts cut with `Mesh.cut`.
    let mesh: Mesh
    let size: Double
    /// Three pairs of tones, in the light and out of it, as colors or as names of the country's own; ink and the light in an eye come by themselves.
    let tones: [(String, String)]
    /// Which of them keep their own light in the dark.
    var glows: Set<Int> = []
    /// How high over the ground or the water it stays, in world units.
    var high = 0.0
    /// It turns as it flies, like a seed. falls: it comes from above.
    var spins = false, falls = true
}

/// A country, as far as it is about who and what comes there.
struct Dwelling: Sendable {
    /// Water one can look into: its middle, how far from that somebody swims, and how high it stands.
    struct Pool: Sendable {
        let x, z, r, level: Double
        /// It stands in a bowl over the ground, and isn't a hollow in it.
        var bowl = false
        /// How far the water itself reaches at most, in the same measure: how high the land is says the rest.
        var wide = 3.0
    }
    let id: String, guests: [Guest]
    /// Which water belongs to which place.
    var pools: [String: Pool] = [:]
    /// Where at a place something lies or grows, if that isn't just round it: x, z, how far from there.
    var beds: [String: (x: Double, z: Double, r: Double)] = [:]
    /// The level of water that is all over the country, such as a marsh.
    var sea: Double?
    /// Grass or moss grows there, and makes way for what lies in it.
    var grows = false
    var climate = Climate()
    /// Seed heads that stand there: x, z, and how tall.
    var heads: [(x: Double, z: Double, size: Double)] = []
    /// What its ground gives to a finger.
    var soil: Turf { .of(id) }

    /// The list for a country. A country that nobody has thought of has Wind country's.
    static func of(_ id: String) -> Dwelling { all.first { $0.id == id }?.make() ?? wind }
    static let all: [(id: String, make: @Sendable () -> Dwelling)] = [("wind", { wind }), ("tide", { tide }), ("marsh", { marsh }), ("canyon", { canyon }), ("snow", { snow }), ("wood", { wood }), ("heath", { heath }), ("rain", { rain }), ("bones", { bones }), ("high", { high })]
    /// How high the water stands at a place, if there is any.
    func water(_ x: Double, _ z: Double) -> Double? { pools.values.filter { ($0.x - x) * ($0.x - x) + ($0.z - z) * ($0.z - z) < $0.r * $0.r * 1.7 }.map(\.level).max() ?? sea }
}

/// What the ontology says of all this (Resources/there.json, by tools/there.mjs).
struct Nature: Decodable, Sendable {
    struct Spot: Decodable, Sendable { let sky, windy: Double, kinds: [String] }
    struct Home: Decodable, Sendable {
        let rain: Double, places: [String: Spot]
        /// How much of the sky there is where there is most of it, and of the wind.
        var sky: Double { places.values.map(\.sky).max() ?? 0 }
        var windy: Double { places.values.map(\.windy).max() ?? 0 }
    }
    /// From how much winter on rain is snow.
    let winter: Double, homes: [String: Home]
    static let all: Nature = Country.read("there")
}

struct There: Scenery {
    enum Mood: Sendable { case comes, stays, flees, goes, left }
    /// One that is there.
    struct Visit: Sendable {
        let id: EntityID, kind: Int, place: String
        /// Where it belongs, where it is, where it is going to and where from.
        var home: V3, at: V3, to: V3, from: V3, v = V3.zero, heading = 0.0, pitch = 0.0
        var mood = Mood.comes, age = 0.0, since = 0.0, next = 0.0, chance: Chance
        /// How much is left of it, how much of it is to be seen, and the numbers of its joints.
        var left = 1.0, whole = 1.0, shows = 0.0, move = SIMD4<Double>.zero, along = 0.0
        /// How much larger or smaller than usual it is: a nest is made by whoever lives there, and as large as they are. 0: nobody has looked yet.
        var fits = 0.0
    }
    private(set) var all: [Visit] = [], weather: Weather, heads: Heads
    let dwelling: Dwelling
    private let land: Land, corners: [String: Place.Corner], blocks: [V3], stones: Stones?, side: Double
    /// The places that are in this country. Life tells of all ten at once.
    private let places: Set<String>
    private(set) var met = false
    /// The stones from place to place (Walk.swift), and when what grows there is pressed down again under them.
    var treads = Treads()
    private var again = 0.0, treading = false
    private var known: Set<String> = [], t = 0.0, rings = [SIMD4<Double>](repeating: [0, 0, 9, 0], count: 8), nextRing = 0, nose = V3.zero

    /// Whether one sees from where one looks there what lies at a place, or rock is before it.
    private let sees: @Sendable (V3, V3) -> Bool
    init(_ d: Dwelling, _ p: Place) { sees = { a, b in p.hides(a, [b]) == 0 }; dwelling = d; land = p.land; corners = p.spots; blocks = p.blocks; stones = p.stones; side = p.side; weather = Weather(d); heads = Heads(d.heads, p.land)
        let own = Nature.all.homes[d.id].map { Set($0.places.keys) } ?? [], others = Set(Nature.all.homes.values.flatMap(\.places.keys)); places = own.union(Set(p.spots.keys).subtracting(others))
    }

    // What life says.

    /// anew: nobody has looked for a while, and whoever came meanwhile is there, or gone again.
    mutating func tell(_ things: [Thing], anew: Bool) {
        let here = things.filter { $0.heldBy == nil && places.contains($0.place) }; if anew { all.removeAll { v in v.mood == .left || v.mood == .goes || !here.contains { $0.id == v.id } } }
        for t in here { if let i = all.firstIndex(where: { $0.id == t.id }) { all[i].whole = t.states["State_Intact"] ?? 1 } else if let k = dwelling.guests.firstIndex(where: { $0.kind == t.kind }) { all.append(visit(t, k, new: !anew)) } }
        for i in all.indices where all[i].mood != .left && all[i].mood != .goes && !here.contains(where: { $0.id == all[i].id }) { var v = all[i]; go(&v); all[i] = v }
        met = true
    }
    /// How much there is here of each signal: of what there is now, and nothing of what there was. In the same order every time.
    mutating func signals(_ s: Seen) -> [(String, Double)] {
        let now = Set(s.cycles.keys).union(s.happenings.filter { $0.place.isEmpty || places.contains($0.place) }.flatMap(\.gives.keys)).union(s.heard.filter { places.contains($0.key) }.flatMap(\.value.keys)), all = now.union(known); known = now
        return all.sorted().map { n in (n, places.reduce(s.level(n, in: "")) { max($0, s.level(n, in: $1)) }) }
    }
    mutating func hear(_ signal: String, _ level: Double) { weather.hear(signal, level) }
    /// As if nobody had told anything.
    mutating func clear() { all = []; treads = Treads(); weather = Weather(dwelling); met = false; known = []; for i in rings.indices { rings[i].w = 0 } }

    private func there(_ thing: EntityID) -> Visit? { all.first { $0.id == thing && $0.mood != .left && $0.mood != .goes } }
    /// Where it is, if it is there: to eat it, to look at it, or to leap at it.
    func laid(_ thing: EntityID) -> Laid? { there(thing).map { let g = dwelling.guests[$0.kind]; return Laid(id: $0.id, kind: g.kind, at: $0.at, turn: Turn(axis: V3(0, 1, 0), angle: $0.heading), size: g.size * ($0.fits > 0 ? $0.fits : 1), left: $0.left, living: g.living) } }
    func knows(_ place: String) -> Bool { places.contains(place) }
    /// Where one of that kind is to be seen now.
    func here(_ kind: String) -> V3? { for v in all where v.shows > 0.5 && v.mood != .left && v.mood != .goes && dwelling.guests[v.kind].kind == kind { return v.at }; return nil }
    func sits(_ thing: EntityID) -> Bool { there(thing)?.mood == .stays }
    /// Whether nobody would stand there.
    func deep(_ x: Double, _ z: Double) -> Bool { dwelling.water(x, z).map { $0 - land.y(x, z) > 0.18 } ?? false }
    /// What lies on the ground or stands on it, for the plants there to make way: x, z, how wide.
    var presses: [V3] { treading && dwelling.grows ? treads.under + lain : lain }
    private var lain: [V3] { !dwelling.grows ? [] : all.filter { [.lies, .built, .basks, .hops].contains(dwelling.guests[$0.kind].living) && $0.mood != .goes && $0.shows > 0.3 }.map { V3($0.at.x, $0.at.z, dwelling.guests[$0.kind].size * max($0.fits, 0.4) * 1.5 + 0.06) } }
    /// The nearest that is under a finger. far: how far something so large is from the eye, or nil if the finger isn't on it.
    func touched(_ far: (V3, Double) -> Double?) -> Asked? {
        var best: Asked?
        for v in all where v.shows > 0.5 && v.mood != .left && v.mood != .goes {
            let g = dwelling.guests[v.kind], size = g.size * max(v.fits, 0.4), at = v.at + V3(0, size * 0.3, 0); guard let f = far(at, size), f < best?.far ?? .infinity else { continue }
            let m: Matter; switch g.living { case .lies: m = g.kind == "ThingKind_Mussels" ? .shell : .leaf; case .built: m = .reed; case .blooms: m = .flower; case .flies, .swims, .hops, .runs, .basks: m = .beast }
            best = Asked(matter: m, name: g.kind, at: at, far: f, size: size, id: v.id)
        }
        return best
    }
    /// Somebody leaps at it. It is never there any more when they land.
    mutating func leap(at thing: EntityID) { if let i = all.firstIndex(where: { $0.id == thing }) { var v = all[i]; flee(&v); all[i] = v } }
    /// The nearest that is alive and moves, for somebody to look at.
    var sight: V3? { all.filter { [.flies, .swims, .hops, .runs].contains(dwelling.guests[$0.kind].living) && $0.shows > 0.5 && $0.mood != .left }.map(\.at).min { length($0 - nose) < length($1 - nose) }.flatMap { length($0 - nose) < 3.5 ? $0 : nil } }

    private func visit(_ thing: Thing, _ k: Int, new: Bool) -> Visit {
        var r = Chance(UInt32(truncatingIfNeeded: thing.id &* 2_654_435_761) ^ 77); _ = r.next(); let g = dwelling.guests[k], home = place(g, thing.place, &r)
        var v = Visit(id: thing.id, kind: k, place: thing.place, home: home, at: home, to: home, from: home, chance: r); v.heading = v.chance.next(0, 6.283); v.next = v.chance.next(1, 4); v.along = v.chance.next(0, 9); v.whole = thing.states["State_Intact"] ?? 1; if !new { v.left = v.whole }
        // Who was there before anybody looked is there, and doesn't arrive.
        guard new else { v.mood = .stays; v.shows = 1; v.age = 99; v.since = 99; if g.living == .blooms { v.move.w = 1 }; return v }
        switch g.living {
        case .flies: v.at = home + V3(v.chance.next(-1, 1) * 2, 2.4, -4); v.shows = 1
        case .hops: v.at = home + V3(v.chance.next(-1, 1) * 1.5, 3, -2.5); v.from = v.at; v.shows = 1
        case .basks: v.at = home + V3(cos(v.heading), 0, sin(v.heading)) * 1.3; v.from = v.at
        default: break
        }
        return v
    }
    /// Somewhere at that place: in its water, or beside whoever stands in its middle, and not within a stone. What lies there lies on our side of them, and a nest beside or behind them.
    private func place(_ g: Guest, _ name: String, _ r: inout Chance) -> V3 {
        if g.living == .swims, let p = dwelling.pools[name] ?? dwelling.pools.values.sorted(by: { $0.x < $1.x }).first { let a = r.next(0, 6.283), d = p.r * r.next().squareRoot(); return V3(p.x + cos(a) * d, p.level + g.high, p.z + sin(a) * d) }
        let c = corners[name] ?? corners["PlaceKind_Clearing"]!, built = g.living == .built, b: (x: Double, z: Double, r: Double) = built ? (c.x, c.z, 0) : dwelling.beds[name] ?? (c.x, c.z, 0); var best = V3(b.x, 0, b.z), most = -9.0
        for _ in 0..<14 {
            let a = g.living == .flies ? r.next(0, 6.283) : .pi / 2 - side + (built ? (r.next() < 0.5 ? -1 : 1) * r.next(1.4, 2.6) : r.next(-1.45, 1.45)), d = built ? r.next(0.85, 1.7) : b.r > 0 ? b.r * r.next().squareRoot() : r.next(0.75, 1.4), x = b.x + cos(a) * d, z = b.z + sin(a) * d
            let free = min(0.3, blocks.map { (($0.x - x) * ($0.x - x) + ($0.y - z) * ($0.y - z)).squareRoot() - $0.z - g.size }.min() ?? 1, (stones?.away(x, z) ?? 1) - g.size - 0.25 /* whoever goes there has to stand beside it */), dry = dwelling.water(x, z).map { land.y(x, z) > $0 + 0.01 ? 0.0 : -1.0 } ?? 0.0, apart = min(0.4, all.filter { $0.mood != .left }.map { length(V3($0.home.x - x, 0, $0.home.z - z)) }.min() ?? 1)
            let y = land.y(x, z), seen = sees(V3(c.x + sin(side) * 4, land.y(c.x, c.z) + 1.3, c.z + cos(side) * 4), V3(x, y + 0.12, z)) ? 0.0 : -0.6
            if free + dry + apart + seen > most { most = free + dry + apart + seen; best = V3(x, 0, z) }
        }
        return ground(best, g)
    }

    func under(_ near: (V3) -> Double, _ on: Spot?) -> Int? { heads.under(near) }
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { heads.told(thing) }
    /// A finger bursts one. Nil: there was nothing on it any more.
    mutating func burst(_ i: Int, _ way: V3) -> V3? { guard heads.all[i].full else { return nil }; let p = heads.all[i].top; heads.burst(i, way, by: true); return p }
    /// A head nods, and lets a few seeds go.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        let l = heads.all.indices.filter { heads.all[$0].full && s.sees(heads.all[$0].top) }; guard !l.isEmpty else { return nil }; let i = l[turn % l.count]; heads.nod(i, V3(a.wind.way.x, 0, a.wind.way.z)); return Sign(at: heads.all[i].top, kind: .puff, seeds: 9)
    }
    mutating func flown() -> [(at: V3, way: V3)] { heads.taken() }

    /// The weather is there at once, for a picture of it.
    mutating func settle() { weather.settle() }

    // How they live.

    mutating func stand(_ here: [String: [[Double]]]) {}
    mutating func happen(at p: V3, way: Double?, _ a: Around) {}
    mutating func step(_ a: Around) {
        t += a.dt; treading = t > again; if treading { again = t + 3 }; for i in rings.indices { rings[i].z += a.dt }; weather.step(a, land, dwelling); heads.step(a); nose = a.at + V3(sin(a.heading), 0, cos(a.heading)) * a.nose
        for i in all.indices {
            var v = all[i]; let g = dwelling.guests[v.kind], near = length(V3(nose.x - v.at.x, 0, nose.z - v.at.z)); v.age += a.dt; v.since += a.dt; if v.fits == 0 { v.fits = g.living == .built ? clamp(a.size * 1.3, 0.5, 1.25) : 1 }
            // Somebody who comes running is the same to it as somebody who leaps.
            if v.mood == .stays, a.speed > 0.35, near < 0.34 { flee(&v) }
            switch g.living {
            case .lies: lie(&v, g, a)
            case .flies: fly(&v, g, a)
            case .swims: swim(&v, g, a)
            case .hops: hop(&v, g, a)
            case .runs: run(&v, g, a)
            case .basks: bask(&v, g, a)
            case .blooms: bloom(&v, a)
            case .built: build(&v, a)
            }
            all[i] = v
        }
        all.removeAll { ($0.mood == .goes || $0.mood == .left) && $0.shows <= 0.001 && $0.since > 0.3 }
    }
    /// Something has touched water where the country has no rings of its own.
    mutating func ring(_ p: V3, _ much: Double) { rings[nextRing % rings.count] = [p.x, p.z, 0, much]; nextRing += 1 }
    private func begin(_ v: inout Visit, _ m: Mood) { v.mood = m; v.since = 0; v.from = v.at }
    private mutating func flee(_ v: inout Visit) {
        guard v.mood == .stays || v.mood == .comes else { return }
        let g = dwelling.guests[v.kind], off = normalize(V3(v.at.x - nose.x, 0, v.at.z - nose.z) + V3(1e-3, 0, 0)), side = V3(off.z, 0, -off.x) * (v.chance.next() < 0.5 ? 1 : -1)
        switch g.living {
        case .lies, .blooms, .built: return
        case .flies: begin(&v, .flees); v.to = v.at + off * 1.1 + side * 0.9 + V3(0, 1.3, 0); v.next = v.chance.next(2.2, 3.6)
        case .swims: begin(&v, .flees); ring(v.at, 0.9); let p = dwelling.pools[v.place]; v.to = p.map { V3($0.x + off.x * $0.r, v.home.y, $0.z + off.z * $0.r) } ?? v.at + off * 0.8; v.next = v.chance.next(2.5, 5)
        case .hops: begin(&v, .flees); v.to = ground(v.at + off * 1.3 + side * 0.7, g); v.next = 1
        case .runs, .basks: begin(&v, .flees); v.to = ground(v.at + off * 0.8 + side * 1.1, g); v.next = v.chance.next(3, 5)
        }
    }
    /// Life has taken it away. What was eaten leaves something; the others leave.
    private mutating func go(_ v: inout Visit) {
        let g = dwelling.guests[v.kind]; switch g.living {
        case .lies: begin(&v, .left)
        case .flies, .hops: begin(&v, .goes); v.to = v.at + V3(v.chance.next(-3, 3), 4.5, -7)
        default: begin(&v, .goes) }
    }
    /// On the ground there, or on the water, if that stands higher: nobody here is so heavy that it would mind.
    private func ground(_ p: V3, _ g: Guest) -> V3 { V3(p.x, max(land.y(p.x, p.z), dwelling.water(p.x, p.z) ?? -99) + g.high, p.z) }
    private func look(_ v: inout Visit, _ d: V3, _ quick: Double, _ dt: Double) { guard d.x * d.x + d.z * d.z > 1e-6 else { return }; let want = atan2(d.x, d.z); v.heading += atan2(sin(want - v.heading), cos(want - v.heading)) * (1 - exp(-quick * dt)) }

    private func lie(_ v: inout Visit, _ g: Guest, _ a: Around) {
        if v.mood == .left { v.left = max(0, v.left - a.dt * 1.6); v.shows = 1 - smooth(60, 64, v.since); v.at.y = v.home.y - 0.1 * smooth(58, 64, v.since); return }
        v.shows = min(1, v.shows + a.dt * 5); if v.mood == .comes {
            let s = v.since, h = !g.falls ? 0 : s < 0.55 ? 1.5 * (1 - (s / 0.55) * (s / 0.55)) : s < 0.85 ? 0.16 * sin((s - 0.55) / 0.3 * .pi) : 0; v.at.y = v.home.y + h; v.pitch = h * 2; if s > 0.9 { begin(&v, .stays); v.at.y = v.home.y; v.pitch = 0 }
        }
        v.left = toward(v.left, v.whole, 3, a.dt) // as much of it as life says is left
    }
    private mutating func fly(_ v: inout Visit, _ g: Guest, _ a: Around) {
        let dt = a.dt, w = a.wind.at(v.at.x, v.at.z); v.shows = v.mood == .goes ? 1 - smooth(5, 8, length(v.at - v.from)) : 1
        if v.mood == .stays { // it sits, and its wings go slowly
            v.move.x = 0.55 + 0.45 * sin(v.age * 1.3 + v.along); v.move.w = v.move.x; v.at.y = v.to.y + 0.012 * sin(v.age * 2) ; v.v = .zero; if v.since > v.next { v.to = perch(&v, g); begin(&v, .comes); v.next = v.chance.next(3, 9) }; return
        }
        let d = v.to - v.at, n = length(d), quick = v.mood == .flees ? 2.1 : v.mood == .goes ? 1.7 : 0.85
        v.v += (d / max(n, 1e-6) * min(quick, n * 2 + 0.12) - v.v) * (1 - exp(-dt * 3.2)); v.at += (v.v + V3(w.x * 0.8, 0.34 * sin(v.age * 7 + v.along) * min(1, n * 2), w.z * 0.8)) * dt
        v.move.x = 0.15 + 0.95 * sin(v.age * 17 + v.along); v.move.w = v.move.x; if g.spins { v.heading += dt * 5 } else { look(&v, v.v, 5, dt) }
        if v.mood == .flees, v.since > v.next { v.to = perch(&v, g); begin(&v, .comes); v.next = v.chance.next(4, 9) } else if v.mood == .comes, n < 0.05 { begin(&v, .stays); v.at = v.to }
    }
    private func perch(_ v: inout Visit, _ g: Guest) -> V3 { let a = v.chance.next(0, 6.283), r = v.chance.next(0.2, 0.9); return ground(v.home + V3(cos(a) * r, 0, sin(a) * r), g) }
    private mutating func swim(_ v: inout Visit, _ g: Guest, _ a: Around) {
        let dt = a.dt, p = dwelling.pools[v.place], up = v.home.y
        func somewhere(_ v: inout Visit) -> V3 { guard let p else { return v.home }; let b = v.chance.next(0, 6.283), d = p.r * v.chance.next().squareRoot(); return V3(p.x + cos(b) * d, up, p.z + sin(b) * d) }
        switch v.mood {
        case .comes: if v.since - dt < 0.3, v.since >= 0.3 { ring(v.at, 0.6) }; v.shows = smooth(0.2, 1.1, v.since); if v.since > 1.2 { begin(&v, .stays) }
        case .stays: if v.since > v.next { v.to = somewhere(&v); v.since = 0; v.next = v.chance.next(3, 8); v.along = 0 }; v.shows = 1
        case .flees: v.shows = 1 - smooth(0.25, 0.6, v.since); if v.since > v.next { v.to = somewhere(&v); v.at = v.to; begin(&v, .comes); v.next = v.chance.next(3, 8) }
        case .goes: if v.since - dt < 0.1 { ring(v.at, 0.5) }; v.shows = 1 - smooth(0, 0.7, v.since)
        case .left: v.shows = 0 }
        let d = v.to - v.at, n = length(V3(d.x, 0, d.z)), quick = v.mood == .flees ? 3.4 : 1.1, go = min(n, n * (1 - exp(-dt * quick * 2.2))); if n > 1e-4 { v.at += V3(d.x, 0, d.z) / n * go; look(&v, d, n > 0.05 ? 9 : 0, dt) }
        let speed = go / max(dt, 1e-6); v.along += dt * (3 + speed * 16); v.at.y = up - 0.3 * (1 - v.shows) + 0.008 * sin(v.age * 1.9); v.move = [0.4 * sin(v.along * 0.7), (0.25 + min(0.6, speed * 0.5)) * sin(v.along), 0.35 * sin(v.along * 0.6 + 1), 0]
    }
    private mutating func hop(_ v: inout Visit, _ g: Guest, _ a: Around) {
        let dt = a.dt; v.shows = 1; func arc(_ v: inout Visit, _ long: Double, _ high: Double) -> Bool { let k = min(1, v.since / long); v.at = v.from + (v.to - v.from) * k + V3(0, high * 4 * k * (1 - k), 0); v.move.x = high > 0.3 ? sin(v.age * 26) : 0.5 * k * (1 - k); look(&v, v.to - v.from, 14, dt); return k >= 1 }
        switch v.mood {
        case .comes: v.to = v.home; if arc(&v, 1.3, 0.2) { begin(&v, .stays); v.next = 0.8 }
        case .flees: if arc(&v, 0.85, 1.0) { v.home += (v.to - v.home) * 0.4; begin(&v, .stays); v.next = v.chance.next(1, 2) }
        case .goes: v.at += (normalize(v.to - v.at) * 3.4) * dt; v.move.x = sin(v.age * 26); look(&v, v.to - v.at, 6, dt); v.shows = 1 - smooth(4, 7, length(v.at - v.from))
        case .left: v.shows = 0
        case .stays: // a hop, and then it pecks, or looks
            if v.along > 0 { let k = min(1, v.since / 0.2); v.at = v.from + (v.to - v.from) * k + V3(0, 0.26 * k * (1 - k), 0) * 1.6; v.move.x = 0.3 * sin(k * .pi); if k >= 1 { v.along = 0; v.since = 0; v.next = v.chance.next(0.3, 2.2) } } else {
                v.move.x = 0; let pecks = sin(Double(v.id) + v.age * 0.7) > 0; v.pitch = toward(v.pitch, pecks ? max(0, sin(v.since * 11)) * 0.75 : 0, 18, dt); v.move.z = pecks ? 0 : max(0, sin(v.age * 2.3))
                if v.since > v.next { let b = v.chance.next(0, 6.283), r = v.chance.next(0.12, 0.26), far = v.home - v.at; v.to = ground(v.at + V3(cos(b) * r, 0, sin(b) * r) + far * 0.15, g); begin(&v, .stays); v.along = 1; v.pitch = 0 }; look(&v, v.to - v.from, 12, dt)
            }
        }
    }
    private mutating func run(_ v: inout Visit, _ g: Guest, _ a: Around) {
        let dt = a.dt, d = V3(v.to.x - v.at.x, 0, v.to.z - v.at.z), n = length(d); var quick = 0.0, up = 1.0
        switch v.mood {
        case .comes: up = smooth(0, 0.9, v.since); if v.since > 1 { begin(&v, .stays) }
        case .stays: quick = 0.5; if v.since > v.next { let b = v.chance.next(0, 6.283); v.to = ground(v.home + V3(cos(b), 0, sin(b)) * v.chance.next(0.1, 0.6), g); v.since = 0; v.next = v.chance.next(1.6, 4.5) }
        case .flees: quick = 2.3; up = 1 - smooth(0.75, 1.1, v.since); if v.since > v.next { v.at = v.to; begin(&v, .comes) }
        case .goes: up = 1 - smooth(0, 0.6, v.since)
        case .left: up = 0 }
        let go = min(n, quick * dt); if n > 1e-4 { v.at += d / n * go; v.along += go; if go > 0, n > 0.03 { let want = atan2(d.x, d.z) + .pi / 2; v.heading += atan2(sin(want - v.heading), cos(want - v.heading)) * (1 - exp(-10 * dt)) } } // sideways, always
        v.shows = up; v.at.y = land.y(v.at.x, v.at.z) + g.high - g.size * 1.1 * (1 - up); let runs = n > 0.03 && quick > 0; v.move = [runs ? 0.5 * sin(v.along * 60) : 0, 0, runs ? 0.1 : 0.35 + 0.35 * sin(v.age * 2.6) * smooth(-0.2, 0.3, sin(v.age * 0.5)), 0]
    }
    private mutating func bask(_ v: inout Visit, _ g: Guest, _ a: Around) {
        let dt = a.dt; var to = v.home, quick = 0.0; v.shows = 1
        switch v.mood {
        case .comes: quick = 1.3; v.shows = smooth(0, 0.3, v.since); if length(V3(to.x - v.at.x, 0, to.z - v.at.z)) < 0.03 { begin(&v, .stays) }
        case .stays: break
        case .flees: to = v.to; quick = 2.6; if v.since > v.next { begin(&v, .comes); v.shows = 1 }
        case .goes: to = v.from + V3(sin(v.heading), 0, cos(v.heading)) * 3; quick = 2.2; v.shows = 1 - smooth(0.5, 1, v.since)
        case .left: v.shows = 0 }
        let d = V3(to.x - v.at.x, 0, to.z - v.at.z), n = length(d), go = min(n, quick * dt); if n > 1e-4, go > 0 { v.at += d / n * go; v.along += go * 26; look(&v, d, 12, dt) }
        v.at.y = land.y(v.at.x, v.at.z) + g.high; let runs = go > 0 && n > 0.03, twitch = sin(v.age * 0.9 + Double(v.id)) > 0.93 ? 0.4 : 0
        v.move = [runs ? 0.6 * sin(v.along) : 0, runs ? 0.5 * sin(v.along * 0.5) : twitch * sin(v.age * 9), runs ? 0.1 : 0.06 * (1 + sin(v.age * 2.2)), 0]
    }
    private func bloom(_ v: inout Visit, _ a: Around) {
        let w = a.wind.at(v.at.x, v.at.z); v.pitch = 0.12 * sin(v.age * 0.8 + v.along) + 0.3 * (w.x * w.x + w.z * w.z).squareRoot()
        if v.mood == .goes { v.move.w = mix(1, -0.5, smooth(0, 2.5, v.since)); v.shows = 1 - smooth(5, 9, v.since) } else { v.shows = smooth(0, 3, v.age); v.move.w = smooth(1.5, 6, v.age); if v.age > 6, v.mood == .comes { begin(&v, .stays) } }
    }
    private func build(_ v: inout Visit, _ a: Around) { if v.mood == .goes { v.shows = 1 - smooth(0, 3, v.since) } else { v.shows = 1; v.left = v.age > 90 ? 1 : smooth(0, 3.2, v.age); if v.age > 3.2, v.mood == .comes { begin(&v, .stays) } } }

    // What is to be seen of it.

    /// So many pairs of tones somebody has, with ink and the light in an eye; so many sets of them there are, with the last three for what a finger throws up, and what
    /// the weather carries and drops.
    static let tones = 5, sets = 8
    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        // c has the weather in it already (`Weather.over`); colors that are only given here get it as well.
        func pair(_ s: (String, String), _ glow: Double) -> [F4] { [s.0, s.1].map { $0.hasPrefix("#") ? row(weather.tint(light($0), hour: a.hour), glow) : row(c.color($0, a.hour), glow > 0 ? glow : 0.3) } }
        var tones = [F4](repeating: .zero, count: Self.sets * Self.tones * 2); func put(_ i: Int, _ l: [(String, String)], _ glows: Set<Int>) { for (k, s) in l.enumerated() { let p = pair(s, glows.contains(k) ? 1 : 0); tones[(i * Self.tones + k) * 2] = p[0]; tones[(i * Self.tones + k) * 2 + 1] = p[1] } }
        let ink = [("#201a2e", "#201a2e"), ("#fff8ea", "#fff8ea")]; for (i, g) in dwelling.guests.enumerated() { put(i, g.tones + ink, g.glows.union([3, 4])) }
        if !dwelling.heads.isEmpty { put(dwelling.guests.count, Heads.tones, []) }
        if let b = dwelling.climate.carries { put(Self.sets - 2, b.tones, []) }; let soil = dwelling.soil; put(Self.sets - 3, soil.tones + [("cloud", "water2")], soil.glows ? [0, 1] : [])
        d.told = weather.told(a, c) + tones; d.lists = dwelling.guests.indices.map { k in all.filter { $0.kind == k && $0.shows > 0.001 }.flatMap { rows($0, Double(k)) } }
        d.lists.append(rings.filter { $0.z < 1.6 && $0.w > 0 }.flatMap { r in let y = dwelling.water(r.x, r.y) ?? land.y(r.x, r.y); return [row(V3(r.x, y + 0.012, r.y), 0.08 + r.z * 0.34 * r.w), F4(0, 0, 0, 1), .zero, F4(Float(Self.sets - 1), 1, 0, 0)] })
        d.lists += weather.lists(a); d.lists.append(treads.rows); d.lists.append(treads.posts); weather.change(&f, a); if !dwelling.heads.isEmpty { d.lists.append(heads.rows(dwelling.guests.count, a.eye.at)) }
    }
    /// Four rows each: where and how large; its turn; its joints; which tones are its own.
    private func rows(_ v: Visit, _ k: Double) -> [F4] {
        let g = dwelling.guests[v.kind], low = g.living == .swims ? 1 : max(0.02, v.shows), turn = Turn(axis: V3(0, 1, 0), angle: v.heading) * Turn(axis: V3(1, 0, 0), angle: v.pitch); var m = v.move
        if g.living == .lies || g.living == .built { m.x = v.left; m.z = (1 - v.left) * 0.8 }; return [row(v.at, g.size * max(v.fits, 0.4) * low), F4(turn.v), F4(m), F4(Float(k), 0, 0, 0)]
    }
    static let way = Way("there_corner", "there_paper", shadow: "there_shadow", both: true)
}

extension Place {
    /// What comes to this country and its weather, as something that is drawn like a country's own things. Its scenery is a `There`.
    public func there() -> Setting {
        let d = Dwelling.of(country.id); var s = Setting(There(d, self)), lists = 0
        func each(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { s.pieces.append(Piece(w, .each(mesh: s.meshes.count, list: lists, rows: 4), shadow: shadow, mirrored: mirrored)); s.meshes.append(m); lists += 1 }
        for g in d.guests { each(g.mesh, There.way, shadow: g.living == .swims ? .none : .living, mirrored: g.living != .swims) }
        each(.hoop, There.way); Weather.pieces(d, each); each(.tread, There.way); each(.post, There.way); if !d.heads.isEmpty { each(.clock, There.way) }; Answers.pieces(each); Finger.pieces(each); return s
    }
}
extension Mesh {
    /// A ring on the water, of paper.
    static let hoop: Mesh = { var m = Mesh(); for i in 0..<22 { let a = Double(i) / 22 * 2 * .pi; for r in [0.9, 1.0] { m.vertices.append(Vertex(V3(sin(a) * r, 0, cos(a) * r), V3(0, 1, 0))) }; let q = UInt32(i * 2), w = UInt32((i + 1) % 22 * 2); m.indices += [q, q + 1, w, q + 1, w + 1, w] }; return m.cut(0, soft: true) }()
}
