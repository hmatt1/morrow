// Rain, snow and thunder, which come to every country and sound different in each: over what Bed.swift or Soundscape.swift plays there, and made of nothing but
// numbers like those. What a country makes of its weather is a list here, as `Climate` in Kit/Weather.swift says what one sees of it. The warm rain of the
// terraces and of the desert is a country's own happening and in its recipe.
import Foundation

struct Sky: Sendable {
    /// Noise near one pitch, as loud as it rains. bright: with all that hisses. breathes: how much it comes and goes by itself.
    struct Fall: Sendable { var pitch: Double, wide = 1.2, loud: Double, bright = false, breathes = 0.15 }
    /// Single drops: how many a second when it pours, their pitch and how far that varies, which way it goes within a drop, and how long one is.
    struct Drops: Sendable { var often = 0.0, pitch = 900.0, about = 0.4, to = 0.7, long = 0.05, loud = 0.0 }
    /// pitch: how dark. crack: how near it is, 0 to 1. rolls: how often it comes back, over how many seconds. after: how long behind the light.
    struct Thunder: Sendable { var loud = 0.3, pitch = 330.0, crack = 0.35, rolls = 4, long = 4.5, after: ClosedRange<Double> = 0.7...2.6 }
    var falls: [Fall] = [], drops = Drops(), thunder = Thunder()

    /// In the order of `Soundscape.place`.
    static let all: [Sky] = [wind] + Recipe.all.map { r in ["tide": tide, "marsh": marsh, "canyon": canyon, "snow": snow, "wood": wood, "heath": heath, "rain": rain, "bones": bones, "high": high][r.id] ?? wind }

    /// Into grass, which takes the edge off it.
    static let wind = Sky(falls: [.init(pitch: 1500, loud: 0.19), .init(pitch: 3900, wide: 1.4, loud: 0.02, bright: true)], drops: .init(often: 9, pitch: 1300, long: 0.03, loud: 0.012))
    /// On wet sand and on the sea, wider than one can see. Thunder comes over the water and has far to go.
    static let tide = Sky(falls: [.init(pitch: 1900, wide: 1.3, loud: 0.14), .init(pitch: 5200, wide: 1.5, loud: 0.022, bright: true)], drops: .init(often: 12, pitch: 1500, about: 0.5, to: 1.5, long: 0.035, loud: 0.014), thunder: .init(pitch: 290, crack: 0.2, rolls: 5, long: 6.5, after: 1.2...3.4))
    /// On still water: every drop says something.
    static let marsh = Sky(falls: [.init(pitch: 1150, loud: 0.09), .init(pitch: 3100, wide: 1.4, loud: 0.01, bright: true)], drops: .init(often: 22, pitch: 800, about: 0.5, to: 1.7, long: 0.07, loud: 0.026), thunder: .init(pitch: 300))
    /// One hears it high above and it never gets there. Thunder goes from wall to wall, and for a long time.
    static let canyon = Sky(falls: [.init(pitch: 2300, wide: 0.9, loud: 0.1, breathes: 0.5), .init(pitch: 4800, wide: 1.4, loud: 0.01, bright: true, breathes: 0.5)], thunder: .init(loud: 0.34, pitch: 360, crack: 0.6, rolls: 6, long: 8.5))
    /// Snow is heard by what one doesn't hear any more.
    static let snow = Sky()
    /// A roar in the roof, very high up, and below it only what leaves let go of, which is heavy.
    static let wood = Sky(falls: [.init(pitch: 760, wide: 1, loud: 0.17, breathes: 0.35), .init(pitch: 2300, wide: 1.3, loud: 0.01, bright: true, breathes: 0.35)], drops: .init(often: 7, pitch: 480, about: 0.35, to: 0.55, long: 0.07, loud: 0.045), thunder: .init(loud: 0.24, pitch: 260, crack: 0.05, rolls: 4, long: 5.5))
    /// It hisses where it lands, and is gone again.
    static let heath = Sky(falls: [.init(pitch: 1300, loud: 0.09), .init(pitch: 4300, wide: 1.5, loud: 0.05, bright: true, breathes: 0.45)], drops: .init(often: 10, pitch: 2600, to: 1.3, long: 0.05, loud: 0.012))
    /// Its rain it has of its own.
    static let rain = Sky(thunder: .init(pitch: 300, crack: 0.3, rolls: 5, long: 5.5))
    /// No drop with it: dry, near and short.
    static let bones = Sky(thunder: .init(loud: 0.3, pitch: 430, crack: 0.9, rolls: 3, long: 2.8, after: 0.4...1.8))
    /// It goes on below, and somebody seems to be moving something heavy there.
    static let high = Sky(thunder: .init(loud: 0.22, pitch: 235, crack: 0, rolls: 5, long: 6.5))
}

