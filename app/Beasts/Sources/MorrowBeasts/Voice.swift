// Everybody's voice, made of nothing but numbers. The app plays recorded sounds instead (app/Core, Sounds) and only asks `Grown.throat` which, and how high.
//
// A `Voice` is an instrument that grows out of a body and its genes: who is large is deep, who is broad is rough, who is soft is breathy, a long neck is
// dark, a bill is thin and hard, and how its call goes up and down it has from its parents as it has its colors. A `Speaker` plays what somebody says on
// that, sample by sample: a throat that gives a tone with many others over it, breath, and three places in the mouth that let some of them through.
//
//     var speaker = Speaker(rate: 48000)                                    // on the thread of the loudspeaker
//     speaker.say(.call, by: grown.voice, loud: 1, right: 0.4)
//     speaker.render(left, right, n)                                        // adds to what is there
import Foundation

/// What somebody can say.
public enum Saying: String, CaseIterable, Sendable {
    /// Across something, to somebody: its own two or three notes. A small remark. A question. Glad to see you.
    case call, chirp, ask, greet
    /// While it is stroked, again and again. Content, by itself. In the middle of a game.
    case purr, hum, laugh
    /// Lets go. Wakes up, or is about to sleep. Asleep, one breath.
    case sigh, yawn, snore
    /// Afraid or cold or in pain. It won't. Leave me. It bites at somebody. That tastes horrible.
    case whimper, grumble, growl, snap, yuck
    /// What comes out of a mouth without being said.
    case sneeze, bite, chew, swallow
}

/// The instrument that somebody is. It is small and never changes until it has grown.
public struct Voice: Sendable, Equatable {
    /// How high it speaks, in Hz, and where its mouth lets most through when that is half open: three places.
    public var pitch: Double, mouth: SIMD3<Double>
    /// How much its throat rattles, how much breath there is in it, and how many other tones there are over its own: each 0 to 1.
    public var rough: Double, breath: Double, edge: Double
    /// Its call: by how many half tones the second note lies above the first, and the third above the second; how many notes; and how long each is, in seconds.
    public var steps: SIMD2<Double>, notes: Int, pace: Double
    /// How often a second its voice trembles, and by how much.
    public var flutter: Double, trembles: Double

