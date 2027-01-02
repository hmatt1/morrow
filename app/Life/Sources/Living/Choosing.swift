// simulation/choosing.py: Deciding, what a creature wants to do next (section 10).

/// Something a creature could do, by the place of the action, with whom and what, and how long it takes to get there.
struct Candidate { var action: Int, roles: Roles, seconds: Int }

/// One creature as it thinks about what to do.
final class Mind {
    let world: World, rules: Rules, look: Look, second: Int, me: Creature, row: UnsafeMutablePointer<Row>
    let species: Species, temper: Temper?, here: EntityID
    private var wants: [Double] = []
    private var pulls: (caution: Double, curiosity: Double, boredom: Double, noise: Double, custom: Double) = (0, 0, 0, 0, 0)
    private let notes: Notes
    /// How weary it is of each action.
    private var weariness: [Double] = []
    /// How curious it is about doing each action, and how much that bores it.
    private var leanings: [(curious: Double, bored: Double)] = []
    /// Somebody from elsewhere who is here on a visit, and what of theirs there is to do something with (Guesting.swift). Nobody as it decides at home.
    var guest: (who: EntityID, things: [(thing: EntityID, seconds: Int, offers: UInt64)])?

    init(_ look: Look, _ second: Int, _ me: Creature, _ notes: Notes) {
        self.notes = notes
        world = look.world; rules = look.rules; self.look = look; self.second = second; self.me = me
        row = me.row; species = rules.species(me.kind); temper = species.temper; here = world.place(of: me.at)
    }

    // ---- Whether it thinks at all ----

    func thinksNow() -> Bool {
        // Whoever is held, fed or romped with has no hands free (section 6).
        if temper == nil || look.occupied(me.id, atHome: true) != nil { return false }
        if livesThroughAVisit { return isCalled && (me.doing == nil && me.intent == nil || isAskedNow()) }
        if me.intent != nil { return isAskedNow() }  // whoever is on its way to something else hears a call, too
        let began = somethingBegan()
        return me.doing != nil ? began : began || !waits()
    }

    /// Whether what it did with a guest is played just now. Only a call gets through to it then (section 12), if nobody at home holds it.
    var livesThroughAVisit: Bool { world.playing.map { $0.activity.roles.doer == me.id || $0.activity.roles.other == me.id } ?? false }
    /// Whether the latest sign it noticed was meant for it and is one that some action answers.
    private var isCalled: Bool {
        guard let latest, latest.to == me.id else { return false }
        return rules.ofCreatures.contains { rules.actions[$0].answers == latest.action }
    }

    /// After something that Failed it waits before it tries again, and so it does when it was turned away (section 6).
    func waits() -> Bool {
        for one in world.occurrences.items.reversed() {
            if one.second <= second - rules.world.retry { return false }
            if one.roles.doer == me.id { return one.start == nil }
        }
        return false
    }

    /// Whether something has just begun that it notices and that concerns it: done to it, a sign, or a happening (section 6).
    private func somethingBegan() -> Bool {
        if let doing = me.doing, rules.action(doing.action).dulls > 0.0 { return false }
        for one in world.underWay where one.start == second && (one.place == nobody || one.place == here) && !rules.happening(one.happening).emits.isEmpty { return true }
        for c in world.caretakers {
            let at = world.place(of: c.at)
            // Somebody whom it last saw somewhere else is here.
            if at == here, let seen = me.seen.first(where: { $0.what == c.id }), !(seen.last == second && seen.place == here), me.doing?.start != second { return true }
            // Or has just come, and it hears or sees that anywhere at home; or has walked on from here.
            if c.came == second && look.canGet(from: here, to: at) || hasJustLeft(c) { return true }
        }
        // A hand has just laid something down, or taken something.
        for one in world.occurrences.items.reversed() {
            if one.second < second { break }
            let at = rules.actionAt(one.event)
            if at >= 0 && rules.actions[at].byHand != .none && (one.place == here || one.roles.other == me.id) { return true }
        }
        for (agent, one) in whatOthersDo() where one.start == second {
            if one.roles.other == me.id || world.place(of: agent) == here && rules.action(one.action).answered >= 0 { return true }  // the first also from afar
        }
        return false
    }

