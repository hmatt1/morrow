// What whoever plays can do right now, and what came of what they did. Nothing in a life goes by any of this: it only asks the rules beforehand what
// Resolving will ask them, and reads afterwards what Learning has written down.
//
// A reason is always a name of the ontology, whichever says it best: the state, the expectation or the circumstance that an action is declined for, the
// illness that forbids it, the stage it is in, the kind of thing that is missing. Names of components stand for what has no definition: `Creature`
// when nobody is there, `Death`, `Whereabouts` when a thing isn't where it would have to be, `Presence` when whoever plays went away, and `Ailments` for
// help that only somebody ill has a use for.

extension Shown {
    /// Something one can do with somebody now.
    public struct Offered: Sendable, Equatable {
        public var act: String
        /// The kind of thing it is done with, and the one that life would take. Without that one there would be a new one.
        public var thing: String?; public var which: Int?
        /// How it would end at once, `Declined` or `Failed`. Nothing if it would begin.
        public var end: String?
        /// Why it comes to nothing. With an `end`, for that. Without one it would be done, and there is no use in it: a sign that somebody asleep doesn't
        /// see, or a blanket for whoever has it already.
        public var why: [String] = []
        /// What the one it is done with does now, and would be taken out of.
        public var stops: String?
        /// What would change about it, as far as there is room for that.
        public var brings: [Change] = []
        /// The illnesses it has that this helps against.
        public var relieves: [String] = []
        /// It only says something. What comes of it is for somebody else to do.
        public var isSign = false
    }
    /// Something that was laid on somebody by an act, and until when it does them that good. It is on them until then, also if their hands are free.
    public struct Wrapped: Sendable, Equatable { public var thing: Int, act: String, until: Int }
    /// Something that changes or has changed about somebody, and which way. isGood: whether that is the better way, if anything says so. isSeen: whether the
    /// ontology lets anybody see that state.
    public struct Change: Sendable, Equatable { public var state: String, by: Double; public var isGood: Bool?; public var isSeen: Bool }
    /// Something it expects more or less of since. about: `You`, or the kind of a thing, or an action. after: the sign that it was an answer to.
    public struct Learned: Sendable, Equatable { public var about: String, dimension: String, by: Double; public var after: String? }

    /// Somebody did something by themselves, and when they began.
    public struct Did: Sendable, Equatable { public var who: Int, act: String, at: Int }

    /// What became of one wish: from the second in which it took effect, and for a while after it was over.
    public struct Answered: Sendable, Equatable {
        public var id: String, kind: String, act: String?, other: Int?, thing: Int?, at: Int
        /// The activity it became, and until when that would go on.
        public var activity: Int?; public var ends: Int?
        /// How it ended, and when. Nothing while it goes on.
        public var end: String?; public var over: Int?
        public var why: [String] = []; public var stops: String?
        /// What it did to the one it was done with, and what that one has learned. Until when it goes on doing them good by itself.
        public var came: [Change] = [], learned: [Learned] = []; public var until: Int?
        /// What somebody has done with a thing since, by themselves, after it was laid down or given to them.
        public var did: [Did] = []
        /// What was expected as it began.
        var before: [String: Double] = [:]
    }
}

extension Look {
    /// By name what makes these tests pass, or, with `not`, what keeps them from passing.
    func reasons(_ list: TestList, _ who: EntityID, _ roles: Roles, not: Bool = false) -> [String] {
        func name(_ q: Quantity) -> String? {
            switch q.sort { case .state: rules.book.names[rules.states[q.at].def]; case .signal: rules.book.names[rules.signals[q.at]]; case .trait: rules.book.names[rules.traits[q.at].def]; case .reading: rules.book.names[rules.readings[q.at].def]; case .gene: rules.book.names[rules.genes[q.at].def]; default: nil }
        }
        var found: [String] = []
        for i in list where passes(i..<i + 1, who, roles) != not {
            let t = rules.tests[i]
            switch t.kind {
            case .quantity: found += [name(t.quantity)].compactMap { $0 }
            case .expects: found.append(rules.book.names[rules.dimensions[t.dimension].def])
            case .circumstance: found.append(rules.book.names[t.def])
            case .stage: found.append(rules.book.names[t.def])
            case .lastDays: found.append("LastDays")
            case .anyOf: found += reasons(t.list, who, roles, not: not)
            case .noneOf: found += reasons(t.list, who, roles, not: !not)
            }
        }
        return found
    }
}

