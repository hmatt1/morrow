// A world as it was saved (simulation/world.py, load). In which order anything stands in the save makes no difference.

/// Reads one record of a save. What isn't right about it is said with where it was.
private struct Record {
    let world: World, place: String
    var rules: Rules { world.rules }
    func wrong(_ what: String) -> Unreadable { Unreadable("the save can't be read: \(what) in \(place)") }

    func def(_ r: JSON, _ name: String) throws -> Def { guard let d = try maybeDef(r, name) else { throw wrong("no \(name)") }; return d }
    func maybeDef(_ r: JSON, _ name: String) throws -> Def? {
        guard let text = r[name].text else { return nil }
        guard let d = rules.book.find(text) else { throw wrong("nobody knows \(text)") }
        return d
    }
    func int(_ r: JSON, _ name: String) throws -> Int { guard let n = r[name].int else { throw wrong("no \(name)") }; return n }
    func number(_ r: JSON, _ name: String) throws -> Double { guard let x = r[name].number else { throw wrong("no \(name)") }; return x }
    func text(_ r: JSON, _ name: String) throws -> String { guard let s = r[name].text else { throw wrong("no \(name)") }; return s }
    func id(_ r: JSON, _ name: String) -> EntityID { r[name].int ?? nobody }
    func roles(_ r: JSON) -> Roles {
        var roles = Roles(reading: r["participants"]) ?? Roles()
        if case .list(let all) = r["participants"]["rivals"] { roles.rivals = world.contest(all.compactMap(\.int)) }
        return roles
    }
    func day(_ r: JSON, _ name: String) -> Int? { r[name].text.flatMap { dayNumber(written: $0) } }
    func action(_ r: JSON, _ name: String) throws -> Def { let d = try def(r, name); guard rules.actionAt(d) >= 0 else { throw wrong("\(name) is no action") }; return d }

