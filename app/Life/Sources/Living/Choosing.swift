// simulation/choosing.py: Deciding, what a creature wants to do next (section 10).

/// Something a creature could do, by the place of the action, with whom and what, and how long it takes to get there.
struct Candidate { var action: Int, roles: Roles, seconds: Int }

/// One creature as it thinks about what to do.
final class Mind {
    let world: World, rules: Rules, look: Look, second: Int, me: Creature, row: UnsafeMutablePointer<Row>
    let species: Species, temper: Temper?, here: EntityID
    private var wants: [Double] = []
    private var pulls: (caution: Double, curiosity: Double, boredom: Double, noise: Double) = (0, 0, 0, 0)
    private let notes: Notes
    /// How weary it is of each action.
    private var weariness: [Double] = []

    init(_ look: Look, _ second: Int, _ me: Creature, _ notes: Notes) {
        self.notes = notes
        world = look.world; rules = look.rules; self.look = look; self.second = second; self.me = me
        row = me.row; species = rules.species(me.kind); temper = species.temper; here = world.place(of: me.at)
    }

    // ---- Whether it thinks at all ----

    func thinksNow() -> Bool {
        // Whoever is held, fed or romped with has no hands free. FINDINGS:held
        if temper == nil || me.intent != nil || look.occupied(me.id) != nil { return false }
        let began = somethingBegan()
        return me.doing != nil ? began : began || !waits()
    }

    /// After something that Failed it waits before it tries again, and so it does when it was turned away. FINDINGS:retry
    private func waits() -> Bool {
        for one in world.occurrences.items.reversed() {
            if one.second <= second - rules.world.retry { return false }
            if one.roles.doer == me.id { return one.start == nil }
        }
        return false
    }

    /// Whether something has just begun that it notices and that concerns it: done to it, a sign, or a happening. FINDINGS:noticing-begin
    private func somethingBegan() -> Bool {
        if let doing = me.doing, rules.action(doing.action).dulls > 0.0 { return false }
        for one in world.underWay where one.start == second && (one.place == nobody || one.place == here) && !rules.happening(one.happening).emits.isEmpty { return true }
        for (agent, one) in whatOthersDo() where one.start == second && world.place(of: agent) == here {
            if one.roles.other == me.id || rules.action(one.action).answered >= 0 { return true }
        }
        return false
    }

    private func whatOthersDo() -> [(EntityID, Activity)] {
        world.living.compactMap { c in c === me ? nil : c.doing.map { (c.id, $0) } } + world.caretakers.compactMap { c in c.doing.map { (c.id, $0) } }
    }

    // ---- Signs ----

