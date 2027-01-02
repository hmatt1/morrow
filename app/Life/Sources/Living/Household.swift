// What the game holds in its hand: a world, the diaries of its pets, how they once looked, what was asked and not done yet, and the receipts. All of it
// is one save.
//
// Seconds here are those since 1970, as the game counts them. Inside a world they are counted from its beginning.

/// One thing a player asks for. The same id twice does nothing, and it takes effect in its second or in the next that is left.
public struct Wish: Sendable, Equatable {
    /// finds: whoever has nobody any more looks for another egg.
    /// lifts: a thing is in the hand from then on, and nobody else can use it. lays: it lies in a place, or where it is. gives: somebody has it in their arms.
    /// walks: whoever plays has gone to another place by themselves.
    public enum Kind: String, Sendable { case act, stop, name, comes, goes, saw, finds, lifts, lays, gives, walks }
    public var id: String, at: Int, kind: Kind
    /// What is done or stopped, and whom it is for.
    public var act: String?; public var other: Int?
    /// The kind of thing it is done with, and the very one that was touched. Without it life takes the one it loves, or one that lies there.
    public var thing: String?; public var which: Int?; public var howWell: Double?
    public var name: String?
    /// The kind of place where a thing is laid down, or to which somebody has walked.
    public var place: String?
    /// Of a warning that was seen: the illness, or nothing for a long life that is near its end, and since when.
    public var illness: String?; public var since: Int?
    public init(id: String, at: Int, kind: Kind, act: String? = nil, other: Int? = nil, thing: String? = nil, which: Int? = nil, howWell: Double? = nil, name: String? = nil, illness: String? = nil, since: Int? = nil, place: String? = nil) {
        self.id = id; self.at = at; self.kind = kind; self.act = act; self.other = other; self.thing = thing; self.which = which; self.howWell = howWell; self.name = name; self.illness = illness; self.since = since; self.place = place
    }

    var saved: JSON {
        func text(_ s: String?) -> JSON { s.map(JSON.text) ?? .null }
        func int(_ n: Int?) -> JSON { n.map(JSON.int) ?? .null }
        return .record(["id": .text(id), "at": .int(at), "kind": .text(kind.rawValue), "act": text(act), "other": int(other), "thing": text(thing), "which": int(which), "howWell": howWell.map(JSON.number) ?? .null, "name": text(name), "illness": text(illness), "since": int(since), "place": text(place)])
    }
    init?(_ r: JSON) {
        guard let id = r["id"].text, let at = r["at"].int, let kind = Kind(rawValue: r["kind"].text ?? "") else { return nil }
        self.init(id: id, at: at, kind: kind, act: r["act"].text, other: r["other"].int, thing: r["thing"].text, which: r["which"].int, howWell: r["howWell"].number, name: r["name"].text, illness: r["illness"].text, since: r["since"].int, place: r["place"].text)
    }
}

/// Who is in the egg that somebody finds, and the few things that whoever finds it has with them. `tools/export_rules.py` writes it from
/// `simulation/data/players.json`.
public struct NewWorld: Sendable {
    let species: String, things: [String]
    public init(reading bytes: [UInt8]) throws {
        let all = try JSON(reading: bytes)
        guard let species = all["species"].text else { throw Unreadable("nothing says how a world begins") }
        self.species = species; things = all["things"].texts
    }
}

public final class Household {
    /// Goes up when a save is written in another way. Every version has to read all older ones.
    public static let form = 1

    public let life: Stepper
    private let texts: Texts
    private var diaries: [Diary] = [], daysTold: [EntityID: (count: Int, all: [Shown.Experience])] = [:]
    /// What was asked for and isn't done yet, in the order in which it takes effect, and which was done when.
    private var waiting: [Wish] = [], receipts: [(id: String, at: Int)] = []
    /// What came to nothing before a world could hear of it: an act that nobody knows.
    private var refused: [Shown.Outcome] = []
    private var sequence = 0
    /// What became of what was asked for lately (Answers.swift).
    var answers: [Shown.Answered] = []
    /// Who is in the next egg.
    private let species: String
    /// Lived up to here, and not this second itself.
    public private(set) var now: Int
    /// Whether whoever plays is there, and when they last were. They are as a world begins: who would have begun it otherwise?
    public private(set) var isSomebodyThere = true
    private(set) var lastThere: Int?
    /// By creature: how it looked at times, which of its looks was the last that was kept, and, if it has died, whether somebody was there that evening.
    var portraits: [EntityID: [Portrait]] = [:], looked: [EntityID: String] = [:], accompanied: [EntityID: Bool] = [:]

