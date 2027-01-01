// Weather, for every country, each in its own way: wild/kit/weather.js of the web version. Life says what there is; here it comes and goes over some seconds.
//
// Rain is strokes of paper, all one way, and crowns where they land. A storm lies further over, tears at everything, and now and then the sky turns light once:
// no flicker, and never more often than every seven seconds. Snow falls in large flakes, and where it lies whatever looks up turns white. A lid of cloud makes
// the same colors deeper, never gray: that is done to the country's own colors before anything is drawn (`over`), so no shader has to know of it.
//
// What is different in each country is its `Climate`. In the canyon rain dries up before it is down, in the wood only heavy drops get through, on the heath it
// goes up again as steam, and above the clouds one sees the storm from the other side.
import Foundation

struct Climate: Sendable {
    /// What becomes of rain: it falls; it dries up on its way; only what the leaves let go of; it steams where it lands; it falls far below; there is none, and
    /// thunder is dry; or the country has weather of its own, and nothing here touches it.
    enum Rain: Sendable { case falls, dries, drips, steams, below, never, own }
    /// What becomes of snow: it lies; it is gone when it lands; there is none.
    enum Snow: Sendable { case lies, melts, never }
    /// What a gust takes along.
    struct Carried: Sendable {
        let mesh: Mesh, size: Double, tones: [(String, String)]
        /// How much it stays near the ground.
        var low = 0.0
    }
    var rain = Rain.falls, snow = Snow.melts
    /// Which of the country's colors turn white and how much, those in the light and those out of it, and which get darker, if not all do.
    var white: (lit: [String: Double], dim: [String: Double]) = ([:], [:]), only: [String]?
    var carries: Carried?
}

struct Weather: Sendable {
    /// How much of each there is now, 0 to 1. flash: how light the sky is from lightning. claps: how often there was some.
    private(set) var rain = 0.0, storm = 0.0, snow = 0.0, dark = 0.0, white = 0.0, flash = 0.0, windy = 0.0, claps = 0
    private var said = (wet: 0.0, thunder: 0.0, winter: 0.0, gust: 0.0)
    private var want = (rain: 0.0, storm: 0.0, snow: 0.0, dark: 0.0, windy: 0.0), since = 9.0, next = 3.0, gone = V3.zero, fall = V3(0, -1, 0), gustIn = 0.5
    /// Gusts that have begun in this step, for the country's one wind.
    private(set) var gusts: [Wind.Gust] = []
    private struct Drop: Sendable { var p = V3(0, -99, 0), age: Double, s = 0.05 }
    private struct Bit: Sendable { var p = V3(0, -99, 0), spin = V3.zero, turn = V3.zero, shows = 0.0 }
    private var drops: [Drop], bits: [Bit], chance = Chance(31), dry: Bool
    let climate: Climate, home: Nature.Home
    private static let box = V3(13, 8, 13), strokes = 420, flakes = 230

    init(_ d: Dwelling) { climate = d.climate; dry = [.never, .below].contains(d.climate.rain); home = Nature.all.homes[d.id] ?? .init(rain: 0, places: [:]); var c = Chance(31); drops = (0..<46).map { _ in Drop(age: c.next(0, 1)) }; bits = Array(repeating: Bit(), count: 34); chance = c }

    /// What life says: rain and thunder come from far and are less in some countries, and in deep winter rain is snow.
    mutating func hear(_ signal: String, _ level: Double) {
        guard climate.rain != .own else { return }; switch signal { case "Signal_Rain": said.wet = level; case "Signal_Thunderclap": said.thunder = level; case "Signal_Winter": said.winter = level; case "Signal_Gust": said.gust = level; default: return }
        let wet = said.wet, thunder = said.thunder, cold = said.winter >= Nature.all.winter, here = wet * home.rain * home.sky, gust = said.gust * home.windy
        let falls = !dry, few = climate.rain == .dries ? 3.2 : climate.rain == .drips ? 2.2 : 1.0, snows = cold && climate.snow != .never
        want.snow = snows && falls ? min(1, here * 1.9 * few) : 0; want.rain = falls && !snows ? min(1, here * 1.4 * few) : 0; want.storm = thunder > 0 ? max(dry ? 0.8 : 0.6, min(1, home.rain * home.sky * 1.2)) : 0 // one sees and hears it everywhere, also where little of its rain gets
        want.dark = climate.rain == .never ? (thunder > 0 ? 0.55 : 0) : climate.rain == .below ? (thunder > 0 ? 1 : wet > 0 ? 0.6 : 0) : thunder > 0 ? max(0.5, min(1, here * 1.3)) : snows && here > 0 ? 0.25 : here > 0 ? 0.25 + 0.6 * min(0.5, here) : 0; want.windy = max(gust, thunder > 0 ? 0.9 * (climate.rain == .drips ? 0.4 : 1) : 0)
    }
    /// What of it is to be heard (Sounds/Skies.swift). Countries with weather of their own say that themselves.
    func sound(_ o: inout Own) { guard climate.rain != .own else { return }; o.rain = rain; o.snow = snow; o.claps = claps }
    /// At once, for a picture of it.
    mutating func settle() { for _ in 0..<160 { ease(0.1) }; white = climate.snow == .lies && snow > 0.2 ? 0.85 : 0 }
    private mutating func ease(_ dt: Double) {
        func to(_ x: inout Double, _ v: Double, _ r: Double) { x = abs(x - v) < 0.002 ? v : toward(x, v, r, dt) }
        to(&storm, want.storm, 0.5); to(&rain, want.rain, 0.6); to(&snow, want.snow, 0.5); to(&dark, want.dark, 0.5); to(&windy, want.windy, 0.8)
        white = clamp(white + dt * (climate.snow == .lies && snow > 0.3 ? 0.03 * snow : rain > 0.3 ? -0.05 : -0.008))
    }

