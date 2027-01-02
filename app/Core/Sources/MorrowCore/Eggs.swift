// An egg that a hand does something with: tapped it tips away from the finger and rocks back, and then somebody knocks from the inside; pulled it goes
// along, and swings out when it is let go of; held it gets light, and one sees who is in there and feels a heart. What it looks like by itself is the
// maker's (MorrowBeasts.Egg). Everything here goes by how far it has come, so that one can tell that from the egg alone: by its crack, by how often it
// stirs, by how quickly and how loudly it answers, by how large whoever is in there is, and by the heart.
//
//     egg.tapped(from: p, eye: eye)     // a finger comes down at p. At once, and not when it is lifted
//     egg.rocked(to: q)                 // it has been pulled to q
//     egg.held = true                   // a hand stays on it, also without a finger: a word, VoiceOver
//     egg.letGo()
//     egg.step(dt, ground); egg.rows    // every picture
//     egg.take()                        // what there is to be heard and felt since this was last asked
import Foundation
import MorrowBeasts

/// Something to be heard of an egg, and to be felt if a hand has to do with it. loud: 0 to 1. high: how high it sounds, 1 is an egg of middling size.
public struct EggNote: Sendable, Equatable {
    /// A finger on the shell. Somebody in there: knocks, turns over. Their heart. And a ball that comes down.
    public enum Kind: Int32, Sendable { case tap, knock, stir, beat, thud }
    public let kind: Kind, loud: Double, high: Double, felt: Bool
}

/// What a finger does on an egg, 0..1 from the left and the top of the picture.
public enum OnEgg: Sendable { case down(Double, Double), moved(Double, Double), up }

public struct LiveEgg: Sendable {
    public private(set) var egg: Egg
    /// How far it has come, 0 to 1, and whether whoever is in there is ready and only waits for somebody to knock back.
    public var far = 0.33, ready = false
    /// A hand stays on it.
    public var held = false
    /// How much light there is in it from the hand, 0 to 1.
    public private(set) var light = 0.0
    /// How quickly it rocks just now, for the sound of the shell on the ground.
    public private(set) var rolls = 0.0
    private var x = Spring(0, hz: 1.7, damp: 0.115), z = Spring(0, hz: 1.7, damp: 0.115), twist = Spring(0, hz: 0.9, damp: 0.35), hop = Spring(0, hz: 3, damp: 0.4), inside = Spring(0.6, hz: 1.1, damp: 0.45)
    private var t = 0.0, pressed: (at: Double, from: V3?)?, pulled: V3?, eye = V3(0, 1, 4), pulse = 0.0, heart = 0.0, stirs = 1.6, second = false, rand: Chance
    /// Taps one after another, when the last one was, how many there have been lately, and until when nobody answers any more.
    private var taps = 0, last = -99.0, lately = 0.0, quiet = -1.0, answers: [(at: Double, loud: Double)] = [], before = 0, bump: Double?
    private var notes: [EggNote] = [], shivers = 0.0, floor = 0.0

    /// Where its round bottom has its middle, in shares of its height; how far it ever leans.
    private static let round = 0.38, most = 0.52
    private var h: Double { Double(egg.shell.high) }
    private var size: Double { (0.62 / max(0.1, h)).squareRoot() }
    public var at: V3 { egg.at }

    public init(_ e: Egg, seed: UInt32 = 7) { egg = e; rand = Chance(seed) }
    /// The same egg with another shell: it has come further, and goes on rocking as it did.
    public mutating func become(_ e: Egg, heading: Double, _ ground: MorrowBeasts.Ground) { let p = egg.at; egg = e; egg.put(p.x, p.z, heading: heading, ground) }
    public mutating func put(_ px: Double, _ pz: Double, heading: Double = 0, _ ground: MorrowBeasts.Ground) { egg.put(px, pz, heading: heading, ground); x.set(0); z.set(0); twist.set(0); floor = ground.y(px, pz) }

    /// How far it leans, and which way over the ground.
    public var lean: (x: Double, z: Double) { let l = hypot(x.x, z.x), k = l > Self.most ? Self.most / l : 1; return (x.x * k, z.x * k) }
    private var toUs: V3 { let d = V3(eye.x - at.x, 0, eye.z - at.z); return length(d) > 0.01 ? normalize(d) : V3(0, 0, 1) }

