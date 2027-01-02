// What one hears in Wind country, made of nothing but numbers: wind, grass, and now and then a bird far off. No recordings. The wind is the one that
// bends the grass, and grass is heard when somebody walks through it or a hand goes over it.
import Foundation

public struct Bed: Sendable {
    /// What there is to hear, as the game says it. wind: as strong as at that place, about 0.1 to 1.4. grass: how much it is touched. light: 1 by day, 0 at
    /// night, when the birds sleep. loud: 0 is silence.
    public struct Air: Sendable, Equatable { public var wind = 0.2, grass = 0.0, light = 1.0, loud = 1.0; public init() {} }
    public var air = Air()
    /// Without it only the bird is heard, and silence between its songs (Soundscape.swift).
    public var beds = false

    /// A filter that lets through what is near one pitch (a state variable filter).
    private struct Band: Sendable {
        var low = 0.0, band = 0.0
        mutating func step(_ x: Double, _ f: Double, _ q: Double) -> Double { let f = min(f, Self.most(q)); low += f * band; let high = x - low - q * band; band += f * high; return band }
        /// How high it may be set at most: from f * f + 2 * f * q = 4 on it runs away, and some headphones want so few samples a second that it would.
        private static func most(_ q: Double) -> Double { min(1.2, 0.85 * ((q * q + 4).squareRoot() - q)) }
    }
    private struct Ear: Sendable { var deep = Band(), middle = Band(), blades = Band(), dull = 0.0, rumble = 0.0 }
    private struct Note: Sendable { var at: Double, long, from, to, bend: Double }
    private let rate: Double
    private var ears = (Ear(), Ear()), dice: UInt64 = 0x9e37_79b9_7f4a_7c15, t = 0.0, now = Air()
    private var slow = 0.0, swish = 0.0, swishTo = 0.0, nextSwish = 0.0
    private var notes: [Note], count = 0, song = 0.0, nextSong = 7.0, side = 0.3, phase = 0.0, far = 0.0
    /// What comes back from the hills, a little later and duller.
    private var echo: [Double], head = 0, back = 0.0

    public init(rate: Double) { self.rate = rate; notes = [Note](repeating: Note(at: 0, long: 0, from: 0, to: 0, bend: 0), count: 6); echo = [Double](repeating: 0, count: max(1, Int(rate * 0.31))); now.loud = 0 }

    private mutating func chance() -> Double { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; return Double(dice >> 11) / 9_007_199_254_740_992 }

    /// The next n samples for each ear. Nothing here asks for memory or waits for anybody: it runs where sound must not be late.
    public mutating func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int) {
        let ease = 1 - exp(-1 / (rate * 0.18)), fade = 1 - exp(-1 / (rate * 0.5)), w = 2 * .pi / rate
        for i in 0..<n {
            t += 1 / rate
            now.wind += (air.wind - now.wind) * ease; now.grass += (min(1, air.grass) - now.grass) * ease * 2; now.light += (air.light - now.light) * ease; now.loud += (air.loud - now.loud) * fade
            // Gusts within the wind, and blades that brush against each other, each time a little differently.
            if i & 31 == 0 {
                slow = 0.5 + 0.26 * sin(t * 0.53) + 0.16 * sin(t * 0.21 + 2) + 0.06 * sin(t * 1.9 + 1)
                if t > nextSwish { swishTo = 0.25 + 0.75 * chance(); nextSwish = t + 0.05 + 0.16 * chance() }
                swish += (swishTo - swish) * 0.06; if t > nextSong { sing() }
            }
            let g = min(1.3, now.wind), strong = g * g, both = chance() * 2 - 1, blade = (0.05 + 0.34 * strong) * (0.4 + 0.6 * slow) + now.grass * swish
            func ear(_ e: inout Ear, _ own: Double, _ lean: Double) -> Double {
                // A phone can't say anything below 200 Hz, so that is left out.
                e.dull += ((own * 0.7 + both * 0.5) - e.dull) * 0.11; e.rumble += (e.dull - e.rumble) * 0.028; let x = e.dull - e.rumble
                let low = e.deep.step(x, w * (230 + 190 * g + 110 * slow + lean * 18), 0.8), mid = e.middle.step(x, w * (520 + 620 * g * slow + lean * 45), 0.45), high = e.blades.step(own * 0.8 + both * 0.2, w * (3300 + 900 * swish + lean * 250), 1.1)
                return (low * (0.35 + 1.1 * g) * 0.75 + mid * (0.1 + 0.6 * strong) * 0.55) * (0.3 + 1.1 * slow) + high * blade * 0.085
            }
            let a = chance() * 2 - 1, b = chance() * 2 - 1; var l = beds ? ear(&ears.0, a, -1) : 0, r = beds ? ear(&ears.1, b, 1) : 0
            let bird = voice() * now.light, late = echo[head]; back += (late - back) * 0.25; echo[head] = bird + back * 0.35; head = head + 1 == echo.count ? 0 : head + 1
            l += bird * (1 - side) + back * side * 0.55; r += bird * side + back * (1 - side) * 0.55
            // Soft at the top, so that no gust ever crackles.
            left[i] = Float(soft(l * now.loud * 0.9)); right[i] = Float(soft(r * now.loud * 0.9))
        }
    }
    private func soft(_ x: Double) -> Double { x / (1 + abs(x)) }

    /// A few notes that belong together. Far off, and never the same twice.
    private mutating func sing() {
        song = t; side = 0.15 + 0.7 * chance(); far = 0.5 + 0.5 * chance(); count = 2 + Int(chance() * 4); nextSong = t + 13 + 34 * chance()
        let high = 2300 + 1500 * chance(), falls = chance() < 0.6; var at = 0.0
        for i in 0..<count {
            let long = 0.07 + 0.16 * chance(), step = Double(falls ? -i : i) * 130 * (0.5 + chance())
            notes[i] = Note(at: at, long: long, from: high + step + 250 * (chance() - 0.5), to: high + step - 420 * (chance() - 0.35), bend: 180 * chance()); at += long + 0.05 + 0.12 * chance()
        }
    }
    private mutating func voice() -> Double {
        let s = t - song; guard count > 0, s < 3 else { return 0 }
        for i in 0..<count {
            let n = notes[i], k = (s - n.at) / n.long; guard k >= 0, k < 1 else { continue }
            phase += 2 * .pi * (n.from + (n.to - n.from) * k + n.bend * sin(.pi * k)) / rate; if phase > 2 * .pi { phase -= 2 * .pi }
            let e = sin(.pi * pow(k, 0.7)); return (sin(phase) + 0.12 * sin(2 * phase)) * e * e * 0.042 * far
        }
        return 0
    }
}
