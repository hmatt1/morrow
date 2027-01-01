// What the game holds in its hand: a world, the diaries of its pets, what was asked and not done yet, and the receipts. All of it is one save.
//
// Seconds here are those since 1970, as the game counts them. Inside a world they are counted from its beginning.

/// One thing a player asks for. The same id twice does nothing, and it takes effect in its second or in the next that is left.
public struct Wish: Sendable, Equatable {
    public enum Kind: String, Sendable { case act, stop, name, comes, goes, saw }
    public var id: String, at: Int, kind: Kind
    /// What is done or stopped, and whom it is for.
    public var act: String?; public var other: Int?
    /// The kind of thing it is done with, and the very one that was touched. Without it life takes the one it loves, or one that lies there.
    public var thing: String?; public var which: Int?; public var howWell: Double?
    public var name: String?
    /// Of a warning that was seen: the illness, or nothing for a long life that is near its end, and since when.
    public var illness: String?; public var since: Int?
    public init(id: String, at: Int, kind: Kind, act: String? = nil, other: Int? = nil, thing: String? = nil, which: Int? = nil, howWell: Double? = nil, name: String? = nil, illness: String? = nil, since: Int? = nil) {
        self.id = id; self.at = at; self.kind = kind; self.act = act; self.other = other; self.thing = thing; self.which = which; self.howWell = howWell; self.name = name; self.illness = illness; self.since = since
    }

    var saved: JSON {
        func text(_ s: String?) -> JSON { s.map(JSON.text) ?? .null }
        func int(_ n: Int?) -> JSON { n.map(JSON.int) ?? .null }
        return .record(["id": .text(id), "at": .int(at), "kind": .text(kind.rawValue), "act": text(act), "other": int(other), "thing": text(thing), "which": int(which), "howWell": howWell.map(JSON.number) ?? .null, "name": text(name), "illness": text(illness), "since": int(since)])
    }
    init?(_ r: JSON) {
        guard let id = r["id"].text, let at = r["at"].int, let kind = Kind(rawValue: r["kind"].text ?? "") else { return nil }
        self.init(id: id, at: at, kind: kind, act: r["act"].text, other: r["other"].int, thing: r["thing"].text, which: r["which"].int, howWell: r["howWell"].number, name: r["name"].text, illness: r["illness"].text, since: r["since"].int)
    }
}

/// With what a new world begins. `tools/export_rules.py` writes it from `simulation/data/players.json`.
public struct NewWorld: Sendable {
    let home: String, at: String, species: String, things: [String]
    public init(reading bytes: [UInt8]) throws {
        let all = try JSON(reading: bytes)
        guard let home = all["home"].text, let at = all["in"].text, let species = all["species"].text else { throw Unreadable("nothing says how a world begins") }
        self.home = home; self.at = at; self.species = species; things = all["things"].texts
    }
}

public final class Household {
    /// Goes up when a save is written in another way. Every version has to read all older ones.
    public static let form = 1
    public enum Trouble: Error, Equatable { case newer(Int) }

    public let life: Stepper
    private let texts: Texts
    private var diaries: [Diary] = []
    /// A forecast writes no diary.
    private var writes = true
    /// What was asked for and isn't done yet, in the order in which it takes effect, and which was done when.
    private var waiting: [Wish] = [], receipts: [(id: String, at: Int)] = []
    /// What came to nothing before a world could hear of it: an act that nobody knows.
    private var refused: [Shown.Outcome] = []
    private var sequence = 0
    /// Lived up to here, and not this second itself.
    public private(set) var now: Int
    /// Whether somebody is there. Life doesn't ask for it yet. FINDINGS:comes-and-goes
    public private(set) var isSomebodyThere = false

    private var world: World { life.world }
    private var rules: Rules { life.rules }

    // ---- Beginning ----

