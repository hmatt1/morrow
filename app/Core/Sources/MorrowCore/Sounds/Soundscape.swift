// What one hears in each country. Like Bed.swift, which stays Wind country's own, it is made of nothing but numbers, and goes by the same hour and the same
// wind. One instrument plays all countries: noise that is let through near some pitches, notes, insects, a hum, and what the land throws back. What a country
// takes of each is only a list (Recipes.swift), so a new one needs no new code here.
import Foundation

/// What only one country has to be heard of. much: how much of its happening there is now, 0 to 1: rain, cloud, lights, a wave of warmth. level: how high the
/// sea stands, 0 to 1. count: how often somebody has called; who did it last: 0 whoever lives there, 1 the echo, 2 the third voice.
public struct Own: Sendable, Equatable {
    public var much, level: Double, count, who: Int
    /// Weather, which comes to every country: how hard it rains and snows, 0 to 1, and how often the sky has turned light from lightning.
    public var rain = 0.0, snow = 0.0, claps = 0
    /// How much higher than others of its kind what it came down on sounds, and how loud, 0 to 1.
    public var note = 1.0, force = 1.0
    /// A finger: how often it has come down and on what the last time, on what it is now (`Turf.Kind`), and how much it brushes along there, 0 to 1.
    public var taps = 0, struck = 0, soil = 0, brush = 0.0
    public init(much: Double = 0, level: Double = 0.5, count: Int = 0, who: Int = 0) { self.much = much; self.level = level; self.count = count; self.who = who }
}
/// Scenery that has something to be heard. Whoever doesn't say so sounds as its list says, and nothing happens in it.
protocol Sounding { var sounds: Own { get } }

/// What the game says to the loudspeaker.
public struct Hearing: Sendable, Equatable {
    /// Which country: `Soundscape.place(id)`.
    public var place = 0, air = Bed.Air(), own = Own(), egg = EggHeard()
    /// How often we have whistled for somebody (Buttons.swift).
    public var whistles = 0
    public init() {}
}

public struct Soundscape: Sendable {
    public var hearing = Hearing()
    /// Wind, grass, water, rain, crickets, a hum: whatever goes on without an end. Nobody wants to hear that (the owner, January 1), so there are only single sounds of a place, and silence between them. New
    /// ones are being made; until they are there it can only be switched on by tests. The wind one sees has nothing to do with this.
    var beds = false { didSet { bed.beds = beds; skies.beds = beds } }

    /// 0 for Wind country, and for any that has no list: then it is the wind that is heard.
    public static func place(_ id: String) -> Int { (Recipe.all.firstIndex { $0.id == id } ?? -1) + 1 }

    // What sounds.

    /// A filter that lets through what is near one pitch, as in Bed.swift.
    private struct Band: Sendable {
        var low = 0.0, band = 0.0
        mutating func step(_ x: Double, _ f: Double, _ q: Double) -> Double { low += f * band; let high = x - low - q * band; band += f * high; return band }
        /// How high it may be set at most: from f * f + 2 * f * q = 4 on it runs away, and some headphones want so few samples a second that it would.
        static func most(_ f: Double, _ q: Double) -> Double { min(f, 1.2, 0.85 * ((q * q + 4).squareRoot() - q)) }
    }
    private struct Stream: Sendable { var l = Band(), r = Band(), loud = 0.0, to = 0.0, f = 0.05, lean = 0.0 }
    private struct Insect: Sendable { var loud = 0.0, to = 0.0, phase = 0.0 }
    /// One sound that begins and ends. wait and age in samples; the rest says how it changes from one to the next.
    private struct Note: Sendable {
        var on = false, wait = 0, age = 0, long = 1, rise = 1.0, loud = 0.0, fade = 1.0, step = 0.0, glide = 1.0, phase = 0.0, rough = 0.0, hiss = 0.0, beat = 0.0, beatStep = 0.0, right = 0.5, back = 0.0
    }
    private static let most = 40, streams = 6, insects = 5, tones = 6, singers = 8

