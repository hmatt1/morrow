// What happens: wind, a ball that walks the paths, the camera. Each step ends in a `Picture`, and nothing here knows who
// draws it. Or a `Moment`: one picture with fixed seed, hour and second, as the web version takes it (wild/tools/golden.mjs there).
import Foundation
import struct MorrowBeasts.Boxed
import struct MorrowBeasts.Seen

/// Where camera, lights and whoever pushes the grass were in the web version, at one moment. What follows from time alone isn't in it: wind,
/// clouds, colors and sun are worked out here, and have to come to the same.
public struct Moment: Codable, Sendable {
    struct Map: Codable, Sendable { let at: [Double], half: Double }
    public let name, country: String
    /// aspect: the breadth of the picture over its height.
    public let hour, seconds, aspect: Double
    let eye, right, up, back: [Double], fov, air: Double, seen: [Double], fearing: Double, push: [[Double]], ball, turn: [Double], radius: Double
    let shade, own: Map, lamps, lampColors: [[Double]], pressed: [Int]
    /// What chance had brought about by then, in countries with a setting of their own.
    let here: [String: [[Double]]]?
    public static let all: [Moment] = Country.read("moments")
}

/// Who and what is there, and how it is looked at. `World` draws it, and moves grass and camera by it. It never asks who that is.
public struct Cast: Sendable {
    public init() {}
    /// How the camera looks. near: how far off it is. rise: how much higher than whom it looks at. side: from where, a heading. aside: how far the
    /// eye has moved to its right, so that nobody is cut off. sky: how far it may look further up so that there is sky in the picture.
    /// still: somebody is held, and it doesn't go round them.
    struct Lens: Sendable { var near = 7.4, pitch = 0.07, slack = 0.52, lead = 0.38, rise = 0.8, side = 0.0, aside = 0.0, sky = 0.23, still = false }
    struct Prop: Sendable { var kind: String, at: V3, turn = Turn(), size: Double }
    /// The middle of whom we look at, how wide they are for the grass before them, and how far the small shadow map reaches.
    var focus = V3.zero, speed = 0.0, heading = 0.0, wide = 0.48, reach = 1.1
    /// What the eye looks at, if that isn't them: one is somewhere by oneself (Walk.swift).
    var gaze: V3?
    /// Where their head is and how large, if they have one that can be seen.
    var head: SIMD4<Double>?
    var lens = Lens(), props: [Prop] = []
    /// A cloth that lies there, or that somebody has: its corners, row by row (`Cloth.n` a row). Empty if there is none.
    var cloth: [MorrowBeasts.Seen.Place] = []
    /// What moves plants aside, and what presses them down: x, z, how wide.
    var push: [SIMD4<Double>] = [], press: [(Double, Double, Double)] = []
    /// How they feel, how tall they are, and where on their back a bird would sit.
    var mood = Mood(), tall = 1.0, back = V3.zero
    /// The blanket hangs on the tree, and nobody has it.
    var hangs = false
    /// What they do, by its name in the ontology, and how afraid they are, 0 to 1: a country may answer to that.
    var doing: String?, afraid = 0.0
    /// An egg that is tapped or opens, or a goodbye (Beginning.swift).
    var cradle: Cradle?
    /// How far before their middle their nose is.
    var nose = 0.55
    /// Somebody of the same shape is there who is only of stone.
    var stone = false
    /// At most so many props are drawn.
    static let most = 6
}

/// A country at a moment: its light, its wind, its grass, and the camera.
public struct World: Sendable {
    public static let shadeSize = 1536, ownSize = 768, farSize = 1024
    @Boxed public private(set) var place: Place
    /// 0 day, .5 dusk, 1 night. Goes there slowly.
    public var wantedHour: Double
    private(set) var hour: Double, t = 0.0, wind: Wind
    @Boxed private(set) var follow = Follow()
    private var setting: Setting?
    /// What comes here and goes, and the weather (Kit/There.swift), and the country under this sky.
    @Boxed private(set) var there: There
    /// A finger on the land: what it does there, where in the picture it is, and where it came down since the last step.
    @Boxed private var finger: Finger
    private var pointed: (x: Double, y: Double)?, began: (x: Double, y: Double)?, rests: Finger.On?, knocked: Int?, aloft = false
    /// How long the finger of a tap is still there.
    private var lifts = 0.0
    /// What was tapped last that isn't the land, and what comes of that by what it is made of (Kit/Asked.swift, Kit/Answers.swift).
    @Boxed private(set) var lastAsked: Asked? = nil
    /// The how manieth touch that was, so that nobody hears it at another one.
    private var askedAt = -1
    @Boxed private(set) var answers = Answers()
    @Boxed private(set) var stands: Stands
    /// Whether the last thing that was tapped answered in a way of its own, and not by its material. And for how long Wind country's birds are still startled.
    private(set) var marvelled = false
    /// What came of the last tap that somebody near might notice. Nil: it was the land, which is called to, or the sky, or too far off. taps: one is being answered just now.
    private(set) var came: Answers.Came?
    private var taps = false
    private mutating func comes(_ c: Answers.Came, at p: V3) { if taps, length(p - follow.eye.at) < Self.beyond { came = max(came ?? c, c) } }
    private var scattered = 0.0, windTaps = WindTaps()
    /// When this country last did by itself what it does under a finger, and where somebody would look then.
    private var signs = Signs(), sign: (at: V3, ago: Double)?
    /// Whether somebody knows what it does under a finger. Once they do there are no more signs.
    /// Something there asks whether anybody has seen that just now.
    var beckons: Bool { sign != nil }
    var found: Bool { get { signs.found } set { if newValue { signs.find() } } }
    @Boxed private var under: (mark: SIMD3<Int>, country: Country?) = (.zero, nil)
    private var tracks: Tracks, planting: Planting, first = true, chance = Chance(7)
    /// The eye is on its way somewhere else (Walk.swift).
    @Boxed private var trip: Trip? = nil
    /// Where one goes out of this country (Beyond.swift).
    @Boxed private(set) var borders: [Border] = []
    @Boxed private var moment: Moment? = nil
    @Boxed private var cast = Cast()
    @Boxed private var colors: (hour: Double, is: Hour)? = nil
    private var shadeAt: V3?, shadeSun = V3.zero, shade = Columns(), farAt: V3?, farSun = V3.zero, far = Columns()
    /// Rings on the water, and who they come from next. Seeds and birds, and the blanket while it hangs there.
    private(set) var rings = [SIMD4<Double>](repeating: [0, 0, 9, 0], count: 10), nextRing = 0, air: Air?
    var cloth: Cloth?