    /// Whether somebody has just given it a sign that was meant for it, or has walked on from here, and it notices.
    private func isAskedNow() -> Bool {
        if let doing = me.doing, rules.action(doing.action).dulls > 0.0 { return false }
        return world.caretakers.contains(where: hasJustLeft) || whatOthersDo().contains { $0.1.start == second && $0.1.roles.other == me.id && rules.action($0.1.action).answered >= 0 }
    }
    /// Whether a caretaker who was here up to now has set off for another place that a way leads to, or for another country.
    private func hasJustLeft(_ c: Caretaker) -> Bool {
        let there = world.place(of: c.at)
        guard there != nobody, there != here, let seen = me.seen.first(where: { $0.what == c.id }), seen.last == second, seen.place == here else { return false }
        return look.areApart(here, there) || look.canGet(from: here, to: there)
    }

    private func whatOthersDo() -> [(EntityID, Activity)] {
        world.living.compactMap { c in c === me ? nil : c.doing.map { (c.id, $0) } } + world.caretakers.compactMap { c in c.doing.map { (c.id, $0) } }
    }

    // ---- Signs ----

    /// The latest sign it noticed that can still be answered, and who gave it (section 8, A sign).
    func sign() -> (action: Def, by: EntityID)? { latest.map { ($0.action, $0.by) } }
    /// When it began as well, and to whom it was given.
    private lazy var latest: (start: Int, action: Def, by: EntityID, to: EntityID)? = latestSign()
    private func latestSign() -> (start: Int, action: Def, by: EntityID, to: EntityID)? {
        var found: [(start: Int, serial: EntityID, action: Def, by: EntityID, to: EntityID)] = []
        for (agent, one) in whatOthersDo() where noticed(one.action, one.start, one.roles, world.place(of: agent)) { found.append((one.start, one.serial, one.action, agent, one.roles.other)) }
        for one in world.occurrences.items.reversed() {
            if one.second < second - rules.longestSign { break }
            if let start = one.start, noticed(one.event, start, one.roles, one.place) { found.append((start, one.serial, one.event, one.roles.doer, one.roles.other)) }
        }
        return found.max { ($0.start, $0.serial) < ($1.start, $1.serial) }.map { ($0.start, $0.action, $0.by, $0.to) }
    }
    /// Who it could answer that sign to by doing something: whoever gave it, if it is the latest and was given to nobody but this one. Nobody gives the same answer twice.
    private func asked(_ e: Action) -> EntityID {
        guard let latest, latest.action == e.answers, latest.to == me.id else { return nobody }
        for one in world.occurrences.items.reversed() {
            if one.second < latest.start { break }
            if one.event == e.def && one.roles.doer == me.id, let start = one.start, start >= latest.start { return nobody }
        }
        return latest.by
    }

    private func noticed(_ action: Def, _ start: Int, _ roles: Roles, _ place: EntityID) -> Bool {
        let at = rules.actionAt(action)
        if at < 0 || rules.actions[at].answered < 0 || start < second - rules.actions[at].answered || roles.doer == me.id || (place != here && roles.other != me.id) { return false }
        if start < second {
            for one in world.occurrences.items where one.roles.doer == me.id {
                if let began = one.start, began <= start && start < one.second, rules.actionAt(one.event) >= 0, rules.action(one.event).dulls != 0.0 { return false }
            }
        }
        return !(me.doing.map { $0.start <= start && rules.action($0.action).dulls != 0.0 } ?? false)
    }

    // ---- What it could do ----