    private let rate: Double, recipes = Recipe.all
    private var skies: Skies, fingers: Fingers
    private var bed: Bed, egg: EggSound, whistle: WhistleSound, dice: UInt64 = 0x2545_f491_4f6c_dd1d, t = 0.0, tick = 0
    /// Which one plays, how much of it, and how long it has been on its way out.
    private var playing = -1, loud = 0.0, leaving = 0.0
    /// Without beds nobody sings before that: after each sound of a place it is quiet for a while.
    private var quiet = 0.0
    private var now = Bed.Air(), much = 0.0, level = 0.5, calls = -1
    private var flow = [Stream](repeating: Stream(), count: streams), insect = [Insect](repeating: Insect(), count: insects), tone = [Double](repeating: 0, count: tones), hum = 0.0, humTo = 0.0
    private var notes = [Note](repeating: Note(), count: most), next = [Double](repeating: 0, count: singers), free = 0
    private var dullL = 0.0, dullR = 0.0, deepL = 0.0, deepR = 0.0, brushL = Band(), brushR = Band(), swish = 0.0, swishTo = 0.0, nextSwish = 0.0, slow = 0.5
    /// What comes back from the land: two ways of different length, each time a little duller.
    private var backL: [Double], backR: [Double], headL = 0, headR = 0, softL = 0.0, softR = 0.0

