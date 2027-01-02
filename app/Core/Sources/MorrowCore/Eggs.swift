// An egg that is opened by tapping it. Every tap does something at once: it tips away from the finger, hops, spins or shudders, never twice the same way, and a crack
// runs out from where the finger was. Each goes further than the one before. With the seventh a piece of its shell lifts, with the eighth that is off and somebody
// looks out, and with the twelfth it opens (`Hatching`). What is cracked stays cracked. Nobody has to be told: left alone it wiggles, and knocks from the inside.
//
//     let s = egg.tapped(from: p, eye: eye)     // a finger comes down at p, or a word says so: nil. At once, and not when it is lifted. s: where on its shell that is
//     egg.have(cracks)                          // what has been tapped before
//     egg.rocked(to: q); egg.letGo()            // it has been pulled to q, and is let go of
//     egg.step(dt, ground); egg.rows            // every picture
//     egg.take()                                // what there is to be heard and felt since this was last asked
import Foundation
import MorrowBeasts

/// Something to be heard of an egg, and to be felt if a hand has to do with it. loud: 0 to 1. high: how high it sounds, 1 is an egg of middling size.
public struct EggNote: Sendable, Equatable {
    /// A finger on the shell, and the crack that comes of it. Somebody in there: knocks, turns over. All of it breaks. A ball that comes down. And the straw of a nest.
    public enum Kind: Int32, Sendable { case tap, crack, knock, stir, breaks, thud, straw }
    public let kind: Kind, loud: Double, high: Double, felt: Bool
    public init(kind: Kind, loud: Double, high: Double = 1, felt: Bool) { self.kind = kind; self.loud = loud; self.high = high; self.felt = felt }
}

/// What a finger does on an egg, 0..1 from the left and the top of the picture.
public enum OnEgg: Sendable { case down(Double, Double), moved(Double, Double), up }

/// Bits of a shell that fly off, come down and stay there.
public struct Shards: Sendable {
    /// Which of the shapes it is that `ShellMesh.shard` cuts.
    private struct Bit: Sendable { var which: Int, p, v, turned, spin: V3, large: Double, lies = false }
    private var all: [Bit] = []
    /// The large one is the piece behind which somebody looks out.
    static let shapes = 4, lid = 3
    private static let most = 18
    var count: Int { all.count }

    mutating func fly(_ which: Int? = nil, from p: V3, _ way: V3, hard: Double, large: Double = 1, _ rand: inout Chance) {
        let side = V3(rand.next(-1, 1), rand.next(0, 1), rand.next(-1, 1)), v = (way * rand.next(0.7, 1.2) + side * 0.45) * hard + V3(0, rand.next(0.7, 1.2) * (0.6 + 0.5 * hard), 0)
        all.append(Bit(which: which ?? Int(rand.next() * 2.999), p: p, v: v, turned: V3(rand.next(-3, 3), rand.next(-3, 3), 0), spin: V3(rand.next(-9, 9), rand.next(-5, 5), rand.next(-9, 9)), large: large * rand.next(0.75, 1.15))); if all.count > Self.most { all.removeFirst() }
    }
    mutating func step(_ dt: Double, _ ground: MorrowBeasts.Ground) {
        for i in all.indices where !all[i].lies {
            var b = all[i]; b.v.y -= 7.5 * dt; b.p += b.v * dt; b.turned += b.spin * dt; let g = ground.y(b.p.x, b.p.z) + 0.012
            if b.p.y < g { b.p.y = g; if b.v.y < -0.7 { b.v = V3(b.v.x * 0.45, -b.v.y * 0.32, b.v.z * 0.45); b.spin *= 0.5 } else { b.lies = true; b.turned.x = -.pi / 2 + (b.turned.x > 0 ? 0.12 : .pi - 0.1); b.turned.z = 0 } }; all[i] = b
        }
    }
    func rows(_ e: Egg) -> [(which: Int, rows: EggRows)] { all.map { b in (b.which, EggRows(e.shell, Placing(at: b.p) * Placing(turnY: b.turned.y) * Placing(turnX: b.turned.x) * Placing(turnZ: b.turned.z) * Placing(scale: b.large) * Placing(at: -ShellMesh.middle(of: b.which) * Double(e.shell.high)), crack: 0)) } }
}

