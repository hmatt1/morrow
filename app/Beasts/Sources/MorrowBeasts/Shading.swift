// What the shaders do with a pixel of somebody, as plain functions: maker/skin.js. They are the model for the ones in Metal and are never asked
// while drawing. A test holds them against the shaders of the web version, run on a graphics card, at many points.
//
// One thing is left out: how soft an edge is. In a shader every edge here is as wide as a pixel (`edge` and `fwidth`, see DRAWING.md). A plain
// function knows no neighbors, so here an edge has no width at all. Away from edges both come to the same.
import Foundation

/// GLSL's own functions, by their own names.
private func step(_ edge: Double, _ x: Double) -> Double { x < edge ? 0 : 1 }
private func edge(_ x: Double) -> Double { smooth(-1e-4, 1e-4, x) }
private func mix(_ a: V3, _ b: V3, _ k: Double) -> V3 { a + (b - a) * k }
private func fract(_ x: Double) -> Double { x - x.rounded(.down) }
private func length(_ x: Double, _ y: Double) -> Double { (x * x + y * y).squareRoot() }

/// Whether a lock of hair has its second color: the line of marks that `line` below draws, without its edges. maker/marks.js.
func marked(_ u: Double, _ v: Double, much m: Double, like g: Double, bands: Double) -> Bool {
    if m < 0.035 { return false }
    let s = u * bands + 0.16 * v, w = abs(fract(s) - 0.5) * 2, broken = smooth(0.06, 0.46, g), ring = s.rounded(.down), far = acos(clamp(v, -1, 1)) / .pi, q = far * 3.4 + 0.5 * (ring - 2 * (ring / 2).rounded(.down)) + 0.25, z = abs(fract(q) - 0.5) * 2
    let spots = 0.22 + 0.5 * m + broken * (0.14 + 0.3 * (hash(V3(ring, q.rounded(.down), 7)).x - 0.5)) - length(w, z * broken * 1.07), patch = v - 1.05 + m * 1.5 - 0.2 * sin(u * 17) - 3 * max(0, 0.1 - u) - 4 * max(0, u - 0.84), one = smooth(0.52, 0.98, g)
    return mix(spots, patch, one) > 0 && (one > 0.999 || (v + 0.15 + 0.25 * broken + m * 0.9 > 0 && 0.16 + m * 1.7 + 1.1 * broken - u > 0))
}

/// One pixel of somebody's skin: what the corners of its triangle say, mixed.
public struct Pixel: Sendable {
    /// Where it is on the body at rest, and in the world; which way it looks.
    public var rest = V3.zero, at = V3.zero, normal = V3(0, 1, 0)
    public var along = 0.0, around = 0.0, head = 0.0, piece: Piece
    public init(_ piece: Piece) { self.piece = piece }
}

public enum Shading {
    /// 1 where skin has its second color. `kind` and `much` are the piece's.
    static func marks(_ p: Pixel, bands: Double, spot: Double) -> Double {
        let u = p.along, v = p.around, m = p.piece.much, kind = p.piece.kind; if m < 0.035 { return 0 }; if kind > 7.5 { return line(u, v, m, kind, bands: bands) }
        let patch = v - 1.05 + m * 1.5 - 0.2 * sin(u * 17) - 3 * max(0, 0.1 - u) - 4 * max(0, u - 0.84)
        switch Int(kind + 0.5) {
        case 1: let w = abs(fract(u * bands + 0.16 * v) - 0.5) * 2; return edge(0.22 + m * 0.5 - w) * edge(v + 0.15 + m * 0.9) * edge(0.16 + m * 1.7 - u) * step(0.045, u)
        case 2: return edge(patch)
        case 3: return edge(m * 0.5 + 0.06 - cell(p.rest / spot)) * edge(v + 0.35 + m) * step(u, 0.97)
        case 4: return edge(u - 1 + m * 0.62)
        case 5: return edge(u - 1 + m + 0.05 * (abs(fract(v * 2.4) - 0.5) * 4 - 1))
        case 6:
            var a = edge(0.05 + 0.1 * m - abs(fract(v * 2.5) - 0.5)) * edge(u - 0.16) * edge(0.93 - u) * edge(0.94 - abs(v)); if m > 0.3 { let r = length((u - 0.66) * 1.5, v * 0.62); a = max(a, edge(0.1 + 0.2 * m - r)) - edge(0.035 + 0.1 * m - r) }; if m > 0.1 { a = max(a, edge(u - 0.93 + 0.12 * m)) }; return a
        case 7: return max(edge(u - 0.97 + m * 0.42), edge(abs(v) - 1.04 + m * 0.5) * step(0.08, u))
        default: return 0
        }
    }

