// simulation/acting.py: Resolving ends what is over, takes out what is gone, and lets begin what somebody wants (section 8).

extension Look {
    /// How long an action takes this doer, at least and at most. With a guest nothing takes long (section 12).
    func lasts(_ e: Action, _ doer: EntityID, _ roles: Roles) -> (least: Int, most: Int) {
        var (least, most) = (e.shortest, e.longest)
        if !e.durationScaled.isEmpty {
            let share = product(e.durationScaled, doer, roles)
            (least, most) = (max(1, ceiling(Double(least) * share)), max(1, ceiling(Double(most) * share)))
        }
        if world.isOutsider(roles.doer) || world.isOutsider(roles.other) { most = min(most, rules.world.longestOnVisit) }
        return (min(least, most), most)
    }

    /// Whether somebody is one of those an action can be done to or with.
    func isKindOfOther(_ e: Action, _ other: EntityID) -> Bool {
        if let c = world.creature(other) { return e.otherIs.contains(phase(c) == .egg ? .egg : .hatched) }
        return world.isCaretaker(other) && e.otherIs.contains(.caretaker)
    }
    func affords(_ id: EntityID, _ wanted: UInt64) -> Bool { wanted == 0 || wanted & ~rules.kind(kind(id)).offers == 0 }

    /// Whether somebody else is using a thing so that nobody can besides: an exclusive activity names it.
    func isTaken(_ thing: EntityID, except me: EntityID) -> Bool {
        func uses(_ one: Activity?) -> Bool { guard let one, one.roles.thing == thing || one.roles.tool == thing else { return false }; return rules.action(one.action).exclusive }
        for c in world.living where c.id != me && uses(c.doing) { return true }
        for c in world.caretakers where c.id != me && (uses(c.doing) || isInHand(thing, of: c.id)) { return true }
        return false
    }
    /// Whether a caretaker has picked it up. Nobody else can use it then (section 8, In somebody's hand).
    private func isInHand(_ thing: EntityID, of who: EntityID) -> Bool { thing != nobody && world.thing(thing)?.at.holder == who }
    func uses(_ agent: EntityID, _ thing: EntityID) -> Bool {
        if world.isCaretaker(agent) && isInHand(thing, of: agent) { return true }
        guard let one = world.creature(agent)?.doing ?? world.caretaker(agent)?.doing, thing != nobody, one.roles.thing == thing || one.roles.tool == thing else { return false }
        return rules.action(one.action).exclusive
    }

    /// What somebody is doing with a creature that takes all of it: being held, fed or romped with. atHome: only what somebody who lives here does with it.
    func occupied(_ who: EntityID, atHome: Bool = false) -> Activity? {
        // What it does on a visit takes all of it as well, whatever that is and whoever began it.
        if !atHome, let playing = world.playing?.activity, playing.roles.doer == who || playing.roles.other == who { return playing }
        func takes(_ one: Activity) -> Bool { world.isWith(one.roles, who) && rules.action(one.action).occupiesOther }
        for c in world.caretakers {
            if let one = c.doing, takes(one) { return one }
            for one in c.emergencies where takes(one) { return one }
        }
        for c in world.living { if let one = c.doing, takes(one) { return one } }
        return nil
    }

    /// Whether an action would make something worse that can kill, and that the player has seen (section 13).
    func isWithheld(_ e: Action, _ other: EntityID) -> Bool {
        world.creature(other)?.ailments.contains { $0.saw != nil && $0.ended == nil && rules.illness($0.illness).withheld.contains(e.def) } ?? false
    }

    /// Whether nobody can do something because of somebody it would make worse: its Other, or whoever is near.
    func worsens(_ e: Action, _ doer: EntityID, _ other: EntityID, _ here: EntityID) -> Bool {
        if !rules.withheld.contains(e.def) { return false }
        for c in world.living where c.id == other || (c.id != doer && here != nobody && world.place(of: c.at) == here) { if isWithheld(e, c.id) { return true } }
        return false
    }

    /// Whether two are kin, or whether that isn't known, which counts like it.
    func areKin(_ one: EntityID, _ other: EntityID, _ within: Int) -> Bool { related(one, other, within) ?? true }

