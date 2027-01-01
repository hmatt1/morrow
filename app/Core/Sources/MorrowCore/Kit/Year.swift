// The year, for every country, each in its own way. A life lasts some months, so whoever raises somebody sees it change: they never see it happen, and after
// two weeks it has.
//
//   Year(seen.cycles)             from what life says: how deep the winter is, and how ripe things are. Nil if it says nothing of that
//   Place.make("marsh", year)     the country as it is then. Without a year, and at the time of year it was drawn in, it is the web version's
//
// What a country's year looks like is data (Resources/year.json): some times of the year, and what is different then from the country as it was drawn: some of
// its colors by day, how low the sun stands, how tall and how thick each of its plants grows, and a number or two of its own. Between two of them it goes
// over evenly. What isn't said stays. All of it is done once, when the place is made, to what the place is made of. So no shader knows of it, and no picture
// takes longer: where less grows, it is even less to draw. Only `dress` is asked in every picture, for a few leaves and birds.
//
// Where a year is small, that is on purpose. Above all in Bone desert, which has hardly any, and that is what it has.
import Foundation

public struct Year: Sendable, Equatable {
    /// How much of it has passed, from new year on: 0 to 1.
    public let at: Double
    public init(_ at: Double) { self.at = at - at.rounded(.down) }
    /// When winter is deepest and when things are ripest, as in ontology/samples/time.jsonld. A test reads it there.
    static let winter = 0.04, harvest = 0.68
    /// Each of the two comes twice a year at the same strength, and only once together with the other.
    public init?(_ cycles: [String: Double]) {
        guard let w = cycles["Signal_Winter"], let h = cycles["Signal_Harvest"] else { return nil }
        let a = 2 * w - 1, b = 2 * h - 1, p = Self.winter * 2 * .pi, q = Self.harvest * 2 * .pi, d = sin(q - p)
        self.init(atan2((b * cos(p) - a * cos(q)) / d, (a * sin(q) - b * sin(p)) / d) / (2 * .pi))
    }

    /// One time of the year in one country.
    struct Mark: Decodable, Sendable {
        let at: Double
        /// By their names, by day. At dusk and by night they change as much, but for those that `dusk` says by themselves.
        var colors: [String: String]?, dusk: [String: String]?, numbers: [String: Double]?
        /// How high the sun stands, as a share of how high it was drawn. The moon stays where it is.
        var sun: Double?
        /// For each kind of plants there: how tall, how thick, and how flat it lies.
        var plants: [[Double]]?
        /// What only this country has: `dress` says what it is.
        var own: [Double]?
    }
    struct Look: Decodable, Sendable { let drawn: Double, idea: String, own: [Double]?, marks: [Mark] }
    static let all: [String: Look] = Country.read("year")

    /// The two marks it lies between, and how far it is from the first to the second. The country as it was drawn is one, too.
    static func between(_ l: Look, _ y: Double) -> (Mark, Mark, Double) {
        let m = (l.marks + [Mark(at: l.drawn, own: l.own)]).sorted { $0.at < $1.at }, i = m.firstIndex { $0.at > y } ?? 0, b = m[i], a = m[(i + m.count - 1) % m.count]
        func way(_ from: Double, _ to: Double) -> Double { let d = to - from; return d < 0 ? d + 1 : d }; let all = way(a.at, b.at); return (a, b, all > 0 ? way(a.at, y) / all : 0)
    }