extension Rules {
    /// Which way is the better one for a state: what somebody learns to seek says so, or else what an illness sets in by. Nothing if nobody says.
    func betterWay(_ state: Int) -> Double? {
        if let d = dimensions.all.first(where: { $0.state == state && !$0.creditsAnswer }) ?? dimensions.all.first(where: { $0.state == state }) { return d.good }
        for illness in illnesses {
            for i in illness.sets where tests[i].kind == .quantity && tests[i].quantity.sort == .state && tests[i].quantity.at == state { return tests[i].low > -.infinity ? -1.0 : 1.0 }
        }
        return nil
    }
}

extension Household {
    /// From how much on a change is told: less can't be seen on anybody. And how much of an expectation counts as having learned something.
    private static let plain = 0.03, learnt = 0.01

    private func name(_ d: Def) -> String { rules.book.names[d] }

    // ---- Beforehand ----

    /// Everything one could do with somebody right now, each with every kind of thing that is good for it.
    func offers(_ c: Creature, _ look: Look) -> [Shown.Offered] {
        guard let you = world.caretakers.first, c.death == nil else { return [] }
        var found: [Shown.Offered] = []
        // What only creatures make can be used where it is, and nobody can bring one.
        let theirs = Set(rules.actions.all.filter(\.byCreature).flatMap { $0.makes.map { rules.makings[$0].kind } })
        let here = world.place(of: c.at), own = (world.find(world.place(here)?.home ?? nobody) as? Home).map { rules.home($0.kind).callsUp } ?? none
        for e in rules.actions.all where !e.byCreature {
            if e.involves.isEmpty { if e.def == own { found.append(offer(e, you.id, c, nil, nil, calledUpIn(c, e, look), look)) }; continue }
            guard e.takesOther, !e.takesPlace, e.otherIs.contains(c.phase == .egg ? .egg : .hatched) else { continue }
            let needs = e.takesThing ? e.needs : e.takesTool ? e.toolNeeds : 0
            if !e.takesThing && !e.takesTool { found.append(offer(e, you.id, c, nil, nil, here, look)); continue }
            for kind in rules.book.all("ThingKindDefinition") where needs & ~rules.kind(kind).offers == 0 {
                let one = best(nil, kind, c, needs)
                if one != nil || !theirs.contains(kind) { found.append(offer(e, you.id, c, kind, one, here, look)) }
            }
        }
        return found
    }

    private func offer(_ e: Action, _ you: EntityID, _ c: Creature, _ kind: Def?, _ thing: EntityID?, _ place: EntityID, _ look: Look) -> Shown.Offered {
        var roles = Roles(doer: you, other: e.takesOther ? c.id : nobody, place: place)
        if e.takesThing { roles.thing = thing ?? nobody } else if e.takesTool { roles.tool = thing ?? nobody }
        var o = Shown.Offered(act: name(e.def), thing: kind.map(name), which: thing, isSign: e.answered >= 0)
        (o.end, o.why) = obstacle(e, c, kind, roles, look)
        if o.end != nil { return o }
        if let doing = c.doing {
            if e.takesOther && (e.occupiesOther || e.emergency) { o.stops = name(doing.action) } else if o.isSign && rules.action(doing.action).dulls > 0.0 { o.why = [name(doing.action)] }
        }
        if e.moves == .thingToOther, let thing, world.whereabouts(thing).holder == c.id || wrappings(c).contains(where: { $0.roles.thing == thing }) { o.why = ["Whereabouts"] }
        let moved = pushes(e, c, roles, look)
        o.brings = changes(moved.indices.map { s in c.states[s].isNaN ? 0.0 : clamp(c.states[s] + moved[s]) - c.states[s] })
        o.relieves = c.ailments.filter { $0.ended == nil && rules.illness($0.illness).relief.contains(e.def) }.map { name($0.illness) }
        if o.relieves.isEmpty && e.emergency { o.why.append("Ailments") } else if o.relieves.isEmpty && o.brings.isEmpty && o.why.isEmpty && rules.illnesses.contains(where: { $0.relief.contains(e.def) }) {
            // It is help, and nothing of what it helps with is amiss: it is warm already, or there is nothing for a medicine to fight.
            o.why = moved.indices.filter { abs(moved[$0]) >= Self.plain && !c.states[$0].isNaN }.map { name(rules.states[$0].def) }
            if o.why.isEmpty { o.why = ["Ailments"] }
        }
        return o
    }