    /// Whether two share a key or a genetic origin that few generations back, or nothing when that isn't known (section 12, Kinship). Whose parents the last
    /// of them are makes no difference any more, and whoever is disputed has none that are known.
    func related(_ one: EntityID, _ other: EntityID, _ within: Int) -> Bool? {
        func line(_ who: EntityID) -> (found: Set<String>, isKnown: Bool) {
            var found: Set<String> = [], isKnown = true, generation = [who]
            for back in 0...within {
                var older: [EntityID] = []
                for each in generation {
                    guard let (key, origin, descent, disputed) = world.lineage(each) else { isKnown = false; continue }
                    found.insert(key); if let origin { found.insert(origin) }
                    if origin == nil || disputed || (descent.isNull && back != within) { isKnown = false }
                    if !disputed { for name in ["firstParent", "secondParent"] { if let parent = descent[name].int { older.append(parent) } } }
                }
                generation = older
            }
            return (found, isKnown)
        }
        let mine = line(one), theirs = line(other)
        return !mine.found.isDisjoint(with: theirs.found) ? true : mine.isKnown && theirs.isKnown ? false : nil
    }

    func hasRoomForAPartner(_ c: Creature) -> Bool { c.relations.filter { bond($0) != nil }.count < rules.world.partners }
}

extension Look {
    /// Whether two places are there, and in two homes.
    func areApart(_ one: EntityID, _ other: EntityID) -> Bool { one != nobody && other != nobody && world.place(one)?.home != world.place(other)?.home }
    func canGet(from here: EntityID, to there: EntityID) -> Bool { there != nobody && ways(from: here).contains { $0.place == there } }
    /// Whether a home's policy passes, with everybody where they are just now.
    func letsIn(_ home: EntityID) -> Bool {
        guard let home = world.find(home) as? Home else { return true }
        return passes(rules.policy(home.policy != none ? home.policy : rules.home(home.kind).policy), home.id)
    }

    /// Whether a kind of way is there just now, such as a bar of sand that the sea covers. Else it counts as shut (section 5). It goes by the clock at
    /// this second, and not by what has reached anybody.
    func isThere(_ way: Def) -> Bool {
        guard let at = rules.tides.firstIndex(of: way) else { return true }
        if world.tides.second != second || world.tides.offset != world.offset {
            let count = rules.signals.count, were = Array(UnsafeBufferPointer(start: world.cycles, count: count)), listened = listens
            world.cycles.update(repeating: 0.0, count: count)
            for c in rules.cycles { world.cycles[c.signal] = world.strength(of: c, at: second) }
            listens = true
            let there = rules.tides.map { passes(rules.passage($0).onlyWhen, nobody) }
            listens = listened
            world.cycles.update(from: were, count: count)
            if there != world.tides.there { world.waysFrom = [:] }
            world.tides = (second, world.offset, there)
        }
        return world.tides.there[at]
    }

    /// Every place of the same home that can be got to, and the seconds that takes before anybody's own way of going counts.
    func ways(from here: EntityID) -> [(place: EntityID, seconds: Int)] {
        if let tide = rules.tides.first { _ = isThere(tide) }
        if let kept = world.waysFrom[here] { return kept }
        let home = world.place(here)?.home, mine = world.places.filter { $0.home == home }.map(\.id)
        var passages = world.passages.filter { mine.contains($0.one) }
        var far: [EntityID: Int] = [here: 0]
        if passages.isEmpty { for p in mine where p != here { far[p] = rules.world.travel } }
        passages.removeAll { !($0.openness > 0.0 && isThere($0.kind)) }
        var nearer = !passages.isEmpty
        while nearer {
            nearer = false
            for p in passages {
                for (a, b) in [(p.one, p.other), (p.other, p.one)] {
                    if let start = far[a], start + rules.passage(p.kind).seconds < far[b] ?? .max { far[b] = start + rules.passage(p.kind).seconds; nearer = true }
                }
            }
        }
        let found = far.sorted { $0.key < $1.key }.map { (place: $0.key, seconds: $0.value) }
        world.waysFrom[here] = found
        return found
    }
}

