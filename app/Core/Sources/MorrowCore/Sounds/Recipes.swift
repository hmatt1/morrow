// What each country sounds of: one list for each, and Soundscape.swift plays it. Wind country has Bed.swift. Nothing here is louder than the wind there.
import Foundation

struct Recipe: Sendable {
    /// Noise that is let through near one pitch: wind, water, leaves, steam.
    struct Stream: Sendable {
        /// Hz, and how much of its neighbors comes with it: 0.1 whistles, 1 rushes.
        var pitch: Double, wide = 0.8
        /// How loud it is by itself, and how much louder by the wind, by what happens there, and by how high the sea stands.
        var loud = 0.0, wind = 0.0, much = 0.0, level = 0.0
        /// It comes and goes: every so many seconds, how deeply, how suddenly it comes, and how much higher it gets.
        var every = 0.0, deep = 0.0, steep = 0.0, rise = 0.0
        /// How much higher a gust makes it. lean: to which side, or how far it goes to and fro. bright: with all that hisses.
        var gust = 0.0, lean = 0.0, day = 1.0, night = 1.0, bright = false
    }
    /// A cricket: its pitch, how often a second it begins, how much of that time it sings and in how many strokes; how slowly it takes rests and how long they
    /// are (-1: none); how much of it is left by day.
    struct Insect: Sendable { var pitch: Double, often: Double, part = 0.35, strokes = 3, loud: Double, right: Double, rests = 0.07, shy = -0.3, day = 0.0 }
    enum Song: Sendable {
        case drip, bubble, frog, tap, crack, ice, pebbles, creak, knocks, owl, flute, lark, cry, bee, glass
        /// Somebody sings it who would rather not in the rain. Frogs would.
        var lives: Bool { [.knocks, .owl, .flute, .lark, .cry, .bee].contains(self) }
    }
    /// Somebody or something that is heard now and then. pitch and how far that varies; every: seconds; always: 0 if it only comes with what happens there.
    struct Singer: Sendable { var song: Song, pitch: Double, about = 0.12, every: ClosedRange<Double>, loud: Double, always = 1.0, day = 1.0, night = 1.0, much = 0.0, back = 0.3 }
    /// What the land throws back: after how long on each side, how much, how often again, and how dull it has become (1: not at all).
    struct Back: Sendable { var after = (0.31, 0.37), much = 0.0, again = 0.3, dull = 0.25 }

    let id: String
    var loud = 0.9, dull = 0.11, streams: [Stream] = [], singers: [Singer] = [], insects: [Insect] = []
    /// Tones that are always there, each with its share, and how loud all of them are, by themselves and by what happens.
    var hum: [(pitch: Double, loud: Double)] = [], humLoud = (0.0, 0.0)
    /// What it sounds like to walk there.
    var brush = (pitch: 3300.0, wide: 1.1, loud: 0.085)
    var back = Back()
    /// How much of everything that sings falls silent when it happens, and whether somebody's calls are heard.
    var hushes = 0.0, calls = false

    static let all: [Recipe] = [tide, marsh, canyon, snow, wood, heath, rain, bones, high]

    /// The sea, which is a long way off when it is out, and round one's feet when it is in. By day a gull.
    static let tide = Recipe(id: "tide", loud: 1.1, streams: [
        .init(pitch: 380, wide: 0.9, loud: 0.05, wind: 0.05, level: 0.42, every: 9.5, deep: 0.85, steep: 0.55, rise: 0.5, lean: 0.25), .init(pitch: 900, wide: 1, loud: 0.02, level: 0.3, every: 9.5, deep: 0.97, steep: 0.8, rise: 0.9, lean: 0.35),
        .init(pitch: 2600, wide: 1.3, loud: 0.004, level: 0.032, every: 6.7, deep: 0.95, steep: 0.3, rise: 0.3, lean: 0.5, bright: true), .init(pitch: 300, wide: 0.8, loud: 0.13, every: 23, deep: 0.5), .init(pitch: 560, wide: 0.5, wind: 0.5, gust: 0.9)],
        singers: [.init(song: .cry, pitch: 1500, every: 14...48, loud: 0.03, night: 0.03, back: 0.5), .init(song: .bubble, pitch: 1300, about: 0.5, every: 0.15...1.3, loud: 0.016)],
        brush: (1500, 1.2, 0.07), back: Back(after: (0.43, 0.52), much: 0.35, again: 0.25, dull: 0.2))