    /// The latest sign it noticed that can still be answered, and who gave it (section 8, A sign).
    func sign() -> (action: Def, by: EntityID)? {
        var found: [(Int, EntityID, Def, EntityID)] = []
        for (agent, one) in whatOthersDo() where noticed(one.action, one.start, one.roles, world.place(of: agent)) { found.append((one.start, one.serial, one.action, agent)) }
        for one in world.occurrences.items.reversed() {
            if one.second < second - rules.longestSign { break }
            if let start = one.start, noticed(one.event, start, one.roles, one.place) { found.append((start, one.serial, one.event, one.roles.doer)) }
        }
        return found.max { $0 < $1 }.map { ($0.2, $0.3) }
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
        let far = world.ways(from: here).map { (place: $0.place, seconds: $0.seconds == 0 ? 0 : max(1, ceiling(Double($0.seconds) * share)), offers: rules.kind(look.kind($0.place)).offers) }
        func way(to place: EntityID) -> Int? { far.first { $0.place == place }?.seconds }
        let others = world.living.filter { $0 !== me }.map { (who: $0.id, at: world.place(of: $0.at)) } + world.caretakers.map { (who: $0.id, at: world.place(of: $0.at)) }
        world.seeWhoIsWhere()
        // Each thing with what it offers and how far away it is.
        let free = world.place(here)!.things.filter { inUseToo || $0.at.holder == mine || !look.isTaken($0.id, except: mine) }.map { (thing: $0.id, seconds: 0, offers: rules.kind($0.kind).offers) }
        // A thing that it remembers somewhere else. Whether that is still there it can't know.
        let elsewhere = me.sightings.filter { $0.place != here }.compactMap { one in way(to: one.place).map { (thing: one.thing, seconds: $0, offers: rules.kind(look.kind(one.thing)).offers) } }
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
                // Going somewhere is going somewhere else, unless it is for what the place offers. FINDINGS:own-place
                for to in far where asked & ~to.offers == 0 && (asked != 0 || to.place != here) { offer(roles.at(to.place), to.seconds) }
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
            for one in others where one.at == here || e.pointee.goesToOther {
                if let seconds = way(to: one.at), canBeOther(e.pointee, one.who) { withThing(Roles(doer: mine, other: one.who), seconds) }
            }
        }
    }

    private func canBeOther(_ e: Action, _ who: EntityID) -> Bool {
        guard world.creature(who) != nil else { return e.otherIs.contains(.caretaker) }
        if !look.isKindOfOther(e, who) || (e.occupiesOther && look.occupied(who) != nil) { return false }
        // Whether the other one has room for a partner, or is ill with something this makes worse, it only finds out as it tries.
        return e.bond != .begins || (look.hasRoomForAPartner(me) && !look.areKin(me.id, who, e.notWithin))
    }

    // ---- How much it is drawn to it ----

    /// The four parts of its temper, and by dimension how strongly each drive that seeks it pulls. Several that seek the same are added up.
    func feel() {
        guard let temper else { return }
        notes.clear()
        func pull(_ p: Pull) -> Double { p.weight * look.product(p.factors, me.id) }
        pulls = (pull(temper.caution), pull(temper.curiosity), pull(temper.boredom), pull(temper.noise))
        wants = [Double](repeating: 0.0, count: rules.dimensions.count)
        for drive in rules.drives where drive.during.holds(me.phase) { wants[drive.seeks] += look.product(drive.factors, me.id) }
        weariness = [Double](repeating: .nan, count: rules.actions.count)
    }

    /// The place of a cue among those it has thought of. The first time it looks up what it expects of it in each dimension.
    private func known(_ cue: Cue) -> Int {
        let had = notes.find(cue)
        if had >= 0 { return had }
        var worst = 0.0, best = 0.0
        for d in rules.dimensions.indices {
            let (alone, certain) = look.sure(row, d, cue), level = look.withKind(row, d, cue, alone, certain)
            notes.expected.append(level)
            worst = max(worst, -level); best = max(best, certain)
        }
        return notes.add(cue, worst, best)
    }
    // In both the place comes first and the list after it: looking up a new cue can move the lists to a bigger room.
    private func sure(_ cue: Cue) -> (worst: Double, best: Double) { let at = known(cue); return notes.sureOf[at] }
    private func expects(_ dimension: Int, _ cue: Cue) -> Double { let at = known(cue); return notes.expected[at * rules.dimensions.count + dimension] }

    /// How weary it is of something by now. What ended at this very boundary counts already, though Learning only writes it down at the end of the
    /// step. FINDINGS:weariness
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

    /// How much it is drawn to do something, leaving chance aside. `feel` comes first.
    func inclination(_ action: Int, _ roles: Roles, _ sign: (action: Def, by: EntityID)? = nil) -> Double {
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
            for d in rules.dimensions.indices where rules.dimensions[d].creditsAnswer && hoped & 1 << UInt64(d) == 0 && wants[d] != 0.0 { total += wants[d] * together(e.pointee.def, d, RoleList([]), roles, sign, itself: false) }
        }
        var worst = -Double.infinity, best = -Double.infinity
        for role in e.pointee.involves where roles[role] != nobody { worst = max(worst, sure(roles[role]).worst) }
        if worst > -.infinity { total -= pulls.caution * worst }
        // It is curious about whoever and whatever takes part that it could get to know, or else about doing it. FINDINGS:curiosity
        for role in e.pointee.knowable where roles[role] != nobody { best = max(best, sure(roles[role]).best) }
        if best == -.infinity { best = sure(cue(e.pointee.def)).best }
        total += pulls.curiosity * (1.0 - best)
        total -= pulls.boredom * weary(of: e)
        if e.pointee.effort != 0.0 { total -= e.pointee.effort * look.product(e.pointee.effortScaled, me.id, seen) }
        return total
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
    func choose() -> Intent? {
        let sign = sign()
        feel()
        let draw = world.draw
        draw.cut(to: 0)
        draw.add(world.seed); draw.add(System.Does.deciding.rawValue); draw.add(second); draw.add(me.id); draw.add("chooses")
        let start = draw.length
        var best = -Double.infinity, one: Candidate?
        func isBefore(_ a: Candidate, _ b: Candidate) -> Bool { (a.action, a.roles.other, a.roles.thing, a.roles.tool, a.roles.place) < (b.action, b.roles.other, b.roles.thing, b.roles.tool, b.roles.place) }
        candidates { could in
            var luck = 0.0
            if pulls.noise != 0.0 {
                draw.cut(to: start)
                draw.add(rules.book.names[rules.actions[could.action].def]); draw.add(could.roles.other); draw.add(could.roles.thing); draw.add(could.roles.tool); draw.add(could.roles.place)
                luck = gumbel(draw.number())
            }
            let score = inclination(could.action, could.roles, sign) + pulls.noise * luck
            // Of equals it is the one whose name, and then whose participants, come last.
            if one == nil || score > best || (score == best && isBefore(one!, could)) { best = score; one = could }
        }
        guard let one else { return nil }
        let action = rules.actions[one.action].def
        if let doing = me.doing, doing.action == action, [RoleList.Place.other, .thing, .tool, .place].allSatisfy({ one.roles[$0] == nobody || one.roles[$0] == doing.roles[$0] }) { return nil }
        return Intent(action: action, roles: one.roles, settles: second + rules.world.settles + one.seconds, sign: sign?.action ?? none, signer: sign?.by ?? nobody)
    }
}