    /// A new world with a home, somebody who looks after it, a pet or several, and a few things.
    public init(_ rules: Rules, _ texts: Texts, _ start: NewWorld, _ beginning: Beginning, pets: Int = 1) throws {
        life = Stepper(rules, beginning); self.texts = texts; now = beginning.createdAt
        guard let home = rules.book.find(start.home), let species = rules.book.find(start.species), rules.book[home]["@class"].text == "HomeKindDefinition", rules.book[species]["@class"].text == "SpeciesDefinition",
              let at = rules.home(home).opens.firstIndex(where: { rules.book.names[$0] == start.at }) else { throw Unreadable("a world can't begin like this") }
        // Everything of a world's first second is asked at once, and what is put somewhere has to name where. Ids are given in order: the home, then
        // its places. FINDINGS:first-ids in simulation/FINDINGS.md
        let place: JSON = .int(2 + at), there: JSON = .record(["inPlace": place])
        try ask(["establishes": .text(start.home)], at: 0)
        try ask(["arrivesIn": place], at: 0)
        for _ in 0..<pets { try ask(["founds": .text(start.species), "location": there], at: 0) }
        for thing in start.things { try ask(["addsThing": .text(thing), "location": there], at: 0) }
        live(until: beginning.createdAt + 1)
    }

    /// Goes on from a save. `run` is drawn anew from true chance each time (section 6).
    public init(_ rules: Rules, _ texts: Texts, saved: [UInt8], run: String? = nil) throws {
        let all = try JSON(reading: saved), form = all["form"].int ?? 1
        if form > Self.form { throw Trouble.newer(form) }
        // Under the very same rules nobody can lack anything, nor have anything that nobody knows.
        let isOfTheseRules = all["rules"].text == rules.book.print
        life = try Stepper(rules, saved: all["world"], isOfTheseRules: isOfTheseRules); self.texts = texts
        now = all["now"].int ?? 0
        if let run { life.world.run = run }
        if !isOfTheseRules { life.world.catchUp() }
        sequence = all["sequence"].int ?? 0; isSomebodyThere = all["isSomebodyThere"].flag ?? false
        waiting = all["waiting"].list.compactMap { Wish($0) }
        receipts = all["receipts"].list.map { ($0.list.first?.text ?? "", $0.list.last?.int ?? 0) }
        for one in all["diaries"].list { write(Diary(life, texts, saved: one)) }
        welcome()
    }

    public var saved: [UInt8] {
        var out = Written()
        out.record { out in
            out.name("diaries"); out.list(diaries) { $0.put($1.saved) }
            out.name("form"); out.put(Self.form); out.name("isSomebodyThere"); out.put(isSomebodyThere); out.name("now"); out.put(now)
            out.name("receipts"); out.list(receipts) { $0.put(.list([.text($1.id), .int($1.at)])) }
            out.name("rules"); out.put(rules.book.print); out.name("sequence"); out.put(sequence)
            out.name("waiting"); out.list(waiting) { $0.put($1.saved) }
            out.name("world"); world.write(&out)
        }
        return out.bytes
    }

    // ---- Asking ----

    private func ask(_ payload: [String: JSON], at second: Int) throws {
        sequence += 1
        try life.ask(.record(payload), at: second, sequence: sequence, id: "app-\(sequence)")
    }

    /// Once applied, the same id does nothing. Until then it may be asked again.
    public func ask(_ wish: Wish) {
        if receipts.contains(where: { $0.id == wish.id }) || waiting.contains(where: { $0.id == wish.id }) { return }
        waiting.insert(wish, at: waiting.firstIndex { $0.at > wish.at } ?? waiting.count)
    }
    /// The local time there is now, in seconds from that of Greenwich.
    public func setOffset(_ offset: Int) { if offset != world.offset && !world.inputs.contains(where: { if case .clockOffset(offset) = $0.payload { $0.applied == nil } else { false } }) { try? ask(["localOffset": .int(offset)], at: (world.now ?? -1) + 1) } }

