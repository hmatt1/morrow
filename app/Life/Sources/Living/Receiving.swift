// simulation/receiving.py: what is asked of a world from outside (sections 5, 6, 8 and 11). What comes from a friend's world is in Friends.swift.

/// What is asked. Each sort is recognized by the one field that only it has.
enum Payload {
    case act(action: Def, roles: Roles, howWell: Double?), stop(EntityID)
    case addThing(Def, Where), moveThing(EntityID, Where), removeThing(EntityID)
    case addPlace(Def, home: EntityID), addPassage(Def, one: EntityID, other: EntityID), establishHome(Def), changePolicy(Def, home: EntityID)
    case addCaretaker(EntityID), comes(EntityID, Where), goes(EntityID), found(Def), moveCreature(EntityID, Where), namePet(EntityID, String)
    case clockOffset(Int), confirmAbsence(Int), warningSeen(key: String, illness: Def, onset: Int)
    case approvalArrives(JSON), claimEgg(String, Where)
    case meet(JSON), thingBrought(JSON), visitEvent(JSON), bondTold(JSON), visitEnds(String)

    /// Of which visit that is told that has to have begun for it.
    var visit: String? { switch self { case .thingBrought(let p), .visitEvent(let p), .bondTold(let p): p["visitKey"].text; case .visitEnds(let key): key; default: nil } }
}

/// One thing that is asked, as it came and as it is understood.
struct Input { var id: String; var second: Int; var sequence: Int; var asked: JSON; var payload: Payload; var applied: Int? = nil }

extension Payload {
    init(reading p: JSON, by rules: Rules) throws {
        let book = rules.book
        func def(_ name: String, _ className: String) throws -> Def {
            guard let text = p[name].text, let d = book.find(text), book[d]["@class"].text == className else { throw Unreadable("\(name) is no \(className)") }
            return d
        }
        func id(_ name: String) throws -> EntityID { guard let n = p[name].int, n > 0 else { throw Unreadable("\(name) says nobody") }; return n }
        func place() throws -> Where { guard let at = Where(reading: p["location"]) else { throw Unreadable("the location says nothing") }; return at }
        let asked = p.record
        if asked["action"] != nil {
            guard let roles = Roles(reading: p["participants"]) else { throw Unreadable("nobody takes part") }
            self = .act(action: try def("action", "ActionDefinition"), roles: roles, howWell: p["howWell"].number)
        } else if asked["stops"] != nil { self = .stop(try id("stops"))
        } else if asked["addsThing"] != nil { self = .addThing(try def("addsThing", "ThingKindDefinition"), try place())
        } else if asked["movesThing"] != nil { self = .moveThing(try id("movesThing"), try place())
        } else if asked["removesThing"] != nil { self = .removeThing(try id("removesThing"))
        } else if asked["addsPlace"] != nil { self = .addPlace(try def("addsPlace", "PlaceKindDefinition"), home: try id("toHome"))
        } else if asked["addsPassage"] != nil { self = .addPassage(try def("addsPassage", "PassageKindDefinition"), one: try id("onePlace"), other: try id("otherPlace"))
        } else if asked["establishes"] != nil { self = .establishHome(try def("establishes", "HomeKindDefinition"))
        } else if asked["newPolicy"] != nil { self = .changePolicy(try def("newPolicy", "HomePolicyDefinition"), home: try id("toHome"))
        } else if asked["arrivesIn"] != nil { self = .addCaretaker(try id("arrivesIn"))
        } else if asked["comes"] != nil { self = .comes(try id("comes"), try place())
        } else if asked["goes"] != nil { self = .goes(try id("goes"))
        } else if asked["founds"] != nil { self = .found(try def("founds", "SpeciesDefinition"))
        } else if asked["movesCreature"] != nil { self = .moveCreature(try id("movesCreature"), try place())
        } else if asked["names"] != nil { self = .namePet(try id("names"), p["petName"].text ?? "")
        } else if let offset = p["localOffset"].int { self = .clockOffset(offset)
        } else if let until = p["awayUntil"].int { self = .confirmAbsence(until)
        } else if let key = p["seenOn"].text, let onset = p["onsetSecond"].int { self = .warningSeen(key: key, illness: p["illness"].isNull ? none : try def("illness", "IllnessDefinition"), onset: onset)
        } else if asked["approves"] != nil { self = .approvalArrives(p)
        } else if asked["introduces"] != nil { self = .meet(p)
        } else if asked["bringsAlong"] != nil { self = .thingBrought(p)
        } else if asked["shares"] != nil { self = .visitEvent(p)
        } else if asked["bondOf"] != nil { self = .bondTold(p)
        } else if let visit = p["endsVisit"].text { self = .visitEnds(visit)
        } else if let child = p["claimsChild"].text { self = .claimEgg(child, try place())
        } else { throw Unreadable("this isn't built yet: \(asked.keys.sorted().joined(separator: ", "))") }
    }
}

