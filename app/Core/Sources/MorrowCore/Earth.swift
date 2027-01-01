// What is under the grass, as shapes and colors: the edge that a country cuts, layers, hollows, tunnels, roots, stones. wild/pages/earth.js of the web
// version, line by line: the same seed gives the same edge (a test holds that). Nothing here knows a screen.
import Foundation

/// A line made of straight pieces and curves, closed or not.
public struct Outline: Sendable, Equatable {
    public typealias P = SIMD2<Double>
    public enum Step: Sendable, Equatable { case move(P), line(P), quad(P, by: P), curve(P, by: P, and: P), close }
    public private(set) var steps: [Step] = []
    public init() {}
    mutating func move(_ x: Double, _ y: Double) { steps.append(.move(P(x, y))) }
    mutating func line(_ x: Double, _ y: Double) { steps.append(.line(P(x, y))) }
    mutating func quad(_ a: Double, _ b: Double, _ x: Double, _ y: Double) { steps.append(.quad(P(x, y), by: P(a, b))) }
    mutating func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ x: Double, _ y: Double) { steps.append(.curve(P(x, y), by: P(a, b), and: P(c, d))) }
    mutating func close() { steps.append(.close) }
    /// Every number in it, one after the other.
    var numbers: [Double] { steps.flatMap { s -> [Double] in switch s { case .move(let p), .line(let p): [p.x, p.y]; case .quad(let p, let a): [a.x, a.y, p.x, p.y]; case .curve(let p, let a, let b): [a.x, a.y, b.x, b.y, p.x, p.y]; case .close: [] } } }
}

public enum Earth {
    /// What the upper edge is made of in each country.
    public enum Edge: String, Sendable, CaseIterable { case grass, sand, reeds, steps, drift, roots, plates, rice, dune, meadow }
    public static func edge(of country: String) -> Edge {
        ["wind": .grass, "tide": .sand, "marsh": .reeds, "canyon": .steps, "snow": .drift, "wood": .roots, "heath": .plates, "rain": .rice, "bones": .dune, "high": .meadow][country] ?? .grass
    }
    private static func chance(_ n: Int) -> Chance { Chance(UInt32(truncatingIfNeeded: n)) }