extension World {
    func lineage(_ id: EntityID) -> (key: String, origin: String?, descent: JSON, disputed: Bool)? {
        if let c = creature(id) { return (c.key ?? "", c.origin, c.descent, c.disputed ?? false) }
        guard let s = find(id) else { return nil }
        let told = s.kept["Lineage"] ?? .null  // of whoever is only named nothing may be known but the key
        return (s.kept["Identity"]?["key"].text ?? "", told["geneticOrigin"].text, told["descent"], told["disputed"].flag ?? false)
    }
}

struct Resolving {
    let world: World, rules: Rules, look: Look, second: Int

    func run() {
        endWhatIsOver()
        takeOutWhatIsGone()
        play()
        settle()
        takeOutWhatIsGone()  // and what was used up as something began
        endWhatWasWorn()
    }

    /// What a hand did with a thing is over at once, and leaves something behind (section 8, By hand).
    func byHand(_ e: Action, _ roles: Roles, _ here: EntityID) {
        leaveBehind(e, roles.doer, Activity(serial: nobody, action: e.def, roles: roles, start: second, end: second), here, nil)
        world.occurrences.append(Occurrence(serial: world.serial(), event: e.def, roles: roles, place: here, start: second, second: second, outcome: .completed, standings: nil))
    }

    /// What somebody was wrapped in does nothing for them any more once they don't have it, whoever took it off (section 8, Worn).
    private func endWhatWasWorn() {
        func isOff(_ one: AfterEffect) -> Bool {
            guard rules.action(one.action).moves == .thingToOther, world.creature(one.roles.other) != nil, let thing = world.thing(one.roles.thing), one.receiver == one.roles.other || one.receiver == thing.id else { return false }
            return thing.at.holder != one.roles.other
        }
        if world.afterEffects.contains(where: isOff) { world.afterEffects.removeAll(where: isOff) }
    }

    // ---- Ending ----

    /// Everything anybody is doing: who, what, and whether it is an emergency, in the order it began.
    private func underWay() -> [(agent: EntityID, activity: Activity, emergency: Bool)] {
        var found: [(agent: EntityID, activity: Activity, emergency: Bool)] = []
        for c in world.creatures { if let one = c.doing { found.append((c.id, one, false)) } }
        for c in world.caretakers { if let one = c.doing { found.append((c.id, one, false)) }; for one in c.emergencies { found.append((c.id, one, true)) } }
        if found.count > 1 { found.sort { $0.activity.serial < $1.activity.serial } }
        return found
    }

    private func endWhatIsOver() {
        let all = underWay()
        var any = false
        for (agent, activity, emergency) in all {
            endPlaying(before: activity.serial)
            if let (outcome, when) = verdict(agent, activity, emergency) { end(agent, activity, emergency, outcome, when) }
            any = any || emergency
        }
        endPlaying()
        if any { for (_, activity, emergency) in underWay() where emergency && activity.start == second { interrupt(activity.roles.other) } }
        if world.afterEffects.contains(where: { $0.end <= second }) { world.afterEffects.removeAll { $0.end <= second } }
        world.occurrences.drop(Double(second) - rules.world.occurrencesKept * 3600) { Double($0.second) }
    }

    /// How and when something has ended, or nothing while it goes on.
    private func verdict(_ agent: EntityID, _ activity: Activity, _ emergency: Bool) -> (Outcome, Int)? {
        let e = rules.action(activity.action), roles = activity.roles, other = roles.other, creature = world.creature(agent)
        if let died = creature?.death { return (.interrupted, died.second) }
        if let died = world.creature(other)?.death { return (.interrupted, died.second) }
        if other != nobody && !look.isKindOfOther(e, other) { return (.interrupted, second) }
        if let creature, !e.during.holds(creature.phase) { return (.interrupted, second) }
        for (role, id) in [(Receiver.thing, roles.thing), (.tool, roles.tool)] {
            guard let thing = world.thing(id), thing.gone != nil else { continue }
            // It used the thing up if it gives that something, and the thing is past what its kind is gone at.
            let goneWhen = rules.kind(thing.kind).goneWhen
            let used = e.emits.contains { rules.emissions[$0].to == role } && !goneWhen.isEmpty && look.passes(goneWhen, id, Roles(thing: id))
            return (used ? .completed : .interrupted, second)
        }
        if second >= activity.end { return (.completed, second) }
        let here = place(of: agent, roles)
        // Somebody has picked that up.
        for id in [roles.thing, roles.tool] where id != nobody { if let holder = world.thing(id)?.at.holder, holder != agent, world.isCaretaker(holder) { return (.interrupted, second) } }
        if !emergency && (world.place(of: agent) == nobody || [e.fromAfar ? nobody : other, roles.thing, roles.tool].contains { $0 != nobody && world.place(of: $0) != here }) {
            // A caretaker who has gone, or gone to somebody else, has let go: that is as if they had stopped.
            return (world.isCaretaker(agent) && second - activity.start >= look.lasts(e, agent, roles).least ? .completed : .interrupted, second)
        }
        if look.worsens(e, agent, other, here) { return (.interrupted, second) }
        if !e.endsWhen.isEmpty && second - activity.start >= look.lasts(e, agent, roles).least {
            if look.passes(e.endsWhen, agent, roles.place != nobody ? roles : roles.at(here)) { return (.completed, second) }
        }
        return nil
    }