    public init(_ place: Place, hour: Double = 0) {
        _place = Boxed(wrappedValue: place); self.hour = hour; wantedHour = hour; _stands = Boxed(wrappedValue: place.setting?.stands ?? Stands(place.solid, place.meshes))
        _there = Boxed(wrappedValue: There(.of(place.country.id), place)); _finger = Boxed(wrappedValue: Finger(.of(place.country.id))); wind = Wind(place.country.wind); tracks = place.tracks; planting = place.planting
        if place.setting == nil { air = Air() }; cloth = place.line.map { Cloth(from: $0.0, to: $0.1) }
        setting = place.setting; follow.over *= setting?.over ?? 1; _ = tracks.taken() // as it is from the beginning the graphics card has it already
    }
    /// Stands still at that moment.
    public init(_ place: Place, _ m: Moment) {
        self.init(place, hour: m.hour); moment = m; air = nil; cloth = nil; planting.near = 0 // the web version has no closer blades
        for _ in 0...Int((m.seconds * 60).rounded()) { wind.step(1 / 60); t += 1 / 60 }
        for i in stride(from: 0, to: m.pressed.count, by: 2) { tracks.set(m.pressed[i], UInt8(m.pressed[i + 1])) }
        for w in m.here?["worn"] ?? [] { tracks.wear(at: Int(w[0]), UInt8(w[1])) }
        tracks.all()
        wind.push = m.push.map { SIMD4($0) }; cast.props = [.init(kind: "ThingKind_Ball", at: V3(m.ball), turn: Turn(SIMD4(m.turn)), size: m.radius)]; follow.show(m)
        setting?.scenery.stand(m.here ?? [:])
    }