    /// Lives until just before that second. Going back in time does nothing: then the world waits.
    public func live(until end: Int) {
        while let wish = waiting.first, wish.at < end {
            let second = max(wish.at - world.createdAt, (world.now ?? -1) + 1)
            if second + world.createdAt >= end { break }
            waiting.removeFirst()
            goOn(to: second)
            receipts.append((wish.id, second + world.createdAt))
            apply(wish, at: second)
        }
        goOn(to: end - world.createdAt)
        now = max(now, end)
        // A wish is never asked again once it has been done for as long as a world remembers its inputs.
        let oldest = now - whole(rules.world.inputsKept * Double(hour))
        if let first = receipts.first, first.at < oldest { receipts.removeAll { $0.at < oldest } }
        refused.removeAll { $0.at < now - Self.lately }
    }
    private func goOn(to second: Int) {
        // A world asks before it crosses a long gap, because a clock can be wrong. Nobody can answer that yet. FINDINGS:long-absence
        if !life.mayCross(second) { try? ask(["awayUntil": .int(second)], at: (world.now ?? -1) + 1) }
        life.advance(to: second)
        welcome()
    }
    /// Whoever has come gets a diary.
    private func welcome() { if writes { for c in world.living where !diaries.contains(where: { $0.pet == c.id }) { write(Diary(life, of: c.id, texts)) } } }
    private func write(_ diary: Diary) { diaries.append(diary); life.write(diary) }

    private func apply(_ wish: Wish, at second: Int) {
        switch wish.kind {
        case .comes: isSomebodyThere = true
        case .goes: isSomebodyThere = false
        case .name: if let other = wish.other, world.creature(other) != nil { try? ask(["names": .int(other), "petName": .text(wish.name ?? "")], at: second) }
        case .saw:
            guard let other = wish.other, let key = world.creature(other)?.key, let since = wish.since else { return }
            var payload: [String: JSON] = ["seenOn": .text(key), "onsetSecond": .int(since - world.createdAt)]
            if let illness = wish.illness { payload["illness"] = .text(illness) }
            try? ask(payload, at: second)
        case .stop:
            guard let doer = world.caretakers.first, let doing = doer.doing?.action ?? doer.intent?.action, doing != none, wish.act == nil || rules.book.names[doing] == wish.act else { return }
            try? ask(["stops": .int(doer.id)], at: second)
        case .act: act(wish, at: second)
        }
    }

    private func act(_ wish: Wish, at second: Int) {
        let pet = wish.other.flatMap { world.creature($0) } ?? world.living.first
        func refuse() { refused.append(Shown.Outcome(id: -sequence - receipts.count, action: wish.act ?? "", other: wish.other, at: second + world.createdAt, end: Outcome.failed.rawValue)) }
        guard let doer = world.caretakers.first, let pet, let def = wish.act.flatMap(rules.book.find), rules.actionAt(def) >= 0, !rules.action(def).byCreature else { refuse(); return }
        let e = rules.action(def)
        var people: [String: JSON] = ["doer": .int(doer.id), "other": .int(pet.id)], at = second
        for (role, takes, needs) in [("thing", e.takesThing, e.needs), ("tool", e.takesTool, e.toolNeeds)] where takes {
            guard let (thing, when) = find(wish, pet, needs, at: at) else { refuse(); return }
            people[role] = .int(thing); at = when
        }
        var payload: [String: JSON] = ["action": .text(rules.book.names[def]), "participants": .record(people)]
        if let howWell = wish.howWell { payload["howWell"] = .number(clamp(howWell)) }
        try? ask(payload, at: at)
    }

