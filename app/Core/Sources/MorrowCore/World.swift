// What happens: wind, a ball that walks the paths, warmth in the heath, the camera. Each step ends in a `Picture`, and nothing here knows who
// draws it. Or a `Moment`: one picture with fixed seed, hour and second, as the web version takes it (wild/tools/golden.mjs there).
import Foundation

/// Where camera, lights and whoever pushes the grass were in the web version, at one moment. What follows from time alone isn't in it: wind,
/// clouds, colors and sun are worked out here, and have to come to the same.
public struct Moment: Codable, Sendable {
    struct Map: Codable, Sendable { let at: [Double], half: Double }
    public let name, country: String
    /// aspect: the breadth of the picture over its height.
    public let hour, seconds, aspect: Double
    let eye, right, up, back: [Double], fov, air: Double, seen: [Double], fearing: Double, push: [[Double]], ball, turn: [Double], radius: Double
    let shade, own: Map, lamps, lampColors: [[Double]], pressed: [Int], warm: [Double], waves: [[Double]], calm: [Double]
    /// What chance had brought about by then, in countries with a setting of their own.
    let here: [String: [[Double]]]?
    public static let all: [Moment] = Country.read("moments")
}

/// Who and what is there, and how it is looked at. `World` draws it, and moves grass and camera by it. It never asks who that is.
public struct Cast: Sendable {
    public init() {}
    /// How the camera looks. near: how far off it is. rise: how much higher than whom it looks at. side: from where, a heading. aside: how far the
    /// eye has moved to its right, so that nobody is cut off.
    struct Lens: Sendable { var near = 7.4, pitch = 0.07, slack = 0.52, lead = 0.38, rise = 0.8, side = 0.0, aside = 0.0 }
    /// Somebody, between two of their poses. lid: how open the eyes are. hop: how high off the ground.
    struct Body: Sendable { var at = V3.zero, heading = 0.0, from = 0, to = 0, blend = 0.0, lid = 1.0, hop = 0.0 }
    struct Prop: Sendable { var kind: String, at: V3, turn = Turn(), size: Double }
    /// The middle of whom we look at, how wide they are for the grass before them, and how far the small shadow map reaches.
    var focus = V3.zero, speed = 0.0, heading = 0.0, wide = 0.48, reach = 1.1
    var lens = Lens(), body: Body?, props: [Prop] = []
    /// What moves plants aside, and what presses them down: x, z, how wide.
    var push: [SIMD4<Double>] = [], press: [(Double, Double, Double)] = []
    /// How they feel, how tall they are, and where on their back a bird would sit.
    var mood = Mood(), tall = 1.0, back = V3.zero
    /// The blanket hangs on the tree, and nobody has it.
    var hangs = false
    /// What they do, by its name in the ontology, and how afraid they are, 0 to 1: a country may answer to that.
    var doing: String?, afraid = 0.0
    /// An egg that is held or opens, or a goodbye (Beginning.swift).
    var cradle: Cradle?
    /// At most so many props are drawn.
    static let most = 6
}

/// A country at a moment: its light, its wind, its grass, and the camera.
public struct World: Sendable {
    public static let shadeSize = 1536, ownSize = 768, farSize = 1024
    public let place: Place
    /// 0 day, .5 dusk, 1 night. Goes there slowly.
    public var wantedHour: Double
    private(set) var hour: Double, t = 0.0, wind: Wind, follow = Follow()
    private var setting: Setting?
    private var tracks: Tracks, planting: Planting, moment: Moment?, first = true, cast = Cast(), chance = Chance(7)
    private var colors: (hour: Double, is: Hour)?, shadeAt: V3?, shadeSun = V3.zero, shade = Columns(), farAt: V3?, farSun = V3.zero, far = Columns()
    /// Rings on the water, and who they come from next. Seeds and birds, and the blanket while it hangs there.
    private(set) var rings = [SIMD4<Double>](repeating: [0, 0, 9, 0], count: 10), nextRing = 0, air: Air?
    var cloth: Cloth?
    /// The heath's warmth: how warm each stone is, which one is hot, and waves that run there: x, z, how far they have come, how strong.
    private var warm = [0.8, 0, 0, 0, 0], hot = 0, due: (to: Int, left: Double)?, waves = [SIMD4<Double>(0, 0, 99, 0), SIMD4<Double>(0, 0, 99, 0)], nextWave = 0