    /// What the game names a marking is one line without jumps. At 0 bands. Further on each band falls into pieces, until at .5 there are rows of
    /// spots. Then those in the middle of the back grow together and those further off shrink, and at 1 there is one patch. On something flat the
    /// patch lies in its middle, like an eye on a wing.
    static func line(_ u: Double, _ around: Double, _ m: Double, _ kind: Double, bands: Double) -> Double {
        let flat = kind > 9.5, v = clamp(around, -1, 1), g = (kind - (flat ? 10 : 8)) / 0.98, far = flat ? v * 0.5 + 0.5 : acos(v) / 3.1416, s = u * bands + 0.16 * v, w = abs(fract(s) - 0.5) * 2, broken = smooth(0.06, 0.46, g), ring = s.rounded(.down)
        let q = far * 3.4 + 0.5 * (ring - 2 * (ring / 2).rounded(.down)) + 0.25, z = abs(fract(q) - 0.5) * 2, some = hash(V3(ring, q.rounded(.down), 7)).x - 0.5, spots = 0.22 + 0.5 * m + broken * (0.14 + 0.3 * some) - (w * w + z * z * broken * broken * 1.15).squareRoot()
        let patch = flat ? 0.16 + 0.5 * m - length((u - 0.62) * 1.25, v * 0.55) : v - 1.05 + m * 1.5 - 0.2 * sin(u * 17) - 3 * max(0, 0.1 - u) - 4 * max(0, u - 0.84), one = smooth(0.52, 0.98, g), k = edge(MorrowBeasts.mix(spots, patch, one)); if flat { return k * edge(u - 0.1) }
        return k * MorrowBeasts.mix(edge(v + 0.15 + 0.25 * broken + m * 0.9) * edge(0.16 + m * 1.7 + 1.1 * broken - u) * step(0.045, u), 1, step(0.999, one))
    }

    /// How far it is to the nearest of many points, one in each cube of space.
    static func cell(_ p: V3) -> Double {
        let i = p.rounded(.down), f = p - i; var d = 9.0; for x in -1...1 { for y in -1...1 { for z in -1...1 { let g = V3(Double(x), Double(y), Double(z)), r = g + V3(repeating: 0.2) + hash(i + g) * 0.6 - f; d = min(d, dot(r, r)) } } }; return d.squareRoot()
    }

