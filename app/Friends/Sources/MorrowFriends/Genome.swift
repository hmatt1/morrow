// A genome as it is saved and told (ontology/schema/life/genome.ttl). Lists that have no order are kept in one: that of what tells their
// records apart. So two that say the same are the same, and are written the same.

public struct Allele: Hashable, Codable, Telling {
    public static let form = "Allele"
    public var address: String, gene: String, level: Double, copiedFrom: String?
    public init(address: String, gene: String, level: Double, copiedFrom: String? = nil) {
        self.address = address; self.gene = gene; self.level = level; self.copiedFrom = copiedFrom
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(address: try j.text("address"), gene: try j.text("gene"), level: try j.number("level"), copiedFrom: j["copiedFrom"]?.asText)
    }
    public var json: Json { .record(["address": .text(address), "gene": .text(gene), "level": .number(level), "copiedFrom": .text(copiedFrom)]) }
}

/// How much of one channel or direction a sprout says.
public struct InheritedLevel: Hashable, Codable, Telling {
    public static let form = "InheritedLevel"
    public var quality: String, level: Double, startingLevel: Double?
    public init(quality: String, level: Double, startingLevel: Double? = nil) {
        self.quality = quality; self.level = level; self.startingLevel = startingLevel
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(quality: try j.text("quality"), level: try j.number("level"), startingLevel: j["startingLevel"]?.asNumber)
    }
    public var json: Json { .record(["quality": .text(quality), "level": .number(level), "startingLevel": .number(startingLevel)]) }
}

public struct Sprout: Hashable, Codable, Telling {
    public static let form = "Sprout"
    public var address: String
    public var onRegion: String?
    public var onSprout: String?
    /// Where it sits. The body itself sits nowhere.
    public var along: Double?
    public var around: Double?
    public var leaning: Double, turned: Double
    /// Left out at 0, because that says the same.
    public var rolled: Double? { didSet { if rolled == 0 { rolled = nil } } }
    public var mirrored: Bool, levels: [InheritedLevel]
    public var copiedFrom: String?
    public var copiedFromBlock: String?

    public init(address: String, onRegion: String? = nil, onSprout: String? = nil, along: Double? = nil, around: Double? = nil, leaning: Double, turned: Double, rolled: Double? = nil, mirrored: Bool = false, levels: [InheritedLevel], copiedFrom: String? = nil, copiedFromBlock: String? = nil) {
        self.address = address; self.onRegion = onRegion; self.onSprout = onSprout; self.along = along; self.around = around
        self.leaning = leaning; self.turned = turned; self.rolled = rolled == 0 ? nil : rolled; self.mirrored = mirrored
        self.levels = levels.sorted { $0.quality < $1.quality }; self.copiedFrom = copiedFrom; self.copiedFromBlock = copiedFromBlock
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(
            address: try j.text("address"), onRegion: j["onRegion"]?.asText, onSprout: j["onSprout"]?.asText, along: j["along"]?.asNumber,
            around: j["around"]?.asNumber, leaning: try j.number("leaning"), turned: try j.number("turned"), rolled: j["rolled"]?.asNumber,
            mirrored: j["mirrored"]?.asBool ?? false, levels: try j.all("inheritedLevels"), copiedFrom: j["copiedFrom"]?.asText,
            copiedFromBlock: j["copiedFromBlock"]?.asText)
    }
    public var json: Json {
        .record([
            "address": .text(address), "onRegion": .text(onRegion), "onSprout": .text(onSprout), "along": .number(along), "around": .number(around),
            "leaning": .number(leaning), "turned": .number(turned), "rolled": .number(rolled), "mirrored": mirrored ? .bool(true) : nil,
            "inheritedLevels": .list(levels.map(\.json)), "copiedFrom": .text(copiedFrom), "copiedFromBlock": .text(copiedFromBlock),
        ])
    }
    /// The one sprout that is attached to nothing: how the core is shaped.
    public var isBodyItself: Bool { onRegion == nil && onSprout == nil }
}