    /// Where something is done: where its doer is or, when that is a caretaker who has gone, where it was done to somebody.
    private func place(of agent: EntityID, _ roles: Roles) -> EntityID {
        for here in [world.place(of: agent), world.place(of: roles.other), world.place(of: roles.thing)] where here != nobody { return here }
        return roles.place
    }

    private func end(_ agent: EntityID, _ activity: Activity, _ emergency: Bool, _ outcome: Outcome, _ when: Int) {
        let e = rules.action(activity.action), roles = activity.roles, here = place(of: agent, roles)
        if emergency { world.caretaker(agent)!.emergencies.removeAll { $0.serial == activity.serial } } else if let c = world.creature(agent) { c.doing = nil } else { world.caretaker(agent)!.doing = nil }
        var standings: [Standing]?
        if outcome == .completed {
            standings = e.contest.map { compare($0, agent, activity) }
            leaveBehind(e, agent, activity, here, standings)
            if e.moves != .nothing && !e.movesAtStart { move(e, agent, roles) }
            make(e, agent, roles, atStart: false)
            if let open = e.leavesOpen { leaveOpen(here, roles.place, open) }
        }
        world.occurrences.append(Occurrence(serial: activity.serial, event: e.def, roles: roles, place: here, start: activity.start, second: when, outcome: outcome, standings: standings))
    }

    /// Whoever wants something else stops what they are doing. It is Completed if it has lasted long enough.
    private func stop(_ agent: EntityID) {
        guard let activity = world.creature(agent)?.doing ?? world.caretaker(agent)?.doing else { return }
        let longEnough = second - activity.start >= look.lasts(rules.action(activity.action), agent, activity.roles).least
        end(agent, activity, false, longEnough ? .completed : .interrupted, second)
    }

    /// Ends what somebody is doing or about to do, and what another creature is doing with it.
    func interrupt(_ who: EntityID) {
        guard let c = world.creature(who) else { return }
        c.intent = nil
        for (agent, activity, emergency) in underWay() {
            if agent == who || (activity.roles.other == who && rules.action(activity.action).occupiesOther && world.creature(agent) != nil) { end(agent, activity, emergency, .interrupted, second) }
        }
    }

    /// Something that never started.
    private func note(_ e: Action, _ roles: Roles, _ outcome: Outcome) {
        world.occurrences.append(Occurrence(serial: world.serial(), event: e.def, roles: roles, place: world.place(of: roles.doer), start: nil, second: second, outcome: outcome, standings: nil))
    }

