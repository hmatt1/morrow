// What a country has that no other has, so that a new one is a file of its own and nobody else has to know of it:
//
//   Countries/<Name>.swift            its land, plants, places, and what happens there (a `Scenery`)
//   Resources/country-<id>.json       its colors by the hour, its word, its lines (written by app/tools/countries.mjs)
//   Morrow/Countries/<Name>.metal     how its own things look
//   Countries.all, below              one line
//
// The place holds a `Setting`: what it is made of, and a list of pieces to be drawn. Each piece names the functions that draw it, so the renderer needs
// no new case. In every picture the setting says what its shaders are told.
import Foundation

enum Countries {
    /// Those with a file of their own. Wind country and the heath's ground are older (Place.swift).
    static let all: [(id: String, make: @Sendable (Country) -> Place)] = [("marsh", { .marsh($0) }), ("wood", { .wood($0) }), ("tide", { .tide($0) }), ("snow", { .snow($0) }), ("rain", { .rain($0) })]

    /// What is said there: its word, and its own lines by the ontology's names for what somebody does or feels.
    struct Said: Codable, Sendable { struct Word: Codable, Sendable { let says, aloud: String }; let word: Word, lines: [String: [String]] }
    static let said: [String: Said] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, Country.read("country-" + $0.id)) })
    static let more: [Country] = all.map { Country.read("country-" + $0.id) }
}

extension Moment {
    /// Those of every country there is.
    public static let every: [Moment] = all + Countries.all.flatMap { c -> [Moment] in Country.read("moments-" + c.id) }
}

extension Country {
    /// A color of its own by its name, at an hour: mixed as light, as `at` does it.
    func color(_ name: String, _ hour: Double) -> V3 {
        let last = Double(hours.count - 1), i = min(hours.count - 2, Int(hour * last)), f = hour * last - Double(i)
        guard let a = hours[i].colors[name], let b = hours[i + 1].colors[name] else { fatalError("\(id) has no color \(name)") }
        return light(a) + (light(b) - light(a)) * f
    }
    /// And a number of its own.
    func number(_ name: String, _ hour: Double) -> Double {
        let last = Double(hours.count - 1), i = min(hours.count - 2, Int(hour * last)); return mix(hours[i].numbers[name] ?? 0, hours[i + 1].numbers[name] ?? 0, hour * last - Double(i))
    }
}

/// How something is drawn: the names of functions in Morrow/*.metal.
public struct Way: Sendable, Hashable {
    public let corner, color: String, shadow: String?
    /// both: it is seen from both sides. clear: it is mixed with what is behind it and hides nothing, so it comes last.
    public let both, clear: Bool
    init(_ corner: String, _ color: String, shadow: String? = nil, both: Bool = false, clear: Bool = false) { self.corner = corner; self.color = color; self.shadow = shadow; self.both = both; self.clear = clear }
}

/// Something to be drawn in a setting.
public struct Piece: Sendable {
    /// A mesh once; the nth kind of plants; or a mesh for each entry of the picture's nth list, which has so many rows an entry.
    public enum Of: Sendable { case mesh(Int), plants(Int), each(mesh: Int, list: Int, rows: Int) }
    public let way: Way, of: Of, shadow: Item.Shadow
    /// Still water shows it. Of plants only the nearest kind.
    public let mirrored: Bool
    init(_ way: Way, _ of: Of, shadow: Item.Shadow = .none, mirrored: Bool = false) { self.way = way; self.of = of; self.shadow = shadow; self.mirrored = mirrored }
}

/// What goes on round a country, as far as it wants to know it.
struct Around: Sendable {
    let wind: Wind, land: Land
    var dt = 0.0, t = 0.0, hour = 0.0, eye = Eye()
    /// Whom we look at: their middle, about how tall they are, how they go, how afraid they are (0 to 1), and what they do, by its name in the ontology.
    var at = V3.zero, size = 0.7, speed = 0.0, heading = 0.0, fear = 0.0, doing: String?
    var ball: V3?
    /// How far before their middle their nose is.
    var nose = 0.55
    /// What of them is near the ground or moves plants aside: x, y, z, how wide. Feet are among them.
    var feet: [SIMD4<Double>] = []
    /// Where on their back something would sit or land, and how glad and how low they are, 0 to 1.
    var back = V3.zero, glad = 0.0, low = 0.0
    /// An egg that is held or opens, or a goodbye.
    var cradle: Cradle?
    var asleep: Bool { doing == "Action_Sleep" }
    /// From where we look: a heading, from them to us.
    var us: Double { atan2(eye.back.x, eye.back.z) }
}

