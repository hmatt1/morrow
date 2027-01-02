// simulation/friends.py: what a world gets from a friend's (section 12, and app/Friends/LIFE.md): an egg that two homes have agreed on, and who its family is.
//
// What the two homes tell each other until they agree isn't here. `Home` in app/Friends does that. A world hears of it once it is settled, and then from our
// own home, with our own seal. So it can be lived again from its inputs.
//
// Pairings, settlements and deliveries are kept as a save has them (`World.kept`). They are read once or twice in a life.

extension World {
    /// What a list in one of the components that are kept as they came holds.
    func told(_ component: String, _ field: String) -> [JSON] { kept[component]?[field].list ?? [] }
    private func tell(_ component: String, _ field: String, _ all: [JSON], by: String...) { var whole = kept[component]?.record ?? [:]; whole[field] = .list(JSON.inOrder(all, by: by)); kept[component] = .record(whole) }

    private var outsiders: [Stranger] { strangers.filter { $0.className == "Outsider" } }
    /// Who has which key, of everybody from elsewhere and, before them, everybody of ours.
    func whoHasWhichKey() -> [String: EntityID] {
        var who: [String: EntityID] = [:]
        for one in outsiders { if let key = one.kept["Identity"]?["key"].text { who[key] = one.id } }
        for c in creatures { if let key = c.key { who[key] = c.id } }
        return who
    }

    /// The side of this world, if exactly one of the two is that.
    private func ourSide(_ pairing: JSON) -> JSON? {
        let ours = [pairing["firstSide"], pairing["secondSide"]].filter { $0["worldKey"].text == worldKey }
        return ours.count == 1 ? ours[0] : nil
    }
    private func isSettled(_ offer: String, _ became: String) -> Bool { told("Settled", "settled").contains { $0["offerKey"].text == offer && $0["became"].text == became } }

    // ---- An egg ----

    /// Takes down what two homes agreed on, if our own seal shows that ours did. Otherwise nobody here can know, and nothing happens.
    func approvalArrives(_ p: JSON, _ second: Int) {
        let pairing = p["approves"], all = told("Pairings", "pairings")
        guard let mine = ourSide(pairing), let offer = mine["offerKey"].text else { return }
        if let known = all.first(where: { $0["pairingKey"] == pairing["pairingKey"] }) {
            if known.sealed != pairing.sealed { return }
        } else {
            guard isSame(p["returnsSeal"].text ?? "", seal(pairing.sealed, secret)) else { return }
            tell("Pairings", "pairings", all + [pairing], by: "pairingKey")
        }
        if !isSettled(offer, "Final") {
            tell("Settled", "settled", told("Settled", "settled") + [.record(["offerKey": .text(offer), "became": .text("Final"), "second": .int(second), "seal": p["seal"]])], by: "offerKey", "became")
        }
    }

    /// The pairing and the child of that key, if it is ours to claim: both homes have agreed, it is for ours, nobody has given it up and it hasn't come yet.
    /// And under which offer of ours.
    func promised(_ key: String) -> (pairing: JSON, child: JSON, offer: String)? {
        if homes.contains(where: { ($0.kept["Deliveries"]?["deliveries"].list ?? []).contains { $0["childKey"].text == key } }) { return nil }
        for pairing in told("Pairings", "pairings") {
            guard let mine = ourSide(pairing), let offer = mine["offerKey"].text, isSettled(offer, "Final"), !isSettled(offer, "Withdrawn") else { continue }
            if let child = pairing["children"].list.first(where: { $0["childKey"].text == key && $0["forHome"] == mine["homeKey"] }) { return (pairing, child, offer) }
        }
        return nil
    }
    /// All of them that could come.
    var awaitedEggs: [String] { told("Pairings", "pairings").flatMap { $0["children"].list }.compactMap { $0["childKey"].text }.filter { promised($0) != nil } }

