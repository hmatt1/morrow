// simulation/learning.py: what a creature makes of what a step did to it and to those it noticed (section 9).

final class Learning {
    let world: World, rules: Rules, look: Look, me: Creature, start: Int, end: Int, seconds: Int
    let temper: Temper, here: EntityID, notices: Double, others: [Creature]
    /// Its own as this step makes them. Of others it sees those from before the step.
    var traces: [Trace]
    private var openness: [Double]
    /// What ended or was refused at the boundary this step began with, the latest first.
    private let ended: [Occurrence]
    /// What it knows better by now. It is put down when everybody has learned, because until then it is as it was before the step.
    private(set) var met: [Familiars.One] = []
    /// What it is doing, at home or else on a visit, and the guests of visits that go on.
    private let doing: Activity?, guests: [(who: EntityID, place: EntityID)]
    /// Whether anybody from elsewhere is known here at all. Else nobody has to ask what is of a visit.
    private let elsewhere: Bool
    private var dulled: Bool { doing.map { rules.action($0.action).dulls > 0.0 } ?? false }

    init?(_ look: Look, _ me: Creature, _ start: Int, _ end: Int) {
        guard let temper = look.rules.species(me.kind).temper else { return nil }
        self.look = look; world = look.world; rules = look.rules; self.me = me; self.start = start; self.end = end; seconds = end - start; self.temper = temper
        here = world.place(of: me.at)
        // Whoever comes to a call while it still lives through a visit does that, and the visit is done to it meanwhile.
        let doing = me.doing ?? look.world.playing.flatMap { $0.activity.roles.doer == me.id ? $0.activity : nil }
        self.doing = doing; elsewhere = look.world.strangers.contains { $0.className == "Outsider" }
        guests = elsewhere ? look.world.visits.filter { $0.ourPet == me.id && $0.ended == nil }.map { ($0.guest, $0.happensIn) } : []
        notices = 1.0 - (doing.map { look.rules.action($0.action).dulls } ?? 0.0)
        let here = here
        others = notices > 0.0 ? look.world.living.filter { $0 !== me && look.world.place(of: $0.at) == here } : []
        traces = me.traces
        openness = [Double](repeating: .nan, count: look.rules.windows.count)
        var ended: [Occurrence] = []
        for one in look.world.occurrences.items.reversed() { if one.second < start { break }; ended.append(one) }
        self.ended = ended
    }

    func run() {
        growWeary()
        getIntoTheWay()
        seeThings()
        getToKnow()
        leaveTraces()
        for at in rules.dimensions.indices { learn(at, rules.dimensions.base + at) }
        closeTraces()
        forget()
        remember()
        keepCompany()
        noticeWhoComes()
    }

    // ---- Small things ----

    private func growWeary() {
        for one in ended.filter({ $0.roles.doer == me.id && $0.start != nil && $0.second == start }).sorted(by: { $0.serial < $1.serial }) {
            // Only of what it does. A birthday has it for its doer too, and nobody gets weary of those.
            guard rules.actionAt(one.event) >= 0, let at = rules.events.firstIndex(of: one.event) else { continue }
            if me.weary.isEmpty { me.weary = [Double](repeating: .nan, count: rules.events.count); me.wearySince = [Int](repeating: 0, count: rules.events.count) }
            let level = me.weary[at].isNaN ? 0.0 : me.weary[at] * exp2(Double(me.wearySince[at] - start) / (temper.halfLifeHours * Double(hour)))
            me.weary[at] = level + (1.0 - level) * temper.step
            me.wearySince[at] = start
        }
    }