    init(_ P: Plan) {
        let neck = P.len[P.NT...].reduce(0, +), long = P.headR * 1.5 + neck * 0.45 + (P.snout?.long ?? 0) * 0.7, parts = P.pool[P.parts]
        let bill = parts.contains { $0.region == .muzzle && $0.hardness > 0.5 && $0.opening < 0.12 && $0.drawn } ? 1.0 : 0, fierce = parts.contains { $0.region == .muzzle && $0.hardness > 0.5 && $0.length > 0.2 } ? 1.0 : 0, airy = parts.contains { $0.sheet && $0.region == .back } ? 1.0 : 0
        let young = P.age.young, aged = P.age.aged, soft = clamp(P.coat), thin = P.legless ? 1.0 : 0; func gene(_ c: Body.Channel, _ or: Double) -> Double { P.data.levels[c] ?? or }
        // A large throat is slow. What its parents hand on moves that by a few half tones, and not only its size.
        pitch = clamp(430 * pow(P.S / 0.45, -0.82) * pow(2, 0.5 * (P.pattern - 0.35) + 0.3 * (P.lightness - 0.5) - 0.12 * aged), 110, 1500)
        let first = clamp(340 / (1.9 * long), 260, 1100); mouth = SIMD3(first, first * mix(2.7, 2.1, P.width), first * mix(4.6, 4, bill)) * (1 + 0.25 * bill)
        rough = clamp(0.06 + 0.75 * smooth(0.4, 0.95, P.width) + 0.3 * fierce + 0.3 * aged - 0.25 * young - 0.2 * airy); breath = clamp(0.06 + 0.5 * soft + 0.3 * thin + 0.25 * aged + 0.1 * young); edge = clamp(0.25 + 0.5 * rough + 0.35 * bill - 0.25 * soft)
        steps = SIMD2(mix(-5, 9, turn(P.hue * 2.3 + P.pattern * 0.9)), mix(-7, 5, turn(gene(.markHue, 0.3) * 1.7 + P.bend))); notes = P.pattern + P.bend > 0.55 ? 3 : 2; pace = mix(0.15, 0.42, smooth(0.25, 1.4, P.S)) * (1 + 0.25 * aged)
        flutter = mix(7, 24, clamp(0.3 + 0.7 * airy - 0.4 * P.heavy)); trembles = clamp(0.1 + 0.4 * airy + 0.35 * aged + 0.15 * young)
    }
}
extension Grown {
    public var voice: Voice { Voice(plan) }
    /// What of its body a recorded voice is chosen by (app/Core, Sounds/Voices.swift).
    public var throat: Throat { let body = plan.len[..<plan.NT].reduce(0, +), neck = plan.len[plan.NT...].reduce(0, +); return Throat(size: max(0.05, 0.3 * plan.S / 0.352), neck: clamp(neck / max(1e-6, body)), mouth: clamp(plan.mouth?.width ?? 0.1), age: 0.04 + 0.48 * (1 - plan.age.young) + 0.36 * plan.age.aged) }
    /// What a hand feels that goes over it.
    public var hide: Hide { let l = plan.pool[plan.parts]; return l.contains { $0.plate && $0.region == .back } ? .plates : plan.coat >= 0.18 || plan.age.young > 0.5 ? .fur : l.contains { $0.sheet && $0.down > 0.25 } ? .feathers : .skin }
}
/// size: in metres, as Pip has 0.3. neck: how long it is beside its trunk. mouth: how wide it is. age: 0 as it hatches, half of 1 when it is grown, 1 when it is old. Each but the first 0 to 1.
public struct Throat: Sendable, Equatable { public var size, neck, mouth, age: Double; public init(size: Double, neck: Double, mouth: Double, age: Double) { self.size = size; self.neck = neck; self.mouth = mouth; self.age = age } }
public enum Hide: Sendable { case fur, feathers, plates, skin }

/// Plays what is said. It asks for no memory and waits for nobody while it renders, so it can live where sound must not be late.
public struct Speaker: Sendable {
    /// One sound that begins and ends, in seconds and in parts of its voice: when, how long, from which pitch over which to which; how loud, how quickly it is there, how soon it goes;
    /// how far its mouth is open at first and at last; how much breath, rattle and trembling there is besides its own.
    private struct Note: Sendable { var at = 0.0, long = 0.1, from = 1.0, over = 1.0, to = 1.0, loud = 0.0, rise = 0.02, fall = 0.06, open = 0.3, shuts = 0.3, breath = 0.0, rough = 0.0, trembles = 0.0, tone = 1.0, beat = 0.0 }
    private struct Band: Sendable {
        var low = 0.0, band = 0.0
        /// What is near one pitch. f may not get so high that it runs away.
        mutating func step(_ x: Double, _ f: Double, _ q: Double) -> Double { low += f * band; let high = x - low - q * band; band += f * high; return band }
        static func most(_ f: Double, _ q: Double) -> Double { min(f, 1.2, 0.85 * ((q * q + 4).squareRoot() - q)) }
    }
    private struct Throat: Sendable {
        var on = false, voice: Voice?, notes = [Note](repeating: Note(), count: Speaker.most), count = 0, t = 0.0, long = 0.0, loud = 0.0, right = 0.5
        var phase = 0.0, slow = 0.0, shake = 0.0, drift = 0.0, hiss = 0.0, b = (Band(), Band(), Band()), f = SIMD3<Double>.zero, now = Note(), gain = 0.0, rest = 0.0
    }
    private static let most = 9, throats = 6
    private let rate: Double
    private var all = [Throat](repeating: Throat(), count: throats), dice: UInt64, tick = 0
    /// How loud all of it is.
    public var loud = 1.0

