// An eye, and somebody patient who holds it: base/follow.js of the web version, as far as one ball needs it.
import Foundation

public struct Eye: Sendable {
    public var at = V3.zero, right = V3(1, 0, 0), up = V3(0, 1, 0), back = V3(0, 0, 1)
    /// Degrees from the bottom of the picture to its top, and its breadth over its height.
    public var fov = 46.0, aspect = 0.46
    static let near = 0.12, far = 900.0, lens = 46.0, tall = 0.462

    public init() {}
    mutating func look(from: V3, to: V3, above: V3 = V3(0, 1, 0)) {
        at = from; back = normalize(from - to); right = normalize(cross(above, back)); up = cross(back, right)
    }
    /// The lens is chosen for a tall phone; a wider picture sees more at the sides, a narrower one never less.
    mutating func fit(_ a: Double) {
        let half = tan(Self.lens * .pi / 360)
        aspect = a; fov = atan(a < Self.tall ? half * Self.tall / a : half) * 360 / .pi
    }
    public var half: Double { tan(fov * .pi / 360) }
    /// From the world to the picture, with Metal's depth from 0 to 1.
    public var matrix: Matrix {
        let f = 1 / half, n = Self.near, r = Self.far
        return Matrix([f / aspect, 0, 0, 0], [0, f, 0, 0], [0, 0, r / (n - r), -1], [0, 0, n * r / (n - r), 0]) * .view(eye: at, right: right, up: up, back: back)
    }
    /// Six planes: a box is in the picture unless it is wholly behind one of them.
    struct Sides {
        let planes: [SIMD4<Double>]
        init(_ m: Matrix) {
            func row(_ i: Int) -> SIMD4<Double> { [m.a[i], m.b[i], m.c[i], m.d[i]] }
            planes = [row(3) + row(0), row(3) - row(0), row(3) + row(1), row(3) - row(1), row(2), row(3) - row(2)]
        }
        func see(_ low: V3, _ high: V3) -> Bool {
            planes.allSatisfy { p in p.x * (p.x > 0 ? high.x : low.x) + p.y * (p.y > 0 ? high.y : low.y) + p.z * (p.z > 0 ? high.z : low.z) + p.w >= 0 }
        }
    }
}

/// Lets somebody walk within the picture, goes after them late and softly, comes nearer when they rest, and can be turned by a finger.
///
/// How it goes round them is a law, and it holds whatever anybody asks for (`CameraTests`):
/// - Where a finger has turned it, it stays, until they have gone somewhere else. Nothing is ever turned back.
/// - By itself it goes round one way, the short one, never quicker than `quickest`, and comes to rest there. Then it rests for a while (`seldom`), whatever
///   there is to be seen better from somewhere else, and for a little (`least`) it doesn't set out at all.
/// - Somebody who is held isn't circled: as long as that goes on it stands still.
/// - It never jumps. Whether they lie or stand, and what a hand is about to do, changes how it looks at them little by little, and it goes after nobody quicker
///   than `walks`.
struct Follow: Sendable {
    struct Who { var at: V3, speed: Double, heading: Double }
    /// slack: how far one may go before anybody moves. rise: how much higher than that the eye looks. over: how high what grows there hides things.
    var pitch = 0.07, slack = 0.35, lead = 0.25, rise = 0.55, low = -0.12, high = 0.8, hold = 6.0, drift = 0.14, clear = 0.7, over = 0.8, sky = 0.23
    private(set) var eye = Eye(), yawNow = 0.0
    private var at = V3.zero, goal = V3.zero, sx = Spring(0, hz: 0.34, damp: 1), sy = Spring(0, hz: 0.34, damp: 1), sz = Spring(0, hz: 0.34, damp: 1), d = Spring(6, hz: 0.16, damp: 1)
    private var zoom = 1.0, zoomTo = 1.0, tipped = 0.0, idle = 99.0, going = false, t = 0.0, lift: Double?

    /// Radians a second, seconds between two turns, radians that aren't worth one, and meters after which what a finger has chosen is over.
    static let quickest = 0.19, seldom = 14.0, least = 0.35, elsewhere = 2.5
    /// Meters a second.
    static let walks = 2.6
    /// From where it looks, a heading, and how quickly that changes now. Where it is going to, if it goes round, and for how long it has rested since.
    private(set) var yaw = 0.0
    private var round = 0.0, to: Double?, rested = 0.0, chosen: V3?
    /// Whether it would set out now if there were a reason.
    private(set) var isFree = true