    /// What something is done with: the very one that was touched, or of those that are good for it the one the pet loves most, one that lies where it
    /// is, or a new one. A new one is there a second later, and only then has an id.
    private func find(_ wish: Wish, _ pet: Creature, _ needs: UInt64, at second: Int) -> (EntityID, Int)? {
        let look = Look(world, [], world.now ?? 0), kind = wish.thing.flatMap(rules.book.find)
        func fits(_ t: Thing) -> Bool { look.affords(t.id, needs) }
        if let which = wish.which, let t = world.thing(which), t.gone == nil, fits(t) { return (which, second) }
        let here = world.place(of: pet.at)
        func love(_ t: Thing) -> Double { rules.dimensions.indices.reduce(0.0) { $0 + max(0.0, look.expects(pet.row, $1, t.id)) } }
        let there = world.there.filter { fits($0) && (kind == nil || $0.kind == kind) }.map { (id: $0.id, love: love($0), near: world.place(of: $0.at) == here) }
        if let best = there.min(by: { $0.love != $1.love ? $0.love > $1.love : $0.near != $1.near ? $0.near : $0.id < $1.id }) { return (best.id, second) }
        guard let kind, rules.book[kind]["@class"].text == "ThingKindDefinition", needs & ~rules.kind(kind).offers == 0 else { return nil }
        let newest = world.nextSerial
        try? ask(["addsThing": .text(rules.book.names[kind]), "location": .record(["inPlace": .int(here)])], at: second)
        goOn(to: second + 1)
        return world.there.last { $0.id >= newest && $0.kind == kind }.map { ($0.id, second + 1) }
    }

    // ---- What there is to see ----

    /// For how many seconds what is over can still be seen.
    static let lately = 60

    public var shown: Shown {
        let zero = world.createdAt, look = Look(world, [], world.now ?? 0)
        let dead = world.creatures.filter { $0.death != nil }.sorted { $0.death!.second > $1.death!.second }
        let outcomes = world.occurrences.items.filter { $0.second + zero >= now - Self.lately && rules.actionAt($0.event) >= 0 }
            .map { Shown.Outcome(id: $0.serial, action: rules.book.names[$0.event], other: $0.roles.other == nobody ? nil : mine($0.roles.other), at: $0.second + zero, end: $0.outcome.rawValue) }
        return Shown(now: now, beings: (world.living + dead).map { being($0, look) },
                     things: world.there.map { Shown.Thing(id: $0.id, kind: rules.book.names[$0.kind], place: placeName(world.place(of: $0.at)), heldBy: $0.at.holder == nobody ? nil : mine($0.at.holder)) },
                     outcomes: (outcomes + refused).sorted { $0.at < $1.at }, applied: receipts.suffix(500).map(\.id),
                     family: world.creatures.map { c in Shown.Kin(id: c.id, name: c.name, parents: ["firstParent", "secondParent"].compactMap { c.descent[$0].int }, born: (c.hatched ?? c.began ?? 0) + zero, died: c.death != nil) })
    }
    /// The one who plays is nobody's number out there.
    private func mine(_ id: EntityID) -> Int { id == world.caretakers.first?.id ? Shown.player : id }
    private func placeName(_ id: EntityID) -> String { world.place(id).map { rules.book.names[$0.kind] } ?? "" }