    /// The same country at this time of the year.
    func over(_ c: Country) -> Country {
        guard let l = Self.all[c.id] else { return c }; let (a, b, f) = Self.between(l, at)
        func color(_ m: Mark, _ n: String, _ i: Int) -> V3 {
            let was = light(c.hours[i].colors[n]!); guard let t = m.colors?[n], i == 0 || c.hours[0].colors[n] != nil else { return i == 1 ? m.dusk?[n].map(light) ?? was : was }
            if i == 0 { return light(t) }; if i == 1, let d = m.dusk?[n] { return light(d) }
            let to = light(t), from = light(c.hours[0].colors[n]!), k = i == 1 ? 0.75 : 0.5; func part(_ x: Double, _ t: Double, _ f: Double) -> Double { min(1, x * pow(clamp((t + 0.03) / (f + 0.03), 0.3, 3), k)) }
            return V3(part(was.x, to.x, from.x), part(was.y, to.y, from.y), part(was.z, to.z, from.z))
        }
        func number(_ m: Mark, _ n: String, _ was: Double) -> Double { m.numbers?[n].map { min(max(1, was), was + $0 - (c.hours[0].numbers[n] ?? 0)) } ?? was }
        let names = Set([a, b].flatMap { Array(($0.colors ?? [:]).keys) + Array(($0.dusk ?? [:]).keys) }), counted = Set([a, b].flatMap { Array(($0.numbers ?? [:]).keys) })
        let hours = c.hours.enumerated().map { i, h -> Country.Look in
            var colors = h.colors, numbers = h.numbers
            for n in names where colors[n] != nil { let p = color(a, n, i), q = color(b, n, i); colors[n] = Self.hex(p + (q - p) * f) }
            for n in counted { let was = numbers[n] ?? 0; numbers[n] = mix(number(a, n, was), number(b, n, was), f) }
            return Country.Look(colors: colors, numbers: numbers)
        }
        let high = mix(a.sun ?? 1, b.sun ?? 1, f)
        return Country(id: c.id, name: c.name, word: c.word, hours: hours, air: c.air, cloudy: c.cloudy, lamps: c.lamps, wind: c.wind, sun: high == 1 ? c.sun : c.sun.enumerated().map { $0 < 2 ? [$1[0], $1[1] * high, $1[2]] : $1 }, shade: c.shade)
    }
    /// The other way round from `light`.
    static func hex(_ v: V3) -> String { func c(_ x: Double) -> UInt32 { let x = clamp(x); return UInt32((x < 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055) * 255 + 0.5) }; let n = String(c(v.x) << 16 | c(v.y) << 8 | c(v.z), radix: 16); return "#" + String(repeating: "0", count: 6 - n.count) + n }

    /// How tall, how thick and how flat the nth kind of plants grows there now.
    func plants(_ id: String, _ n: Int) -> (tall: Double, dense: Double, flat: Double) {
        guard let l = Self.all[id] else { return (1, 1, 0) }; let (a, b, f) = Self.between(l, at)
        func of(_ m: Mark) -> [Double] { m.plants.flatMap { n < $0.count ? $0[n] : nil } ?? [1, 1, 0] }; let p = of(a), q = of(b); func one(_ i: Int, _ d: Double) -> Double { mix(i < p.count ? p[i] : d, i < q.count ? q[i] : d, f) }
        return (one(0, 1), one(1, 1), one(2, 0))
    }
    /// The country's own numbers.
    func own(_ id: String) -> [Double] {
        guard let l = Self.all[id], let d = l.own else { return [] }; let (a, b, f) = Self.between(l, at), p = a.own ?? d, q = b.own ?? d; return d.indices.map { mix(p[$0], q[$0], f) }
    }

    // What only one country has.

