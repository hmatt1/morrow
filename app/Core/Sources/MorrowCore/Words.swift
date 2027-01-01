// What is said, and how it is put together from what there is to see. The words themselves are in Resources/words.json, in the voice of the look:
// plain, on its side, ten words at most, never a number and never what to do.
import Foundation

public struct Words: Codable, Sendable {
    let doing: [String: [String]], here: [String: [String: [String]]], feels: [String: String], declined: [String: String], heard: [String: String], become: [String: [String]], days: [String: String], places: [String: String], stages: [String: String]
    let words: [String: String], aloud: [String: String]
    public static let all: Words = Country.read("words")

    /// What is worth saying before what it does, the gravest first.
    static let first = ["WarningSign_Listless", "WarningSign_Limping", "WarningSign_Shivering", "WarningSign_Queasy", "WarningSign_Cowering", "WarningSign_Sneezing", "WarningSign_Fading"]
    static let then = ["State_Injury", "State_Nausea", "State_Hunger", "State_Stress", "State_Sulking", "State_Longing", "State_Wetness", "State_Tiredness"]

    /// The line in the sky, after the name and before the full stop. said: what was just asked, if nothing has come of it yet. news: what happens there just now.
    func line(_ b: Being, country: String, outcome: Outcome?, said: Act?, news: String? = nil) -> String {
        if let o = outcome, o.end == .declined { return declined[o.action] ?? declined[""]! }
        let own = Countries.said[country]?.lines ?? [:]
        if let s = Self.first.first(where: b.signs.contains), let w = own[s]?.first ?? feels[s] { return w }
        if let n = news, b.activity?.action != "Action_Sleep", let l = own[n], !l.isEmpty { return l[abs(b.activity?.id ?? 0) % l.count] }
        if b.activity == nil, let s = said, let w = heard[s.rawValue] { return w }
        if b.activity == nil || b.activity?.action == "Action_Wander", let s = Self.then.first(where: { (b.states[$0] ?? 0) > 0.6 }), let w = feels[s] { return w }
        let a = b.activity?.action ?? "", all = (own[a] ?? here[country]?[a] ?? []) + (doing[a] ?? [])
        // The same words as long as it does the same.
        let n = b.activity?.id ?? Int(truncatingIfNeeded: (b.hatched ?? 0) / 97)
        return all.isEmpty ? doing[""]![0] : all[abs(n) % all.count]
    }
    /// How old, in words.
    public func age(_ b: Being, now: Second) -> String {
        if let s = stages[b.stage] { return s }
        guard let h = b.hatched else { return stages["LifeStage_FreshEgg"]! }
        let days = Int((now - h) / 86400); return days < 1 ? "hatched today" : days == 1 ? "one day old" : Self.number(days) + " days old"
    }
    /// How long ago, in words. Yesterday is the day before, however few hours ago that was.
    public func ago(_ t: Second, now: Second, zone: TimeZone = .current) -> String {
        func day(_ s: Second) -> Int { Int((Double(s) + Double(zone.secondsFromGMT(for: Date(timeIntervalSince1970: Double(s))))) / 86400) }; let d = day(now) - day(t)
        switch d { case ..<1: return "Today"; case 1: return "Yesterday"; default: return Self.number(d).prefix(1).uppercased() + Self.number(d).dropFirst() + " days ago" }
    }
    static func number(_ n: Int) -> String {
        let small = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"], tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
        if n < 20 { return small[max(0, n)] }
        if n < 100 { return tens[n / 10] + (n % 10 > 0 ? "-" + small[n % 10] : "") }
        return n < 200 ? "a hundred" + (n % 100 > 0 ? " and " + number(n % 100) : "") : "many hundred"
    }
    /// What it has become, one sentence for each trait that leans to one side.
    public func become(_ b: Being) -> [String] {
        ["Trait_Curiosity", "Trait_Trustfulness", "Trait_MuscleStrength", "Trait_CoatThickness"].compactMap { t in
            guard let l = b.traits[t], let w = become[t], abs(l - 0.5) > 0.1 else { return nil }; return w[l > 0.5 ? 1 : 0]
        }
    }
    public func place(_ p: String) -> String { places[p] ?? "somewhere" }
    public func day(_ e: Being.Experience) -> String? { days[e.event] }

    private static func key(_ w: Word) -> String {
        switch w {
        case .call: "call"; case .touch: "touch"; case .letGo: "letGo"; case .hand: "hand"; case .praise: "praise"; case .give: "give"; case .back: "back"
        case .left: "left"; case .right: "right"; case .nearer: "nearer"; case .farther: "farther"; case .country: ""; case .gift(let g): g.rawValue
        case .hold: "hold"; case .knock: "knock"; case .nameIt: "nameIt"; case .days: "days"; case .leave: "leave"
        }
    }
    /// The word on the screen, and what VoiceOver says for it.
    public func word(_ w: Word, in country: String) -> String { w == .country ? Country.named(country).word.says : words[Self.key(w)] ?? "?" }
    public func aloud(_ w: Word, in country: String) -> String { if w == .country { return Country.named(country).word.aloud }; let k = Self.key(w); return aloud[k] ?? "Give " + (words[k] ?? "").lowercased() }
}