    /// A finger turns the camera, in points. Two bring it nearer.
    public mutating func drag(_ dx: Double, _ dy: Double) { follow.drag(dx, dy); if trip != nil { trip!.drag(dx, dy) } }
    public mutating func nearer(_ k: Double) { follow.nearer(k) }
    /// The camera doesn't drift by itself, for whoever gets dizzy.
    public var calm = false
    /// From where it is looked at now, or will be at once: a heading. And whether the camera would go round if there were a reason (Camera.swift).
    func side(_ wanted: Double) -> Double { first ? wanted : follow.yaw }
    var mayTurn: Bool { first || follow.isFree }
    var isNew: Bool { first }
    /// The shadow map has been used for another picture, and has to be drawn again.
    public mutating func shadeIsGone() { shadeAt = nil; farAt = nil }
    /// The camera goes there at once, and doesn't follow.
    mutating func again() { first = true; trip = nil }
    /// The same, but the eye goes there over the ground, and is there when it has got there.
    mutating func setsOut(_ way: [V3], lasts: Double? = nil) { guard !first || trip != nil else { return }; trip = Trip(follow.eye, along: way, lasts: lasts); first = true }
    var walks: Bool { trip != nil }
    /// How much of the way there is behind it, 0 to 1.
    var gone: Double { trip?.share ?? 1 }
    /// Nobody has seen anything here yet, and the eye begins there, near the ground, and looks that way.
    mutating func begins(at p: V3, toward q: V3) {
        let d = V3(q.x - p.x, 0, q.z - p.z), way = length(d) > 0.01 ? normalize(d) : V3(0, 0, -1), x = p.x - way.x * 1.5, z = p.z - way.z * 1.5; var e = follow.eye; e.look(from: V3(x, max(floor(x, z), floor(p.x, p.z)) + 0.9, z), to: V3(p.x + way.x * 3, floor(p.x, p.z) + 0.8, p.z + way.z * 3)); follow.put(e); first = false
    }
    /// The stones there are, for tests.
    var stones: Treads { there.treads }
    /// No stone lies there.
    mutating func clears(_ p: V3, _ r: Double) { there.treads.clear(p.x, p.z, r) }
    /// The eye goes on for a moment, and what grows there is pressed down by whoever walks.
    private mutating func goes(_ dt: Double) {
        guard var w = trip else { return }; let s = setting?.scenery, l = place.land, flat = place.water
        let e = w.step(dt, to: follow.eye, calm: calm) { x, z in max(l.y(x, z), s?.water(x, z) ?? flat ?? -.infinity) }
        follow.put(e); trip = w.isOver ? nil : w; if e.at.y - l.y(e.at.x, e.at.z) < 1 { tracks.press(e.at.x, e.at.z, 0.17, 0.7) }
    }
    /// Somebody stirs there who can't come, and one hears it: what grows there rustles, and bends this way.
    mutating func rustles(_ p: V3) { let e = follow.eye.at, d = V3(e.x - p.x, 0, e.z - p.z), way = length(d) > 0.01 ? normalize(d) : V3(0, 0, 1); finger.strike(p, finger.soil.kind, wide: 0.3, force: 0.5); wind.gust(x: p.x, z: p.z, dx: way.x, dz: way.z, power: 0.8) }
    /// How one sees where one can go: stones from place to place. Where the ground is soft there is a path as well; Wind country and the high meadow have always had theirs.
    mutating func showPaths() {
        borders = outs(); let l = borders.compactMap { b in place.spots[b.place].map { route(V3($0.x, 0, $0.z), b.at) } } + paths, land = place.land, s = setting?.scenery, flat = place.water, void = place.setting?.void
        // In shallow water they stand out of it, and one could step from one to the next.
        func lies(_ x: Double, _ z: Double) -> Double? { if void?(x, z) == true { return nil }; let y = land.y(x, z), w = s?.water(x, z) ?? flat ?? -.infinity; return y > w ? y : y > w - 0.45 ? w : nil }
        var t = Treads(l, place.country.id, lies: lies); t.stands(borders, place.country.id, lies: lies); there.treads = t
        if place.country.id == "marsh" { for p in l { tracks.wear(p.map { ($0.x, $0.z) }, 0.26) } }
    }
    /// Something has touched the water there. Nothing happens where there is none.
    mutating func ring(_ x: Double, _ z: Double, _ strength: Double) {
        guard let w = place.water, place.land.y(x, z) < w else { return }; rings[nextRing % 10] = [x, z, 0, strength]; nextRing += 1
    }
    /// A tap on the land, the water or whatever stands there, 0 to 1 from the picture's left and its top. What lies under it answers in the next picture, and nobody
    /// has to say what that is. A finger that is drawn over the land turns the camera, and nothing else: it never comes here.
    public mutating func tap(at p: (x: Double, y: Double)) { rests = nil; knocked = nil; began = p; pointed = p; lifts = 0.12; came = nil; taps = true; touching(around()); taps = false }
    /// Where it meets the country. Nil: in the sky, or too far off, or too far down.
    /// How far a place is from the finger in the picture, in points.
    private func near(_ p: V3, _ f: (x: Double, y: Double)) -> Double { let q = follow.seen(p); return q.far > 0 ? hypot((f.x - q.x) * follow.eye.aspect, f.y - q.y) / 0.026 * 26 : .infinity }
    private func meets(_ p: (x: Double, y: Double)) -> Finger.On? {
        let o = follow.eye.at, d = follow.ray(p.x, p.y), land = place.land, pools = there.dwelling.pools.values
        func on(_ q: V3, _ wet: Bool) -> Finger.On { Finger.On(at: q, wet: wet, wide: clamp(0.1 * follow.eye.half * length(q - o), 0.15, 0.85)) }
        for b in pools where b.bowl && d.y < 0 { let q = o + d * ((b.level - o.y) / d.y); if hypot(q.x - b.x, q.z - b.z) < b.r * 1.1 { return on(q, true) } }
        guard let g = land.hit(o, d, far: 40), g.y > o.y - 7 else { return nil }
        func level(_ x: Double, _ z: Double) -> Double? { water(x, z) ?? pools.first { !$0.bowl && hypot(x - $0.x, z - $0.z) < $0.r * $0.wide }?.level }
        if let w = level(g.x, g.z), w > g.y + 0.004, d.y < 0 { let q = o + d * ((w - o.y) / d.y); if let v = level(q.x, q.z), abs(v - w) < 0.01, v > land.y(q.x, q.z) { return on(q, true) } }
        return on(g, false)
    }
    private mutating func touching(_ a: Around) {
        // What stands over the ground, before the ground. Each by itself: see Boxed.swift.
        if pointed == nil, began == nil { knocked = nil }; answers.step(a); ask(a); throwUp(); blow(); knock(a); reach(a); if setting?.scenery.discovered == true { signs.find() }; beckon(a); if knocked != nil || aloft { _ = finger.step(a, began: nil, now: nil) } else { ground(a) }
    }
    /// What a finger is on there, if that isn't the land and nothing that the country has an answer of its own for: the nearest thing one sees, and else the sky.
    func asked(at p: (x: Double, y: Double), _ a: Around) -> Asked? {
        let o = follow.eye.at, d = follow.ray(p.x, p.y), e = follow.eye, land = place.land; var g = land.hit(o, d); if let q = g, setting?.void?(q.x, q.z) == true { g = nil }
        let on = g.map { Spot($0.x, $0.z) }, mine = setting == nil ? there.under({ near($0, p) }, on) : setting!.scenery.under({ near($0, p) }, on)
        if mine != nil { return setting == nil || meets(p) != nil ? nil : Asked(matter: .flower, name: "own", at: o + d * 6, far: 6, size: 1) } // a flower before the sky: there is no land behind it that one would hear
        // Until where anything could be before the land, or before what the country answers for by itself.
        let wall = setting?.scenery.wall(o, d, land).map { length($0.at - o) }, until = min(g.map { length($0 - o) + 0.05 } ?? .infinity, wall.map { $0 - max(0.6, $0 * 0.05) } ?? .infinity)
        func far(_ q: V3, _ size: Double) -> Double? { let f = -dot(q - o, e.back); guard f > 0.4, f < until + size else { return nil }; return near(q, p) < max(24, size * 0.5 / (f * e.half * 2) * 1000) ? f : nil }
        var best = there.touched(far); func take(_ q: Asked?) { if let q, q.far < best?.far ?? .infinity { best = q } }
        for m in setting?.scenery.moving(a) ?? [] { if let f = far(m.at, m.size), m.matter != .steam || f > 2.5 + m.size /* who stands in steam looks through it */ { take(Asked(matter: m.matter, name: m.name, at: m.at, far: f, size: m.size, which: m.which)) } }
        if setting == nil, let air { // three rows each, and the first says where
            let l = air.drawnBirds(hour); for i in stride(from: 0, to: l.count - 2, by: 3) where l[i].w > 0 { let at = V3(Double(l[i].x), Double(l[i].y), Double(l[i].z)); if let f = far(at, 0.6) { take(Asked(matter: .beast, name: "birds", at: at, far: f, size: 0.6, which: i / 3)) } }
        }
        let alive = best?.far; take(standing(p, until, edge: wall == nil)); if let s = setting { take(stands.plant(o, d, until: until, s.growths, land)) }
        // Water that lies before it, as in a bowl of stone, but not before who swims right under it, and lights at night that one sees over far mountains: those answer, as they always did.
        let lies = meets(p), lights = setting?.scenery.answers(sky: d, hour: hour) == true, first = best?.far ?? .infinity, swims = alive != nil && alive == best?.far ? 0.5 : 0; if let lies, lies.wet, length(lies.at - o) < first - swims { return nil }; if lights, first > 40 { return nil }
        if best != nil || wall != nil { return best }
        // Land that is too far off for a finger to lie on it, or nothing at all.
        if let g { return lies == nil ? Asked(matter: .hill, name: "land", at: g, far: length(g - o), size: 9) : nil }
        let round = place.disc * 0.068 * 1.7, isDisc = place.disc > 0 && dot(d, place.country.sun(hour)) > cos(round), roof = stands.over == .leaf
        return Asked(matter: roof ? .leaf : isDisc ? .disc : hour > 0.6 ? .star : .cloud, name: "sky", at: o + d * (roof ? 8 : 40), far: roof ? 8 : 40, size: 9)
    }
    /// The same for a test, or for whoever wants to know before anybody taps.
    func asked(at p: (x: Double, y: Double)) -> Asked? { asked(at: p, around()) }
    /// A thing that stands there. edge: also one right beside the finger, for a stalk is thinner than that.
    private func standing(_ p: (x: Double, y: Double), _ until: Double, edge: Bool) -> Asked? {
        let o = follow.eye.at, meshes = setting?.meshes ?? place.meshes; func at(_ x: Double, _ y: Double) -> Stands.Hit? { stands.hit(o, follow.ray(x, y), until: until, meshes) }
        var nearest = at(p.x, p.y); if nearest == nil, edge { for k in 0..<6 { let b = Double(k) * 1.0472; if let q = at(p.x + cos(b) * 0.008 / follow.eye.aspect, p.y + sin(b) * 0.008), q.far < nearest?.far ?? .infinity { nearest = q } } }
        guard let h = nearest, !(h.name == "snow_thing" && h.matter != .stone && !edge) else { return nil } // a fir near by lets its snow go by itself
        return Asked(matter: h.matter, name: h.name, at: h.at, far: h.far, size: h.size)
    }
    /// It answers, whoever lives there looks, and the land under it is left alone. Only a plant is bent as well.
    private mutating func ask(_ a: Around) {
        guard let b = began, knocked == nil, let q = asked(at: b, a) else { return }; lastAsked = q; let wide = clamp(0.1 * follow.eye.half * q.far, 0.15, 60), eye = follow.eye.at
        if let r = q.root { rests = Finger.On(at: r, wet: false, wide: min(wide, 0.85)); finger.notice(q.at) } else { began = nil; knocked = Self.stood; finger.strike(q.at, q.matter.sounds, wide: wide, force: 0.7) }
        askedAt = finger.taps + (q.root == nil ? 0 : 1); if let id = q.id { there.leap(at: id) }; if q.name == "birds" { scattered = 1.6 }; marvelled = q.name == "birds" || setting?.scenery.marvel(q, a) == true
        if setting == nil, !marvelled { let here = place, l = windTaps.marvel(q, here); for t in l { give(t) }; marvelled = !l.isEmpty }
        if ["flock", "birds", "crab", "frog", "fish"].contains(q.name) || q.id != nil && q.matter == .beast { comes(.flees, at: q.at) } else if !["sky", "land", "moon"].contains(q.name) { comes(.sounds, at: q.at) }
        if !marvelled { let c = answers.answer(q, wide: wide, eye: eye, country: place.country.id, ground: q.far < 40 && setting?.void?(q.at.x, q.at.z) != true); if q.name != "sky", q.name != "land" { comes(c, at: q.at) } }
        guard Self.sways.contains(q.name), q.matter != .stone else { return }; let way = normalize(V3(q.at.x - eye.x, 0, q.at.z - eye.z)); wind.gust(x: q.at.x - way.x * 2, z: q.at.z - way.z * 2, dx: way.x, dz: way.z, power: marvelled ? 0.9 : 0.45)
    }
    /// What a country has thrown up by itself.
    private mutating func throwUp() { for t in setting?.scenery.thrown() ?? [] { give(t) } }
    private mutating func give(_ t: Thrown) {
        if let q = lastAsked, q.name != "sky" { comes(Answers.came(t.parts), at: length(q.at - follow.eye.at) < Self.beyond ? t.at : q.at) } // what is far off stays far off, also if a leaf of it comes nearer
        let eye = follow.eye.at, far = length(t.at - eye), ground = far < 40 && setting?.void?(t.at.x, t.at.z) != true
        answers.give(t.parts, at: t.at, t.matter, wide: clamp(0.1 * follow.eye.half * far, 0.15, 60), eye: eye, country: place.country.id, ground: ground)
    }
    /// What the wind moves, and a tap with it. And the number of a thing that has been tapped and isn't one of the country's walls.
    private static let sways: Set<String> = ["paper", "crown", "canyon_bough", "canyon_crown"], stood = -1
    private mutating func beckon(_ a: Around) {
        if let s = sign { sign = s.ago > 2.6 ? nil : (s.at, s.ago + a.dt) }; guard signs.step(a.dt, touched: pointed != nil || began != nil, still: a.cradle != nil || a.fear > 0.35) else { return }
        let see = Sight(follow, who: a.at, tall: a.size), n = signs.many, s = setting == nil ? there.invite(a, see, turn: n) : setting!.scenery.invite(a, see, turn: n); signs.was(s != nil); guard let s else { return }
        sign = (s.at, 0); finger.sign(s, wide: clamp(0.07 * follow.eye.half * length(s.at - follow.eye.at), 0.1, 2)); if s.seeds > 0 { finger.scatter(s.at, s.seeds, V3(wind.way.x, 0.3, wind.way.z), size: 0.7) }
    }
    private mutating func blow() {
        let eye = follow.eye.at
        if let p = began ?? pointed, knocked == nil, let i = there.under({ near($0, p) }, nil) {
            let to = there.heads.all[i].top, away = normalize(V3(to.x - eye.x, 0, to.z - eye.z)), way = normalize(away + V3(-away.z, 0, away.x) * 0.5) // as if one blew at it
            if let q = there.burst(i, way) { signs.find(); comes(.falls, at: q); finger.strike(q, .puff, wide: 0.2); wind.gust(x: q.x - way.x * 2.5, z: q.z - way.z * 2.5, dx: way.x, dz: way.z, power: 1) }
        }
        for h in there.flown() { finger.scatter(h.at, 26, h.way, size: 0.7) }
    }
    /// What is in the sky, as long as the finger is there.
    private mutating func reach(_ a: Around) {
        guard setting != nil else { return }; func far(_ p: (x: Double, y: Double)) -> V3 { follow.eye.at + follow.ray(p.x, p.y) * 40 }
        if let b = began, setting!.scenery.answers(sky: follow.ray(b.x, b.y), hour: hour) { aloft = true; began = nil; signs.find(); finger.strike(far(b), .light, wide: 1); setting!.scenery.sky(follow.ray(b.x, b.y), a) }
        else if aloft { if let p = pointed { finger.notice(far(p)); setting!.scenery.sky(follow.ray(p.x, p.y), a) } else { aloft = false; setting!.scenery.sky(nil, a) } }
    }
    private mutating func knock(_ a: Around) {
        if rests == nil, let b = began, let w = setting?.scenery.wall(follow.eye.at, follow.ray(b.x, b.y), place.land), w.which != knocked {
            let wide = clamp(0.1 * follow.eye.half * length(w.at - follow.eye.at), 0.15, 3); finger.strike(w.at, w.kind, wide: wide, bits: w.bits, wet: w.wet, note: w.note); setting!.scenery.down(w.at, on: .wall, a); began = nil; knocked = w.which; signs.find()
            if w.kind != .cloud { comes([.snow, .leaf].contains(w.kind) ? .falls : .sounds, at: w.at) } // a fir lets its snow go, and a large leaf its water. The sea of clouds is far off
        }
    }
    private mutating func ground(_ a: Around) {
        // As long as it doesn't move it stays on its place in the land, also when the picture goes along with somebody.
        let came = began.flatMap { rests ?? meets($0) }, now = pointed.flatMap { rests ?? meets($0) }; began = nil; rests = now
        if let came { setting?.scenery.down(came.at, on: came.wet ? .water : .ground, a) }
        for d in finger.step(a, began: came, now: now) {
            switch d {
            case .ring(let p, let k):
                if setting == nil { ring(p.x, p.z, k) } else if !setting!.scenery.ring(p.x, p.z, k, place.land), finger.on == .water { there.ring(p, k * 0.6) }
            case .line(let p, let q, let wide):
                setting?.scenery.line(p, q, wide); guard finger.soil.keeps, finger.soil.kind != .snow else { continue }
                let n = max(1, Int((length(q - p) / (wide * 0.4)).rounded(.up))); for i in 1...n { let t = Double(i) / Double(n); tracks.press(p.x + (q.x - p.x) * t, p.z + (q.z - p.z) * t, wide * 0.8, 1) }
            }
        }
    }
    /// It is that hour at once.
    mutating func at(_ h: Double) { hour = h; wantedHour = h }
    public var eye: Eye { follow.eye }
    /// What life says of this country: which things are here, and how much there is of each signal. anew: nobody has looked for a while, so nothing arrives, it is there.
    mutating func tell(_ s: Seen, anew: Bool = false) { let first = anew || !there.met; there.tell(s.things, anew: first); for (n, l) in there.signals(s) { hear(n, l) }; if first { there.settle() } }
    /// One of those things, if it is to be seen, whether it sits still, and somebody who leaps at it.
    func thing(_ id: EntityID) -> Laid? { there.laid(id) }
    func sits(_ id: EntityID) -> Bool { there.sits(id) }
    /// Whether that is one of the ontology's places in this country.
    func knows(_ place: String) -> Bool { there.knows(place) }
    mutating func leap(at id: EntityID) { there.leap(at: id) }
    /// Where somebody stands who wants to be so far off something: not in deep water, and not in a stone.
    func beside(_ p: V3, _ way: V3, _ far: Double) -> Spot { var f = far; while f < far + 3, there.deep(p.x + way.x * f, p.z + way.z * f) { f += 0.1 }; let q = free(p.x + way.x * f, p.z + way.z * f, 0.2); return Spot(q.x, q.z) }
    /// As on any day: nothing has come, and there is no weather.
    mutating func plain() { there.clear(); finger = Finger(finger.soil); answers = Answers(); lastAsked = nil; pointed = nil; lifts = 0; began = nil; rests = nil; signs.never(); sign = nil }
    /// For a picture of another breadth.
    public mutating func fit(_ aspect: Double) { follow.fit(aspect) }