/// What these rules don't know, kept letter for letter and never read.
public struct Unknown: Hashable, Codable, Telling {
    public static let form = "Unknown"
    public let unknownName: String, rulesVersion: Int, content: String, unknownIn: String?
    public init(unknownName: String, rulesVersion: Int, content: String, unknownIn: String? = nil) {
        self.unknownName = unknownName; self.rulesVersion = rulesVersion; self.content = content; self.unknownIn = unknownIn
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(unknownName: try j.text("unknownName"), rulesVersion: try j.whole("rulesVersion"), content: try j.text("content"), unknownIn: j["unknownIn"]?.asText)
    }
    public var json: Json {
        .record(["unknownName": .text(unknownName), "rulesVersion": .whole(rulesVersion), "content": .text(content), "unknownIn": .text(unknownIn)])
    }
    static func inOrder(_ some: [Unknown]) -> [Unknown] {
        some.sorted { a, b in
            (a.unknownIn ?? "", a.unknownName) == (b.unknownIn ?? "", b.unknownName)
                ? a.content.utf8.lexicographicallyPrecedes(b.content.utf8) : (a.unknownIn ?? "", a.unknownName) < (b.unknownIn ?? "", b.unknownName)
        }
    }
}

public struct Block: Hashable, Codable, Telling {
    public static let form = "Block"
    public let block: String
    public var alleles: [Allele], sprouts: [Sprout], unknowns: [Unknown]
    public init(block: String, alleles: [Allele] = [], sprouts: [Sprout] = [], unknowns: [Unknown] = []) {
        self.block = block
        self.alleles = alleles.sorted { $0.address < $1.address }
        self.sprouts = sprouts.sorted { $0.address < $1.address }
        self.unknowns = Unknown.inOrder(unknowns)
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(block: try j.text("block"), alleles: try j.all("alleles"), sprouts: try j.all("sprouts"), unknowns: try j.all("unknowns"))
    }
    public var json: Json {
        .record([
            "block": .text(block), "alleles": .some(alleles.map(\.json)), "sprouts": .some(sprouts.map(\.json)), "unknowns": .some(unknowns.map(\.json)),
        ])
    }
    var held: Int { alleles.count + sprouts.count }
    func sprout(_ address: String) -> Sprout? { sprouts.first { $0.address == address } }

    /// A sprout, what it is on, what that is on, and so on down to the core. Nil when that leads nowhere or round in a circle.
    func line(from sprout: Sprout) -> [Sprout]? {
        var line = [sprout]
        while let under = line.last!.onSprout {
            guard line.count <= sprouts.count, let next = self.sprout(under) else { return nil }
            line.append(next)
        }
        return line
    }
    /// Whether its part is there on both sides.
    func isTwice(_ sprout: Sprout) -> Bool { line(from: sprout)?.contains { $0.mirrored } ?? false }
}

public struct GeneSet: Hashable, Codable, Telling {
    public static let form = "GeneSet"
    public var blocks: [Block], unknowns: [Unknown]
    public init(blocks: [Block] = [], unknowns: [Unknown] = []) {
        self.blocks = blocks.sorted { $0.block < $1.block }
        self.unknowns = Unknown.inOrder(unknowns)
    }
    public init(_ j: Json) throws(Malformed) { self.init(blocks: try j.all("blocks"), unknowns: try j.all("unknowns")) }
    public var json: Json { .record(["blocks": .some(blocks.map(\.json)), "unknowns": .some(unknowns.map(\.json))]) }
    func block(_ name: String) -> Block? { blocks.first { $0.block == name } }
}

// ---- What can be read ----

extension Rules {
    /// Why nobody can read a genome safely under these rules, or nil when they can: what tools/morrow_ontology/inheritance.py asks of a
    /// saved one, and that whatever it names was known by then.
    func problem(with set: GeneSet, most: Int) -> String? {
        let names = set.blocks.map(\.block) + set.unknowns.map(\.unknownName)
        guard Set(names).count == names.count else { return "it has a block twice" }
        guard set.blocks.reduce(0, { $0 + $1.sprouts.count { $0.isBodyItself } }) <= 1 else { return "it has two bodies" }
        for block in set.blocks { if let problem = problem(with: block, most: most) { return "\(block.block): \(problem)" } }
        return nil
    }

