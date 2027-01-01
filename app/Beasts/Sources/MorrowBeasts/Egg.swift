// Somebody who hasn't hatched: maker/egg.js. An egg has the colors of who is in it, and that somebody moves. What its shell looks like in each
// pixel is in `Shading.egg`.
import Foundation

public struct Egg: Sendable {
    public struct Corner: Sendable, Equatable { public var x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float }
    /// What doesn't change about its shell.
    public struct Shell: Sendable {
        /// Its color and that of its blots: in the light, and out of it.
        public var lit: F4, dim: F4, blot: F4, blotDim: F4
        /// How high it is; which egg of all it is; how much of it is blots; how far it is cracked, 0 to 1.
        public var high: Float, seed: Float, much: Float, crack: Float
    }
    public let corners: [Corner], indices: [UInt32], shell: Shell
    let plan: Plan, h: Double, w: Double, ripe: Double
    private var rand: Chance, rx = Spring(0, hz: 1.7, damp: 0.13), rz = Spring(0, hz: 1.7, damp: 0.13), hop = Spring(0, hz: 3, damp: 0.4), breath = Breath(), next = 1.2, again = false
    public private(set) var at = V3.zero, heading = 0.0
    /// From its mesh to the world, and its middle.
    private(set) var bone = Bone(), middle = V3.zero
    public var place: Rows { Rows(bone) }
    public var size: Double { h * 0.75 }

    /// ripe: 0.7 is an egg since yesterday, 1 is one that is about to hatch.
    public init(_ body: Body, ripe: Double = 0.7, seed: UInt32 = 7) {
        let R = Plan(body); plan = Plan(grown(body, day: 0, ref: R), age: Age(day: 0), ref: R); self.ripe = ripe; rand = Chance(seed); h = plan.S * 1.55; w = h * 0.39
        // Its blots have the color of the largest thing on whoever is in it, if that is another than the body's.
        let skin = R.paint.body, hero = R.pool[R.parts].filter { $0.drawn && $0.seeing < 0.3 }.largestFirst { $0.len * $0.rad }.first, all = [hero?.paint, hero?.mark, R.paint.second].compactMap { $0 }, blot = all.first { length($0.c - skin.c) > 0.14 } ?? R.paint.second
        shell = Shell(lit: F4(skin.lit), dim: F4(skin.dim), blot: F4(blot.lit), blotDim: F4(blot.dim), high: Float(h), seed: Float(((body.levels[.hue] ?? 0.5) * 91 + body.size * 37).truncatingRemainder(dividingBy: 50)), much: Float(0.36 + 0.3 * (body.levels[.pattern] ?? 0)), crack: Float(smooth(0.75, 1, ripe) * 0.62))
        let A = 26, B = 20; var p: [V3] = [], ix: [UInt32] = []
        for j in 0...B { for i in 0...A { let a = Double(i) / Double(A) * TAU, b = Double(j) / Double(B) * .pi, y = cos(b), k = 1 - 0.17 * y - 0.05 * y * y; p.append(V3(-cos(a) * sin(b) * w * k, (y + 1) * h * 0.5, sin(a) * sin(b) * w * k)) } }
        for j in 0..<B { for i in 0..<A { let row = A + 1, a = UInt32(j * row + i + 1), b = UInt32(j * row + i), c = UInt32((j + 1) * row + i), d = UInt32((j + 1) * row + i + 1); if j > 0 { ix += [a, b, d] }; if j < B - 1 { ix += [b, c, d] } } }
        var n = [V3](repeating: .zero, count: p.count); for t in Swift.stride(from: 0, to: ix.count, by: 3) { let (a, b, c) = (Int(ix[t]), Int(ix[t + 1]), Int(ix[t + 2])), f = cross(p[c] - p[b], p[a] - p[b]); n[a] += f; n[b] += f; n[c] += f }
        corners = zip(p, n).map { let n = normalize($1); return Corner(x: Float($0.x), y: Float($0.y), z: Float($0.z), nx: Float(n.x), ny: Float(n.y), nz: Float(n.z)) }; indices = ix
    }

    public mutating func put(_ x: Double, _ z: Double, heading a: Double = 0, _ ground: Ground) { at = V3(x, 0, z); heading = a; step(0, 0, ground) }
    public mutating func touch() { rx.kick(1.6); next = 0.55 }
    /// Whoever is in there turns over, and when it is time it knocks.
    public mutating func step(_ dt: Double, _ t: Double, feel: Feelings = [:], _ ground: Ground) {
        next -= dt; if next <= 0 {
            let k = mix(0.5, 1.5, ripe); rx.kick(rand.next(-1, 1) * k); let way = rand.next() < 0.5 ? -1.0 : 1; rz.kick(way * rand.next(0.7, 1.2) * k); if ripe > 0.6 { hop.kick(0.5) }; next = again ? rand.next(1.6, 3.4) : 0.28; again.toggle()
        }
        let x = clamp(rx.step(dt, 0), -0.5, 0.5) + feel[.shivering] * 0.02 * sin(t * 60), z = clamp(rz.step(dt, 0), -0.5, 0.5), y = ground.y(at.x, at.z), large = 1 + 0.012 * breath.step(dt, rate: 14)
        let (a, b, c, d, e, f) = (cos(x), sin(x), cos(heading), sin(heading), cos(z), sin(z))
        bone = Bone(x: V3(c * e, a * f + b * e * d, b * f - a * e * d) * large, y: V3(-c * f, a * e - b * f * d, b * e + a * f * d) * large, z: V3(d, -b * c, a * c) * large, at: V3(at.x, y + max(0, hop.step(dt, 0)) * h * 0.12 - h * 0.03, at.z)); middle = V3(at.x, y + h * 0.5, at.z)
    }
}

extension Shading {
    /// The two tones of a pixel of an egg. rest: where it is on the mesh. `noise` is the country's soft noise, 0 to 1.
    public static func egg(_ rest: V3, _ s: Egg.Shell, noise: (Double, Double) -> Double) -> (lit: V3, dim: V3) {
        func v3(_ f: F4) -> V3 { V3(Double(f.x), Double(f.y), Double(f.z)) }
        func edge(_ x: Double) -> Double { smooth(-1e-4, 1e-4, x) }
        let q = rest / Double(s.high), u = atan2(q.x, q.z), seed = Double(s.seed), crack = Double(s.crack), blot = noise(u * 1.1 + seed, q.y * 3.4 + seed) * 0.7 + noise(u * 2.3 - seed, q.y * 7) * 0.3, f = max(edge(Double(s.much) - blot), edge(q.y - 0.82 + 0.05 * sin(u * 5 + seed)))
        let a = lerp(v3(s.lit), v3(s.blot), f), b = lerp(v3(s.dim), v3(s.blotDim), f), x = u * 2.4, z = 0.58 + 0.035 * (abs(x - x.rounded(.down) - 0.5) * 4 - 1), c = abs(u) <= 3.3 * crack && crack >= 0.02 ? edge(0.006 + 0.014 * crack - abs(q.y - z)) : 0
        return (lerp(a, V3(0.04, 0.015, 0.05), c), lerp(b, V3(0.02, 0.008, 0.03), c))
    }
}