    func at<T>(_ r: JSON, _ name: String, _ all: Fixed<T>, _ d: (T) -> Def) throws -> Int {
        let wanted = try def(r, name)
        guard let i = all.all.firstIndex(where: { d($0) == wanted }) else { throw wrong("\(name) is something else") }
        return i
    }
    func signal(_ r: JSON) throws -> Int {
        guard let i = rules.signals.firstIndex(of: try def(r, "signal")) else { throw wrong("signal is something else") }
        return i
    }
    func dimension(_ r: JSON) throws -> Int { try at(r, "dimension", rules.dimensions) { $0.def } }
    func state(_ r: JSON) throws -> Int { try at(r, "state", rules.states) { $0.def } }
    func dimensions(_ r: JSON) throws -> Dimensions {
        try r["dimensionsUsed"].texts.reduce(0) { used, name in
            guard let i = rules.dimensions.all.firstIndex(where: { rules.book.names[$0.def] == name }) else { throw wrong("nobody knows \(name)") }
            return used | 1 << UInt64(i)
        }
    }
    func cue(_ v: JSON) throws -> Cue {
        if let n = v.int { return n }
        guard let name = v.text, let d = rules.book.find(name) else { throw wrong("a cue that nobody knows") }
        return Living.cue(d)
    }
    /// A table with a level for each definition.
    func levels(_ table: JSON, _ defs: [Def]) throws -> [Double] {
        var found = [Double](repeating: .nan, count: defs.count)
        for (name, level) in table.record {
            guard let d = rules.book.find(name), let i = defs.firstIndex(of: d), let x = level.number else { throw wrong("nobody knows \(name)") }
            found[i] = x
        }
        return found
    }
    func activity(_ r: JSON) throws -> Activity {
        Activity(serial: try int(r, "serial"), action: try action(r, "action"), roles: roles(r), start: try int(r, "startSecond"), end: try int(r, "endSecond"), sign: try maybeDef(r, "sign") ?? none, signer: id(r, "signer"), howWell: r["howWell"].number, firstAfter: try maybeDef(r, "firstAfter") ?? none)
    }
    func intent(_ r: JSON) throws -> Intent? {
        if r.isNull { return nil }
        return Intent(action: try maybeDef(r, "action") ?? none, roles: roles(r), settles: try int(r, "settleSecond"), howWell: r["howWell"].number, sign: try maybeDef(r, "sign") ?? none, signer: id(r, "signer"), stopsFirst: r["stopsFirst"].flag ?? false, firstAfter: try maybeDef(r, "firstAfter") ?? none)
    }
    func standings(_ r: JSON) throws -> [Standing]? { r["standings"].isNull ? nil : try r["standings"].list.map { Standing(who: try int($0, "contestant"), rank: try int($0, "rank")) } }
    func exposures(_ r: JSON) throws -> [Exposure] {
        try r["exposures"].list.map { e in
            Exposure(signal: try signal(e), source: try int(e, "source"), level: try number(e, "level"), emitter: try def(e, "emitter"), dimensions: try dimensions(e), roles: roles(e))
        }.sorted { ($0.signal, $0.source) < ($1.signal, $1.source) }
    }
    func experience(_ r: JSON) throws -> Experience {
        Experience(serial: try int(r, "serial"), event: try def(r, "event"), lived: r["how"].text == "Lived", roles: roles(r), partner: id(r, "partner"), place: id(r, "happensIn"), start: try int(r, "startSecond"), lasted: try int(r, "lastedSeconds"),
                   did: try r["did"].list.map { Felt(state: try state($0), influence: try def($0, "influence"), amount: try number($0, "amount"), dimensions: try dimensions($0), by: id($0, "feltBy")) }, standings: try standings(r))
    }
    func set(_ r: JSON) throws -> GeneSet? {
        if r.isNull { return nil }
        return GeneSet(blocks: try r["blocks"].list.map { b in
            Block(def: try def(b, "block"), alleles: try b["alleles"].list.map { Allele(address: try text($0, "address"), gene: try def($0, "gene"), level: try number($0, "level"), copiedFrom: $0["copiedFrom"].text) }.sorted { before($0.address, $1.address) },
                  sprouts: try b["sprouts"].list.map { s in
                      Sprout(address: try text(s, "address"), region: try maybeDef(s, "onRegion") ?? none, on: s["onSprout"].text, along: s["along"].number, around: s["around"].number, leaning: s["leaning"].number ?? 0, turned: s["turned"].number ?? 0,
                             rolled: s["rolled"].number, mirrored: s["mirrored"].flag, levels: try s["inheritedLevels"].list.map { (try def($0, "quality"), try number($0, "level"), $0["startingLevel"].number) }.sorted { $0.0 < $1.0 },
                             copiedFrom: s["copiedFrom"].text, copiedFromBlock: try maybeDef(s, "copiedFromBlock") ?? none)
                  }.sorted { before($0.address, $1.address) }, unknowns: b["unknowns"].isNull ? nil : b["unknowns"].list)
        }.sorted { $0.def < $1.def }, unknowns: r["unknowns"].isNull ? nil : r["unknowns"].list)
    }
}

extension World {
    /// One of the two sets of a genome, as anybody told of it.
    func geneSet(_ r: JSON, _ whose: String) throws -> GeneSet? { try Record(world: self, place: whose).set(r) }

