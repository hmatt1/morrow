// What a child inherits (docs/SIMULATION.md, section 7, "What is inherited"). Every draw says exactly what it is for, in the order that
// tools/tests/test_inheritance.py lists: genetic origin, set, mutation, block, address, which level or coordinate, and what is asked. All sums
// are added up in the order of names. So two phones that start from the same letters come to the same letters.

struct Passing {
    let rules: Rules, limits: Rules.Limits, origin: String
    /// "First" or "Second": which set of the child this is.
    let which: String

    private func chance(_ m: Rules.Mutation, _ block: String, _ address: String, _ target: String, _ asked: String) -> Double {
        drawn(origin, which, m.name, block, address, target, asked)
    }
    private static let whole = "all of it"
    /// Where something is that a mutation adds: a print of where it comes from, 32 letters long in any generation.
    private func newAddress(_ m: Rules.Mutation, _ block: String, _ source: String) -> String { String(Sha256.digest(of: [origin, which, m.name, block, source]).hex.prefix(32)) }
    /// Up or down, by as much as `size` at most.
    private func far(_ u: Double, _ size: Double) -> Double { (u * 2 - 1) * size }
    private func within(_ x: Double) -> Double { min(1, max(0, x)) }
    private func round(_ x: Double) -> Double { let y = x - x.rounded(.down); return y >= 1 ? 0 : y }

    /// What one parent passes on.
    func on(_ first: GeneSet, _ second: GeneSet) -> GeneSet {
        // Of each block one of the two, whole. One that holds anything unknown stops here.
        let names = Set((first.blocks + second.blocks).map(\.block) + (first.unknowns + second.unknowns).map(\.unknownName)).sorted()
        var was: [Block] = [], handedOn: [Block] = [], unknowns: [Unknown] = []
        for name in names {
            let from = drawn(origin, which, name, "which variant") < 0.5 ? first : second
            if let block = from.block(name) { if block.unknowns.isEmpty { was.append(block) } else { handedOn.append(block) } }
            unknowns += from.unknowns.filter { $0.unknownName == name }
        }
        let rates = Dictionary(uniqueKeysWithValues: rules.mutations.map { m in
            (m.name, m.scaledBy.reduce(m.chance) { $0 * factor($1, rules.shown($1.gene, first, second)) })
        })
        var now = was
        for i in now.indices { change(&now[i], rates) }
        add(was, &now, rates)
        for i in now.indices { lose(was[i], &now[i], rates) }
        // What was added stands at the end by now, and goes where its address belongs.
        return GeneSet(blocks: now.map { Block(block: $0.block, alleles: $0.alleles, sprouts: $0.sprouts) } + handedOn, unknowns: unknowns)
    }

    private func factor(_ f: Rules.Factor, _ level: Double) -> Double {
        let x = switch f.curve {
        case "Saturating": 1 - (1 - level) * (1 - level)
        case "Steep": level * level
        case "Centered": 2 * level - 1
        default: level
        }
        return f.inverted ? 1 - x : x
    }

    private func happening(_ does: String, _ to: String) -> [Rules.Mutation] { rules.mutations.filter { $0.does == does && $0.appliesTo == to } }
    private func fits(_ m: Rules.Mutation, _ name: String) -> Bool { m.onlyTo.isEmpty || m.onlyTo.contains(name) }

    // ---- 1. Shift and Move ----

    private func change(_ block: inout Block, _ rates: [String: Double]) {
        for i in block.alleles.indices {
            let a = block.alleles[i]
            var by = 0.0
            for m in happening("Shift", "Alleles") where fits(m, a.gene) && chance(m, block.block, a.address, Self.whole, "whether") < rates[m.name]! {
                by += far(chance(m, block.block, a.address, Self.whole, "how far"), m.size)
            }
            if by != 0 { block.alleles[i].level = within(a.level + by) }
        }
        for i in block.sprouts.indices {
            let s = block.sprouts[i]
            for k in s.levels.indices {
                let quality = s.levels[k].quality
                var by = 0.0
                for m in happening("Shift", "Sprouts") where fits(m, quality) && chance(m, block.block, s.address, quality, "whether") < rates[m.name]! {
                    by += far(chance(m, block.block, s.address, quality, "how far"), m.size)
                }
                if by != 0 { block.sprouts[i].levels[k].level = rules.qualities[quality]!.goesRound ? round(s.levels[k].level + by) : within(s.levels[k].level + by) }
            }
            var by: [String: Double] = [:]
            for m in happening("Move", "Sprouts") where chance(m, block.block, s.address, Self.whole, "whether") < rates[m.name]! {
                for name in s.isBodyItself ? ["leaning", "turned"] : ["along", "around", "leaning", "turned", "rolled"] {
                    by[name, default: 0] += far(chance(m, block.block, s.address, name, "how far"), m.size)
                }
            }
            guard !by.isEmpty else { continue }
            block.sprouts[i].leaning = within(s.leaning + by["leaning"]!)
            block.sprouts[i].turned = round(s.turned + by["turned"]!)
            guard !s.isBodyItself else { continue }
            block.sprouts[i].along = within(s.along! + by["along"]!)
            block.sprouts[i].around = round(s.around! + by["around"]!)
            block.sprouts[i].rolled = round((s.rolled ?? 0) + by["rolled"]!)
        }
    }

    // ---- 2. Copy, Extend and Graft ----

    private struct Added { let order: Double, m: Rules.Mutation, block: Int, address: String }

