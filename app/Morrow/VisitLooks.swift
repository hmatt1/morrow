// How somebody looks who comes from another phone. It tells an Appearance of the ontology, and Beasts draws what has the ontology's names. Nothing of
// what comes in is believed: what can't be a body is left out.
import Foundation
import MorrowBeasts
import MorrowFriends

extension Likeness {
    /// Somebody as the friend's phone shows them. What its parts grow toward is nobody's business here, so it is drawn as it is.
    init(guest looks: Json) {
        var c = Components(), seen = Set<Components.Which>(); c.hatched = 0
        func which(_ j: Json) -> Components.Which? { guard let b = j["block"]?.asText, let a = j["address"]?.asText, let s = j["onSide"]?.asText.flatMap(Components.Side.init) else { return nil }; return .init(b, a, s) }
        for j in looks["partsSeen"]?.asList ?? [] {
            guard let w = which(j), seen.insert(w).inserted else { continue }
            var p = Components.Part(w); p.region = j["onRegion"]?.asText; p.sprout = j["onSprout"]?.asText; p.along = j["along"]?.asNumber ?? 0; p.around = j["around"]?.asNumber ?? 0; p.leaning = j["leaning"]?.asNumber ?? 0; p.turned = j["turned"]?.asNumber ?? 0; p.rolled = j["rolled"]?.asNumber ?? 0
            for m in j["measures"]?.asList ?? [] { if let n = m["channel"]?.asText { p.measures[n] = m["level"]?.asNumber } }; for e in j["evidence"]?.asList ?? [] { if let n = e["direction"]?.asText { p.evidence[n] = e["gathered"]?.asNumber } }
            c.parts.append(p)
        }
        // Each part has to sit on something that sits on something, and so on down to the body, which there is once. No body has more than 128.
        var on: [String: Components.Part] = [:]; for p in c.parts { on[p.which.block + "/" + p.which.address] = p }
        func stands(_ p: Components.Part) -> Bool { var q = p; for _ in 0..<12 { if q.region != nil { return true }; guard let s = q.sprout, let o = on[q.which.block + "/" + s] else { return false }; q = o }; return false }
        let itself = c.parts.first { $0.region == nil && $0.sprout == nil }; c.parts = [itself].compactMap { $0 } + c.parts.filter(stands).prefix(128)
        for j in looks["committedDirections"]?.asList ?? [] { if let w = which(j) { c.went[w] = j["direction"]?.asText } }
        for j in looks["committedJoins"]?.asList ?? [] { if let w = which(j), let b = j["joinedBlock"]?.asText, let a = j["joinedAddress"]?.asText, let s = j["joinedSide"]?.asText.flatMap(Components.Side.init) { c.joins.append(.init(w, .init(b, a, s))) } }
        for j in looks["seenLevels"]?.asList ?? [] { if let n = j["quantity"]?.asText { c.traits[n] = j["level"]?.asNumber } }
        self = c.likeness(at: 86400 * 60)
    }
}