    /// What it has just begun as the first thing after something is a little more of a custom then, and all else a little less (section 10).
    private func getIntoTheWay() {
        guard let doing = doing, doing.start == start, doing.firstAfter != none else { return }
        let now = (doing.firstAfter, doing.action), step = temper.customStep
        if !me.customs.contains(where: { ($0.after, $0.action) == now }) {
            me.customs.insert(Custom(after: now.0, action: now.1, level: 0.0), at: me.customs.firstIndex { ($0.after, $0.action) > now } ?? me.customs.count)
        }
        for i in me.customs.indices where me.customs[i].after == now.0 { me.customs[i].level = me.customs[i].level * (1.0 - step) + (me.customs[i].action == now.1 ? step : 0.0) }
        // Below that it is hardly one any more.
        me.customs.removeAll { $0.after == now.0 && $0.level < 0.01 }
    }

    /// Where it last noticed each thing and everybody. What it remembers to be here and sees is gone it no longer looks for.
    private func seeThings() {
        if dulled { return }
        var at = 0
        // Both stand in the order of ids, so they are gone through side by side.
        for thing in world.there where world.place(of: thing.at) == here {
            while at < me.sightings.count && me.sightings[at].what < thing.id { if me.sightings[at].place == here { me.sightings.remove(at: at) } else { at += 1 } }
            let seen = Sighting(what: thing.id, place: here, last: end)
            if at < me.sightings.count && me.sightings[at].what == thing.id { me.sightings[at] = seen } else { me.sightings.insert(seen, at: at) }
            at += 1
        }
        while at < me.sightings.count { if me.sightings[at].place == here { me.sightings.remove(at: at) } else { at += 1 } }
        if me.sightings.count > rules.world.sightingsKept {
            me.sightings = me.sightings.sorted { ($0.last, $0.what) < ($1.last, $1.what) }.suffix(rules.world.sightingsKept).sorted { $0.what < $1.what }
        }
        for c in world.living where c !== me { see(c.id, world.place(of: c.at)) }
        for c in world.caretakers { see(c.id, world.place(of: c.at)) }
        for guest in guests {
            let now = Sighting(what: guest.who, place: guest.place, last: end), i = me.seen.firstIndex { $0.what >= guest.who } ?? me.seen.count
            if i < me.seen.count && me.seen[i].what == guest.who { me.seen[i] = now } else { me.seen.insert(now, at: i) }
        }
    }
    /// Whether another one here was given that on a visit. Nobody notices anything of a visit that isn't theirs (section 12).
    private func wasOnAVisit(_ one: Exposure) -> Bool { elsewhere && (world.isOutsider(one.roles.doer) || world.isOutsider(one.roles.other)) && rules.actionAt(one.emitter) >= 0 }
    private func see(_ who: EntityID, _ at: EntityID) {
        if at == nobody { return }
        let i = me.seen.firstIndex { $0.what >= who } ?? me.seen.count, had = i < me.seen.count && me.seen[i].what == who
        if at == here {
            let now = Sighting(what: who, place: here, last: end)
            if had { me.seen[i] = now } else { me.seen.insert(now, at: i) }
        } else if had && me.seen[i].last == start { me.seen[i].place = at }  // it has just gone, and was seen to
    }

