// What there is to hear: each sound by its name, how many takes there are of it, how loud, how high and how bright it may be, whose place it takes, and what a hand feels with it. The files are in
// Resources/Sounds; where they come from is in tools/sounds. Nothing goes on without an end, and there is no wind (the owner, January 1): only single sounds, and silence between them.
import Foundation

/// What a motor in a phone does.
public struct Impact: Sendable, Equatable {
    public enum Kind: Sendable { case soft, light, rigid }
    public let kind: Kind, much: Double
    public init(_ kind: Kind, _ much: Double) { self.kind = kind; self.much = much }
    /// The three buttons.
    public static let call = Tone.call.way.feel!, feed = Tone.feed.way.feel!, play = Tone.play.way.feel!
}

enum Tone: Int, CaseIterable, Sendable {
    /// An egg: a tap for each of its twelve cracks, a piece that lands, somebody in there, somebody who looks out, and all of it.
    case egg, flake, knock, eye, burst
    /// What a finger meets: the ground, what grows there and what stands there, and the sky.
    case grass, moss, snow, sand, stone, ember, water, trunk, branch, boulder, pebble, scree, leaf, bush, seed, flower, reed, mushroom, shell, ice, icicle, steam, bone, birdFlush, cloud, star, aurora, sun, moon, rib
    /// The ball, and something to eat.
    case caught, bounce, roll, fall, bite, chew, cheese, broth
    /// Cloth, a nest, a box, and a hand that does something for somebody.
    case blanketTake, blanketDraw, blanketLay, blanketShake, nestStraw, nestClose, box, bandage, brush, strokeFur, strokeFeather, strokePlate, strokeSkin, splash, breath
    /// A foot that comes down, by what it comes down on.
    case stepGrass, stepMoss, stepSnow, stepSand, stepStone, stepEmber, stepWater, stepLeaf, stepWood, stepIce, stepBone
    /// The whistle, and the three buttons.
    case whistle, call, feed, play
    /// Something of a country, by itself (Details.swift): 60 of them, each with one take.
    case detail
    /// Somebody says it: one take for each throat that was recorded, and two for the first (Voices.swift).
    case hello, pet, no, sleep, afraid, hurt, hungry, joy, far

    /// Who may be heard at once: four contacts, two shells, one egg that opens, one voice, one thing of the country, two feet.
    enum Seat: Int, Sendable { case contact, shell, burst, voice, country, foot; var many: Int { switch self { case .contact: 4; case .shell, .foot: 2; case .burst, .voice, .country: 1 } } }
    /// dull: what lies above that many thousand Hz is softened, and how fast it is played: each is drawn anew every time.
    struct Way: Sendable { let stem: String, takes: Int, fast: ClosedRange<Double>, dull: ClosedRange<Double>; var loud = 1.0, seat = Seat.contact, feel: Impact? }