public struct LiveEgg: Sendable {
    /// How many taps open it, from which on there is a hole in it, and from which on its lid is off and somebody looks out.
    public static let taps = 12, lifts = 7, opens = 8
    public private(set) var egg: Egg
    /// Where it has been tapped: how far round from its front, and how high, 0 to 1.
    public private(set) var cracks: [SIMD2<Double>] = []
    /// How quickly it rocks just now, for the sound of the shell on the ground.
    public private(set) var rolls = 0.0
    private(set) var shards = Shards()
    private var x = Spring(0, hz: 1.7, damp: 0.115), z = Spring(0, hz: 1.7, damp: 0.115), twist = Spring(0, hz: 0.9, damp: 0.35), hop = Spring(0, hz: 3, damp: 0.4), flat = Spring(0, hz: 6, damp: 0.22), lid = Spring(0, hz: 2.6, damp: 0.16)
    private var t = 0.0, pressed: (at: Double, from: V3)?, pulled: V3?, eye = V3(0, 1, 4), stirs = 1.6, second = false, rand: Chance, last = -99.0, way = -1, shudder = 0.0
    /// How far the newest crack has run. Somebody in there: how far they look out, until when they duck, where they look, and how far their eye is shut.
    private var grows = 1.0, peeks = 0.0, ducks = -1.0, looks = (x: Spring(0, hz: 2.4, damp: 0.7), y: Spring(0, hz: 2.4, damp: 0.7)), turns = 0.0, blinks = 2.0
    private var answers: [(at: Double, loud: Double)] = [], before = 0, bump: Double?, notes: [EggNote] = [], shivers = 0.0, floor = 0.0

    /// Where its round bottom has its middle, in shares of its height; how far it ever leans.
    private static let round = 0.38, most = 0.52
    private var h: Double { Double(egg.shell.high) }
    private var size: Double { (0.62 / max(0.1, h)).squareRoot() }
    public var at: V3 { egg.at }
    /// How far it has come, 0 to 1.
    public var far: Double { Double(cracks.count) / Double(Self.taps) }

    public init(_ e: Egg, seed: UInt32 = 7) { egg = e; rand = Chance(seed) }
    /// The same egg with another shell: it goes on rocking as it did.
    public mutating func become(_ e: Egg, heading: Double, _ ground: MorrowBeasts.Ground) { let p = egg.at; egg = e; egg.put(p.x, p.z, heading: heading, ground) }
    public mutating func put(_ px: Double, _ pz: Double, heading: Double = 0, _ ground: MorrowBeasts.Ground) { egg.put(px, pz, heading: heading, ground); x.set(0); z.set(0); twist.set(0); floor = ground.y(px, pz) }
    /// It has been tapped there before anybody looked.
    public mutating func have(_ l: [SIMD2<Double>]) { cracks = l; grows = 1; lid.set(l.count == Self.lifts ? 0.9 : 0); peeks = l.count >= Self.opens ? 1 : 0 }

    /// How far it leans, and which way over the ground.
    public var lean: (x: Double, z: Double) { let l = hypot(x.x, z.x), k = l > Self.most ? Self.most / l : 1; return (x.x * k, z.x * k) }
    private var toUs: V3 { let d = V3(eye.x - at.x, 0, eye.z - at.z); return length(d) > 0.01 ? normalize(d) : V3(0, 0, 1) }
    /// Where somebody would have tapped it who isn't there to do so: on the side from which one looks. n: the how manieth that is.
    func somewhere(_ n: Int, _ e: V3) -> SIMD2<Double> { let d = V3(e.x - at.x, 0, e.z - at.z), a = Double(n) * 2.4; return [atan2(d.x, d.z) - egg.heading + 0.75 * sin(a) * (n == Self.lifts - 1 ? 0.3 : 1), 0.52 + 0.17 * cos(a * 1.7)] }

    // Hands.