extension Where {
    init?(reading p: JSON) {
        if let n = p["inPlace"].int { self = .inPlace(n) } else if let n = p["insideThing"].int { self = .inside(n) } else if let n = p["heldBy"].int { self = .heldBy(n) } else { return nil }
    }
}
extension Roles {
    init?(reading p: JSON) {
        guard case .record = p else { return nil }
        self.init(doer: p["doer"].int ?? nobody, other: p["other"].int ?? nobody, thing: p["thing"].int ?? nobody, tool: p["tool"].int ?? nobody, place: p["place"].int ?? nobody)
    }
}

extension World {
    /// Whether something is told of a visit that hasn't begun here.
    func waits(_ one: Input) -> Bool { one.payload.visit.map { key in !visits.contains { $0.key == key } } ?? false }
    /// When each input that hasn't been applied yet is to be, and from when on there is one to forget. What is told of a visit that hasn't begun here isn't due
    /// at any second.
    func waitingInputs() -> (seconds: [Int], forgets: Int) {
        if let waiting { return waiting }
        let oldest = inputs.map { $0.applied == nil || $0.applied == 0 ? $0.second : $0.applied! }.min() ?? 1 << 62
        waiting = (inputs.filter { $0.applied == nil && !waits($0) }.map(\.second), oldest + floored(rules.world.inputsKept * Double(hour)) + 1)
        return waiting!
    }
}

struct Receiving {
    let world: World, rules: Rules, look: Look, second: Int
    /// What was done by hand in this second. It leaves something behind once everything that was asked has been done.
    private final class Hands { var did: [(action: Int, roles: Roles, here: EntityID)] = [] }
    private let hands = Hands()
    init(world: World, rules: Rules, look: Look, second: Int) { self.world = world; self.rules = rules; self.look = look; self.second = second }

    func run() {
        let (waiting, forgets) = world.waitingInputs()
        if second < forgets && !waiting.contains(where: { $0 <= second }) { return }
        var due = world.inputs.filter { $0.applied == nil && $0.second <= second }.sorted { ($0.second, $0.sequence) != ($1.second, $1.sequence) ? ($0.second, $0.sequence) < ($1.second, $1.sequence) : before($0.id, $1.id) }
        // Always the first that can be. So as a visit begins, all that waited for it comes before anything else.
        while let next = due.firstIndex(where: { !world.waits($0) }) {
            let one = due.remove(at: next)
            if let refuses = world.refusesBefore, one.second < refuses { world.inputs.removeAll { $0.id == one.id }; continue }
            apply(one.payload)
            if let at = world.inputs.firstIndex(where: { $0.id == one.id }) { world.inputs[at].applied = second }
        }
        if !hands.did.isEmpty { let does = Resolving(world: world, rules: rules, look: look, second: second); for one in hands.did { does.byHand(rules.actions[one.action], one.roles, one.here) } }
        let oldest = second - floored(rules.world.inputsKept * Double(hour))
        func isOld(_ one: Input) -> Bool { (one.applied == nil || one.applied == 0 ? one.second : one.applied!) < oldest }
        if world.inputs.contains(where: isOld) { world.inputs.removeAll(where: isOld); world.refusesBefore = max(world.refusesBefore ?? 0, oldest) }
        world.waiting = nil
    }

    private func apply(_ payload: Payload) {
        switch payload {
        case .act(let action, let roles, let howWell): act(rules.action(action), roles, howWell)
        case .stop(let agent): stop(agent)
        case .addThing(let kind, let at): byHand(.laysDown, world.beginThing(kind, at).id, nobody)
        case .moveThing(let thing, let at): if let one = world.thing(thing), one.gone == nil, !goesIntoItself(thing, at) { move(one, at) }
        case .removeThing(let thing): if let one = world.thing(thing), one.gone == nil { remove(one) }
        case .addPlace(let kind, let home): openPlace(kind, home)
        case .addPassage(let kind, let one, let other): if let a = world.place(one), let b = world.place(other), a.home == b.home { join(kind, one, other) }
        case .establishHome(let kind): let home = rules.home(kind); if world.homes.filter({ $0.kind == kind }).count < home.most { establish(home) }
        case .changePolicy(let policy, let home): (world.find(home) as? Home)?.policy = policy
        case .addCaretaker(let place): let one = Caretaker(world.serial()); one.at = .inPlace(place); one.came = second; world.add(one)
        case .comes(let who, let at): if let one = world.caretaker(who), world.place(at.place) != nil { isThere(one, at.place) }
        case .goes(let who): if let one = world.caretaker(who), one.came != nil { one.came = nil; one.intent = nil; world.put(who, .nowhere) }
        case .found(let species): found(species)
        case .moveCreature(let who, let at): if let c = world.creature(who), c.death == nil, !goesIntoItself(who, at), carry(who, at) { stop(who) }
        case .namePet(let who, let name): world.creature(who)?.name = name
        case .clockOffset(let offset): world.offset = offset
        case .confirmAbsence: break  // nothing to do in here: the stepper looks for it before it crosses a long gap
        case .warningSeen(let key, let illness, let onset): warningSeen(key, illness, onset)
        case .approvalArrives(let told): world.approvalArrives(told, second)
        case .claimEgg(let child, let at): world.claimEgg(child, at, second, letsIn: letsIn)
        case .meet(let p): world.meet(p, second)
        case .thingBrought(let p): world.thingBrought(p)
        case .visitEvent(let p): world.visitEvent(p, second)
        case .bondTold(let p): world.bondTold(p, second)
        case .visitEnds(let key): world.visitEnds(key, second)
        }
    }