    /// Everything it could do, one after another. What somebody else is using it can't.
    func candidates(inUseToo: Bool = false, _ could: (Candidate) -> Void) {
        let share = species.travel.isEmpty ? 1.0 : look.product(species.travel, me.id), mine = me.id
        let far = look.ways(from: here).map { (place: $0.place, seconds: $0.seconds == 0 ? 0 : max(1, ceiling(Double($0.seconds) * share)), offers: rules.kind(look.kind($0.place)).offers) }
        func way(to place: EntityID) -> Int? { far.first { $0.place == place }?.seconds }
        let others = world.living.filter { $0 !== me }.map { (who: $0.id, at: world.place(of: $0.at)) } + world.caretakers.map { (who: $0.id, at: world.place(of: $0.at)) }
        world.seeWhoIsWhere()
        // Each thing with what it offers and how far away it is. What another one holds it leaves alone.
        let free = world.place(here)!.things.filter { inUseToo || $0.at.holder == mine || ($0.at.holder == nobody && !look.isTaken($0.id, except: mine)) }.map { (thing: $0.id, seconds: 0, offers: rules.kind($0.kind).offers) }
        // A thing that it remembers somewhere else. Whether that is still there it can't know.
        let elsewhere = me.sightings.filter { $0.place != here }.compactMap { one in way(to: one.place).map { (thing: one.what, seconds: $0, offers: rules.kind(look.kind(one.what)).offers) } }
        let offeredHere = rules.kind(look.kind(here)).offers
        for a in rules.ofCreatures {
            let e = rules.actions.base + a
            if !e.pointee.during.holds(me.phase) || (!e.pointee.takesPlace && e.pointee.placeNeeds & ~offeredHere != 0) { continue }
            let tests = e.pointee.onlyWhen, needs = e.pointee.needs
            func offer(_ roles: Roles, _ seconds: Int) {
                if tests.isEmpty || look.passes(tests, mine, roles.place != nobody ? roles : roles.at(here)) { could(Candidate(action: a, roles: roles, seconds: seconds)) }
            }
            func withPlace(_ roles: Roles, _ seconds: Int) {
                if !e.pointee.takesPlace { offer(roles, seconds); return }
                if e.pointee.leavesOpen != nil { for p in world.passages where p.one == here || p.other == here { offer(roles.at(p.one == here ? p.other : p.one), 0) }; return }
                let asked = e.pointee.placeNeeds
                // Going somewhere is going somewhere else, unless it is for what the place offers or for what it hopes for there.
                for to in far where asked & ~to.offers == 0 && (asked != 0 || e.pointee.hopesForPlace || to.place != here) { offer(roles.at(to.place), to.seconds) }
            }
            func withTool(_ roles: Roles, _ seconds: Int) {
                if !e.pointee.takesTool { withPlace(roles, seconds); return }
                for one in free where e.pointee.toolNeeds & ~one.offers == 0 && one.thing != roles.thing { var more = roles; more.tool = one.thing; withPlace(more, seconds) }
            }
            func withThing(_ roles: Roles, _ seconds: Int) {
                if !e.pointee.takesThing { withTool(roles, seconds); return }
                var more = roles
                for one in free where needs & ~one.offers == 0 { more.thing = one.thing; withTool(more, 0) }
                if !e.pointee.takesOther && !e.pointee.takesTool { for one in elsewhere where needs & ~one.offers == 0 { more.thing = one.thing; withTool(more, one.seconds) } }
            }
            if !e.pointee.takesOther { withThing(Roles(doer: mine), 0); continue }
            let who = e.pointee.answers == none ? nobody : asked(e.pointee)
            if e.pointee.answers != none && who == nobody { continue }
            for one in others where who == nobody || one.who == who {
                if e.pointee.leavesHome {
                    if look.areApart(here, one.at), canBeOther(e.pointee, one.who) { withThing(Roles(doer: mine, other: one.who), rules.world.travel) }
                    continue
                }
                if e.pointee.fromAfar { if way(to: one.at) != nil, canBeOther(e.pointee, one.who) { withThing(Roles(doer: mine, other: one.who), 0) }; continue }
                if one.at != here && !e.pointee.goesToOther { continue }
                if let seconds = way(to: one.at), canBeOther(e.pointee, one.who) { withThing(Roles(doer: mine, other: one.who), seconds) }
            }
            // With a guest it does only what names one, and that involves the two alone, and at most a thing that one of them has (section 8).
            if let guest, e.pointee.otherIs.contains(.guest), !e.pointee.takesTool, !e.pointee.takesPlace, e.pointee.bond != .begins || (look.hasRoomForAPartner(me) && !look.areKin(mine, guest.who, e.pointee.notWithin)) {
                var with = Roles(doer: mine, other: guest.who)
                if !e.pointee.takesThing { offer(with, 0) } else { for one in free + guest.things where needs & ~one.offers == 0 { with.thing = one.thing; offer(with, 0) } }
            }
        }
    }

