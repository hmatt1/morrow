// How somebody looks who comes from another phone. It tells an Appearance of the ontology, and Beasts draws what has the ontology's names. Nothing of
// what comes in is believed: what can't be a body is left out.
//
// Below that is what stands in until app/Life has genomes and grown bodies of its own: looks, genes and eggs made of one of the 42 bodies of the web
// version. All of it goes with StandIn.swift.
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

/// Everything here stands in for app/Life.
enum StandInFamily {
    private static let regions = ["crown": ("Region_Crown", "Block_Crown"), "brow": ("Region_Brow", "Block_Face"), "muzzle": ("Region_Muzzle", "Block_Face"), "back": ("Region_Back", "Block_Back"), "underside": ("Region_Underside", "Block_Legs")]
    private static func big(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    private static func small(_ s: Substring) -> String { s.prefix(1).lowercased() + s.dropFirst() }
    private static func block(_ p: MorrowBeasts.Body.Part, _ b: MorrowBeasts.Body) -> String? { var q = p; for _ in 0..<12 { if let r = regions[q.on] { return r.1 }; guard let o = b.parts.first(where: { $0.id == q.on }) else { return nil }; q = o }; return nil }

    static func body(_ id: String) -> MorrowBeasts.Body { MorrowBeasts.Body.samples.first { $0.id == id } ?? MorrowBeasts.Body.samples[0] }

    /// An Appearance, as a grown one of these would tell it.
    static func looks(_ b: MorrowBeasts.Body, called name: String?) -> Json {
        var parts: [Json] = [], went: [Json] = []
        func measures(_ l: [MorrowBeasts.Body.Channel: Double]) -> Json { .list(l.sorted { $0.key.rawValue < $1.key.rawValue }.map { .record(["channel": .text("Channel_" + big($0.key.rawValue)), "level": .number($0.value)]) }) }
        parts.append(.record(["block": .text("Block_Core"), "address": .text("body"), "onSide": .text("Middle"), "leaning": .number(b.leaning), "turned": .number(0), "measures": measures(b.levels)]))
        var twice = Set<String>(); for _ in 0..<9 { for p in b.parts where p.mirrored || twice.contains(p.on) { twice.insert(p.id) } }
        for p in b.parts { guard let home = block(p, b) else { continue }; for side in twice.contains(p.id) ? ["Original", "Mirrored"] : ["Middle"] {
            let region = regions[p.on]?.0
            parts.append(.record(["block": .text(home), "address": .text(p.id), "onSide": .text(side), "onRegion": region.map { .text($0) }, "onSprout": region == nil ? .text(p.on) : nil, "along": .number(p.along), "around": .number(p.around), "leaning": .number(p.leaning), "turned": .number(p.turned), "rolled": .number(p.rolled), "measures": measures(p.levels)]))
            if let w = p.way { went.append(.record(["block": .text(home), "address": .text(p.id), "onSide": .text(side), "direction": .text("Direction_" + big(w.rawValue))])) }
        } }
        let levels = [("Trait_BodySize", b.size), ("Trait_CoatThickness", b.coat)].map { Json.record(["quantity": .text($0.0), "level": .number($0.1)]) }
        return .record(["species": .text("Species_Morrow"), "nameShown": name.map { .text($0) }, "partsSeen": .list(parts), "committedDirections": .list(went), "seenLevels": .list(levels)])
    }

    /// Genes that would come to that body, the same from both parents.
    static func genes(_ b: MorrowBeasts.Body) -> GeneSet {
        func levels(_ l: [MorrowBeasts.Body.Channel: Double], _ starts: [MorrowBeasts.Body.Channel: Double] = [:], _ way: MorrowBeasts.Body.Way? = nil) -> [InheritedLevel] {
            l.map { InheritedLevel(quality: "Channel_" + big($0.key.rawValue), level: $0.value, startingLevel: starts[$0.key]) } + (way.map { w in ["stretch", "spread", "cover"].map { InheritedLevel(quality: "Direction_" + big($0), level: $0 == w.rawValue ? 0.7 : 0.25) } } ?? [])
        }
        var blocks = ["Block_Core": [Sprout(address: "body", leaning: b.leaning, turned: 0, levels: levels(b.levels))]]
        for p in b.parts { guard let home = block(p, b) else { continue }; let region = regions[p.on]?.0
            blocks[home, default: []].append(Sprout(address: p.id, onRegion: region, onSprout: region == nil ? p.on : nil, along: p.along, around: p.around, leaning: p.leaning, turned: p.turned, rolled: p.rolled, mirrored: p.mirrored, levels: levels(p.levels, p.starts, p.way)))
        }
        let frame = MorrowFriends.Block(block: "Block_Frame", alleles: [Allele(address: "size", gene: "Gene_BodyGrowth", level: b.size), Allele(address: "coat", gene: "Gene_CoatGrowth", level: b.coat), Allele(address: "change", gene: "Gene_Mutability", level: 0.4)])
        return GeneSet(blocks: [frame] + blocks.map { MorrowFriends.Block(block: $0.key, sprouts: $0.value) })
    }

    /// Whoever grows from an egg, as far as its shell shows it: the core from both parents, and of every other block the fuller variant or the sparer one.
    static func grows(from child: Offspring) -> MorrowBeasts.Body {
        let rules = Book.standard.newest; var b = MorrowBeasts.Body(); b.id = child.childKey; b.size = rules.shown("Gene_BodyGrowth", child.firstSet, child.secondSet); b.coat = rules.shown("Gene_CoatGrowth", child.firstSet, child.secondSet)
        func channels(_ s: Sprout) -> [MorrowBeasts.Body.Channel: Double] { var l: [MorrowBeasts.Body.Channel: Double] = [:]; for q in s.levels where q.quality.hasPrefix("Channel_") { if let c = MorrowBeasts.Body.Channel(rawValue: small(q.quality.dropFirst(8))) { l[c] = q.level } }; return l }
        let names = Set((child.firstSet.blocks + child.secondSet.blocks).filter { !$0.sprouts.isEmpty }.map(\.block)).sorted(), back = Dictionary(uniqueKeysWithValues: regions.map { ($0.value.0, $0.key) })
        for n in names {
            let pair = [child.firstSet, child.secondSet].compactMap { s in s.blocks.first { $0.block == n } }; guard let one = pair.first, let other = pair.last else { continue }
            if n == "Block_Core" {
                let (p, q) = (one.sprouts.first, other.sprouts.first); b.leaning = ((p?.leaning ?? 0.5) + (q?.leaning ?? 0.5)) / 2; let x = p.map(channels) ?? [:], y = q.map(channels) ?? [:]
                for c in Set(x.keys).union(y.keys) { guard let u = x[c] ?? y[c], let v = y[c] ?? x[c] else { continue }; let far = c == .hue || c == .markHue ? (v - u + 1.5).truncatingRemainder(dividingBy: 1) - 0.5 : v - u; b.levels[c] = (u + far / 2 + 1).truncatingRemainder(dividingBy: 1.000_001) }
                continue
            }
            let isSparer = rules.blocks[n]?.expression == "Sparer", shown = (one.sprouts.count <= other.sprouts.count) == isSparer ? one : other
            for s in shown.sprouts {
                var p = MorrowBeasts.Body.Part(id: s.address, on: s.onRegion.flatMap { back[$0] } ?? s.onSprout ?? "back"); p.along = s.along ?? 0.5; p.around = s.around ?? 0; p.leaning = s.leaning; p.turned = s.turned; p.rolled = s.rolled ?? 0; p.mirrored = s.mirrored; p.levels = channels(s)
                p.way = s.levels.filter { $0.quality.hasPrefix("Direction_") }.max { $0.level < $1.level }.flatMap { MorrowBeasts.Body.Way(rawValue: small($0.quality.dropFirst(10))) }; b.parts.append(p)
            }
        }
        return b
    }
}