    var world: World { life.world }
    var rules: Rules { life.rules }
    /// How many memories there were when somebody was last looked for who has come.
    private var welcomed = -1
    /// When there can be somebody again whose looks have to be kept.
    var looksAgain = (second: Int.min, memories: -1)

    // ---- Beginning ----

    /// A new world. Somebody finds an egg, and nobody can say in which country (section 11, An egg in the grass). Whoever found it is there with it a second
    /// later.
    public init(_ rules: Rules, _ texts: Texts, _ start: NewWorld, _ beginning: Beginning) throws {
        life = Stepper(rules, beginning); self.texts = texts; now = beginning.createdAt; species = start.species
        guard rules.book.find(start.species).map({ rules.book[$0]["@class"].text == "SpeciesDefinition" }) ?? false else { throw Unreadable("a world can't begin like this") }
        try ask(["founds": .text(start.species)], at: 0)
        lastThere = now
        watch()
        live(until: beginning.createdAt + 1)
        guard let egg = world.living.first else { throw Unreadable("nobody can find an egg anywhere") }
        let place: JSON = .int(world.place(of: egg.at))
        try ask(["arrivesIn": place], at: 1)
        for thing in start.things { try ask(["addsThing": .text(thing), "location": .record(["inPlace": place])], at: 1) }
        live(until: beginning.createdAt + 2)
    }

    /// Goes on from a world alone, without anything else that belongs to a save: for lives that tools have set up.
    public convenience init(_ rules: Rules, _ texts: Texts, world: JSON) throws {
        let parts = world["components"], created = parts["Origin"]["0"]["createdAt"].int ?? 0, last = parts["Clock"]["0"]["lastBoundary"].int ?? -1
        // What was asked of it until now was counted by somebody else, and no number may come twice.
        let asked = parts["PendingInputs"]["0"]["pendingInputs"].list.compactMap { $0["inputId"].text?.split(separator: "-").last.flatMap { Int($0) } }.max() ?? 0
        var out = Written()
        out.put(.record(["form": .int(Self.form), "sequence": .int(asked), "rules": .text(rules.book.print), "now": .int(created + last + 1), "isSomebodyThere": .flag(true), "world": world]))
        try self.init(rules, texts, saved: out.bytes, isCopy: true)
    }

    /// Goes on from a save. `run` is drawn anew from true chance each time (section 6).
    public init(_ rules: Rules, _ texts: Texts, saved: [UInt8], run: String? = nil, isCopy: Bool = false) throws {
        let all = try JSON(reading: saved)
        guard all["form"].int == Self.form else { throw Unreadable("this was written in another way") }
        // Under the very same rules nobody can lack anything, nor have anything that nobody knows.
        let isOfTheseRules = all["rules"].text == rules.book.print
        life = try Stepper(rules, saved: all["world"], isOfTheseRules: isOfTheseRules); self.texts = texts
        species = all["species"].text ?? rules.book.all("SpeciesDefinition").first.map { rules.book.names[$0] } ?? ""
        now = all["now"].int ?? 0
        if let run { life.beginRun(run, at: (life.world.now ?? -1) + 1) }
        if !isOfTheseRules { life.world.catchUp() }
        sequence = all["sequence"].int ?? 0; isSomebodyThere = all["isSomebodyThere"].flag ?? false; lastThere = all["lastThere"].int
        func each<T>(_ name: String, _ read: (JSON) -> T?) -> [EntityID: T] { Dictionary(uniqueKeysWithValues: all[name].record.compactMap { id, one in Int(id).flatMap { id in read(one).map { (id, $0) } } }) }
        portraits = each("portraits") { $0.list.map { Portrait($0) } }; looked = each("looked", \.text); accompanied = each("accompanied", \.flag)
        waiting = all["waiting"].list.compactMap { Wish($0) }; answers = all["answers"].list.compactMap { Shown.Answered($0) }
        receipts = all["receipts"].list.map { ($0.list.first?.text ?? "", $0.list.last?.int ?? 0) }
        for one in all["diaries"].list { write(Diary(life, texts, saved: one)) }
        watch()
        welcome(); watchLooks()
        // Whoever was there as it was saved and never said that they go is gone all the same: the app was closed from outside, or fell over.
        // To a save without `Presence` they are still wherever they stood.
        if !isCopy && (isSomebodyThere || world.caretakers.first?.came != nil) { go(at: (world.now ?? -1) + 1) }
    }
    private func watch() { life.watchers.append { [unowned self] _ in welcome(); watchLooks(); lookAfterAnswers(); lookOn() } }