    /// Why it would come to nothing at once, by the same rules as Resolving has (section 8), as far as they can say so to a caretaker.
    private func obstacle(_ e: Action, _ c: Creature, _ kind: Def?, _ roles: Roles, _ look: Look) -> (String?, [String]) {
        let failed = Outcome.failed.rawValue
        if c.death != nil { return (failed, ["Death"]) }
        if e.takesOther && !look.isKindOfOther(e, c.id) { return (failed, [stage(c)]) }
        // Help in an emergency is never declined, and nothing stands in its way.
        if e.emergency { return (nil, []) }
        for (takes, id, needs) in [(e.takesThing, roles.thing, e.needs), (e.takesTool, roles.tool, e.toolNeeds)] where takes {
            if id != nobody && (!look.affords(id, needs) || world.thing(id)?.gone != nil) { return (failed, [name(look.kind(id))]) }
            if id != nobody && look.isTaken(id, except: roles.doer) { return (failed, ["Whereabouts"]) }
            if id == nobody && (kind == nil || needs & ~rules.kind(kind!).offers != 0) { return (failed, [kind.map(name) ?? "Thing"]) }
        }
        let missing = look.reasons(e.onlyWhen, roles.doer, roles, not: true)
        if !missing.isEmpty { return (failed, missing) }
        if look.worsens(e, roles.doer, roles.other, roles.place) {
            let who = world.living.filter { $0.id == roles.other || world.place(of: $0.at) == roles.place }
            let ill = who.flatMap { one in one.ailments.filter { $0.saw != nil && $0.ended == nil && rules.illness($0.illness).withheld.contains(e.def) }.map { name($0.illness) } }
            return (failed, ill.reduce(into: []) { if !$0.contains($1) { $0.append($1) } })
        }
        if e.contest != nil && !world.living.contains(where: { $0 !== c && $0.hatched != nil && world.place(of: $0.at) == roles.place }) { return (failed, ["Creature"]) }
        // Of a thing that isn't there yet it expects what it does of its kind.
        var why = look.passes(e.declinedWhen, c.id, roles) ? look.reasons(e.declinedWhen, c.id, roles) : []
        if let kind, roles.thing == nobody, e.takesThing { why += suspicions(e.declinedWhen, c, kind, look) }
        return why.isEmpty ? (nil, []) : (Outcome.declined.rawValue, why)
    }
    /// The same of a kind of thing of which there is none: only what goes by what somebody expects of it.
    private func suspicions(_ list: TestList, _ c: Creature, _ kind: Def, _ look: Look) -> [String] {
        func passes(_ i: Int) -> Bool {
            let t = rules.tests[i]
            switch t.kind {
            case .expects where t.about == .thing:
                let level = rules.dimensions[t.dimension].kindShare * look.sure(c.row, t.dimension, cue(kind), t.firsthand).expected
                return level >= t.low && level < t.high
            case .circumstance: return t.list.allSatisfy(passes)
            case .anyOf: return t.list.contains(where: passes)
            default: return look.passes(i..<i + 1, c.id, Roles())
            }
        }
        func about(_ i: Int) -> Bool { let t = rules.tests[i]; return t.kind == .expects ? t.about == .thing : t.list.contains(where: about) }
        func told(_ i: Int) -> [String] {
            let t = rules.tests[i]
            if t.kind == .anyOf { return t.list.flatMap(told) }
            return about(i) && passes(i) ? [t.kind == .circumstance ? name(t.def) : name(rules.dimensions[t.dimension].def)] : []
        }
        return list.allSatisfy(passes) ? list.flatMap(told) : []
    }