    /// How well it knows whoever and whatever it has to do with, where it is, what it does, and what it sees others do (section 9).
    private func getToKnow() {
        if notices <= 0.0 { return }
        var had: [(cue: Cue, share: Double)] = []
        func meet(_ cue: Cue, _ share: Double) {
            if let at = had.firstIndex(where: { $0.cue == cue }) { had[at].share = max(had[at].share, share) } else { had.append((cue, share)) }
        }
        func meet(_ roles: Roles, _ event: Def, _ share: Double) {
            for who in [roles.doer, roles.other, roles.thing, roles.tool, roles.place] where who != nobody {
                if who != me.id { meet(who, share) }
                let kind = look.kind(who)
                if kind != none { meet(cue(kind), share) }
            }
            if event != none { meet(cue(event), share) }
        }
        meet(Roles(place: here), none, 1.0)
        if let doing = doing { meet(doing.roles, doing.action, 1.0) }
        for one in me.exposures where one.roles.other == me.id { let at = rules.actionAt(one.emitter); if at >= 0 && !rules.comesAfterwards(at, one.signal) { meet(one.roles, one.emitter, 1.0) } }
        for other in others { for one in other.exposures where one.roles.doer == other.id && rules.actionAt(one.emitter) >= 0 && !wasOnAVisit(one) { meet(one.roles, one.emitter, temper.watchedShare) } }
        let half = temper.halfKnownHours * Double(hour), lasts = temper.newAgainDays * Double(day)
        for (cue, share) in had {
            let at = me.row.pointee.familiar.find(cue)
            var level = 0.0
            if at != none { let one = me.row.pointee.familiar.all[at]; level = one.known * exp2(Double(one.last - end) / lasts) }
            let left = (1.0 - level) * exp2(-share * notices * Double(seconds) / half)
            met.append(Familiars.One(cue: cue, known: 1.0 - left, last: end))
        }
    }
    /// Once everybody has learned. Of too many those go that it knows least.
    func putDown() {
        for one in met { me.row.pointee.familiar.put(one) }
        let all = me.row.pointee.familiar.all, most = rules.world.acquaintancesKept
        if all.count <= most { return }
        func word(_ n: Cue) -> String { isSomebody(n) ? String(n) : rules.book.names[n - firstOfDefinitions] }
        func isLess(_ a: Int, _ b: Int) -> Bool { let x = all[a], y = all[b]; return x.known != y.known ? x.known < y.known : before(word(x.cue), word(y.cue)) }
        var left = Array(all.indices), gone: [Int] = []
        for _ in most..<all.count { let least = left.indices.min { isLess(left[$0], left[$1]) }!; gone.append(left[least]); left.swapAt(least, left.count - 1); left.removeLast() }
        for at in gone.sorted(by: >) { me.row.pointee.familiar.forget(at) }
    }

    /// When somebody it has had company of comes, it gets used to that hour (section 9, When they come).
    private func noticeWhoComes() {
        if dulled { return }
        for c in world.caretakers where c.came == start {
            guard let two = me.relations.firstIndex(where: { $0.whom == c.id }) else { continue }
            let now = world.hourOfDay(start), half = temper.visitDays * Double(day)
            var hours = me.relations[two].visits ?? []
            let at = hours.firstIndex { $0.hour >= now } ?? hours.count, had = at < hours.count && hours[at].hour == now
            let level = had ? hours[at].awaited * exp2(Double(hours[at].last - end) / half) : 0.0
            let one = VisitHour(hour: now, awaited: level + (1.0 - level) * temper.visitStep, last: end)
            if had { hours[at] = one } else { hours.insert(one, at: at) }
            me.relations[two].visits = hours
        }
    }

    // ---- Traces ----

    /// Before anything is credited, what this step gave is added to the traces.
    private func leaveTraces() {
        for at in rules.dimensions.indices {
            guard let delay = rules.dimensions[at].delay else { continue }
            if delay.signal == none {
                if let doing = doing, doing.sign != none {
                    trace(at, doing.serial, Double(seconds)) { Trace(dimension: at, source: doing.serial, cues: [], dose: 0.0, first: self.start, last: 0, bad: false, action: doing.action, sign: doing.sign, signer: doing.signer, partner: self.look.partner(self.me.id, doing.roles)) }
                }
                continue
            }
            for one in me.exposures where one.signal == delay.signal && one.level > 0.0 {
                let cues = cues(rules.dimensions[at].credits, me.id, one.emitter, one.roles)
                if !cues.isEmpty { trace(at, one.source, one.level * Double(seconds)) { Trace(dimension: at, source: one.source, cues: cues, dose: 0.0, first: self.start, last: 0, bad: false, signal: delay.signal, partner: self.look.partner(self.me.id, one.roles)) } }
            }
        }
    }
    private func trace(_ dimension: Int, _ source: EntityID, _ dose: Double, _ new: () -> Trace) {
        let at = traces.firstIndex { $0.dimension == dimension && $0.source == source } ?? { traces.append(new()); return traces.count - 1 }()
        traces[at].dose += dose
        traces[at].last = end
    }