    public var saved: [UInt8] {
        func each<T>(_ all: [EntityID: T], _ put: (T) -> JSON) -> JSON { .record(Dictionary(uniqueKeysWithValues: all.map { (String($0.key), put($0.value)) })) }
        var out = Written()
        out.record { out in
            out.name("accompanied"); out.put(each(accompanied, JSON.flag))
            out.name("answers"); out.list(answers) { $0.put($1.saved) }
            out.name("diaries"); out.list(diaries) { $0.put($1.saved) }
            out.name("form"); out.put(Self.form); out.name("isSomebodyThere"); out.put(isSomebodyThere)
            if let lastThere { out.name("lastThere"); out.put(lastThere) }
            out.name("looked"); out.put(each(looked, JSON.text)); out.name("now"); out.put(now); out.name("portraits"); out.put(each(portraits) { .list($0.map(\.saved)) })
            out.name("receipts"); out.list(receipts) { $0.put(.list([.text($1.id), .int($1.at)])) }
            out.name("rules"); out.put(rules.book.print); out.name("sequence"); out.put(sequence); out.name("species"); out.put(species)
            out.name("waiting"); out.list(waiting) { $0.put($1.saved) }
            out.name("world"); world.write(&out)
        }
        return out.bytes
    }

    // ---- Asking ----

    func ask(_ payload: [String: JSON], at second: Int) throws {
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
        refused.removeAll { $0.at < now - Self.lately }; answers.removeAll { $0.over.map { $0 + world.createdAt < now - Self.lately } ?? false }
    }
    private func goOn(to second: Int) {
        // A world asks before it crosses a long gap, because a clock can be wrong. Nobody can answer that yet. FINDINGS:long-absence
        if !life.mayCross(second) { try? ask(["awayUntil": .int(second)], at: (world.now ?? -1) + 1) }
        life.advance(to: second)
    }
    /// Whoever has come gets a diary, which begins in that very second.
    private func welcome() {
        if world.memories == welcomed { return }
        welcomed = world.memories
        for c in world.living where !diaries.contains(where: { $0.pet == c.id }) {
            write(Diary(life, of: c.id, texts))
        }
    }
    private func write(_ diary: Diary) { diaries.append(diary); life.write(diary) }

    // ---- Coming and going ----

    private func go(at second: Int) {
        isSomebodyThere = false; lastThere = second + world.createdAt
        // Nobody takes anything along.
        for thing in inHand { try? ask(["movesThing": .int(thing.id), "location": .record(["inPlace": .int(world.place(of: thing.at))])], at: second) }
        if let you = world.caretakers.first { try? ask(["goes": .int(you.id)], at: second) }
    }
    /// Whoever comes stands where one comes into the country in which somebody lives, and waits whether anybody comes. But they come to an egg.
    /// place: where they say they are. That may be a country in which nobody lives.
    func come(at second: Int, in place: String? = nil) {
        claimAgain(at: second)
        isSomebodyThere = true; lastThere = second + world.createdAt
        let first = world.living.first, here = world.place(first.map { world.place(of: $0.at) } ?? nobody)
        let said = place.flatMap(rules.book.find).flatMap { kind in world.places.first { $0.kind == kind } }
        if let you = world.caretakers.first, let entrance = said ?? (first?.hatched == nil && here != nil ? here : world.places.first(where: { here == nil || $0.home == here!.home })) { try? ask(["comes": .int(you.id), "location": .record(["inPlace": .int(entrance.id)])], at: second) }
    }
    /// Whoever is there and has nothing in hand looks on, which is a little company: the action of a caretaker that involves nobody. It goes by the world
    /// alone, so it comes to the same however often anybody asks how things are.
    private func lookOn() {
        guard isSomebodyThere, let now = world.now, let you = world.caretakers.first, you.came != nil, you.doing == nil, you.intent == nil, inHand.isEmpty, let looks = rules.looksOn else { return }  // who begins anything puts down what they hold
        try? ask(["action": .text(rules.book.names[looks]), "participants": .record(["doer": .int(you.id)])], at: now + 1)
    }

