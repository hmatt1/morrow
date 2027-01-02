// simulation/visiting.py, and of simulation/acting.py how it is played: what a world takes down of a visit as it is told of it, and lives of it after that
// (section 12, and app/Friends/LIFE.md, part B).
//
// Everything both phones agreed on names the two by side and things by number. What either is here is settled once, as it is taken down. Anything told of a
// visit that hasn't begun here waits among the pending inputs, whatever it is, and is taken in right after its Meet.

/// One visit, as this world has it.
struct Visit {
    /// Something that was shared: what it was told to be, and what it is here.
    struct Brought { var number: Int, told: JSON, takenFor: EntityID }
    let key: String, serial: EntityID, ourPet: EntityID, guest: EntityID, happensIn: EntityID, ourSide: String
    var ended: Int?, played = 0
    /// What both agreed on, as it was told, by its numbers, and how many of them have been begun.
    var events: [JSON] = [], things: [Brought] = []
    /// What else was said of it, and nobody here asks for: of which world and home the guest is, and since when it goes on.
    var more: [String: JSON]
    func event(_ number: Int) -> JSON? { events.first { $0["eventNumber"].int == number } }
}
/// What is played of a visit right now.
struct Playing { var activity: Activity, visit: String, event: Int }

extension Stranger {
    /// Somebody or something of another world. Of them only what was seen can be read (section 5), and they are in no place here.
    var isElsewhere: Bool { className == "Outsider" || className == "ThingAbroad" }
    /// Works out anew what can be read of it, after what is kept of it has changed. `looks` is what was told of something a friend brought.
    func know(_ rules: Rules, looks: JSON? = nil) {
        let told = looks ?? kept["LastSeen"]?["lastSeen"] ?? .null
        kind = (className == "ThingAbroad" ? kept["ThingKind"]?["thingKind"] : told["species"])?.text.flatMap(rules.book.find) ?? none
        levels = [:]
        for one in told["seenLevels"].list { if let d = one["quantity"].text.flatMap(rules.book.find), rules.canBeSeen(d), let level = one["level"].number { levels[d] = level } }
        let passing = kept["Passing"] ?? .null
        passed = passing["heardSecond"].int; passedDay = passing["localDay"].text.flatMap { dayNumber(written: $0) }
    }
    var nameShown: String? { kept["LastSeen"]?["lastSeen"]["nameShown"].text.flatMap { $0.isEmpty ? nil : $0 } }
}
extension Rules {
    /// Whether a guest shows that: a trait, or a state that can be seen.
    func canBeSeen(_ d: Def) -> Bool { traits.all.contains { $0.def == d } || states.all.contains { $0.def == d && $0.visible } }
}

extension World {
    func stranger(_ id: EntityID) -> Stranger? { find(id).flatMap { $0.sort == .stranger ? unsafeDowncast($0, to: Stranger.self) : nil } }
    func isOutsider(_ id: EntityID) -> Bool { stranger(id)?.className == "Outsider" }
    /// Whether somebody has died, as far as anybody here knows: of whoever lives elsewhere only their home can say so.
    func hasDied(_ id: EntityID) -> Bool { creature(id).map { $0.death != nil } ?? (stranger(id)?.passed != nil) }
    private func visitAt(_ key: String) -> Int? { visits.firstIndex { $0.key == key } }

    // ---- Taking down ----