    mutating func step(_ a: Around, _ land: Land, _ home: Dwelling) {
        let dt = a.dt, way = a.wind.way; ease(dt); since += dt; gusts = []
        if storm > 0.55 { next -= dt; if next < 0 { since = 0; claps += 1; next = chance.next(7, 13) } } else { next = max(next, 2) }; flash = storm * smooth(0, 0.05, since) * (1 - smooth(0.16, 0.5, since))
        gustIn -= dt; if windy > 0.1, gustIn < 0 { gustIn = mix(5, 2.4, windy) * chance.next(0.7, 1.3); let b = chance.next(-2.5, 2.5); gusts.append(Wind.Gust(x: a.at.x - way.x * 8 - way.z * b, z: a.at.z - way.z * 8 + way.x * b, dx: way.x, dz: way.z, power: mix(0.45, 1.15, windy))) }
        // Strokes and flakes go along with the picture in a box, so only how far all of them have fallen is kept.
        let snows = snow > rain, over = snows ? 0.35 : climate.rain == .drips ? 0.02 : mix(0.16, 0.62, storm); fall = V3(way.x * over, -1, way.z * over); gone += fall * ((snows ? 0.95 : climate.rain == .drips ? 7 : 11) * dt); gone.x.formTruncatingRemainder(dividingBy: 1300); gone.y.formTruncatingRemainder(dividingBy: 800); gone.z.formTruncatingRemainder(dividingBy: 1300)
        if rain > 0.02 || climate.rain == .steams && snow > 0.05, climate.rain != .dries || !home.pools.isEmpty {
            for i in drops.indices {
                drops[i].age += dt * (climate.rain == .steams ? 0.9 : climate.rain == .drips ? 1.5 : 2.3); guard drops[i].age > 1 else { continue }; drops[i].age = chance.next(0, 0.25); let r = chance.next().squareRoot() * 5, b = chance.next(0, 6.283); var x = a.at.x + sin(b) * r, z = a.at.z + cos(b) * r
                if climate.rain == .drips { let s = (chance.next() * 9).rounded(.down); x = a.at.x.rounded() + (hash(s, 3) - 0.5) * 6; z = a.at.z.rounded() + (hash(5, s) - 0.5) * 6 } // leaves let go of it always at the same places
                let y = land.y(x, z), w = home.water(x, z); if climate.rain == .dries, w == nil || w! < y { drops[i].s = 0; continue } // what little gets down is only seen where there is water
                drops[i].p = V3(x, max(y, w ?? -99) + 0.015, z); drops[i].s = ((w ?? -99) > y ? 0.11 : climate.rain == .drips ? 0.1 : 0.06) * chance.next(0.7, 1.2)
            }
        }
        // What a gust takes along: it comes from where the wind does, and is gone on the other side.
        if let c = climate.carries, windy > 0.05 || bits.contains(where: { $0.shows > 0.01 }) {
            for i in bits.indices {
                var b = bits[i]; let w = a.wind.at(b.p.x, b.p.z), q = (w.x * w.x + w.z * w.z).squareRoot(), ground = land.y(b.p.x, b.p.z), strong = min(1, windy * 2) * smooth(0.1, 0.4, q)
                b.p += V3(w.x, 0, w.z) * (dt * 6.5); b.p.y += (q * mix(1.1, 0.25, c.low) - 0.35 + 0.5 * wander(a.t * 1.3, Double(i))) * dt; if b.p.y < ground + 0.06 { b.p.y = ground + 0.06 }; b.turn += b.spin * (dt * (1 + 4 * q)); b.shows = toward(b.shows, strong > 0.08 ? 1 : 0, 3, dt)
                let d = b.p - a.at; if d.x * d.x + d.z * d.z > 42 || b.p.y > ground + 4.5 || b.p.y < -90 { let side = chance.next(-4, 4), back = chance.next(3, 6); b.p = V3(a.at.x - way.x * back - way.z * side, 0, a.at.z - way.z * back + way.x * side); b.p.y = land.y(b.p.x, b.p.z) + chance.next(0.08, mix(1.9, 0.5, c.low)); b.spin = V3(chance.next(-2, 2), chance.next(-2, 2), chance.next(-2, 2)); b.shows = 0 }
                bits[i] = b
            }
        }
    }