    /// The two tones of a pixel of skin, hair or web, with everything that is painted on it. `noise` is the country's soft noise, 0 to 1.
    public static func tones(_ p: Pixel, _ look: Look, _ now: SkinNow, noise: (Double, Double) -> Double = { _, _ in 0.5 }) -> (lit: V3, dim: V3, marked: Double) {
        var a = p.piece.paint.lit, b = p.piece.paint.dim, k = marks(p, bands: Double(look.bands), spot: Double(look.spot)); let u = p.along, v = p.around, what = p.piece.what, n = p.normal
        func both(_ x: V3, _ y: V3, _ f: Double) { a = mix(a, x, f); b = mix(b, y, f) }
        func v3(_ f: F4) -> V3 { V3(Double(f.x), Double(f.y), Double(f.z)) }
        let onHead = p.head > 0.5, trunk = abs(what - 1.5) < 0.3, leg = what > 2.6, h = (p.rest - v3(look.head)) / Double(look.head.w), m = (p.rest - v3(look.mouth)) / Double(look.mouth.w)
        if onHead { // No marks on a face. In a dark coat it is pale, with a peak of hair in the middle; or it has red cheeks.
            let front = step(0.05, h.z); k *= p.piece.kind > 7.5 ? 1 - edge(h.z - 0.05 - 0.5 * max(0, h.y - 0.3)) : 1 - front * step(h.y, 0.75)
            if look.plate > 0.5 { let y = h.y + 0.12, x = h.x, e = 1 - (x * x) / 0.72 - (y * y) / (y > 0 ? 0.42 : 1.6) - 0.22 * max(0, 0.5 - abs(x) * 2.2) * step(0, y); both(v3(look.bare), v3(look.bareDim), edge(e) * front) }
            if look.blush > 0.5 { let f = edge(0.17 - length(abs(h.x) - 0.66, h.y + 0.3)) * front; both(mix(a, V3(1, 0.42, 0.34), 0.5), mix(b, V3(0.8, 0.2, 0.3), 0.4), f) }
        }
        both(p.piece.mark.lit, p.piece.mark.dim, k)
        // What it feels, where the game says it shows: ribs, a green face, blue tips, a red nose, a sore foot.
        let ribs = Double(now.ribs), green = Double(now.green), cold = Double(now.cold), sneeze = Double(now.sneeze), sore = Double(now.sore), torn = Double(now.torn)
        if ribs > 0.01 && trunk && !onHead { let r = (0.5 - abs(fract(u * 13 + 0.6 * v) - 0.5)) * 2, f = edge(0.42 * ribs - r) * edge(u - 0.24) * edge(0.72 - u) * edge(0.52 - v) * edge(v + 0.72); a = mix(a, b * 0.92, f); b = mix(b, b * 0.5, f) }
        if green > 0.01 && onHead { both(V3(0.60, 0.74, 0.34), V3(0.27, 0.45, 0.25), edge(h.z + 0.25 + 0.3 * h.y) * edge(0.72 - h.y) * green * 0.88) }
        if cold > 0.01 {
            let ends = onHead ? edge(1.25 - MorrowBeasts.length(m)) : leg ? edge(u - 0.5) : trunk ? 0 : edge(u - 0.55); both(V3(0.36, 0.66, 0.90), V3(0.12, 0.32, 0.62), ends * cold * 0.8)
            // Cold goes all through it: everything on it turns bluer, and what looks up is under frost.
            both(a * V3(0.55, 0.78, 1) + V3(0.05, 0.12, 0.22), b * V3(0.5, 0.7, 1) + V3(0.02, 0.05, 0.16), cold * 0.55)
            if !onHead { both(V3(0.80, 0.92, 1), V3(0.45, 0.66, 0.90), edge(n.y * (0.8 + 0.4 * noise(p.at.x * 9 + p.at.y * 7, p.at.z * 9 + p.at.y * 7)) - 1.25 + 0.5 * cold) * step(0.4, cold)) }
        }
        if sneeze > 0.01 && onHead { both(V3(0.95, 0.16, 0.17), V3(0.6, 0.05, 0.14), edge(1.02 - MorrowBeasts.length((m - V3(0, 0.34, 0.1)) * V3(1, 1.1, 0.8))) * sneeze) }
        if sore > 0.01 { let n = Double(now.soreLeg), f = n < 0 ? (trunk ? edge(0.055 - abs(u - 0.46)) : 0) : leg && abs(what - 3 - n) < 0.5 ? edge(u - 0.3) : 0; both(V3(0.93, 0.13, 0.13), V3(0.55, 0.03, 0.12), f * sore) }
        // Hurt: three tears over its back and down the sore side, each red with a pale rim. They go through fur, shell and all there is.
        if torn > 0.01 && !(onHead && h.z > 0.1) && !leg {
            func row(_ r: F4) -> Double { Double(r.x) * p.at.x + Double(r.y) * p.at.y + Double(r.z) * p.at.z + Double(r.w) }
            let w = V3(row(now.wound.x), row(now.wound.y), row(now.wound.z)), r = length(w.x, w.y), g = atan2(-w.x, w.y) - 0.62
            if r > 0.3 && r < 2.4 { let s = w.z - 0.2 * g, high = 0.21 * (1 - g * g / Double(look.torn)) * torn, d = [-1.0, 0, 1].map { abs(s - $0 * 0.64) - high * (1 - 0.18 * abs($0)) }.min()!; both(V3(1, 0.88, 0.76), V3(0.84, 0.56, 0.54), edge(0.1 - d) * step(0, high)); both(V3(0.84, 0.05, 0.09), V3(0.50, 0.01, 0.10), edge(-d) * step(0, high)) }
        }
        let wide = Double(now.mouth.x), open = Double(now.mouth.y), smile = Double(now.mouth.z)
        if onHead && wide > 0 { // Its nose, then its mouth: a line that bends with how it feels, and opens into a dark maw with a tongue and, if it has any, teeth.
            let ink = v3(look.ink), front = step(-0.9, m.z); if look.nose > 0.5 { let x = m.x / 0.46, y = (m.y - 0.42) / 0.33; both(ink, ink * 0.6, edge(1 - (x * x + y * y)) * step(0, m.z)) }
            let q = atan2(m.x, max(m.z + 0.6, 0.02)) / wide, y0 = -0.34 + smile * (q * q - 0.35) * 0.5, y1 = y0 - open * max(0, 1 - q * q) * 1.15, across = step(abs(q), 1) * front
            let lip = edge((0.055 + 0.02 * wide) * (1.1 - 0.5 * abs(q)) - abs(m.y - y0)) * across, inside = edge(y0 - m.y) * edge(m.y - y1) * across * step(0.02, open), maw = V3(0.105, 0.012, 0.05); both(maw, maw, inside)
            both(V3(0.74, 0.09, 0.16), V3(0.4, 0.03, 0.12), inside * edge(y1 + 0.42 * open - m.y - 0.3 * q * q))
            if look.teeth > 0.5 && open > 0.05 { let z = abs(fract(q * 4.5 * wide + 0.5) - 0.5) * 2, g = 0.34 * min(1, open * 2); both(V3(1, 0.9, 0.72), V3(0.72, 0.5, 0.5), inside * max(edge(m.y - y0 + g * (1 - z)), edge(y1 + g * 0.8 * z - m.y))) }
            both(ink * 0.5, ink * 0.4, lip * (1 - inside))
        }
        return (a, b, k)
    }