    func meet(_ p: JSON, _ second: Int) {
        guard let key = p["visitKey"].text, p["ourRun"].text == run, visitAt(key) == nil, let pet = p["ourPet"].int.flatMap({ creature($0) }) else { return }
        let comes = p["introduces"], guest = guest(comes)
        guest.kept["LastSeen"] = .record(["lastSeen": comes["looks"], "seenSecond": .int(second)])
        let wasGone = guest.passed != nil
        if wasGone { guest.kept["Passing"] = .record([:]); memories += 1 }  // whoever comes lives
        guest.know(rules)
        if wasGone { comesBack(guest.id, second) }
        func occasion(_ one: JSON) -> [JSON] { [one["occasion"], one["stage"]] }
        let has = guest.kept["Portraits"]?["portraits"].list ?? [], new = comes["showsPortraits"].list.filter { one in !has.contains { occasion($0) == occasion(one) } }
        if !new.isEmpty { guest.kept["Portraits"] = .record(["portraits": .list(JSON.inOrder(has + new, by: ["occasion", "stage"]))]) }
        var more: [String: JSON] = ["startSecond": .int(second)]
        for name in ["theirWorldKey", "theirBranch", "theirHomeKey", "commonRules"] where !p[name].isNull { more[name] = p[name] }
        let home = place(place(of: pet.at)).flatMap { find($0.home) as? Home }
        if let homeKey = home?.key { more["ourHomeKey"] = .text(homeKey) }
        let visit = Visit(key: key, serial: serial(), ourPet: pet.id, guest: guest.id, happensIn: p["happensIn"].int ?? nobody, ourSide: p["ourSide"].text ?? "First", more: more)
        visits.insert(visit, at: visits.firstIndex { before(key, $0.key) } ?? visits.count)
        waiting = nil
    }

    /// Who comes. That is always somebody from elsewhere, also when a copy of one of our own does, with the very same key.
    private func guest(_ comes: JSON) -> Stranger {
        let key = comes["key"].text ?? "", told = comes["lineages"].list, who = getToKnow(told, [key])
        if let one = stranger(who[key]!) { return one }
        if let same = strangers.filter({ $0.className == "Outsider" && $0.kept["Identity"]?["key"].text == key }).min(by: { $0.id < $1.id }) { return same }
        let copy = bringOutsider(key)
        for one in told where one["key"].text == key { learn(copy.id, one, who) }
        return copy
    }

    /// Somebody who was taken for dead lives. Whoever here was its partner and has found somebody else keeps that one, and the old bond is over (section 9).
    private func comesBack(_ guest: EntityID, _ second: Int) {
        for c in living {
            guard let at = c.relations.firstIndex(where: { $0.whom == guest }), (c.relations[at].turns ?? 0) % 2 == 1, hasOthers(c, besides: guest, second) else { continue }
            c.relations[at].comes(to: c.relations[at].turns! + 1, second)
        }
    }
    /// Whether it has as many partners as one can have without that one.
    private func hasOthers(_ c: Creature, besides: EntityID, _ second: Int) -> Bool { let look = Look(self, [], second); return c.relations.filter { $0.whom != besides && look.bond($0) != nil }.count >= rules.world.partners }

    /// Something is shared. Ours stays the very thing it is. Theirs is a ThingAbroad here: a cue, and no Thing.
    func thingBrought(_ p: JSON) {
        guard let at = p["visitKey"].text.flatMap(visitAt) else { return }
        let told = p["bringsAlong"], number = told["thingNumber"].int ?? 0
        if visits[at].things.contains(where: { $0.number == number }) { return }
        var id = p["ourThing"].int ?? nobody
        if thing(id) == nil {
            let one = Stranger(serial(), "ThingAbroad")
            one.kept["ThingKind"] = .record(["thingKind": told["broughtKind"]])
            one.know(rules, looks: told)
            add(one); id = one.id
        }
        visits[at].things.append(.init(number: number, told: told, takenFor: id))
        visits[at].things.sort { $0.number < $1.number }
    }

    /// Something happened. Here it is only taken down, each number once, with how the guest looked. Resolving is to play it.
    func visitEvent(_ p: JSON, _ second: Int) {
        guard let at = p["visitKey"].text.flatMap(visitAt) else { return }
        let event = p["shares"]
        if visits[at].events.contains(where: { $0["eventNumber"] == event["eventNumber"] }) { return }
        visits[at].events = JSON.inOrder(visits[at].events + [event], by: ["eventNumber"])
        let seen = p["seenLevels"].list
        if seen.isEmpty { return }
        guard let guest = stranger(visits[at].guest) else { return }
        var looks = guest.kept["LastSeen"]?["lastSeen"].record ?? [:]
        let others = (looks["seenLevels"]?.list ?? []).filter { had in !seen.contains { $0["quantity"] == had["quantity"] } }
        looks["seenLevels"] = .list(JSON.inOrder(others + seen, by: ["quantity"]))
        guest.kept["LastSeen"] = .record(["lastSeen": .record(looks), "seenSecond": .int(second)])
        guest.know(rules)
    }