    /// The egg begins, once, in the home it is for. If that has no room nothing happens, and it can be asked for again at any time.
    func claimEgg(_ key: String, _ at: Where, _ second: Int, letsIn: (EntityID) -> Bool) {
        guard let (pairing, child, offer) = promised(key), let home = homes.first(where: { $0.key != nil && $0.key == child["forHome"].text }), homeAt(at) == home.id,
              let species = child["species"].text.flatMap(rules.book.find), let origin = child["geneticOrigin"].text else { return }
        let reserved = home.kept["Reservations"]?["reservations"].list ?? [], isKept = reserved.contains { $0["offerKey"].text == offer }
        if isKept { home.kept["Reservations"] = .record(["reservations": .list(reserved.filter { $0["offerKey"].text != offer })]) }
        let c = Creature(serial(), rules)
        c.kind = species; c.at = at; c.began = second - rules.species(species).lain; c.key = key; c.isPet = true
        add(c)
        if !isKept && !letsIn(home.id) { forget(c); return }
        let sides = [pairing["firstSide"], pairing["secondSide"]], parents = sides.map { $0["parentKey"].text ?? "" }
        let who = getToKnow(sides.flatMap { $0["lineages"].list }, parents)
        c.descent = .record(["firstParent": .int(who[parents[0]]!), "secondParent": .int(who[parents[1]]!)]); c.origin = origin
        let delivered = home.kept["Deliveries"]?["deliveries"].list ?? [], delivery = JSON.record(["childKey": .text(key), "child": .int(c.id), "claimedSecond": .int(second)])
        home.kept["Deliveries"] = .record(["deliveries": .list(JSON.inOrder(delivered + [delivery], by: ["childKey"]))])
    }

    /// Of which home a place is that somebody is to be put in, if there is any such place.
    private func homeAt(_ at: Where) -> EntityID? {
        switch at {
        case .nowhere: return nil
        case .inPlace(let p): return place(p)?.home
        case .inside(let t): if thing(t).map({ $0.gone != nil }) ?? true { return nil }
        case .heldBy(let h): if !isCaretaker(h) && (creature(h).map { $0.death != nil } ?? true) { return nil }
        }
        return place(place(of: at))?.home
    }

    /// What a child was given as its two homes agreed: both sets as they are, and nothing is drawn.
    func inherited(_ key: String) throws -> Genome? {
        for pairing in told("Pairings", "pairings") { if let child = pairing["children"].list.first(where: { $0["childKey"].text == key }) { return try genome(of: child) } }
        return nil
    }
    /// Only what was left out because it says nothing is written out, as it is in a founder. Throws if it holds anything that nobody here knows.
    func genome(of child: JSON) throws -> Genome? {
        func whole(_ name: String) throws -> GeneSet? {
            guard var set = try geneSet(child[name], "the egg \(child["childKey"].text ?? "")") else { return nil }
            for b in set.blocks.indices { for s in set.blocks[b].sprouts.indices { set.blocks[b].sprouts[s].mirrored = set.blocks[b].sprouts[s].mirrored ?? false; set.blocks[b].sprouts[s].rolled = set.blocks[b].sprouts[s].rolled ?? 0.0 } }
            return set
        }
        return Genome(try whole("firstSet"), try whole("secondSet"))
    }

    // ---- Who somebody's family is ----

    /// Takes in where some come from, and says who has which key. Whoever nobody here has gets an Outsider: all who are told of, and their parents as well, of
    /// whom nothing may be known but that. They come letter by letter, by their keys.
    func getToKnow(_ told: [JSON], _ besides: [String]) -> [String: EntityID] {
        var who = whoHasWhichKey()
        let named = Set(told.flatMap { one in ["key", "firstParentKey", "secondParentKey"].compactMap { one[$0].text }.filter { !$0.isEmpty } }).union(besides)
        for key in named.subtracting(who.keys).sorted(by: before) { who[key] = bringOutsider(key).id }
        for one in JSON.inOrder(told, by: ["key"]) { if let key = one["key"].text { learn(who[key]!, one, who) } }
        return who
    }
    func bringOutsider(_ key: String) -> Stranger {
        let one = Stranger(serial(), "Outsider")
        one.kept["Identity"] = .record(["key": .text(key)])
        one.know(rules)
        add(one)
        return one
    }