/// What has been looked up already while somebody thinks. Of each cue the worst that is expected of it and how well it is known, and then by
/// dimension what is expected. The next one to think uses the same room.
final class Notes {
    private var cues = Table()
    var sureOf = Heap<(worst: Double, best: Double)>(64), expected = Heap<Double>(512)
    func clear() { cues.clear(); sureOf.clear(); expected.clear() }
    func find(_ cue: Cue) -> Int { cues[UInt64(cue)] }
    func add(_ cue: Cue, _ worst: Double, _ best: Double) -> Int { cues[UInt64(cue)] = sureOf.count; sureOf.append((worst, best)); return sureOf.count - 1 }
    deinit { cues.free(); sureOf.free(); expected.free() }
}

extension Stepper {
    /// Everything a creature could do right now, and how much it is drawn to it, leaving chance aside: for whoever wants to know why it does
    /// something. Nothing in the world changes by asking.
    public func choices(of who: Int) -> [(action: String, other: Int, thing: Int, tool: Int, place: Int, inclination: Double)] {
        guard let now = world.now, let c = world.creature(who), c.death == nil, rules.species(c.kind).temper != nil else { return [] }
        let mind = Mind(Look(world, [], now), now, c, Notes()), sign = mind.sign()
        mind.feel()
        var found: [(action: String, other: Int, thing: Int, tool: Int, place: Int, inclination: Double)] = []
        mind.candidates { could in
            let r = could.roles
            found.append((rules.book.names[rules.actions[could.action].def], r.other, r.thing, r.tool, r.place, mind.inclination(could.action, r, sign)))
        }
        return found.sorted { $0.inclination > $1.inclination }
    }

    func deciding(_ look: Look, _ second: Int) {
        for c in handed {
            if c.intent != nil { continue }
            let mind = Mind(look, second, c, notes)
            if mind.thinksNow(), let intent = mind.choose() { c.intent = intent }
        }
    }
}