    /// What it makes of one picture's lists. They are those of `tell` in the country's own file.
    func dress(_ d: inout Setting.Drawn, _ a: Around, _ c: Country) {
        let own = own(c.id); guard !own.isEmpty else { return }
        switch c.id {
        case "marsh": // Its flowers come and go: how large they are, and how far they open.
            for i in stride(from: 0, to: d.lists[0].count, by: 3) { d.lists[0][i].w *= Float(own[1]); d.lists[0][i + 2].x *= Float(own[0]) }
        case "rain": // How tall the rice stands.
            for i in d.lists[1].indices { d.lists[1][i].w *= Float(own[0]) }
        case "wood": d.lists.append(Self.leaves(a, c, own[0]))
        case "tide": d.lists[d.lists.count - 1] += Self.passing(a, c.color("rock2", a.hour), own[0])
        default: break
        }
    }
    /// What a place needs for that.
    fileprivate func furnish(_ s: inout Setting, _ id: String) {
        if id == "wood" { s.pieces.insert(Piece(Motes.way, .each(mesh: s.meshes.count, list: 2, rows: 3)), at: 0); s.meshes.append(Motes.mesh(0.045, flat: 0.12)) }
    }
    /// Leaves on their way down, round whoever we look at. Nobody keeps them: where each is follows from the time alone.
    static func leaves(_ a: Around, _ c: Country, _ much: Double) -> [F4] {
        let n = Int((much * 30).rounded()), tones = ["fern", "ground", "bark", "root"].map { c.color($0, a.hour) }
        return (0..<n).flatMap { i -> [F4] in
            let k = Double(i), p = hash(k, 1), q = hash(k, 2), r = hash(k, 3), down = a.t / mix(9, 15, r) + p, k1 = down - down.rounded(.down), go = hash(k, down.rounded(.down)), reach = 7.0
            func near(_ x: Double, _ m: Double) -> Double { let d = (x - m) / (2 * reach); return m + (d - (d + 0.5).rounded(.down)) * 2 * reach } // those that stay behind come down ahead
            let sway = sin(a.t * mix(1.1, 1.9, q) + k), x = near(go * 31 + q * 14, a.at.x) + 0.45 * sway, z = near(p * 23 + go * 17, a.at.z) + 0.3 * cos(a.t * 1.3 + k), at = V3(x, a.land.y(x, z) + 0.02 + 6.5 * (1 - k1), z)
            let turn = Turn(axis: V3(0, 1, 0), angle: k * 2.4 + a.t * 0.5) * Turn(axis: V3(0, 0, 1), angle: 0.9 * sway) * Turn(axis: V3(1, 0, 0), angle: 0.5)
            return [row(at, mix(0.7, 1.25, q) * clamp((length(at - a.eye.at) - 1) / 2.5)), F4(turn.v), row(tones[i % 4], 1)]
        }
    }
    /// Birds that don't live there and only pass: a wedge, high up, about once a minute while they travel.
    static func passing(_ a: Around, _ color: V3, _ much: Double) -> [F4] {
        let n = Int((much * 19).rounded()), way = a.t / 64 + 0.24, k = way - way.rounded(.down); guard n > 2, a.hour < 0.7, k < 0.62 else { return [] }
        let back = a.eye.back, flat = normalize(V3(back.x, 0, back.z)), right = V3(flat.z, 0, -flat.x), side = Int(way) % 2 == 0 ? 1.0 : -1, head = a.at - flat * 34 + right * (side * (k / 0.62 - 0.5) * 62) + V3(0, 11.5 + 1.5 * sin(k * 9), 0), turn = Turn(axis: V3(0, 1, 0), angle: atan2(right.x * side, right.z * side)).v
        return (0..<n).flatMap { i -> [F4] in let j = Double((i + 1) / 2), s = i % 2 == 0 ? 1.0 : -1, p = head - right * (side * j * 1.25) + V3(0, s * j * 0.42 + 0.12 * sin(a.t * 0.9 + j), 0) - flat * (s * j * 0.7); return [row(p, 1), F4(turn), row(color, Double(i))] }
    }
}

extension Place {
    /// This place at a time of the year.
    func at(_ y: Year) -> Place {
        guard Year.all[country.id] != nil else { return self }; var p = self; let id = country.id; p.country = y.over(country)
        let g = y.plants(id, 0); p.planting.tall = g.tall; p.planting.dense = g.dense; p.planting.flat = g.flat
        if var s = setting { for i in s.growths.indices { let g = y.plants(id, i); s.growths[i].tall = g.tall; s.growths[i].dense = g.dense }; y.furnish(&s, id); s.year = y; p.setting = s }
        return p
    }
}