    /// Where a country grants what it calls up, seen from where somebody is.
    func calledUpIn(_ c: Creature, _ e: Action, _ look: Look) -> EntityID {
        let here = world.place(of: c.at), you = world.caretakers.first?.id ?? nobody
        let near = look.ways(from: here).sorted { ($0.seconds, $0.place) < ($1.seconds, $1.place) }.map(\.place)
        return ([here] + near).first { look.affords($0, e.placeNeeds) && look.passes(e.onlyWhen, you, Roles(doer: you, place: $0)) } ?? here
    }

    /// What its signals would push on somebody, for as long as it can last and after that. What is full already can't get fuller, but that isn't asked here.
    private func pushes(_ e: Action, _ c: Creature, _ roles: Roles, _ look: Look) -> [Double] {
        var moved = [Double](repeating: 0.0, count: rules.states.count)
        for i in e.emits {
            let emission = rules.emissions[i]
            guard emission.to == .other || (emission.to == .bystanders && roles.other == nobody && world.place(of: c.at) == roles.place), let level = look.given(emission, roles.doer, roles) else { continue }
            let seconds = Double(emission.after >= 0 ? emission.after : e.longest)
            for k in rules.onStates.by(emission.signal, c.phase) { moved[rules.influences[k].effect] += look.push(rules.influences[k], c.id, level, roles) * seconds }
        }
        return moved
    }
    private func changes(_ by: [Double]) -> [Shown.Change] {
        by.indices.filter { abs(by[$0]) >= Self.plain }.sorted { abs(by[$0]) != abs(by[$1]) ? abs(by[$0]) > abs(by[$1]) : $0 < $1 }.map { s in
            Shown.Change(state: name(rules.states[s].def), by: by[s], isGood: rules.betterWay(s).map { $0 * by[s] > 0.0 }, isSeen: rules.states[s].visible)
        }
    }

    // ---- Asked ----

    /// Notes that something was asked for, and how things stood just then.
    func begins(_ wish: Wish, _ other: Creature?, thing: EntityID? = nil, at second: Int) {
        var one = Shown.Answered(id: wish.id, kind: wish.kind.rawValue, act: wish.act, other: other?.id ?? wish.other, thing: thing, at: second)
        if let other, let doing = other.doing, let e = wish.act.flatMap(rules.book.find), rules.actionAt(e) >= 0, rules.action(e).occupiesOther || rules.action(e).emergency { one.stops = name(doing.action) }
        if let other { one.before = expected(other, one) }
        answers.append(one)
    }
    /// It came to nothing, or is done, in the very second it was asked for.
    func ends(_ id: String, _ outcome: Outcome, _ why: [String] = [], at second: Int) {
        guard let i = answers.lastIndex(where: { $0.id == id }) else { return }
        answers[i].end = outcome.rawValue; answers[i].over = second; answers[i].why = why; answers[i].before = [:]
    }

    /// After each boundary: what was asked for has begun or was turned away, and what went on may be over.
    func lookAfterAnswers() {
        guard let now = world.now, let you = world.caretakers.first else { return }
        for i in answers.indices where answers[i].end == nil && answers[i].kind == Wish.Kind.act.rawValue && answers[i].at <= now {
            let one = answers[i], def = one.act.flatMap(rules.book.find) ?? none, doing = ([you.doing].compactMap { $0 } + you.emergencies)
            if one.activity == nil, let mine = doing.first(where: { $0.action == def && $0.start >= one.at }) { answers[i].activity = mine.serial; answers[i].ends = mine.end }
            if let serial = answers[i].activity {
                if let mine = doing.first(where: { $0.serial == serial }) { answers[i].ends = mine.end; continue }
                let over = world.occurrences.items.last { $0.serial == serial }
                finish(i, Outcome(rawValue: over?.outcome.rawValue ?? "") ?? .interrupted, over?.second ?? now)
                continue
            }
            if let over = world.occurrences.items.last(where: { $0.event == def && $0.roles.doer == you.id && $0.second >= one.at }) {
                if over.start != nil { answers[i].activity = over.serial; finish(i, over.outcome, over.second); continue }
                answers[i].end = over.outcome.rawValue; answers[i].over = over.second; answers[i].why = whyNot(over, now); answers[i].before = [:]
            } else if you.intent?.action != def {
                // Something else was asked for in the same second, and that is done instead.
                answers[i].end = Outcome.failed.rawValue; answers[i].over = now; answers[i].why = [you.doing?.action ?? you.intent?.action ?? none].filter { $0 != none }.map(name); answers[i].before = [:]
            }
        }
    }
    private func whyNot(_ over: Occurrence, _ now: Int) -> [String] {
        guard let c = world.creature(over.roles.other) ?? world.living.first else { return ["Creature"] }
        let look = Look(world, [], now), e = rules.action(over.event)
        let (_, why) = obstacle(e, c, over.roles.thing != nobody ? look.kind(over.roles.thing) : over.roles.tool != nobody ? look.kind(over.roles.tool) : nil, over.roles.place != nobody ? over.roles : over.roles.at(over.place), look)
        return why
    }