    /// How it is by now between one of theirs and one of ours who ever were partners (section 9, Partners in two homes). That one has died is one thing, and
    /// what the two are to each other another.
    func bondTold(_ p: JSON, _ second: Int) {
        guard let visit = p["visitKey"].text.flatMap(visitAt).map({ visits[$0] }), let of = p["bondOf"].text, let pet = creatures.first(where: { $0.key != nil && $0.key == p["bondWith"].text }), !creatures.contains(where: { $0.key == of }) else { return }
        let theirs = getToKnow([], [of])[of]!, today = localDay(createdAt, offset, second)
        if p["hasDied"].flag ?? false, let one = stranger(theirs), one.passed == nil, !visits.contains(where: { $0.guest == theirs && $0.serial >= visit.serial }) {
            one.kept["Passing"] = .record(["heardSecond": .int(second), "localDay": .text(written(day: today))]); one.know(rules); memories += 1
        }
        let had = pet.relations.firstIndex { $0.whom == theirs }, turns = p["bondTurns"].int ?? 0
        var two = had.map { pet.relations[$0] } ?? Relation(whom: theirs, met: second, together: second, apart: second, day: today)
        let was = two.turns ?? 0
        if turns <= was { return }
        if turns % 2 == 1 && was % 2 == 0 { two.together = second; two.apart = second }
        two.comes(to: turns, second)
        // The one it has by now stays. `Home` says so to the other home.
        if turns % 2 == 1 && pet.death == nil && (hasOthers(pet, besides: theirs, second) || Look(self, [], second).related(pet.id, theirs, rules.bondsNotWithin) == true) { two.comes(to: turns + 1, second) }
        if let had { pet.relations[had] = two } else { pet.relations.insert(two, at: pet.relations.firstIndex { $0.whom > theirs } ?? pet.relations.count); memories += 1 }
    }

    func visitEnds(_ key: String, _ second: Int) { if let at = visitAt(key), visits[at].ended == nil { visits[at].ended = second } }
}

extension Relation {
    /// What is between two once a bond of theirs has come to that turn (section 9, Which turn it is). One that lasts goes on when the number is odd again, and
    /// when it is even and none lasts there is only the number.
    mutating func comes(to turns: Int, _ second: Int) {
        let lasts = (self.turns ?? 0) % 2 == 1
        if turns % 2 == 1 && !lasts { bonds = (bonds ?? []) + [Bond(start: second)] } else if turns % 2 == 0 && lasts, let last = bonds?.indices.last { bonds![last].ended = second }
        self.turns = turns
    }
}

// ---- Playing it ----

