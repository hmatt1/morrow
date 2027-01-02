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
import struct MorrowBeasts.Boxed

enum Countries {
    /// Those with a file of their own. Only Wind country is older (Place.swift).
    static let all: [(id: String, make: @Sendable (Country) -> Place)] = [("marsh", { .marsh($0) }), ("wood", { .wood($0) }), ("tide", { .tide($0) }), ("heath", { .heath($0) }), ("canyon", { .canyon($0) }), ("snow", { .snow($0) }), ("rain", { .rain($0) }), ("high", { .high($0) }), ("bones", { .bones($0) })]

    /// Its word.
    struct Said: Codable, Sendable { struct Word: Codable, Sendable { let says, aloud: String }; let word: Word }
    static let said: [String: Said] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, Country.read("country-" + $0.id)) })
    static let more: [Country] = all.map { Country.read("country-" + $0.id) }
    /// Those that are there: one can go there, and look into them.
    static let whole: Set<String> = Set(["wind"] + all.map(\.id))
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

/// A picture of a country's own that its shaders read, as 10: square, without a seam, four numbers a place, and every smaller one of it down to a single place.
public struct Chart: Sendable {
    public let size: Int
    /// In halves of a float, as graphics cards have them.
    public let levels: [[UInt16]]
    init(_ size: Int, _ d: [Float]) {
        self.size = size; var l = [d], n = size
        while n > 1 { // each place of the next one is the middle of four
            let m = n / 2, w = l[l.count - 1]; var s = [Float](repeating: 0, count: m * m * 4)
            for j in 0..<m { for i in 0..<m { for c in 0..<4 { let a = (j * 2 * n + i * 2) * 4 + c, b = a + n * 4; s[(j * m + i) * 4 + c] = (w[a] + w[a + 4] + w[b] + w[b + 4]) / 4 } } }
            l.append(s); n = m
        }
        levels = l.map { $0.map(Self.half) }
    }
    /// The nearest half to a number.
    static func half(_ x: Float) -> UInt16 {
        let b = x.bitPattern, sign = UInt16((b >> 16) & 0x8000), e = Int((b >> 23) & 255) - 112, m = (b & 0x7fffff) | 0x800000
        if e >= 31 { return sign | 0x7c00 }; if e < -10 { return sign }
        let shift = UInt32(e > 0 ? 13 : 14 - e), rest = m & ((1 << shift) - 1), middle = UInt32(1) << (shift - 1); var h = m >> shift; if rest > middle || (rest == middle && h & 1 == 1) { h += 1 }
        return sign | UInt16(e > 0 ? (UInt32(e - 1) << 10) + h : h)
    }
}

/// How something is drawn: the names of functions in Morrow/*.metal.
public struct Way: Sendable, Hashable {
    public let corner, color: String, shadow: String?
    /// both: it is seen from both sides. clear: it is mixed with what is behind it and hides nothing, so it comes last.
    public let both, clear: Bool
    /// Its color says how much of each pixel it covers, and it may say its own depth, as clouds do: for balls of steam, each a square that knows it is round.
    public let soft: Bool
    init(_ corner: String, _ color: String, shadow: String? = nil, both: Bool = false, clear: Bool = false, soft: Bool = false) { self.corner = corner; self.color = color; self.shadow = shadow; self.both = both; self.clear = clear; self.soft = soft }
}

/// Something to be drawn in a setting.
public struct Piece: Sendable {
    /// A mesh once; the nth kind of plants; or a mesh for each entry of the picture's nth list, which has so many rows an entry. always: of the setting's nth
    /// list, which never changes.
    public enum Of: Sendable { case mesh(Int), plants(Int), each(mesh: Int, list: Int, rows: Int), always(mesh: Int, list: Int, rows: Int) }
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
    /// Where their head is and how large, if that is known, and how far all of them reaches from their middle.
    var head: SIMD4<Double>?, reach = 1.1
    /// What of them is near the ground or moves plants aside: x, y, z, how wide. Feet are among them.
    var feet: [SIMD4<Double>] = []
    /// Where on their back something would sit or land, and how glad and how low they are, 0 to 1.
    var back = V3.zero, glad = 0.0, low = 0.0
    /// An egg that is tapped or opens, or a goodbye.
    var cradle: Cradle?
    var asleep: Bool { doing == "Action_Sleep" }
    /// From where we look: a heading, from them to us.
    var us: Double { atan2(eye.back.x, eye.back.z) }
}

/// What a country leaves on its ground by itself, besides the footprints there are everywhere: worn along a way, pressed down, or all that is worn gone.
enum Tread: Sendable { case wear([(Double, Double)], Double), press(Double, Double, Double, Double), forget }

