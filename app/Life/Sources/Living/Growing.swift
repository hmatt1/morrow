// simulation/growing.py: what a creature is born with and becomes. Starting, Development, Committing, Hatching and Aging (section 7, and 13 for
// old age).

// ---- What is inherited ----

/// Two sets, each drawn by itself (section 7, Founders). `draw` gives a number for whatever it is asked for. What a line gives takes the place of the
/// same block of its species, whole.
func foundersGenome(_ book: Book, _ species: Def, _ line: Def, _ draw: (String, String, String, String) -> Double) -> Genome {
    func level(_ given: JSON, _ set: String, _ block: String, _ address: String, _ of: String) -> Double {
        clamp((given["founderMean"].number ?? 0) + (given["founderSpread"].number ?? 0) * triangle(draw(set, block, address, of)))
    }
    func sorted(_ all: JSON, by key: String) -> [JSON] { all.list.sorted { before($0[key].text ?? "", $1[key].text ?? "") } }
    var founds = book[species]["foundsWith"].list
    for own in line == none ? [] : book[line]["foundsWith"].list { founds.removeAll { $0["block"] == own["block"] }; founds.append(own) }
    let sets = ["firstSet", "secondSet"].map { set in
        GeneSet(blocks: sorted(.list(founds), by: "block").map { block in
            let name = block["block"].text ?? ""
            let alleles = sorted(block["foundsAlleles"], by: "address").map { a in
                Allele(address: a["address"].text ?? "", gene: book.find(a["gene"].text ?? "") ?? none, level: level(a, set, name, a["address"].text ?? "", a["gene"].text ?? ""))
            }
            let sprouts = sorted(block["foundsSprouts"], by: "address").map { s in
                Sprout(address: s["address"].text ?? "", region: s["onRegion"].text.flatMap(book.find) ?? none, on: s["onSprout"].text, along: s["along"].number, around: s["around"].number, leaning: s["leaning"].number ?? 0,
                       turned: s["turned"].number ?? 0, rolled: s["rolled"].number, mirrored: s["mirrored"].flag,
                       levels: sorted(s["foundsLevels"], by: "quality").map { (book.find($0["quality"].text ?? "") ?? none, level($0, set, name, s["address"].text ?? "", $0["quality"].text ?? ""), $0["startingLevel"].number) })
            }
            return Block(def: book.find(name) ?? none, alleles: alleles, sprouts: sprouts, unknowns: nil)
        }, unknowns: nil)
    }
    return Genome(sets[0], sets[1])
}

extension Rules {
    /// The level at which each gene in a genome shows (section 7, Showing). A genome never changes, so it is worked out once.
    func shown(_ genome: Genome) -> [Double] {
        var levels = [Double](repeating: .nan, count: genes.count)
        for (at, gene) in genes.enumerated() {
            var found: [(block: Def, address: String, levels: [Double])] = []
            for set in genome.sets {
                for block in set?.blocks ?? [] { for allele in block.alleles where allele.gene == gene.def {
                    if let i = found.firstIndex(where: { $0.block == block.def && $0.address == allele.address }) { found[i].levels.append(allele.level) } else { found.append((block.def, allele.address, [allele.level])) }
                } }
            }
            if found.isEmpty { continue }
            found.sort { $0.block != $1.block ? $0.block < $1.block : before($0.address, $1.address) }
            var total = 0.0, highest = 0.0
            for (_, _, pair) in found {
                let one = pair[0], other = pair.count > 1 ? pair[1] : gene.alone ? one : 0.0, low = min(one, other), high = max(one, other)
                let level = gene.expression == "Blended" ? (low + high) / 2.0 : gene.expression == "HigherWins" ? high : low
                total += level; highest = max(highest, level)
            }
            levels[at] = gene.added ? min(1.0, total) : highest
        }
        return levels
    }

    private func goesRound(_ quality: Def) -> Bool { channels.all.contains { $0.def == quality && $0.goesRound } }