    /// Nothing is looked for that nobody knows if it is known to have been saved under these very rules.
    convenience init(loading saved: JSON, _ rules: Rules, isOfTheseRules: Bool = false) throws {
        self.init(rules)
        let components = saved["components"].record, familiar = isOfTheseRules ? nil : Familiar(rules.book)
        func all(of id: String) -> [String: JSON] { components.compactMapValues { table in let one = table[id]; return one.isNull ? nil : one } }
        let version = components["Origin"]?["0"]["rulesVersion"].int ?? 1
        func sift(_ id: String) -> [String: JSON]? { if let familiar { familiar.sift(all(of: id), version: version) } else { all(of: id) } }
        let mine = sift("0") ?? [:]
        func own(_ name: String) -> JSON { mine[name] ?? .null }
        func reading(_ name: String, _ id: String = "0") -> Record { Record(world: self, place: "\(name) of \(id)") }

        var r = reading("Origin")
        seed = try r.int(own("Origin"), "seed"); createdAt = try r.int(own("Origin"), "createdAt"); worldKey = try r.text(own("Origin"), "worldKey"); secret = own("Origin")["secret"].text ?? ""; rulesVersion = own("Origin")["rulesVersion"].int ?? 1
        branch = own("Branch")["branch"].text ?? "1"; run = own("Branch")["run"].text ?? "1"
        r = reading("Clock")
        now = own("Clock")["lastBoundary"].int; offset = own("Clock")["localOffset"].int ?? 0; nextSerial = try r.int(own("Clock"), "nextSerial")
        r = reading("PendingInputs")
        inputs = try own("PendingInputs")["pendingInputs"].list.map { one in
            Input(id: try r.text(one, "inputId"), second: try r.int(one, "second"), sequence: one["sequence"].int ?? 0, asked: one["payload"].held(rules.book), payload: try Payload(reading: one["payload"], by: rules), applied: one["appliedSecond"].int)
        }.sorted { before($0.id, $1.id) }
        refusesBefore = own("PendingInputs")["refusesBefore"].int
        r = reading("Passages")
        passages = try own("Passages")["passages"].list.map { Passage(one: try r.int($0, "onePlace"), other: try r.int($0, "otherPlace"), kind: try r.def($0, "passageKind"), openness: try r.number($0, "openness")) }.sorted { ($0.one, $0.other) < ($1.one, $1.other) }
        r = reading("HappeningsUnderWay")
        underWay = try own("HappeningsUnderWay")["happeningsUnderWay"].list.map { UnderWay(serial: try r.int($0, "serial"), happening: try r.def($0, "happening"), place: r.id($0, "happensIn"), roles: r.roles($0), start: try r.int($0, "startSecond"), end: try r.int($0, "endSecond")) }.sorted { $0.serial < $1.serial }
        r = reading("Calendar")
        for one in own("Calendar")["held"].list {
            guard let held = r.day(one, "heldDay") else { throw r.wrong("no heldDay") }
            calendar[Occasion(happening: try r.def(one, "happening"), place: r.id(one, "heldIn"), who: r.id(one, "heldFor"), with: r.id(one, "heldWith"))] = held
        }
        r = reading("AfterEffects")
        afterEffects = try own("AfterEffects")["afterEffects"].list.map {
            AfterEffect(serial: try r.int($0, "serial"), signal: try r.signal($0), level: try r.number($0, "level"), receiver: try r.int($0, "receiver"), action: try r.action($0, "action"), roles: r.roles($0), end: try r.int($0, "endSecond"), dimensions: try r.dimensions($0))
        }.sorted { $0.serial < $1.serial }
        r = reading("Occurrences")
        // These stand in the order they ended.
        for one in try own("Occurrences")["occurrences"].list.map({ o -> Occurrence in
            guard let outcome = Outcome(rawValue: o["outcome"].text ?? "") else { throw r.wrong("no outcome") }
            return Occurrence(serial: try r.int(o, "serial"), event: try r.def(o, "event"), roles: r.roles(o), place: r.id(o, "happensIn"), start: o["startSecond"].int, second: try r.int(o, "second"), outcome: outcome, standings: try r.standings(o))
        }).sorted(by: { ($0.second, $0.serial) < ($1.second, $1.serial) }) { occurrences.append(one) }
        let typed: Set = ["Origin", "Branch", "Clock", "PendingInputs", "Passages", "HappeningsUnderWay", "Calendar", "AfterEffects", "Occurrences"]
        kept = mine.filter { !typed.contains($0.key) }
        numberVisits()

        // Everybody and everything, in the order of their ids.
        for (id, name) in saved["entities"].record.compactMap({ id, name in Int(id).map { ($0, name.text ?? "") } }).sorted(by: { $0.0 < $1.0 }) where id != nobody {
            // Whoever is of a kind that nobody knows here waits, whole, until somebody does.
            guard var left = sift(String(id)) else { let one = Stranger(id, name); one.kept = all(of: String(id)); add(one); continue }
            func take(_ component: String) -> JSON { left.removeValue(forKey: component) ?? .null }
            func read(_ component: String) -> Record { reading(component, String(id)) }
            func at() -> Where { Where(reading: take("Whereabouts")["whereabouts"]) ?? .nowhere }
            func levels(_ component: String, _ table: String, _ defs: [Def]) throws -> [Double] { let t = take(component)[table]; return t.record.isEmpty ? [] : try read(component).levels(t, defs) }
            let one: Entity
            switch name {
            case "Creature": one = try loadCreature(id, take, read, levels)
            case "Thing":
                let t = Thing(id, rules)
                t.kind = try read("ThingKind").def(take("ThingKind"), "thingKind"); t.at = at(); t.gone = take("Gone")["goneSecond"].int
                let had = try levels("StateLevels", "stateLevels", rules.states.all.map(\.def))
                if t.gone != nil && had.isEmpty { t.row.pointee.strip() }
                for (s, level) in had.enumerated() { t.states[s] = level }
                for one in try read("Exposures").exposures(take("Exposures")) { t.row.pointee.exposures.append(one) }
                one = t
            case "Place":
                let p = Place(id, rules)
                p.kind = try read("PlaceKind").def(take("PlaceKind"), "placeKind"); p.home = try read("PartOfHome").int(take("PartOfHome"), "home")
                for (s, level) in try levels("StateLevels", "stateLevels", rules.states.all.map(\.def)).enumerated() { p.states[s] = level }
                for one in try read("Exposures").exposures(take("Exposures")) { p.row.pointee.exposures.append(one) }
                let crowd = take("Crowd")
                p.crowd = (crowd["crowdHatched"].int, crowd["crowdEggs"].int)
                one = p
            case "Caretaker":
                let c = Caretaker(id)
                c.at = at(); c.intent = try read("CurrentIntent").intent(take("CurrentIntent")["currentIntent"])
                let doing = take("CurrentActivity")["currentActivity"]
                c.doing = doing.isNull ? nil : try read("CurrentActivity").activity(doing)
                // An older save doesn't say since when somebody who is there has been. Since now, then (section 14).
                c.came = take("Presence")["cameSecond"].int ?? (c.at == .nowhere ? nil : now)
                c.emergencies = try take("Emergencies")["emergencies"].list.map { try read("Emergencies").activity($0) }.sorted { $0.serial < $1.serial }
                one = c
            case "Home":
                let h = Home(id)
                h.kind = try read("HomeKind").def(take("HomeKind"), "homeKind"); h.policy = try read("HomePolicy").maybeDef(take("HomePolicy"), "follows") ?? none; h.key = take("Identity")["key"].text
                one = h
            default: one = Stranger(id, name)
            }
            one.kept = left
            add(one)
        }
        for c in creatures where c.genome == nil && c.descent["foundedIn"].isNull { guard try inherited(c.key ?? "") != nil else { throw Unreadable("the save can't be read: nobody knows what \(c.id) has from its parents") } }
        // Everybody has to be somewhere. A place of a kind that nobody knows here is none, and nobody can live there.
        for one in (living as [Receptive]) + (there as [Receptive]) where place(place(of: one.id)) == nil { throw Unreadable("the save can't be read: \(one.id) is in no place that is known here") }
        for c in caretakers where c.at != .nowhere && place(place(of: c.at)) == nil { throw Unreadable("the save can't be read: \(c.id) is in no place that is known here") }
    }

