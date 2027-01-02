// What a finger sounds like on the ground of a country and in its water (Kit/Finger.swift), over everything else that is heard there. Two things: coming down, and
// brushing along. Made of nothing but numbers, as all sounds are.
import Foundation

struct Fingers: Sendable {
    /// brush: noise near one pitch. grain: how much that crackles, 0 to 1. Coming down: a short noise of so many seconds, and a tone that goes from one pitch to
    /// another. twice: a second and higher one after that.
    private struct Feel: Sendable { var pitch: Double, wide = 1.1, brush: Double, grain: Double, hiss: Double, short: Double, from = 600.0, to = 400.0, long = 0.05, tone: Double, twice = false }
    /// In the order of `Turf.Kind`.
    private static let all: [Feel] = [
        Feel(pitch: 3100, brush: 0.30, grain: 0.35, hiss: 0.34, short: 0.07, from: 420, to: 260, long: 0.05, tone: 0.05), // grass
        Feel(pitch: 1250, brush: 0.30, grain: 0.15, hiss: 0.34, short: 0.05, from: 330, to: 230, long: 0.06, tone: 0.12), // moss
        Feel(pitch: 2300, brush: 0.34, grain: 0.95, hiss: 0.50, short: 0.09, from: 380, to: 250, long: 0.04, tone: 0.04), // snow
        Feel(pitch: 4300, wide: 1.4, brush: 0.16, grain: 0.5, hiss: 0.22, short: 0.06, from: 300, to: 220, long: 0.05, tone: 0.08), // sand
        Feel(pitch: 2100, brush: 0.16, grain: 0.7, hiss: 0.22, short: 0.018, from: 2100, to: 1700, long: 0.07, tone: 0.12), // stone
        Feel(pitch: 3600, brush: 0.16, grain: 1, hiss: 0.20, short: 0.03, from: 900, to: 640, long: 0.12, tone: 0.10), // embers
        Feel(pitch: 900, wide: 0.7, brush: 0.42, grain: 0.3, hiss: 0.05, short: 0.03, from: 620, to: 1250, long: 0.07, tone: 0.20, twice: true), // water
        Feel(pitch: 1700, wide: 0.9, brush: 0.30, grain: 0.1, hiss: 0.62, short: 0.16, from: 300, to: 200, long: 0.05, tone: 0.02), // a seed head that lets go
        Feel(pitch: 1500, wide: 0.8, brush: 0.16, grain: 0.7, hiss: 0.30, short: 0.025, from: 760, to: 610, long: 0.16, tone: 0.26), // a wall one knocks at
        Feel(pitch: 1150, wide: 0.9, brush: 0.30, grain: 0.15, hiss: 0.42, short: 0.26, from: 260, to: 190, long: 0.07, tone: 0.16), // a large leaf, and the water that comes off it
        Feel(pitch: 5200, wide: 1.4, brush: 0.02, grain: 0.1, hiss: 0.01, short: 0.05, from: 1046, to: 1047, long: 0.32, tone: 0.05, twice: true), // light
        Feel(pitch: 620, wide: 1.2, brush: 0.10, grain: 0, hiss: 0.55, short: 0.30, from: 240, to: 200, long: 0.05, tone: 0.01), // cloud
        Feel(pitch: 2600, wide: 0.9, brush: 0.16, grain: 0.5, hiss: 0.20, short: 0.012, from: 262, to: 261, long: 0.30, tone: 0.30), // a rib: dry, and then it goes on for a while
    ]
    private struct Band: Sendable { var low = 0.0, band = 0.0; mutating func step(_ x: Double, _ f: Double, _ q: Double) -> Double { low += f * band; let high = x - low - q * band; band += f * high; return band } }

    private let rate: Double
    private var l = Band(), r = Band(), tl = Band(), tr = Band(), struck = 0, note = 1.0, force = 1.0, dice: UInt64 = 0x9e37_79b9_7f4a_7c15, taps = -1, soil = 0, age = 99.0, phase = 0.0, brush = 0.0, grain = 1.0, grainTo = 1.0, tick = 0, loud = 0.0
    init(rate: Double) { self.rate = rate }
    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }

    /// Puts it over what is there already. It asks for no memory and waits for nobody.
    mutating func add(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int, _ own: Own, loud to: Double) {
        if taps < 0 { taps = own.taps } else if taps != own.taps { taps = own.taps; age = 0; phase = 0; struck = min(max(own.struck, 0), Self.all.count - 1); force = own.force; note = min(own.note, rate * 0.4 / Self.all[struck].from) }
        if own.taps > 0 { soil = min(max(own.soil, 0), Self.all.count - 1) }; guard age < max(0.6, 6 * Self.all[struck].long + 0.11) || own.brush > 0.002 || brush > 0.002 else { brush = 0; loud = to; return }
        // As in Bed.swift: higher than that the filter would run away.
        func most(_ s: Feel) -> Double { min(2 * .pi * s.pitch / rate, 1.2, 0.85 * ((s.wide * s.wide + 4).squareRoot() - s.wide)) }
        let g = Self.all[soil], s = Self.all[struck], dt = 1 / rate, f = most(g), h = most(s), ease = 1 - exp(-1 / (rate * 0.03)), every = max(1, Int(rate * 0.011))
        for i in 0..<n {
            brush += (own.brush - brush) * ease; loud += (to - loud) * ease; if tick % every == 0 { let c = chance(); grainTo = 1 - g.grain + g.grain * c * c * 2.2 }; tick &+= 1; grain += (grainTo - grain) * 0.02
            let along = g.brush * brush * grain, hiss = s.hiss * force * min(1, age / 0.002) * exp(-age / s.short), m = chance() * 2 - 1, w = chance() * 2 - 1, x = l.step(m, f, g.wide) * along + tl.step(m, h, s.wide) * hiss, y = r.step(w, f * 0.97, g.wide) * along + tr.step(w, h * 0.97, s.wide) * hiss
            let second = s.twice && age > 0.11, a = second ? age - 0.11 : age, k = a / s.long, tone = k < 6 ? sin(phase) * s.tone * force * (second ? 0.5 : 1) * min(1, a / 0.0015) * exp(-k) : 0
            phase += 2 * .pi * note * (s.from * pow(s.to / s.from, min(1, k)) * (second ? 1.4 : 1)) / rate; if phase > 2 * .pi { phase -= 2 * .pi }; age += dt
            let u = (x + tone) * loud, v = (y + tone) * loud, p = Double(left[i]), q = Double(right[i]); left[i] = Float(p + u / (1 + abs(u)) * (1 - abs(p))); right[i] = Float(q + v / (1 + abs(v)) * (1 - abs(q)))
        }
    }
}