/// What happens in a country, and nowhere else. Arithmetic alone: it says what is to be seen, and never what somebody does about it.
protocol Scenery: Sendable {
    /// As it was in one moment of the web version: what chance and a creature had brought about by then.
    mutating func stand(_ here: [String: [[Double]]])
    mutating func step(_ a: Around)
    /// What its word calls up, round a place. way: 1 to the right, -1 to the left, if a finger went across.
    mutating func happen(at p: V3, way: Double?, _ a: Around)
    /// Somebody comes out of an egg there. If it says nothing else, that is its word.
    mutating func born(at p: V3, _ a: Around)
    /// How high its water stands at a place, if it has some.
    func water(_ x: Double, _ z: Double) -> Double?
    /// What its shaders are told, its lists, and its small lights.
    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame)
    /// Where one of its places is now, if that isn't always the same.
    func spot(_ place: String) -> Place.Corner?
    /// How quickly tracks go at a place beside their own healing, as a share a second: where the sea is, or where it snows. Nil if nowhere.
    func washes(_ land: Land) -> ((Double, Double) -> Double)?
    /// How high the water stands that mirrors, where that changes.
    var mirrors: Double? { get }
    /// What has changed in the picture of all lines on its ground, if it keeps one (Sheet.swift).
    mutating func drawing() -> [Sheet.Patch]
    /// What life says of this country, by the signal's name in the ontology, 0 to 1: how high the sea stands, or that a warm rain falls.
    mutating func hear(_ signal: String, _ level: Double)
}
extension Scenery {
    mutating func born(at p: V3, _ a: Around) { happen(at: p, way: nil, a) }
    func water(_ x: Double, _ z: Double) -> Double? { nil }
    func spot(_ place: String) -> Place.Corner? { nil }
    func washes(_ land: Land) -> ((Double, Double) -> Double)? { nil }
    var mirrors: Double? { nil }
    mutating func drawing() -> [Sheet.Patch] { [] }
    mutating func hear(_ signal: String, _ level: Double) {}
}

public struct Setting: Sendable {
    public internal(set) var meshes: [Mesh] = [], growths: [Growth] = [], pieces: [Piece] = []
    /// How high the water stands that mirrors all this, if there is some.
    var mirror: Double?
    /// How much further the camera looks down there, and how high it has to see over what grows, as a share of what it is elsewhere.
    var tilt = 0.0, over = 1.0
    /// How far off things still throw shadows, beside the sharp ones near by. Nil if nobody would see that: it costs a second map.
    public internal(set) var far: Double?
    /// Whether its ground remembers who has been there.
    public internal(set) var sheet = false
    /// What time of the year it is, if the place was made for one.
    var year: Year?
    /// What happens here. In a list of one: kept as it is, a value of any type makes `World`, which holds it, one that Swift treats as a whole, and then
    /// one part of it can't be changed by another ("overlapping accesses").
    private var one: [any Scenery]
    var scenery: any Scenery { get { one[0] } _modify { yield &one[0] } }
    init(_ s: any Scenery) { one = [s] }

    /// What of it there is to be seen in one picture.
    public struct Drawn: Sendable {
        /// A struct of the country's own, in rows of four, as its shaders have it.
        public var told: [F4] = []
        public var lists: [[F4]] = []
        /// For each kind of plants: what to draw, and what has to reach the graphics card first.
        public var plants: [[Planting.Range]] = [], fresh: [[Planting.Fresh]] = []
        /// The frame again, as it is seen from below the water.
        public var mirror: Frame?
        /// New lines on its ground, and how much snow lies on whoever is there, 0 to 1.
        public var sheet: [Sheet.Patch] = [], white: Float = 0
    }
    mutating func draw(_ a: Around, _ c: Country, _ m: Moment?, _ f: inout Frame) -> Drawn {
        var d = Drawn()
        for i in growths.indices { d.plants.append(growths[i].look(a.eye, a.land)); d.fresh.append(growths[i].taken()) }
        scenery.tell(a, c, &d, &f); year?.dress(&d, a, c); d.sheet = scenery.drawing()
        if let m { f.lamps(m.lamps.map { SIMD4($0) }, m.lampColors.map { V3($0) }, pools: f.lamp_color.0.w > 0) }
        if let level = scenery.mirrors { d.mirror = f.mirrored(a.eye, level, by: 0.02) } else if let level = mirror { d.mirror = f.mirrored(a.eye, level) }
        return d
    }
    /// A struct of rows of four, as a list of them.
    static func rows<T>(_ v: T) -> [F4] { withUnsafeBytes(of: v) { Array($0.bindMemory(to: F4.self)) } }
}

extension Frame {
    /// Small lights: where and how far they reach, and their color. pools: their light lies on the ground like something spilled, and not as a round disc.
    mutating func lamps(_ at: [SIMD4<Double>], _ colors: [V3], pools: Bool) {
        func l(_ i: Int) -> F4 { i < at.count ? F4(at[i]) : [0, -99, 0, 0] }
        func c(_ i: Int) -> F4 { let v = i < colors.count ? colors[i] : .zero; return F4(Float(v.x), Float(v.y), Float(v.z), pools ? 1 : 0) }
        lamp = (l(0), l(1), l(2), l(3), l(4), l(5)); lamp_color = (c(0), c(1), c(2), c(3), c(4), c(5))
    }
}

func row(_ v: V3, _ w: Double) -> F4 { F4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }

extension Place {
    /// Whether there are small lights, which cost something.
    public var lamps: Bool { country.lamps }
    /// What every place has: the things somebody can have, the sky, and how a setting says where it is.
    init(_ c: Country, _ land: Land, _ s: Setting, heal: Double = 9) {
        self.init(c, land); setting = s; tracks = Tracks(size: land.size, heal: heal)
        for (kind, mesh) in Mesh.things { props[kind] = meshes.count; meshes.append(mesh) }
        after = [Item(.sky)]; clouds = [(.zero, .zero)] // none of them is drawn, but the graphics card takes no empty list
    }
}
