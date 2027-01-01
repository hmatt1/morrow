// Who stands in for life on a visit: looks, genes and eggs made of one of the 42 bodies of the web version. For pictures, and for two simulators that meet.
// App.xcconfig leaves this file out of everything that is built for a phone.
import Foundation
import MorrowBeasts
import MorrowFriends

/// Everything here stands in for app/Life.
enum StandInFamily {
    /// Whoever comes at the moments of `Rehearsal`.
    static var friend: Hosting.Pet { pet("umber", world: "theirs", called: "Umber") }
    static func pet(_ id: String, world: String, number: Int = 1, called name: String?) -> Hosting.Pet { let g = genes(body(id)); return .init(Parent(key: "\(world)/1/\(number)", species: "Species_Morrow", firstSet: g, secondSet: g), homeKey: "\(world)/1/0", branch: "1", looks: looks(body(id), called: name)) }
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