extension Resolving {
    /// Begins what comes next of all that was agreed on (section 12, When it is played). Nothing of it is asked again.
    func play() {
        while world.playing == nil, let (at, event, thing) = nextToPlay() {
            // Something that nobody here has a word for has been, and nothing comes of it.
            guard let def = event["played"].text.flatMap(rules.book.find) else { world.visits[at].played += 1; continue }
            let visit = world.visits[at], e = rules.action(def), lasted = event["lastedSeconds"].int ?? 0, outcome = Outcome(rawValue: event["outcome"].text ?? "") ?? .failed
            world.visits[at].played += 1
            let isOurs = event["doneBy"].text == visit.ourSide, roles = Roles(doer: isOurs ? visit.ourPet : visit.guest, other: isOurs ? visit.guest : visit.ourPet, thing: thing)
            // Only how our own player did. What the friend's did is for the other world.
            let did = event["howTheyDid"].list.first { $0["whichSide"].text == visit.ourSide }?["howWell"].number
            if world.creature(visit.ourPet)?.death != nil {
                world.occurrences.append(Occurrence(serial: world.serial(), event: e.def, roles: roles, place: world.place(of: visit.ourPet), start: nil, second: second, outcome: .interrupted, standings: nil))
            } else if (outcome == .completed || outcome == .interrupted) && lasted > 0 {
                interrupt(visit.ourPet)
                world.playing = Playing(activity: Activity(serial: world.serial(), action: e.def, roles: roles, start: second, end: second + lasted, howWell: did), visit: visit.key, event: event["eventNumber"].int ?? 0)
            } else { played(visit, event, Activity(serial: nobody, action: e.def, roles: roles, start: second, end: second, howWell: did), outcome, second, began: false) }
        }
    }
    /// Of the visits in the order in which they began, the next event of the first that has it here, and what it was done with.
    private func nextToPlay() -> (visit: Int, event: JSON, thing: EntityID)? {
        for at in world.visits.indices.sorted(by: { world.visits[$0].serial < world.visits[$1].serial }) {
            let visit = world.visits[at]
            guard visit.events.count > visit.played, !isAnswering(visit.ourPet), let event = visit.event(visit.played + 1) else { continue }
            guard let number = event["withThing"].int else { return (at, event, nobody) }
            if let thing = visit.things.first(where: { $0.number == number }) { return (at, event, thing.takenFor) }
        }
        return nil
    }
    /// Whether it is about to answer somebody, or at it, such as coming to a call. What there is to live through waits for that (section 12, A call gets through).
    private func isAnswering(_ pet: EntityID) -> Bool {
        guard let c = world.creature(pet), c.death == nil else { return false }
        return [c.intent?.action, c.doing?.action].contains { $0.map { $0 != none && rules.action($0).answers != none } ?? false }
    }
    /// Ends what is played on a visit when its time is over, as both agreed that it ended, or right there when our pet has died. `before` is the serial of
    /// something else that is looked at next.
    func endPlaying(before serial: EntityID = .max) {
        guard let playing = world.playing, playing.activity.serial <= serial, let visit = world.visits.first(where: { $0.key == playing.visit }), let event = visit.event(playing.event) else { return }
        let died = world.creature(visit.ourPet)?.death
        if died == nil && second < playing.activity.end { return }
        world.playing = nil
        played(visit, event, playing.activity, died != nil ? .interrupted : Outcome(rawValue: event["outcome"].text ?? "") ?? .failed, died?.second ?? second, began: true)
    }
    /// What comes of something that was done on a visit, as far as it is anything to this world.
    private func played(_ visit: Visit, _ event: JSON, _ activity: Activity, _ outcome: Outcome, _ when: Int, began: Bool) {
        let here = world.place(of: visit.ourPet)  // a guest is nowhere, so it was where ours is
        var standings: [Standing]?
        if outcome == .completed {
            if let better = event["didBetter"].text {
                let order = better == visit.ourSide ? [visit.ourPet, visit.guest] : [visit.guest, visit.ourPet]
                standings = order.enumerated().map { Standing(who: $1, rank: $0 + 1) }
            }
            leaveBehind(rules.action(activity.action), activity.roles.doer, activity, here, standings, only: [visit.ourPet, activity.roles.thing])
        }
        world.occurrences.append(Occurrence(serial: began ? activity.serial : world.serial(), event: activity.action, roles: activity.roles, place: here, start: began ? activity.start : nil, second: when, outcome: outcome, standings: standings))
    }
}

extension Surrounding {
    /// What two do on a visit gives our pet what its role gets, and a thing of ours what the Thing gets. The guest and a friend's thing get theirs at home,
    /// and nobody else here notices anything (section 12).
    func fromVisit(_ one: Activity) {
        guard let pet = world.creature(one.roles.doer) ?? world.creature(one.roles.other), pet.death == nil else { return }
        let e = rules.action(one.action), roles = one.roles.at(world.place(of: pet.at))
        for i in e.emits where rules.emissions[i].after < 0 && [.doer, .other, .thing].contains(rules.emissions[i].to) {
            let emission = rules.emissions[i]
            guard let level = look.given(emission, roles.doer, roles, one.howWell) else { continue }
            world.receivers(emission.to, roles, []) { who, seen in
                if who == pet.id || world.thing(who).map({ $0.gone == nil }) ?? false { reach(who, Exposure(signal: emission.signal, source: one.serial, level: level, emitter: e.def, dimensions: emission.dimensions, roles: seen)) }
            }
        }
    }
}

// ---- Saving ----