    /// How many seconds back it looks for a cause such as this.
    private func back(_ delay: Dimension.Delay, _ trace: Trace) -> Double { rules.paysOff(trace) * look.product(delay.scaled, me.id) }

    /// A trace whose hours have run out without anything bad was uneventful, and that speaks for what it was of.
    private func closeTraces() {
        if traces.isEmpty { return }
        var gone: [(Int, EntityID)] = []
        for one in traces.sorted(by: { ($0.dimension, $0.source) < ($1.dimension, $1.source) }) {
            let d = rules.dimensions[one.dimension], delay = d.delay!
            if Double(end) < Double(one.last) + back(delay, one) { continue }
            if delay.inVain != 0.0 && !one.came && one.sign != none {
                // Nobody was glad of that answer.
                let bad = -delay.inVain * look.product(d.scaled, me.id)
                for signer in [one.signer, nobody] { add(one.dimension, cue(one.action), bad, lived: true, asPartner: false, one.sign, signer) }
            }
            if !one.bad && delay.uneventful != 0.0 && !one.cues.isEmpty {
                let good = delay.uneventful * look.product(d.scaled, me.id)
                give(one.dimension, one.cues, good / Double(one.cues.count), lived: true, one.partner)
            }
            gone.append((one.dimension, one.source))
        }
        if !gone.isEmpty { traces.removeAll { one in gone.contains { $0 == (one.dimension, one.source) } } }
    }

    // ---- Credit ----

    /// Whom and what a dimension credits, of all that took part in something. Nobody ever credits itself.
    private func cues(_ credits: RoleList, _ whose: EntityID, _ emitter: Def, _ roles: Roles) -> [Cue] {
        var found: [Cue] = []
        for name in credits where name != .answer {
            let cue: Cue
            if name == .action { if rules.actionAt(emitter) < 0 && !rules.isHappening(emitter) { continue }; cue = Living.cue(emitter) } else { cue = look.seat(name, whose, roles); if cue == nobody { continue } }
            if cue != me.id && !found.contains(cue) { found.append(cue) }
        }
        return found
    }

    private func learn(_ at: Int, _ d: UnsafeMutablePointer<Dimension>) {
        let state = d.pointee.state, bit: Dimensions = 1 << UInt64(at)
        func counts(_ push: PushEffect) -> Bool { push.state == state && push.source != nobody }
        let mine = me.row.pointee.teaches & bit != 0, watches = d.pointee.watching != 0.0 && others.contains { $0.row.pointee.teaches & bit != 0 }
        if !mine && !watches { return }
        let quick = look.product(d.pointee.scaled, me.id)
        if quick == 0.0 { return }
        if mine { for push in me.effects where counts(push) { credit(at, d, me, push, quick, lived: true) } }
        if !watches || !rules.states[state].visible { return }
        for other in others {
            if other.row.pointee.teaches & bit == 0 { continue }
            let level = other.states[state], was = other.row.pointee.statesBefore[state], went = (level.isNaN ? 0.0 : level) - (was.isNaN ? 0.0 : was)
            for push in other.effects where counts(push) && went * push.amount > 0.0 && !(elsewhere && wasOnAVisit(exposure(of: push, other))) {
                let share = quick * d.pointee.watching * look.product(d.pointee.watched, me.id, exposure(of: push, other).roles) * notices
                if share != 0.0 { credit(at, d, other, push, share, lived: false) }
            }
        }
    }

    private func exposure(of push: PushEffect, _ whose: Creature) -> Exposure { whose.exposures.first { $0.source == push.source && $0.signal == push.signal }! }