    /// What goes on after something was Completed, with its receiver, its level and its participants fixed now.
    /// After a visit that is `only` for our own.
    func leaveBehind(_ e: Action, _ agent: EntityID, _ activity: Activity, _ here: EntityID, _ standings: [Standing]?, only: [EntityID]? = nil) {
        let roles = activity.roles.place != nobody ? activity.roles : activity.roles.at(here)
        for i in e.emits where rules.emissions[i].after >= 0 {
            let emission = rules.emissions[i], after = emission.after
            guard let level = look.given(emission, agent, roles, activity.howWell) else { continue }
            var reached: [(who: EntityID, seen: Roles)] = []
            func leave(_ who: EntityID, _ seen: Roles) {
                guard let one = world.receptive(who), !(one.sort == .thing && world.thing(who)!.gone != nil) else { return }
                world.afterEffects.append(AfterEffect(serial: world.serial(), signal: emission.signal, level: level, receiver: who, action: e.def, roles: seen, end: second + after, dimensions: emission.dimensions))
            }
            if emission.to == .best || emission.to == .rest {
                for one in standings ?? [] where (one.rank == 1) == (emission.to == .best) {
                    var seen = roles
                    if world.rivals(roles).contains(one.who) { seen.other = one.who }
                    reached.append((one.who, seen))
                }
            } else { world.receivers(emission.to, roles, world.living.filter { world.place(of: $0.at) == here }) { reached.append(($0, $1)) } }
            // By the ids of whom it gets to, and of two alike the first stays first.
            for (_, one) in reached.enumerated().sorted(by: { ($0.element.who, $0.offset) < ($1.element.who, $1.offset) }) where only?.contains(one.who) ?? true { leave(one.who, one.seen) }
        }
    }

    /// Who did how well in a contest (section 8, Who does better).
    private func compare(_ contest: Action.Contest, _ agent: EntityID, _ activity: Activity) -> [Standing] {
        let roles = activity.roles
        var did: [(Double, Double, EntityID)] = []
        for who in Set([agent, roles.other] + world.rivals(roles)).sorted() where world.creature(who) != nil {
            let played = who == roles.other && world.isCaretaker(agent) ? activity.howWell : nil
            let chance = world.chance(.resolving, second, who, "does better", .number(activity.serial)), well = look.product(contest.scaled, who, roles, played)
            did.append(((1.0 - contest.luck) * well + contest.luck * chance, world.chance(.resolving, second, who, "equals", .number(activity.serial)), who))
        }
        return did.sorted { $0 > $1 }.enumerated().map { Standing(who: $1.2, rank: $0 + 1) }
    }

    // ---- What is gone ----

    private func takeOutWhatIsGone() {
        for c in world.creatures where c.death != nil { emptyOut(c.id) }
        for id in world.left.sorted() {
            guard let thing = world.thing(id), thing.at != .nowhere else { continue }
            emptyOut(id)
            thing.row.pointee.strip()
            world.put(id, .nowhere)
        }
    }

    /// Whoever and whatever is in something, or held by somebody, gets out into the place that is in.
    private func emptyOut(_ id: EntityID) {
        let here = world.place(of: id)
        func isIn(_ at: Where) -> Bool { at.thing == id || at.holder == id }
        for c in world.living where isIn(c.at) { world.put(c.id, .inPlace(here)) }
        for c in world.caretakers where isIn(c.at) { world.put(c.id, .inPlace(here)) }
        for t in world.there where isIn(t.at) { world.put(t.id, .inPlace(here)) }
    }

    // ---- Beginning ----

    /// Settles every intent that is due. Of several who want one thing, whoever already uses it comes first, and then by a draw.
    private func settle() {
        var due: [(uses: Bool, chance: Double, agent: EntityID, intent: Intent)] = []
        for c in world.creatures {
            guard let intent = c.intent, intent.settles <= second else { continue }
            c.intent = nil
            if c.death == nil { due.append((look.uses(c.id, intent.roles.thing) || look.uses(c.id, intent.roles.tool), 0.0, c.id, intent)) }
        }
        for c in world.caretakers {
            guard let intent = c.intent, intent.settles <= second else { continue }
            c.intent = nil
            due.append((look.uses(c.id, intent.roles.thing) || look.uses(c.id, intent.roles.tool), 0.0, c.id, intent))
        }
        if due.count > 1 {
            for i in due.indices { due[i].chance = world.chance(.resolving, second, due[i].agent, "comes first") }
            due.sort { ($0.uses ? 0 : 1, $0.chance, $0.agent) < ($1.uses ? 0 : 1, $1.chance, $1.agent) }
        }
        for (_, _, agent, intent) in due {
            if intent.stopsFirst || intent.action == none { stop(agent) }  // whatever becomes of what they want next
            guard intent.action != none else { continue }
            let e = rules.action(intent.action)
            if !goesThere(agent, intent.roles) { note(e, intent.roles, .failed) } else if let obstacle = obstacle(agent, e, intent.roles) { note(e, intent.roles, obstacle) } else { begin(agent, e, intent) }
        }
    }