    private func canBeOther(_ e: Action, _ who: EntityID) -> Bool {
        guard let other = world.creature(who) else { return e.otherIs.contains(.caretaker) }
        if !look.isKindOfOther(e, who) || (e.occupiesOther && look.occupied(who) != nil) { return false }
        // Whether the other one is ill with something this makes worse it only finds out as it tries.
        return e.bond != .begins || (look.hasRoomForAPartner(me) && look.hasRoomForAPartner(other) && !look.areKin(me.id, who, e.notWithin))
    }

    // ---- How much it is drawn to it ----

    /// The five parts of its temper, and by dimension how strongly each drive that seeks it pulls. Several that seek the same are added up.
    func feel() {
        guard let temper else { return }
        notes.clear()
        func pull(_ p: Pull) -> Double { p.weight * look.product(p.factors, me.id) }
        pulls = (pull(temper.caution), pull(temper.curiosity), pull(temper.boredom), pull(temper.noise), pull(temper.custom))
        wants = [Double](repeating: 0.0, count: rules.dimensions.count)
        for drive in rules.drives where drive.during.holds(me.phase) { wants[drive.seeks] += look.product(drive.factors, me.id) }
        weariness = [Double](repeating: .nan, count: rules.actions.count); leanings = weariness.map { _ in (.nan, .nan) }
    }

    /// The place of a cue among those it has thought of. The first time it looks up what it expects of it in each dimension.
    private func known(_ cue: Cue) -> Int {
        let had = notes.find(cue)
        if had >= 0 { return had }
        var worst = 0.0
        for d in rules.dimensions.indices {
            let (alone, certain) = look.sure(row, d, cue), level = look.withKind(row, d, cue, alone, certain)
            notes.expected.append(level)
            worst = max(worst, -level)
        }
        return notes.add(cue, worst)
    }
    // In both the place comes first and the list after it: looking up a new cue can move the lists to a bigger room.
    /// The worst that it expects of something in any dimension.
    private func worst(of cue: Cue) -> Double { let at = known(cue); return notes.worst[at] }
    private func expects(_ dimension: Int, _ cue: Cue) -> Double { let at = known(cue); return notes.expected[at * rules.dimensions.count + dimension] }

    /// How weary it is of something by now. What ended at this very boundary counts already, though Learning only writes it down at the end of the
    /// step (section 6).
    private func weary(of e: UnsafeMutablePointer<Action>) -> Double {
        if !weariness[e.pointee.at].isNaN { return weariness[e.pointee.at] }
        var level = 0.0
        if let at = me.weary.isEmpty ? nil : rules.events.firstIndex(of: e.pointee.def), !me.weary[at].isNaN {
            level = me.weary[at]
            if level != 0.0 { level *= exp2(Double(me.wearySince[at] - second) / (temper!.halfLifeHours * Double(hour))) }
        }
        for one in world.occurrences.items.reversed() {
            if one.second < second { break }
            if one.event == e.pointee.def && one.roles.doer == me.id && one.start != nil { level += (1.0 - level) * temper!.step }
        }
        weariness[e.pointee.at] = level
        return level
    }

    /// What it would do its next thing after, if that is something customs grow from and it has begun nothing since (section 10).
    func firstAfter() -> Def {
        let since = second - temper!.customWithin
        var began = me.doing?.start ?? since, last = (second: -1, serial: 0, event: none)
        for one in world.occurrences.items.reversed() {
            if one.second < since { break }
            guard let start = one.start, one.roles.doer == me.id || one.roles.other == me.id, rules.actionAt(one.event) >= 0 else { continue }
            if one.roles.doer == me.id { began = max(began, start) }
            if rules.breedsCustoms(one.event) && (one.second, one.serial) > (last.second, last.serial) { last = (one.second, one.serial, one.event) }
        }
        for one in world.underWay where (one.place == nobody || one.place == here) && rules.breedsCustoms(one.happening) && (one.start, one.serial) > (last.second, last.serial) { last = (one.start, one.serial, one.happening) }
        return last.event != none && last.second >= max(since, began) ? last.event : none
    }