struct Skies: Sendable {
    /// How much of whoever sings falls silent in the rain.
    static let hush = 0.85
    private struct Band: Sendable {
        var low = 0.0, band = 0.0
        mutating func step(_ x: Double, _ f: Double, _ q: Double) -> Double { low += f * band; let high = x - low - q * band; band += f * high; return band }
        /// As in Bed.swift: higher than that it would run away.
        static func most(_ f: Double, _ q: Double) -> Double { min(f, 1.2, 0.85 * ((q * q + 4).squareRoot() - q)) }
    }
    private struct Ear: Sendable { var falls = (Band(), Band()), roll = Band(), under = Band(), crack = Band(), dull = 0.0, deep = 0.0 }
    private struct Drop: Sendable { var on = false, age = 0.0, long = 1.0, phase = 0.0, step = 0.0, glide = 1.0, loud = 0.0, right = 0.5 }
    private struct Roll: Sendable { var at = 0.0, rise = 0.1, long = 1.0, loud = 0.0 }
    private static let most = 10, rolls = 6

    /// Rain and its drops. Without them there is only thunder (Soundscape.swift).
    var beds = false
    private let rate: Double, all = Sky.all
    private var ears = (Ear(), Ear()), dice: UInt64 = 0x51_7cc1_b727_220a, t = 0.0, tick = 0, place = 0, loud = 0.0, rain = 0.0, snow = 0.0
    /// How often there was lightning, or -1 until that has been said once: what was before one came isn't heard.
    private var claps = -1, next = 0.0, by = (1.0, 1.0), f = (0.1, 0.1)
    private var drop = [Drop](repeating: Drop(), count: most), free = 0
    /// When thunder began, in seconds of `t`, how long it goes on, how loud it is now, and in which way it leans.
    private var began = -99.0, over = 0.0, roll = [Roll](repeating: Roll(), count: rolls), now = 0.0, crack = 0.0, lean = 0.0, pitch = (0.05, 0.03, 0.2)