    /// A finger has come down there, or a word says so. It tips away from it, to the side and back; the higher it was touched the further. And it cracks there.
    @discardableResult public mutating func tapped(from p: V3?, eye e: V3) -> SIMD2<Double> {
        eye = e; let us = toUs, right = V3(us.z, 0, -us.x), here = p.map { clamp(dot($0 - at, right) / (h * 0.4), -1, 1) } ?? rand.next(-0.7, 0.7), side = abs(here) < 0.25 ? here + rand.next(-0.45, 0.45) : here, high = p.map { clamp(($0.y - floor) / h) } ?? rand.next(0.35, 0.75), n = cracks.count + 1, far = Double(n) / Double(Self.taps)
        // Where that is on its shell. The seventh is where somebody will look out, so that is where one sees them.
        let most = n == Self.lifts ? 0.5 : 0.93, y = n == Self.lifts ? clamp(high, 0.4, 0.62) : clamp(high, 0.13, 0.9), a = clamp(here * 0.4 / max(0.05, ShellMesh.broad(y)), -most, most), d = us * (1 - a * a).squareRoot() + right * a, spot: SIMD2<Double> = [atan2(d.x, d.z) - egg.heading - twist.x, y]
        cracks.append(spot); grows = 0

        // It tips away, and besides that it does one of four things.
        var w = Int(rand.next() * 3.999); if w == way { w = (w + 1) % 4 }; way = w; let hard = rand.next(0.86, 1.14) * (0.72 + 0.35 * high) * (0.85 + 0.45 * far) * (w == 0 ? 1.15 : w == 1 ? 0.75 : 0.85), go = normalize(right * (-side * 1.5) - us * 0.6)
        x.v += go.x * 3.5 * hard; z.v += go.z * 3.5 * hard; let v = hypot(x.v, z.v); if v > 6 { x.v *= 6 / v; z.v *= 6 / v }; twist.v += side * 0.9 + rand.next(-0.3, 0.3); flat.v -= 1.6 + 1.5 * far
        switch w { case 1: hop.v += 2.4 + 2.2 * far; case 2: twist.v += (rand.next() < 0.5 ? -1 : 1) * rand.next(3, 4.5); case 3: shudder = 1; default: break }
        last = t; answers = []; pulled = nil; if let p { pressed = (t, p) }; stirs = max(stirs, rand.next(2.2, 3.6))

        note(.tap, 0.5 + 0.35 * far, rand.next(0.94, 1.07), felt: true); note(.crack, mix(0.3, 0.95, far * far) * (n >= Self.lifts ? 1 : 0.85), mix(1.25, 0.8, far) * rand.next(0.9, 1.12), felt: n >= 4)
        // From the third on something comes off it.
        let out = V3(d.x, 0.1, d.z), from = place.at + place.turn(V3(sin(spot.x) * ShellMesh.broad(y), y, cos(spot.x) * ShellMesh.broad(y)) * h); if n >= 3 { for _ in 0..<(n < Self.lifts ? 1 : 2) { shards.fly(from: from, out, hard: 0.5 + 0.5 * far, large: 0.6 + 0.5 * far, &rand) } }
        if n == Self.lifts { lid.to = 0.85; lid.v = 9 }; if n == Self.opens { shards.fly(Shards.lid, from: lidPlace.turn(ShellMesh.middle(of: Shards.lid) * h) + lidPlace.at, out, hard: 1, &rand) }
        if n >= Self.opens { ducks = t + (n == Self.opens ? 0.3 : rand.next(0.28, 0.5)); looks.x.to = clamp(here - 0) * 0.9; looks.y.to = clamp(high * 2 - 1, -1, 1) * 0.6; turns = t + 1.2 } else { answer() }
        return spot
    }
    /// It is pulled along with the finger, up to some thirty degrees. Up is away from us.
    public mutating func rocked(to p: V3) {
        guard let from = pressed?.from else { return }; let us = toUs, right = V3(us.z, 0, -us.x), d = p - from, w = right * dot(d, right) - us * d.y, l = length(w)
        if pulled != nil || l > 0.055 * h { pulled = l > 1e-6 ? w / l * (Self.most * tanh(l / (h * 0.75) / Self.most)) : .zero }
    }
    /// After it has been pulled it swings out.
    public mutating func letGo() { guard pressed != nil else { return }; pressed = nil; if pulled != nil { pulled = nil; bump = t + 0.26 } }
    /// Somebody knocks back, unless it is tapped again before that: once if they have only just begun, and more often the further it has come. Hardly ever the same as before.
    private mutating func answer() {
        func draw() -> Int { let r = rand.next(); return far < 0.2 ? 1 : r < 0.25 ? 1 : r < 0.8 ? 2 : 3 }
        var n = draw(); if n == before { n = draw() }; before = n; var when = t + mix(0.75, 0.5, far) * rand.next(0.9, 1.15)
        answers = (0..<n).map { _ in defer { when += mix(0.3, 0.17, far) * rand.next(0.82, 1.25) }; return (when, mix(0.4, 0.95, far) * rand.next(0.85, 1.1)) }
    }
    private mutating func note(_ k: EggNote.Kind, _ loud: Double, _ high: Double, felt: Bool) { if notes.count < 16 { notes.append(EggNote(kind: k, loud: clamp(loud), high: size * high, felt: felt)) } }
    public mutating func take() -> [EggNote] { if notes.isEmpty { return [] }; defer { notes = [] }; return notes }