    /// The sprout that lies halfway between two: what the body itself grows from when it takes after both parents.
    private func halfway(_ one: Sprout, _ other: Sprout) -> Sprout {
        func between(_ a: Double, _ b: Double, _ round: Bool) -> Double {
            let low = a <= b ? a : b, high = a <= b ? b : a
            if !round { return (low + high) / 2.0 }
            let x = low + shorterWay(low, high) / 2.0
            return x >= 0.0 ? x - x.rounded(.towardZero) : x + 1.0
        }
        var made = one
        made.leaning = between(one.leaning, other.leaning, false)
        made.turned = between(one.turned, other.turned, true)
        made.levels = Set(one.levels.map(\.quality) + other.levels.map(\.quality)).sorted().map { q in
            let mine = one.levels.first { $0.quality == q }, theirs = other.levels.first { $0.quality == q }
            return (q, between((mine ?? theirs)!.level, (theirs ?? mine)!.level, goesRound(q)), mine?.starts ?? theirs?.starts)
        }
        return made
    }

    private func variants(_ genome: Genome, _ block: Def) -> [[Sprout]?] { genome.sets.map { $0?.blocks.last { $0.def == block }?.sprouts } }

    /// Which of its two variants of a block a body grows from (section 7, Which variant).
    private func grownFrom(_ genome: Genome, _ block: Def, _ origin: String) -> GrownFrom? {
        let has = variants(genome, block)
        if (has[0] ?? []).isEmpty && (has[1] ?? []).isEmpty { return nil }
        guard let first = has[0]?.count else { return .second }
        guard let second = has[1]?.count else { return .first }
        let how = book[block]["scaffoldExpression"].text
        if how == "Blended" { return .both }
        if first == second { return drawn(.word(origin), "grown from", .word(book.names[block])) < 0.5 ? .first : .second }
        return (first > second) == (how == "Fuller") ? .first : .second
    }

    /// The sprouts a body grows from, of one block.
    func sprouts(_ genome: Genome, _ block: Def, _ from: GrownFrom) -> [Sprout] {
        let has = variants(genome, block)
        switch from {
        case .first: return has[0] ?? []
        case .second: return has[1] ?? []
        case .both:
            let one = has[0] ?? [], other = has[1] ?? []
            return Set((one + other).map(\.address)).sorted(by: before).map { a in
                let mine = one.last { $0.address == a }, theirs = other.last { $0.address == a }
                return halfway((mine ?? theirs)!, (theirs ?? mine)!)
            }
        }
    }