    /// What was learned first stays, and what was missing is filled in. Whoever is told of in two ways is disputed, for good.
    func learn(_ id: EntityID, _ told: JSON, _ who: [String: EntityID]) {
        guard let known = lineage(id) else { return }
        var heard: JSON = .null
        if let one = told["firstParentKey"].text, let other = told["secondParentKey"].text, !one.isEmpty { heard = .record(["firstParent": .int(who[one]!), "secondParent": .int(who[other]!)]) } else if let world = told["foundedIn"].text, !world.isEmpty { heard = .record(["foundedIn": .text(world)]) }
        // A founder is the first of its kind: its own key is its origin, and nobody needs to say so.
        let origin = told["geneticOrigin"].text ?? (told["foundedIn"].isNull ? nil : told["key"].text)
        /// The two parents, in either order. Of a founder only that it is one: in which world it began says nothing of whom it descends from.
        func family(_ d: JSON) -> Set<Int> { Set(["firstParent", "secondParent"].compactMap { d[$0].int }) }
        var differs = !known.descent.isNull && !heard.isNull && family(known.descent) != family(heard)
        if let was = known.origin, let origin, was != origin { differs = true }
        let descent = known.descent.isNull ? heard : known.descent, from = known.origin ?? origin, disputed = differs || told["disputed"].flag ?? false
        // Of whom only a line is known as well, that stays (`ofLine`).
        if let c = creature(id) { c.descent = descent; c.origin = from; if disputed { c.disputed = true }; return }
        guard let one = find(id) as? Stranger else { return }
        var now = one.kept["Lineage"]?.record ?? [:]
        now["descent"] = descent.isNull ? nil : descent; now["geneticOrigin"] = from.map(JSON.text); if disputed { now["disputed"] = .flag(true) }
        one.kept["Lineage"] = .record(now)
    }
}

// ---- For the app ----

extension Household {
    /// What another phone has told, and our own `Home` has agreed to: an input by the names of the ontology (app/Friends/LIFE.md). It takes effect in the next
    /// second. The same twice does nothing, so after a crash all of it can be told again. Throws if it can't be read here, and then nothing has happened.
    /// Of an egg it is enough to tell of the approval: it comes by itself, at once or as soon as there is room.
    public func tell(_ message: JSON) throws {
        // It counts from the second in which it gets here, and not from the last boundary: that can be a minute ago, and what was seen since then has been.
        let second = max((world.now ?? -1) + 1, now - world.createdAt)
        try ask(meant(message), at: second)
        for pairing in [message["approves"]] where !pairing.isNull { for child in pairing["children"].list { if let key = child["childKey"].text { claim(key, in: child["forHome"].text, at: second) } } }
    }
    /// Outside nobody knows an id. Whoever goes on a visit is told of by their key (`ourPet`), and something of ours that is shared by its kind (`ourThing`). Who and
    /// what that is here, and where the two meet, is put in now. Something of ours that isn't there any more is left out: then it is a cue, like what a friend brings.
    private func meant(_ message: JSON) throws -> [String: JSON] {
        var all = message.record
        if let key = message["ourPet"].text {
            guard let pet = world.living.first(where: { $0.key == key && $0.hatched != nil }) else { throw Unreadable("nobody who could go on a visit is \(key)") }
            all["ourPet"] = .int(pet.id); all["happensIn"] = .int(world.place(of: pet.at))
        }
        if let kind = message["ourThing"].text { all["ourThing"] = shared(kind, on: message["visitKey"].text ?? "").map(JSON.int) ?? .null }
        return all
    }
    /// Of what is there of that kind in the country of whoever is on that visit: what lies nearest to them.
    private func shared(_ kind: String, on visit: String) -> EntityID? {
        var who = world.visits.first { $0.key == visit }?.ourPet
        // It can have been told of in this very second, and then it hasn't begun.
        if who == nil { for one in world.inputs { if case .meet(let p) = one.payload, p["visitKey"].text == visit { who = p["ourPet"].int } } }
        guard let pet = who.flatMap({ world.creature($0) }), let here = world.place(world.place(of: pet.at)) else { return nil }
        let all = world.there.filter { rules.book.names[$0.kind] == kind && world.place(world.place(of: $0.at))?.home == here.home }
        return all.first { world.place(of: $0.at) == here.id }?.id ?? all.first?.id
    }
    private func claim(_ key: String, in home: String?, at second: Int) {
        // It lies where eggs are found in that country, or where one comes in. Whether it is ours and there is room the world looks at.
        guard let home = world.homes.first(where: { $0.key != nil && $0.key == home }), let place = world.places.first(where: { $0.home == home.id && $0.kind == rules.home(home.kind).eggLiesIn }) ?? world.places.first(where: { $0.home == home.id }) else { return }
        try? ask(["claimsChild": .text(key), "location": .record(["inPlace": .int(place.id)])], at: second)
    }
    /// Which kind of home has that key, if it is one of ours.
    public func kind(ofHome key: String) -> String? { world.homes.first { $0.key != nil && $0.key == key }.map { rules.book.names[$0.kind] } }
    /// Eggs that were agreed on and had no room so far are asked for again as somebody comes.
    func claimAgain(at second: Int) { for key in world.awaitedEggs { if let (_, child, _) = world.promised(key) { claim(key, in: child["forHome"].text, at: second) } } }