    // A picture.

    public mutating func step(_ dt: Double, shivering: Double = 0, _ ground: MorrowBeasts.Ground) {
        t += dt; grows = min(1, grows + dt / 0.09); shudder = max(0, shudder - dt / 0.45)
        // Somebody wants out. Every few seconds all of it rocks, and then there is a knock or two: so that one wants to knock back.
        stirs -= dt; if stirs <= 0, pulled == nil {
            let k = mix(0.62, 1.3, far) * rand.next(0.75, 1.15), side = rand.next() < 0.5 ? -1.0 : 1, us = toUs; x.v += (us.z * side + us.x * 0.3) * k; z.v += (-us.x * side + us.z * 0.3) * k; twist.v += side * 0.5
            if second { hop.v += 0.9 + 0.5 * far; note(.knock, mix(0.4, 0.65, far) * rand.next(0.85, 1.1), mix(0.85, 1.1, far), felt: false); let again = rand.next() < 0.45; stirs = again ? 0.24 : rand.next(2.2, 4.2); second = again } else { note(.stir, mix(0.35, 0.7, far), mix(0.85, 1.1, far), felt: false); stirs = 0.42; second = true }
        }
        while let a = answers.first, a.at <= t { answers.removeFirst(); hop.v += 1.5 * a.loud; let side = rand.next() < 0.5 ? -1.0 : 1, us = toUs; x.v += us.z * side * 0.7 * a.loud; z.v -= us.x * side * 0.7 * a.loud; note(.knock, a.loud, mix(0.85, 1.14, far) * rand.next(0.95, 1.06), felt: true) }
        if let b = bump, b <= t { bump = nil; let l = lean; x.v -= l.x * 4; z.v -= l.z * 4; note(.stir, mix(0.45, 0.9, far), 0.9, felt: true) }

        let along = pulled != nil, to = pulled ?? .zero; for k in [\LiveEgg.x, \.z] { self[keyPath: k].hz = along ? 3.4 : 1.7; self[keyPath: k].damp = along ? 0.75 : 0.115 }
        x.step(dt, to.x); z.step(dt, to.z); twist.step(dt, 0); hop.step(dt, 0); flat.step(dt, 0); lid.step(dt); shivers = shivering * 0.02 * sin(t * 60) + 0.075 * shudder * sin(t * 58); let fast = hypot(x.v, z.v); rolls = toward(rolls, fast > 0.35 ? clamp((fast - 0.35) * 0.4) : 0, 14, dt)

        // Whoever looks out ducks as somebody taps, comes up again, looks about, and blinks.
        if cracks.count >= Self.opens { peeks = toward(peeks, t < ducks ? 0.12 : 1, t < ducks ? 26 : 9, dt); if t > turns { turns = t + rand.next(0.9, 2.6); let us = rand.next() < 0.55; looks.x.to = us ? 0 : rand.next(-0.9, 0.9); looks.y.to = us ? 0.1 : rand.next(-0.6, 0.6) }; looks.x.step(dt); looks.y.step(dt); blinks -= dt; if blinks < -0.16 { blinks = rand.next(1.4, 4) } }
        shards.step(dt, ground); floor = ground.y(at.x, at.z)
    }