    init(rate: Double) { self.rate = rate }
    /// What is heard of rain and snow now, 0 to 1.
    var wet: Double { min(1, rain + snow * 0.8) }
    mutating func begin(_ p: Int) { place = min(max(p, 0), all.count - 1); claps = -1; rain = 0; snow = 0; loud = 0; began = -99; over = 0; for i in drop.indices { drop[i].on = false } }

    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }
    private mutating func chance(_ r: ClosedRange<Double>) -> Double { r.lowerBound + (r.upperBound - r.lowerBound) * chance() }

    /// Puts it over what is there already. It asks for no memory and waits for nobody, and where there is no weather it changes nothing.
    mutating func add(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int, _ own: Own, loud to: Double) {
        if claps < 0 { claps = own.claps; rain = own.rain; snow = own.snow } else if own.claps != claps { claps = own.claps; thunder(all[place].thunder) }
        let s = all[place], thunders = t < began + over; guard own.rain > 0.002 || rain > 0.002 || own.snow > 0.002 || snow > 0.002 || thunders || drop.contains(where: \.on) else { rain = 0; snow = 0; loud = to; t += Double(n) / rate; return }
        let ease = 1 - exp(-1 / (rate * 0.5)), fade = 1 - exp(-1 / (rate * 0.4)), c = s.falls.count, turn = 2 * .pi / rate
        for i in 0..<n {
            if tick & 31 == 0 { look(s, own, turn) }; tick &+= 1; t += 1 / rate; rain += (own.rain - rain) * ease; snow += (own.snow - snow) * ease; loud += (to - loud) * fade
            let x = chance() * 2 - 1, y = chance() * 2 - 1, both = chance() * 2 - 1
            func ear(_ e: inout Ear, _ own: Double, _ side: Double) -> Double {
                let white = own * 0.75 + both * 0.35; e.dull += (white - e.dull) * 0.14; e.deep += (e.dull - e.deep) * 0.028; let soft = e.dull - e.deep; var o = 0.0
                if beds, c > 0, rain > 0.002 { o += e.falls.0.step(s.falls[0].bright ? white : soft, f.0, s.falls[0].wide) * s.falls[0].loud * rain * by.0 }; if beds, c > 1, rain > 0.002 { o += e.falls.1.step(s.falls[1].bright ? white : soft, f.1, s.falls[1].wide) * s.falls[1].loud * rain * by.1 }
                if now > 1e-5 { o += (e.roll.step(soft, pitch.0, 0.55) * 1.5 + e.under.step(soft, pitch.1, 0.7) * 1.2) * now * (1 + side * lean) }; if crack > 1e-5 { o += e.crack.step(white, pitch.2, 0.9) * crack * (1 + side * lean) }
                return o
            }
            var l = ear(&ears.0, x, -1), r = ear(&ears.1, y, 1)
            for k in drop.indices where drop[k].on {
                let d = drop[k], left = 1 - d.age / d.long, v = sin(d.phase) * d.loud * min(1, d.age / (rate * 0.0015)) * left * left; l += v * (1 - d.right); r += v * d.right
                drop[k].age += 1; drop[k].phase += d.step; if drop[k].phase > 2 * .pi { drop[k].phase -= 2 * .pi }; drop[k].step *= d.glide; if drop[k].age >= d.long { drop[k].on = false }
            }
            // It only takes the room that is left, so that both together never crackle.
            l *= loud; r *= loud; let a = Double(left[i]), b = Double(right[i]); left[i] = Float(a + l / (1 + abs(l)) * (1 - abs(a))); right[i] = Float(b + r / (1 + abs(r)) * (1 - abs(b)))
        }
    }

    /// A thousand times a second or so: what is slow.
    private mutating func look(_ s: Sky, _ own: Own, _ turn: Double) {
        func breath(_ f: Sky.Fall, _ k: Double) -> Double { 1 - f.breathes + f.breathes * (0.5 + 0.3 * sin(t * 0.61 + k) + 0.2 * sin(t * 1.43 + k * 3)) * 2 }
        if s.falls.count > 0 { by.0 = breath(s.falls[0], 0); f.0 = Band.most(turn * s.falls[0].pitch * (0.92 + 0.12 * rain), s.falls[0].wide) }; if s.falls.count > 1 { by.1 = breath(s.falls[1], 2); f.1 = Band.most(turn * s.falls[1].pitch, s.falls[1].wide) }
        if beds, s.drops.often > 0, rain > 0.05, t > next {
            next = t - log(max(1e-4, chance())) / (s.drops.often * rain); let d = s.drops, long = max(8, d.long * (0.7 + 0.6 * chance()) * rate), p = d.pitch * (1 + d.about * (chance() * 2 - 1))
            drop[free] = Drop(on: true, age: 0, long: long, phase: 0, step: min(2, turn * p), glide: pow(d.to, 1 / long), loud: d.loud * (0.4 + 0.6 * chance()), right: 0.1 + 0.8 * chance()); free = (free + 1) % Self.most
        }
        now = 0; crack = 0; guard t < began + over, t > began else { return }; let a = t - began
        for q in roll where q.loud > 0 && a > q.at { let u = a - q.at; now += q.loud * min(1, u / q.rise) * exp(-max(0, u - q.rise) / q.long) }
        now *= smooth(over, over - 1, a) * (0.8 + 0.2 * sin(t * 11) * sin(t * 4.7)); crack = roll[0].loud * s.thunder.crack * min(1, a / 0.006) * exp(-a / 0.11) * 0.8
    }
    private mutating func thunder(_ s: Sky.Thunder) {
        began = t + chance(s.after); over = s.long + 1.5; lean = chance(-0.6...0.6); let p = 2 * .pi * s.pitch / rate; pitch = (Band.most(p * chance(0.9...1.15), 0.55), Band.most(p * 0.62, 0.7), Band.most(p * 4.5, 0.9))
        for i in roll.indices { roll[i] = i < s.rolls ? Roll(at: i == 0 ? 0 : s.long * 0.8 * (Double(i) - 0.5 + 0.7 * chance()) / Double(s.rolls), rise: i == 0 ? 0.25 - 0.2 * s.crack : chance(0.12...0.5), long: s.long * chance(0.13...0.26), loud: s.loud * (i == 0 ? 1 : pow(0.82, Double(i)) * chance(0.5...1))) : Roll() }
    }
}
