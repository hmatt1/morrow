// A body as the game has it, in the maker's words. `Bridge.swift` makes one of a creature's components.
import Foundation

public struct Body: Sendable, Equatable {
    /// What can be measured of a part, or of the body itself: the ontology's channels. A level that isn't there isn't there at 0.
    public enum Channel: String, CaseIterable, Sendable {
        case length, width, flatness, joining, bend, hardness, opening, seeing, pupil, white, down, hue, lightness, pattern, marking, markHue, glow, clearness, head, neck
    }
    public enum Way: String, Codable, Sendable { case stretch, spread, cover }

    public struct Part: Sendable, Equatable {
        public var id: String
        /// A region, `crown` `brow` `muzzle` `back` `underside`, or the id of another part.
        public var on: String
        public var along = 0.5, around = 0.0, leaning = 0.5, turned = 0.0, rolled = 0.0
        /// There are two of it, one the image of the other.
        public var mirrored = false
        public var way: Way?
        public var levels: [Channel: Double] = [:]
        /// Where a level of its own begins, if not where all do.
        public var starts: [Channel: Double] = [:]
        public init(id: String, on: String) { self.id = id; self.on = on }
    }

    public var id = "", name = ""
    /// The two traits that are looks.
    public var size = 0.4, coat = 0.2
    /// How far the body itself leans over from standing upright, and its measures.
    public var leaning = 0.5, levels: [Channel: Double] = [:]
    public var parts: [Part] = []
    /// Which parts have become one surface, by their ids. Nil: nobody says, and those with enough `joining` that lie near each other have.
    public var joined: Set<Set<String>>?
    public init() {}
}

// As it is written in creatures.json: every level beside the rest.
private struct Key: CodingKey {
    let stringValue: String; var intValue: Int? { nil }
    init(_ s: String) { stringValue = s }
    init?(stringValue s: String) { stringValue = s }
    init?(intValue: Int) { nil }
}
private typealias Row = KeyedDecodingContainer<Key>
private extension KeyedDecodingContainer<Key> {
    func number(_ k: String) throws -> Double? { try decodeIfPresent(Double.self, forKey: Key(k)) }
    func levels() throws -> [Body.Channel: Double] { var l: [Body.Channel: Double] = [:]; for k in Body.Channel.allCases { if let v = try number(k.rawValue) { l[k] = v } }; return l }
}

extension Body: Decodable {
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Key.self), b = try c.nestedContainer(keyedBy: Key.self, forKey: Key("body"))
        id = try c.decode(String.self, forKey: Key("id")); name = try c.decodeIfPresent(String.self, forKey: Key("name")) ?? id
        size = try c.number("size") ?? size; coat = try c.number("coat") ?? coat; leaning = try b.number("leaning") ?? leaning; levels = try b.levels()
        parts = try c.decodeIfPresent([Part].self, forKey: Key("parts")) ?? []
    }
    /// The 42 that were thought up for the web version, to draw somebody with while nobody has a life yet.
    public static let samples: [Body] = {
        guard let u = Bundle.module.url(forResource: "creatures", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }
        return (try? JSONDecoder().decode([Body].self, from: d)) ?? []
    }()
}

extension Body.Part: Decodable {
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: Key("id")); on = try c.decode(String.self, forKey: Key("on"))
        along = try c.number("along") ?? along; around = try c.number("around") ?? around; leaning = try c.number("leaning") ?? leaning; turned = try c.number("turned") ?? turned; rolled = try c.number("rolled") ?? rolled
        mirrored = try c.decodeIfPresent(Bool.self, forKey: Key("mirrored")) ?? false; way = try c.decodeIfPresent(Body.Way.self, forKey: Key("way")); levels = try c.levels()
        for (k, v) in try c.decodeIfPresent([String: Double].self, forKey: Key("starts")) ?? [:] { if let k = Body.Channel(rawValue: k) { starts[k] = v } }
    }
}