    private func apply(_ wish: Wish, at second: Int) {
        switch wish.kind {
        case .comes: come(at: second, in: wish.place)
        case .goes: go(at: second)
        case .name: if let other = wish.other, world.creature(other) != nil { try? ask(["names": .int(other), "petName": .text(wish.name ?? "")], at: second) }
        case .saw:
            guard let other = wish.other, let key = world.creature(other)?.key, let since = wish.since else { return }
            var payload: [String: JSON] = ["seenOn": .text(key), "onsetSecond": .int(since - world.createdAt)]
            if let illness = wish.illness { payload["illness"] = .text(illness) }
            try? ask(payload, at: second)
        case .stop:
            guard let doer = world.caretakers.first, let doing = doer.doing?.action ?? doer.intent?.action, doing != none, wish.act.map({ rules.book.names[doing] == $0 }) ?? (doing != rules.looksOn) else { return }
            try? ask(["stops": .int(doer.id)], at: second)
        case .finds: find(at: second)
        case .lifts, .lays, .gives: move(wish, at: second)
        case .walks: walk(wish, at: second)
        case .act: isThere(at: second); act(wish, at: second)
        }
    }
    /// Whoever plays is in that place from now on (ComeHere). Each kind of place is in one country only, and a country where nobody has ever been opens first.
    private func walk(_ wish: Wish, at second: Int) {
        guard let you = world.caretakers.first, let kind = wish.place.flatMap(rules.book.find) else { return }; var at = second
        func there() -> Place? { world.places.first { $0.kind == kind } }
        func goes(to place: EntityID) { try? ask(["comes": .int(you.id), "location": .record(["inPlace": .int(place)])], at: at) }
        let opens = there() == nil ? rules.book.all("HomeKindDefinition").first { rules.home($0).opens.contains(kind) } : nil; if opens == nil, there() == nil { return }
        isThere(at: second)
        // They were with somebody, and life may have them somewhere else: as they open the app they stand where one comes in. Only whoever sees them go can come along.
        if let pet = wish.other.flatMap({ world.creature($0) }), pet.death == nil, case let here = world.place(of: pet.at), here != nobody, here != world.place(of: you.id) { goes(to: here); goOn(to: at + 2); at += 2 }
        if let opens { try? ask(["establishes": .text(rules.book.names[opens])], at: at); goOn(to: at + 1); at += 1 }
        if let to = there() { goes(to: to.id) }
    }
    func isThere(at second: Int) { isSomebodyThere = true; lastThere = second + world.createdAt }

    /// Another egg. It is there a second later, and only then does anybody know where. Whoever still has somebody finds nothing.
    private func find(at second: Int) {
        let had = world.living.count
        try? ask(["founds": .text(species)], at: second)
        goOn(to: second + 1)
        if world.living.count > had && isSomebodyThere { come(at: second + 1) }
    }

    private func act(_ wish: Wish, at second: Int) {
        let pet = wish.other.flatMap { world.creature($0) } ?? world.living.first
        func refuse(_ why: String?) {
            refused.append(Shown.Outcome(id: -sequence - receipts.count, action: wish.act ?? "", other: wish.other, at: second + world.createdAt, end: Outcome.failed.rawValue))
            begins(wish, pet, at: second); ends(wish.id, .failed, [why].compactMap { $0 }, at: second)
        }
        guard let doer = world.caretakers.first, let pet else { refuse("Creature"); return }
        guard let def = wish.act.flatMap(rules.book.find), rules.actionAt(def) >= 0, !rules.action(def).byCreature else { refuse(wish.act); return }
        let e = rules.action(def)
        if e.involves.isEmpty { callUp(def, pet, wish, at: second, refuse); return }
        var people: [String: JSON] = ["doer": .int(doer.id), "other": .int(pet.id)], at = second
        for (role, takes, needs) in [("thing", e.takesThing, e.needs), ("tool", e.takesTool, e.toolNeeds)] where takes {
            guard let (thing, when) = find(wish, pet, needs, at: at) else { refuse(wish.thing ?? "Thing"); return }
            people[role] = .int(thing); at = when
            // What is in the hand is used from there, and isn't in it any more afterwards.
            if inHand.contains(where: { $0.id == thing }) { try? ask(["movesThing": .int(thing), "location": .record(["inPlace": .int(world.place(of: pet.at))])], at: at) }
        }
        var payload: [String: JSON] = ["action": .text(rules.book.names[def]), "participants": .record(people)]
        if let howWell = wish.howWell { payload["howWell"] = .number(clamp(howWell)) }
        begins(wish, pet, thing: people["thing"]?.int ?? people["tool"]?.int, at: at)
        try? ask(payload, at: at)
    }