    // Hands.

    /// A finger has come down there, or a word says so. It tips away from it, to the side and back; the higher it was touched the further.
    public mutating func tapped(from p: V3?, eye e: V3) {
        if p == nil, t - last < 0.5 { return } // that was the same tap
        eye = e; let us = toUs, right = V3(us.z, 0, -us.x), off = p.map { clamp(dot($0 - at, right) / (h * 0.4), -1, 1) } ?? rand.next(-0.7, 0.7), side = abs(off) < 0.25 ? off + rand.next(-0.45, 0.45) : off, high = p.map { clamp(($0.y - floor) / h) } ?? 0.6
        let way = normalize(right * (-side * 1.5) - us * 0.6), hard = rand.next(0.86, 1.14) * (0.8 + 0.35 * high) * (0.85 + 0.3 * far); x.v += way.x * 3.5 * hard; z.v += way.z * 3.5 * hard
        let v = hypot(x.v, z.v); if v > 5.6 { x.v *= 5.6 / v; z.v *= 5.6 / v }; twist.v += side * 0.9 + rand.next(-0.3, 0.3); inside.v += side * 3
        taps = t - last < 0.9 ? taps + 1 : 1; last = t; lately += 1; if t >= quiet { answers = [] }; pressed = (t, p); pulled = nil; note(.tap, clamp(0.55 * hard + 0.15), rand.next(0.94, 1.07), felt: true)
    }
    /// It is pulled along with the finger, up to some thirty degrees. Up is away from us.
    public mutating func rocked(to p: V3) {
        guard let from = pressed?.from else { return }; let us = toUs, right = V3(us.z, 0, -us.x), d = p - from, w = right * dot(d, right) - us * d.y, l = length(w)
        if pulled != nil || l > 0.055 * h { pulled = l > 1e-6 ? w / l * (Self.most * tanh(l / (h * 0.75) / Self.most)) : .zero }
    }
    /// After a tap somebody answers. After it has been pulled it swings out, and whoever is in there slides along, a little late.
    public mutating func letGo() {
        guard let p = pressed else { return }; pressed = nil; if pulled != nil { pulled = nil; bump = t + 0.26; return }; if t - p.at < Hands.rest { answer() }
    }
    /// Once for somebody who has only just come, and slowly; as often as it was tapped, but no more than four times, for whoever has come far. Hardly ever the
    /// same as before. Whoever taps without end hears nothing for a while, and then one knock.
    private mutating func answer() {
        if t < quiet { return }; if lately > 7 { quiet = t + 10; lately = 0; answers = [(quiet, 0.5)]; return }
        func draw() -> Int { let r = rand.next(); return far < 0.2 ? 1 : taps > 1 ? min(far < 0.5 ? 2 : 4, taps) : r < 0.2 ? 1 : r < 0.8 || far < 0.6 ? 2 : 3 }
        var n = draw(); if n == before, taps == 1 { n = draw() }; before = n; var when = t + mix(1.1, 0.4, far) * rand.next(0.9, 1.15)
        answers = (0..<n).map { _ in defer { when += mix(0.36, 0.17, far) * rand.next(0.82, 1.25) }; return (when, mix(0.35, 0.95, far) * rand.next(0.85, 1.1)) }; stirs = max(stirs, when - t + 1.5)
    }
    private mutating func note(_ k: EggNote.Kind, _ loud: Double, _ high: Double, felt: Bool) { if notes.count < 16 { notes.append(EggNote(kind: k, loud: clamp(loud), high: size * high, felt: felt)) } }
    public mutating func take() -> [EggNote] { if notes.isEmpty { return [] }; defer { notes = [] }; return notes }

    // A picture.