    private func problem(with block: Block, most: Int) -> String? {
        guard let known = blocks[block.block] else { return "these rules don't know it" }
        guard block.held <= most else { return "it holds more than any block can" }
        let addresses = block.alleles.map(\.address) + block.sprouts.map(\.address)
        guard Set(addresses).count == addresses.count else { return "one address holds two things" }
        guard block.alleles.allSatisfy({ genes[$0.gene] != nil }) else { return "it names a gene these rules don't know" }
        // Which of two variants a body grows from goes by what is in them. So where that is asked, all of it has to be known.
        guard block.unknowns.isEmpty || known.expression == nil else { return "a body would have to grow from what nobody here knows" }
        guard !block.sprouts.isEmpty else { return nil }
        guard let expression = known.expression else { return "nothing can grow from it, but it has sprouts" }
        for sprout in block.sprouts {
            if expression == "Blended", !sprout.isBodyItself { return "only the body itself can grow from both parents" }
            let said = sprout.levels.map(\.quality)
            guard Set(said).count == said.count else { return "a sprout says something twice" }
            guard said.allSatisfy({ qualities[$0] != nil }) else { return "a sprout says something these rules don't know" }
            if let from = sprout.copiedFromBlock, blocks[from] == nil || from == block.block { return "a sprout is copied from nowhere" }
            if sprout.isBodyItself {
                guard sprout.along == nil, sprout.around == nil, sprout.rolled == nil, !sprout.mirrored, sprout.copiedFrom == nil else { return "the body itself sits nowhere" }
                guard said.allSatisfy({ !qualities[$0]!.isDirection && !qualities[$0]!.isClearness }) else { return "the body itself can't go that way" }
                continue
            }
            guard sprout.along != nil, sprout.around != nil, sprout.onRegion == nil || sprout.onSprout == nil else { return "a sprout sits nowhere" }
            guard let root = block.line(from: sprout)?.last, !root.isBodyItself else { return "a sprout is on nothing" }
            guard regions[root.onRegion!] != nil, sprout.onRegion.map({ regions[$0] != nil }) ?? true else { return "a sprout is where these rules know no place" }
        }
        return nil
    }

    /// A genome as these rules have it: whatever came later is written as unknown, also by who knows it, so that both phones leave alone
    /// the same. Nil when a body would have to grow from that. `newest` are the newest rules here.
    func written(_ set: GeneSet, by newest: Rules) -> GeneSet? {
        var blocks: [Block] = [], unknowns = set.unknowns
        for block in set.blocks {
            guard self.blocks[block.block] != nil else {
                guard newest.blocks[block.block]?.expression == nil else { return nil }
                unknowns.append(Unknown(unknownName: block.block, rulesVersion: newest.since(block.block), content: letters(block)))
                continue
            }
            var kept = Block(block: block.block, unknowns: block.unknowns)
            for allele in block.alleles {
                if genes[allele.gene] != nil { kept.alleles.append(allele) } else {
                    kept.unknowns.append(Unknown(unknownName: allele.gene, rulesVersion: newest.since(allele.gene), content: letters(allele)))
                }
            }
            for sprout in block.sprouts {
                let names = sprout.levels.map(\.quality).filter { qualities[$0] == nil } + [sprout.onRegion].compactMap { $0 }.filter { regions[$0] == nil }
                    + [sprout.copiedFromBlock].compactMap { $0 }.filter { self.blocks[$0] == nil }
                if let name = names.first { kept.unknowns.append(Unknown(unknownName: name, rulesVersion: newest.since(name), content: letters(sprout))) } else {
                    kept.sprouts.append(sprout)
                }
            }
            if !kept.unknowns.isEmpty, self.blocks[block.block]!.expression != nil { return nil }
            blocks.append(Block(block: kept.block, alleles: kept.alleles, sprouts: kept.sprouts, unknowns: kept.unknowns))
        }
        return GeneSet(blocks: blocks, unknowns: unknowns)
    }

    private func letters(_ one: some Telling) -> String { String(decoding: one.json.canonical, as: UTF8.self) }
}
