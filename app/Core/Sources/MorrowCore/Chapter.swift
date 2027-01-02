// What kind of moment it is: an egg, somebody coming out of it, an ordinary day, a goodbye. Life decides all of that. Here it is only told in the
// right order, and nobody misses it: who hatched or died while the app was closed is met as it was, when somebody looks again.

public enum Chapter: Sendable, Equatable {
    public enum Egg: String, Sendable { case found, held, turned, later }
    case living
    case egg(Egg)
    /// It knocks from the inside. How often somebody has knocked back.
    case ripe(Int)
    /// The shell breaks: for so many seconds now.
    case hatching(Double)
    /// Somebody is there, and has no name yet.
    case there
    /// Very old, and nothing is wrong. Or asleep then, and one may stay.
    case old, evening
    case gone(old: Bool)
    /// Nobody is there.
    case empty

    /// When the lower shell falls, and when there is somebody to be seen and to be named.
    public static let falls = 2.2, seen = 6.4
}

/// What the app has to remember of that itself, because life has gone on: eggs of which nobody has seen yet who was in there, and of whom one has
/// taken leave.
public struct Kept: Codable, Sendable, Equatable {
    public var awaited: [EntityID] = [], parted: [EntityID] = []
    /// When each country's word was last said, where something of it stays for longer than one looks.
    public var said: [String: Second] = [:]
    /// In which countries somebody has found out what they do under a finger.
    public var found: [String] = []
    public init() {}
    /// An older save may lack what came later.
    public init(from d: any Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); awaited = try c.decodeIfPresent([EntityID].self, forKey: .awaited) ?? []; parted = try c.decodeIfPresent([EntityID].self, forKey: .parted) ?? []; said = try c.decodeIfPresent([String: Second].self, forKey: .said) ?? [:]; found = try c.decodeIfPresent([String].self, forKey: .found) ?? [] }
}

struct Telling: Sendable {
    var kept: Kept, knocks = 0, breaking: Double?
    /// How warm the egg was, as the player has seen it, so that what it says goes on and not to and fro.
    private var held = false

    init(_ k: Kept) { kept = k }

    mutating func chapter(_ b: Being?, touched: Bool) -> Chapter {
        guard let b else { return .empty }
        if let d = b.death { return .gone(old: d.illness == nil) }
        if b.hatched == nil {
            if !kept.awaited.contains(b.id) { kept.awaited.append(b.id) }
            // Ripe is only how far it has come. As long as life says how warm it has been, it still has to be held, and nobody in there knocks yet.
            if b.stage == "LifeStage_RipeEgg", b.states["State_Incubation"] == nil { return .ripe(knocks) }
            if touched { held = true }
            let warm = b.states["State_Incubation"] ?? b.states["State_Warmth"] ?? 0
            return .egg(warm >= 0.95 ? .later : touched ? (warm < 0.68 ? .held : .turned) : held ? .later : .found)
        }
        if kept.awaited.contains(b.id) {
            if let s = breaking { return s < Chapter.seen ? .hatching(s) : .there }
            return .ripe(knocks)
        }
        if b.nearItsEnd { return b.activity?.action == "Action_Sleep" ? .evening : .old }
        return .living
    }
    /// The second knock opens it, if somebody has really come out by then.
    mutating func step(_ dt: Double, _ b: Being?) {
        if let s = breaking { breaking = s + dt } else if knocks >= 2, let b, b.hatched != nil, kept.awaited.contains(b.id) { breaking = 0 }
    }
    /// It has been met, and perhaps named. From now on it is an ordinary day.
    mutating func met(_ id: EntityID) { kept.awaited.removeAll { $0 == id }; breaking = nil; knocks = 0; held = false }
}

// What the pages say. Everything in them comes from life; what it doesn't know yet isn't there.

/// The texts of the pages, in the words of the artist (Resources/pages.json). {name} is what somebody is called.
public struct Pages: Sendable {
    private let all: [String: [String]]
    public static let words = Pages(all: Country.read("pages"))
    public subscript(_ key: String) -> [String] { all[key] ?? [] }
    public func one(_ key: String, _ name: String = "") -> String { (all[key]?.first ?? "").replacingOccurrences(of: "{name}", with: name) }
    /// What is spoken of it. Where nothing else stands that is what is written.
    public func aloud(_ key: String, _ name: String = "") -> String { (all[key]?.last ?? "").replacingOccurrences(of: "{name}", with: name) }
    public func has(_ key: String) -> Bool { all[key]?.isEmpty == false }