    /// What it did, as the one it was done to has it in its own memory (section 9, Experience): what each push of it came to and nothing else.
    private func finish(_ i: Int, _ outcome: Outcome, _ second: Int) {
        let now = world.now ?? second
        answers[i].end = outcome.rawValue; answers[i].over = second; answers[i].ends = nil
        guard let c = answers[i].other.flatMap({ world.creature($0) }) else { return }
        (answers[i].came, answers[i].learned) = soFar(answers[i], c)
        answers[i].before = [:]
        let def = answers[i].act.flatMap(rules.book.find) ?? none
        answers[i].until = world.afterEffects.filter { $0.receiver == c.id && $0.action == def && $0.end > now && doesGood($0, c, now) }.map(\.end).max()
        if outcome == .interrupted { answers[i].why = c.death != nil ? ["Death"] : world.caretakers.first?.came == nil ? ["Presence"] : [] }
    }
    /// Whether what was left behind still does somebody any good. What is swallowed can make them sick for hours, and a fresh apple doesn't.
    private func doesGood(_ one: AfterEffect, _ c: Creature, _ now: Int) -> Bool {
        let look = Look(world, [], now)
        return rules.onStates.by(one.signal, c.phase).contains { (rules.betterWay(rules.influences[$0].effect) ?? 0.0) * look.push(rules.influences[$0], c.id, one.level, one.roles) > 0.0 }
    }
    private func soFar(_ one: Shown.Answered, _ c: Creature) -> (came: [Shown.Change], learned: [Shown.Learned]) {
        var by = [Double](repeating: 0.0, count: rules.states.count)
        for felt in one.activity.flatMap({ c.late[$0] })?.did ?? [] where felt.by == nobody { by[felt.state] += felt.amount }
        let after = expected(c, one)
        let learned = after.keys.sorted(by: before).compactMap { key -> Shown.Learned? in
            let more = after[key]! - (one.before[key] ?? 0.0), parts = key.split(separator: " ").map(String.init)
            // That a sign came to nothing is only time going by, whatever else was being done.
            return abs(more) < Self.learnt || (parts.count > 2 && more < 0.0) ? nil : Shown.Learned(about: parts[1], dimension: parts[0], by: more, after: parts.count > 2 ? parts[2] : nil)
        }
        return (changes(by), learned.sorted { abs($0.by) > abs($1.by) })
    }
    /// What it expects right now of whoever plays, of what was used and of the action, and of each of its answers to a sign of theirs.
    private func expected(_ c: Creature, _ one: Shown.Answered) -> [String: Double] {
        guard rules.species(c.kind).temper != nil, let you = world.caretakers.first?.id else { return [:] }
        let look = Look(world, [], world.now ?? 0)
        var about: [(String, Cue)] = [("You", you)]
        if let thing = one.thing, look.kind(thing) != none { about.append((name(look.kind(thing)), thing)) }
        if let def = one.act.flatMap(rules.book.find) { about.append((name(def), cue(def))) }
        var found: [String: Double] = [:]
        for d in rules.dimensions.indices {
            let dimension = name(rules.dimensions[d].def)
            for (what, cue) in about { let level = look.expects(c.row, d, cue); if level != 0.0 { found["\(dimension) \(what)"] = level } }
        }
        for known in c.row.pointee.known.all.items where known.sign != none && known.signer == you && !isSomebody(known.cue) {
            let action = known.cue - firstOfDefinitions
            found["\(name(rules.dimensions[known.dimension].def)) \(name(action)) \(name(known.sign))"] = look.expectsOfAnswer(c.row, known.dimension, action, known.sign, you)
        }
        return found
    }