    // What it does to the country's colors.

    private static let keep: Set<String> = ["disc", "star", "ember", "gold", "crack", "heart", "lit", "lit2", "lit3", "luna", "voice", "halo", "halo2"]
    private func deep(_ c: V3, _ dim: Double) -> V3 {
        if climate.only != nil { let k = V3(0.36, 0.45, 0.62); return c + (c * k - c) * dark } // a storm seen from above
        let k = V3(0.50, 0.62, 0.74) + (V3(0.66, 0.76, 0.86) - V3(0.50, 0.62, 0.74)) * dim; return c + (c * k - c) * (dark * 0.78)
    }
    /// For a color of something that isn't the country's own.
    func tint(_ c: V3, hour: Double) -> V3 { guard climate.only == nil, dark > 0.003 || flash > 0.003 else { return c }; let d = deep(c, hour); return d + (V3(0.95, 0.93, 0.85) - d) * (flash * 0.4) }
    /// How much it has changed, in steps nobody sees: as long as that is the same, so is the country.
    var mark: SIMD3<Int> { [Int(dark * 64 + 0.5), Int(white * 64 + 0.5), Int(flash * 24 + 0.5)] }
    /// The same country under this sky. Its colors are all that changes.
    func over(_ c: Country) -> Country {
        guard mark != .zero else { return c }; let k = smooth(0, 0.8, white) * 0.92
        let hours = c.hours.map { h -> Country.Look in
            let dim = h.numbers["dim"] ?? 0, cloud = light(h.colors["cloud"] ?? "#ffffff"), far = light(h.colors["far"] ?? "#ffffff"), veil = light(h.colors["veil"] ?? "#ffffff"); func night(_ v: V3) -> V3 { v + (v * veil * 1.05 - v) * (dim * 0.8) }
            let lit = night(V3(0.90, 0.92, 0.94)), blue = V3(0.50, 0.62, 0.84), unlit = night(blue + (far - blue) * 0.2)
            return Country.Look(colors: Dictionary(uniqueKeysWithValues: h.colors.map { n, s in
                var v = light(s); if let w = climate.white.lit[n] { v += (lit - v) * (k * w) } else if let w = climate.white.dim[n] { v += (unlit - v) * (k * w) }
                if !Self.keep.contains(n), climate.only?.contains(n) ?? true { v = deep(v, dim); v += (cloud - v) * (0.62 * flash) }; return (n, Self.hex(v))
            }), numbers: h.numbers)
        }
        return Country(id: c.id, name: c.name, word: c.word, hours: hours, air: c.air, cloudy: c.cloudy, lamps: c.lamps, wind: c.wind, sun: c.sun, shade: c.shade)
    }
    /// The other way round from `light`.
    private static func hex(_ v: V3) -> String { func c(_ x: Double) -> UInt32 { let x = clamp(x); return UInt32((x < 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055) * 255 + 0.5) }; let n = String(c(v.x) << 16 | c(v.y) << 8 | c(v.z), radix: 16); return "#" + String(repeating: "0", count: 6 - n.count) + n }
    /// Thicker air, and no sun under a lid of cloud.
    func change(_ f: inout Frame, _ a: Around) { f.air_clouds.y *= Float(1 + (climate.rain == .dries ? 0.3 : 1.1) * rain + 0.9 * snow); if climate.only == nil, climate.rain != .dries, climate.rain != .drips, dark > 0.01 { f.air_clouds.w = Float(mix(Double(f.air_clouds.w), 1.62, smooth(0.28, 0.5, dark))) } }

    // What is drawn.