    private func credit(_ at: Int, _ d: UnsafeMutablePointer<Dimension>, _ whose: Creature, _ push: PushEffect, _ share: Double, lived: Bool) {
        if push.dimensions & rules.learnFrom[d.pointee.state] != 0 { return }  // an expectation can't prove itself
        let good = d.pointee.good * push.amount * share, exposure = exposure(of: push, whose)
        if let delay = d.pointee.delay { creditTraces(at, delay, whose, exposure, good, lived); return }
        var cues = cues(d.pointee.credits, whose.id, exposure.emitter, exposure.roles)
        if whose !== me { cues.removeAll { $0 == whose.id } }
        if !cues.isEmpty { give(at, cues, good / Double(cues.count), lived: lived, lived ? look.partner(me.id, exposure.roles) : nobody) }
    }

    /// What comes later goes to what was before it, more to what was stronger and less long ago.
    private func creditTraces(_ at: Int, _ delay: Dimension.Delay, _ whose: Creature, _ exposure: Exposure, _ good: Double, _ lived: Bool) {
        let answers = delay.signal == none, giver = exposure.roles.doer
        var found = (whose === me ? traces : whose.traces).filter { $0.dimension == at && Double(end - $0.last) <= back(delay, $0) }
        found.sort { $0.source < $1.source }
        if answers { found.removeAll { giver == nobody || giver == whose.id || (giver != $0.partner && giver != $0.signer) } }
        if !lived { found.removeAll { !wasThere(whose, $0) } }
        var total = 0.0, weights: [Double] = []
        for one in found { weights.append(one.dose * exp2(Double(one.last - end) / delay.creditHalf)); total += weights.last! }
        if total == 0.0 { return }
        for (one, weight) in zip(found, weights) {
            let part = good * weight / total, cues = one.cues.filter { $0 != me.id }
            if answers {
                for signer in [one.signer, nobody] { add(at, cue(one.action), part, lived: lived, asPartner: false, one.sign, signer) }
            } else if !cues.isEmpty { give(at, cues, part / Double(cues.count), lived: lived, lived ? one.partner : nobody) }
            if (part < 0.0 || answers) && lived, let mine = traces.firstIndex(where: { $0.dimension == at && $0.source == one.source }) { if part < 0.0 { traces[mine].bad = true }; if answers { traces[mine].came = true } }
        }
    }

    /// Whether it has seen that very action of another, from when its trace began.
    private func wasThere(_ whose: Creature, _ trace: Trace) -> Bool {
        guard let one = me.late[trace.source] else { return false }
        return !one.lived && one.event == trace.action && one.roles.doer == whose.id && one.start <= trace.first
    }

    /// Adds evidence for each of these, and each one's share in full to its kind.
    private func give(_ at: Int, _ cues: [Cue], _ good: Double, lived: Bool, _ partner: EntityID) {
        for cue in cues {
            add(at, cue, good, lived: lived, asPartner: lived && partner != nobody && cue == partner)
            let kind = isSomebody(cue) ? look.kind(cue) : none
            if kind != none { add(at, Living.cue(kind), good, lived: lived, asPartner: false) }
        }
    }

    private func add(_ dimension: Int, _ cue: Cue, _ good: Double, lived: Bool, asPartner: Bool, _ sign: Def = none, _ signer: EntityID = nobody) {
        if good == 0.0 { return }
        let d = rules.dimensions.base + dimension, at = me.row.pointee.known.find(cue, dimension, lived, asPartner, sign, signer)
        var one = at == none ? Impression(cue: cue, dimension: dimension, lived: lived, asPartner: asPartner, sign: sign, signer: signer) : me.row.pointee.known.all[at]
        if at != none {
            let left = exp2(Double(one.last - end) / d.pointee.fades)
            one.goodFading *= left; one.badFading *= left
        }
        let stays = d.pointee.lasting != 0.0 && d.pointee.window != none ? d.pointee.lasting * open(d.pointee.window) : 0.0
        if good > 0.0 { one.goodFading += good * (1.0 - stays); one.goodLasting += good * stays } else { one.badFading -= good * (1.0 - stays); one.badLasting -= good * stays }
        one.last = end
        if at == none { me.row.pointee.known.add(one) } else { me.row.pointee.known.put(one, at: at) }
    }