    private func being(_ c: Creature, _ look: Look) -> Shown.Being {
        let zero = world.createdAt, names = rules.book.names
        var b = Shown.Being(id: c.id, name: c.name, stage: stage(c), hatched: c.hatched.map { $0 + zero }, place: placeName(world.place(of: c.at)))
        b.activity = c.death == nil ? activity(c) : nil
        for (i, state) in rules.states.all.enumerated() where state.visible && !c.states[i].isNaN { b.states[names[state.def]] = c.states[i] }
        for (i, trait) in rules.traits.all.enumerated() where !c.traits[i].isNaN { b.traits[names[trait.def]] = c.traits[i] }
        for one in c.ailments where one.ended == nil {
            for (i, sign) in rules.illness(one.illness).signs.enumerated() { b.signs.append(names[sign]); if i == 0 { b.ails.append(.init(illness: names[one.illness], sign: names[sign], since: one.onset + zero, seen: one.saw != nil)) } }
        }
        if let near = c.near {
            for (i, sign) in (rules.species(c.kind).oldAge?.signs ?? []).enumerated() { b.signs.append(names[sign]); if i == 0 { b.ails.append(.init(illness: nil, sign: names[sign], since: near + zero, seen: c.nearSeen != nil)) } }
        }
        if let death = c.death { b.death = .init(at: death.second + zero, illness: death.of.flatMap { of in c.ailments.first { $0.serial == of } }.map { names[$0.illness] }) }
        if let hatched = c.hatched { b.experiences.append(.init(at: hatched + zero, event: "Hatched", place: "", says: nil)) }
        for day in diaries.first(where: { $0.pet == c.id })?.days ?? [] { for line in day.lines { b.experiences.append(.init(at: line.second + zero, event: line.event ?? "", place: line.place ?? "", says: line.says)) } }
        b.close = close(c, look); b.tricks = tricks(c, look)
        return b
    }

    private func stage(_ c: Creature) -> String {
        let since: Since = c.hatched == nil ? .beginning : .hatching, age = (c.death?.second ?? world.now ?? 0) - (c.hatched ?? c.began ?? 0)
        return rules.stages.last { $0.since == since && age >= $0.starts && age < $0.ends }.map { rules.book.names[$0.def] } ?? ""
    }

    /// What is done with it goes before what it does.
    private func activity(_ c: Creature) -> Shown.Activity? {
        func isWith(_ one: Activity) -> Bool { world.isWith(one.roles, c.id) }
        let of = world.caretakers.first { ($0.emergencies + [$0.doing].compactMap { $0 }).contains(where: isWith) }
        guard let one = of.flatMap({ $0.emergencies.first(where: isWith) ?? $0.doing }) ?? look(occupied: c) ?? c.doing else { return nil }
        let zero = world.createdAt
        return Shown.Activity(id: one.serial, action: rules.book.names[one.action], doer: mine(one.roles.doer), other: one.roles.other == nobody ? nil : mine(one.roles.other), thing: one.roles.thing != nobody ? one.roles.thing : one.roles.tool != nobody ? one.roles.tool : nil,
                              began: one.start + zero, ends: one.end + zero, answers: one.sign == none ? nil : rules.book.names[one.sign])
    }
    private func look(occupied c: Creature) -> Activity? { Look(world, [], world.now ?? 0).occupied(c.id) }

    /// From what level on an expectation is one that somebody could see on it. Only for showing: nothing in a life goes by it.
    private static let plain = 0.35

    /// What it holds on to, the dearest first: things, places and somebody, each with the state it helps against.
    private func close(_ c: Creature, _ look: Look) -> [Shown.Close] {
        var best: [Cue: (level: Double, dimension: Int)] = [:]
        for one in c.row.pointee.known.all.items where isSomebody(one.cue) && one.sign == none && one.cue != c.id && best[one.cue] == nil {
            for d in rules.dimensions.indices { let level = look.expects(c.row, d, one.cue); if level > best[one.cue]?.level ?? Self.plain { best[one.cue] = (level, d) } }
        }
        return best.sorted { ($1.value.level, $0.key) < ($0.value.level, $1.key) }.prefix(5).compactMap { cue, found in
            let when = rules.book.names[rules.states[rules.dimensions[found.dimension].state].def]
            switch world.find(cue)?.sort {
            case .caretaker: return Shown.Close(what: cue == world.caretakers.first?.id ? "You" : String(cue), when: when)
            case .creature: return Shown.Close(what: String(cue), when: when)
            case .thing: return world.thing(cue)!.gone == nil ? Shown.Close(what: rules.book.names[world.thing(cue)!.kind], when: when) : nil
            case .place: return Shown.Close(what: placeName(cue), when: when)
            default: return nil
            }
        }
    }