    /// Six rows for ThereTold: which way it falls and whether it snows; how far everything has fallen, and how many there are; round what; how far over the ground it ends,
    /// how thick and how long it is; and two colors.
    func told(_ a: Around, _ c: Country) -> [F4] {
        let snows = snow > rain, mid = a.eye.at - a.eye.back * 6.2, much = snows ? snow : climate.rain == .drips ? rain * 0.4 : rain; func color(_ n: String) -> V3 { c.color(n, a.hour) }
        let cloud = color("cloud"), low = color("low"), veil = color("veil"); func night(_ v: V3) -> V3 { v + (v * veil - v) * (a.hour * 0.45) }; let stroke = night(cloud + (low - cloud) * 0.45), flake = night(V3(1, 0.98, 0.94) + (cloud - V3(1, 0.98, 0.94)) * 0.25)
        let ends = snows ? (climate.rain == .steams ? 0.55 : 0) : climate.rain == .dries ? 1.1 : 0
        return [row(normalize(fall), snows ? 1 : 0), row(gone, much), row(mid, a.t), F4(Float(ends), climate.rain == .drips ? 1.7 : 1, climate.rain == .dries ? 1.5 : 1, 0), row(stroke, 1), row(flake, 1)]
    }
    /// For each piece of `pieces`, in that order.
    func lists(_ a: Around) -> [[F4]] {
        let snows = snow > rain, one = [F4](repeating: .zero, count: 4), last = Float(There.sets - 1), steam = climate.rain == .steams
        let crowns = rain < 0.02 && !(steam && snow > 0.05) ? [] : drops.enumerated().flatMap { i, d -> [F4] in guard Double(i) / Double(drops.count) < max(rain * 1.3, snow), d.s > 0, d.p.y > -90 else { return [] }; let up = steam ? d.age * 0.5 : 0, s = steam ? 0.03 + 0.09 * d.age * (1 - smooth(0.75, 1, d.age)) : d.s * smooth(0, 0.5, d.age) * (d.age < 0.92 ? 1 : 0); return [row(d.p + V3(fall.x * up * 0.6, up, fall.z * up * 0.6), s), F4(0, 0, 0, 1), F4(0, 0, 0, Float(d.age)), F4(last, 1, 0, 0)] }
        let carried = bits.filter { $0.shows > 0.01 }.flatMap { b -> [F4] in [row(b.p, (climate.carries?.size ?? 0) * b.shows), F4((Turn(axis: V3(0, 1, 0), angle: b.turn.y) * Turn(axis: V3(1, 0, 0), angle: b.turn.x) * Turn(axis: V3(0, 0, 1), angle: b.turn.z)).v), .zero, F4(last - 1, 0, 0, 0)] }
        return [crowns, carried, rain > 0.02 && !snows ? one : [], snow > 0.02 && snows ? one : []]
    }
    static func pieces(_ d: Dwelling, _ each: (Mesh, Way, Item.Shadow, Bool) -> Void) {
        each(d.climate.rain == .steams ? .puff : .crown, There.way, .none, false); each(d.climate.carries?.mesh ?? .crown, There.way, .none, false)
        each(.many(strokes, [V3(-1, 0, 0), V3(1, 0, 0), V3(0, 1, 0)]), Way("there_rain_corner", "there_rain", both: true), .none, false)
        each(.many(flakes, (0..<4).flatMap { i in [0, i + 1, i + 2].map { k in let a = Double(k) / 6 * 2 * .pi; return V3(cos(a), sin(a), 0) } }), Way("there_flake_corner", "there_flake", both: true), .none, false)
    }
}

extension Mesh {
    /// The same few triangles again and again, each time with four chances of its own, and which one of all it is.
    static func many(_ n: Int, _ corners: [V3]) -> Mesh {
        var m = Mesh(), c = Chance(5); for i in 0..<n { let q = (c.next(), c.next(), c.next(), c.next()); for p in corners { var v = Vertex(p, V3(0, 0, 1)); v.r = Float(q.0); v.g = Float(q.1); v.b = Float(q.2); v.r2 = Float(q.3); v.g2 = Float(Double(i) / Double(n)); m.indices.append(UInt32(m.vertices.count)); m.vertices.append(v) } }; return m
    }
    /// Where a drop lands: three points that jump up.
    static let crown: Mesh = one((0..<5).map { i in let a = Double(i) / 5 * 2 * .pi + 0.3, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x) * 0.22; return leaf([d * 0.5 - s, d * 0.5 + s, d * 1.15 + V3(0, 0.95, 0)]).cut(0, soft: true) })
    /// Where it goes up again: a round piece of paper.
    static let puff: Mesh = egg(.zero, V3(1, 0.85, 1), 9, 6).cut(0, soft: true)
}