    /// How old.
    public func age(_ b: Being, now: Second) -> String {
        let a = Words.all.age(b, now: now); return a.prefix(1).uppercased() + a.dropFirst()
    }
    /// What it keeps close, dearest first: each with its sentence, as far as there are words for it.
    public func close(_ b: Being) -> [(Being.Close, String)] {
        b.close.prefix(3).compactMap { c in
            guard let what = all["close." + c.what]?.first else { return nil }
            return (c, c.when.flatMap { all["when." + $0]?.first }.map { what + ", " + $0 } ?? what)
        }
    }
    /// What two have worked out: a sign, and what it does then.
    public func can(_ b: Being) -> [String] {
        b.tricks.compactMap { t in guard let s = all["sign." + t.sign]?.first, let a = all["answer." + t.answer]?.first else { return nil }; return s + ", " + a + "." }
    }
    /// How it grew: when, and what that day is called.
    public func grew(_ b: Being, now: Second) -> [(Being.Look, String)] {
        guard let h = b.hatched else { return [] }
        return b.looks.map { l in (l, l.at < h ? one("grew.before") : l.at >= now - 86400 && l.at - h > 86400 ? one("grew.now") : "The " + Self.ordinal(Int((l.at - h) / 86400) + 1) + " day") }
    }
    /// Its days, the latest first. What life says of one goes before what is said here.
    public func days(_ b: Being, now: Second) -> [(Being.Experience, when: String, says: String)] {
        b.experiences.reversed().compactMap { e in
            guard let s = e.says ?? Words.all.day(e) else { return nil }
            return (e, e.event == "Hatched" ? one("days.first") : Words.all.ago(e.at, now: now), s)
        }
    }
    static func ordinal(_ n: Int) -> String {
        let own = [1: "first", 2: "second", 3: "third", 5: "fifth", 8: "eighth", 9: "ninth", 12: "twelfth"]; if let o = own[n] { return o }
        if n < 20 { return Words.number(n) + "th" }
        if n % 10 == 0 || n >= 200 { let w = Words.number(n); return w.hasSuffix("y") ? w.dropLast() + "ieth" : w + "th" }
        if n > 100 { return "a hundred and " + ordinal(n - 100) }
        return Words.number(n - n % 10) + "-" + ordinal(n % 10)
    }

    /// What is said at a goodbye: first in the sky, then under it. Only what is so: whether somebody was there, and what it died of, life has to say.
    public func goodbye(_ b: Being) -> (says: String, small: String, after: [String]) {
        guard let d = b.death else { return ("", "", []) }
        let n = b.name ?? one("nobody"), days = b.hatched.map { max(0, Int((d.at - $0) / 86400)) } ?? 0, had = days < 1 ? one("gone.hours") : one(days == 1 ? "gone.day" : "gone.days").replacingOccurrences(of: "{days}", with: Words.number(days))
        guard let ill = d.illness else { return (one("gone.old", n), had + (d.accompanied == true ? ", " + one("gone.there") : "") + ".", []) }
        return (one("gone.early", n), (has("gone." + ill) ? one("gone." + ill) + " " : "") + had + ".", [one("gone.early.after", n)] + self["know." + ill])
    }
}

/// Who came from whom, from the youngest, next to the light, down to the oldest: where everybody sits in a picture 393 wide.
public struct Roots: Sendable {
    public struct Seat: Sendable { public let kin: Kin, x, y, wide: Double, alone: Bool }
    public private(set) var seats: [Seat] = [], high = 0.0
    /// From a parent down there to a child up here, by their places in `seats`.
    public private(set) var roots: [(parent: Int, child: Int)] = []

    public init(_ family: [Kin]) {
        // Each sits deeper than all of their children.
        var deep: [EntityID: Int] = [:]; let sorted = family.sorted { ($0.born, $0.id) > ($1.born, $1.id) }
        for _ in family.indices { for k in sorted { for p in k.parents where deep[p, default: 0] <= deep[k.id, default: 0] && p != k.id { deep[p] = min(family.count, deep[k.id, default: 0] + 1) } } }
        var y = 84.0
        for row in Dictionary(grouping: sorted, by: { deep[$0.id, default: 0] }).sorted(by: { $0.key < $1.key }).map(\.value) {
            for i in stride(from: 0, to: row.count, by: 2) {
                let two = Array(row[i..<min(i + 2, row.count)]), right = two.count == 1 && seats.count % 2 == 1
                for (j, k) in two.enumerated() { seats.append(Seat(kin: k, x: two.count == 2 ? (j == 0 ? 104 : 290) : right ? 280 : 120, y: y + Double(j) * 14, wide: two.count == 2 ? 66 : 72, alone: two.count == 1)) }
                y += two.count == 2 ? 236 : 190
            }
        }
        high = y - 20
        for (i, s) in seats.enumerated() { for p in s.kin.parents { if let j = seats.firstIndex(where: { $0.kin.id == p }) { roots.append((j, i)) } } }
    }
}