    /// From left to right, `high` above y. Below it everything is filled down to `deep`.
    public static func edge(_ kind: Edge, wide w: Double, high: Double, y: Double, deep: Double = 120, seed: Int, blade: Double = 13) -> Outline {
        var r = chance(seed * 97 + 5), l = Outline(), x = -12.0; l.move(-12, deep); l.line(-12, y); _ = r.next()
        func cut(_ w: Double, _ h: Double, _ lean: Double) { l.quad(x + w * 0.1, y - h * 0.55, x + lean + w / 2, y - h); l.quad(x + w * 0.85, y - h * 0.4, x + w, y + 1) }
        switch kind {
        case .grass, .meadow, .rice:
            while x < w + 12 {
                let q = blade * r.next(0.6, 1.3); if kind == .rice, r.next() < 0.35 { x += q * 1.3; l.line(x, y); continue }
                let h = high * r.next(0.35, 1) * (kind == .meadow ? 0.72 : 1); cut(q, h, q * r.next(0.1, 1.5)); x += q
            }
        case .reeds: while x < w + 12 { let tall = r.next() < 0.3, q = blade * (tall ? 0.55 : 1.4), h = high * (tall ? r.next(0.9, 1.5) : r.next(0.1, 0.3)); cut(q, h, q * r.next(-0.1, 0.5)); x += q }
        case .sand, .drift, .dune:
            let n = kind == .sand ? 7 : 3, s = w / Double(n), top = kind == .dune ? 0.93 : 0.5
            for _ in 0...n {
                let h = high * (kind == .sand ? 0.22 : 0.85) * r.next(0.45, 1)
                l.curve(x + s * 0.3, y, x + s * (top - 0.28), y - h, x + s * top, y - h); l.curve(x + s * (top + (1 - top) * 0.3), y - h * (kind == .dune ? 0.6 : 1), x + s * (top + (1 - top) * 0.6), y, x + s, y); x += s
            }
        case .steps: while x < w + 12 { let q = r.next(38, 84), h = high * r.next(0, 0.9), a = r.next(0, 4); l.line(x + a, y - h); let b = r.next(0, 5); l.line(x + q - b, y - h + r.next(-2, 2)); x += q }
        case .plates: while x < w + 12 { let q = r.next(46, 92), a = high * r.next(0.1, 0.5), b = high * r.next(0.1, 0.75); l.line(x + 2, y - a); l.line(x + q - 3, y - b); l.line(x + q, y + 5); x += q }
        case .roots: while x < w + 12 { let q = r.next(30, 78), h = high * r.next(0.25, 0.8); l.curve(x + q * 0.1, y - h * 1.1, x + q * 0.9, y - h * 1.15, x + q, y - h * r.next(0, 0.25)); x += q }
        }
        l.line(w + 14, y); l.line(w + 14, deep); l.close(); return l
    }
    /// Where one layer ends and the next begins: a cut with few corners, as if with scissors. Filled from there down to `deep`.
    public static func layer(wide w: Double, high: Double = 26, deep: Double = 60, seed: Int, n: Int = 5) -> Outline {
        var r = chance(seed * 31 + 7), l = Outline(); l.move(-2, deep); l.line(-2, high * r.next(0.2, 1)); _ = r.next()
        for i in 1..<n { let x = w * (Double(i) + r.next(-0.3, 0.3)) / Double(n); l.line(x, high * r.next(0, 1)) }
        l.line(w + 2, high * r.next(0.1, 0.9)); l.line(w + 2, deep); l.close(); return l
    }
    /// A picture cut out by hand: four corners, and none of them quite right.
    public static func cut(_ w: Double, _ h: Double, seed: Int, off o: Double = 8) -> Outline {
        var r = chance(seed * 13 + 3), l = Outline(); _ = r.next(); func e() -> Double { r.next(0, o) }
        let a = (e(), e()), b = (e(), e()), c = (e(), e()), d = (e(), e()); l.move(a.0, a.1); l.line(w - b.0, b.1); l.line(w - c.0, h - c.1); l.line(d.0, h - d.1); l.close(); return l
    }
    /// A hollow in the ground: round, but dug and not drawn.
    public static func hollow(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, seed: Int) -> Outline {
        var r = chance(seed * 53 + 11), l = Outline(); let n = 7, t = 0.19
        let p = (0..<n).map { i -> Outline.P in let a = (Double(i) + r.next(-0.16, 0.16)) / Double(n) * 6.2832, k = r.next(0.93, 1.06); return [cx + sin(a) * rx * k, cy - cos(a) * ry * k] }
        func at(_ i: Int) -> Outline.P { p[(i + n) % n] }
        l.move(p[0].x, p[0].y); for i in 0..<n { let (a, b, c, d) = (at(i - 1), at(i), at(i + 1), at(i + 2)); l.curve(b.x + (c.x - a.x) * t, b.y + (c.y - a.y) * t, c.x - (d.x - b.x) * t, c.y - (d.y - b.y) * t, c.x, c.y) }
        l.close(); return l
    }
    /// A way through points, for tunnels: the middle line. Drawn once broad and dark, and once a little less broad and a little lower, lighter.
    public static func way(_ p: [Outline.P]) -> Outline {
        var l = Outline(); guard let first = p.first else { return l }; l.move(first.x, first.y)
        for (a, b) in zip(p, p.dropFirst()) { let m = (b.y - a.y) * 0.55; l.curve(a.x, a.y + m, b.x, b.y - m, b.x, b.y) }; return l
    }
    /// A root: thick where it begins and thin where it ends, in one shape.
    public static func root(_ p: Outline.P, _ q: Outline.P, from: Double = 16, to: Double = 7) -> Outline {
        let m = (q.y - p.y) * 0.52, a = from / 2, b = to / 2; var l = Outline(); l.move(p.x - a, p.y); l.curve(p.x - a, p.y + m, q.x - b, q.y - m, q.x - b, q.y); l.line(q.x + b, q.y); l.curve(q.x + b, q.y - m, p.x + a, p.y + m, p.x + a, p.y); l.close(); return l
    }
    /// A flat stone, and the part of it that the light doesn't reach.
    public static func stone(_ cx: Double, _ cy: Double, _ w: Double, _ h: Double, seed: Int) -> (all: Outline, low: Outline) {
        var r = chance(seed * 17 + 2); _ = r.next()
        let p = [(-0.5, 0.12), (-0.36, -0.42), (0.08, -0.5), (0.42, -0.3), (0.5, 0.14), (0.26, 0.46), (-0.28, 0.48)].map { q -> Outline.P in let x = cx + (q.0 + r.next(-0.05, 0.05)) * w; return [x, cy + (q.1 + r.next(-0.05, 0.05)) * h] }
        func made(_ p: [Outline.P]) -> Outline { var l = Outline(); l.move(p[0].x, p[0].y); for q in p.dropFirst() { l.line(q.x, q.y) }; l.close(); return l }
        return (made(p), made([p[0], [cx - w * 0.1, cy + h * 0.1], [cx + w * 0.22, cy + h * 0.02], p[4], p[5], p[6]]))
    }
}