    /// Old and pale: lighter, and of its own hue still. Never gray.
    public static func pale(_ c: V3, _ fade: Double) -> V3 { let h = c / max(c.max(), 0.012); return mix(c, c * 0.46 + h * 0.26 + V3(0.15, 0.135, 0.125), fade * 0.9) }

    /// What the hour does to a color of its own: `dim` is how dark it is, `veil` what the night lays over it, t the tone, 1 in the light.
    public static func night(_ c: V3, _ t: Double, dim: Double, veil: V3) -> V3 { mix(c, c * veil * 1.12, dim * (0.72 + 0.1 * t)) }

    /// The color of a pixel of skin before small lights and air. `white` is how much snow lies in this country.
    public static func skin(_ p: Pixel, _ look: Look, _ now: SkinNow, lit t: Double, dim: Double, veil: V3, white: Double = 0, noise: (Double, Double) -> Double = { _, _ in 0.5 }) -> V3 {
        let (a, b, _) = tones(p, look, now, noise: noise); var c = night(pale(mix(b, a, t), Double(now.fade)), t, dim: dim, veil: veil)
        // Nobody is darker than the night around them: what is nearly black keeps its hue and gets lighter.
        let l = dot(c, V3(0.3, 0.6, 0.1)); c += c / max(c.max(), 0.004) * (0.12 * dim * smooth(0.045, 0.008, l) * (0.45 + 0.55 * t))
        let much = min(white, 0.9) * Double(now.snow); if much > 0.02 { let k = edge(p.normal.y * (0.8 + 0.3 * noise(p.at.x * 5, p.at.z * 5)) - 1.32 + 0.55 * much), w = mix(V3(0.50, 0.62, 0.84), V3(0.94, 0.95, 0.96), t); c = mix(c, mix(w, w * veil * 1.05, dim * 0.8), k * step(p.head, 0.5)) }
        return mix(c, a * 1.25 + V3(repeating: 0.06), p.piece.glow * smooth(0.1, 0.6, dim))
    }