    /// An older save has visits without a number: they get the next ones there are, by when they began and then by their key (section 14).
    private func numberVisits() {
        guard let visits = kept["Visits"]?["visits"].list, visits.contains(where: { $0["serial"].isNull }) else { return }
        var numbered = visits, whole = kept["Visits"]!.record
        for i in visits.indices.filter({ visits[$0]["serial"].isNull }).sorted(by: { a, b in
            let x = visits[a]["startSecond"].int ?? 0, y = visits[b]["startSecond"].int ?? 0
            return x != y ? x < y : before(visits[a]["visitKey"].text ?? "", visits[b]["visitKey"].text ?? "")
        }) { var one = visits[i].record; one["serial"] = .int(serial()); numbered[i] = .record(one) }
        whole["visits"] = .list(numbered)
        kept["Visits"] = .record(whole)
    }

    private func loadCreature(_ id: EntityID, _ take: (String) -> JSON, _ read: (String) -> Record, _ levels: (String, String, [Def]) throws -> [Double]) throws -> Creature {
        let c = Creature(id, rules), defs = rules.traits.all.map(\.def)
        /// What an older save didn't say yet: the day a second fell on, by the time there is as it is read (section 14).
        func dayOf(_ second: Int) -> Int { localDay(createdAt, offset, second) }
        c.kind = try read("CreatureKind").def(take("CreatureKind"), "species"); c.at = Where(reading: take("Whereabouts")["whereabouts"]) ?? .nowhere
        c.key = take("Identity")["key"].text; c.isPet = take("Pethood")["isPet"].flag; c.name = take("PetName")["petName"].text
        let lineage = take("Lineage")
        c.origin = lineage["geneticOrigin"].text; c.descent = lineage["descent"]; c.disputed = lineage["disputed"].flag; c.line = try read("Lineage").maybeDef(lineage, "ofLine") ?? none
        c.began = take("Beginning")["beganSecond"].int
        let hatching = take("Hatching")
        c.hatched = hatching["hatchedSecond"].int; c.hatchedDay = read("Hatching").day(hatching, "localDay") ?? c.hatched.map(dayOf)
        let states = try levels("StateLevels", "stateLevels", rules.states.all.map(\.def))
        c.isNew = states.isEmpty
        for (s, level) in states.enumerated() { c.states[s] = level }
        for (t, level) in try levels("TraitLevels", "traitLevels", defs).enumerated() { c.traits[t] = level }
        c.committedTraits = try levels("CommittedTraits", "committedTraitLevels", defs)
        if c.committedTraits.isEmpty { c.committedTraits = [Double](repeating: .nan, count: defs.count) }
        let genome = take("Genome")
        if !genome["firstSet"].isNull || !genome["secondSet"].isNull { c.genome = Genome(try read("Genome").set(genome["firstSet"]), try read("Genome").set(genome["secondSet"])); c.take(shown: rules.shown(c.genome!)) }
        let scaffolds = take("Scaffolds")
        c.core = try read("Scaffolds").maybeDef(scaffolds, "core") ?? none
        c.scaffolds = try scaffolds["scaffolds"].list.map { (block: try read("Scaffolds").def($0, "block"), from: GrownFrom(rawValue: $0["grownFrom"].text ?? "") ?? .first) }.sorted { $0.block < $1.block }
        try loadBody(c, take("Body"), take("CommittedBody"), read("Body"))

        let death = take("Death")["death"]
        if !death.isNull { c.death = DeathRecord(second: try read("Death").int(death, "second"), day: read("Death").day(death, "localDay") ?? dayOf(death["second"].int ?? 0), of: death["diedOf"].int, ofOldAge: death["ofOldAge"].flag ?? false) }
        let last = take("LastDays")
        c.near = last["nearSecond"].int; c.nearSeen = last["nearSeenSecond"].int
        c.intent = try read("CurrentIntent").intent(take("CurrentIntent")["currentIntent"])
        let doing = take("CurrentActivity")["currentActivity"]
        c.doing = doing.isNull ? nil : try read("CurrentActivity").activity(doing)
        for one in try read("Exposures").exposures(take("Exposures")) { c.row.pointee.exposures.append(one) }
        var r = read("PushEffects")
        for one in try take("PushEffects")["pushEffects"].list.map({ PushEffect(state: try r.state($0), influence: try r.def($0, "influence"), source: r.id($0, "source"), amount: try r.number($0, "amount"), dimensions: try r.dimensions($0), signal: none) }) { c.row.pointee.effects.append(one) }
        r = read("Impressions")
        for one in try take("Impressions")["impressions"].list.map({
            Impression(cue: try r.cue($0["cue"]), dimension: try r.dimension($0), lived: $0["how"].text == "Lived", asPartner: $0["asPartner"].flag ?? false, sign: try r.maybeDef($0, "sign") ?? none, signer: r.id($0, "signer"),
                       goodFading: try r.number($0, "goodFading"), goodLasting: try r.number($0, "goodLasting"), badFading: try r.number($0, "badFading"), badLasting: try r.number($0, "badLasting"), last: try r.int($0, "lastSecond"))
        }).sorted(by: { $0.isBefore($1) }) { c.row.pointee.known.add(one) }

        // One experience can be in several of the lists, and is one.
        r = read("Experiences")
        let experiences = take("Experiences")
        var same: [EntityID: Experience] = [:]
        func list(_ name: String) throws -> [Experience] {
            try experiences[name].list.map { one in
                let serial = try r.int(one, "serial")
                if same[serial] == nil { same[serial] = try r.experience(one) }
                return same[serial]!
            }
        }
        c.first = try list("firstExperiences").sorted { $0.event < $1.event }
        c.shared = try list("sharedExperiences").sorted { $0.serial < $1.serial }
        for one in try list("lateExperiences").sorted(by: { ($0.start, $0.serial) < ($1.start, $1.serial) }) { c.late.add(one) }

        r = read("Relations")
        c.relations = try take("Relations")["relations"].list.map { two in
            Relation(whom: try r.int(two, "withWhom"), met: try r.int(two, "metSecond"), together: try r.int(two, "togetherSecond"), apart: try two["apartSecond"].int ?? r.int(two, "togetherSecond"), day: r.day(two, "localDay") ?? dayOf(two["metSecond"].int ?? 0),
                     bonds: two["bonds"].isNull ? nil : try two["bonds"].list.map { Bond(start: try r.int($0, "startSecond"), ended: $0["endedSecond"].int) }, turns: two["bondTurns"].int,
                     visits: two["visitHours"].isNull ? nil : try two["visitHours"].list.map { VisitHour(hour: try r.int($0, "hour"), awaited: try r.number($0, "awaited"), last: try r.int($0, "lastSecond")) }.sorted { $0.hour < $1.hour })
        }.sorted { $0.whom < $1.whom }
        r = read("Traces")
        c.traces = try take("Traces")["traces"].list.map { one in
            Trace(dimension: try r.dimension(one), source: try r.int(one, "source"), cues: try one["cues"].list.map { try r.cue($0) }, dose: try r.number(one, "dose"), first: try r.int(one, "firstSecond"), last: try r.int(one, "lastSecond"), bad: one["badOutcome"].flag ?? false,
                  signal: one["signal"].isNull ? none : try r.signal(one), action: try r.maybeDef(one, "action") ?? none, sign: try r.maybeDef(one, "sign") ?? none, signer: r.id(one, "signer"), partner: r.id(one, "partner"), came: one["cameOfIt"].flag ?? false)
        }.sorted { ($0.dimension, $0.source) < ($1.dimension, $1.source) }
        r = read("Sightings")
        let sightings = take("Sightings")["sightings"].list
        func seen(_ name: String) throws -> [Sighting] { try sightings.filter { !$0[name].isNull }.map { Sighting(what: try r.int($0, name), place: try r.int($0, "seenIn"), last: try r.int($0, "lastSecond")) }.sorted { $0.what < $1.what } }
        c.sightings = try seen("seenThing"); c.seen = try seen("seenSomeone")
        r = read("Familiarity")
        for one in try take("Familiarity")["familiarity"].list.map({ Familiars.One(cue: try r.cue($0["familiarWith"]), known: try r.number($0, "known"), last: try r.int($0, "lastSecond")) }) { c.row.pointee.familiar.put(one) }
        let weary = take("Weariness")
        if !weary["wearinessLevels"].record.isEmpty {
            c.weary = try read("Weariness").levels(weary["wearinessLevels"], rules.events)
            c.wearySince = try read("Weariness").levels(weary["wearinessSeconds"], rules.events).map { $0.isNaN ? 0 : Int($0) }
        }
        r = read("Customs")
        c.customs = try take("Customs")["customs"].list.map { Custom(after: try r.def($0, "after"), action: try r.def($0, "action"), level: try r.number($0, "customLevel")) }.sorted { ($0.after, $0.action) < ($1.after, $1.action) }
        r = read("Ailments")
        c.ailments = try take("Ailments")["ailments"].list.map { Ailment(serial: try r.int($0, "serial"), illness: try r.def($0, "illness"), onset: try r.int($0, "onsetSecond"), saw: $0["playerSawSecond"].int, ended: $0["endedSecond"].int) }.sorted { ($0.illness, $0.onset) < ($1.illness, $1.onset) }
        return c
    }

