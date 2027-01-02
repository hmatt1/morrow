// What our pet would do with a guest (section 12, A visit). "While it lasts, our pet decides as always, and may want something with the guest. That isn't settled here. The app asks the
// other phone." So this only looks: it asks the very rules by which a creature decides, and by which it lets others do something with it, and nothing in the world changes by that.
//
// What can't be asked here is asked over there: whether the guest would. What is done on a visit is seen as it is done, and lived here a little later. So whether our pet is free goes by what
// somebody here does with it, and not by what it still has to live through.

extension Household {
    /// How our pet thinks of its guest right now, by the guest's key. Nothing as long as no visit of theirs has begun in this life.
    ///
    /// - `wants`: what it would like to do with them, and `with` which kind of thing. Nothing: something else draws it more, it sleeps, somebody here holds it, it was turned away just now, it has
    ///   made up its mind already, such as to come to whoever calls, or the two have only just done something and rest (section 12, Short, and with rests).
    /// - `could`: what it could do with them, if whoever plays wants it to, as long as it is awake. That counts what they have in their hand, or nobody could throw a ball to the two. `joins`:
    ///   what it lets them do with it.
    /// - `lasts`: for how many seconds it does each of that if it is its own idea, and `longest` if it is the guest's. Then it goes by them.
    /// - `well`: how well it does in a contest, luck aside, if that was its own idea, and `wellAsOther` if it was the guest's.
    /// - `wouldHaveYoung`: whether all holds that the way of having young asks of it and of what it thinks of them, and the two have done something for it on this very visit: else a nest would be
    ///   there as the guest comes in. Whether the two are relatives their homes look at.
    public func mind(of id: Int, with key: String) -> JSON? {
        guard let c = world.creature(id), c.death == nil, c.hatched != nil, rules.species(c.kind).temper != nil,
              let visit = world.visits.filter({ $0.ourPet == id && $0.ended == nil && world.stranger($0.guest)?.kept["Identity"]?["key"].text == key }).max(by: { $0.serial < $1.serial }) else { return nil }
        // By the clock, and not by the last boundary: else its luck would be the same for a whole minute.
        let second = max(world.now ?? 0, now - world.createdAt), look = Look(world, [], second), names = rules.book.names, here = world.place(of: c.at), guest = visit.guest
        let mine = Roles(doer: id, other: guest, place: here), theirs = Roles(doer: guest, other: id, place: here)
        let mind = Mind(look, second, c, Notes())
        var brought: [(thing: EntityID, seconds: Int, offers: UInt64)] = []
        for one in visit.things { if let kind = world.stranger(one.takenFor)?.kind, kind != none { brought.append((thing: one.takenFor, seconds: 0, offers: rules.kind(kind).offers)) } }
        let inHand = inHand.map { (thing: $0.id, seconds: 0, offers: rules.kind($0.kind).offers) }
        let isHeld = look.occupied(id, atHome: true) != nil, sleeps = c.doing.map { rules.action($0.action).dulls > 0.0 } ?? false
        // Whoever is on its way decides nothing else until it is there (section 6), and whoever answers somebody is with them for so long.
        let isOnItsWay = c.intent != nil || (c.doing.map { rules.action($0.action).answers != none } ?? false)
        // By when the two did that, and not by when it is lived here.
        let began = visit.more["startSecond"]?.int ?? 0, rests = visit.events.contains { one in
            let lasted = one["lastedSeconds"].int ?? 0
            return lasted > 0 && second < began + (one["secondsIn"].int ?? 0) + lasted + rules.world.restsOnVisit
        }

        var could: Set<Def> = []
        mind.guest = (who: guest, things: brought + inHand)
        if !isHeld && !sleeps { mind.candidates { one in if one.roles.other == guest, !look.worsens(rules.actions[one.action], id, guest, here) { could.insert(rules.actions[one.action].def) } } }
        mind.guest = (who: guest, things: brought)
        let chosen = isHeld || sleeps || isOnItsWay || rests || mind.waits() ? nil : mind.choose(), want = chosen.flatMap { $0.roles.other == guest && could.contains($0.action) ? $0 : nil }

        var joins: [JSON] = [], lasts: [String: JSON] = [:], longest: [String: JSON] = [:], well: [String: JSON] = [:], wellAsOther: [String: JSON] = [:]
        for e in rules.actions.all where e.byCreature && e.otherIs.contains(.guest) {
            let name = names[e.def], (least, most) = look.lasts(e, id, mine)
            lasts[name] = .int(e.endsWhen.isEmpty ? between(world.chance(.resolving, second, id, "lasts", .word(name)), least, most) : most); longest[name] = .int(min(e.longest, rules.world.longestOnVisit))
            if let contest = e.contest { well[name] = .number(clamp(look.product(contest.scaled, id, mine))); wellAsOther[name] = .number(clamp(look.product(contest.scaled, id, theirs))) }
            // As when somebody here wants to begin that with it (section 8).
            if e.occupiesOther && isHeld || look.worsens(e, guest, id, here) || !e.declinedWhen.isEmpty && look.passes(e.declinedWhen, id, theirs) { continue }
            if e.bond == .begins && !(look.hasRoomForAPartner(c) && !look.areKin(id, guest, e.notWithin)) { continue }
            joins.append(.text(name))
        }
        let young = rules.pairings.first.map { way in
            let played = visit.events.contains { $0["outcome"].text == Outcome.completed.rawValue && $0["played"].text.flatMap(rules.book.find).map(way.play.contains) ?? false }
            return played && look.passes(way.liking, id, mine) && look.passes(way.also, id, mine)
        } ?? false
        var wants = JSON.null, with = JSON.null
        if let want { wants = .text(names[want.action]); if want.roles.thing != nobody { with = .text(names[look.kind(want.roles.thing)]) } }
        return .record([
            "wants": wants, "with": with,
            "could": .list(could.sorted().map { JSON.text(names[$0]) }), "joins": .list(joins), "lasts": .record(lasts), "longest": .record(longest), "well": .record(well), "wellAsOther": .record(wellAsOther), "wouldHaveYoung": .flag(young),
        ])
    }
}

extension World {
    /// Every two who ever were partners, of whom at least one lives here, with what `Home` keeps of that: how often they became partners or ceased to be, when they were last together, and since
    /// when they are without each other. Seconds are those since 1970.
    func partnersEver() -> [JSON] {
        creatures.flatMap { c in
            c.relations.compactMap { two -> JSON? in
                guard let turns = two.turns, turns > 0, let one = c.key, let other = lineage(two.whom)?.key, !other.isEmpty else { return nil }
                return .record(["one": .text(one), "other": .text(other), "turns": .int(turns), "together": .int(two.together + createdAt), "apart": .int(two.apart + createdAt)])
            }
        }
    }
}