    var way: Way { Self.ways[rawValue] }
    private static let ways = allCases.map(\.made)
    private var made: Way {
        switch self {
        case .egg: Way(stem: "egg", takes: 12, fast: 1...1, dull: 6...10, seat: .shell)
        case .flake: Way(stem: "flake", takes: 2, fast: 0.96...1.04, dull: 5...9, loud: 0.84)
        case .knock: Way(stem: "knock", takes: 2, fast: 1...1, dull: 3...5)
        case .eye: Way(stem: "eye", takes: 1, fast: 0.99...1.01, dull: 5...8)
        case .burst: Way(stem: "burst", takes: 1, fast: 1...1, dull: 7...10, seat: .burst)
        case .grass: Way(stem: "grass", takes: 3, fast: 0.965...1.035, dull: 3.6...5.2, feel: Impact(.soft, 0.2))
        case .moss: Way(stem: "moss", takes: 3, fast: 0.94...1.06, dull: 3...5, feel: Impact(.soft, 0.15))
        case .snow: Way(stem: "snow", takes: 3, fast: 0.96...1.04, dull: 3.6...5.6, feel: Impact(.soft, 0.28))
        case .sand: Way(stem: "sand", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.15))
        case .stone: Way(stem: "stone", takes: 3, fast: 0.97...1.03, dull: 5...8, feel: Impact(.light, 0.32))
        case .ember: Way(stem: "ember", takes: 3, fast: 0.95...1.05, dull: 4...6, feel: Impact(.soft, 0.2))
        case .water: Way(stem: "water", takes: 3, fast: 0.95...1.05, dull: 4...7, feel: Impact(.soft, 0.24))
        case .trunk: Way(stem: "trunk", takes: 3, fast: 0.96...1.04, dull: 4...6, feel: Impact(.light, 0.28))
        case .branch: Way(stem: "branch", takes: 3, fast: 0.96...1.04, dull: 4...6, feel: Impact(.light, 0.2))
        case .boulder: Way(stem: "boulder", takes: 3, fast: 0.95...1.05, dull: 4...7, feel: Impact(.rigid, 0.26))
        case .pebble: Way(stem: "pebble", takes: 3, fast: 0.95...1.05, dull: 4...7, feel: Impact(.light, 0.25))
        case .scree: Way(stem: "scree", takes: 3, fast: 0.95...1.05, dull: 4...7, feel: Impact(.soft, 0.2))
        case .leaf: Way(stem: "leaf", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.14))
        case .bush: Way(stem: "bush", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.18))
        case .seed: Way(stem: "seed", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.22))
        case .flower: Way(stem: "flower", takes: 3, fast: 0.99...1.01, dull: 4...6, feel: Impact(.soft, 0.14))
        case .reed: Way(stem: "reed", takes: 3, fast: 0.99...1.01, dull: 4...6, feel: Impact(.soft, 0.14))
        case .mushroom: Way(stem: "mushroom", takes: 3, fast: 0.95...1.05, dull: 3...5, feel: Impact(.soft, 0.23))
        case .shell: Way(stem: "shell", takes: 3, fast: 0.99...1.01, dull: 5...7, feel: Impact(.light, 0.23))
        case .ice: Way(stem: "ice", takes: 3, fast: 0.99...1.01, dull: 5...7, feel: Impact(.light, 0.26))
        case .icicle: Way(stem: "icicle", takes: 3, fast: 0.99...1.01, dull: 5...7, feel: Impact(.light, 0.19))
        case .steam: Way(stem: "steam", takes: 3, fast: 0.95...1.05, dull: 4...6)
        case .bone: Way(stem: "bone", takes: 3, fast: 0.99...1.01, dull: 4...6, feel: Impact(.light, 0.24))
        case .birdFlush: Way(stem: "bird-flush", takes: 3, fast: 0.94...1.06, dull: 4...6)
        case .cloud: Way(stem: "cloud", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .star: Way(stem: "star", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .aurora: Way(stem: "aurora", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .sun: Way(stem: "sun", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .moon: Way(stem: "moon", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .rib: Way(stem: "rib", takes: 3, fast: 1...1, dull: 4.6...7, feel: Impact(.light, 0.29))
        case .caught: Way(stem: "catch", takes: 3, fast: 0.96...1.04, dull: 3...5)
        case .bounce: Way(stem: "bounce", takes: 3, fast: 0.95...1.05, dull: 4...6)
        case .roll: Way(stem: "roll", takes: 3, fast: 1...1, dull: 3...5)
        case .fall: Way(stem: "fall", takes: 3, fast: 0.96...1.04, dull: 3.8...6, feel: Impact(.soft, 0.3))
        case .bite: Way(stem: "bite", takes: 3, fast: 0.975...1.025, dull: 5...7.5)
        case .chew: Way(stem: "chew", takes: 3, fast: 0.955...1.045, dull: 3.5...5.5)
        case .cheese: Way(stem: "cheese", takes: 3, fast: 0.96...1.05, dull: 3...5)
        case .broth: Way(stem: "broth", takes: 3, fast: 0.95...1.05, dull: 4...6)
        case .blanketTake: Way(stem: "blanket-take", takes: 3, fast: 0.96...1.04, dull: 3...5, feel: Impact(.soft, 0.18))
        case .blanketDraw: Way(stem: "blanket-draw", takes: 3, fast: 0.9...1.08, dull: 3...5)
        case .blanketLay: Way(stem: "blanket-lay", takes: 3, fast: 0.93...1.04, dull: 2...4, feel: Impact(.soft, 0.22))
        case .blanketShake: Way(stem: "blanket-shake", takes: 3, fast: 0.96...1.05, dull: 4...6)
        case .nestStraw: Way(stem: "nest-straw", takes: 3, fast: 0.95...1.06, dull: 5...7, feel: Impact(.soft, 0.16))
        case .nestClose: Way(stem: "nest-close", takes: 3, fast: 0.94...1.04, dull: 3...5, feel: Impact(.soft, 0.26))
        case .box: Way(stem: "box", takes: 3, fast: 0.91...1.04, dull: 4...6)
        case .bandage: Way(stem: "bandage", takes: 3, fast: 0.96...1.04, dull: 3...5, feel: Impact(.soft, 0.18))
        case .brush: Way(stem: "brush", takes: 3, fast: 0.93...1.07, dull: 4...7, feel: Impact(.soft, 0.2))
        case .strokeFur: Way(stem: "stroke-fur", takes: 3, fast: 0.92...1.08, dull: 3...5, feel: Impact(.soft, 0.12))
        case .strokeFeather: Way(stem: "stroke-feather", takes: 3, fast: 0.94...1.07, dull: 4...6, feel: Impact(.soft, 0.12))
        case .strokePlate: Way(stem: "stroke-plate", takes: 3, fast: 0.96...1.04, dull: 4...6, feel: Impact(.light, 0.16))
        case .strokeSkin: Way(stem: "stroke-skin", takes: 3, fast: 0.92...1.06, dull: 2...4, feel: Impact(.soft, 0.12))
        case .splash: Way(stem: "splash", takes: 3, fast: 0.88...1.08, dull: 4...7)
        case .breath: Way(stem: "breath", takes: 3, fast: 0.89...1.03, dull: 2...4, seat: .country)
        case .stepGrass: Way(stem: "step-grass", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepMoss: Way(stem: "step-moss", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepSnow: Way(stem: "step-snow", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepSand: Way(stem: "step-sand", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepStone: Way(stem: "step-stone", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepEmber: Way(stem: "step-ember", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepWater: Way(stem: "step-water", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepLeaf: Way(stem: "step-leaf", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepWood: Way(stem: "step-wood", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepIce: Way(stem: "step-ice", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .stepBone: Way(stem: "step-bone", takes: 3, fast: 0.97...1.03, dull: 4...4.8, seat: .foot)
        case .whistle: Way(stem: "whistle", takes: 2, fast: 0.993...1.007, dull: 5...7)
        case .call: Way(stem: "call", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.light, 0.45))
        case .feed: Way(stem: "feed", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.soft, 0.34))
        case .play: Way(stem: "play", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.light, 0.38))
        case .detail: Way(stem: "details", takes: 60, fast: 0.96...1.04, dull: 3...5, seat: .country)
        case .hello: Way(stem: "hello", takes: 8, fast: 0.975...1.025, dull: 6...10, seat: .voice)
        case .pet: Way(stem: "pet", takes: 8, fast: 0.96...1.04, dull: 4...6, seat: .voice)
        case .no: Way(stem: "no", takes: 8, fast: 0.98...1.02, dull: 5...8, seat: .voice)
        case .sleep: Way(stem: "sleep", takes: 8, fast: 0.96...1.02, dull: 3...5, seat: .voice)
        case .afraid: Way(stem: "afraid", takes: 7, fast: 0.98...1.02, dull: 4...6, seat: .voice)
        case .hurt: Way(stem: "hurt", takes: 7, fast: 0.98...1.02, dull: 4...6, seat: .voice)
        case .hungry: Way(stem: "hungry", takes: 7, fast: 0.97...1.03, dull: 4...7, seat: .voice)
        case .joy: Way(stem: "play", takes: 7, fast: 0.97...1.03, dull: 5...8, seat: .voice)
        case .far: Way(stem: "far", takes: 7, fast: 0.98...1.02, dull: 2...3, seat: .voice)
        }
    }
    /// What its files are called.
    var files: [String] {
        let w = way; if self == .detail { return Detail.all.map(\.file) }; if w.seat == .voice { return Throats.all.enumerated().flatMap { i, o in i == 0 && w.takes > Throats.all.count ? [1, 2].map { "\(o.stem)-\(w.stem)-\($0)" } : ["\(o.stem)-\(w.stem)"] } }
        return w.takes == 1 ? [w.stem] : (1...w.takes).map { self == .egg ? w.stem + ($0 < 10 ? "-0" : "-") + String($0) : w.stem + "-" + String($0) }
    }
    /// Where its first take lies in the bank. After all of them come the ribs of Bone desert, each with three takes of its own.
    var first: Int { Self.firsts[rawValue] }
    private static let firsts: [Int] = { var n = 0, l: [Int] = []; for t in allCases { l.append(n); n += t.way.takes }; return l }()
    static let count = allCases.reduce(0) { $0 + $1.way.takes }, ribs = 19
    /// How high a rib is, the longest first, in parts of that.
    static func high(rib i: Int) -> Double { [1, 1.125, 1.25, 1.5, 1.6667][i % 5] * pow(2, Double(i / 5)) }
    static func rib(_ note: Double) -> Int { (0..<ribs).min { abs(high(rib: $0) - note) < abs(high(rib: $1) - note) }! }
    /// What is heard of a place in the bank.
    static func of(_ take: Int) -> Tone { take >= count ? .rib : owners[take] }
    private static let owners: [Tone] = allCases.flatMap { t in [Tone](repeating: t, count: t.way.takes) }

    /// What a finger has come down on. upright: on something that stands there, and not on the ground.
    init(_ k: Turf.Kind, in country: String, upright: Bool = false) {
        self = switch k { case .grass: .grass; case .moss: .moss; case .snow: upright ? .trunk : .snow; case .sand: .sand; case .stone: .stone; case .ember: .ember; case .water: .water; case .puff: .seed; case .rock: .boulder; case .leaf: .leaf; case .light: country == "snow" ? .aurora : .star; case .cloud: .cloud; case .bone: .rib }
    }
    /// By what something is made of (`Matter`, Kit/Asked.swift); name: the function that colors it; size: about how large all of it is, in metres. Nil: it is for the eyes only.
    init?(matter: String, name: String = "", size: Double = 1, night: Bool = false) {
        switch matter {
        case "wood": self = size > 0.8 ? .trunk : .branch
        case "stone": self = size > 0.45 ? .boulder : .pebble
        case "rubble": self = .scree
        case "leaf": self = name.contains("crown") || name.contains("cushion") || name.contains("heap") || name == "fern" || size > 1.2 ? .bush : .leaf
        case "flower": self = .flower
        case "reed": self = .reed
        case "mushroom": self = .mushroom
        case "shell": self = .shell
        case "ice": self = name.contains("icicle") ? .icicle : .ice
        case "ember": self = .ember
        case "steam": self = .steam
        case "bone": self = .bone
        case "water": self = .water
        case "cloud": self = .cloud
        case "star": self = .star
        case "disc": self = night ? .moon : .sun
        case "snow": self = .snow
        case "sand": self = .sand
        case "earth": self = .moss
        case "beast": self = .birdFlush
        default: return nil // hills: far off, one hears nothing
        }
    }
}

/// What only one country has to be heard of. much: how much of its happening there is now, 0 to 1: rain, cloud, lights, a wave of warmth. level: how high the
/// sea stands, 0 to 1. count: how often somebody has called; who did it last: 0 whoever lives there, 1 the echo, 2 the third voice.
public struct Own: Sendable, Equatable {
    public var much, level: Double, count, who: Int
    /// Weather, which comes to every country: how hard it rains and snows, 0 to 1, and how often the sky has turned light from lightning.
    public var rain = 0.0, snow = 0.0, claps = 0
    /// How much higher than others of its kind what it came down on sounds, and how loud, 0 to 1.
    public var note = 1.0, force = 1.0
    /// A finger: how often it has come down and on what the last time, and on what it is now (`Turf.Kind`). upright: the last time it was something that stands there.
    public var taps = 0, struck = 0, soil = 0, upright = false
    /// What it is made of (`Matter`), the function that colors it, and about how large it is, if that was asked. Nil: a wall, the ground, or what only this country has.
    public var matter: String?, name = "", size = 1.0, night = false
    public init(much: Double = 0, level: Double = 0.5, count: Int = 0, who: Int = 0) { self.much = much; self.level = level; self.count = count; self.who = who }
}
/// Scenery that has something to be heard. Whoever doesn't say so has nothing but what a finger does there.
protocol Sounding { var sounds: Own { get } }
extension Tide: Sounding { var sounds: Own { Own(level: heard) } }
extension Snow: Sounding { var sounds: Own { var o = Own(much: clamp(max(heard, follows.much * 0.8))); o.snow = clamp(falls); return o } }
extension Rain: Sounding { var sounds: Own { var o = Own(much: clamp(hard)); o.claps = claps; return o } }
extension Marsh: Sounding { var sounds: Own { Own(much: gathers ? 1 : 0) } }
extension Canyon: Sounding { var sounds: Own { Own(much: third > 0 ? 1 : 0, count: said.count, who: said.who) } }
extension Heath: Sounding { var sounds: Own { Own(much: clamp(waves.map(\.w).max() ?? 0)) } }
extension High: Sounding { var sounds: Own { Own(much: clamp(mist)) } }
extension Bones: Sounding { var sounds: Own { Own(much: clamp(fall)) } }