    /// Still water. Drips, and at night crickets from all sides, and frogs who have something to say about it. Where the lights gather there is a sound like glass.
    static let marsh = Recipe(id: "marsh", loud: 1.5, streams: [.init(pitch: 420, wide: 0.7, loud: 0.07, wind: 0.5, gust: 0.8), .init(pitch: 2900, wide: 1.2, loud: 0.004, wind: 0.05, lean: 0.2, bright: true)],
        singers: [.init(song: .drip, pitch: 620, about: 0.35, every: 0.7...4.5, loud: 0.085, back: 0.6), .init(song: .frog, pitch: 330, about: 0.25, every: 5...17, loud: 0.05, day: 0.12, back: 0.5), .init(song: .glass, pitch: 880, about: 0, every: 0.4...1.3, loud: 0.022, always: 0, much: 1, back: 0.8)],
        insects: [.init(pitch: 4150, often: 0.95, loud: 0.02, right: 0.15), .init(pitch: 4480, often: 1.18, loud: 0.013, right: 0.85, rests: 0.05), .init(pitch: 3820, often: 0.72, strokes: 4, loud: 0.011, right: 0.6, rests: 0.043), .init(pitch: 5200, often: 0.11, part: 0.8, strokes: 90, loud: 0.005, right: 0.35, rests: 0.031, shy: 0, day: 0.5)],
        brush: (1100, 0.9, 0.08), back: Back(after: (0.19, 0.23), much: 0.4, again: 0.35, dull: 0.3))

    /// Hardly any wind, and that goes through a narrow place. A pebble falls for a long time, and everything is said again from the other side.
    static let canyon = Recipe(id: "canyon", loud: 1.1, streams: [.init(pitch: 460, wide: 0.22, loud: 0.06, wind: 0.42, every: 17, deep: 0.5, rise: 0.25, gust: 0.5, lean: 0.3), .init(pitch: 690, wide: 0.16, loud: 0.014, wind: 0.2, every: 11, deep: 0.8, rise: 0.15, gust: 0.4, lean: -0.3), .init(pitch: 1900, wide: 1.2, loud: 0.005, bright: true)],
        singers: [.init(song: .pebbles, pitch: 2100, about: 0.25, every: 11...38, loud: 0.07, back: 0.9), .init(song: .cry, pitch: 1150, every: 19...60, loud: 0.028, night: 0.05, back: 1), .init(song: .drip, pitch: 760, every: 2.5...8, loud: 0.05, back: 0.7)],
        insects: [.init(pitch: 3600, often: 0.6, strokes: 2, loud: 0.006, right: 0.7, rests: 0.05, shy: 0.1)], brush: (2300, 0.9, 0.05), back: Back(after: (0.83, 1.19), much: 0.62, again: 0.34, dull: 0.16), calls: true)

    /// Snow takes the sound out of everything. What is left: a little air, the river's ice, which answers the cold, and steps. Under the sky's lights, very far
    /// off, something that may be them.
    static let snow = Recipe(id: "snow", loud: 1.4, dull: 0.07, streams: [.init(pitch: 300, wide: 0.7, loud: 0.1, wind: 0.5, every: 19, deep: 0.4, gust: 0.4)],
        singers: [.init(song: .ice, pitch: 330, about: 0.3, every: 16...55, loud: 0.05, day: 0.6, back: 0.9), .init(song: .glass, pitch: 523, about: 0, every: 0.9...2.6, loud: 0.02, always: 0, much: 1, back: 1), .init(song: .tap, pitch: 420, every: 20...70, loud: 0.03, back: 0.1)],
        brush: (2700, 0.5, 0.11), back: Back(after: (0.61, 0.77), much: 0.5, again: 0.45, dull: 0.1))