    /// Who of ours meets a guest, by the names of the ontology: `key`, `species`, `firstSet`, `secondSet`, its `looks` (an Appearance), its `lineages`, the
    /// `homeKey` it lives in and whether that has room for one more (`hasRoom`). And of this world what the seal needs: `worldKey`, `secret`, `branch`, `run`, and the keys
    /// of all who live here or ever did (`ours`), who of them has died (`dead`), and who ever was whose partner (`bonds`).
    /// Nothing for whoever can't go on a visit: an egg, or somebody who has died.
    public func introduces(_ id: Int) -> JSON? {
        guard let c = world.creature(id), c.hatched != nil, c.death == nil, let key = c.key, let home = world.find(world.place(world.place(of: c.at))?.home ?? nobody) as? Home, let homeKey = home.key else { return nil }
        let genome = world.component("Genome", of: c)
        return .record([
            "key": .text(key), "species": .text(rules.book.names[c.kind]), "firstSet": genome["firstSet"], "secondSet": genome["secondSet"], "looks": world.appearance(of: c), "lineages": .list(world.lineages(of: c)),
            "homeKey": .text(homeKey), "hasRoom": .flag(world.hasRoom(home, like: c)), "worldKey": .text(world.worldKey), "secret": .text(world.secret), "branch": .text(world.branch), "run": .text(world.run),
            "ours": .list(world.creatures.compactMap { $0.key.map(JSON.text) }), "dead": .list(world.creatures.filter { $0.death != nil }.compactMap { $0.key.map(JSON.text) }), "bonds": .list(world.partnersEver()),
        ])
    }
}