    mutating func fit(_ aspect: Double) { eye.fit(aspect) }
    mutating func put(_ e: Eye) { eye = e }
    mutating func move(_ x: Double) { eye.at += eye.right * x }
    mutating func nearer(_ k: Double) { zoomTo = clamp(zoomTo * k, 0.5, 1.5); idle = 0 }
    /// tilt: how much steeper than elsewhere one looks down in this country.
    mutating func look(_ l: Cast.Lens, drift: Double, tilt: Double, _ dt: Double, instant: Bool) {
        func to(_ x: Double, _ want: Double, _ most: Double) -> Double { instant ? want : x + clamp((want - x) * (1 - exp(-1.5 * dt)), -most * dt, most * dt) }
        pitch = to(pitch, l.pitch + tilt, 0.1); rise = to(rise, l.rise, 0.14 * d.x); sky = to(sky, l.sky, 0.14); near(l, drift, instant ? l.near : d.x)
    }
    private mutating func near(_ l: Cast.Lens, _ drift: Double, _ off: Double) { slack = l.slack; lead = l.lead; self.drift = drift; let k = min(1, off / 6.5); clear = 0.7 * k; over = 0.8 * pow(k, 1.6) } // near by, nothing much is in the way
    /// What lies a way down through the picture: 0..1 from its left and from its top.
    func ray(_ x: Double, _ y: Double) -> V3 { normalize(eye.back * -1 + eye.right * ((2 * x - 1) * eye.half * eye.aspect) + eye.up * ((1 - 2 * y) * eye.half)) }
    /// Where in the picture something is, and how far off.
    func seen(_ p: V3) -> (x: Double, y: Double, far: Double) {
        let v = p - eye.at, d = -dot(v, eye.back); guard d > 0.1 else { return (-9, -9, d) }
        return (dot(v, eye.right) / (d * eye.half * eye.aspect) / 2 + 0.5, 0.5 - dot(v, eye.up) / (d * eye.half) / 2, d)
    }
    mutating func drag(_ dx: Double, _ dy: Double) { yaw -= dx * 0.0062; round = 0; to = nil; chosen = goal; tipped = clamp(tipped + dy * 0.0036, low - pitch, high - pitch); idle = 0 }

    private mutating func turn(_ dt: Double, _ who: V3, _ side: Double, still: Bool, instant: Bool) {
        if instant { yaw = side; round = 0; to = nil; rested = 0; chosen = nil }
        if let c = chosen, hypot(who.x - c.x, who.z - c.z) > Self.elsewhere { chosen = nil }
        func short(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
        if still || chosen != nil { to = nil }; rested = to == nil ? rested + dt : 0; isFree = !still && chosen == nil && to == nil && rested > Self.seldom
        if isFree, abs(short(side - yaw)) > Self.least { to = yaw + short(side - yaw) }
        // It sets out softly and arrives softly.
        let want = to.map { clamp(($0 - yaw) * 0.7, -Self.quickest, Self.quickest) } ?? 0; round = toward(round, want, to == nil ? 4 : 1.4, dt); yaw += round * dt
        if let t = to, abs(t - yaw) < 0.02 { to = nil }
    }
    /// still: somebody is held, and nobody goes round them.
    mutating func step(_ dt: Double, _ who: Who, _ land: Land, near: Double, side: Double, still: Bool = false, instant: Bool) {
        t += dt; idle += dt
        let ox = who.at.x - goal.x, oz = who.at.z - goal.z
        if (ox * ox + oz * oz).squareRoot() > slack * (going ? 0.35 : 1) {
            going = true; let l = clamp(who.speed) * lead
            goal = V3(who.at.x + sin(who.heading) * l, who.at.y, who.at.z + cos(who.heading) * l)
        } else { going = false }
        goal.y = who.at.y
        if instant { goal = who.at; sx.set(goal.x); sy.set(goal.y); sz.set(goal.z); d.set(near) }; turn(dt, who.at, side, still: still, instant: instant)
        // Patient, but nobody is lost: the further it has fallen behind, the quicker it comes.
        let bx = who.at.x - at.x, bz = who.at.z - at.z, behind = (bx * bx + bz * bz).squareRoot()
        let hz = toward(sx.hz, mix(0.34, 1.15, clamp((behind - slack * 1.2) / (slack * 1.6 + 0.5))), 3, dt); sx.hz = hz; sy.hz = hz; sz.hz = hz
        let was = at; at = V3(sx.step(dt, goal.x), sy.step(dt, goal.y), sz.step(dt, goal.z)); let gone = length(at - was)
        if !instant, gone > Self.walks * dt { let k = Self.walks * dt / gone; at = was + (at - was) * k; sx.x = at.x; sy.x = at.y; sz.x = at.z; sx.v *= k; sy.v *= k; sz.v *= k }
        if idle > hold, chosen == nil { tipped = toward(tipped, 0, 0.15, dt) }; if idle > hold { zoomTo = toward(zoomTo, 1, 0.1, dt) }
        zoom = toward(zoom, zoomTo, 6, dt)
        yawNow = yaw + drift * wander(t * 0.05, 7)
        let p = clamp(pitch + tipped + drift * 0.25 * wander(t * 0.06, 8), low, high), size = d.step(dt, near) * zoom, y = at.y + rise
        var e = V3(at.x + sin(yawNow) * cos(p) * size, y + sin(p) * size, at.z + cos(yawNow) * cos(p) * size)
        if over > 0 { // nothing between us and it
            var need = e.y
            for i in 2..<10 {
                let k = Double(i) / 10, x = who.at.x + (e.x - who.at.x) * k, z = who.at.z + (e.z - who.at.z) * k
                need = max(need, who.at.y + (land.y(x, z) + over * (1 - k * 0.5) - who.at.y) / k)
            }
            need = min(need - e.y, size * 0.75)
            let l = instant ? need : lift.map { toward($0, need, need > $0 ? 1.8 : 0.5, dt) } ?? need
            lift = l; e.y += l
        }
        e.y = max(e.y, land.y(e.x, e.z) + clear)
        eye.look(from: e, to: V3(at.x, y, at.z))
        // There is always sky: where the land makes the camera stand high, it looks further up, and whoever lives here stands lower in the picture. But never
        // so low that words lie over them.
        let down = asin(clamp(eye.back.y, -1, 1)), most = 0.29
        if down > most { let a = min(down - most, sky, max(0, 0.235 - rise / size)) * (1 - smooth(0, 0.2, abs(tipped))), b = eye.back, u = eye.up; eye.back = b * cos(a) - u * sin(a); eye.up = u * cos(a) + b * sin(a) }
    }
}