    /// What a body is built on, and its parts as they begin.
    func begunBody(_ species: Species, _ genome: Genome, _ origin: String, _ version: () -> Int) -> (core: Def, scaffolds: [(block: Def, from: GrownFrom)], body: Body?) {
        if species.core == none { return (none, [], nil) }
        let open = Set(book[species.core]["coreRegions"].list.filter { $0["takesParts"].flag ?? false }.compactMap { $0["region"].text.flatMap(book.find) })
        let scaffolds = book.all("BlockDefinition").compactMap { d in grownFrom(genome, d, origin).map { (block: d, from: $0) } }
        var waiting: [(deep: Int, block: Def, sprout: Sprout, twice: Bool)] = []
        for (block, from) in scaffolds {
            let sprouts = sprouts(genome, block, from)
            for sprout in sprouts {
                var deep = 0, twice = sprout.mirrored ?? false, one: Sprout? = sprout
                while let on = one?.on, deep <= sprouts.count { deep += 1; one = sprouts.last { $0.address == on }; twice = twice || one?.mirrored ?? false }
                let isCore = sprout.region == none && sprout.on == nil
                if let one, isCore || open.contains(one.region) { waiting.append((deep, block, sprout, twice)) }
            }
        }
        waiting.sort { ($0.deep, $0.block) != ($1.deep, $1.block) ? ($0.deep, $0.block) < ($1.deep, $1.block) : before($0.sprout.address, $1.sprout.address) }
        var parts: [(Frame.Part, Sprout)] = [], count = 0
        for (_, block, sprout, twice) in waiting {
            if !(sprout.region == none && sprout.on == nil) {
                count += twice ? 2 : 1
                if count > species.mostParts { break }
            }
            for side in twice ? ["Original", "Mirrored"] : ["Middle"] {
                parts.append((Frame.Part(block: block, address: sprout.address, side: side, region: sprout.region, on: sprout.on, along: sprout.along, around: sprout.around, leaning: sprout.leaning, turned: sprout.turned, rolled: sprout.rolled), sprout))
            }
        }
        // They stand in the order of their keys, and came in another: `order` is that one.
        let sorted = parts.indices.sorted { a, b in
            let x = parts[a].0, y = parts[b].0
            return x.block != y.block ? x.block < y.block : x.address != y.address ? before(x.address, y.address) : before(x.side, y.side)
        }
        var order = [Int](repeating: 0, count: parts.count)
        for (at, was) in sorted.enumerated() { order[was] = at }
        let width = channels.count, ways = directions.count, body = Body(Frame(sorted.map { parts[$0].0 }), channels: width, directions: ways, version: version())
        var asked = [Double](repeating: 0.0, count: body.size)
        for (at, was) in sorted.enumerated() {
            for one in parts[was].1.levels {
                if let c = channels.all.firstIndex(where: { $0.def == one.quality }) { body.measures[at * width + c] = 0.0; asked[at * width + c] = one.starts ?? channels[c].starting }
                if let d = directions.all.firstIndex(where: { $0.def == one.quality }) { body.evidence[at * ways + d] = one.level * directions[d].counts }
            }
        }
        // What parts start with is shared out like any growth, from nothing.
        var shares = [Double](repeating: 1.0, count: width)
        asked.withUnsafeMutableBufferPointer { sharedOut(body, $0.baseAddress!, &shares, order) }
        for i in 0..<body.size where !body.measures[i].isNaN { body.measures[i] = asked[i] * shares[i % width] }
        let used = scaffolds.filter { one in parts.contains { $0.0.block == one.block } }
        return (species.core, used, parts.isEmpty ? nil : body)
    }

    /// By channel, how much of what would rise can (section 7, What competes). `rises` has one number for each measure, and none is below 0 that
    /// counts. `shares` comes with 1 everywhere.
    func sharedOut(_ body: Body, _ rises: UnsafeMutablePointer<Double>, _ shares: inout [Double], _ order: [Int]? = nil) {
        let sites = body.frame.sites, width = channels.count
        for allocation in allocations.all {
            var wanted = 0.0, taken = 0.0
            for k in sites.indices {
                let i = order?[k] ?? k
                if sites[i].isCore { continue }
                for u in allocation.uses {
                    let use = uses[u], level = body.measures[i * width + use.channel], rise = rises[i * width + use.channel]
                    taken += use.takes * (level.isNaN ? 0.0 : level)
                    if rise > 0.0 { wanted += use.takes * rise }
                }
            }
            var whole = 1.0
            if let among = allocation.among, case .body(let gathers, let multiplies, let tests) = readings[among].made {
                // Counted part by part, joined or not: how much there is was settled as the body began. FINDINGS:joined-share
                whole = 1.0 + (max(gathered(self, body.frame, body.measures, Rules.nothingSettled, gathers, multiplies, tests, order: order), 1.0) - 1.0) * allocation.further
            }
            let left = max(0.0, whole - taken)
            if wanted > left { for u in allocation.uses { let channel = uses[u].channel; shares[channel] = min(shares[channel], left / wanted) } }
        }
    }
    private static let nothingSettled = Committed(version: -1)

    /// The states a creature has in a phase of its life, each as it begins (section 4).
    func startingStates(_ species: Species, _ phase: Phase) -> [Double] {
        let nothingBut = species.startsWith.contains { !states[$0.state].onlyIfNamed }
        return states.all.enumerated().map { at, state in
            guard state.describes == .creature, state.during.holds(phase) else { return .nan }
            if let named = species.startsWith.last(where: { $0.state == at }) { return named.level }
            return state.onlyIfNamed || nothingBut ? .nan : state.starting
        }
    }
    /// A state of an egg that has lain there by itself: after one single step in which nothing pushed (section 7, Eggs).
    func afterLying(_ state: Int, _ level: Double, _ seconds: Int) -> Double {
        if level.isNaN { return level }
        let s = states[state]
        return clamp(move(level, s.rest, s.half, 0.0, Double(seconds), s.half.isNaN ? 1.0 : exp2(-Double(seconds) / s.half)))
    }
    func startingTraits(_ species: Species) -> [Double] { traits.all.map { species.temper != nil || !$0.isCharacter ? $0.starting : .nan } }
}