    public mutating func step(_ dt: Double, _ c: Cast) {
        cast = c; t += dt; hour += clamp(wantedHour - hour, -dt / 3, dt / 3); wind.hush = c.cradle?.held ?? 0; wind.step(dt)
        for p in c.press { tracks.press(p.0, p.1, p.2, 0.8) }
        if let w = setting?.scenery.washes(place.land) { tracks.fade(dt, w) }
        tracks.step(dt); wind.push = c.push
        for i in rings.indices { rings[i].z += dt }
        let land = place.land; var mood = c.mood; if scattered > 0 { scattered -= dt; mood.fear = 1 } // startled by a finger they do what they do when somebody is afraid: up and away, and they come back
        air?.step(dt, land, wind, round: c.focus, size: c.tall, back: c.back, mood: mood, hour: hour)
        // Only while somebody can see it: nobody knows how a cloth hangs that nobody looks at.
        if c.hangs, let l = place.line { let q = follow.seen((l.0 + l.1) / 2), w = wind.at(l.0.x, l.0.z); if q.far > 0, q.x > -0.3, q.x < 1.3 { cloth?.step(dt, wind: (w.x * 9, w.z * 9 + 0.6 * sin(t * 1.7))) } }
        follow.look(c.lens, drift: calm ? 0 : 0.14, tilt: setting?.tilt ?? 0, dt, instant: first)
        follow.step(dt, .init(at: c.gaze ?? c.focus, speed: c.gaze == nil ? c.speed : 0, heading: c.heading), place.land, near: c.lens.near, side: c.lens.side, still: c.lens.still, instant: first); first = false; follow.move(c.lens.aside); goes(dt)
        let a = around(dt); setting?.scenery.step(a); there.step(a); touching(a); if pointed != nil { lifts -= dt; if lifts <= 0 { pointed = nil; rests = nil } }
        for g in there.weather.gusts { wind.gust(x: g.x, z: g.z, dx: g.dx, dz: g.dz, power: g.power) }; for p in there.presses { tracks.press(p.x, p.y, p.z, 1) }
        for t in setting?.scenery.tread() ?? [] { switch t { case .wear(let way, let r): tracks.wear(way, r); case .press(let x, let z, let r, let how): tracks.press(x, z, r, how); case .forget: tracks.forget() } }
    }
    /// The country's word was said so long ago, by the clock.
    mutating func resume(after seconds: Double) { setting?.scenery.resume(after: seconds) }
    private func around(_ dt: Double = 0) -> Around {
        var a = Around(wind: wind, land: place.land); a.size = cast.tall; a.head = cast.head; a.reach = cast.reach; a.feet = cast.push; a.back = cast.back; a.glad = cast.mood.glad; a.low = cast.mood.low; a.dt = dt; a.t = t; a.hour = hour; a.eye = follow.eye; a.at = cast.focus; a.speed = cast.speed; a.heading = cast.heading; a.doing = cast.doing; a.fear = cast.afraid; a.nose = cast.nose; a.ball = cast.props.first { $0.kind == "ThingKind_Ball" }?.at; a.cradle = cast.cradle; return a
    }
    /// The shell has broken there, and the country says its own word by itself.
    mutating func born(at p: V3) { guard setting != nil else { happen(at: p); return }; let a = around(); setting!.scenery.born(at: p, a) }
    /// How high the water stands at a place, if there is some in this country.
    public func water(_ x: Double, _ z: Double) -> Double? { setting?.scenery.water(x, z) ?? place.water }
    /// Out of the way of stones, trees and water.
    func free(_ x: Double, _ z: Double, _ r: Double) -> (x: Double, z: Double) {
        var x = x, z = z
        for b in place.blocks { let dx = x - b.x, dz = z - b.y, d = (dx * dx + dz * dz).squareRoot(), q = b.z + r; if d < q, d > 0 { x = b.x + dx / d * q; z = b.y + dz / d * q } }
        let q: (x: Double, z: Double) = place.hold?(x, z, r) ?? (x, z); guard let s = place.stones else { return q }; let p = s.free(q.x, q.z, r); return place.hold?(p.x, p.z, r) ?? p // nobody goes over the edge for a stone
    }
    /// What one stands on: the land, and what lies on it flat.
    var underfoot: @Sendable (Double, Double) -> Double { let land = place.land, stones = place.stones, steps = FlatStones(there.treads, land); return { x, z in land.y(x, z) + max(stones?.lies(x, z) ?? 0, steps.lies(x, z)) } }
    /// How far somebody there has to go aside, whose places those are (x, z, how wide), so that nothing of them is in a rock, or beyond the edge of the land.
    func aside(_ l: [V3]) -> V3 {
        var d = V3.zero; for p in l { if let s = place.stones { let need = p.z - s.away(p.x, p.y); if need > 0 { let w = s.out(p.x, p.y), v = V3(w.x, 0, w.z) * need; if dot(d, v) <= 0 || length(v) > length(d) { d = dot(d, v) < 0 ? d + v : v } } }; for k in stride(from: 0, to: there.treads.posts.count, by: 4) { let r = there.treads.posts[k], v = V3(p.x - Double(r.x), 0, p.y - Double(r.z)), need = p.z + 0.2 * Double(r.w) - length(v); if need > 0, length(v) > 1e-6, need > length(d) { d = d + normalize(v) * need * 0.7 } }; if let h = place.hold?(p.x, p.y, p.z * 0.2) { let v = V3(h.x - p.x, 0, h.z - p.y); if length(v) > max(0.01, length(d)) { d = v } } }; return d
    }
    /// What goes on there that whoever lives there may notice: a line, somewhere to look, and an echo.
    var news: String? { setting?.scenery.news }
    var sounds: Own { var o = (setting?.scenery as? any Sounding)?.sounds ?? Own(); there.weather.sound(&o); o.taps = finger.taps; o.struck = finger.struck.rawValue; o.note = finger.note; o.force = finger.force; o.soil = finger.on.rawValue; o.upright = finger.upright; if let q = lastAsked, q.name != "own", finger.taps == askedAt { o.matter = q.matter.rawValue; o.name = q.name; o.size = q.size; o.night = hour > 0.5 }; return o }
    var sight: V3? { fingered ?? sign?.at ?? setting?.scenery.sight ?? there.sight }
    /// Where a finger is on the land, or was a moment ago.
    var fingered: V3? { finger.sight }
    var seedHeads: Heads { there.heads }
    var echo: Echo.Stand? { setting?.scenery.echo }
    /// What life says of this country: a signal of the ontology, and how much of it there is, 0 to 1.
    public mutating func hear(_ signal: String, _ level: Double) { setting?.scenery.hear(signal, level); there.hear(signal, level) }
    /// What goes on there, for tests.
    var theScenery: (any Scenery)? { setting?.scenery }
    /// Where one of the ontology's places is now.
    func spot(_ place: String) -> Place.Corner? { setting?.scenery.spot(place) ?? self.place.spots[place] }
    /// Something of the country's own that lies under a finger, and what comes of touching it: whether its word was said by that.
    func own(_ near: (V3) -> Double, _ on: Spot?, ray: V3? = nil) -> Int? {
        let own = setting == nil ? there.under(near, on) : setting!.scenery.under(near, on) ?? ray.flatMap { setting!.scenery.wall(follow.eye.at, $0, place.land) != nil ? Self.wall : setting!.scenery.answers(sky: $0, hour: hour) ? Self.sky : nil }
        if own != nil { return own }; guard let ray else { return nil }; guard let on, setting?.void?(on.x, on.z) != true else { return Self.over }
        // What stands far off answers by itself, and nobody is sent there because of it. The land, and what stands near, is called to as before.
        let eye = follow.eye.at, until = length(V3(on.x, place.land.y(on.x, on.z), on.z) - eye) + 0.05; guard until > Self.beyond, let h = stands.hit(eye, ray, until: until, setting?.meshes ?? place.meshes) else { return nil }
        return h.far > Self.beyond ? Self.over : nil
    }
    mutating func touch(_ thing: Int) -> Bool { if thing == Self.over || [Self.wall, Self.sky].contains(thing) && knocked == Self.stood { return false }; let a = around(); signs.find(); return setting == nil ? there.touch(thing, a) : setting!.scenery.touch(thing, a) }
    /// The numbers of its walls and of its sky among its own things.
    static let wall = 99, sky = 98
    /// And of whatever is before the sky or in it: a tree, a hill, a cloud. What that is is asked when it is tapped.
    static let over = 97
    /// From so far away on a thing is far off.
    static let beyond = 14.0
    /// What happens only there, round a place, such as a gust over the grass. way: 1 to the right, -1 to the left.
    public mutating func happen(at p: V3, way: Double? = nil) {
        if setting != nil { let a = around(); setting!.scenery.happen(at: p, way: way, a); return }
        let side = follow.yawNow, a = way.map { $0 > 0 ? -side + 0.15 : .pi - side - 0.15 } ?? wind.kind.angle + chance.next(-0.7, 0.7), c = (cos(a), sin(a))
        wind.gust(x: p.x - c.0 * 5, z: p.z - c.1 * 5, dx: c.0, dz: c.1, power: 1.2)
    }

