// What is seen of the game outside of it: the widget, and a notification when something can't wait. The app puts one small file down whenever it is left, with
// the days to come in it: life is a value, and so a copy of it simply lives on ahead. Who shows the widget only reads that file, and asks nobody anything.
import Foundation

/// How it is from one moment on, as the widget shows it.
public struct Glimpse: Codable, Sendable, Equatable {
    /// Which picture there is of it: the names are those of wild/pages/words.json.
    public enum What: String, Codable, Sendable, CaseIterable { case ease, asleep, egg, old, gone, starving, freezing, hurt, ill, sneezing, nobody }
    public let at: Second, what: What
    /// The one sentence, and another if it needs somebody.
    public let says: String, help: String?
    /// What is spoken of it, if that is more than what is written.
    public var aloud: String?
    /// Only its name stands there.
    public var isName: Bool { [.ease, .asleep, .gone].contains(what) }
    /// Day 0, dusk .5, night 1, and the country.
    public let hour: Double, country: String
    /// Which picture belongs to it, for each size of a widget in `Outside.picture`. The looks of somebody change as they grow.
    public var picture: String { "\(country) \(what.rawValue) \(hour) \(looks)" }
    public let looks: Int
    /// The ground comes up higher and its letters are heavier, so that one sees it without any color.
    public var bad: Bool { help != nil }
}

/// What may be said when the phone is in a pocket. The list of what is never said is the artist's: that somebody is missed, that one hasn't been here, that one
/// is to come back.
public struct Call: Sendable, Equatable { public let at: Second, title: String, text: String, about: String }

public struct Outside: Codable, Sendable, Equatable {
    public static let file = "outside.json", version = 1
    public var version = Outside.version, glimpses: [Glimpse]
    /// As wide and as high as the widgets of a phone 393 wide, in points. Others show the same picture a little larger or smaller.
    public static let sizes: [(name: String, wide: Int, high: Int)] = [("small", 170, 170), ("medium", 364, 170), ("large", 364, 382)]
    /// How much of a widget the ground with its sentence covers, in points.
    public static func ground(_ size: String, bad: Bool) -> Double { (size == "large" ? 76 : 42) + (bad ? 24 : 0) + (size == "small" && !bad ? 6 : 0) }
    public static func picture(_ g: Glimpse, _ size: String) -> String { (g.picture + " " + size).replacingOccurrences(of: " ", with: "-") + ".jpg" }

    /// ahead: how life goes on if nobody comes, hour by hour. parted: of whom one has taken leave. What comes after a death isn't told here: that is met in
    /// the game, and nowhere else.
    public init(_ ahead: [Seen], parted: [EntityID], awaited: [EntityID] = [], country: String, light: (Second) -> Double) {
        glimpses = []; let words = Pages.words; var known: Second?
        for s in ahead {
            let b = s.beings.first { !parted.contains($0.id) }, hour = light(s.now), name = b?.name ?? words.one("nobody"), days = b.flatMap { b in b.hatched.map { Int((s.now - $0) / 172_800) } } ?? 0
            if known != nil, b?.death != nil { break }; known = s.now
            let what = Self.what(b, awaited: awaited), key = "widget." + what.rawValue, bad = [.starving, .freezing, .hurt, .ill].contains(what), says: String
            switch what {
            case .asleep: says = name
            case .ill, .sneezing: says = words.one("help." + (Words.first.first(where: b!.signs.contains) ?? ""), name)
            case .nobody: says = ""
            default: says = words.one(key, name)
            }
            var g = Glimpse(at: s.now, what: what, says: says, help: bad ? words.one("widget.help") : nil, hour: hour, country: country, looks: min(days, 7) + (b?.id ?? 0) * 10); if what == .ease || what == .asleep { g.aloud = name + " " + Words.all.does(b!) + "." }
            if let l = glimpses.last, l.what == g.what, l.hour == g.hour, l.looks == g.looks { continue }; glimpses.append(g)
        }
        // Nobody knows further than that. Then it only says who lives there.
        if let l = glimpses.last, let known { glimpses.append(Glimpse(at: known + 3600, what: l.what == .egg || l.what == .gone || l.what == .nobody ? l.what : .ease, says: l.what == .egg || l.what == .gone ? l.says : ahead[0].beings.first?.name ?? "", help: nil, hour: l.hour, country: country, looks: l.looks)) }
    }
    static func what(_ b: Being?, awaited: [EntityID]) -> Glimpse.What {
        guard let b else { return .nobody }; if b.death != nil { return .gone }; if b.hatched == nil || awaited.contains(b.id) { return .egg }
        for (sign, w) in [("Listless", Glimpse.What.starving), ("Shivering", .freezing), ("Limping", .hurt), ("Queasy", .ill), ("Cowering", .ill), ("Sneezing", .sneezing), ("Fading", .old)] where b.signs.contains("WarningSign_" + sign) { return w }
        return b.activity?.action == "Action_Sleep" ? .asleep : .ease
    }
    /// What goes on at a moment: the last that has begun by then.
    public func now(_ s: Second) -> Glimpse? { glimpses.last { $0.at <= s } ?? glimpses.first }
    /// How it looks in the country, for the app, which draws it: what it does, and what is to be seen of its state.
    public static func pose(_ w: Glimpse.What) -> (action: String?, signs: [String]) {
        switch w { case .asleep: ("Action_Sleep", []); case .old: (nil, ["WarningSign_Fading"]); case .starving: (nil, ["WarningSign_Listless"]); case .freezing: (nil, ["WarningSign_Shivering"]); case .hurt: (nil, ["WarningSign_Limping"]); case .ill: (nil, ["WarningSign_Queasy"]); case .sneezing: (nil, ["WarningSign_Sneezing"]); default: (nil, []) }
    }

    /// What can't wait, and when it begins if nobody comes: each only once, and nothing that there is already now, since whoever leaves has seen that. Nobody
    /// dies of what nobody has seen (WarningSeen in SIMULATION.md), so nobody is woken for it either: what begins in the night is said in the morning.
    public static func calls(_ ahead: [Seen], parted: [EntityID], awaited: [EntityID] = [], offset: (Second) -> Int) -> [Call] {
        guard let now = ahead.first else { return [] }; var said = Set<String>(), out: [Call] = []; let p = Pages.words
        func about(_ s: Seen) -> [(String, String)] {
            guard let b = s.beings.first(where: { !parted.contains($0.id) }), b.death == nil else { return [] }; let name = b.name ?? p.one("nobody")
            if b.hatched == nil || awaited.contains(b.id) { return b.hatched != nil ? [("knocked", name)] : [] }
            return b.signs.filter { p.has("call." + $0) }.map { ($0, name) }
        }
        for (k, _) in about(now) { said.insert(k) }
        for s in ahead.dropFirst() {
            if s.beings.first(where: { !parted.contains($0.id) })?.death != nil { break }
            for (k, name) in about(s) where !said.contains(k) { said.insert(k); out.append(Call(at: morning(s.now, offset(s.now)), title: p.one("call." + k, name), text: p["call." + k].last ?? "", about: k)) }
        }
        return Array(out.prefix(3))
    }
    /// From ten in the evening until eight nobody is called. offset: seconds from Greenwich.
    static func morning(_ s: Second, _ offset: Int) -> Second { let day: Second = 86400, t = (s + Second(offset)) % day, h = t / 3600; return h >= 22 ? s + day - t + 8 * 3600 : h < 8 ? s - t + 8 * 3600 : s }
}