    /// A roof of leaves, very high up. Trunks that have stood for a long time and say so. By day somebody knocks and somebody plays the flute, at night an owl.
    static let wood = Recipe(id: "wood", loud: 1.4, streams: [.init(pitch: 640, wide: 0.9, loud: 0.11, wind: 0.75, every: 13, deep: 0.55, rise: 0.2, gust: 0.5, lean: 0.25), .init(pitch: 2400, wide: 1.3, loud: 0.006, wind: 0.05, every: 8.3, deep: 0.7, lean: -0.3, bright: true), .init(pitch: 1250, wide: 0.5, loud: 0.035, lean: 0.6)],
        singers: [.init(song: .flute, pitch: 1450, about: 0.06, every: 9...31, loud: 0.034, night: 0, back: 1), .init(song: .knocks, pitch: 950, every: 21...70, loud: 0.045, night: 0, back: 0.9), .init(song: .creak, pitch: 215, every: 15...50, loud: 0.022, back: 0.6), .init(song: .owl, pitch: 395, about: 0.05, every: 13...40, loud: 0.05, day: 0, back: 1), .init(song: .drip, pitch: 700, every: 3...11, loud: 0.03, back: 0.6)],
        brush: (1900, 1, 0.08), back: Back(after: (0.27, 0.36), much: 0.55, again: 0.5, dull: 0.18))

    /// The ground hums, so low that one hears only what lies over it. Stone cracks as it cools, the bowl bubbles, and steam breathes out. A wave of warmth makes
    /// the hum swell.
    static let heath = Recipe(id: "heath", loud: 1.1, streams: [.init(pitch: 340, wide: 0.7, loud: 0.1, wind: 0.5, gust: 0.7), .init(pitch: 3400, wide: 1.4, loud: 0.017, much: 0.012, every: 7.3, deep: 0.94, steep: 0.5, lean: 0.55, bright: true), .init(pitch: 2300, wide: 1.2, loud: 0.01, every: 11.9, deep: 0.97, steep: 0.7, lean: -0.6, bright: true)],
        singers: [.init(song: .crack, pitch: 1250, about: 0.4, every: 0.5...4.5, loud: 0.06, much: 1.5, back: 0.3), .init(song: .bubble, pitch: 410, about: 0.35, every: 0.2...1.1, loud: 0.045, back: 0.1)],
        hum: [(219, 0.5), (219.27, 0.35), (292, 0.28), (292.19, 0.2), (366, 0.13), (438.6, 0.08)], humLoud: (0.013, 0.05), brush: (1400, 0.8, 0.07), back: Back(after: (0.23, 0.29), much: 0.3, again: 0.3, dull: 0.25))

    /// Water goes down one step after another, all day. When it rains it rains on leaves as large as roofs. At night the frogs, and they know each other.
    static let rain = Recipe(id: "rain", loud: 1.25, streams: [.init(pitch: 850, wide: 0.9, loud: 0.12, lean: -0.35), .init(pitch: 1500, wide: 0.7, loud: 0.04, every: 5.1, deep: 0.3, lean: 0.5), .init(pitch: 420, wide: 0.7, loud: 0.05, wind: 0.4, gust: 0.7), .init(pitch: 1100, wide: 1.2, much: 0.5), .init(pitch: 3800, wide: 1.5, much: 0.06, bright: true)],
        singers: [.init(song: .bubble, pitch: 1100, about: 0.5, every: 0.03...0.2, loud: 0.028, back: 0.2), .init(song: .tap, pitch: 520, about: 0.4, every: 0.05...0.25, loud: 0.06, always: 0, much: 2.5, back: 0.2), .init(song: .frog, pitch: 420, about: 0.3, every: 3...10, loud: 0.042, day: 0.15, much: 0.3, back: 0.5), .init(song: .drip, pitch: 540, about: 0.4, every: 1.2...5, loud: 0.06, back: 0.4)],
        insects: [.init(pitch: 4700, often: 0.5, part: 0.6, strokes: 9, loud: 0.009, right: 0.8, rests: 0.06, day: 0.15)], brush: (1000, 0.8, 0.09), back: Back(after: (0.17, 0.22), much: 0.35, again: 0.3, dull: 0.3), hushes: 0.6)