    /// The country alone, as somebody sees it who has just come: for a picture of it.
    public mutating func still(_ aspect: Double) -> Picture {
        let s = place.spots["PlaceKind_Clearing"]!; fit(aspect); var c = Cast(); c.focus = V3(s.x, place.land.y(s.x, s.z) + 0.5, s.z); c.lens = .init(near: 6.5, rise: 0.9, side: place.side); calm = true; for _ in 0..<60 { step(1 / 30, c) }; var p = picture(aspect); p.shade = true; return p
    }
    /// What is to be drawn now, for a picture of this breadth over its height.
    public mutating func picture(_ aspect: Double) -> Picture {
        if moment == nil { follow.fit(aspect) }
        let sky = there.weather; if sky.mark != under.mark { under = (sky.mark, sky.mark == .zero ? nil : sky.over(place.country)); colors = nil }
        if colors?.hour != hour { colors = (hour, (under.country ?? place.country).at(hour)) }
        var p = Picture(); things(&p); light(&p.frame); shadows(&p); own(&p); return p
    }
    // In parts, so that none of them needs much room for itself: see Boxed.swift.
    private mutating func own(_ p: inout Picture) {
        let a = around(), c = under.country ?? place.country, m = moment; p.setting = setting?.draw(a, c, m, &p.frame)
        if m == nil { var d = Setting.Drawn(); there.tell(a, c, &d, &p.frame); d.lists += answers.lists() + finger.lists(); answers.dye(&d.told, c, hour, there.weather); p.guests = d }; guard cast.stone, let e = echo else { return }
        var stone = p.frame; stone.statue = four(c.color(e.lit, hour), 1); stone.statue2 = four(c.color(e.dim, hour), 0.88); p.setting?.other = stone
    }
    private mutating func things(_ p: inout Picture) {
        let eye = follow.eye, hung = moment == nil && cast.hangs ? cloth : nil
        p.items = place.solid + props(&p.frame) + carried(eye, hung, &p) + place.after; p.plants = planting.look(eye, place.land); p.fresh = planting.taken(); p.tracks = tracks.taken()
    }
    private func light(_ f: inout Frame) {
        let eye = follow.eye, c = place.country, who = cast.focus
        f.hour = colors!.is; f.to_picture = Columns(eye.matrix); f.eye_time = four(eye.at, t); f.sun = four(c.sun(hour), 0)
        f.ahead = four(eye.back * -1, 0); f.across = four(eye.right * eye.half * eye.aspect, 0); f.upward = four(eye.up * eye.half, 0)
        f.air_clouds = F4(Float(moment?.air ?? c.air[0]), Float(c.air[1]), Float(c.air[2]), Float(c.cloudy))
        f.drift_world_fear = F4(Float(wind.moved.x * 1.3 + c.shade[0]), Float(wind.moved.z * 1.3 + c.shade[1]), Float(place.land.size), Float(moment?.fearing ?? cast.mood.fear))
        f.seen = moment.map { F4(SIMD4<Double>($0.seen)) } ?? F4(Float(who.x), Float(who.z), Float(cast.wide), 0.45)
        f.band_disc_pale_go = F4(Float(place.band), Float(place.disc), Float(place.pale), Float(t * 0.0014 + wind.moved.x * 0.0004 + hour * 0.47))
        f.center = F4(Float(place.sky.0), 0, Float(place.sky.1), 0); wind.tell(&f); if moment == nil { finger.tell(&f) }
        if moment == nil { let r = rings.map { F4($0) }; f.ring = (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) }
    }
    private mutating func shadows(_ p: inout Picture) {
        let who = cast.focus, gaze = walks ? follow.eye.at : cast.gaze ?? who, sun = place.country.sun(hour), half = moment?.shade.half ?? 9.6, look = moment.map { V3($0.shade.at) } ?? V3(gaze.x, place.land.y(gaze.x, gaze.z), gaze.z), own = moment?.own.half ?? cast.reach, whose = moment.map { V3($0.own.at) } ?? who
        if shadeAt == nil || length(look - shadeAt!) > half * 0.22 || length(sun - shadeSun) > 0.006 { shadeAt = look; shadeSun = sun; shade = Columns(Self.cast(look, sun, half, Self.shadeSize)); p.shade = true }
        if let r = place.setting?.far { // a second one, wide and coarse, for what lies further off than that
            if farAt == nil || length(look - farAt!) > r * 0.25 || length(sun - farSun) > 0.01 { farAt = look; farSun = sun; far = Columns(Self.cast(look, sun, r, Self.farSize, deep: r * 4)); p.shade = true }
            p.frame.to_far = far; p.frame.far_shade = F4(1 / Float(Self.farSize), Float(r), 1, 0)
        }
        p.frame.to_shade = shade; p.frame.to_own = Columns(Self.cast(whose, sun, own, Self.ownSize))
        p.frame.shade_own = F4(1 / Float(Self.shadeSize), Float(half), 1 / Float(Self.ownSize), Float(own))
    }
    private static let sheet = Mesh.sheet(Cloth.n).vertices
    /// What the air carries, and the blanket in it.
    private func carried(_ eye: Eye, _ cloth: Cloth?, _ p: inout Picture) -> [Item] {
        var items: [Item] = []
        if !cast.cloth.isEmpty { p.cloth = zip(Self.sheet, cast.cloth).map { v, c in var v = v; v.p = V3(Double(c.x), Double(c.y), Double(c.z)); v.n = V3(Double(c.nx), Double(c.ny), Double(c.nz)); return v } } else if let cloth { p.cloth = cloth.corners }
        if !p.cloth.isEmpty { items.append(Item(.cloth, place.props["Cloth"], shadow: .living)) }
        if let air { p.birds = air.drawnBirds(hour); p.seeds = air.drawnSeeds(eye.at); if !p.birds.isEmpty { items.append(Item(.birds, place.props["Bird"])) }; items.append(Item(.seeds, place.props["Seed"])) }
        return items
    }
    /// Those in the cast, as the shaders want them, and the list of what to draw for them.
    private func props(_ f: inout Frame) -> [Item] {
        var at = [F4](repeating: .zero, count: Cast.most), turn = [F4](repeating: [0, 0, 0, 1], count: Cast.most), items: [Item] = []
        let bird = air?.sat.map { Cast.Prop(kind: "Sitting", at: $0, turn: air!.looks(cast.heading), size: 1) }
        let all = Array(cast.props.prefix(Cast.most - 1) + (bird.map { [$0] } ?? [])); var free = all.count
        for (i, p) in all.enumerated() {
            guard let mesh = place.props[p.kind] else { continue }
            at[i] = four(p.at, p.size); turn[i] = F4(p.turn.v); var casts = i
            // What is high above the ground throws its shadow right below itself, and not somewhere with the sun: else nobody sees how high it is.
            if p.kind != "Sitting", free < Cast.most { let y = max(place.land.y(p.at.x, p.at.z), water(p.at.x, p.at.z) ?? -.infinity); if p.at.y - y > p.size * 1.7 { casts = free; free += 1; at[casts] = four(V3(p.at.x, y + p.size * 1.05, p.at.z), p.size * 1.1); turn[casts] = turn[i] } }
            items.append(Item(p.kind == "ThingKind_Ball" ? .ball : .prop, mesh, shadow: .living, slot: i, casts: casts))
        }
        f.prop = (at[0], at[1], at[2], at[3], at[4], at[5]); f.prop_turn = (turn[0], turn[1], turn[2], turn[3], turn[4], turn[5])
        return items
    }
    private func four(_ v: V3, _ w: Double) -> F4 { F4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }

