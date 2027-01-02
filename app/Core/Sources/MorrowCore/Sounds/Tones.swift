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
    /// A finger: on the ground, and on what stands there.
    case grass, moss, snow, sand, stone, ember, water, seed, boulder, leaf, aurora, star, cloud, rib
    /// The ball, and something to eat.
    case caught, bounce, roll, fall, bite, chew, cheese
    case nestStraw, nestClose
    /// The whistle, and the three buttons.
    case whistle, call, feed, play
    /// Somebody says it.
    case hello, pet, no, sleep

    /// Who may be heard at once: four contacts, two shells, one egg that opens, one voice.
    enum Seat: Int, Sendable { case contact, shell, burst, voice; var many: Int { switch self { case .contact: 4; case .shell: 2; case .burst, .voice: 1 } } }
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
        case .seed: Way(stem: "seed", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.22))
        case .boulder: Way(stem: "boulder", takes: 3, fast: 0.95...1.05, dull: 4...7, feel: Impact(.rigid, 0.26))
        case .leaf: Way(stem: "leaf", takes: 3, fast: 0.94...1.06, dull: 4...6, feel: Impact(.soft, 0.14))
        case .aurora: Way(stem: "aurora", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .star: Way(stem: "star", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .cloud: Way(stem: "cloud", takes: 3, fast: 0.995...1.005, dull: 4...7)
        case .rib: Way(stem: "rib", takes: 3, fast: 1...1, dull: 4.6...7, feel: Impact(.light, 0.29))
        case .caught: Way(stem: "catch", takes: 3, fast: 0.96...1.04, dull: 3...5)
        case .bounce: Way(stem: "bounce", takes: 3, fast: 0.95...1.05, dull: 4...6)
        case .roll: Way(stem: "roll", takes: 3, fast: 1...1, dull: 3...5)
        case .fall: Way(stem: "fall", takes: 3, fast: 0.96...1.04, dull: 3.8...6, feel: Impact(.soft, 0.3))
        case .bite: Way(stem: "bite", takes: 3, fast: 0.975...1.025, dull: 5...7.5)
        case .chew: Way(stem: "chew", takes: 3, fast: 0.955...1.045, dull: 3.5...5.5)
        case .cheese: Way(stem: "cheese", takes: 3, fast: 0.96...1.05, dull: 3...5)
        case .nestStraw: Way(stem: "nest-straw", takes: 3, fast: 0.95...1.06, dull: 5...7, feel: Impact(.soft, 0.16))
        case .nestClose: Way(stem: "nest-close", takes: 3, fast: 0.94...1.04, dull: 3...5, feel: Impact(.soft, 0.26))
        case .whistle: Way(stem: "whistle", takes: 2, fast: 0.993...1.007, dull: 5...7)
        case .call: Way(stem: "call", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.light, 0.45))
        case .feed: Way(stem: "feed", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.soft, 0.34))
        case .play: Way(stem: "play", takes: 2, fast: 0.995...1.005, dull: 4...6, feel: Impact(.light, 0.38))
        case .hello: Way(stem: "pip-hello", takes: 2, fast: 0.975...1.025, dull: 6...10, seat: .voice)
        case .pet: Way(stem: "pip-pet", takes: 2, fast: 0.96...1.04, dull: 4...6, seat: .voice)
        case .no: Way(stem: "pip-no", takes: 2, fast: 0.98...1.02, dull: 5...8, seat: .voice)
        case .sleep: Way(stem: "pip-sleep", takes: 2, fast: 0.96...1.02, dull: 3...5, seat: .voice)
        }
    }
    /// What its files are called.
    var files: [String] { let w = way; return w.takes == 1 ? [w.stem] : (1...w.takes).map { self == .egg ? w.stem + ($0 < 10 ? "-0" : "-") + String($0) : w.stem + "-" + String($0) } }
    /// Where its first take lies in the bank. After all of them come the ribs of Bone desert, each with three takes of its own.
    var first: Int { Self.firsts[rawValue] }
    private static let firsts: [Int] = { var n = 0, l: [Int] = []; for t in allCases { l.append(n); n += t.way.takes }; return l }()
    static let count = allCases.reduce(0) { $0 + $1.way.takes }, ribs = 19
    /// How high a rib is, the longest first, in parts of that.
    static func high(rib i: Int) -> Double { [1, 1.125, 1.25, 1.5, 1.6667][i % 5] * pow(2, Double(i / 5)) }
    static func rib(_ note: Double) -> Int { (0..<ribs).min { abs(high(rib: $0) - note) < abs(high(rib: $1) - note) }! }
    /// What is heard of a place in the bank.
    static func of(_ take: Int) -> Tone { take >= count ? .rib : allCases.last { $0.first <= take }! }

    /// What a finger has come down on.
    init(_ k: Turf.Kind, in country: String) {
        self = switch k { case .grass: .grass; case .moss: .moss; case .snow: .snow; case .sand: .sand; case .stone: .stone; case .ember: .ember; case .water: .water; case .puff: .seed; case .rock: .boulder; case .leaf: .leaf; case .light: country == "snow" ? .aurora : .star; case .cloud: .cloud; case .bone: .rib }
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
    /// A finger: how often it has come down and on what the last time, and on what it is now (`Turf.Kind`).
    public var taps = 0, struck = 0, soil = 0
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
