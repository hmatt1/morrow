// Small life: lights that have a will, and what the air carries. wild/kit/small.js of the web version. Where its numbers come from chance, only their
// kind is the same there.
import Foundation

/// Fireflies, sparks, spirits. Each goes where it is sent, and shines or doesn't.
struct Lights: Sendable {
    struct One: Sendable { var p, v: V3, s, w, on: Double }
    /// Round that place, at most so far away.
    struct Goal: Sendable { var at: V3, r: Double }
    private(set) var list: [One]
    let size, speed: Double

    init(_ count: Int, size: Double, speed: Double, _ r: inout Chance) {
        self.size = size; self.speed = speed; list = []
        for _ in 0..<count { let p = V3(r.next(-6, 6), r.next(0.4, 1.6), r.next(-6, 6)); list.append(One(p: p, v: .zero, s: r.next(0, 99), w: r.next(0.6, 1.4), on: 0)) }
    }
    mutating func step(_ a: Around, goal: (Int) -> Goal?, on: (Int) -> Double) {
        let dt = a.dt, t = a.t
        for i in list.indices {
            var f = list[i]
            if let to = goal(i) {
                let d = to.at + V3(sin(t * f.w + f.s), sin(t * f.w * 1.3 + f.s * 2) * 0.45, cos(t * f.w * 0.9 + f.s * 3)) * to.r - f.p, n = length(d)
                f.v = (f.v + d * (dt * 2.2 * speed)) * exp(-dt * 2.4)
                if n > 0 { let q = length(f.v), top = speed * (0.7 + min(2.5, n * 0.5)); if q > top { f.v *= top / q } }
                f.p += f.v * dt; f.p.y = max(f.p.y, a.land.y(f.p.x, f.p.z) + 0.08)
            }
            f.on += (clamp(on(i)) * (0.72 + 0.28 * sin(t * 2.1 * f.w + f.s)) - f.on) * (1 - exp(-dt * 3)); list[i] = f
        }
    }
    mutating func lift(_ v: Double) { for i in list.indices { list[i].v.y += v } }
    mutating func stand(_ l: [[Double]]) { for (i, p) in l.prefix(list.count).enumerated() { list[i].p = V3(p[0], p[1], p[2]); list[i].on = p[3] } }
    /// Two rows each, for `light_corner`: where, and how much it shines; its color, and how large it is.
    func drawn(_ color: V3) -> [F4] { list.flatMap { [row($0.p, $0.on), row(color, size * 3)] } }
    static let way = Way("light_corner", "light", both: true, clear: true)
}

/// Dots that go with the wind round whoever we look at: seeds, pollen, ash. fall: how fast they sink.
struct Motes: Sendable {
    private struct One: Sendable { var p = V3.zero, turn = Turn(), size: Double, lost = true }
    private var list: [One], chance: Chance, still = false
    let fall, reach, high: Double
    /// How high the land is taken to be for them, if it isn't to be asked: they float out over an edge.
    let floor: Double?

    init(_ count: Int, fall: Double = 0.05, reach: Double = 8, high: Double = 3.6, floor: Double? = nil, seed: UInt32 = 7) {
        self.fall = fall; self.reach = reach; self.high = high; self.floor = floor; var r = Chance(seed); list = []; for _ in 0..<count { list.append(One(size: r.next(0.6, 1.3))) }; chance = r
    }
    mutating func step(_ a: Around) {
        let c = a.at, dt = a.dt; func land(_ p: V3) -> Double { floor ?? a.land.y(p.x, p.z) }
        for i in list.indices {
            var o = list[i]; let w = a.wind.at(o.p.x, o.p.z), y = land(o.p)
            o.p.x += w.x * dt * 3.6; o.p.z += w.z * dt * 3.6; o.p.y += (0.12 * wander(a.t * 0.6, Double(i)) + max(0, (w.x * w.x + w.z * w.z).squareRoot() - 0.5) * 1.1 - fall) * dt
            if o.p.y < y + 0.3, fall < 0.2 { o.p.y += dt * 0.4 }
            let dx = o.p.x - c.x, dz = o.p.z - c.z
            if o.lost || o.p.y > y + high + 1 || o.p.y < y - 0.1 || dx * dx + dz * dz > reach * reach * 1.69 { // it is gone, and another one comes with the wind
                o.lost = false; o.p.x = c.x - a.wind.way.x * chance.next(0, reach) + chance.next(-1, 1) * reach * 0.8; o.p.z = c.z - a.wind.way.z * chance.next(0, reach) + chance.next(-1, 1) * reach * 0.8
                o.p.y = land(o.p) + chance.next(0.4, high)
            }
            o.turn = Turn(axis: V3(1, 0, 0), angle: w.z * 0.8) * Turn(axis: V3(0, 1, 0), angle: Double(i)) * Turn(axis: V3(0, 0, 1), angle: -w.x * 0.8); list[i] = o
        }
    }
    /// l: two rows each, where and how large, and its turn.
    mutating func stand(_ l: [[Double]]) { still = true; for i in list.indices where i * 2 + 1 < l.count { list[i].p = V3(l[i * 2][0], l[i * 2][1], l[i * 2][2]); list[i].size = l[i * 2][3]; list[i].turn = Turn(SIMD4(l[i * 2 + 1])) } }
    /// Three rows each, for `mote_corner`: where, and how large; its turn; its color. Nothing floats right before the lens.
    func drawn(_ color: V3, _ eye: V3) -> [F4] { list.flatMap { [row($0.p, still ? $0.size : $0.size * clamp((length($0.p - eye) - 1) / 2.5)), F4($0.turn.v), row(color, 1)] } }
    /// flat: how high they are for their breadth.
    static func mesh(_ size: Double, flat: Double = 0.7) -> Mesh {
        var m = Mesh.sphere(size, 7, 5); for i in m.vertices.indices { m.vertices[i].p *= V3(1.3, flat, 1.3) }; return m
    }
    static let way = Way("mote_corner", "mote")
}

extension Mesh {
    /// A flat square of two triangles, from -1 to 1. Whoever draws it turns it to the lens.
    static let square: Mesh = { var m = Mesh(); m.vertices = [V3(-1, -1, 0), V3(1, -1, 0), V3(-1, 1, 0), V3(1, 1, 0)].map { Vertex($0, V3(0, 0, 1)) }; m.indices = [0, 1, 2, 1, 3, 2]; return m }()
}