/// What in a body can still change: of each part its channels that aren't settled, each with what it grows toward, and whether the part is still to
/// go some way. It stays so until something more is settled.
final class Growing {
    struct Open { var at: Int, part: Int, channel: Int, goal: Double }
    let committed: Int, open: Fixed<Open>, undecided: Fixed<Int>
    init(_ committed: Int, _ open: [Open], _ undecided: [Int]) { self.committed = committed; self.open = Fixed(open); self.undecided = Fixed(undecided) }
    deinit { open.free(); undecided.free() }
}

extension Stepper {
    // ---- Starting ----

    /// Gives whoever has just begun all it begins with.
    func starting(_ second: Int) {
        for c in handed where c.isNew {
            let species = rules.species(c.kind), isFounder = !c.descent["foundedIn"].isNull, origin = c.origin ?? c.key ?? ""
            if c.genome == nil && !isFounder {
                // A child was given all of it as its homes agreed, and nothing is drawn. That it can be read was made sure of as that was told, and as the world was opened.
                guard let genome = try? world.inherited(c.key ?? "") else { preconditionFailure("\(c.key ?? "somebody") has parents, and nobody here has approved what it has from them") }
                c.genome = genome
            } else if c.genome == nil {
                // It comes of one of the lines that are found in such a home, each as likely as another (section 7, Lines).
                let home = (world.find(world.place(world.place(of: c.at))?.home ?? nobody) as? Home)?.kind ?? none, lines = rules.lines.filter { $0.species == c.kind && $0.home == home }
                if !lines.isEmpty { c.line = lines[whole(world.chance(.starting, second, c.id, "line") * Double(lines.count))].def }
                let genome = foundersGenome(rules.book, c.kind, c.line) { self.world.chance(.starting, second, c.id, "founder", .word($0), .word($1), .word($2), .word($3)) }
                c.genome = genome
            }
            c.isNew = false
            c.take(shown: rules.shown(c.genome!))
            if species.hatches.isEmpty && c.hatched == nil { c.hatched = second; c.hatchedDay = localDay(world.createdAt, world.offset, second); world.recount(); world.memories += 1 }
            // How long a founder's egg had lain there by itself when it was found, or until it hatched (section 7, Eggs).
            let lain = isFounder ? (c.hatched ?? second) - (c.began ?? second) : 0
            for (s, level) in rules.startingStates(species, c.phase).enumerated() { c.states[s] = c.hatched == nil ? rules.afterLying(s, level, lain) : level }
            for (t, level) in rules.startingTraits(species).enumerated() { c.traits[t] = level }
            (c.core, c.scaffolds, c.body) = rules.begunBody(species, c.genome!, origin, world.version)
            c.committed = Committed(version: world.version())
            c.committedTraits = [Double](repeating: .nan, count: rules.traits.count)
            if lain != 0, let body = c.body { lie(c, body, lain) }
        }
    }

    /// A body after its egg has lain there by itself: one single step in which nothing pushed. Only what develops from the beginning on can have moved,
    /// because nothing has hatched yet.
    private func lie(_ c: Creature, _ body: Body, _ seconds: Int) {
        pushes.nothing()
        let growing = stillGrowing(c, body)
        guard let (changes, _) = growBody(c, body, growing, seconds, { [rules] in rules.windows[$0].since == .beginning ? rules.plasticity($0, Double(seconds) / 2.0) : 0.0 }, undecided: false) else { return }
        for o in growing.open.all { body.measures[o.at] = changes[o.at] }
        body.version = world.version()
    }

    // ---- Development ----