    /// How it lies there now. It rolls on its round bottom, and doesn't turn about a point below it. A tap presses it flat for a moment.
    var place: Placing {
        let l = lean, a = hypot(l.x, l.z), way = a > 1e-6 ? V3(l.x / a, 0, l.z / a) : V3(0, 0, 1), r = Self.round * h, low = clamp(flat.x, -0.12, 0.1)
        var p = Placing(at: V3(at.x + way.x * r * a, floor + r - 0.03 * h + max(0, hop.x) * h, at.z + way.z * r * a)) * Placing(leaning: way, a + shivers) * Placing(at: V3(0, -r, 0)) * Placing(turnY: egg.heading + twist.x) * Placing(scale: 1 + 0.012 * sin(t * 1.47)); p.x *= 1 - low * 0.5; p.z *= 1 - low * 0.5; p.y *= 1 + low; return p
    }
    /// The piece that has come loose, on the place where it was: it hangs by its upper edge.
    private var lidPlace: Placing {
        guard cracks.count >= Self.lifts else { return Placing() }; let s = cracks[Self.lifts - 1], m = ShellMesh.middle(of: Shards.lid) * h, r = ShellMesh.reach(of: Shards.lid) * h
        return place * Placing(turnY: s.x) * Placing(at: V3(0, s.y * h + r, ShellMesh.broad(s.y) * h + 0.012 * h)) * Placing(turnX: -max(0, lid.x)) * Placing(at: V3(0, -r, 0) - m)
    }
    /// The crack that will run all round it: a hair of it once it has nearly come.
    public var crack: Double { cracks.count >= Self.taps ? 0.62 : cracks.count == Self.taps - 1 ? 0.3 : cracks.count == Self.taps - 2 ? 0.14 : 0 }
    public var rows: EggRows {
        var e = EggRows(egg.shell, place, crack: Float(crack)); let n = cracks.count, wide = [0, 0.115, 0.125, 0.14, 0.16, 0.185, 0.185][max(0, min(6, n - Self.lifts + 1))]; e.more = SIMD4(0, Float(Double(max(0, n - 1)) + (n > 0 ? grows : 0)), Float(blinks < 0 ? 1 : 0), 0)
        for (i, s) in cracks.prefix(Self.taps).enumerated() { e.spots[i / 2][i % 2 * 2] = Float(s.x); e.spots[i / 2][i % 2 * 2 + 1] = Float(s.y) }
        if n >= Self.lifts { let s = cracks[Self.lifts - 1]; e.hole = SIMD4(Float(s.x), Float(s.y), Float(wide * (n == Self.lifts ? min(1, grows) : 1)), Float(peeks)); e.look = SIMD4(Float(looks.x.x), Float(looks.y.x), 0, 0) }
        return e
    }
    /// All of it: the egg, its lid as long as that hangs there, and what has come off.
    var parts: [(part: Hatching.Part, rows: EggRows)] { [(.whole, rows)] + (cracks.count == Self.lifts ? [(.shard(Shards.lid), EggRows(egg.shell, lidPlace, crack: 0))] : []) + shards.rows(egg).map { (.shard($0.which), $0.rows) } }
}

// What one hears of it.

/// The last four notes of an egg, and how often there has been one: the loudspeaker's own thread reads that when it has time, and nothing is lost. A few plain
/// numbers, because that thread may not ask for memory.
public struct EggHeard: Sendable, Equatable {
    public private(set) var count = 0
    fileprivate var kind = SIMD4<Int32>.zero, loud = SIMD4<Float>.zero, high = SIMD4<Float>.one
    /// The shell on the ground, 0 to 1.
    public var rolls = 0.0
    public init() {}
    public mutating func add(_ n: EggNote) { let i = count % 4; kind[i] = n.kind.rawValue; loud[i] = Float(n.loud); high[i] = Float(n.high); count += 1 }
}

