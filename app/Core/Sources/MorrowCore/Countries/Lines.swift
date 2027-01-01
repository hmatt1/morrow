// What is said of a particular creature, and of nobody else: a stone that is afraid is a stone, and ask any stone. By the name of its line in the ontology
// ("Line_Cobble"), which life gives with each creature. Whoever descends from two lines has none, and then all is said as before.
//
// Resources/lines.json has two kinds: what is said of it in one country, and what is said of it "anywhere". tools/lines.mjs takes both from the web version.
import Foundation

extension Words {
    /// By country or "anywhere", then line, then what it does or feels.
    static let particular: [String: [String: [String: [String]]]] = Country.read("lines")

    /// The line in the sky, as `line` without `of`, for somebody of this line. What is graver than who it is goes first there, and so it does here.
    func line(_ b: Being, of kind: String?, country: String, outcome: Outcome?, said: Act?, news: String? = nil) -> String {
        let all = line(b, country: country, outcome: outcome, said: said, news: news)
        guard let kind, outcome?.end != .declined else { return all }
        let here = Self.particular[country]?[kind], ever = Self.particular["anywhere"]?[kind], a = b.activity?.action ?? ""; func own(_ k: String) -> [String]? { here?[k] ?? ever?[k] }
        // The same words as long as it does the same. Mixed, or who it is and which of the words come would go in step.
        var n = UInt64(bitPattern: Int64(b.activity?.id ?? Int(truncatingIfNeeded: (b.hatched ?? 0) / 97))) &* 0x9e37_79b9_7f4a_7c15; n ^= n >> 29
        func one(_ l: [String]) -> String { l[Int((n / 3) % UInt64(l.count))] }
        if let s = Self.first.first(where: b.signs.contains) { return own(s)?.first ?? all }
        if let n = news, a != "Action_Sleep" { if let l = own(n) { return one(l) }; if Countries.said[country]?.lines[n]?.isEmpty == false { return all } }
        if b.activity == nil, let s = said, heard[s.rawValue] != nil { return all }
        if b.activity == nil || a == "Action_Wander", let s = Self.then.first(where: { (b.states[$0] ?? 0) > 0.6 }), feels[s] != nil { return all }
        let place = a.isEmpty || a == "Action_KeepWatch" ? own(b.place) : nil; guard let l = place ?? own(a) else { return all }
        // Most have one line for a thing they do every day. So every third time it is what is said of anybody.
        return n % 3 == 0 && a != "Action_Hide" ? all : one(l)
    }
}