    /// How open development is in the middle of a step.
    private func openness(_ look: Look, _ c: Creature, _ window: Int, _ seconds: Int) -> Double {
        guard let began = look.ageStart(c, rules.windows[window].since) else { return 0.0 }
        return rules.plasticity(window, Double(look.second - began) + Double(seconds) / 2.0)
    }

    func development(_ look: Look, _ seconds: Int) {
        var grown: [(Creature, [Double], [Double])] = []
        for c in handed {
            pushes.gather(look, c, rules.onTraits, c.phase)
            growTraits(look, c, seconds)
            guard let body = c.body else { continue }
            let growing = stillGrowing(c, body)
            if growing.open.count == 0 && growing.undecided.count == 0 { continue }
            pushes.gather(look, c, rules.onParts, c.phase)
            if let (changes, evidence) = growBody(c, body, growing, seconds, { openness(look, c, $0, seconds) }, undecided: true) { grown.append((c, changes, evidence)) }
        }
        // What has grown is there for all at once.
        for c in handed { c.traits.update(from: c.row.pointee.traitsNext, count: rules.traits.count) }
        for (c, measures, evidence) in grown {
            let body = c.body!
            for o in c.growing!.open.all { body.measures[o.at] = measures[o.at] }
            for i in evidence.indices { body.evidence[i] = evidence[i] }
            body.version = world.version()
        }
    }

    private func growTraits(_ look: Look, _ c: Creature, _ seconds: Int) {
        let now = c.traits, after = c.row.pointee.traitsNext
        for t in rules.traits.indices {
            after[t] = now[t]
            if now[t].isNaN { continue }
            if !c.committedTraits[t].isNaN { after[t] = c.committedTraits[t]; continue }
            let e = rules.traits[t], force = pushes.force(on: t) * openness(look, c, e.window, seconds)
            after[t] = e.half.isNaN ? clamp(now[t] + force * Double(seconds)) : clamp(move(now[t], e.rest, e.half, force, Double(seconds), exp2(-Double(seconds) / e.half)))
        }
    }

    private func stillGrowing(_ c: Creature, _ body: Body) -> Growing {
        if let kept = c.growing, kept.committed == c.committed.version { return kept }
        let width = rules.channels.count, ways = rules.directions.count, goals = rules.goals(c), settled = c.committed
        var open: [Growing.Open] = [], undecided: [Int] = []
        for i in body.frame.parts.indices {
            for channel in 0..<width where !body.measures[i * width + channel].isNaN && (settled.measures.isEmpty || settled.measures[i * width + channel].isNaN) {
                open.append(Growing.Open(at: i * width + channel, part: i, channel: channel, goal: goals[i * width + channel]))
            }
            if (0..<ways).contains(where: { !body.evidence[i * ways + $0].isNaN }) && (settled.directions.isEmpty || settled.directions[i] == none) { undecided.append(i) }
        }
        let found = Growing(settled.version, open, undecided)
        c.growing = found
        return found
    }