/// Plays them over whatever the country sounds of. Outside on the shell it is dry and high, inside it is dull.
struct EggSound: Sendable {
    private struct Voice: Sendable { var on = false, waits = 0, age = 0, long = 1, a = 0.0, b = 0.0, stepA = 0.0, stepB = 0.0, loud = 0.0, second = 0.0, fade = 1.0, hiss = 0.0, hissFade = 1.0, rise = 1.0, soft = 1.0, low = 0.0 }
    private let rate: Double
    private var voices = [Voice](repeating: Voice(), count: 20), next = 0, seen = -1, dice: UInt64 = 0x9e37_79b9_7f4a_7c15, rolls = 0.0, low = 0.0, lower = 0.0, grain = 0.5, to = 0.5, left = 0
    init(rate: Double) { self.rate = rate }
    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }

    mutating func render(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int, _ h: EggHeard, loud: Double) {
        if seen < 0 { seen = h.count }; if h.count - seen > 4 { seen = h.count - 4 }; while seen < h.count { let i = seen % 4; seen += 1; begin(EggNote.Kind(rawValue: h.kind[i]) ?? .tap, Double(h.loud[i]), Double(h.high[i])) }
        if loud <= 0 { for i in voices.indices { voices[i].on = false }; return }; guard h.rolls > 1e-3 || rolls > 1e-3 || voices.contains(where: \.on) else { return }
        let ease = 1 - exp(-1 / (rate * 0.02)), dull = min(1, 2 * .pi * 900 / rate), deep = min(1, 2 * .pi * 260 / rate)
        for i in 0..<n {
            var s = 0.0; let white = chance() * 2 - 1
            for k in voices.indices where voices[k].on {
                var v = voices[k]; if v.waits > 0 { voices[k].waits -= 1; continue }; let up = min(1, Double(v.age) / v.rise), end = min(1, Double(v.long - v.age) / (rate * 0.004)); v.low += (white - v.low) * v.soft
                s += ((sin(v.a) + v.second * sin(v.b)) * v.loud + v.low * v.hiss) * up * end
                v.a += v.stepA; v.b += v.stepB; if v.a > 2 * .pi { v.a -= 2 * .pi }; if v.b > 2 * .pi { v.b -= 2 * .pi }; v.loud *= v.fade; v.hiss *= v.hissFade; v.age += 1; if v.age >= v.long { v.on = false }; voices[k] = v
            }
            rolls += (h.rolls - rolls) * ease; low += (white - low) * dull; lower += (low - lower) * deep; left -= 1; if left < 0 { to = chance(); left = Int(rate * (0.012 + 0.03 * chance())) }; grain += (to - grain) * ease; s += (low - lower) * rolls * (0.25 + grain) * 0.16
            s *= loud * 0.4; s /= 1 + abs(s) * 0.6; l[i] = min(1, max(-1, l[i] + Float(s))); r[i] = min(1, max(-1, r[i] + Float(s * 0.96)))
        }
    }
    private mutating func begin(_ k: EggNote.Kind, _ loud: Double, _ high: Double) {
        /// Two tones and a little noise, each gone to a third after so many seconds.
        func voice(_ f: Double, _ g: Double, _ second: Double, _ fades: Double, loud: Double, hiss: Double, _ hissFades: Double, soft: Double, rise: Double, long: Double) -> Voice {
            func turn(_ f: Double) -> Double { 2 * .pi * min(f * high, rate * 0.42) / rate }
            return Voice(on: true, long: Int(long * rate), stepA: turn(f), stepB: turn(f * g), loud: loud, second: second, fade: exp(-1 / (rate * fades)), hiss: hiss, hissFade: exp(-1 / (rate * hissFades)), rise: max(1, rise * rate), soft: min(1, 2 * .pi * soft / rate))
        }
        /// One after another, as something dry breaks. Each is for itself: higher or lower, and not at the same time.
        func clicks(_ n: Int, _ seconds: Double, _ f: Double, loud: Double) {
            for i in 0..<n { var v = voice(f * (0.7 + 0.8 * chance()), 1.43 + 0.5 * chance(), 0.6, 0.006 + 0.006 * chance(), loud: loud * 0.5, hiss: loud * (0.7 + 0.6 * chance()), 0.005 + 0.004 * chance(), soft: 1500, rise: 0.002, long: 0.07); v.waits = Int(rate * seconds * (Double(i) + 0.7 * chance()) / Double(n)); voices[next] = v; next = (next + 1) % voices.count }
        }
        if k == .crack { clicks(2 + Int(loud * 4.5), 0.03 + 0.07 * loud, 1350, loud: 0.12 + 0.16 * loud); return }; if k == .breaks { clicks(11, 0.3, 1250, loud: 0.3) }; if k == .straw { clicks(6, 0.17, 1100, loud: 0.05 + 0.05 * loud) }
        voices[next] = switch k {
        case .tap: voice(880, 2.27, 0.3, 0.024, loud: 0.15 * loud, hiss: 0.3 * loud, 0.006, soft: 1700, rise: 0.003, long: 0.16)
        case .knock: voice(410, 1.63, 0.5, 0.042, loud: 0.27 * loud, hiss: 0.5 * loud, 0.008, soft: 900, rise: 0.003, long: 0.3)
        case .stir: voice(300, 1.5, 0, 0.1, loud: 0.02 * loud, hiss: 0.3 * loud, 0.09, soft: 520, rise: 0.07, long: 0.36)
        case .straw: voice(300, 1.5, 0, 0.1, loud: 0, hiss: 0.34 * loud, 0.06, soft: 1500, rise: 0.02, long: 0.26) // dry, and nothing in it rings
        case .thud: voice(262, 1.52, 0.4, 0.05, loud: 0.3 * loud, hiss: 0.45 * loud, 0.02, soft: 700, rise: 0.004, long: 0.24)
        case .crack, .breaks: voice(190, 1.5, 0.5, 0.07, loud: 0.34 * loud, hiss: 0.55 * loud, 0.05, soft: 1500, rise: 0.0008, long: 0.34)
        }
        next = (next + 1) % voices.count
    }
}