    public mutating func step(_ dt: Double, shivering: Double = 0, _ ground: MorrowBeasts.Ground) {
        t += dt; lately *= exp(-dt / 3); let hand = held || pressed.map { t - $0.at >= Hands.rest } == true, near = hand || t - last < 3
        // Somebody stirs in there: seldom and hardly at all, or every few seconds so that all of it rocks. Who is ready knocks.
        stirs -= dt; if stirs <= 0, pulled == nil, t > quiet {
            let k = mix(0.22, 1.35, far * far) * rand.next(0.7, 1.15), side = rand.next() < 0.5 ? -1.0 : 1, us = toUs; x.v += (us.z * side + us.x * 0.3) * k; z.v += (-us.x * side + us.z * 0.3) * k; inside.to = rand.next(-1.3, 1.3)
            if ready { hop.v += 0.7; note(.knock, 0.45 * rand.next(0.8, 1.1), mix(0.8, 1.14, far), felt: false); stirs = second ? rand.next(1.6, 3.2) : 0.24; second.toggle() } else { note(.stir, mix(0.2, 0.7, far), mix(0.8, 1.1, far), felt: near); stirs = mix(8.5, 2.6, far) * rand.next(0.7, 1.3) * (hand ? 0.55 : 1) }
        }
        while let a = answers.first, a.at <= t { answers.removeFirst(); hop.v += 1.5 * a.loud; let side = rand.next() < 0.5 ? -1.0 : 1, us = toUs; x.v += us.z * side * 0.7 * a.loud; z.v -= us.x * side * 0.7 * a.loud; inside.v += side * 5 * a.loud; note(.knock, a.loud, mix(0.8, 1.14, far) * rand.next(0.95, 1.06), felt: true) }
        if let b = bump, b <= t { bump = nil; let l = lean; x.v -= l.x * 4; z.v -= l.z * 4; inside.v += 6 * (l.x >= 0 ? 1 : -1); note(.stir, mix(0.35, 0.9, far), 0.9, felt: true) }

        let along = pulled != nil, us = toUs, to = pulled ?? (hand ? us * 0.05 : .zero); for k in [\LiveEgg.x, \.z] { self[keyPath: k].hz = along ? 3.4 : 1.7; self[keyPath: k].damp = along ? 0.75 : hand ? 0.26 : 0.115 }
        x.step(dt, to.x); z.step(dt, to.z); twist.step(dt, 0); hop.step(dt, 0); inside.step(dt); shivers = shivering * 0.02 * sin(t * 60); let fast = hypot(x.v, z.v); rolls = toward(rolls, fast > 0.35 ? clamp((fast - 0.35) * 0.4) : 0, 14, dt)

        // The heart: two beats, and quicker the further it has come.
        light = toward(light, hand ? 1 : 0, hand ? 1.7 : 3.2, dt); pulse *= exp(-dt * 8)
        if light > 0.35, hand { let was = heart; heart += dt * mix(50, 122, far) / 60; if heart >= 1 { heart -= 1; beat(1) } else if was < 0.3, heart >= 0.3 { beat(0.65) } } else { heart = 0.8 }
        floor = ground.y(at.x, at.z)
    }
    private mutating func beat(_ k: Double) { pulse = k; note(.beat, mix(0.3, 1, far) * k, mix(0.9, 1.15, far), felt: true) }