    /// How much it is drawn to do something, leaving chance aside. `feel` comes first.
    func inclination(_ action: Int, _ roles: Roles, _ sign: (action: Def, by: EntityID)? = nil, firstAfter: Def = none) -> Double {
        let e = rules.actions.base + action, seen = roles.place != nobody ? roles : roles.at(here)
        var total = 0.0
        for i in e.pointee.appeal { let pull = rules.pulls[i]; total += pull.weight * look.product(pull.factors, me.id, seen) }
        var hoped: Dimensions = 0
        for i in e.pointee.hopes {
            let hope = rules.hopes[i], wanted = wants[hope.seeks]
            hoped |= 1 << UInt64(hope.seeks)
            if wanted != 0.0 { total += wanted * together(e.pointee.def, hope.seeks, hope.from, roles, sign, itself: true) }
        }
        if sign != nil {
            // To a sign everything it can do could be the answer.
            for d in rules.dimensions.indices where rules.dimensions[d].creditsAnswer && wants[d] != 0.0 {
                if hoped & 1 << UInt64(d) == 0 { total += wants[d] * together(e.pointee.def, d, RoleList([]), roles, sign, itself: false) }
                total += wants[d] * min(0.0, look.expectsOfAnswer(row, d, e.pointee.def, sign!.action, sign!.by))  // what nobody was glad of
            }
        }
        var worst = -Double.infinity
        for role in e.pointee.involves where roles[role] != nobody { worst = max(worst, self.worst(of: roles[role])) }
        // And whoever has just laid that down.
        for id in [roles.thing, roles.tool] where id != nobody {
            guard let thing = world.thing(id) else { continue }
            for one in thing.exposures { let at = rules.actionAt(one.emitter); if at >= 0 && rules.actions[at].byHand != .none { worst = max(worst, self.worst(of: one.roles.doer)) } }
        }
        if worst > -.infinity { total -= pulls.caution * worst }
        let (curious, bored) = leaning(to: e, sign)
        total += pulls.curiosity * curious
        total -= pulls.boredom * bored
        if firstAfter != none, let custom = me.customs.first(where: { $0.after == firstAfter && $0.action == e.pointee.def }) { total += pulls.custom * custom.level }
        if e.pointee.effort != 0.0 { total -= e.pointee.effort * look.product(e.pointee.effortScaled, me.id, seen) }
        return total
    }

    /// It is curious about doing what it has hardly ever done, and to a sign about answers it hasn't tried. What it is done with makes no difference
    /// here: for that there is finding out about things, which goes by how new they are. And what somebody has just asked for and is glad of doesn't
    /// bore it. For one sign both are the same whatever an action is done with.
    private func leaning(to e: UnsafeMutablePointer<Action>, _ sign: (action: Def, by: EntityID)?) -> (curious: Double, bored: Double) {
        let at = e.pointee.at
        if !leanings[at].curious.isNaN { return leanings[at] }
        var curious = 1.0 - look.knows(row, cue(e.pointee.def), temper!), bored = weary(of: e)
        if let sign {
            for d in rules.dimensions.indices where rules.dimensions[d].creditsAnswer {
                curious = max(curious, 1.0 - look.sureOfAnswer(row, d, cue(e.pointee.def), sign.action, sign.by).certain)
                bored *= 1.0 - max(0.0, look.expectsOfAnswer(row, d, e.pointee.def, sign.action, sign.by))
            }
        }
        leanings[at] = (curious, bored)
        return leanings[at]
    }

    /// What it hopes for from all of these together: two comforts beat one, and never add up past the whole need.
    private func together(_ action: Def, _ dimension: Int, _ from: RoleList, _ roles: Roles, _ sign: (action: Def, by: EntityID)?, itself: Bool) -> Double {
        var rest = 1.0
        for role in from where roles[role] != nobody { rest *= 1.0 - max(0.0, expects(dimension, roles[role])) }
        if itself { rest *= 1.0 - max(0.0, expects(dimension, cue(action))) }
        if let sign, rules.dimensions[dimension].creditsAnswer { rest *= 1.0 - max(0.0, look.expectsOfAnswer(row, dimension, action, sign.action, sign.by)) }
        return 1.0 - rest
    }

