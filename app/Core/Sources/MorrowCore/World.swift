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
    public static let all: [Moment] = Country.read("moments")
}

public struct World: Sendable {
    public static let shadeSize = 1536, ownSize = 768
    public let place: Place
    /// 0 day, .5 dusk, 1 night. Goes there slowly.
    public var wantedHour: Double
    private var hour: Double, t = 0.0, wind: Wind, tracks: Tracks, planting: Planting, follow = Follow(), moment: Moment?, first = true
    private var colors: (hour: Double, is: Hour)?, shadeAt: V3?, shadeSun = V3.zero, shade = Columns()
    private let path: Path
    private var ball = V3.zero, turn = Turn(), speed = 0.0, heading = 0.0, next = 6.0, chance = Chance(7)
    static let radius = 0.34
    /// The heath's warmth: how warm each stone is, which one is hot, and waves that run there: x, z, how far they have come, how strong.
    private var warm = [0.8, 0, 0, 0, 0], hot = 0, due: (to: Int, left: Double)?, waves = [SIMD4<Double>(0, 0, 99, 0), SIMD4<Double>(0, 0, 99, 0)], nextWave = 0

    /// Lives on by itself.
    public init(_ place: Place, hour: Double = 0) {
        self.place = place; self.hour = hour; wantedHour = hour
        wind = Wind(place.country.wind); tracks = place.tracks; planting = place.planting; path = Path(place.walk)
        ball = stand(path.at(0))
    }
    /// Stands still at that moment.
    public init(_ place: Place, _ m: Moment) {
        self.init(place, hour: m.hour); moment = m; planting.near = 0 // the web version has no closer blades
        for _ in 0...Int((m.seconds * 60).rounded()) { wind.step(1 / 60); t += 1 / 60 }
        for i in stride(from: 0, to: m.pressed.count, by: 2) { tracks.set(m.pressed[i], UInt8(m.pressed[i + 1])) }
        wind.push = m.push.map { SIMD4($0) }; ball = V3(m.ball); turn = Turn(SIMD4(m.turn)); follow.show(m)
    }

    /// A finger turns the camera, in points.
    public mutating func drag(_ dx: Double, _ dy: Double) { follow.drag(dx, dy) }