    /// How it lies there now. It rolls on its round bottom, and doesn't turn about a point below it.
    var place: Placing {
        let l = lean, a = hypot(l.x, l.z), way = a > 1e-6 ? V3(l.x / a, 0, l.z / a) : V3(0, 0, 1), r = Self.round * h
        return Placing(at: V3(at.x + way.x * r * a, floor + r - 0.03 * h + max(0, hop.x) * h, at.z + way.z * r * a)) * Placing(leaning: way, a + shivers) * Placing(at: V3(0, -r, 0)) * Placing(turnY: egg.heading + twist.x) * Placing(scale: 1 + 0.012 * sin(t * 1.47) + 0.014 * pulse * light)
    }
    /// How far its crack runs round it: a hair once it has come half of the way.
    public var crack: Double { ready ? 0.62 : smooth(0.5, 1, far) * 0.62 }
    public var rows: EggRows { var e = EggRows(egg.shell, place, crack: Float(crack)); e.more = SIMD4(0, Float(light * (1 + 0.05 * pulse)), Float(far), Float(inside.x)); return e }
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
    private struct Voice: Sendable { var on = false, age = 0, long = 1, a = 0.0, b = 0.0, stepA = 0.0, stepB = 0.0, loud = 0.0, second = 0.0, fade = 1.0, hiss = 0.0, hissFade = 1.0, rise = 1.0, soft = 1.0, low = 0.0 }
    private let rate: Double
    private var voices = [Voice](repeating: Voice(), count: 8), next = 0, seen = -1, dice: UInt64 = 0x9e37_79b9_7f4a_7c15, rolls = 0.0, low = 0.0, lower = 0.0, grain = 0.5, to = 0.5, left = 0
    init(rate: Double) { self.rate = rate }
    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }

    mutating func render(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int, _ h: EggHeard, loud: Double) {
        if seen < 0 { seen = h.count }; if h.count - seen > 4 { seen = h.count - 4 }; while seen < h.count { let i = seen % 4; seen += 1; begin(EggNote.Kind(rawValue: h.kind[i]) ?? .tap, Double(h.loud[i]), Double(h.high[i])) }
        if loud <= 0 { for i in voices.indices { voices[i].on = false }; return }; guard h.rolls > 1e-3 || rolls > 1e-3 || voices.contains(where: \.on) else { return }
        let ease = 1 - exp(-1 / (rate * 0.02)), dull = min(1, 2 * .pi * 900 / rate), deep = min(1, 2 * .pi * 260 / rate)
        for i in 0..<n {
            var s = 0.0; let white = chance() * 2 - 1
            for k in voices.indices where voices[k].on {
                var v = voices[k]; let up = min(1, Double(v.age) / v.rise), end = min(1, Double(v.long - v.age) / (rate * 0.004)); v.low += (white - v.low) * v.soft
                s += ((sin(v.a) + v.second * sin(v.b)) * v.loud + v.low * v.hiss) * up * end
                v.a += v.stepA; v.b += v.stepB; if v.a > 2 * .pi { v.a -= 2 * .pi }; if v.b > 2 * .pi { v.b -= 2 * .pi }; v.loud *= v.fade; v.hiss *= v.hissFade; v.age += 1; if v.age >= v.long { v.on = false }; voices[k] = v
            }
            rolls += (h.rolls - rolls) * ease; low += (white - low) * dull; lower += (low - lower) * deep; left -= 1; if left < 0 { to = chance(); left = Int(rate * (0.012 + 0.03 * chance())) }; grain += (to - grain) * ease; s += (low - lower) * rolls * (0.25 + grain) * 0.16
            s *= loud; s /= 1 + abs(s) * 0.6; l[i] = min(1, max(-1, l[i] + Float(s))); r[i] = min(1, max(-1, r[i] + Float(s * 0.96)))
        }
    }
    private mutating func begin(_ k: EggNote.Kind, _ loud: Double, _ high: Double) {
        /// Two tones and a little noise, each gone to a third after so many seconds.
        func voice(_ f: Double, _ g: Double, _ second: Double, _ fades: Double, loud: Double, hiss: Double, _ hissFades: Double, soft: Double, rise: Double, long: Double) -> Voice {
            func turn(_ f: Double) -> Double { 2 * .pi * min(f * high, rate * 0.42) / rate }
            return Voice(on: true, long: Int(long * rate), stepA: turn(f), stepB: turn(f * g), loud: loud, second: second, fade: exp(-1 / (rate * fades)), hiss: hiss, hissFade: exp(-1 / (rate * hissFades)), rise: max(1, rise * rate), soft: min(1, 2 * .pi * soft / rate))
        }
        voices[next] = switch k {
        case .tap: voice(1180, 2.27, 0.45, 0.02, loud: 0.15 * loud, hiss: 0.3 * loud, 0.004, soft: 3500, rise: 0.0006, long: 0.16)
        case .knock: voice(410, 1.63, 0.5, 0.042, loud: 0.27 * loud, hiss: 0.5 * loud, 0.008, soft: 900, rise: 0.0012, long: 0.3)
        case .stir: voice(300, 1.5, 0, 0.1, loud: 0.02 * loud, hiss: 0.3 * loud, 0.09, soft: 520, rise: 0.07, long: 0.36)
        case .thud: voice(262, 1.52, 0.4, 0.05, loud: 0.3 * loud, hiss: 0.45 * loud, 0.02, soft: 700, rise: 0.001, long: 0.24)
        case .beat: voice(232, 1.5, 0.25, 0.05, loud: 0.075 * loud, hiss: 0.05 * loud, 0.03, soft: 400, rise: 0.012, long: 0.26)
        }
        next = (next + 1) % voices.count
    }
}