    public init(rate: Double) {
        self.rate = rate; bed = Bed(rate: rate); egg = EggSound(rate: rate); whistle = WhistleSound(rate: rate); skies = Skies(rate: rate); fingers = Fingers(rate: rate); let n = Int(rate * 1.3); backL = [Double](repeating: 0, count: n); backR = backL; now.loud = 0
    }

    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }
    private mutating func chance(_ r: ClosedRange<Double>) -> Double { r.lowerBound + (r.upperBound - r.lowerBound) * chance() }

    /// The next n samples for each ear. It asks for no memory and waits for nobody.
    public mutating func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int) {
        // From one country to another: the old one goes, and then the new one comes.
        let want = min(max(hearing.place, 0), recipes.count)
        if playing < 0 { playing = want; begin() }
        if want != playing { leaving += Double(n) / rate; if leaving > 1.5 { playing = want; leaving = 0; begin() } } else { leaving = 0 }
        let stays = want == playing ? hearing.air.loud : 0
        if playing == 0 { bed.air = hearing.air; bed.air.loud = stays; bed.air.light *= 1 - Skies.hush * skies.wet; bed.render(left, right, n) } else { play(recipes[playing - 1], left, right, n, stays) }
        skies.add(left, right, n, hearing.own, loud: stays); fingers.add(left, right, n, hearing.own, loud: stays)
        egg.render(left, right, n, hearing.egg, loud: stays); whistle.render(left, right, n, hearing.whistles, loud: stays)
    }
    private mutating func begin() {
        skies.begin(playing); loud = 0; calls = -1; hum = 0; for i in flow.indices { flow[i] = Stream() }; for i in insect.indices { insect[i].loud = 0 }; for i in notes.indices { notes[i].on = false }; for i in backL.indices { backL[i] = 0; backR[i] = 0 }
        guard playing > 0 else { return }; let s = recipes[playing - 1].singers; for i in 0..<min(s.count, Self.singers) { next[i] = t + chance() * s[i].every.upperBound * 0.5 }
    }

    private mutating func play(_ r: Recipe, _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int, _ stays: Double) {
        let fade = 1 - exp(-1 / (rate * 0.4)), ease = 1 - exp(-1 / (rate * 0.05)), turn = 2 * .pi / rate, streams = min(r.streams.count, Self.streams), insects = min(r.insects.count, Self.insects), tones = min(r.hum.count, Self.tones)
        let a = min(backL.count, max(1, Int(r.back.after.0 * rate))), b = min(backR.count, max(1, Int(r.back.after.1 * rate)))
        for i in 0..<n {
            if tick & 31 == 0 { look(r) }; tick &+= 1; t += 1 / rate; loud += (stays - loud) * fade
            let x = chance() * 2 - 1, y = chance() * 2 - 1, both = chance() * 2 - 1, white = (x * 0.7 + both * 0.5, y * 0.7 + both * 0.5)
            // A phone can't say anything below 200 Hz, so that is left out.
            dullL += (white.0 - dullL) * r.dull; deepL += (dullL - deepL) * 0.028; dullR += (white.1 - dullR) * r.dull; deepR += (dullR - deepR) * 0.028
            var l = 0.0, q = 0.0
            if beds { for k in 0..<streams {
                flow[k].loud += (flow[k].to - flow[k].loud) * ease; guard flow[k].loud > 1e-6 else { continue }
                let s = r.streams[k], u = s.bright ? white : (dullL - deepL, dullR - deepR), v = flow[k].f
                l += flow[k].l.step(u.0, v, s.wide) * flow[k].loud * (1 - flow[k].lean); q += flow[k].r.step(u.1, v * 0.97, s.wide) * flow[k].loud * (1 + flow[k].lean)
            }
            let g = now.grass * swish * r.brush.loud, p = Band.most(turn * r.brush.pitch * (0.85 + 0.3 * swish), r.brush.wide); l += brushL.step(white.0, p, r.brush.wide) * g; q += brushR.step(white.1, p * 0.97, r.brush.wide) * g }
            if beds { for k in 0..<insects {
                insect[k].loud += (insect[k].to - insect[k].loud) * ease * 4; guard insect[k].loud > 1e-6 else { continue }
                insect[k].phase += turn * r.insects[k].pitch; if insect[k].phase > 2 * .pi { insect[k].phase -= 2 * .pi }; let s = (sin(insect[k].phase) + 0.25 * sin(2 * insect[k].phase)) * insect[k].loud; l += s * (1 - r.insects[k].right); q += s * r.insects[k].right
            }
            hum += (humTo - hum) * ease * 0.2
            if hum > 1e-6 { for k in 0..<tones { tone[k] += turn * r.hum[k].pitch; if tone[k] > 2 * .pi { tone[k] -= 2 * .pi }; let s = sin(tone[k]) * r.hum[k].loud * hum; l += s; q += s * (k % 2 == 0 ? 1 : 0.6) } } }
            // Notes, and what of them comes back.
            var away = 0.0
            for k in 0..<Self.most where notes[k].on {
                if notes[k].wait > 0 { notes[k].wait -= 1; continue }
                let o = notes[k], left = 1 - Double(o.age) / Double(o.long); var s = sin(o.phase); if o.rough > 0 { s += o.rough * (0.6 * sin(2 * o.phase) + 0.5 * sin(3 * o.phase) + 0.35 * sin(5 * o.phase)) }; if o.hiss > 0 { s = s * (1 - o.hiss) + s * both * 1.6 * o.hiss + both * 0.5 * o.hiss }
                s *= o.loud * min(1, Double(o.age) / o.rise) * min(1, left * 8); if o.beatStep > 0 { let c = 0.5 + 0.5 * sin(o.beat); s *= c * c }
                l += s * (1 - o.right); q += s * o.right; away += s * o.back
                notes[k].age += 1; notes[k].loud *= o.fade; notes[k].phase += o.step; if notes[k].phase > 2 * .pi { notes[k].phase -= 2 * .pi }; notes[k].step *= o.glide; notes[k].beat += o.beatStep; if notes[k].age >= o.long || notes[k].loud < 1e-6 { notes[k].on = false }
            }
            if r.back.much > 0 {
                softL += (backL[headL] - softL) * r.back.dull; softR += (backR[headR] - softR) * r.back.dull; backL[headL] = away + softR * r.back.again; backR[headR] = away * 0.7 + softL * r.back.again
                headL = headL + 1 >= a ? 0 : headL + 1; headR = headR + 1 >= b ? 0 : headR + 1; l += (softL + softR * 0.25) * r.back.much; q += (softR + softL * 0.25) * r.back.much
            }
            // Soft at the top, so that nothing ever crackles.
            l *= loud * r.loud; q *= loud * r.loud; left[i] = Float(l / (1 + abs(l))); right[i] = Float(q / (1 + abs(q)))
        }
    }

    /// A thousand times a second or so: what the game has said, where all that is slow stands, and whose turn it is.
    private mutating func look(_ r: Recipe) {
        let dt = 32 / rate, k = 1 - exp(-dt / 0.18); func near(_ a: inout Double, _ b: Double, _ q: Double = 1) { a += (b - a) * min(1, k * q) }
        near(&now.wind, hearing.air.wind); near(&now.grass, min(1, hearing.air.grass), 2); near(&now.light, hearing.air.light); near(&much, hearing.own.much); near(&level, hearing.own.level, 0.3)
        let g = min(1.3, now.wind), day = min(max(now.light, 0), 1); slow = 0.5 + 0.26 * sin(t * 0.53) + 0.16 * sin(t * 0.21 + 2) + 0.06 * sin(t * 1.9 + 1)
        if t > nextSwish { swishTo = 0.25 + 0.75 * chance(); nextSwish = t + 0.05 + 0.16 * chance() }; swish += (swishTo - swish) * 0.06
        for i in 0..<min(r.streams.count, Self.streams) {
            let s = r.streams[i], wave = s.every > 0 ? Self.swell(t / s.every + Double(i) * 0.37 + 0.03 * sin(t * 0.17 + Double(i)), s.steep) : 1, by = 1 - s.deep + s.deep * wave, hour = s.night + (s.day - s.night) * day
            flow[i].to = max(0, (s.loud + s.wind * g * g * (0.4 + 1.2 * slow) + s.much * much + s.level * level)) * by * hour
            flow[i].f = Band.most(2 * .pi / rate * max(60, s.pitch * (1 + s.gust * g * slow + s.rise * wave)), s.wide); flow[i].lean = s.lean * (s.every > 0 ? sin(t / s.every * 2.3 + Double(i) * 2) : 1)
        }
        for i in 0..<min(r.insects.count, Self.insects) { // a few strokes, and then a rest
            let s = r.insects[i], c = (t * s.often + Double(i) * 0.31 + 0.1 * sin(t * 0.23 + Double(i) * 5)).truncatingRemainder(dividingBy: 1), sings = sin(t * s.rests + Double(i) * 1.7) > s.shy, stroke = c < s.part ? sin(.pi * c / s.part * Double(s.strokes)) : 0
            insect[i].to = sings ? s.loud * stroke * stroke * max(0, 1 - day * (1 - s.day)) * (1 - much * r.hushes) * (1 - Skies.hush * skies.wet) : 0
        }
        humTo = r.hum.isEmpty ? 0 : (r.humLoud.0 + r.humLoud.1 * much) * (0.75 + 0.25 * sin(t * 0.31) * sin(t * 0.113))
        for i in 0..<min(r.singers.count, Self.singers) where t > next[i] {
            let s = r.singers[i], much_ = s.much * much, hour = s.night + (s.day - s.night) * day, often = s.always * hour + much_; guard often > 0.05 else { next[i] = t + 0.2; continue } // not its hour: it waits, and is there at once when it is
            if !beds { if t < quiet { next[i] = quiet + 5 * chance(); continue }; quiet = t + 5 + 9 * chance() }
            next[i] = t + chance(s.every) / min(often, 4); if chance() < min(1, often * 1.5) { sing(s, hush: (1 - much * r.hushes * (s.much > 0 ? 0 : 1)) * (s.song.lives ? 1 - Skies.hush * skies.wet : 1)) }
        }
        if calls < 0 { calls = hearing.own.count }
        if hearing.own.count != calls { calls = hearing.own.count; if r.calls { call(hearing.own.who) } }
    }
    /// A wave that comes up quickly and runs out slowly, 0 to 1. steep: how much so.
    private static func swell(_ x: Double, _ steep: Double) -> Double { let p = x - x.rounded(.down), top = 0.5 - 0.35 * steep, k = p < top ? p / top : 1 - (p - top) / (1 - top); return k * k * (3 - 2 * k) }

    // Notes.

    /// after, long: seconds. loud: about 0.05 is a bird far off. fall: how much quieter it is at its end, in powers of e. to: the pitch it ends at.
    private mutating func note(after: Double = 0, _ from: Double, to: Double? = nil, long: Double, loud: Double, rise: Double = 0.006, fall: Double = 3, rough: Double = 0, hiss: Double = 0, beat: Double = 0, right: Double, back: Double = 0) {
        let n = max(2, Double(Int(long * rate))); var o = Note(); o.on = true; o.wait = Int(after * rate); o.long = Int(n); o.rise = max(1, rise * rate); o.loud = loud; o.fade = exp(-fall / n); o.step = 2 * .pi * min(from, rate * 0.45) / rate; o.glide = pow((to ?? from) / from, 1 / n)
        o.rough = rough; o.hiss = hiss; o.beatStep = 2 * .pi * beat / rate; o.right = right; o.back = back
        for _ in 0..<Self.most { free = (free + 1) % Self.most; if !notes[free].on { notes[free] = o; return } } // if all are busy, nobody misses this one
    }
    private mutating func sing(_ s: Recipe.Singer, hush: Double) {
        let p = s.pitch * (1 + s.about * (chance() * 2 - 1)), at = 0.12 + 0.76 * chance(), v = s.loud * (0.55 + 0.45 * chance()) * hush, e = s.back
        switch s.song {
        case .drip: note(p * 0.8, to: p * 1.5, long: 0.09 + 0.05 * chance(), loud: v, rise: 0.002, fall: 4, right: at, back: e); if chance() < 0.3 { note(after: 0.11 + 0.1 * chance(), p * 1.3, to: p * 2.1, long: 0.06, loud: v * 0.4, rise: 0.002, fall: 4, right: at, back: e) }
        case .bubble: note(p, to: p * (1.25 + 0.5 * chance()), long: 0.025 + 0.05 * chance(), loud: v, rise: 0.003, fall: 2.5, right: at, back: e)
        case .frog: let n = 2 + Int(chance() * 4); for i in 0..<n { note(after: Double(i) * 0.34, p, to: p * 0.86, long: 0.2, loud: v, rise: 0.02, fall: 0.8, rough: 0.9, beat: 38, right: at, back: e) }
        case .tap: note(p, to: p * 0.6, long: 0.045, loud: v, rise: 0.001, fall: 5, hiss: 0.45, right: at, back: e)
        case .crack: note(p * 2.4, to: p, long: 0.03, loud: v, rise: 0.0008, fall: 5, hiss: 0.7, right: at, back: e); note(after: 0.004, p, to: p * 0.93, long: 0.13, loud: v * 0.35, rise: 0.001, fall: 5, right: at, back: e); if chance() < 0.4 { note(after: 0.05 + 0.2 * chance(), p * 1.7, to: p * 1.2, long: 0.03, loud: v * 0.6, rise: 0.0008, fall: 5, hiss: 0.7, right: at, back: e) }
        case .ice: note(p * 6, to: p, long: 0.34, loud: v, rise: 0.001, fall: 3.5, hiss: 0.12, right: at, back: e); note(after: 0.02, p * 4.1, to: p * 0.8, long: 0.5, loud: v * 0.4, rise: 0.002, fall: 4, right: 1 - at, back: e)
        case .pebbles: var when = 0.0, gap = 0.3 + 0.15 * chance(), q = p; for i in 0..<9 { note(after: when, q, to: q * 0.8, long: 0.035, loud: v * pow(0.84, Double(i)), rise: 0.0008, fall: 5, hiss: 0.35, right: at, back: e); when += gap; gap *= 0.78 + 0.1 * chance(); q = p * (0.8 + 0.5 * chance()) }
        case .creak: for i in 0..<2 { note(after: Double(i) * (0.5 + 0.3 * chance()), p * (i == 0 ? 1 : 0.9), to: p * (i == 0 ? 1.22 : 1.02), long: 0.42, loud: v * (i == 0 ? 1 : 0.6), rise: 0.09, fall: 0.6, rough: 1, beat: 23, right: at, back: e) }
        case .knocks: let n = 9 + Int(chance() * 6); for i in 0..<n { note(after: Double(i) * 0.056, p, to: p * 0.75, long: 0.03, loud: v * (1 - 0.06 * Double(i)), rise: 0.0008, fall: 5, hiss: 0.25, right: at, back: e) }
        case .owl: note(p, to: p * 1.04, long: 0.34, loud: v, rise: 0.07, fall: 0.6, rough: 0.05, right: at, back: e); note(after: 0.75, p * 1.02, to: p * 0.93, long: 0.9, loud: v, rise: 0.09, fall: 1.2, rough: 0.05, beat: 0, right: at, back: e)
        case .flute: var when = 0.0; for i in 0..<(3 + Int(chance() * 3)) { let q = p * Self.steps[Int(chance() * 5) % 5], long = 0.16 + 0.34 * chance(); note(after: when, q, to: q * (i % 2 == 0 ? 1.03 : 0.95), long: long, loud: v, rise: 0.035, fall: 0.9, rough: 0.03, right: at, back: e); when += long + 0.04 + 0.1 * chance() }
        case .lark: var when = 0.0; for _ in 0..<(8 + Int(chance() * 8)) { let q = p * (0.85 + 0.5 * chance()), long = 0.05 + 0.09 * chance(); note(after: when, q, to: q * (0.82 + 0.4 * chance()), long: long, loud: v * (0.5 + 0.5 * chance()), rise: 0.012, fall: 1, beat: chance() < 0.3 ? 28 : 0, right: at, back: e); when += long + 0.015 + 0.04 * chance() }
        case .cry: note(p, to: p * 0.62, long: 0.55, loud: v, rise: 0.05, fall: 1, rough: 0.35, right: at, back: e); if chance() < 0.6 { note(after: 0.7, p * 0.96, to: p * 0.6, long: 0.45, loud: v * 0.7, rise: 0.05, fall: 1, rough: 0.35, right: at, back: e) }
        case .bee: let long = 2.2 + 2.5 * chance(); note(p * 1.03, to: p * 0.96, long: long, loud: v, rise: long * 0.4, fall: 0.8, rough: 0.9, right: at); note(p * 1.05, to: p * 0.95, long: long, loud: v * 0.5, rise: long * 0.5, fall: 0.5, rough: 0.7, right: 1 - at)
        case .glass: let q = p * Self.steps[Int(chance() * 5) % 5] * (chance() < 0.35 ? 2 : 1); note(q, long: 2.4, loud: v, rise: 0.25, fall: 3, right: at, back: e); note(q * 2.003, long: 1.5, loud: v * 0.25, rise: 0.3, fall: 3, right: 1 - at, back: e)
        }
    }
    /// Five notes that never quarrel, whichever of them come together.
    private static let steps = [1, 1.125, 1.25, 1.5, 1.6667]
    /// Two notes, as one calls across something: near by, from the other side, or from somewhere down the canyon.
    private mutating func call(_ who: Int) {
        switch who {
        case 0: note(620, to: 760, long: 0.16, loud: 0.17, rise: 0.025, fall: 0.5, rough: 0.22, right: 0.42, back: 0.5); note(after: 0.17, 800, to: 560, long: 0.34, loud: 0.19, rise: 0.02, fall: 1.2, rough: 0.2, right: 0.42, back: 0.6)
        case 1: note(600, to: 735, long: 0.18, loud: 0.05, rise: 0.05, fall: 0.5, rough: 0.05, right: 0.78, back: 0.8); note(after: 0.19, 775, to: 540, long: 0.4, loud: 0.055, rise: 0.05, fall: 1.2, rough: 0.04, right: 0.78, back: 0.9)
        default: note(310, to: 365, long: 0.5, loud: 0.05, rise: 0.16, fall: 0.4, rough: 0.12, right: 0.25, back: 1); note(after: 0.55, 380, to: 262, long: 1.3, loud: 0.06, rise: 0.15, fall: 1.4, rough: 0.12, right: 0.25, back: 1)
        }
    }
}