/// A color as somebody writes it down: three times 0 to 255.
public struct Tint: Sendable, Hashable {
    public var r, g, b: Int
    public init(_ hex: String) { let v = Int(hex.dropFirst(), radix: 16) ?? 0; r = v >> 16 & 255; g = v >> 8 & 255; b = v & 255 }
    public func to(_ o: Tint, _ k: Double) -> Tint { var t = self; func m(_ a: Int, _ b: Int) -> Int { Int((Double(a) + Double(b - a) * k + 0.5).rounded(.down)) }; t.r = m(r, o.r); t.g = m(g, o.g); t.b = m(b, o.b); return t }
    private var light: Double { func l(_ v: Int) -> Double { let x = Double(v) / 255; return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }; return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b) }
    /// How well one can be read on the other, 1 to 21.
    public func against(_ o: Tint) -> Double { let x = light, y = o.light; return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
}

/// The colors of the ground, from those a country has at that hour already. Writing on any layer is at least 7 to 1, and writing that matters less 4.5 to 1.
public struct Soil: Sendable, Equatable {
    public let paper = Tint("#fff6dc"), faint: Tint, grass: [Tint], earth: Tint, layers: [Tint], hollow, shade, tunnel, deep: Tint
    public init(ground: Tint, root: Tint, root2: Tint) {
        let ink = Tint("#0b1a26"); var k = 0.3, e = root2.to(ink, k); while e.against(paper) < 9.5, k < 0.9 { k += 0.04; e = root2.to(ink, k) }
        let up = e.to(root2, 0.42); earth = e; faint = paper.to(root, 0.3); grass = [ground, root, root2]
        layers = [e, e.to(root2, 0.16), e.to(ink, 0.2), e.to(root2, 0.08), e.to(ink, 0.36), e.to(ink, 0.2), e.to(ink, 0.5), e.to(ink, 0.66)]
        hollow = up.to(root2, 0.25); shade = e.to(ink, 0.5); tunnel = up; deep = e.to(ink, 0.6)
    }
    /// hour: 0 day, .5 dusk, 1 night.
    public init(_ country: String, hour: Double) {
        let h = Country.named(country).hours, c = h[min(h.count - 1, Int((hour * Double(h.count - 1)).rounded()))].colors; func t(_ n: String) -> Tint { Tint(c[n] ?? c["ground"] ?? "#3f8468") }
        self.init(ground: t("ground"), root: t("root"), root2: t("root2"))
    }
    /// The next layer down; from some depth on it is all the same.
    public func layer(_ i: Int) -> Tint { layers[min(i, layers.count - 1)] }
}