    /// What there is only in one country. Whoever asks for it gets it only in the country it belongs to, and there where it can be: where the pet is, or else
    /// in the nearest place that has it. There is no wind in a den.
    private func callUp(_ def: Def, _ pet: Creature, _ wish: Wish, at second: Int, _ refuse: (String?) -> Void) {
        let here = world.place(of: pet.at)
        guard let you = world.caretakers.first, let home = world.find(world.place(here)?.home ?? nobody) as? Home, rules.home(home.kind).callsUp == def else { refuse((world.find(world.place(here)?.home ?? nobody) as? Home).map { rules.book.names[$0.kind] }); return }
        let there = calledUpIn(pet, rules.action(def), Look(world, [], world.now ?? 0))
        begins(wish, pet, at: second)
        try? ask(["comes": .int(you.id), "location": .record(["inPlace": .int(there)])], at: second)
        var payload: [String: JSON] = ["action": .text(rules.book.names[def]), "participants": .record(["doer": .int(you.id)])]
        if let howWell = wish.howWell { payload["howWell"] = .number(clamp(howWell)) }
        try? ask(payload, at: second)
    }

    /// What something is done with: the very one that was touched, or of those that are good for it the one the pet loves most, one that lies where it
    /// is, or a new one. A new one is there a second later, and only then has an id.
    private func find(_ wish: Wish, _ pet: Creature, _ needs: UInt64, at second: Int) -> (EntityID, Int)? {
        let kind = wish.thing.flatMap(rules.book.find), here = world.place(of: pet.at)
        if let best = best(wish.which, kind, pet, needs) { return (best, second) }
        guard let kind, rules.book[kind]["@class"].text == "ThingKindDefinition", needs & ~rules.kind(kind).offers == 0 else { return nil }
        let newest = world.nextSerial
        try? ask(["addsThing": .text(rules.book.names[kind]), "location": .record(["inPlace": .int(here)])], at: second)
        goOn(to: second + 1)
        return world.there.last { $0.id >= newest && $0.kind == kind }.map { ($0.id, second + 1) }
    }

    func best(_ which: EntityID?, _ kind: Def?, _ pet: Creature, _ needs: UInt64) -> EntityID? {
        let look = Look(world, [], world.now ?? 0), here = world.place(of: pet.at)
        if let which, let t = world.thing(which), t.gone == nil, look.affords(which, needs) { return which }
        func love(_ t: Thing) -> Double { rules.dimensions.indices.reduce(0.0) { $0 + max(0.0, look.expects(pet.row, $1, t.id)) } }
        let there = world.there.filter { look.affords($0.id, needs) && (kind == nil || $0.kind == kind) }.map { (id: $0.id, love: love($0), near: world.place(of: $0.at) == here) }
        return there.min { $0.love != $1.love ? $0.love > $1.love : $0.near != $1.near ? $0.near : $0.id < $1.id }?.id
    }

    // ---- What there is to see ----

    /// For how many seconds what is over can still be seen.
    static let lately = 60