extension Visit {
    var saved: JSON {
        var r = more
        r["visitKey"] = .text(key); r["serial"] = .int(serial); r["ourPet"] = .int(ourPet); r["guest"] = .int(guest); r["happensIn"] = .int(happensIn); r["ourSide"] = .text(ourSide); r["eventsPlayed"] = .int(played)
        r["events"] = .list(events); r["thingsBrought"] = .list(things.map { .record(["bringsAlong": $0.told, "takenFor": .int($0.takenFor)]) })
        if let ended { r["endedSecond"] = .int(ended) }
        return .record(r)
    }
    init?(_ r: JSON, _ book: Book) {
        let r = r.held(book)
        guard let key = r["visitKey"].text, let serial = r["serial"].int, let pet = r["ourPet"].int, let guest = r["guest"].int else { return nil }
        let typed: Set = ["visitKey", "serial", "ourPet", "guest", "happensIn", "ourSide", "eventsPlayed", "events", "thingsBrought", "endedSecond"]
        self.init(key: key, serial: serial, ourPet: pet, guest: guest, happensIn: r["happensIn"].int ?? nobody, ourSide: r["ourSide"].text ?? "First", ended: r["endedSecond"].int, played: r["eventsPlayed"].int ?? 0,
                  events: JSON.inOrder(r["events"].list, by: ["eventNumber"]),
                  things: r["thingsBrought"].list.map { .init(number: $0["bringsAlong"]["thingNumber"].int ?? 0, told: $0["bringsAlong"], takenFor: $0["takenFor"].int ?? nobody) }.sorted { $0.number < $1.number },
                  more: r.record.filter { !typed.contains($0.key) })
    }
}

// ---- What is told ----

extension Payload {
    /// Whoever is told of has a key, and either two parents who have one or none.
    static func areKnown(_ lineages: JSON) throws {
        func has(_ one: JSON, _ name: String) -> Bool { !(one[name].text ?? "").isEmpty }
        for one in lineages.list {
            let parents = ["firstParentKey", "secondParentKey"].filter { !one[$0].isNull }
            guard has(one, "key"), parents.count != 1, parents.allSatisfy({ has(one, $0) }) else { throw Unreadable("somebody is told of without a key, or with one parent") }
        }
    }
    /// What is told of a visit has to be whole, and of things that are known here. What isn't is refused as it is told, and nothing has happened.
    static func isWhole(_ p: JSON, _ book: Book) throws {
        func text(_ r: JSON, _ names: String...) throws { for name in names where (r[name].text ?? "").isEmpty { throw Unreadable("a visit without \(name)") } }
        func number(_ r: JSON, _ names: String...) throws { for name in names where r[name].int == nil { throw Unreadable("a visit without \(name)") } }
        /// A friend's game can be newer than ours. What nobody here knows yet is taken down all the same, but nothing may be something else than it has to be.
        func named(_ r: JSON, _ name: String, _ className: String) throws { guard let text = r[name].text, !text.isEmpty, book.find(text).map({ book[$0]["@class"].text == className }) ?? true else { throw Unreadable("\(name) is no \(className)") } }
        func side(_ r: JSON, _ name: String) throws { guard ["First", "Second"].contains(r[name].text) else { throw Unreadable("\(name) is no side") } }
        try text(p, "visitKey")
        if !p["introduces"].isNull {
            try text(p, "ourRun"); try number(p, "ourPet", "happensIn"); try side(p, "ourSide"); try text(p["introduces"], "key"); try named(p["introduces"]["looks"], "species", "SpeciesDefinition")
            try areKnown(p["introduces"]["lineages"])
        } else if !p["bringsAlong"].isNull { try number(p["bringsAlong"], "thingNumber"); try named(p["bringsAlong"], "broughtKind", "ThingKindDefinition")
        } else if !p["shares"].isNull {
            let event = p["shares"]
            try number(event, "eventNumber", "lastedSeconds"); try named(event, "played", "ActionDefinition"); try side(event, "doneBy")
            guard event["outcome"].text.flatMap(Outcome.init) != nil, event["eventNumber"].int! > 0, 0...86_400 ~= event["lastedSeconds"].int! else { throw Unreadable("an event that can't have been") }
        } else { try text(p, "bondOf", "bondWith"); guard let turns = p["bondTurns"].int, 0...1_000_000 ~= turns else { throw Unreadable("nobody can be told that of a bond") } }
    }
}