    public init(_ place: Place, hour: Double = 0) {
        self.place = place; self.hour = hour; wantedHour = hour
        wind = Wind(place.country.wind); tracks = place.tracks; planting = place.planting
        if place.crust == nil, place.setting == nil { air = Air() }; cloth = place.line.map { Cloth(from: $0.0, to: $0.1) }
        setting = place.setting; follow.over *= setting?.over ?? 1
    }
    /// Stands still at that moment.
    public init(_ place: Place, _ m: Moment) {
        self.init(place, hour: m.hour); moment = m; air = nil; cloth = nil; planting.near = 0 // the web version has no closer blades
        for _ in 0...Int((m.seconds * 60).rounded()) { wind.step(1 / 60); t += 1 / 60 }
        for i in stride(from: 0, to: m.pressed.count, by: 2) { tracks.set(m.pressed[i], UInt8(m.pressed[i + 1])) }
        wind.push = m.push.map { SIMD4($0) }; cast.props = [.init(kind: "Ball", at: V3(m.ball), turn: Turn(SIMD4(m.turn)), size: m.radius)]; follow.show(m)
        setting?.scenery.stand(m.here ?? [:])
    }

    /// A finger turns the camera, in points. Two bring it nearer.
    public mutating func drag(_ dx: Double, _ dy: Double) { follow.drag(dx, dy) }
    public mutating func nearer(_ k: Double) { follow.nearer(k) }
    /// The camera doesn't drift by itself, for whoever gets dizzy.
    public var calm = false
    /// The shadow map has been used for another picture, and has to be drawn again.
    public mutating func shadeIsGone() { shadeAt = nil; farAt = nil }
    /// The camera goes there at once, and doesn't follow.
    mutating func again() { first = true }
    /// Something has touched the water there. Nothing happens where there is none.
    mutating func ring(_ x: Double, _ z: Double, _ strength: Double) {
        guard let w = place.water, place.land.y(x, z) < w else { return }; rings[nextRing % 10] = [x, z, 0, strength]; nextRing += 1
    }
    /// The eye stays where it has been put.
    private var fixed = false
    /// It is that hour at once.
    mutating func at(_ h: Double) { hour = h; wantedHour = h }
    public var eye: Eye { follow.eye }
    /// For a picture of another breadth.
    mutating func fit(_ aspect: Double) { follow.fit(aspect) }