    public var shown: Shown {
        let zero = world.createdAt, look = Look(world, [], world.now ?? 0)
        let dead = world.creatures.filter { $0.death != nil }.sorted { $0.death!.second > $1.death!.second }
        let outcomes = world.occurrences.items.filter { $0.second + zero >= now - Self.lately && rules.actionAt($0.event) >= 0 && $0.event != rules.looksOn && rules.action($0.event).byHand == .none && !world.isOutsider($0.roles.doer) && !world.isOutsider($0.roles.other) }
            .map { Shown.Outcome(id: $0.serial, action: rules.book.names[$0.event], other: $0.roles.other == nobody ? nil : mine($0.roles.other), at: $0.second + zero, end: $0.outcome.rawValue) }
        return Shown(now: now, beings: (world.living + dead).map { being($0, look) },
                     things: world.there.map { Shown.Thing(id: $0.id, kind: rules.book.names[$0.kind], place: placeName(world.place(of: $0.at)), heldBy: $0.at.holder == nobody ? nil : mine($0.at.holder), states: levels(of: $0)) },
                     outcomes: (outcomes + refused).sorted { $0.at < $1.at }, answers: answered(), awaited: world.awaitedEggs, applied: receipts.suffix(500).map(\.id),
                     family: world.creatures.map { c in Shown.Kin(id: c.id, name: c.name, parents: ["firstParent", "secondParent"].compactMap { c.descent[$0].int }, born: (c.hatched ?? c.began ?? 0) + zero, died: c.death != nil, home: (world.find(world.place(world.place(of: c.at))?.home ?? nobody) as? Home).map { rules.book.names[$0.kind] }) },
                     happenings: world.underWay.sorted { $0.serial < $1.serial }.map { Shown.Happening(id: $0.serial, kind: rules.book.names[$0.happening], place: placeName($0.place), began: $0.start + zero, ends: $0.end + zero, gives: gives($0, look)) },
                     heard: Dictionary(world.places.map { (placeName($0.id), heard($0, look)) }) { $0.merging($1) { max($0, $1) } },
                     cycles: Dictionary(rules.cycles.map { (rules.book.names[rules.signals[$0.signal]], world.strength(of: $0, at: world.now ?? 0)) }) { max($0, $1) })
    }
    /// What can be seen of a thing: how whole it is, or how much of a nest is left.
    private func levels(of one: Receptive) -> [String: Double] { Dictionary(uniqueKeysWithValues: rules.states.indices.filter { rules.states[$0].visible && !one.states[$0].isNaN }.map { (rules.book.names[rules.states[$0].def], one.states[$0]) }) }
    /// What a happening gives right now, by signal, to whomever it reaches most.
    private func gives(_ one: UnderWay, _ look: Look) -> [String: Double] {
        var found: [String: Double] = [:]
        for i in rules.happening(one.happening).emits {
            let e = rules.emissions[i], name = rules.book.names[rules.signals[e.signal]]
            if let level = look.given(e, one.roles.doer != nobody ? one.roles.doer : one.place, one.roles), level > found[name] ?? 0.0 { found[name] = level }
        }
        return found
    }
    /// What reaches a place, by signal, each as strong as it is from whatever gives most of it. What somebody calls up there, such as a gust, reaches only
    /// whoever is near, and is there all the same.
    private func heard(_ place: Place, _ look: Look) -> [String: Double] {
        var found: [String: Double] = [:]
        func note(_ signal: Int, _ level: Double) { let name = rules.book.names[rules.signals[signal]]; found[name] = max(found[name] ?? 0.0, level) }
        for one in place.exposures { note(one.signal, one.level) }
        for c in world.caretakers where world.place(of: c.at) == place.id {
            guard let doing = c.doing, rules.action(doing.action).involves.isEmpty else { continue }
            for i in rules.action(doing.action).emits where rules.emissions[i].after < 0 { if let level = look.given(rules.emissions[i], c.id, doing.roles.at(place.id), doing.howWell) { note(rules.emissions[i].signal, level) } }
        }
        return found
    }
    /// The one who plays is nobody's number out there.
    private func mine(_ id: EntityID) -> Int { id == world.caretakers.first?.id ? Shown.player : id }
    private func placeName(_ id: EntityID) -> String { world.place(id).map { rules.book.names[$0.kind] } ?? "" }