    private func open(_ window: Int) -> Double {
        if openness[window].isNaN {
            let began = look.ageStart(me, rules.windows[window].since)
            openness[window] = began.map { rules.plasticity(window, Double(start - $0) + Double(seconds) / 2.0) } ?? 0.0
        }
        return openness[window]
    }

    /// Keeps what it knows from growing past what the world's rules allow. What it knows of anybody is never forgotten.
    private func forget() {
        let most = rules.world.impressionsKept, known = me.row.pointee.known, count = known.all.count
        // Nothing is too much until there is one more than there was when that was last looked at.
        if count <= most || known.looked == count { return }
        // Python puts them in order by how much there is, and then by the words of their keys.
        func words(_ one: Impression) -> [String] {
            func word(_ n: Cue) -> String { isSomebody(n) ? String(n) : rules.book.names[n - firstOfDefinitions] }
            return ["1" + word(one.cue), "1" + rules.book.names[rules.dimensions[one.dimension].def], one.lived ? "1Lived" : "1Watched", one.asPartner ? "1True" : "1False",
                    one.sign == none ? "0None" : "1" + rules.book.names[one.sign], one.signer == nobody ? "0None" : "1" + String(one.signer)]
        }
        func isSomeone(_ id: EntityID) -> Bool {
            switch world.find(id)?.sort { case .creature, .caretaker: true; case .stranger: rules.book.someone.contains((world.find(id) as! Stranger).className); default: false }
        }
        var left: [(matters: Double, at: Int)] = []
        for (at, one) in known.all.items.enumerated() where !(isSomebody(one.cue) && isSomeone(one.cue)) {
            let fades = exp2(Double(one.last - end) / rules.dimensions[one.dimension].fades)
            left.append(((one.goodFading + one.badFading) * fades + one.goodLasting + one.badLasting, at))
        }
        if left.count > most {
            func isLess(_ a: (matters: Double, at: Int), _ b: (matters: Double, at: Int)) -> Bool { a.matters != b.matters ? a.matters < b.matters : words(known.all[a.at]).lexicographicallyPrecedes(words(known.all[b.at]), by: before) }
            // It is nearly always one or two that are too much, and those are found without putting all in order.
            var gone: [Int] = []
            for _ in most..<left.count {
                let least = left.indices.min { isLess(left[$0], left[$1]) }!
                gone.append(left[least].at)
                left.swapAt(least, left.count - 1)
                left.removeLast()
            }
            for at in gone.sorted(by: >) { me.row.pointee.known.forget(at) }
        }
        me.row.pointee.known.looked = me.row.pointee.known.all.count
    }

    // ---- What it has been through ----

    /// Keeps what each action and happening did to it, or to somebody it watched (section 9, Experience).
    private func remember() {
        me.late.drop(before: Double(end) - rules.world.experiencesKept * Double(hour))
        let on = goingOn()
        for one in on {
            let lived = one.roles.doer == me.id || world.isWith(one.roles, me.id) || world.underWay.contains { $0.happening == one.event }
            // It may have looked away for a while: then it goes on with what it has kept of it.
            if me.late[one.serial] == nil, let first = me.first.first(where: { $0.event == one.event && $0.serial == one.serial }) { me.late.takeUp(first) }
            let experience = me.late[one.serial] ?? beginExperience(one, lived)
            experience.lasted = end - experience.start
            if lived { for push in me.effects where push.source == one.serial { addUp(experience, push, nobody) } } else { for c in others { for push in c.effects where push.source == one.serial { addUp(experience, push, c.id) } } }
        }
        for done in ended { if let standings = done.standings, !standings.isEmpty, let one = me.late[done.serial] { one.standings = standings } }
        // What was only watched can still teach it something while whoever did it has a trace of it. After that nobody asks for it.
        me.late.dropWatched { one in !on.contains { $0.serial == one.serial } && !(world.creature(one.roles.doer)?.traces.contains { $0.source == one.serial } ?? false) }
    }