    private func add(_ was: [Block], _ now: inout [Block], _ rates: [String: Double]) {
        var found: [Added] = []
        for m in rules.mutations where ["Copy", "Extend", "Graft"].contains(m.does) {
            for (i, block) in was.enumerated() {
                let addresses = m.appliesTo == "Alleles" ? block.alleles.filter { fits(m, $0.gene) }.map(\.address) : block.sprouts.filter { !$0.isBodyItself }.map(\.address)
                for address in addresses where chance(m, block.block, address, Self.whole, "whether") < rates[m.name]! {
                    found.append(Added(order: chance(m, block.block, address, Self.whole, "which first"), m: m, block: i, address: address))
                }
            }
        }
        // All that a graft can come beside or on: by block and address, without the body itself.
        let places = was.indices.flatMap { i in was[i].sprouts.filter { !$0.isBodyItself }.map { (i, $0.address) } }
        var gained = [Int](repeating: 0, count: now.count)
        for one in found.sorted(by: { ($0.order, $0.m.name, $0.block, $0.address) < ($1.order, $1.m.name, $1.block, $1.address) }) {
            let name = was[one.block].block, m = one.m
            if m.appliesTo == "Alleles" {
                guard now[one.block].held < limits.mostOccurrences else { continue }
                var new = now[one.block].alleles.first { $0.address == one.address }!
                new.address = newAddress(m, name, one.address)
                new.copiedFrom = one.address
                now[one.block].alleles.append(new)
                continue
            }
            let source = now[one.block].sprout(one.address)!, isPair = now[one.block].isTwice(source)
            var new = source, into = one.block
            new.address = newAddress(m, name, one.address)
            new.copiedFrom = one.address
            new.copiedFromBlock = nil
            func beside(_ other: Sprout) {
                // Half of the size away at least, either way. At an end it goes as far the other way instead.
                func away(_ name: String) -> Double { let x = far(chance(m, was[one.block].block, one.address, name, "how far"), 1); return m.size * (x < 0 ? x - 1 : x + 1) / 2 }
                let out = away("along"), there = other.along! + out
                new.along = within(0...1 ~= there ? there : other.along! - out)
                new.around = round(other.around! + away("around"))
            }
            switch m.does {
            case "Copy": beside(source)
            case "Extend": new.onRegion = nil; new.onSprout = one.address; new.along = 1; new.mirrored = false
            default:
                let place = places[Int(chance(m, name, one.address, Self.whole, "by which") * Double(places.count))]
                into = place.0
                let other = now[into].sprout(place.1)!, isOnPair = now[into].isTwice(other)
                if chance(m, name, one.address, Self.whole, "beside or on") < 0.5 {
                    let isUnderPair = other.onSprout.map { now[into].isTwice(now[into].sprout($0)!) } ?? false
                    beside(other)
                    new.onRegion = other.onRegion; new.onSprout = other.onSprout
                    new.mirrored = (isPair || isOnPair) && !isUnderPair
                } else {
                    new.onRegion = nil; new.onSprout = other.address
                    new.along = chance(m, name, one.address, "along", "how far"); new.around = chance(m, name, one.address, "around", "how far")
                    new.mirrored = isPair && !isOnPair
                }
                new.copiedFromBlock = into == one.block ? nil : name
            }
            let deep = new.onSprout.map { now[into].line(from: now[into].sprout($0)!)!.count + 1 } ?? 1
            guard gained[into] < limits.additionsPerPassing, now[into].held < limits.mostOccurrences, deep <= limits.deepestBranching else { continue }
            gained[into] += 1
            now[into].sprouts.append(new)
        }
    }

    // ---- 3. Lose ----

    private func lose(_ was: Block, _ now: inout Block, _ rates: [String: Double]) {
        func isLost(_ address: String, _ to: String, _ gene: String?) -> Bool {
            happening("Lose", to).contains { m in (gene.map { fits(m, $0) } ?? true) && chance(m, was.block, address, Self.whole, "whether") < rates[m.name]! }
        }
        let alleles = Set(was.alleles.filter { isLost($0.address, "Alleles", $0.gene) }.map(\.address))
        now.alleles.removeAll { alleles.contains($0.address) }
        let lost = Set(was.sprouts.filter { !$0.isBodyItself && isLost($0.address, "Sprouts", nil) }.map(\.address))
        // It goes with all that is on it by now, unless that would leave none.
        let kept = now.sprouts.filter { sprout in !now.line(from: sprout)!.contains { lost.contains($0.address) } }
        if !kept.isEmpty { now.sprouts = kept }
    }
}

extension Rules {
    /// How strongly a gene shows in whoever carries these two sets. Who has none has 0.
    public func shown(_ gene: String, _ first: GeneSet, _ second: GeneSet) -> Double {
        guard let how = genes[gene] else { return 0 }
        var levels: [Double] = []
        for name in Set((first.blocks + second.blocks).map(\.block)).sorted() {
            let pair = [first, second].map { set in Dictionary(uniqueKeysWithValues: (set.block(name)?.alleles ?? []).filter { $0.gene == gene }.map { ($0.address, $0.level) }) }
            for address in Set(pair[0].keys).union(pair[1].keys).sorted() {
                let one = pair[0][address], other = pair[1][address], alone = how.unmatched == "Alone" ? (one ?? other)! : 0
                let (a, b) = (one ?? alone, other ?? alone)
                levels.append(how.expression == "Blended" ? (a + b) / 2 : how.expression == "HigherWins" ? max(a, b) : min(a, b))
            }
        }
        return how.combining == "Added" ? min(1, levels.reduce(0, +)) : levels.max() ?? 0
    }
}