    private func being(_ c: Creature, _ look: Look) -> Shown.Being {
        let zero = world.createdAt, names = rules.book.names
        var b = Shown.Being(id: c.id, name: c.name, stage: stage(c), hatched: c.hatched.map { $0 + zero }, place: placeName(world.place(of: c.at)))
        b.activity = c.death == nil ? activity(c) : nil
        // What it has made up its mind to do is settled a second later, or when it gets there (section 6). Until then it can still come to nothing.
        if c.death == nil, let wants = c.intent, wants.action != none {
            b.next = Shown.Activity(id: 0, action: names[wants.action], doer: c.id, other: wants.roles.other == nobody ? nil : mine(wants.roles.other), thing: wants.roles.thing != nobody ? wants.roles.thing : wants.roles.tool != nobody ? wants.roles.tool : nil,
                                    began: wants.settles + zero, ends: wants.settles + zero, answers: wants.sign == none ? nil : names[wants.sign])
        }
        // Of an egg one is told how far it is on the way, too: that is what a hand on it waits for. Nothing else could be seen of it.
        let awaited = c.hatched == nil ? Set(rules.species(c.kind).hatches.filter { rules.tests[$0].kind == .quantity && rules.tests[$0].quantity.sort == .state }.map { rules.tests[$0].quantity.at }) : []
        for (i, state) in rules.states.all.enumerated() where (state.visible || awaited.contains(i)) && !c.states[i].isNaN { b.states[names[state.def]] = c.states[i] }
        for (i, trait) in rules.traits.all.enumerated() where !c.traits[i].isNaN { b.traits[names[trait.def]] = c.traits[i] }
        for one in c.ailments where one.ended == nil {
            for (i, sign) in rules.illness(one.illness).signs.enumerated() { b.signs.append(names[sign]); if i == 0 { b.ails.append(.init(illness: names[one.illness], sign: names[sign], since: one.onset + zero, seen: one.saw != nil)) } }
        }
        if let near = c.near {
            for (i, sign) in (rules.species(c.kind).oldAge?.signs ?? []).enumerated() { b.signs.append(names[sign]); if i == 0 { b.ails.append(.init(illness: nil, sign: names[sign], since: near + zero, seen: c.nearSeen != nil)) } }
        }
        if let death = c.death { b.death = .init(at: death.second + zero, illness: death.of.flatMap { of in c.ailments.first { $0.serial == of } }.map { names[$0.illness] }, accompanied: accompanied[c.id]) }
        if let hatched = c.hatched { b.experiences.append(.init(at: hatched + zero, event: "Hatched", place: "", says: nil)) }
        b.experiences += itsDays(c.id)
        b.close = close(c, look); b.tricks = tricks(c, look); b.looks = looks(c); b.line = c.line == none ? nil : names[c.line]
        b.offers = offers(c, look)
        for one in wrappings(c) {
            if let i = b.wrapped.firstIndex(where: { $0.thing == one.roles.thing }) { b.wrapped[i].until = max(b.wrapped[i].until, one.end + zero) } else { b.wrapped.append(Shown.Wrapped(thing: one.roles.thing, act: names[one.action], until: one.end + zero)) }
        }
        return b
    }

    /// A day is one thing to look back on: all that is said of it, and of what took place on it something that it did or was given for a picture. Days that are
    /// over never change, so each is put together once.
    private func itsDays(_ pet: EntityID) -> [Shown.Experience] {
        let days = diaries.first { $0.pet == pet }?.days ?? []
        var (count, all) = daysTold[pet] ?? (0, [])
        for day in days.dropFirst(count) {
            let lines = day.lines.filter { !$0.isSummary }
            guard let shows = lines.first(where: { $0.event.flatMap(rules.book.find).map { rules.actionAt($0) >= 0 } ?? false }) ?? lines.first else { continue }
            all.append(.init(at: shows.second + world.createdAt, event: shows.event ?? "", place: shows.place ?? "", says: lines.map(\.text).joined(separator: "\n")))
        }
        count = days.count; daysTold[pet] = (count, all)
        return all
    }

    func stage(_ c: Creature) -> String {
        let since: Since = c.hatched == nil ? .beginning : .hatching, age = (c.death?.second ?? world.now ?? 0) - (c.hatched ?? c.began ?? 0)
        return rules.stages.last { $0.since == since && age >= $0.starts && age < $0.ends }.map { rules.book.names[$0.def] } ?? ""
    }