extension World {
    /// Whether the policy of a home would let one more egg in.
    fileprivate func hasRoom(_ home: Home, like one: Creature) -> Bool {
        guard let place = places.first(where: { $0.home == home.id }) else { return false }
        let egg = Creature(nextSerial, rules)
        egg.kind = one.kind; egg.at = .inPlace(place.id); egg.began = now ?? 0; egg.isPet = true
        add(egg); defer { forget(egg) }
        return Look(self, [], now ?? 0).passes(rules.policy(home.policy != none ? home.policy : rules.home(home.kind).policy), home.id)
    }
    /// How it looks to anybody who meets it: what has grown and is settled, every trait and what can be seen of how it is. Nothing of what it knows or expects.
    fileprivate func appearance(of c: Creature) -> JSON {
        func named(_ d: Def) -> JSON { .text(rules.book.names[d]) }
        let settled = component("CommittedBody", of: c), parts = component("Body", of: c)["bodyParts"].list.map { part in JSON.record(part.record.filter { $0.key != "evidence" }) }
        let levels = rules.states.indices.filter { rules.states[$0].visible && !c.states[$0].isNaN }.map { (named(rules.states[$0].def), c.states[$0]) } + rules.traits.indices.filter { !c.traits[$0].isNaN }.map { (named(rules.traits[$0].def), c.traits[$0]) }
        let signs = c.ailments.filter { $0.ended == nil }.flatMap { rules.illness($0.illness).signs } + (c.near == nil ? [] : rules.species(c.kind).oldAge?.signs ?? [])
        var looks: [String: JSON] = [
            "species": named(c.kind), "partsSeen": .list(parts), "committedDirections": settled["committedDirections"], "committedJoins": settled["committedJoins"],
            "seenLevels": .list(levels.map { .record(["quantity": $0.0, "level": .number($0.1)]) }), "signsSeen": .list(Set(signs).sorted().map(named)),
        ]
        if c.core != none { looks["core"] = named(c.core) }
        if let name = c.name, !name.isEmpty { looks["nameShown"] = .text(name) }
        return JSON.record(looks).held(rules.book)
    }
    /// Where it comes from, as far back as is known and a message can carry (section 12): itself, and eight generations before it.
    fileprivate func lineages(of c: Creature) -> [JSON] {
        func key(_ id: Int?) -> String? { id.flatMap { lineage($0)?.key }.flatMap { $0.isEmpty ? nil : $0 } }
        var told: [String: JSON] = [:], generation = [c.id]
        for _ in 0...8 {
            var older: [EntityID] = []
            for id in generation {
                guard let one = lineage(id), !one.key.isEmpty, told[one.key] == nil, told.count < 600 else { continue }
                var says: [String: JSON] = ["key": .text(one.key)]
                if one.disputed { says["disputed"] = .flag(true) }
                if let a = one.descent["firstParent"].int, let b = one.descent["secondParent"].int, let first = key(a), let second = key(b) {
                    says["firstParentKey"] = .text(first); says["secondParentKey"] = .text(second); older += [a, b]
                } else if let world = one.descent["foundedIn"].text { says["foundedIn"] = .text(world) }
                // A founder is the first of its kind, and nobody needs to say so.
                if let origin = one.origin, origin != one.key || says["foundedIn"] == nil { says["geneticOrigin"] = .text(origin) }
                told[one.key] = .record(says)
            }
            generation = older
        }
        return told.keys.sorted(by: before).map { told[$0]! }
    }
}

extension Payload {
    /// Whether what two homes agreed on is whole, and this version can read the genome of every child in it. What can't be read isn't taken, and can be told again.
    static func isReadable(_ p: JSON, _ world: World) throws {
        let pairing = p["approves"]
        for name in ["firstSide", "secondSide"] { for key in ["worldKey", "homeKey", "offerKey", "parentKey"] where pairing[name][key].text == nil { throw Unreadable("a pairing without \(key)") } }
        guard pairing["pairingKey"].text != nil, !pairing["children"].list.isEmpty else { throw Unreadable("a pairing without a key or a child") }
        for side in [pairing["firstSide"], pairing["secondSide"]] { try areKnown(side["lineages"]) }
        for child in pairing["children"].list {
            guard child["childKey"].text != nil, child["forHome"].text != nil, child["geneticOrigin"].text != nil, let species = child["species"].text.flatMap(world.rules.book.find), world.rules.book[species]["@class"].text == "SpeciesDefinition" else { throw Unreadable("a child nobody can be") }
            guard let genome = try world.genome(of: child), genome.sets.allSatisfy({ $0 != nil }) else { throw Unreadable("a child without a genome") }
        }
    }
}