    // ---- By hand ----

    /// Somebody has moved a thing by hand, and that is something they did (section 8, By hand).
    private func move(_ thing: Thing, _ at: Where) {
        let had = had(by: thing.id), before = hand(with: thing), here = world.place(of: thing.id)
        if !carry(thing.id, at) { return }
        let after = hand(with: thing), robbed = had.filter { $0 != thing.at.holder }
        if !robbed.isEmpty || (after != nobody && before == nobody) { for who in robbed.isEmpty ? [nobody] : robbed { byHand(.takesAway, thing.id, after != nobody ? after : before, who, here) } }
        if after == nobody { byHand(.laysDown, thing.id, before) }
    }
    private func remove(_ thing: Thing) {
        let had = had(by: thing.id)
        for who in had.isEmpty ? [nobody] : had { byHand(.takesAway, thing.id, hand(with: thing), who) }
        world.setAside(thing, second)
    }
    /// The caretaker who has a thing in their hand.
    private func hand(with thing: Thing) -> EntityID { world.isCaretaker(thing.at.holder) ? thing.at.holder : nobody }
    /// The creatures that hold a thing or are doing something with it.
    private func had(by thing: EntityID) -> [EntityID] { world.living.filter { c in world.thing(thing)?.at.holder == c.id || c.doing?.roles.thing == thing || c.doing?.roles.tool == thing }.map(\.id) }
    /// When nobody knows whose hand that was, it was that of the first caretaker who is there, or else of the first there is.
    private func byHand(_ how: HandMove, _ thing: EntityID, _ hand: EntityID, _ whom: EntityID = nobody, _ here: EntityID = nobody) {
        guard let action = rules.byHand(how), let doer = hand != nobody ? hand : (world.caretakers.first { $0.came != nil } ?? world.caretakers.first)?.id else { return }
        hands.did.append((action, Roles(doer: doer, other: whom, thing: thing), here != nobody ? here : world.place(of: thing)))
    }

    private func key(_ serial: EntityID) -> String { "\(world.worldKey)/\(world.branch)/\(serial)" }

    // ---- Doing ----

    private func act(_ e: Action, _ roles: Roles, _ howWell: Double?) {
        guard !e.byCreature, let doer = world.caretaker(roles.doer) else { return }
        atHand(doer, e, roles)
        if doer.at == .nowhere { return }  // whoever has gone does nothing here, unless it is with somebody: then they have come
        if !e.emergency {
            // Who has just asked to let go has let go, also if nothing comes of what they ask for now.
            let letsGo = doer.intent.map { $0.stopsFirst || $0.action == none } ?? false
            doer.intent = Intent(action: e.def, roles: roles, settles: second, howWell: howWell, stopsFirst: letsGo)
            return
        }
        guard let other = world.creature(roles.other), other.death == nil, other.hatched != nil else { return }
        doer.emergencies.append(Activity(serial: world.serial(), action: e.def, roles: roles, start: second, end: second + e.longest, howWell: howWell))
    }

    /// Puts a caretaker where whoever they do something with is, and what they do it with into their hands (section 8).
    private func atHand(_ doer: Caretaker, _ e: Action, _ roles: Roles) {
        func lives(_ id: EntityID) -> Bool { world.creature(id).map { $0.death == nil } ?? world.thing(id).map { $0.gone == nil } ?? false }
        guard let first = [roles.other, roles.thing].first(where: lives) else { return }
        let here = world.place(of: first), stands = world.place(of: doer.id)
        if e.fromAfar && stands != nobody && look.canGet(from: stands, to: here) { return }  // a call carries, so whoever calls stays where they are
        isThere(doer, here)
        for thing in [roles.thing, roles.tool] where lives(thing) && world.place(of: thing) != here && !somebodyIn(thing) { world.put(thing, .inPlace(here)) }
    }
    /// A caretaker is in a place from now on. If they weren't there at all they have come. Whoever goes is nowhere: Resolving ends what they were
    /// doing, and nobody can begin anything with them.
    private func isThere(_ one: Caretaker, _ place: EntityID) {
        if one.came == nil { one.came = second }
        if world.place(of: one.id) != place { world.put(one.id, .inPlace(place)) }
    }
    private func somebodyIn(_ thing: EntityID) -> Bool { world.living.contains { world.containers($0.id).contains(thing) } }