    public init(rate: Double, seed: UInt64 = 1) { self.rate = rate; dice = 0x2545_f491_4f6c_dd1d ^ (seed &* 0x9e37_79b9_7f4a_7c15); if dice == 0 { dice = 1 } }
    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }
    private mutating func chance(_ a: Double, _ b: Double) -> Double { a + (b - a) * chance() }
    /// Whether anybody is still saying something.
    public var speaks: Bool { all.contains { $0.on } }

    /// Somebody says something. loud: 1 is as loud as it does that; right: where they are, 0 to 1. What they said before they don't say to the end.
    public mutating func say(_ what: Saying, by v: Voice, loud: Double = 1, right: Double = 0.5) {
        // A free throat, or the one that is nearly done.
        var k = 0, best = -1.0; for i in all.indices { let free = all[i].on ? all[i].t / max(1e-6, all[i].long) : 2; if free > best { best = free; k = i } }
        all[k].on = true; all[k].voice = v; all[k].count = 0; all[k].t = 0; all[k].loud = loud; all[k].right = min(max(right, 0), 1); all[k].phase = 0; all[k].gain = 0; all[k].hiss = 0; all[k].b = (Band(), Band(), Band()); all[k].drift = 0; all[k].rest = 0; write(what, v, k)
        var end = 0.0; for i in 0..<all[k].count { end = max(end, all[k].notes[i].at + all[k].notes[i].long) }; all[k].long = end + 0.05
    }
    private mutating func note(_ k: Int, _ n: Note) { let i = all[k].count; if i < Self.most { all[k].notes[i] = n; all[k].count = i + 1 } }

    /// Each of them has its own way through time, which is what one knows it by. Nothing is ever quite the same twice.
    private mutating func write(_ what: Saying, _ v: Voice, _ k: Int) {
        func half(_ x: Double) -> Double { pow(2, x / 12) }; let p = v.pace, a = chance(0.97, 1.03), b = chance(0.9, 1.12), small = min(1, 300 / v.pitch)
        switch what {
        case .call: // up, and then hanging there. One knows it again by its steps
            var x = a; for i in 0..<v.notes { let last = i == v.notes - 1, next = x * half(i == 0 ? v.steps.x : v.steps.y); note(k, Note(at: Double(i) * p * 1.12, long: last ? p * 2.3 * b : p, from: x * 0.94, over: x * 1.04, to: last ? x * 0.9 : x, loud: 1, rise: 0.02, fall: last ? p * 1.3 : 0.04, open: 0.35, shuts: last ? 0.9 : 0.6)); x = next }
        case .chirp: note(k, Note(long: 0.07 + 0.25 * p, from: 1.25 * a, over: 1.5 * a, to: 1.35 * a, loud: 0.55, rise: 0.008, fall: 0.05, open: 0.2, shuts: 0.45)); if chance() < 0.4 { note(k, Note(at: 0.11 + 0.35 * p, long: 0.06 + 0.2 * p, from: 1.4 * b, over: 1.55 * b, to: 1.3 * b, loud: 0.4, rise: 0.008, fall: 0.05, open: 0.25, shuts: 0.3)) }
        case .ask: note(k, Note(long: 0.16 + 0.5 * p, from: 0.95 * a, over: 1.0 * a, to: 1.6 * a, loud: 0.6, rise: 0.03, fall: 0.05, open: 0.15, shuts: 0.55))
        case .greet: for i in 0..<3 { note(k, Note(at: Double(i) * (0.09 + 0.55 * p), long: 0.08 + 0.5 * p, from: (1.1 + 0.12 * Double(i)) * a, over: (1.45 + 0.15 * Double(i)) * a, to: 1.15 * a, loud: 0.8, rise: 0.015, fall: 0.05, open: 0.3, shuts: 0.8)) }
        case .purr: // in, and out, and both rattle slowly
            let long = mix(0.55, 1.05, small); for i in 0..<2 { note(k, Note(at: Double(i) * long * 1.02, long: long, from: (i == 0 ? 0.52 : 0.47) * a, over: 0.5 * a, to: 0.48 * a, loud: i == 0 ? 0.3 : 0.38, rise: 0.12, fall: 0.18, open: 0.05, shuts: 0.1, breath: 0.25, rough: 0.2, beat: mix(19, 28, chance()))) }
        case .hum: note(k, Note(long: 0.5 + p, from: 0.8 * a, over: 0.86 * a, to: 0.74 * a, loud: 0.4, rise: 0.09, fall: 0.25, open: 0, shuts: 0.05)); note(k, Note(at: 0.56 + p, long: 0.4 + p, from: 0.74 * a, over: 0.9 * a, to: 0.84 * a, loud: 0.34, rise: 0.06, fall: 0.25, open: 0, shuts: 0.08))
        case .laugh: let n = 4 + Int(chance() * 3); for i in 0..<n { let x = a * (1.5 - 0.07 * Double(i)) * chance(0.95, 1.05); note(k, Note(at: Double(i) * (0.075 + 0.3 * p), long: 0.05 + 0.22 * p, from: x * 1.1, over: x, to: x * 0.85, loud: 0.7 - 0.06 * Double(i), rise: 0.008, fall: 0.04, open: 0.5, shuts: 0.7, breath: 0.15)) }
        case .sigh: note(k, Note(long: 0.5 + 1.1 * p, from: 1.0 * a, over: 0.85 * a, to: 0.6 * a, loud: 0.34, rise: 0.08, fall: 0.3 + 0.4 * p, open: 0.5, shuts: 0.15, breath: 0.65, tone: 0.35))
        case .yawn: note(k, Note(long: 0.9 + 1.5 * p, from: 0.8 * a, over: 1.35 * a, to: 0.55 * a, loud: 0.45, rise: 0.25, fall: 0.4, open: 0.2, shuts: 1, breath: 0.35, tone: 0.7)); note(k, Note(at: 0.95 + 1.5 * p, long: 0.2, from: 0.6 * a, over: 0.6 * a, to: 0.5 * a, loud: 0.2, rise: 0.03, fall: 0.12, open: 0.2, shuts: 0, breath: 0.3))
        case .snore: note(k, Note(long: 0.7 + 1.4 * p, from: 0.42 * a, over: 0.46 * a, to: 0.44 * a, loud: 0.2 + 0.14 * small, rise: 0.25, fall: 0.3, open: 0.25, shuts: 0.3, breath: 0.6, rough: 0.35, tone: 0.5, beat: 15 + 10 * small)); note(k, Note(at: 1 + 1.9 * p, long: 0.7 + 1.4 * p, loud: 0.13, rise: 0.15, fall: 0.5, open: 0.5, shuts: 0.2, breath: 1, tone: 0))
        case .whimper: for i in 0..<(2 + Int(chance() * 2)) { let x = a * chance(1.35, 1.6); note(k, Note(at: Double(i) * (0.24 + 0.5 * p), long: 0.17 + 0.45 * p, from: x, over: x * 1.08, to: x * 0.72, loud: 0.36 - 0.05 * Double(i), rise: 0.05, fall: 0.1, open: 0.05, shuts: 0.15, breath: 0.2, trembles: 0.6)) }
        case .grumble: note(k, Note(long: 0.3 + 0.9 * p, from: 0.72 * a, over: 0.6 * a, to: 0.5 * a, loud: 0.5, rise: 0.04, fall: 0.12, open: 0.1, shuts: 0.25, rough: 0.45)); note(k, Note(at: 0.34 + 0.95 * p, long: 0.14 + 0.4 * p, from: 0.6 * a, over: 0.55 * a, to: 0.45 * a, loud: 0.4, rise: 0.02, fall: 0.1, open: 0.15, shuts: 0.05, rough: 0.5))
        case .growl: note(k, Note(long: 0.9 + 1.2 * p, from: 0.4 * a, over: 0.5 * a, to: 0.45 * a, loud: 0.7, rise: 0.2, fall: 0.2, open: 0.15, shuts: 0.4, breath: 0.15, rough: 0.9, beat: 30))
        case .snap: note(k, Note(long: 0.12 + 0.25 * p, from: 1.3 * a, over: 1.5 * a, to: 0.7 * a, loud: 1, rise: 0.004, fall: 0.06, open: 1, shuts: 0.1, breath: 0.2, rough: 0.7)); note(k, Note(at: 0.13 + 0.25 * p, long: 0.03, loud: 0.8, rise: 0.001, fall: 0.025, open: 0.4, shuts: 0.4, breath: 1, tone: 0))
        case .yuck: note(k, Note(long: 0.16 + 0.4 * p, from: 1.1 * a, over: 1.25 * a, to: 0.7 * a, loud: 0.6, rise: 0.01, fall: 0.05, open: 0.9, shuts: 0.7, rough: 0.35)); note(k, Note(at: 0.2 + 0.45 * p, long: 0.3 + 0.5 * p, from: 0.75 * a, over: 0.7 * a, to: 0.6 * a, loud: 0.5, rise: 0.01, fall: 0.12, open: 1, shuts: 0.8, breath: 0.45, rough: 0.4, beat: 21))
        case .sneeze: for i in 0..<2 { note(k, Note(at: Double(i) * 0.2, long: 0.13, from: (1 + 0.25 * Double(i)) * a, over: (1.25 + 0.25 * Double(i)) * a, to: (1.35 + 0.25 * Double(i)) * a, loud: 0.3, rise: 0.05, fall: 0.03, open: 0.4, shuts: 0.6, breath: 0.6, tone: 0.5)) }; note(k, Note(at: 0.5, long: 0.16 + 0.3 * p, from: 1.9 * a, over: 1.3 * a, to: 0.8 * a, loud: 1, rise: 0.003, fall: 0.1 + 0.2 * p, open: 0.8, shuts: 0.15, breath: 0.85, tone: 0.45))
        case .bite: note(k, Note(long: 0.035, loud: 0.9, rise: 0.0015, fall: 0.03, open: 0.9, shuts: 0.5, breath: 1, tone: 0)); note(k, Note(at: 0.03, long: 0.05, loud: 0.6, rise: 0.003, fall: 0.04, open: 0.3, shuts: 0.1, breath: 1, tone: 0, beat: 90))
        case .chew: note(k, Note(long: 0.07 + 0.12 * p, loud: 0.55, rise: 0.012, fall: 0.06, open: 0.15, shuts: 0.5, breath: 1, tone: 0, beat: 60))
        case .swallow: note(k, Note(long: 0.09 + 0.15 * p, from: 0.9 * a, over: 0.6 * a, to: 1.1 * a, loud: 0.3, rise: 0.015, fall: 0.05, open: 0, shuts: 0.3, tone: 0.8))
        }
    }

    /// The next n samples for each ear, on top of what is there already.
    public mutating func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int) {
        let dt = 1 / rate, turn = 2 * .pi * dt, deep = 1 - exp(-turn * 110)
        for k in all.indices where all[k].on {
            guard let v = all[k].voice else { all[k].on = false; continue }; let l = (1 - all[k].right).squareRoot(), r = all[k].right.squareRoot(), much = all[k].loud * loud * 0.42; var o = all[k]
            for i in 0..<n {
                // A few hundred times a second: which note it is at, and where its mouth is.
                if i & 15 == 0 || o.t == 0 {
                    var q = Note(), on = false; for j in 0..<o.count where o.t >= o.notes[j].at && o.t < o.notes[j].at + o.notes[j].long { q = o.notes[j]; on = true }
                    if !on { q = o.now; q.loud = 0 }; o.now = q; let u = on ? (o.t - q.at) / q.long : 1, open = q.open + (q.shuts - q.open) * sin(.pi * 0.5 * min(1, u * 1.4)), e = 0.55 + 0.9 * open
                    o.f = SIMD3(Band.most(turn * v.mouth.x * e, 0.32), Band.most(turn * v.mouth.y * (0.85 + 0.3 * open), 0.22), Band.most(turn * v.mouth.z, 0.2)); o.drift += (chance() * 2 - 1 - o.drift) * 0.25
                }
                let q = o.now, s = o.t - q.at, u = min(1, max(0, s / q.long)), gone = q.long - s; o.t += dt
                // How loud: there quickly, and gone softly, never with a click.
                let to = q.loud * min(1, s / max(0.0012, q.rise)) * min(1, max(0, gone / max(0.0015, q.fall))); o.gain += (to - o.gain) * min(1, dt * 1400); let white = chance() * 2 - 1
                // Its pitch goes over one place to another, trembles, and is never quite steady.
                let way = u < 0.5 ? q.from + (q.over - q.from) * sin(.pi * u) : q.over + (q.to - q.over) * (1 - cos(.pi * (u - 0.5))), shakes = (v.trembles + q.trembles) * 0.035, rattle = min(1, v.rough + q.rough)
                o.shake += turn * v.flutter; if o.shake > 2 * .pi { o.shake -= 2 * .pi }; let hz = min(rate * 0.22, v.pitch * way * (1 + shakes * sin(o.shake) + (0.006 + 0.03 * rattle) * o.drift))
                o.phase += turn * hz; if o.phase > 4 * .pi { o.phase -= 4 * .pi }
                // A throat: the sharper it shuts, the more other tones there are, and a deep one has many, or a phone would say nothing of it. Rough is every second beat another one.
                let edge = (0.5 + 1.5 * min(1, v.edge + 0.5 * q.rough)) * (1 + 2.6 * min(1, max(0, (420 - hz) / 300))) * min(1, rate * 0.11 / max(1, hz)), sub = 1 + 0.55 * rattle * sin(o.phase * 0.5), tone = sin(o.phase + edge * sin(o.phase)) * sub
                var beat = 1.0; if q.beat > 0 { o.slow += turn * q.beat; if o.slow > 2 * .pi { o.slow -= 2 * .pi }; let c = 0.5 + 0.5 * sin(o.slow); beat = 0.25 + 0.75 * c * c }
                o.hiss += (white - o.hiss) * 0.6; let air = min(1, v.breath * 0.5 + q.breath), x = (tone * q.tone * (1 - 0.55 * air) + (white - o.hiss * 0.5) * air * 0.9) * o.gain * beat
                // And its mouth.
                let y = o.b.0.step(x, o.f.x, 0.32) * 0.5 + o.b.1.step(x, o.f.y, 0.22) * 0.24 + o.b.2.step(x, o.f.z, 0.2) * 0.13 + x * 0.16, z = y * much, soft = z / (1 + abs(z)); o.rest += (soft - o.rest) * deep; let out = soft - o.rest // what is so low is no sound, only a thump
                left[i] += Float(out * l * 1.3); right[i] += Float(out * r * 1.3)
                if o.t > o.long { o.on = false; break }
            }
            all[k] = o
        }
    }
    /// All of one sound, for one ear: to look at, or to keep.
    public static func samples(_ what: Saying, of v: Voice, rate: Double = 48000, seed: UInt64 = 1) -> [Float] {
        var s = Speaker(rate: rate, seed: seed), l = [Float](repeating: 0, count: Int(rate * 8)), r = l, n = 0; s.say(what, by: v)
        l.withUnsafeMutableBufferPointer { a in r.withUnsafeMutableBufferPointer { b in while s.speaks, n + 480 <= a.count { s.render(a.baseAddress! + n, b.baseAddress! + n, 480); n += 480 } } }; return Array(l[..<n])
    }
}