    /// Every measure and all evidence after one step, or nothing when nothing in it moved. `open` says how open a window is, and `undecided` whether parts
    /// gather evidence.
    private func growBody(_ c: Creature, _ body: Body, _ growing: Growing, _ seconds: Int, _ open: (Int) -> Double, undecided: Bool) -> ([Double], [Double])? {
        let committed = c.committed, width = rules.channels.count, ways = rules.directions.count, channels = rules.channels.base
        var opens = [Double](repeating: .nan, count: rules.windows.count)
        func openFor(_ window: Int) -> Double { if opens[window].isNaN { opens[window] = open(window) }; return opens[window] }
        func forceOn(_ part: Int, _ effect: Int) -> Double {
            var force = 0.0, at = pushes.on(effect)
            while at != none {
                let push = pushes.all[at], parts = rules.influences.base[push.influence].parts
                if parts.isEmpty || partPasses(rules, parts, part, body.frame, body.measures, committed) { force += push.force }
                at = push.next
            }
            return force
        }
        // What is the same for a channel in every part is worked out once.
        struct Alike { var plastic: Double, lasts: Double, left: Double, force: Double, particular: Bool }
        let alike = (0..<width).map { channel -> Alike in
            let plastic = openFor(channels[channel].window), lasts = Double(seconds) * plastic
            return Alike(plastic: plastic, lasts: lasts, left: plastic == 0.0 ? 1.0 : exp2(-lasts / channels[channel].half), force: pushes.force(on: channel), particular: pushes.isParticular(channel))
        }
        var changed = false
        var changes = [Double](repeating: 0.0, count: body.size), evidence: [Double] = []
        changes.withUnsafeMutableBufferPointer { changes in
            for o in growing.open.all {
                let a = alike[o.channel]
                if a.plastic == 0.0 { continue }
                let level = body.measures[o.at], force = a.particular ? forceOn(o.part, o.channel) : a.force, half = channels[o.channel].half
                let now = channels[o.channel].goesRound ? move(level, level + shorterWay(level, o.goal), half, force, a.lasts, a.left) : clamp(move(level, o.goal, half, force, a.lasts, a.left))
                if now != level { changes[o.at] = now - level; changed = true }
            }
        }
        if undecided { for part in growing.undecided.all {
            for d in part * ways..<(part + 1) * ways where !body.evidence[d].isNaN {
                let held = body.evidence[d], gained = max(0.0, held + forceOn(part, width + d - part * ways) * openFor(rules.directions[d - part * ways].window) * Double(seconds))
                if gained != held {
                    if evidence.isEmpty { evidence = (0..<body.ways).map { body.evidence[$0] } }
                    evidence[d] = gained; changed = true
                }
            }
        } }
        if !changed { return nil }
        var shares = [Double](repeating: 1.0, count: width)
        changes.withUnsafeMutableBufferPointer { changes in
            rules.sharedOut(body, changes.baseAddress!, &shares)
            for o in growing.open.all {
                let by = changes[o.at], was = body.measures[o.at], x = was + (by > 0.0 ? by * shares[o.channel] : by)
                changes[o.at] = by == 0.0 ? was : channels[o.channel].goesRound ? (x >= 0.0 ? x - x.rounded(.towardZero) : x + 1.0) : clamp(x)
            }
        }
        return (changes, evidence)
    }

    // ---- Committing ----

    func committing(_ start: Int, _ end: Int) {
        for c in handed {
            /// A founder's egg had lain there before anybody found it. What closed in that time closes now, in the first step there is of it.
            func due(_ began: Int?, _ ages: [Int], lain: Int = 0) -> Bool { guard let began else { return false }; let before = lain != 0 && start - began == lain ? -1 : start - began; return ages.contains { before < $0 && $0 <= end - began } }
            if !due(c.began, rules.settlesFromBeginning, lain: c.descent["foundedIn"].isNull ? 0 : rules.species(c.kind).lain) && !due(c.hatched, rules.settlesFromHatching) { continue }
            let closed = rules.windows.all.map { w -> Bool in
                guard let began = w.since == .hatching ? c.hatched : c.began, w.locks, let closes = w.closes else { return false }
                return end - began >= secondsIn(closes)
            }
            for t in rules.traits.indices where !c.traits[t].isNaN && closed[rules.traits[t].window] && c.committedTraits[t].isNaN { c.committedTraits[t] = c.traits[t] }
            if let body = c.body { c.committed = settledBody(body, c.committed, closed, c.origin ?? "") }
        }
    }