    /// Into a shadow map that reaches `half` round a place. Moved by whole texels only, or edges would crawl.
    static func cast(_ at: V3, _ sun: V3, _ half: Double, _ size: Int, deep: Double = 60) -> Matrix {
        let near = 0.5, s = half * 2 / Double(size); var e = Eye()
        e.look(from: at + sun * (deep / 2), to: at, above: abs(sun.y) > 0.98 ? V3(0, 0, 1) : V3(0, 1, 0))
        let a = dot(e.at, e.right), b = dot(e.at, e.up)
        func whole(_ x: Double) -> Double { ((x / s) + 0.5).rounded(.down) * s }
        let eye = e.at + e.right * (whole(a) - a) + e.up * (whole(b) - b)
        return Matrix([1 / half, 0, 0, 0], [0, 1 / half, 0, 0], [0, 0, -1 / (deep - near), 0], [0, 0, -near / (deep - near), 1]) * .view(eye: eye, right: e.right, up: e.up, back: e.back)
    }
}

extension Follow {
    /// Exactly there.
    mutating func show(_ m: Moment) {
        var e = Eye(); e.at = V3(m.eye); e.right = V3(m.right); e.up = V3(m.up); e.back = V3(m.back); e.fov = m.fov; e.aspect = m.aspect; put(e)
    }
}