// ---- When they speak ----

/// What somebody is about to say, and what it has just done that one hears.
struct Talk: Sendable { var due = 1.0, yawns = false, swells = false, looks = false, stage = 0 }

extension Heard {
    /// What of it comes out of its mouth. Nil for feet, splashes and the like.
    public var saying: Saying? { switch self { case .says(let s): s; case .sigh: .sigh; case .sneeze: .sneeze; case .call: .call; case .bite: .bite; case .chew: .chew; case .swallow: .swallow; case .snap: .snap; case .touch, .breath, .inhales, .bound, .step, .thump, .splash, .scrape: nil } }
}

extension Beast {
    /// Not often, for who talks all the time isn't listened to. Only whoever is stroked goes on and on.
    mutating func talk(_ c: Cue, _ now: Now, idles: Bool) {
        var k = performing.talk, out: Saying?; let feel = now.feel, hurts = max(feel[.cowering], feel[.shivering], feel[.injury] * 0.8, feel[.queasy] * 0.8), began = k.stage != performing.stage && performing.s < 0.5; defer { performing.talk = k }; func chance(_ a: Double, _ b: Double) -> Double { performing.chance.next(a, b) }
        k.due -= c.dt; k.stage = performing.stage; if feel[.listless] > 0.5 { return } // it has no strength for that
        // A mouth wide open and shut eyes are a yawn, and a chest that swells before somebody is a warning.
        let wide = (c.open ?? 0) > 0.85 && (c.shut ?? 0) > 0.75 && c.p.action != "Action_GiveMedicine" && c.p.action != "Action_CallOut" && c.p.action != "Action_AnswerTheSky", swells = c.chest > 0.5 && c.p.action == "Action_Quarrel"
        if wide && !k.yawns { out = .yawn; k.due = max(k.due, 3) } else if swells && !k.swells { out = .growl }; k.yawns = wide; k.swells = swells
        if out == nil, !idles { switch c.p.action {
            case "Action_Feed" where c.p.declined, "Action_Cuddle" where c.p.declined, "Action_BrushCoat" where c.p.declined: if k.due <= 0 { out = .grumble; k.due = chance(5, 9) }
            case "Action_Cuddle", "Action_BrushCoat": if k.due <= 0, (c.smile ?? 0) > 0.6 { out = .purr; k.due = chance(2, 2.5) }
            case "Action_HoldClose": if k.due <= 0 { let calm = performing.total > 9; out = calm ? .purr : .whimper; k.due = calm ? chance(3, 5) : chance(2, 4) }
            case "Action_GiveMedicine": if began, performing.stage == 3 { out = .yuck }
            case "Action_Romp", "Action_ChaseTogether", "Action_PlayCatch", "Action_Hop", "Action_BatheInRain", "Action_Tumble": if k.due <= 0, c.m.tired < 0.7 { out = .laugh; k.due = mix(chance(8, 14), chance(3, 7), c.m.eager) }
            case "Action_RunToMeet", "Action_GreetGuest", "Action_Praise": if k.due <= 0 { out = c.m.wary > 0.6 ? .ask : .greet; k.due = chance(4, 8) }
            case "Action_Sleep", "Action_Nap": if k.due <= 0, (c.shut ?? 0) > 0.9 { out = .snore; k.due = mix(chance(9, 20), chance(5, 7), rig.P.heavy) }
            case "Action_Investigate", "Action_TurnItsHead", "Action_RaiseHand": if k.due <= 0 { out = c.m.wary > 0.6 ? nil : .ask; k.due = chance(6, 12) }
            case "Action_SnuggleUp", "Action_Bask", "Action_BuildNest", "Action_LieAbout", "Action_PromiseEachOther", "Action_WrapUp": if k.due <= 0, performing.total > 5 { out = .hum; k.due = chance(9, 18) }
            default: break } }
        // While nothing happens: a word to you, if it trusts you.
        if out == nil, idles, let T = now.temper { let on = performing.being.onYou; if on, !k.looks, k.due <= 0, T.trusting > 0.55, feel.stillness < 0.3, chance(0, 1) < 0.35 { out = T.lively > 0.5 ? (chance(0, 1) < 0.5 ? .chirp : .ask) : .hum; k.due = chance(10, 22) }; k.looks = on }
        if out == nil, hurts > 0.5, k.due <= 0 { out = .whimper; k.due = chance(5, 10) }
        if let out { performing.happened.append(.says(out)) }
    }
}