    public mutating func step(_ dt: Double, _ c: Cast) {
        cast = c; t += dt; hour += clamp(wantedHour - hour, -dt / 3, dt / 3); wind.hush = c.cradle?.held ?? 0; wind.step(dt)
        for p in c.press { tracks.press(p.0, p.1, p.2, 0.8) }
        if let w = setting?.scenery.washes(place.land) { tracks.fade(dt, w) }
        tracks.step(dt); wind.push = c.push
        if place.crust != nil { glow(dt) }
        for i in rings.indices { rings[i].z += dt }
        air?.step(dt, place.land, wind, round: c.focus, size: c.tall, back: c.back, mood: c.mood, hour: hour)
        // Only while somebody can see it: nobody knows how a cloth hangs that nobody looks at.
        if c.hangs, let l = place.line { let q = follow.seen((l.0 + l.1) / 2), w = wind.at(l.0.x, l.0.z); if q.far > 0, q.x > -0.3, q.x < 1.3 { cloth?.step(dt, wind: (w.x * 9, w.z * 9 + 0.6 * sin(t * 1.7))) } }
        follow.look(c.lens, drift: calm ? 0 : 0.14); follow.pitch += setting?.tilt ?? 0
        follow.step(dt, .init(at: c.focus, speed: c.speed, heading: c.heading), place.land, near: c.lens.near, side: c.lens.side, instant: first); first = false; follow.move(c.lens.aside)
        let a = around(dt); setting?.scenery.step(a)
    }
    private func around(_ dt: Double = 0) -> Around {
        var a = Around(wind: wind, land: place.land); a.size = cast.tall; a.feet = cast.push; a.back = cast.back; a.glad = cast.mood.glad; a.low = cast.mood.low; a.dt = dt; a.t = t; a.hour = hour; a.eye = follow.eye; a.at = cast.focus; a.speed = cast.speed; a.heading = cast.heading; a.doing = cast.doing; a.fear = cast.afraid; a.ball = cast.props.first { $0.kind == "Ball" }?.at; a.cradle = cast.cradle; return a
    }
    /// The shell has broken there, and the country says its own word by itself.
    mutating func born(at p: V3) { guard setting != nil else { happen(at: p); return }; let a = around(); setting!.scenery.born(at: p, a) }
    /// How high the water stands at a place, if there is some in this country.
    public func water(_ x: Double, _ z: Double) -> Double? { setting?.scenery.water(x, z) ?? place.water }
    /// Out of the way of stones, trees and water.
    func free(_ x: Double, _ z: Double, _ r: Double) -> (x: Double, z: Double) {
        var x = x, z = z
        for b in place.blocks { let dx = x - b.x, dz = z - b.y, d = (dx * dx + dz * dz).squareRoot(), q = b.z + r; if d < q, d > 0 { x = b.x + dx / d * q; z = b.y + dz / d * q } }
        return (x, z)
    }
    /// What life says of this country: a signal of the ontology, and how much of it there is, 0 to 1.
    public mutating func hear(_ signal: String, _ level: Double) { setting?.scenery.hear(signal, level) }
    /// What goes on there, for tests.
    var theScenery: (any Scenery)? { setting?.scenery }
    /// Where one of the ontology's places is now.
    func spot(_ place: String) -> Place.Corner? { setting?.scenery.spot(place) ?? self.place.spots[place] }
    /// What happens only there, round a place: a gust over the grass, or a wave of warmth through the cracks. way: 1 to the right, -1 to the left.
    public mutating func happen(at p: V3, way: Double? = nil) {
        if setting != nil { let a = around(); setting!.scenery.happen(at: p, way: way, a); return }
        if place.crust == nil {
            let side = follow.yawNow, a = way.map { $0 > 0 ? -side + 0.15 : .pi - side - 0.15 } ?? wind.kind.angle + chance.next(-0.7, 0.7), c = (cos(a), sin(a))
            wind.gust(x: p.x - c.0 * 5, z: p.z - c.1 * 5, dx: c.0, dz: c.1, power: 1.2)
        } else {
            let to = (hot + 1 + Int(chance.next() * 4)) % 5, s = Place.stones[to], dx = s.x - p.x, dz = s.y - p.z
            waves[nextWave % 2] = SIMD4(p.x, p.z, 0, 1.25); nextWave += 1
            due = (to, (dx * dx + dz * dz).squareRoot() / 3.2 + 0.25)
        }
    }
    private mutating func glow(_ dt: Double) {
        for i in 0..<2 { waves[i].z += dt * 3.2; waves[i].w *= exp(-dt * 0.24) }
        if let d = due { due = d.left < dt ? nil : (d.to, d.left - dt); if due == nil { hot = d.to } }
        for i in 0..<5 { warm[i] += ((i == hot ? 1 : 0) - warm[i]) * (1 - exp(-dt * (i == hot ? 1.6 : 0.5))) }
    }