    /// Signs, and of each what it has most come to expect something good of doing then.
    private func tricks(_ c: Creature, _ look: Look) -> [Shown.Trick] {
        guard let you = world.caretakers.first?.id else { return [] }
        var best: [Def: (level: Double, answer: Def)] = [:]
        for one in c.row.pointee.known.all.items where one.sign != none && one.signer == you && !isSomebody(one.cue) {
            let action = one.cue - firstOfDefinitions, level = look.expectsOfAnswer(c.row, one.dimension, action, one.sign, you)
            let had = best[one.sign] ?? (Self.plain, .max)
            if level > had.level || (level == had.level && action < had.answer && had.answer != .max) { best[one.sign] = (level, action) }
        }
        return best.sorted { $0.key < $1.key }.map { Shown.Trick(sign: rules.book.names[$0.key], answer: rules.book.names[$0.value.answer]) }
    }

    /// The days of a pet as its diary has them.
    public func diary(of pet: Int) -> [Diary.Day] { diaries.first { $0.pet == pet }?.days ?? [] }

    // ---- What would be ----

    /// What comes if nobody does anything: how it looks every so many seconds, and each warning there would be (section 6). It is lived by a copy and
    /// thrown away. Only whoever asks right before something is shown may take it for true.
    public func forecast(until end: Int, every seconds: Int) throws -> Forecast {
        let copy = try Household(rules, texts, saved: saved)
        copy.diaries = []; copy.life.watchers = []; copy.writes = false
        var found = Forecast(glimpses: [], warnings: [])
        var known = Set(shown.beings.flatMap { b in b.ails.map { "\(b.id) \($0.illness ?? "") \($0.since)" } })
        for at in stride(from: now + seconds, through: end, by: seconds) {
            copy.live(until: at)
            let seen = copy.shown
            for b in seen.beings where b.death == nil {
                for a in b.ails where known.insert("\(b.id) \(a.illness ?? "") \(a.since)").inserted {
                    let e = rules.book.find(a.sign).map { rules.book[$0] } ?? .null
                    found.warnings.append(.init(at: a.since, being: b.id, name: b.name, illness: a.illness, sign: a.sign, sees: e["playerSees"].text ?? "", hint: e["playerHint"].text ?? ""))
                }
            }
            found.glimpses.append(seen)
        }
        return found
    }
}

public struct Forecast: Sendable {
    /// A warning says who is ill, with what and since when. If that never comes true, having seen it counts for nothing.
    public struct Warning: Sendable, Equatable { public var at: Int; public var being: Int; public var name: String?; public var illness: String?; public var sign: String; public var sees: String; public var hint: String }
    public var glimpses: [Shown], warnings: [Warning]
}

/// Everything there is to see at one second. Names are the ontology's, such as `Action_Cuddle`.
public struct Shown: Sendable, Equatable {
    public static let player = 0
    public struct Activity: Sendable, Equatable { public var id: Int; public var action: String; public var doer: Int; public var other: Int?; public var thing: Int?; public var began: Int; public var ends: Int; public var answers: String? }
    public struct Experience: Sendable, Equatable { public var at: Int; public var event: String; public var place: String; public var says: String? }
    public struct Ailing: Sendable, Equatable { public var illness: String?; public var sign: String; public var since: Int; public var seen: Bool }
    public struct Close: Sendable, Equatable { public var what: String; public var when: String? }
    public struct Trick: Sendable, Equatable { public var sign: String, answer: String }
    public struct Death: Sendable, Equatable { public var at: Int; public var illness: String? }
    public struct Being: Sendable, Equatable {
        public var id: Int; public var name: String?; public var stage: String; public var hatched: Int?; public var place: String
        public var activity: Activity?; public var states: [String: Double] = [:]; public var signs: [String] = []; public var traits: [String: Double] = [:]; public var experiences: [Experience] = []
        public var ails: [Ailing] = []; public var close: [Close] = []; public var tricks: [Trick] = []; public var death: Death?
    }
    public struct Thing: Sendable, Equatable { public var id: Int; public var kind: String; public var place: String; public var heldBy: Int? }
    public struct Outcome: Sendable, Equatable { public var id: Int; public var action: String; public var other: Int?; public var at: Int; public var end: String }
    public struct Kin: Sendable, Equatable { public var id: Int; public var name: String?; public var parents: [Int]; public var born: Int; public var died: Bool }
    public var now: Int, beings: [Being], things: [Thing], outcomes: [Outcome], applied: [String], family: [Kin]
}