/// What a finger has come down on.
enum Beneath: Sendable { case ground, water, wall }
/// Something upright that a finger has met: where, how it sounds, and how much comes off it: dust, or drops if it is wet. note: how much higher it sounds than the
/// lowest of its kind. which: its number.
struct Upright: Sendable { let at: V3, kind: Turf.Kind; var bits = 9, wet = false, note = 1.0, which = 0 }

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
    /// Something has touched it there. It knows where its water is, and says whether there are rings now.
    mutating func ring(_ x: Double, _ z: Double, _ strength: Double, _ land: Land) -> Bool
    /// A finger has come down there, and the country does what only it does. At once: nobody has asked life yet.
    mutating func down(_ p: V3, on: Beneath, _ a: Around)
    /// What stands upright in it and isn't land, such as the walls of a canyon or a large leaf: what of it one meets from a place along a way. Nil if the land or the sky is
    /// before it.
    func wall(_ from: V3, _ way: V3, _ land: Land) -> Upright?
    /// It does by itself, smaller, what it does under a finger, somewhere one sees it (Kit/Signs.swift). turn: how often there has been one. Nil: not just now.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign?
    /// Somebody has just found what this country does on its ground. Walls, sky and things of its own needn't say so.
    var discovered: Bool { get }
    /// Whether its sky answers a finger there, at that hour, and then: a finger is there in it, or is gone.
    func answers(sky way: V3, hour: Double) -> Bool
    mutating func sky(_ way: V3?, _ a: Around)
    /// What of its own moves and can be touched, where it is now, and which one (Kit/Asked.swift). `marvel` is told when one is.
    func moving(_ a: Around) -> [Moving]
    /// Something has been tapped. True: the country does something of its own about it, and it doesn't answer by what it is made of.
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool
    /// What it has thrown up since this was last asked (Kit/Answers.swift).
    mutating func thrown() -> [Thrown]
    /// A finger has drawn from one place to another, so wide, or has only come down there.
    mutating func line(_ from: V3, _ to: V3, _ wide: Double)
    /// What its shaders are told, its lists, and its small lights.
    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame)
    /// Where one of its places is now, if that isn't always the same.
    func spot(_ place: String) -> Place.Corner?
    /// Which of its own things lies under a finger. near: how far that is from a place in the world, in points. on: where on the land it is.
    func under(_ near: (V3) -> Double, _ on: Spot?) -> Int?
    /// That one has been touched. True: this was its word, said to this one thing, and life is told.
    mutating func touch(_ thing: Int, _ a: Around) -> Bool
    /// What is happening just now that is worth a line of its own, by its name in the ontology, and where somebody would look then.
    var news: String? { get }
    var sight: V3? { get }
    /// Where somebody of the same shape stands who is only an echo (Kit/Echo.swift).
    var echo: Echo.Stand? { get }
    /// How quickly tracks go at a place beside their own healing, as a share a second: where the sea is, or where it snows. Nil if nowhere.
    func washes(_ land: Land) -> ((Double, Double) -> Double)?
    /// How high the water stands that mirrors, where that changes.
    var mirrors: Double? { get }
    /// What has changed in the picture of all lines on its ground, if it keeps one (Sheet.swift).
    mutating func drawing() -> [Sheet.Patch]
    /// What life says of this country, by the signal's name in the ontology, 0 to 1: how high the sea stands, or that a warm rain falls.
    mutating func hear(_ signal: String, _ level: Double)
    /// What it leaves on the ground since this was last asked.
    mutating func tread() -> [Tread]
    /// Its word was said so many seconds ago, by the clock, and nobody has looked since.
    mutating func resume(after seconds: Double)
}
extension Scenery {
    mutating func born(at p: V3, _ a: Around) { happen(at: p, way: nil, a) }
    func water(_ x: Double, _ z: Double) -> Double? { nil }
    mutating func ring(_ x: Double, _ z: Double, _ strength: Double, _ land: Land) -> Bool { false }
    mutating func line(_ from: V3, _ to: V3, _ wide: Double) {}
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {}
    func wall(_ from: V3, _ way: V3, _ land: Land) -> Upright? { nil }
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? { nil }
    var discovered: Bool { false }
    func answers(sky way: V3, hour: Double) -> Bool { false }
    mutating func sky(_ way: V3?, _ a: Around) {}
    func moving(_ a: Around) -> [Moving] { [] }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool { false }
    mutating func thrown() -> [Thrown] { [] }
    func washes(_ land: Land) -> ((Double, Double) -> Double)? { nil }
    var mirrors: Double? { nil }
    var news: String? { nil }
    var sight: V3? { nil }
    var echo: Echo.Stand? { nil }
    mutating func tread() -> [Tread] { [] }
    mutating func resume(after seconds: Double) {}
    func spot(_ place: String) -> Place.Corner? { nil }
    func under(_ near: (V3) -> Double, _ on: Spot?) -> Int? { nil }
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { false }
    mutating func drawing() -> [Sheet.Patch] { [] }
    mutating func hear(_ signal: String, _ level: Double) {}
}

public struct Setting: Sendable {
    public internal(set) var meshes: [Mesh] = [], growths: [Growth] = [], pieces: [Piece] = []
    /// Lists that never change, and a picture of its own.
    public internal(set) var always: [[F4]] = [], chart: Chart?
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
    /// What stands in it, for a finger (Kit/Asked.swift).
    var stands = Stands()
    /// Where nobody sees any land, though the land says how high it is there: beyond an edge.
    var void: (@Sendable (_ x: Double, _ z: Double) -> Bool)?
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
        @Boxed public var mirror: Frame? = nil
        /// And with somebody of stone in it (Echo.swift).
        @Boxed public var other: Frame? = nil
        /// New lines on its ground, and how much snow lies on whoever is there, 0 to 1.
        public var sheet: [Sheet.Patch] = [], white: Float = 0
        /// And with `to_own` as an eye instead of the sun: the outline of whoever lives here, as a shadow map that the country's shaders read as 9.
        @Boxed public var outline: Frame? = nil
        /// What isn't to be seen now, by the function that colors it.
        public var hides: Set<String> = []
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
    init(_ c: Country, _ land: Land, _ s: Setting, heal: Double = 9, crust: Crust? = nil, clouds heaps: [(F4, F4)] = []) {
        self.init(c, land, crust); var s = s; s.stands = Stands(s); setting = s; tracks = Tracks(size: land.size, heal: heal)
        for (kind, mesh) in Mesh.things + Mesh.gifts + [("Cloth", .sheet(Cloth.n))] { props[kind] = meshes.count; meshes.append(mesh) }
        after = [Item(.sky)] + (heaps.isEmpty ? [] : [Item(.clouds)]); clouds = heaps.isEmpty ? [(.zero, .zero)] : heaps // without any, the graphics card still takes no empty list
    }
}