    /// The intent it comes to, or nothing when there is nothing it could do, or it would rather go on.
    ///
    /// Luck is drawn twice: for each action among all it could be done with, and then among the actions, each with the best of these. So ten things to
    /// sniff at make sniffing no likelier than one does.
    func choose() -> Intent? {
        let sign = sign(), first = sign == nil ? firstAfter() : none
        feel()
        let draw = world.draw
        draw.cut(to: 0)
        draw.add(world.seed); draw.add(System.Does.deciding.rawValue); draw.add(second); draw.add(me.id); draw.add("chooses")
        let start = draw.length
        func luck(_ could: Candidate, withWhat: Bool) -> Double {
            if pulls.noise == 0.0 { return 0.0 }
            draw.cut(to: start)
            draw.add(rules.book.names[rules.actions[could.action].def])
            if withWhat { draw.add(could.roles.other); draw.add(could.roles.thing); draw.add(could.roles.tool); draw.add(could.roles.place) }
            return gumbel(draw.number())
        }
        func isBefore(_ a: Roles, _ b: Roles) -> Bool { (a.other, a.thing, a.tool, a.place) < (b.other, b.thing, b.tool, b.place) }
        var best = -Double.infinity, one: Candidate?
        /// Of the action that is just being gone through the best so far: they come one action after another, by their names.
        var own: (score: Double, drawn: Double, could: Candidate)?
        func close() {
            guard let mine = own else { return }
            let score = mine.drawn + pulls.noise * luck(mine.could, withWhat: false)
            // Of equals it is the one whose name comes last.
            if one == nil || score >= best { best = score; one = mine.could }
            own = nil
        }
        candidates { could in
            if let mine = own, mine.could.action != could.action { close() }
            let drawn = inclination(could.action, could.roles, sign, firstAfter: first), score = drawn + pulls.noise * luck(could, withWhat: true)
            if own == nil || score > own!.score || (score == own!.score && isBefore(own!.could.roles, could.roles)) { own = (score, drawn, could) }
        }
        close()
        guard let one else { return nil }
        let action = rules.actions[one.action].def
        func isThat(_ now: Def, _ roles: Roles) -> Bool { now == action && [RoleList.Place.other, .thing, .tool, .place].allSatisfy { one.roles[$0] == nobody || one.roles[$0] == roles[$0] } }
        if let doing = me.doing, isThat(doing.action, doing.roles) { return nil }
        if let wanted = me.intent, isThat(wanted.action, wanted.roles) { return nil }
        return Intent(action: action, roles: one.roles, settles: second + rules.world.settles + one.seconds, sign: sign?.action ?? none, signer: sign?.by ?? nobody, firstAfter: first)
    }
}

/// What has been looked up already while somebody thinks. Of each cue the worst that is expected of it, and then by
/// dimension what is expected. The next one to think uses the same room.
final class Notes {
    private var cues = Table()
    var worst = Heap<Double>(64), expected = Heap<Double>(512)
    func clear() { cues.clear(); worst.clear(); expected.clear() }
    func find(_ cue: Cue) -> Int { cues[UInt64(cue)] }
    func add(_ cue: Cue, _ level: Double) -> Int { cues[UInt64(cue)] = worst.count; worst.append(level); return worst.count - 1 }
    deinit { cues.free(); worst.free(); expected.free() }
}

extension Stepper {
    /// Everything a creature could do right now, and how much it is drawn to it, leaving chance aside: for whoever wants to know why it does
    /// something. Nothing in the world changes by asking.
    public func choices(of who: Int) -> [(action: String, other: Int, thing: Int, tool: Int, place: Int, inclination: Double)] {
        guard let now = world.now, let c = world.creature(who), c.death == nil, rules.species(c.kind).temper != nil else { return [] }
        let mind = Mind(Look(world, [], now), now, c, Notes()), sign = mind.sign(), first = sign == nil ? mind.firstAfter() : none
        mind.feel()
        var found: [(action: String, other: Int, thing: Int, tool: Int, place: Int, inclination: Double)] = []
        mind.candidates { could in
            let r = could.roles
            found.append((rules.book.names[rules.actions[could.action].def], r.other, r.thing, r.tool, r.place, mind.inclination(could.action, r, sign, firstAfter: first)))
        }
        return found.sorted { $0.inclination > $1.inclination }
    }

    func deciding(_ look: Look, _ second: Int) {
        for c in handed {
            let mind = Mind(look, second, c, notes)
            guard mind.thinksNow(), let intent = mind.choose() else { continue }
            // It would rather do something else than answer, and that has to wait.
            if mind.livesThroughAVisit && rules.action(intent.action).answers == none { continue }
            c.intent = intent
        }
    }
}