// ---- Bodies, for whoever draws them ----

/// The body of a creature as it is now and as its genes would have it: all that `Components` of app/Beasts asks for. The border has no place for it
/// yet. FINDINGS:bodies-at-the-border
public struct ShownBody: Sendable, Equatable {
    public struct Which: Sendable, Hashable { public var block: String, address: String, side: String }
    public struct Part: Sendable, Equatable {
        public var which: Which; public var region: String?; public var sprout: String?; public var along: Double?; public var around: Double?; public var leaning: Double; public var turned: Double; public var rolled: Double?
        public var measures: [String: Double], evidence: [String: Double]
        /// What can't change any more of it, and which way it went.
        public var settled: [String: Double]; public var went: String?
    }
    public struct Level: Sendable, Equatable { public var level: Double; public var starts: Double? }
    public struct Join: Sendable, Equatable { public var one: Which, other: Which }
    public var began: Int; public var hatched: Int?; public var core: String; public var parts: [Part]; public var joins: [Join]
    /// By block and address what a part grows toward, by channel or direction.
    public var sprouts: [String: [String: [String: Level]]]
}

extension Household {
    public func body(of id: Int) -> ShownBody? {
        guard let c = world.creature(id), let body = c.body, let genome = c.genome else { return nil }
        let names = rules.book.names, width = rules.channels.count, ways = rules.directions.count, parts = body.frame.parts, settled = c.committed
        func name(_ d: Def) -> String? { d == none ? nil : names[d] }
        func which(_ i: Int) -> ShownBody.Which { .init(block: names[parts[i].block], address: parts[i].address, side: parts[i].side) }
        func levels(_ range: Range<Int>, _ level: (Int) -> Double, _ def: (Int) -> Def) -> [String: Double] { Dictionary(uniqueKeysWithValues: range.filter { !level($0).isNaN }.map { (names[def($0)], level($0)) }) }
        var sprouts: [String: [String: [String: ShownBody.Level]]] = [:]
        for (block, from) in c.scaffolds { for s in rules.sprouts(genome, block, from) { sprouts[names[block], default: [:]][s.address] = Dictionary(uniqueKeysWithValues: s.levels.map { (names[$0.quality], .init(level: $0.level, starts: $0.starts)) }) } }
        return ShownBody(began: (c.began ?? 0) + world.createdAt, hatched: c.hatched.map { $0 + world.createdAt }, core: name(c.core) ?? "", parts: parts.indices.map { i in
            let p = parts[i]
            return .init(which: which(i), region: name(p.region), sprout: p.on, along: p.along, around: p.around, leaning: p.leaning, turned: p.turned, rolled: p.rolled,
                         measures: levels(0..<width, { body.measures[i * width + $0] }, { self.rules.channels[$0].def }), evidence: levels(0..<ways, { body.evidence[i * ways + $0] }, { self.rules.directions[$0].def }),
                         settled: settled.measures.isEmpty ? [:] : levels(0..<width, { settled.measures[i * width + $0] }, { self.rules.channels[$0].def }), went: settled.directions.isEmpty || settled.directions[i] == none ? nil : names[rules.directions[settled.directions[i]].def])
        }, joins: settled.joins.map { .init(one: which($0.one), other: which($0.other)) }, sprouts: sprouts)
    }
}