    /// What is settled for good once some windows have closed: the way each part went, its measures, and what it joined.
    private func settledBody(_ body: Body, _ before: Committed, _ closed: [Bool], _ origin: String) -> Committed {
        let parts = body.frame.parts, width = rules.channels.count, ways = rules.directions.count
        var measures = before.measures, suppressed = before.suppressed, directions = before.directions, joins = before.joins
        if measures.isEmpty { measures = [Double](repeating: .nan, count: body.size); suppressed = [Bool](repeating: false, count: body.size); directions = [Int](repeating: none, count: parts.count) }
        func settle(_ at: Int, _ because: Bool) { if measures[at].isNaN { measures[at] = body.measures[at]; suppressed[at] = because } }
        for (i, part) in parts.enumerated() {
            let has = (0..<width).filter { !body.measures[i * width + $0].isNaN }, could = (0..<ways).filter { !body.evidence[i * ways + $0].isNaN }
            for channel in has where closed[rules.channels[channel].window] { settle(i * width + channel, false) }
            if directions[i] == none && could.contains(where: { closed[rules.directions[$0].window] }) {
                let most = could.map { body.evidence[i * ways + $0] }.max()!, equal = could.filter { body.evidence[i * ways + $0] == most }
                let way = equal.count == 1 ? equal[0] : equal[whole(drawn(.word(origin), "goes", .word(rules.book.names[part.block]), .word(part.address), .word(part.side)) * Double(equal.count))]
                directions[i] = way
                for channel in has where !rules.favors[way].contains(channel) { settle(i * width + channel, true) }
            }
        }
        let joining = rules.channels.indices.filter { rules.channels[$0].joinsAt != nil }
        let able = parts.indices.flatMap { i in joining.filter { directions[i] != none && measures[i * width + $0] >= rules.channels[$0].joinsAt! }.map { _ in i } }
        for one in able { for other in able where one < other && directions[one] == directions[other] && areNeighbors(parts, one, other) {
            let holds = [one, other].allSatisfy { i in joining.allSatisfy { let level = measures[i * width + $0]; return level.isNaN || level > 0.0 } }
            if holds && !joins.contains(where: { $0.one == one && $0.other == other }) { joins.append((one, other)) }
        } }
        joins.sort { ($0.one, $0.other) < ($1.one, $1.other) }
        return Committed(measures: measures, suppressed: suppressed, directions: directions, joins: joins, version: world.version())
    }
    private func areNeighbors(_ parts: [Frame.Part], _ one: Int, _ other: Int) -> Bool {
        if Set([parts[one].side, parts[other].side]) == ["Original", "Mirrored"] { return false }
        let first = parts[one].above, second = parts[other].above
        if first == other || second == one || (first != none && first == second) { return true }
        return parts[one].region != none && parts[one].region == parts[other].region
    }

    // ---- Hatching and growing old ----

    func hatching(_ look: Look, _ end: Int) {
        let ready = handed.filter { look.passes(rules.species($0.kind).hatches, $0.id) }
        for c in ready {
            c.hatched = end; c.hatchedDay = localDay(world.createdAt, world.offset, end); world.memories += 1
            let begins = rules.startingStates(rules.species(c.kind), .hatched)
            for (s, begin) in begins.enumerated() { c.states[s] = begin.isNaN ? .nan : c.states[s].isNaN ? begin : c.states[s] }
            world.recount()
        }
    }

    /// The age in days at which a life ends that nothing else ends (section 13, How long).
    func fullAge(_ look: Look, _ c: Creature, _ e: OldAge) -> Double {
        var days = e.full
        for i in e.longer { days += rules.pulls[i].weight * look.product(rules.pulls[i].factors, c.id) }
        return days
    }

    func aging(_ look: Look, _ end: Int) {
        for c in handed {
            guard let e = rules.species(c.kind).oldAge, c.near == nil, let hatched = c.hatched else { continue }
            let age = Double(end - hatched)
            if age < (e.full - e.near) * Double(day) { continue }  // nothing ever makes a life shorter, so until then there is nothing to work out
            if age >= (fullAge(look, c, e) - e.near) * Double(day) { c.near = end }
        }
    }
}

extension Rules {
    /// By part and channel, what each measure of a body grows toward: what its sprout inherited.
    func goals(_ c: Creature) -> [Double] {
        let parts = c.body!.frame.parts, width = channels.count
        var goals = [Double](repeating: .nan, count: parts.count * width)
        for (block, from) in c.scaffolds {
            let sprouts = sprouts(c.genome!, block, from)
            for (i, part) in parts.enumerated() where part.block == block {
                for one in sprouts.last(where: { $0.address == part.address })?.levels ?? [] { if let at = channels.all.firstIndex(where: { $0.def == one.quality }) { goals[i * width + at] = one.level } }
            }
        }
        return goals
    }
}