    public mutating func step(_ dt: Double) {
        t += dt; hour += clamp(wantedHour - hour, -dt / 3, dt / 3); wind.step(dt)
        // There and back along the path, slowly at both ends.
        let T = path.length / 0.62, was = ball, p = path.at(path.length / 2 * (1 - cos(.pi * t / T)))
        ball = stand(p)
        let v = (ball - was) / dt, flat = (v.x * v.x + v.z * v.z).squareRoot(); speed = flat
        if flat > 0.02, !first { heading = atan2(v.x, v.z); turn = Turn(axis: V3(v.z / flat, 0, -v.x / flat), angle: flat * dt / Self.radius) * turn }
        tracks.press(ball.x, ball.z, 0.42, 0.8); tracks.step(dt)
        // As much as a creature on four feet pushes aside.
        let feet = [(-0.16, 0.24), (0.16, 0.24), (-0.16, -0.24), (0.16, -0.24)].map { s, l in
            let x = ball.x + cos(heading) * s + sin(heading) * l, z = ball.z - sin(heading) * s + cos(heading) * l
            return SIMD4(x, place.land.y(x, z) + 0.1, z, 0.12)
        }
        wind.push = [SIMD4(ball.x, ball.y - 0.1, ball.z, Self.radius * 1.5)] + feet
        next -= dt; if next < 0 { next = 9; happen() }
        if place.crust != nil { glow(dt) }
        follow.step(dt, .init(at: ball + V3(0, 0.15, 0), speed: speed, heading: heading), place.land, near: 5.2, side: place.side, instant: first); first = false
    }
    private func stand(_ p: (x: Double, z: Double)) -> V3 {
        var x = p.x, z = p.z
        for b in place.blocks { let dx = x - b.x, dz = z - b.y, d = (dx * dx + dz * dz).squareRoot(), r = b.z + Self.radius; if d < r, d > 0 { x = b.x + dx / d * r; z = b.y + dz / d * r } }
        return V3(x, place.land.y(x, z) + Self.radius, z)
    }
    /// What happens only there: a gust over the grass, or a wave of warmth through the cracks.
    public mutating func happen() {
        if place.crust == nil {
            let a = wind.kind.angle + chance.next(-0.7, 0.7), c = (cos(a), sin(a))
            wind.gust(x: ball.x - c.0 * 5, z: ball.z - c.1 * 5, dx: c.0, dz: c.1, power: 1.2)
        } else {
            let to = (hot + 1 + Int(chance.next() * 4)) % 5, s = Place.stones[to], dx = s.x - ball.x, dz = s.y - ball.z
            waves[nextWave % 2] = SIMD4(ball.x, ball.z, 0, 1.25); nextWave += 1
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
        if moment == nil { follow.fit(aspect) }
        if colors?.hour != hour { colors = (hour, place.country.at(hour)) }
        let eye = follow.eye, c = place.country, sun = c.sun(hour); var p = Picture(), f = Frame()
        p.items = place.items; p.plants = planting.look(eye, place.land); p.fresh = planting.taken(); p.tracks = tracks.taken()
        f.hour = colors!.is; f.to_picture = Columns(eye.matrix); f.eye_time = four(eye.at, t); f.sun = four(sun, 0)
        f.ahead = four(eye.back * -1, 0); f.across = four(eye.right * eye.half * eye.aspect, 0); f.upward = four(eye.up * eye.half, 0)
        f.air_clouds = F4(Float(moment?.air ?? c.air[0]), Float(c.air[1]), Float(c.air[2]), Float(c.cloudy))
        f.drift_world_fear = F4(Float(wind.moved.x * 1.3 + c.shade[0]), Float(wind.moved.z * 1.3 + c.shade[1]), Float(place.land.size), Float(moment?.fearing ?? 0))
        f.seen = moment.map { F4(SIMD4<Double>($0.seen)) } ?? F4(Float(ball.x), Float(ball.z), Float(Self.radius * 1.2 + 0.2), 0.45)
        f.band_disc_pale_go = F4(Float(place.band), Float(place.disc), Float(place.pale), Float(t * 0.0014 + wind.moved.x * 0.0004 + hour * 0.47))
        f.center = F4(Float(place.sky.0), 0, Float(place.sky.1), 0); wind.tell(&f)
        f.ball = four(ball, moment?.radius ?? Self.radius); f.ball_turn = F4(turn.v)

        let half = moment?.shade.half ?? 9.6, look = moment.map { V3($0.shade.at) } ?? V3(ball.x, place.land.y(ball.x, ball.z), ball.z), own = moment?.own.half ?? 1.1, who = moment.map { V3($0.own.at) } ?? ball
        if shadeAt == nil || length(look - shadeAt!) > half * 0.22 || length(sun - shadeSun) > 0.006 { shadeAt = look; shadeSun = sun; shade = Columns(Self.cast(look, sun, half, Self.shadeSize)); p.shade = true }
        f.to_shade = shade; f.to_own = Columns(Self.cast(who, sun, own, Self.ownSize))
        f.shade_own = F4(1 / Float(Self.shadeSize), Float(half), 1 / Float(Self.ownSize), Float(own))
        if place.crust != nil { glows(&f) }
        p.frame = f; return p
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
            let q = 0.25 + 0.75 * hour, glow = smooth(0.25, 0.8, hour), s = Place.stones[hot], near = place.crust!.near(ball.x, ball.z)
            for i in 0..<5 { stones[i] = four(Place.stones[i], warm[i] * (i == hot ? q : 1) * (0.9 + 0.1 * sin(t * 0.9))); tint[i] = f.hour.ember }
            lamps[0] = four(V3(s.x, place.land.y(s.x, s.y) - 0.5, s.y), glow * warm[hot] * s.z * 1.7)
            for (i, c) in near.prefix(4).enumerated() { lamps[i + 1] = four(V3(c.x, place.land.y(c.x, c.y) - 0.3, c.y), glow * 0.85 * (1 - smooth(1.1, 2.38, c.z))) }
            for i in 0..<2 { w[i] = F4(waves[i]); if waves[i].z > 26 { w[i].w = 0 } }
            f.calm = F4(Float(ball.x), Float(ball.z), 1.1, 0)
        }
        f.lamp = (lamps[0], lamps[1], lamps[2], lamps[3], lamps[4], lamps[5]); f.lamp_color = (tint[0], tint[1], tint[2], tint[3], tint[4], tint[5])
        f.warm = (stones[0], stones[1], stones[2], stones[3], stones[4]); f.wave = (w[0], w[1])
    }

    /// Into a shadow map that reaches `half` round a place. Moved by whole texels only, or edges would crawl.
    static func cast(_ at: V3, _ sun: V3, _ half: Double, _ size: Int) -> Matrix {
        let deep = 60.0, near = 0.5, s = half * 2 / Double(size); var e = Eye()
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

/// A line from point to point, walked by its length, with round corners.
struct Path: Sendable {
    let points: [(Double, Double)], ends: [Double]
    var length: Double { ends.last ?? 0 }
    init(_ p: [(Double, Double)]) {
        points = p; var s = [0.0]
        for (a, b) in zip(p, p.dropFirst()) { s.append(s.last! + ((b.0 - a.0) * (b.0 - a.0) + (b.1 - a.1) * (b.1 - a.1)).squareRoot()) }
        ends = s
    }
    private func sharp(_ s: Double) -> (Double, Double) {
        let s = clamp(s, 0, length), i = max(1, ends.firstIndex { $0 >= s } ?? points.count - 1), k = (s - ends[i - 1]) / (ends[i] - ends[i - 1]), a = points[i - 1], b = points[i]
        return (mix(a.0, b.0, k), mix(a.1, b.1, k))
    }
    func at(_ s: Double) -> (x: Double, z: Double) {
        var x = 0.0, z = 0.0
        for i in -4...4 { let p = sharp(s + Double(i) * 0.15); x += p.0 / 9; z += p.1 / 9 }
        return (x, z)
    }
}