    /// A creature that wants something elsewhere has been on its way there, and arrives now (section 8, Going somewhere).
    private func goesThere(_ agent: EntityID, _ roles: Roles) -> Bool {
        let thing = roles.thing, here = world.place(of: agent)
        guard let c = world.creature(agent), thing != nobody, world.place(of: thing) != here else { return true }
        func forget() -> Bool { c.sightings.removeAll { $0.what == thing }; return false }  // it isn't where it was thought to be
        guard let seen = c.sightings.first(where: { $0.what == thing }), seen.place != here else { return forget() }
        if !look.ways(from: here).contains(where: { $0.place == seen.place }) { return false }  // the way was shut meanwhile
        stop(agent)
        leaves(agent, Roles(), false)
        world.put(agent, .inPlace(seen.place))
        return world.place(of: thing) == seen.place || forget()
    }

    /// Why something can't start (Failed), or won't be let (Declined).
    private func obstacle(_ agent: EntityID, _ e: Action, _ roles: Roles) -> Outcome? {
        let here = world.place(of: agent), creature = world.creature(agent)
        if let creature, !e.during.holds(creature.phase) { return .failed }
        if e.involves.contains(where: { roles[$0] == nobody }) { return .failed }
        let other = roles.other, place = roles.place
        func canGetTo(_ there: EntityID) -> Bool { look.ways(from: here).contains { $0.place == there } }
        if other != nobody {
            let lives = world.isCaretaker(other) || world.creature(other).map { $0.death == nil } ?? false
            if other == agent || !lives || !look.isKindOfOther(e, other) { return .failed }
            let there = world.place(of: other)
            if e.leavesHome {
                if !look.areApart(here, there) || !wouldBeLetIn(agent, there) { return .failed }
            } else if there != here && !((creature != nil && e.goesToOther || e.fromAfar) && canGetTo(there)) { return .failed }
        }
        for (one, wanted) in [(roles.thing, e.needs), (roles.tool, e.toolNeeds)] where one != nobody {
            guard let thing = world.thing(one), thing.gone == nil, world.place(of: one) == here, look.affords(one, wanted), !look.isTaken(one, except: agent) else { return .failed }
        }
        if roles.thing != nobody && roles.thing == roles.tool { return .failed }
        if e.leavesOpen != nil {
            if !world.passages.contains(where: { $0.one == min(here, place) && $0.other == max(here, place) }) { return .failed }
        } else if place != nobody && place != here && creature != nil && !canGetTo(place) { return .failed }
        let at = place != nobody ? place : here
        if !look.affords(at, e.placeNeeds) || !look.passes(e.onlyWhen, agent, roles.at(at)) { return .failed }
        if look.worsens(e, agent, other, other != nobody ? world.place(of: other) : at) { return .failed }
        guard let whom = world.creature(other) else { return nil }
        // Only a player can take somebody out of another's arms (section 6).
        if creature != nil && e.occupiesOther && look.occupied(other) != nil { return .failed }
        if e.bond == .begins, let creature, !(look.hasRoomForAPartner(creature) && look.hasRoomForAPartner(whom)) || look.areKin(agent, other, e.notWithin) { return .failed }
        if !e.declinedWhen.isEmpty && look.passes(e.declinedWhen, other, roles.at(at)) { return .declined }
        if e.contest != nil && creature == nil && rivals(agent, e, roles).isEmpty { return .failed }
        return nil
    }

    /// Whether the home of a place would have somebody there, as if they were there already.
    private func wouldBeLetIn(_ who: EntityID, _ place: EntityID) -> Bool {
        let before = world.whereabouts(who)
        world.put(who, .inPlace(place))
        defer { world.put(who, before) }
        return look.letsIn(world.place(place)!.home)
    }