    /// An intent without an action only wants to stop.
    private func stop(_ agent: EntityID) {
        let intent = Intent(action: none, roles: Roles(doer: agent), settles: second)
        if let c = world.creature(agent) { c.intent = intent } else { world.caretaker(agent)?.intent = intent }
    }

    // ---- Things and places ----

    private func goesIntoItself(_ id: EntityID, _ to: Where) -> Bool {
        var at = to
        while true {
            let inside = at.thing != nobody ? at.thing : at.holder
            if inside == nobody { return false }
            if inside == id { return true }
            at = world.whereabouts(inside)
        }
    }

    @discardableResult private func openPlace(_ kind: Def, _ home: EntityID) -> EntityID {
        let place = Place(world.serial(), rules)
        place.kind = kind; place.home = home
        world.start(place)
        world.add(place)
        return place.id
    }
    private func join(_ kind: Def, _ one: EntityID, _ other: EntityID) {
        let low = min(one, other), high = max(one, other)
        if low == high || world.passages.contains(where: { $0.one == low && $0.other == high }) { return }
        world.passages.append(Passage(one: low, other: high, kind: kind, openness: rules.passage(kind).open))
        world.passages.sort { ($0.one, $0.other) < ($1.one, $1.other) }
    }
    @discardableResult private func establish(_ kind: HomeRule) -> Home {
        let home = Home(world.serial())
        home.kind = kind.def; home.key = key(home.id)
        world.add(home)
        var places: [Def: EntityID] = [:]
        for place in kind.opens { places[place] = openPlace(place, home.id) }
        for way in kind.passages { join(way.kind, places[way.one]!, places[way.other]!) }
        return home
    }

    // ---- Whoever lives there ----

    /// Whoever has nobody finds an egg, in a country that is drawn (section 11, An egg in the grass). It had lain there already for as long as its
    /// species says (section 7, Eggs).
    private func found(_ species: Def) {
        if world.living.contains(where: { $0.isPet != false }) || rules.eggsLieIn.isEmpty { return }
        let kind = rules.home(rules.eggsLieIn[whole(world.chance(.receiving, second, nobody, "country") * Double(rules.eggsLieIn.count))])
        let home = world.homes.first { $0.kind == kind.def } ?? establish(kind)
        guard let place = world.places.first(where: { $0.home == home.id && $0.kind == kind.eggLiesIn }) else { return }  // it has lost that place, or never had it
        let c = Creature(world.serial(), rules)
        c.kind = species; c.at = .inPlace(place.id); c.began = second - rules.species(species).lain; c.key = key(c.id); c.origin = c.key
        c.descent = .record(["foundedIn": .text(world.worldKey)]); c.isPet = true
        world.add(c)
        if !letsIn(home.id) { world.forget(c) }
    }
    /// Whether a home's policy passes, with everybody where they have just been put.
    private func letsIn(_ home: EntityID) -> Bool { look.letsIn(home) }

    /// Puts somebody or something somewhere, with all in it. Nothing moves if that takes somebody to a home that won't have them.
    @discardableResult private func carry(_ id: EntityID, _ to: Where) -> Bool {
        let was = world.whereabouts(id)
        let along = world.living.filter { $0.id == id || world.containers($0.id).contains(id) || $0.at.holder == id }
        func homes() -> [EntityID] { along.map { world.place(world.place(of: $0.id))?.home ?? nobody } }
        let lived = homes()
        world.put(id, to)
        for home in Set(zip(homes(), lived).filter { $0 != $1 }.map(\.0)).sorted() where !letsIn(home) { world.put(id, was); return false }
        return true
    }

    // ---- What was seen ----

    /// Counts only for the very ailment, or end of a life, that it names by who it is about, with what and since when.
    private func warningSeen(_ key: String, _ illness: Def, _ onset: Int) {
        for c in world.creatures where c.key == key {
            if illness == none { if c.near == onset && c.nearSeen == nil { c.nearSeen = second }; continue }
            if let at = c.ailments.firstIndex(where: { $0.illness == illness && $0.onset == onset }), c.ailments[at].saw == nil { c.ailments[at].saw = second }
        }
    }
}
