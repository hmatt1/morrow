// The first minute, in whichever country it is. Life draws where the egg lies (`eggLiesIn` in the ontology); this says where exactly that is, how one looks at
// it, what VoiceOver says, where one half of its shell goes, and what stays there when somebody has died. Resources/beginnings.json has all of it, by country.
//
// What happens there is the same rule everywhere. While somebody taps the egg, the country holds its breath, more with every crack: the wind lies down, and something of it
// comes nearer (`Around.cradle`). And when the shell breaks, the country says its own word by itself (`World.born`), before anybody knows that it has one.
import Foundation

public struct Beginning: Codable, Sendable {
    /// The ontology's place, and where in it: as somebody would have laid it down, with the country behind it.
    public let place: String, x, z, heading: Double
    /// From where one looks, how far off one is, how steeply one looks down, and how much higher than the egg: more sky, and the egg lower in the picture.
    public let side, near, pitch, rise: Double
    /// Where one half of the shell goes when it has fallen: x, z. The other one stays.
    public let goes: [Double]?
    /// What VoiceOver says of an egg nobody has touched yet, and of one that lies there after a goodbye: the first sentence. What has come up where somebody lay.
    public let found, next, stays: [String]

    public static let all: [String: Beginning] = Country.read("beginnings")
    public static func of(_ country: String) -> Beginning { all[country] ?? all["wind"]! }
}

/// An egg that is being tapped, one that has just opened, or the place where somebody lies who has died.
public struct Cradle: Sendable, Equatable {
    /// How far it has come under somebody's hands just now, 0 to 1; for how long it has been open, in seconds; and whether this is a goodbye.
    public var held = 0.0, born: Double?, gone = false
    public init(held: Double = 0, born: Double? = nil, gone: Bool = false) { self.held = held; self.born = born; self.gone = gone }
    /// From nothing to all of it and back, in the first ten seconds.
    var bright: Double { born.map { smooth(0, 1.6, $0) * (1 - smooth(8, 12, $0)) } ?? 0 }
}

extension Beginning {
    /// Nearer with every crack, and a step back when it opens, so that all of its shell is in the picture. far: how far it has come, 0 to 1.
    func lens(far: Double, open: Bool = false) -> Cast.Lens { .init(near: open ? near * 1.35 : near * (1 - 0.3 * far), pitch: pitch, slack: 0.3, lead: 0, rise: rise, side: side) }
}