    /// As they are to be seen: what still goes on has done something already.
    func answered() -> [Shown.Answered] {
        let zero = world.createdAt
        return answers.map { one in
            var a = one
            if a.end == nil, a.activity != nil, let c = a.other.flatMap({ world.creature($0) }) { (a.came, a.learned) = soFar(a, c) }
            a.did = did(with: one)
            a.before = [:]; a.at += zero; a.ends = a.ends.map { $0 + zero }; a.over = a.over.map { $0 + zero }; a.until = a.until.map { $0 + zero }
            return a
        }
    }

    // ---- Moving something by hand ----

    /// What was laid on somebody and still does to them what it was laid on them for. They may have put it out of their hands long ago.
    func wrappings(_ c: Creature) -> [AfterEffect] {
        world.afterEffects.filter { one in
            guard one.receiver == c.id, rules.action(one.action).moves == .thingToOther, one.roles.other == c.id, let thing = world.thing(one.roles.thing), thing.gone == nil else { return false }
            return thing.at.holder == nobody || thing.at.holder == c.id
        }
    }

    /// What whoever plays has in their hand.
    var inHand: [Thing] { world.there.filter { thing in world.caretakers.contains { $0.id == thing.at.holder } } }

    /// Picks a thing up, lays it down somewhere, or puts it into somebody's arms (section 6, MoveThing). Which one: that, or else of that kind the one that
    /// is where somebody is, and of several the one that was there first.
    func move(_ wish: Wish, at second: Int) {
        let whom = wish.other.flatMap { world.creature($0) }, kind = wish.thing.flatMap(rules.book.find)
        begins(wish, whom, at: second)
        func fails(_ why: String) { ends(wish.id, .failed, [why], at: second) }
        func put(_ thing: Thing, _ location: [String: JSON]) { try? ask(["movesThing": .int(thing.id), "location": .record(location)], at: second) }
        if wish.other != nil && whom == nil { return fails("Creature") }
        let near = world.place(of: (whom ?? world.living.first)?.at ?? .nowhere)
        let alike = world.there.filter { kind != nil && $0.kind == kind }
        guard let thing = wish.which.map({ world.thing($0) }) ?? alike.first(where: { $0.at.holder == whom?.id }) ?? alike.first(where: { world.place(of: $0.at) == near }) ?? alike.first, thing.gone == nil else { return fails(wish.thing ?? "Thing") }
        if let i = answers.indices.last { answers[i].thing = thing.id }
        let lies = world.place(of: thing.at)
        switch wish.kind {
        case .gives:
            guard let whom else { return fails("Creature") }
            if whom.death != nil { return fails("Death") }
            if whom.hatched == nil { return fails(stage(whom)) }
            letGo(thing, at: second, but: whom.id)
            put(thing, ["heldBy": .int(whom.id)])
        case .lays:
            guard let place = wish.place.map({ place($0, near: lies) }) ?? lies, place != nobody else { return fails(wish.place ?? "Place") }
            letGo(thing, at: second)
            // Also if it lies there already: it may still be warming somebody.
            put(thing, ["inPlace": .int(place)])
        default:
            // Nobody takes anything from somebody else than they said.
            if let whom, thing.at.holder != whom.id, !wrappings(whom).contains(where: { $0.roles.thing == thing.id }) { return fails("Whereabouts") }
            guard let you = world.caretakers.first else { return fails("Presence") }
            if you.came == nil { come(at: second) }
            isThere(at: second)
            for other in inHand where other !== thing { put(other, ["inPlace": .int(world.place(of: other.at))]) }
            letGo(thing, at: second)
            put(thing, ["heldBy": .int(you.id)])
        }
        ends(wish.id, .completed, at: second)
    }
    /// Whoever is busy with it stops, unless they are inside it: then they are carried along.
    private func letGo(_ thing: Thing, at second: Int, but who: EntityID = nobody) {
        for c in world.living where c.id != who && !world.containers(c.id).contains(thing.id) {
            if let doing = c.doing, doing.roles.thing == thing.id || doing.roles.tool == thing.id { try? ask(["stops": .int(c.id)], at: second) }
        }
    }
    /// The place of that kind in the same home, and of several the nearest.
    private func place(_ kind: String, near here: EntityID) -> EntityID? {
        guard let home = world.place(here)?.home, let def = rules.book.find(kind) else { return nil }
        if world.place(here)?.kind == def { return here }
        let ways = Dictionary(Look(world, [], world.now ?? 0).ways(from: here).map { ($0.place, $0.seconds) }) { min($0, $1) }
        return world.places.filter { $0.home == home && $0.kind == def }.min { (ways[$0.id] ?? .max, $0.id) < (ways[$1.id] ?? .max, $1.id) }?.id
    }

