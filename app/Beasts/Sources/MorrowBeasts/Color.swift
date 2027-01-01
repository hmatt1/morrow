// Hue goes round, lightness goes from ink to cream, and every color has a second tone for where the light doesn't reach.
// Which colors there are is the style, so it is written down here once, as a small table, and never computed from a wheel. maker/color.js.
import Foundation

/// A color as eyes see it (Oklab): how light, and two ways of hue. Mixed like this, halfway between two is never mud.
typealias Lab = V3

/// What something is colored in the light and out of it: red, green and blue, linear, 0 to 1.
public struct Tones: Sendable, Equatable {
    public var lit: V3, dim: V3
    /// The lit one as it was mixed.
    let c: Lab
    init(_ c: Lab) { self.c = c; lit = unlab(c); dim = unlab(shade(of: c)) }
}

/// The circle of hues: what each is when deep, plain and light. No brown on it: what would be, is brick, moss or plum.
private let RING: [[UInt32]] = [
    [0x7d1f4b, 0xe23a63, 0xff9fa6], // rose
    [0x8e2c48, 0xf0623f, 0xffb596], // coral
    [0xa1423c, 0xf7983a, 0xffd08a], // apricot
    [0x6f7433, 0xf0c63c, 0xfbe698], // straw
    [0x2f6446, 0x8dbb48, 0xd4e698], // leaf
    [0x175a57, 0x2c9c7e, 0xa4dec0], // jade
    [0x154b65, 0x2a99b4, 0xa2dde2], // lagoon
    [0x22386f, 0x3f70c2, 0xa8c9ee], // sky
    [0x3a2866, 0x7a58b8, 0xcdbbea], // violet
    [0x571f5a, 0xb1439a, 0xecb2d6], // plum
]
private let LABS = RING.map { $0.map { lab(rgb($0)) } }
let INK = lab(rgb(0x241e30)), CREAM = lab(rgb(0xfff5e0))

func rgb(_ hex: UInt32) -> V3 {
    func linear(_ byte: UInt32) -> Double { let v = Double(byte & 255) / 255; return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return V3(linear(hex >> 16), linear(hex >> 8), linear(hex))
}
func lab(_ c: V3) -> Lab {
    let l = cbrt(0.4122 * c.x + 0.5363 * c.y + 0.0515 * c.z), m = cbrt(0.2119 * c.x + 0.6807 * c.y + 0.1074 * c.z), s = cbrt(0.0883 * c.x + 0.2817 * c.y + 0.63 * c.z)
    return Lab(0.2105 * l + 0.7936 * m - 0.0041 * s, 1.978 * l - 2.4286 * m + 0.4506 * s, 0.026 * l + 0.7828 * m - 0.8087 * s)
}
func unlab(_ c: Lab) -> V3 {
    func cube(_ v: Double) -> Double { v * v * v }
    let l = cube(c.x + 0.3963 * c.y + 0.2158 * c.z), m = cube(c.x - 0.1056 * c.y - 0.0639 * c.z), s = cube(c.x - 0.0895 * c.y - 1.2915 * c.z)
    return V3(clamp(4.0767 * l - 3.3077 * m + 0.231 * s), clamp(-1.2685 * l + 2.6098 * m - 0.3413 * s), clamp(-0.0042 * l - 0.7034 * m + 1.7076 * s))
}

/// Hue and lightness as the game has them, as a color of this world.
func tint(_ hue: Double, _ light: Double) -> Lab {
    let n = RING.count, h = turn(hue) * Double(n), i = Int(h.rounded(.down)) % n, f = h - h.rounded(.down), j = (i + 1) % n, k = f * f * (3 - 2 * f)
    // Halfway from deep brick to deep moss lies brown, so that step is short.
    func at(_ s: Int) -> Lab { lerp(LABS[i][s], LABS[j][s], i == 2 && s == 0 ? clamp((f - 0.42) / 0.16) : k) }
    // Between deep and plain, orange and yellow would pass through brown. They go there at once.
    let m = clamp(max(0, 1 - abs(turn(hue) - 0.24) / 0.15) * 1.6)
    let stops: [(Double, Lab)] = [(0, lerp(INK, at(0), 0.18)), (mix(0.27, 0.4, m), at(0)), (mix(0.55, 0.44, m), at(1)), (0.79, at(2)), (1, lerp(CREAM, at(2), 0.12))], l = clamp(light)
    for s in 1..<stops.count where l <= stops[s].0 { return lerp(stops[s - 1].1, stops[s].1, (l - stops[s - 1].0) / (stops[s].0 - stops[s - 1].0)) }
    return stops[4].1
}

/// The other tone: darker, fuller, and of another hue. Warm goes to plum, cool goes to deep water. Never gray.
func shade(of c: Lab) -> Lab {
    let much = hypot(c.y, c.z), h = atan2(c.z, c.y), pale = clamp((c.x - 0.86) / 0.1), warm = cos(h - 0.5) > 0.5, to = pale > 0.5 ? 0.62 : warm ? -0.32 : -1.75
    let h2 = h + angle(to - h) * (pale > 0.5 ? 0.6 : warm ? 0.42 : 0.24), li = clamp((c.x - 0.55) / 0.35)
    let much2 = mix(max(much * mix(0.96, 1.18, li), 0.05), 0.075, pale)
    return Lab(c.x * mix(mix(0.7, 0.81, li), 0.85, pale) - 0.01, cos(h2) * much2, sin(h2) * much2)
}
func apart(_ a: Lab, _ b: Lab) -> Double { hypot3(a.x - b.x, (a.y - b.y) * 1.4, (a.z - b.z) * 1.4) }

/// The color of marks. The game says their hue. How light they are is worked out: as vivid as can be, and if that is too near to what is under
/// them, lighter until it isn't, or darker on somebody pale.
func mark(on c: Lab, light: Double, hue: Double) -> Lab {
    var l = 0.56, m = tint(hue, l), i = 0
    while i < 22 && apart(m, c) < 0.27 { l += light < 0.74 ? 0.02 : -0.02; m = tint(hue, l); i += 1 }
    return m
}

/// Few colors on one body. Given what is wanted and how much of the picture each takes: what each ends up with, and all there are, the most
/// first. What is nearly the same becomes the same, and no more than `most` are left.
func settle(_ wanted: [(c: Lab, much: Double)], most: Int = 3, near: Double = 0.13) -> (each: [Lab], all: [Lab]) {
    var groups = wanted.indices.filter { wanted[$0].much > 0 }.map { (c: wanted[$0].c, much: wanted[$0].much, of: [$0]) }
    while true {
        var best: (d: Double, i: Int, j: Int)?
        for i in groups.indices { for j in groups.indices.dropFirst(i + 1) { let d = apart(groups[i].c, groups[j].c); if best == nil || d < best!.d { best = (d, i, j) } } }
        guard let b = best, b.d <= near || groups.count > most else { break }
        let (a, z) = groups[b.i].much < groups[b.j].much ? (b.j, b.i) : (b.i, b.j)
        groups[a].much += groups[z].much; groups[a].of += groups[z].of; groups.remove(at: z)
    }
    var each = wanted.map(\.c); for g in groups { for i in g.of { each[i] = g.c } }
    return (each, groups.largestFirst(\.much).map(\.c))
}