    private struct Event { var serial: EntityID, event: Def, roles: Roles, began: Int, place: EntityID }

    /// Each action and happening of this step that it has a part in or notices: what, with whom, since when and where.
    private func goingOn() -> [Event] {
        var found: [Event] = []
        for one in me.exposures { if let happening = world.underWay.first(where: { $0.serial == one.source }), !found.contains(where: { $0.serial == one.source }) { found.append(Event(serial: one.source, event: one.emitter, roles: one.roles, began: happening.start, place: happening.place)) } else if let at = found.firstIndex(where: { $0.serial == one.source }) { found[at].roles = one.roles } }
        for c in [me] + others {
            for one in c.exposures where !found.contains(where: { $0.serial == one.source }) && (c === me || !wasOnAVisit(one)) {
                let at = rules.actionAt(one.emitter)
                if at >= 0 && !rules.comesAfterwards(at, one.signal) { found.append(Event(serial: one.source, event: one.emitter, roles: one.roles, began: start, place: here)) }
            }
        }
        if let doing = doing {  // what it does itself it goes through, also when that gives it nothing
            found.removeAll { $0.serial == doing.serial }
            found.append(Event(serial: doing.serial, event: doing.action, roles: doing.roles.place != nobody ? doing.roles : doing.roles.at(here), began: doing.start, place: here))
        }
        if found.count > 1 { found.sort { $0.serial < $1.serial } }
        return found
    }

    private func beginExperience(_ one: Event, _ lived: Bool) -> Experience {
        let partner = lived ? look.partner(me.id, one.roles) : nobody
        let new = Experience(serial: one.serial, event: one.event, lived: lived, roles: one.roles, partner: partner, place: one.place, start: one.began)
        me.late.add(new)
        if !me.first.contains(where: { $0.event == one.event }) { me.first.append(new); dropOldest(&me.first, rules.world.firstKept) }
        if partner != nobody {
            if let at = me.shared.firstIndex(where: { $0.serial == new.serial }) { me.shared[at] = new } else { me.shared.append(new) }
            dropOldest(&me.shared, rules.world.sharedKept)
        }
        return new
    }
    private func dropOldest(_ all: inout [Experience], _ most: Int) {
        while all.count > most { all.remove(at: all.indices.min { (all[$0].start, all[$0].serial) < (all[$1].start, all[$1].serial) }!) }
    }

    private func addUp(_ one: Experience, _ push: PushEffect, _ whose: EntityID) {
        for i in one.did.indices where one.did[i].influence == push.influence && one.did[i].by == whose { one.did[i].amount += push.amount; return }
        one.did.append(Felt(state: push.state, influence: push.influence, amount: push.amount, dimensions: push.dimensions, by: whose))
    }

    // ---- Between two ----