    /// Dry wind, and sand in it. Over the ribs it plays on them as one blows over a bottle. After a long time rain: then it drums, and smells, and is over.
    static let bones = Recipe(id: "bones", loud: 1.4, streams: [.init(pitch: 400, wide: 0.8, loud: 0.08, wind: 0.6, gust: 0.8), .init(pitch: 4300, wide: 1.5, loud: 0.003, wind: 0.04, every: 6.1, deep: 0.6, gust: 0.2, lean: 0.4, bright: true),
        .init(pitch: 262, wide: 0.045, loud: 0.008, wind: 0.09, every: 13, deep: 0.9, lean: -0.5), .init(pitch: 349, wide: 0.04, loud: 0.006, wind: 0.07, every: 17, deep: 0.95, lean: 0.5), .init(pitch: 1050, wide: 1.1, much: 0.38), .init(pitch: 3600, wide: 1.5, much: 0.045, bright: true)],
        singers: [.init(song: .tap, pitch: 380, about: 0.35, every: 0.05...0.3, loud: 0.055, always: 0, much: 2.5, back: 0.1), .init(song: .glass, pitch: 1046, about: 0, every: 9...30, loud: 0.011, day: 0, back: 1)],
        insects: [.init(pitch: 3350, often: 0.42, part: 0.25, strokes: 2, loud: 0.009, right: 0.25, rests: 0.06, shy: 0)], brush: (2000, 1.4, 0.06), back: Back(after: (0.47, 0.61), much: 0.35, again: 0.35, dull: 0.15), hushes: 1)

    /// Above the weather: a wide, even wind, bees, and a lark that nobody sees. When the cloud comes up it takes all that, and it is very quiet in there.
    static let high = Recipe(id: "high", loud: 1.4, streams: [.init(pitch: 520, wide: 0.7, loud: 0.11, wind: 0.8, much: -0.09, every: 21, deep: 0.3, rise: 0.2, gust: 0.8), .init(pitch: 3100, wide: 1.2, loud: 0.005, wind: 0.045, much: -0.02, lean: 0.2, bright: true), .init(pitch: 270, wide: 0.6, much: 0.13, every: 9, deep: 0.35)],
        singers: [.init(song: .lark, pitch: 3300, about: 0.1, every: 7...25, loud: 0.022, night: 0, back: 0.2), .init(song: .bee, pitch: 232, about: 0.1, every: 4...14, loud: 0.02, night: 0), .init(song: .glass, pitch: 392, about: 0, every: 2...5, loud: 0.012, always: 0, much: 0.8, back: 1)],
        insects: [.init(pitch: 4900, often: 0.33, part: 0.5, strokes: 8, loud: 0.005, right: 0.7, rests: 0.05, shy: 0.1, day: 0.4)], brush: (3200, 1.1, 0.085), back: Back(after: (0.53, 0.67), much: 0.25, again: 0.3, dull: 0.12), hushes: 0.95)
}

// What of each country's happening is heard.

extension Tide: Sounding { var sounds: Own { Own(level: clamp((level - Self.out) / (Self.full - Self.out))) } }
extension Snow: Sounding { var sounds: Own { var o = Own(much: clamp(heard)); o.snow = clamp(falls); return o } }
extension Rain: Sounding { var sounds: Own { var o = Own(much: clamp(hard)); o.claps = claps; return o } }
extension Marsh: Sounding { var sounds: Own { Own(much: gathers ? 1 : 0) } }
extension Canyon: Sounding { var sounds: Own { Own(much: third > 0 ? 1 : 0, count: said.count, who: said.who) } }
extension Heath: Sounding { var sounds: Own { Own(much: clamp(waves.map(\.w).max() ?? 0)) } }
extension High: Sounding { var sounds: Own { Own(much: clamp(mist)) } }
extension Bones: Sounding { var sounds: Own { Own(much: clamp(fall)) } }