    /// The color of a pixel of an eye, before small lights and air. q: where on the dome, x and y of its corner. t: the tone its lid has there.
    public static func eye(_ q: SIMD2<Double>, _ e: EyeLook, _ now: EyeNow, fade: Double, lit t: Double, dim: Double, veil: V3) -> V3 {
        func v3(_ f: F4) -> V3 { V3(Double(f.x), Double(f.y), Double(f.z)) }
        let lid = SIMD4<Double>(now.lid), gaze = SIMD4<Double>(now.gaze), qq = q.x * q.x, r0 = length(q.x, q.y), up = MorrowBeasts.mix(-0.25, 1.15, lid.x) + lid.y * q.x - 0.22 * qq, lo = max(MorrowBeasts.mix(-1.15, -0.05, lid.z) + 0.28 * qq, MorrowBeasts.mix(-1.3, 0.2, lid.w) - 0.85 * lid.w * qq), open = edge(up - q.y) * edge(q.y - lo)
        // Its pupil, from a slit to one that fills it; and white round the iris, if there is any.
        let g = SIMD2(q.x - gaze.x * 0.34, q.y - gaze.y * 0.34), white = Double(e.skinDim.w), like = Double(e.skin.w), ring = 1.03 - 0.44 * white, slit = smooth(0.42, 0.04, like) * step(0, like)
        let pr = like < 0 ? Double(e.pupil.w) * gaze.z : MorrowBeasts.mix(0.36, 0.82, smooth(0.3, 1, like)) * MorrowBeasts.mix(1, gaze.z, 1 - 0.4 * slit) * min(1, ring), r = length(g.x * MorrowBeasts.mix(1, 2.7, slit), g.y * 0.92 * MorrowBeasts.mix(1, 0.5, slit)), cream = V3(1, 0.96, 0.86)
        var c = mix(v3(e.iris), v3(e.pupil), edge(pr - r)); c = mix(c, v3(e.pupil) * 0.5, edge(pr * 0.72 - r)); if white > 0.02 { c = mix(V3(1, 0.95, 0.84), c, edge(ring - length(g.x, g.y * 0.92))) }
        // The shadow of its lid, one light and a small one, and what glows at night.
        c = mix(c, c * V3(0.62, 0.55, 0.7), edge(q.y - up + 0.24) * 0.8); c = night(c, 0.9, dim: dim, veil: veil); c = mix(c, cream, edge(0.2 - length(g.x + 0.27, g.y - 0.33))); c = mix(c, mix(c, cream, 0.45), edge(0.09 - length(g.x - 0.26, g.y + 0.3)))
        let glow = v3(e.iris) * 1.2; c = mix(c, V3(max(c.x, glow.x), max(c.y, glow.y), max(c.z, glow.z)), Double(e.iris.w) * smooth(0.1, 0.6, dim) * edge(r - pr)); c = mix(c, pale(c, fade), 0.35)
        // The lid is the skin around it, and has a line.
        let s = night(pale(mix(v3(e.skinDim), v3(e.skin), t), fade), t, dim: dim, veil: veil)
        let rim = edge(0.075 + 0.05 * (1 - lid.x) - abs(q.y - up)) * step(abs(q.x), 0.97) + edge(0.075 - abs(q.y - lo)) * step(0.3, lid.w) * step(r0, 0.98) + edge(r0 - 0.955) * open
        return mix(mix(s, c, open), V3(0.035, 0.018, 0.045), clamp(rim))
    }
}