    /// Time with company in it is time together, and makes up for time apart bit by bit (section 9, Between two).
    private func keepCompany() {
        var had: [(who: EntityID, hours: Double)] = []
        for one in me.exposures where rules.company[one.signal] != 0.0 && one.level > 0.0 {
            let who = look.partner(me.id, one.roles)
            let at = rules.actionAt(one.emitter)
            if who == nobody || (at >= 0 && rules.comesAfterwards(at, one.signal)) { continue }
            let level = one.level * rules.company[one.signal]
            if let at = had.firstIndex(where: { $0.who == who }) { had[at].hours = max(had[at].hours, level) } else { had.append((who, max(0.0, level))) }
        }
        var turned: [(begins: Bool, who: EntityID)] = []
        for one in ended {
            let at = rules.actionAt(one.event)
            guard at >= 0, rules.actions[at].bond != .none, one.outcome == .completed, one.roles.doer == me.id || one.roles.other == me.id else { continue }
            turned.append((rules.actions[at].bond == .begins, one.roles.doer == me.id ? one.roles.other : one.roles.doer))
        }
        // With somebody from elsewhere a bond comes to the turn that both homes agreed on, if that is news here.
        var agreed: [(turns: Int, who: EntityID)] = []
        if elsewhere {
            for (begins, who) in turned where world.isOutsider(who) { let turns = agreedOn(begins, who); if turns > me.relations.first(where: { $0.whom == who })?.turns ?? 0, !agreed.contains(where: { $0 == (turns, who) }) { agreed.append((turns, who)) } }
            turned.removeAll { world.isOutsider($0.who) }; agreed.sort { $0 < $1 }
        }
        for who in Set(had.map(\.who) + turned.filter(\.begins).map(\.who) + agreed.filter { $0.turns % 2 == 1 }.map(\.who)).sorted() {
            // A whole number of seconds. FINDINGS:rounding
            let hours = had.first { $0.who == who }?.hours ?? 0.0, madeUp = whole(hours * Double(seconds) / Double(minute) * Double(hour) + 0.5)
            let at = me.relations.firstIndex { $0.whom == who } ?? {
                let place = me.relations.firstIndex { $0.whom > who } ?? me.relations.count
                world.memories += 1
                me.relations.insert(Relation(whom: who, met: end, together: end, apart: end, day: localDay(world.createdAt, world.offset, end)), at: place)
                return place
            }()
            me.relations[at].together = end
            me.relations[at].apart = min(end, me.relations[at].apart + madeUp)
        }
        for (begins, who) in turned {
            let at = me.relations.firstIndex { $0.whom == who }!, turns = me.relations[at].turns ?? 0
            var bonds = me.relations[at].bonds ?? []
            if begins && turns % 2 == 0 { bonds.append(Bond(start: start)) } else if !begins && turns % 2 == 1 { bonds[bonds.count - 1].ended = start } else { continue }
            me.relations[at].bonds = bonds; me.relations[at].turns = turns + 1
        }
        for (turns, who) in agreed {
            let at = me.relations.firstIndex { $0.whom == who } ?? {
                let place = me.relations.firstIndex { $0.whom > who } ?? me.relations.count
                world.memories += 1
                me.relations.insert(Relation(whom: who, met: end, together: end, apart: end, day: localDay(world.createdAt, world.offset, end)), at: place)
                return place
            }()
            me.relations[at].comes(to: turns, start)
        }
        for at in me.relations.indices {
            // Two who have had no company of each other for long are no partners any more.
            guard let turns = me.relations[at].turns, turns % 2 == 1, Double(end - me.relations[at].together) >= rules.world.bondsKept * Double(day), !world.hasDied(me.relations[at].whom) else { continue }
            me.relations[at].bonds![me.relations[at].bonds!.count - 1].ended = end
            me.relations[at].turns = turns + 1
        }
    }
    /// To which turn of theirs two have come by what they did on their visits so far.
    private func agreedOn(_ begins: Bool, _ guest: EntityID) -> Int {
        var most = 0
        for visit in world.visits where visit.guest == guest && visit.ourPet == me.id {
            for one in visit.events {
                guard let number = one["eventNumber"].int, number <= visit.played, one["outcome"].text == Outcome.completed.rawValue, let turns = one["bondTurns"].int, let action = one["played"].text.flatMap(rules.book.find) else { continue }
                if let playing = world.playing, playing.visit == visit.key, playing.event == number { continue }
                if rules.action(action).bond == (begins ? .begins : .ends) { most = max(most, turns) }
            }
        }
        return most
    }
}

extension Stepper {
    func learning(_ look: Look, _ start: Int, _ end: Int) {
        var after: [Learning] = []
        for c in handed {
            guard let one = Learning(look, c, start, end) else { continue }
            one.run()
            after.append(one)
        }
        for one in after { one.me.traces = one.traces; one.putDown() }
    }
}