    /// What is done with it goes before what it does, but only if that takes its hands: somebody who is praised, or sees a raised hand, goes on with their own.
    private func activity(_ c: Creature) -> Shown.Activity? {
        func isWith(_ one: Activity) -> Bool { world.isWith(one.roles, c.id) }
        let of = world.caretakers.first { ($0.emergencies + [$0.doing].compactMap { $0 }).contains(where: isWith) }
        let with = of.flatMap { $0.emergencies.first(where: isWith) ?? $0.doing }
        guard let one = with.flatMap({ c.hatched == nil || rules.action($0.action).occupiesOther ? $0 : nil }) ?? look(occupied: c) ?? c.doing else { return nil }
        let zero = world.createdAt
        return Shown.Activity(id: one.serial, action: rules.book.names[one.action], doer: mine(one.roles.doer), other: one.roles.other == nobody ? nil : mine(one.roles.other), thing: one.roles.thing != nobody ? one.roles.thing : one.roles.tool != nobody ? one.roles.tool : nil,
                              began: one.start + zero, ends: one.end + zero, answers: one.sign == none ? nil : rules.book.names[one.sign])
    }
    /// Only by somebody at home. What was played on a visit was seen on the screen already, and a life only feels it a little later. But if it comes to a call meanwhile, one sees that.
    private func look(occupied c: Creature) -> Activity? { Look(world, [], world.now ?? 0).occupied(c.id, atHome: true) }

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

}

/// Everything there is to see at one second. Names are the ontology's, such as `Action_Cuddle`.
public struct Shown: Sendable, Equatable {
    public static let player = 0
    public struct Activity: Sendable, Equatable { public var id: Int; public var action: String; public var doer: Int; public var other: Int?; public var thing: Int?; public var began: Int; public var ends: Int; public var answers: String? }
    public struct Experience: Sendable, Equatable { public var at: Int; public var event: String; public var place: String; public var says: String? }
    public struct Ailing: Sendable, Equatable { public var illness: String?; public var sign: String; public var since: Int; public var seen: Bool }
    public struct Close: Sendable, Equatable { public var what: String; public var when: String? }
    public struct Trick: Sendable, Equatable { public var sign: String, answer: String }
    /// accompanied: whether somebody was there that evening, if it is known whether anybody ever is.
    public struct Death: Sendable, Equatable { public var at: Int; public var illness: String?; public var accompanied: Bool? }
    public struct Look: Sendable, Equatable { public var at: Int, stage: String }
    /// Rain, thunder, minnows: what goes on by itself. Without a place it is everywhere.
    /// gives: how strong each signal is that it gives.
    public struct Happening: Sendable, Equatable { public var id: Int, kind: String, place: String, began: Int, ends: Int, gives: [String: Double] }
    public struct Being: Sendable, Equatable {
        public var id: Int; public var name: String?; public var stage: String; public var hatched: Int?; public var place: String
        public var activity: Activity?; public var states: [String: Double] = [:]; public var signs: [String] = []; public var traits: [String: Double] = [:]; public var experiences: [Experience] = []
        public var ails: [Ailing] = []; public var close: [Close] = []; public var tricks: [Trick] = []; public var looks: [Look] = []; public var death: Death?
        /// The line it was founded of, such as `Line_Whisk`.
        public var line: String?
        /// What whoever plays could do with it right now (Answers.swift), and what was laid on it and still warms it.
        public var offers: [Offered] = [], wrapped: [Wrapped] = []
        /// What it is about to do by itself, and from when on. It has no id yet, and may come to nothing.
        public var next: Activity?
    }
    public struct Thing: Sendable, Equatable { public var id: Int; public var kind: String; public var place: String; public var heldBy: Int?; public var states: [String: Double] }
    public struct Outcome: Sendable, Equatable { public var id: Int; public var action: String; public var other: Int?; public var at: Int; public var end: String }
    public struct Kin: Sendable, Equatable { public var id: Int; public var name: String?; public var parents: [Int]; public var born: Int; public var died: Bool
        /// The kind of home it lives in, or did, such as `HomeKind_Tide`.
        public var home: String?
    }
    /// awaited: the keys of eggs that were agreed on with a friend and have no room yet.
    public var now: Int, beings: [Being], things: [Thing], outcomes: [Outcome], answers: [Answered], awaited: [String], applied: [String], family: [Kin], happenings: [Happening]
    /// By place what there is there now, and how strongly: `Signal_Rain`, `Signal_Cover`.
    public var heard: [String: [String: Double]]
    /// How strong everything is that comes and goes with the hour, the moon or the year, 0 to 1, by what it gives: `Signal_Daylight`.
    public var cycles: [String: Double]
}