    /// What somebody has done with a thing by themselves since it was laid down there. Not why: that only they know.
    private func did(with one: Shown.Answered) -> [Shown.Did] {
        guard let thing = one.thing, one.kind == Wish.Kind.lays.rawValue || one.kind == Wish.Kind.gives.rawValue, one.end == Outcome.completed.rawValue else { return [] }
        func has(_ roles: Roles) -> Bool { world.creature(roles.doer) != nil && (roles.thing == thing || roles.tool == thing) }
        let over = world.occurrences.items.filter { has($0.roles) && ($0.start ?? -1) >= one.at }.map { (at: $0.start!, who: $0.roles.doer, act: $0.event) }
        let going = world.living.compactMap(\.doing).filter { has($0.roles) && $0.start >= one.at }.map { (at: $0.start, who: $0.roles.doer, act: $0.action) }
        return (over + going).map { Shown.Did(who: $0.who, act: name($0.act), at: $0.at + world.createdAt) }
    }
}

// ---- Saving ----

extension Shown.Answered {
    private static func maybe(_ n: Int?) -> JSON { n.map(JSON.int) ?? .null }
    private static func word(_ s: String?) -> JSON { s.map(JSON.text) ?? .null }
    var saved: JSON {
        .record(["id": .text(id), "kind": .text(kind), "act": Self.word(act), "other": Self.maybe(other), "thing": Self.maybe(thing), "at": .int(at), "activity": Self.maybe(activity), "ends": Self.maybe(ends), "end": Self.word(end), "over": Self.maybe(over),
                 "why": .list(why.map(JSON.text)), "stops": Self.word(stops), "until": Self.maybe(until), "before": .record(before.mapValues(JSON.number)),
                 "came": .list(came.map { .record(["state": .text($0.state), "by": .number($0.by), "isGood": $0.isGood.map(JSON.flag) ?? .null, "isSeen": .flag($0.isSeen)]) }),
                 "learned": .list(learned.map { .record(["about": .text($0.about), "dimension": .text($0.dimension), "by": .number($0.by), "after": Self.word($0.after)]) })])
    }
    init?(_ r: JSON) {
        guard let id = r["id"].text, let kind = r["kind"].text, let at = r["at"].int else { return nil }
        self.init(id: id, kind: kind, act: r["act"].text, other: r["other"].int, thing: r["thing"].int, at: at, activity: r["activity"].int, ends: r["ends"].int, end: r["end"].text, over: r["over"].int, why: r["why"].texts, stops: r["stops"].text,
                  came: r["came"].list.map { Shown.Change(state: $0["state"].text ?? "", by: $0["by"].number ?? 0, isGood: $0["isGood"].flag, isSeen: $0["isSeen"].flag ?? false) },
                  learned: r["learned"].list.map { Shown.Learned(about: $0["about"].text ?? "", dimension: $0["dimension"].text ?? "", by: $0["by"].number ?? 0, after: $0["after"].text) }, until: r["until"].int, before: r["before"].record.compactMapValues(\.number))
    }
}