    /// Whoever joins a contest as it starts.
    private func rivals(_ agent: EntityID, _ e: Action, _ roles: Roles) -> [EntityID] {
        let here = world.place(of: agent), most = e.contest!.mostRivals
        var able: [EntityID] = []
        for c in world.living where c.id != agent && c.id != roles.other && world.place(of: c.at) == here && c.hatched != nil {
            if let doing = c.doing, rules.action(doing.action).dulls > 0.0 { continue }
            var seen = roles
            seen.other = c.id
            if !e.declinedWhen.isEmpty && look.passes(e.declinedWhen, c.id, seen) { continue }
            if let held = look.occupied(c.id), rules.action(held.action).emergency || held.serial == world.playing?.activity.serial { continue }
            able.append(c.id)
        }
        if able.count > most { able = Array(able.map { (world.chance(.resolving, second, $0, "joins", .number(agent)), $0) }.sorted { $0.0 < $1.0 }.prefix(most).map(\.1)) }
        return able.sorted()
    }

    private func begin(_ agent: EntityID, _ e: Action, _ intent: Intent) {
        stop(agent)
        var roles = intent.roles
        if e.contest != nil { roles.rivals = world.contest(rivals(agent, e, roles)) }
        if e.occupiesOther { for who in [roles.other] + world.rivals(roles) { interrupt(who) } }
        leaves(agent, roles, e.staysInside)
        if e.moves != .nothing && e.movesAtStart { move(e, agent, roles) }
        let (shortest, longest) = look.lasts(e, agent, roles), creature = world.creature(agent)
        // What ends when there is a reason to goes on until then.
        let takes = creature != nil && e.endsWhen.isEmpty ? between(world.chance(.resolving, second, agent, "lasts", .word(rules.book.names[e.def])), shortest, longest) : longest
        let activity = Activity(serial: world.serial(), action: e.def, roles: roles, start: second, end: second + takes, sign: intent.sign, signer: intent.signer, howWell: intent.howWell, firstAfter: intent.firstAfter)
        if let creature { creature.doing = activity } else { world.caretaker(agent)!.doing = activity }
        make(e, agent, roles, atStart: true)
    }

    /// Puts down what it holds and gets out of what it is in, unless it needs that now or stays as it is.
    private func leaves(_ agent: EntityID, _ roles: Roles, _ staysInside: Bool) {
        let here = world.place(of: agent)
        for t in world.there where !staysInside && t.at.holder == agent && t.id != roles.thing && t.id != roles.tool { world.put(t.id, .inPlace(here)) }
        let inside = world.whereabouts(agent).thing
        if inside != nobody && !staysInside && inside != roles.thing && inside != roles.tool { world.put(agent, .inPlace(here)) }
    }

    private func move(_ e: Action, _ agent: EntityID, _ roles: Roles) {
        let here = world.place(of: agent)
        func into(_ whom: EntityID) -> Where { world.creature(whom) != nil ? .heldBy(whom) : .inPlace(world.place(of: whom)) }
        func put(_ at: Where) { if world.thing(roles.thing)?.gone == nil { world.put(roles.thing, at) } }
        switch e.moves {
        case .nothing: break
        case .doerIntoThing:
            if world.whereabouts(roles.thing).holder == agent { world.put(roles.thing, .inPlace(here)) }
            world.put(agent, .inside(roles.thing))
        case .doerToPlace: world.put(agent, .inPlace(roles.place))
        case .doerToOther: world.put(agent, .inPlace(world.place(of: roles.other)))
        case .thingToDoer: put(into(roles.doer))
        case .thingToOther: put(into(roles.other))
        case .thingIntoTool: put(.inside(roles.tool))
        case .thingToPlace: put(.inPlace(roles.place != nobody ? roles.place : here))
        }
    }

    private func make(_ e: Action, _ agent: EntityID, _ roles: Roles, atStart: Bool) {
        for i in e.makes where rules.makings[i].atStart == atStart {
            let making = rules.makings[i]
            world.make(making, making.toDoer && world.creature(agent) != nil ? .heldBy(agent) : .inPlace(world.place(of: agent)))
            for role in making.usesUp { if let thing = world.thing(roles[role]) { world.setAside(thing, second) } }
        }
    }

    private func leaveOpen(_ here: EntityID, _ there: EntityID, _ openness: Double) {
        if let at = world.passages.firstIndex(where: { $0.one == min(here, there) && $0.other == max(here, there) }) { world.passages[at].openness = openness }
    }
}