    private func loadBody(_ c: Creature, _ saved: JSON, _ settled: JSON, _ r: Record) throws {
        let width = rules.channels.count, ways = rules.directions.count
        func key(_ p: JSON) throws -> (Def, String, String) { (try r.def(p, "block"), try r.text(p, "address"), try r.text(p, "onSide")) }
        func comes(_ a: (Def, String, String), _ b: (Def, String, String)) -> Bool { a.0 != b.0 ? a.0 < b.0 : a.1 != b.1 ? before(a.1, b.1) : before(a.2, b.2) }
        let parts = try saved["bodyParts"].list.map { (try key($0), $0) }.sorted { comes($0.0, $1.0) }
        c.committed = Committed(version: version())
        if parts.isEmpty { return }
        let frame = Frame(try parts.map { key, p in
            Frame.Part(block: key.0, address: key.1, side: key.2, region: try r.maybeDef(p, "onRegion") ?? none, on: p["onSprout"].text, along: p["along"].number, around: p["around"].number, leaning: p["leaning"].number ?? 0, turned: p["turned"].number ?? 0, rolled: p["rolled"].number)
        })
        let body = Body(frame, channels: width, directions: ways, version: version())
        for (i, (_, p)) in parts.enumerated() {
            for m in p["measures"].list { body.measures[i * width + (try r.at(m, "channel", rules.channels, { $0.def }))] = try r.number(m, "level") }
            for d in p["evidence"].list { body.evidence[i * ways + (try r.at(d, "direction", rules.directions, { $0.def }))] = try r.number(d, "gathered") }
        }
        c.body = body
        func part(_ p: JSON, _ names: (String, String, String) = ("block", "address", "onSide")) throws -> Int {
            let block = try r.def(p, names.0), address = p[names.1].text, side = p[names.2].text
            guard let i = frame.parts.firstIndex(where: { $0.block == block && $0.address == address && $0.side == side }) else { throw r.wrong("something is settled of a part that isn't there") }
            return i
        }
        let measures = settled["committedMeasures"].list, directions = settled["committedDirections"].list, joins = settled["committedJoins"].list
        if measures.isEmpty && directions.isEmpty && joins.isEmpty { return }
        var levels = [Double](repeating: .nan, count: parts.count * width), suppressed = [Bool](repeating: false, count: parts.count * width), went = [Int](repeating: none, count: parts.count)
        for m in measures { let at = try part(m) * width + r.at(m, "channel", rules.channels) { $0.def }; levels[at] = try r.number(m, "level"); suppressed[at] = m["suppressed"].flag ?? false }
        for d in directions { went[try part(d)] = try r.at(d, "direction", rules.directions) { $0.def } }
        c.committed = Committed(measures: levels, suppressed: suppressed, directions: went, joins: try joins.map { (one: try part($0), other: try part($0, ("joinedBlock", "joinedAddress", "joinedSide"))) }.sorted { ($0.one, $0.other) < ($1.one, $1.other) }, version: version())
    }
}

extension Stepper {
    /// Goes on from a world as it was saved.
    public convenience init(_ rules: Rules, saved: [UInt8]) throws { self.init(try World(loading: try JSON(reading: saved), rules)) }
    public convenience init(_ rules: Rules, saved: JSON, isOfTheseRules: Bool = false) throws { self.init(try World(loading: saved, rules, isOfTheseRules: isOfTheseRules)) }
}