    /// What is to be drawn now, for a picture of this breadth over its height.
    public mutating func picture(_ aspect: Double) -> Picture {
        if moment == nil, !fixed { follow.fit(aspect) }
        if colors?.hour != hour { colors = (hour, place.country.at(hour)) }
        let eye = follow.eye, c = place.country, sun = c.sun(hour); var p = Picture(), f = Frame()
        let hung = moment == nil && cast.hangs ? cloth : nil
        let who = cast.focus; p.items = place.solid + props(&f) + carried(eye, hung, &p) + place.after; p.plants = planting.look(eye, place.land); p.fresh = planting.taken(); p.tracks = tracks.taken()
        f.hour = colors!.is; f.to_picture = Columns(eye.matrix); f.eye_time = four(eye.at, t); f.sun = four(sun, 0)
        f.ahead = four(eye.back * -1, 0); f.across = four(eye.right * eye.half * eye.aspect, 0); f.upward = four(eye.up * eye.half, 0)
        f.air_clouds = F4(Float(moment?.air ?? c.air[0]), Float(c.air[1]), Float(c.air[2]), Float(c.cloudy))
        f.drift_world_fear = F4(Float(wind.moved.x * 1.3 + c.shade[0]), Float(wind.moved.z * 1.3 + c.shade[1]), Float(place.land.size), Float(moment?.fearing ?? cast.mood.fear))
        f.seen = moment.map { F4(SIMD4<Double>($0.seen)) } ?? F4(Float(who.x), Float(who.z), Float(cast.wide), 0.45)
        f.band_disc_pale_go = F4(Float(place.band), Float(place.disc), Float(place.pale), Float(t * 0.0014 + wind.moved.x * 0.0004 + hour * 0.47))
        f.center = F4(Float(place.sky.0), 0, Float(place.sky.1), 0); wind.tell(&f)

        let half = moment?.shade.half ?? 9.6, look = moment.map { V3($0.shade.at) } ?? V3(who.x, place.land.y(who.x, who.z), who.z), own = moment?.own.half ?? cast.reach, whose = moment.map { V3($0.own.at) } ?? who
        if shadeAt == nil || length(look - shadeAt!) > half * 0.22 || length(sun - shadeSun) > 0.006 { shadeAt = look; shadeSun = sun; shade = Columns(Self.cast(look, sun, half, Self.shadeSize)); p.shade = true }
        if let r = place.setting?.far { // a second one, wide and coarse, for what lies further off than that
            if farAt == nil || length(look - farAt!) > r * 0.25 || length(sun - farSun) > 0.01 { farAt = look; farSun = sun; far = Columns(Self.cast(look, sun, r, Self.farSize, deep: r * 4)); p.shade = true }
            f.to_far = far; f.far_shade = F4(1 / Float(Self.farSize), Float(r), 1, 0)
        }
        f.to_shade = shade; f.to_own = Columns(Self.cast(whose, sun, own, Self.ownSize))
        f.shade_own = F4(1 / Float(Self.shadeSize), Float(half), 1 / Float(Self.ownSize), Float(own))
        if place.crust != nil { glows(&f) }
        if moment == nil { let r = rings.map { F4($0) }; f.ring = (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) }
        let a = around(); p.setting = setting?.draw(a, c, moment, &f)
        p.frame = f; return p
    }
    /// What the air carries, and the blanket in it.
    private func carried(_ eye: Eye, _ cloth: Cloth?, _ p: inout Picture) -> [Item] {
        var items: [Item] = []
        if let cloth { p.cloth = cloth.corners; items.append(Item(.cloth, place.props["Cloth"])) }
        if let air { p.birds = air.drawnBirds(hour); p.seeds = air.drawnSeeds(eye.at); if !p.birds.isEmpty { items.append(Item(.birds, place.props["Bird"])) }; items.append(Item(.seeds, place.props["Seed"])) }
        return items
    }
    /// Something by itself, lit by day, with nothing round it: for the hand and for portraits. middle and high: what of it is in the picture.
    func cutout(_ c: Cast, middle: V3, high: Double, yaw: Double, pitch: Double, aspect: Double) -> Picture {
        var w = self; w.hour = 0; w.wantedHour = 0; w.colors = nil; w.cast = c; w.cast.focus = middle; w.cast.reach = high; w.air = nil; w.cloth = nil; w.shadeAt = nil; w.farAt = nil; w.fixed = true
        var e = Eye(); let a = yaw + w.place.side, d = high / 2 / tan(8 * .pi / 180); e.look(from: middle + V3(sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch)) * d, to: middle); e.fov = 16; e.aspect = aspect; w.follow.put(e)
        var p = w.picture(aspect); p.items.removeAll { $0.shadow != .living }; p.plants = []; p.fresh = []; p.tracks = nil; p.shade = true; p.frame.air_clouds.x = 9999; p.frame.air_clouds.w = 0; return p
    }
    /// Those in the cast, as the shaders want them, and the list of what to draw for them.
    private func props(_ f: inout Frame) -> [Item] {
        var at = [F4](repeating: .zero, count: Cast.most), turn = [F4](repeating: [0, 0, 0, 1], count: Cast.most), items: [Item] = []
        let bird = air?.sat.map { Cast.Prop(kind: "Sitting", at: $0, turn: air!.looks(cast.heading), size: 1) }
        for (i, p) in (cast.props.prefix(Cast.most - 1) + (bird.map { [$0] } ?? [])).enumerated() {
            guard let mesh = place.props[p.kind] else { continue }
            at[i] = four(p.at, p.size); turn[i] = F4(p.turn.v); items.append(Item(p.kind == "Ball" ? .ball : .prop, mesh, shadow: .living, slot: i))
        }
        f.prop = (at[0], at[1], at[2], at[3], at[4], at[5]); f.prop_turn = (turn[0], turn[1], turn[2], turn[3], turn[4], turn[5])
        if let b = cast.body {
            f.body = four(b.at + V3(0, b.hop, 0), b.heading); f.body_pose = F4(Float(b.from), Float(b.to), Float(b.blend), Float(b.lid)); items.append(Item(.body, shadow: .living))
        }
        return items
    }
    private func four(_ v: V3, _ w: Double) -> F4 { F4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }

    /// What glows lights whoever stands by it: the warm stone, and the nearest cracks.
    private func glows(_ f: inout Frame) {
        var lamps = [F4](repeating: [0, -99, 0, 0], count: 6), tint = [F4](repeating: .zero, count: 6), stones = [F4](repeating: .zero, count: 5), w = [F4](repeating: [0, 0, 99, 0], count: 2)
        if let m = moment {
            for i in 0..<6 { lamps[i] = F4(SIMD4<Double>(m.lamps[i])); tint[i] = four(V3(m.lampColors[i]), 0) }
            for i in 0..<5 { stones[i] = four(Place.stones[i], m.warm[i]) }
            for i in 0..<2 { w[i] = F4(SIMD4<Double>(m.waves[i])) }
            f.calm = F4(SIMD4<Double>(m.calm))
        } else {
            let q = 0.25 + 0.75 * hour, glow = smooth(0.25, 0.8, hour), s = Place.stones[hot], near = place.crust!.near(cast.focus.x, cast.focus.z)
            for i in 0..<5 { stones[i] = four(Place.stones[i], warm[i] * (i == hot ? q : 1) * (0.9 + 0.1 * sin(t * 0.9))); tint[i] = f.hour.ember }
            lamps[0] = four(V3(s.x, place.land.y(s.x, s.y) - 0.5, s.y), glow * warm[hot] * s.z * 1.7)
            for (i, c) in near.prefix(4).enumerated() { lamps[i + 1] = four(V3(c.x, place.land.y(c.x, c.y) - 0.3, c.y), glow * 0.85 * (1 - smooth(1.1, 2.38, c.z))) }
            for i in 0..<2 { w[i] = F4(waves[i]); if waves[i].z > 26 { w[i].w = 0 } }
            f.calm = F4(Float(cast.focus.x), Float(cast.focus.z), 1.1, 0)
        }
        f.lamp = (lamps[0], lamps[1], lamps[2], lamps[3], lamps[4], lamps[5]); f.lamp_color = (tint[0], tint[1], tint[2], tint[3], tint[4], tint[5])
        f.warm = (stones[0], stones[1], stones[2], stones[3], stones[4]); f.wave = (w[0], w[1])
    }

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
