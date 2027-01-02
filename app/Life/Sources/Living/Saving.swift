// simulation/world.py, how a world is saved: every entity with every component of its class, by their names in the ontology. The same world
// always gives the same text, and it is the very text that Python writes. So either can go on from what the other has saved.
//
// What this version has no words for stays what it was: see `Unfamiliar.swift`.

/// The order of ids as text, in which a save has them.
private func byText(_ a: EntityID, _ b: EntityID) -> Bool { String(a).utf8.lexicographicallyPrecedes(String(b).utf8) }

extension World {
    /// All of it, in one form only.
    public var text: [UInt8] {
        var out = Written()
        write(&out)
        return out.bytes
    }

    private var everybody: [Entity] { (creatures as [Entity]) + (things as [Entity]) + (places as [Entity]) + (caretakers as [Entity]) + (homes as [Entity]) + (strangers as [Entity]) }

    private func className(_ one: Entity) -> String {
        switch one.sort { case .creature: "Creature"; case .thing: "Thing"; case .place: "Place"; case .caretaker: "Caretaker"; case .home: "Home"; case .stranger: (one as! Stranger).className }
    }

    func write(_ out: inout Written) {
        let all = everybody.sorted { byText($0.id, $1.id) }, names = Set(all.map(className)).union(["World"])
        let owners = rules.book.components.map { name in (name, Set(rules.book.classes[name]!["ownedBy"].texts).intersection(names)) }
        out.record { out in
            out.name("components")
            out.record { out in
                for (component, owned) in owners {
                    out.name(component)
                    out.record { out in
                        if owned.isEmpty { return }
                        if owned.contains("World") { out.name("0"); saveOwn(component, &out) }
                        for one in all where owned.contains(className(one)) { out.name(String(one.id)); save(component, one, &out) }
                    }
                }
            }
            out.name("entities")
            out.record { out in
                out.name("0"); out.put("World")
                for one in all { out.name(String(one.id)); out.put(className(one)) }
            }
        }
    }

    private func name(_ d: Def) -> String { rules.book.names[d] }

    /// A component nothing here works with: as it came, or with nothing in it.
    private func saveKept(_ component: String, _ kept: [String: JSON], _ out: inout Written) {
        if let had = kept[component] { out.put(had); return }
        let fields = rules.book.classes[component]!["fields"].record
        out.record { out in
            for field in fields.keys.sorted(by: before) {
                let f = fields[field]!
                if !f["keyedBy"].isNull { out.name(field); out.put(.record([:])) } else if f["many"].flag ?? false { out.name(field); out.put(.list([])) }
            }
        }
    }

    // ---- The world's own ----

    private func saveOwn(_ component: String, _ out: inout Written) {
        switch component {
        case "Origin": out.record { $0.name("createdAt"); $0.put(createdAt); $0.name("rulesVersion"); $0.put(rulesVersion); $0.name("secret"); $0.put(secret); $0.name("seed"); $0.put(seed); $0.name("worldKey"); $0.put(worldKey) }
        case "Branch": out.record { $0.name("branch"); $0.put(branch); $0.name("run"); $0.put(run) }
        case "Clock": out.record { if let now { $0.name("lastBoundary"); $0.put(now) }; $0.name("localOffset"); $0.put(offset); $0.name("nextSerial"); $0.put(nextSerial) }
        case "PendingInputs":
            out.record { out in
                out.name("pendingInputs")
                out.list(inputs.sorted { before($0.id, $1.id) }) { out, one in
                    out.record { out in
                        if let applied = one.applied { out.name("appliedSecond"); out.put(applied) }
                        out.name("inputId"); out.put(one.id); out.name("payload"); out.put(one.asked); out.name("second"); out.put(one.second); out.name("sequence"); out.put(one.sequence)
                    }
                }
                if let refusesBefore { out.name("refusesBefore"); out.put(refusesBefore) }
            }
        case "Passages":
            out.record { out in
                out.name("passages")
                out.list(passages) { out, one in out.record { $0.name("onePlace"); $0.put(one.one); $0.name("openness"); $0.put(one.openness); $0.name("otherPlace"); $0.put(one.other); $0.name("passageKind"); $0.put(name(one.kind)) } }
            }
        case "HappeningsUnderWay":
            out.record { out in
                out.name("happeningsUnderWay")
                out.list(underWay.sorted { $0.serial < $1.serial }) { out, one in
                    out.record { out in
                        out.name("endSecond"); out.put(one.end); out.name("happening"); out.put(name(one.happening))
                        if one.place != nobody { out.name("happensIn"); out.put(one.place) }
                        out.name("participants"); save(one.roles, &out); out.name("serial"); out.put(one.serial); out.name("startSecond"); out.put(one.start)
                    }
                }
            }
        case "Calendar":
            out.record { out in
                out.name("held")
                out.list(calendar.sorted { ($0.key.happening, $0.key.place, $0.key.who, $0.key.with) < ($1.key.happening, $1.key.place, $1.key.who, $1.key.with) }) { out, one in
                    out.record { out in
                        out.name("happening"); out.put(name(one.key.happening)); out.name("heldDay"); out.put(written(day: one.value))
                        if one.key.who != nobody { out.name("heldFor"); out.put(one.key.who) }
                        if one.key.place != nobody { out.name("heldIn"); out.put(one.key.place) }
                        if one.key.with != nobody { out.name("heldWith"); out.put(one.key.with) }
                    }
                }
            }
        case "AfterEffects":
            out.record { out in
                out.name("afterEffects")
                out.list(afterEffects.sorted { $0.serial < $1.serial }) { out, one in
                    out.record { out in
                        out.name("action"); out.put(name(one.action)); out.name("dimensionsUsed"); save(one.dimensions, &out); out.name("endSecond"); out.put(one.end); out.name("level"); out.put(one.level)
                        out.name("participants"); save(one.roles, &out); out.name("receiver"); out.put(one.receiver); out.name("serial"); out.put(one.serial); out.name("signal"); out.put(name(rules.signals[one.signal]))
                    }
                }
            }
        case "Occurrences":
            out.record { out in
                out.name("occurrences")
                out.list(occurrences.items.sorted { $0.serial < $1.serial }) { out, one in
                    out.record { out in
                        out.name("event"); out.put(name(one.event))
                        if one.place != nobody { out.name("happensIn"); out.put(one.place) }
                        out.name("outcome"); out.put(one.outcome.rawValue); out.name("participants"); save(one.roles, &out); out.name("second"); out.put(one.second); out.name("serial"); out.put(one.serial)
                        if let standings = one.standings { out.name("standings"); save(standings, &out) }
                        if let start = one.start { out.name("startSecond"); out.put(start) }
                    }
                }
            }
        case "Visits":
            var whole: [String: JSON] = ["visits": .list(visits.map(\.saved))]
            if let playing {
                var one = Written(); save(playing.activity, &one)
                var r = ((try? JSON(reading: one.bytes)) ?? .null).record; r["visitKey"] = .text(playing.visit); r["eventNumber"] = .int(playing.event)
                whole["playing"] = .record(r)
            }
            out.put(.record(whole))
        default: saveKept(component, kept, &out)
        }
    }

    // ---- Pieces ----

    private func save(_ roles: Roles, _ out: inout Written) {
        out.record { out in
            if roles.doer != nobody { out.name("doer"); out.put(roles.doer) }
            if roles.other != nobody { out.name("other"); out.put(roles.other) }
            if roles.place != nobody { out.name("place"); out.put(roles.place) }
            if roles.rivals != none { out.name("rivals"); out.list(contests[roles.rivals]) { $0.put($1) } }
            if roles.thing != nobody { out.name("thing"); out.put(roles.thing) }
            if roles.tool != nobody { out.name("tool"); out.put(roles.tool) }
        }
    }
    private func save(_ used: Dimensions, _ out: inout Written) {
        out.list(rules.dimensions.indices.filter { used & 1 << UInt64($0) != 0 }) { $0.put(self.name(self.rules.dimensions[$1].def)) }
    }
    private func save(_ standings: [Standing], _ out: inout Written) {
        out.list(standings.sorted { $0.rank < $1.rank }) { out, one in out.record { $0.name("contestant"); $0.put(one.who); $0.name("rank"); $0.put(one.rank) } }
    }
    private func save(_ at: Where, _ out: inout Written) {
        out.record { out in
            switch at {
            case .nowhere: break
            case .inPlace(let p): out.name("whereabouts"); out.record { $0.name("inPlace"); $0.put(p) }
            case .inside(let t): out.name("whereabouts"); out.record { $0.name("insideThing"); $0.put(t) }
            case .heldBy(let h): out.name("whereabouts"); out.record { $0.name("heldBy"); $0.put(h) }
            }
        }
    }
    private func save(_ one: Activity, _ out: inout Written) {
        out.record { out in
            out.name("action"); out.put(name(one.action)); out.name("endSecond"); out.put(one.end)
            if one.firstAfter != none { out.name("firstAfter"); out.put(name(one.firstAfter)) }
            if let howWell = one.howWell { out.name("howWell"); out.put(howWell) }
            out.name("participants"); save(one.roles, &out); out.name("serial"); out.put(one.serial)
            if one.sign != none { out.name("sign"); out.put(name(one.sign)) }
            if one.signer != nobody { out.name("signer"); out.put(one.signer) }
            out.name("startSecond"); out.put(one.start)
        }
    }
    private func save(_ one: Intent?, _ out: inout Written) {
        out.record { out in
            guard let one else { return }
            out.name("currentIntent")
            out.record { out in
                if one.action != none { out.name("action"); out.put(name(one.action)) }
                if one.firstAfter != none { out.name("firstAfter"); out.put(name(one.firstAfter)) }
                if let howWell = one.howWell { out.name("howWell"); out.put(howWell) }
                out.name("participants"); save(one.roles, &out); out.name("settleSecond"); out.put(one.settles)
                if one.sign != none { out.name("sign"); out.put(name(one.sign)) }
                if one.signer != nobody { out.name("signer"); out.put(one.signer) }
                if one.stopsFirst { out.name("stopsFirst"); out.put(true) }
            }
        }
    }
    /// A table with a level for each definition.
    private func save(_ table: StaticString, _ levels: UnsafeMutablePointer<Double>, _ defs: [Def], _ out: inout Written) {
        out.name(table)
        out.record { out in for (i, def) in defs.enumerated() where !levels[i].isNaN { out.name(name(def)); out.put(levels[i]) } }
    }
    private func save(_ c: Cue, _ out: inout Written) { if isSomebody(c) { out.put(c) } else { out.put(name(c - firstOfDefinitions)) } }

    private func save(_ one: Experience, _ out: inout Written) {
        out.record { out in
            out.name("did")
            out.list(one.did.sorted { ($0.influence, $0.by) < ($1.influence, $1.by) }) { out, felt in
                out.record { out in
                    out.name("amount"); out.put(felt.amount); out.name("dimensionsUsed"); save(felt.dimensions, &out)
                    if felt.by != nobody { out.name("feltBy"); out.put(felt.by) }
                    out.name("influence"); out.put(name(felt.influence)); out.name("state"); out.put(name(rules.states[felt.state].def))
                }
            }
            out.name("event"); out.put(name(one.event))
            if one.place != nobody { out.name("happensIn"); out.put(one.place) }
            out.name("how"); out.put(one.lived ? "Lived" : "Watched"); out.name("lastedSeconds"); out.put(one.lasted); out.name("participants"); save(one.roles, &out)
            if one.partner != nobody { out.name("partner"); out.put(one.partner) }
            out.name("serial"); out.put(one.serial)
            if let standings = one.standings { out.name("standings"); save(standings, &out) }
            out.name("startSecond"); out.put(one.start)
        }
    }

    private func save(_ set: GeneSet, _ out: inout Written) {
        out.record { out in
            out.name("blocks")
            out.list(set.blocks) { out, block in
                out.record { out in
                    out.name("alleles")
                    out.list(block.alleles) { out, a in
                        out.record { out in out.name("address"); out.put(a.address); if let from = a.copiedFrom { out.name("copiedFrom"); out.put(from) }; out.name("gene"); out.put(name(a.gene)); out.name("level"); out.put(a.level) }
                    }
                    out.name("block"); out.put(name(block.def)); out.name("sprouts")
                    out.list(block.sprouts) { out, s in
                        out.record { out in
                            out.name("address"); out.put(s.address)
                            if let along = s.along { out.name("along"); out.put(along) }
                            if let around = s.around { out.name("around"); out.put(around) }
                            if let from = s.copiedFrom { out.name("copiedFrom"); out.put(from) }
                            if s.copiedFromBlock != none { out.name("copiedFromBlock"); out.put(name(s.copiedFromBlock)) }
                            out.name("inheritedLevels")
                            out.list(s.levels) { out, l in out.record { $0.name("level"); $0.put(l.level); $0.name("quality"); $0.put(name(l.quality)); if let starts = l.starts { $0.name("startingLevel"); $0.put(starts) } } }
                            out.name("leaning"); out.put(s.leaning)
                            if let mirrored = s.mirrored { out.name("mirrored"); out.put(mirrored) }
                            if s.region != none { out.name("onRegion"); out.put(name(s.region)) }
                            if let on = s.on { out.name("onSprout"); out.put(on) }
                            if let rolled = s.rolled { out.name("rolled"); out.put(rolled) }
                            out.name("turned"); out.put(s.turned)
                        }
                    }
                    if let unknowns = block.unknowns { out.name("unknowns"); out.put(.list(unknowns)) }
                }
            }
            if let unknowns = set.unknowns { out.name("unknowns"); out.put(.list(unknowns)) }
        }
    }

    /// One component of somebody, as a save has it.
    func component(_ name: String, of one: Entity) -> JSON { var out = Written(); save(name, one, &out); return (try? JSON(reading: out.bytes)) ?? .null }

    // ---- Everybody's ----

    private func save(_ component: String, _ one: Entity, _ out: inout Written) {
        switch component {
        case "Identity" where one.sort != .stranger:
            let key = one.sort == .home ? (one as! Home).key : (one as! Creature).key
            out.record { if let key { $0.name("key"); $0.put(key) } }
        case "Whereabouts" where one.sort != .stranger: save(whereabouts(one.id), &out)
        case "StateLevels" where one.sort.rawValue <= Entity.Sort.place.rawValue: out.record { save("stateLevels", (one as! Receptive).states, rules.states.all.map(\.def), &$0) }
        case "Exposures" where one.sort.rawValue <= Entity.Sort.place.rawValue:
            out.record { out in
                out.name("exposures")
                out.list((one as! Receptive).exposures) { out, e in
                    out.record { out in
                        out.name("dimensionsUsed"); save(e.dimensions, &out); out.name("emitter"); out.put(name(e.emitter)); out.name("level"); out.put(e.level)
                        out.name("participants"); save(e.roles, &out); out.name("signal"); out.put(name(rules.signals[e.signal])); out.name("source"); out.put(e.source)
                    }
                }
            }
        case "CurrentIntent": save((one as? Creature)?.intent ?? (one as? Caretaker)?.intent, &out)
        case "CurrentActivity": out.record { out in if let doing = (one as? Creature)?.doing ?? (one as? Caretaker)?.doing { out.name("currentActivity"); save(doing, &out) } }
        default:
            switch one.sort {
            case .creature: save(component, one as! Creature, &out)
            case .thing:
                let t = one as! Thing
                switch component {
                case "ThingKind": out.record { $0.name("thingKind"); $0.put(name(t.kind)) }
                case "Gone": out.record { if let gone = t.gone { $0.name("goneSecond"); $0.put(gone) } }
                default: saveKept(component, one.kept, &out)
                }
            case .place:
                let p = one as! Place
                switch component {
                case "PlaceKind": out.record { $0.name("placeKind"); $0.put(name(p.kind)) }
                case "PartOfHome": out.record { $0.name("home"); $0.put(p.home) }
                case "Crowd": out.record { if let eggs = p.crowd.eggs { $0.name("crowdEggs"); $0.put(eggs) }; if let hatched = p.crowd.hatched { $0.name("crowdHatched"); $0.put(hatched) } }
                default: saveKept(component, one.kept, &out)
                }
            case .caretaker:
                if component == "Presence" { out.record { if let came = (one as! Caretaker).came { $0.name("cameSecond"); $0.put(came) } } } else if component == "Emergencies" { out.record { out in out.name("emergencies"); out.list((one as! Caretaker).emergencies.sorted { $0.serial < $1.serial }) { save($1, &$0) } } } else { saveKept(component, one.kept, &out) }
            case .home:
                let h = one as! Home
                switch component {
                case "HomeKind": out.record { $0.name("homeKind"); $0.put(name(h.kind)) }
                case "HomePolicy": out.record { if h.policy != none { $0.name("follows"); $0.put(name(h.policy)) } }
                default: saveKept(component, one.kept, &out)
                }
            case .stranger: saveKept(component, one.kept, &out)
            }
        }
    }

    private func save(_ component: String, _ c: Creature, _ out: inout Written) {
        let width = rules.channels.count, ways = rules.directions.count
        func part(_ p: Frame.Part, _ out: inout Written, _ middle: (inout Written) -> Void, _ after: (inout Written) -> Void = { _ in }) {
            out.name("address"); out.put(p.address); out.name("block"); out.put(name(p.block)); middle(&out); out.name("onSide"); out.put(p.side); after(&out)
        }
        switch component {
        case "Pethood": out.record { if let isPet = c.isPet { $0.name("isPet"); $0.put(isPet) } }
        case "PetName": out.record { if let name = c.name { $0.name("petName"); $0.put(name) } }
        case "Lineage":
            out.record { out in
                if !c.descent.isNull { out.name("descent"); out.put(c.descent) }
                if let disputed = c.disputed { out.name("disputed"); out.put(disputed) }
                if let origin = c.origin { out.name("geneticOrigin"); out.put(origin) }
                if c.line != none { out.name("ofLine"); out.put(name(c.line)) }
            }
        case "CreatureKind": out.record { $0.name("species"); $0.put(name(c.kind)) }
        case "Beginning": out.record { if let began = c.began { $0.name("beganSecond"); $0.put(began) } }
        case "Hatching": out.record { if let hatched = c.hatched { $0.name("hatchedSecond"); $0.put(hatched) }; if let day = c.hatchedDay { $0.name("localDay"); $0.put(written(day: day)) } }
        case "Genome":
            out.record { out in
                if let first = c.genome?.sets[0] { out.name("firstSet"); save(first, &out) }
                if let second = c.genome?.sets[1] { out.name("secondSet"); save(second, &out) }
            }
        case "TraitLevels": out.record { save("traitLevels", c.traits, rules.traits.all.map(\.def), &$0) }
        case "CommittedTraits": out.record { out in
                out.name("committedTraitLevels")
                out.record { out in for t in rules.traits.indices where !c.committedTraits.isEmpty && !c.committedTraits[t].isNaN { out.name(name(rules.traits[t].def)); out.put(c.committedTraits[t]) } }
            }
        case "Scaffolds":
            out.record { out in
                if c.core != none { out.name("core"); out.put(name(c.core)) }
                out.name("scaffolds")
                out.list(c.scaffolds) { out, one in out.record { $0.name("block"); $0.put(name(one.block)); $0.name("grownFrom"); $0.put(one.from.rawValue) } }
            }
        case "Body":
            out.record { out in
                out.name("bodyParts")
                out.list(c.body.map { Array($0.frame.parts.enumerated()) } ?? []) { out, each in
                    let (i, p) = each, body = c.body!
                    out.record { out in
                        out.name("address"); out.put(p.address)
                        if let along = p.along { out.name("along"); out.put(along) }
                        if let around = p.around { out.name("around"); out.put(around) }
                        out.name("block"); out.put(name(p.block)); out.name("evidence")
                        out.list((0..<ways).filter { !body.evidence[i * ways + $0].isNaN }) { out, d in out.record { $0.name("direction"); $0.put(name(rules.directions[d].def)); $0.name("gathered"); $0.put(body.evidence[i * ways + d]) } }
                        out.name("leaning"); out.put(p.leaning); out.name("measures")
                        out.list((0..<width).filter { !body.measures[i * width + $0].isNaN }) { out, m in out.record { $0.name("channel"); $0.put(name(rules.channels[m].def)); $0.name("level"); $0.put(body.measures[i * width + m]) } }
                        if p.region != none { out.name("onRegion"); out.put(name(p.region)) }
                        out.name("onSide"); out.put(p.side)
                        if let on = p.on { out.name("onSprout"); out.put(on) }
                        if let rolled = p.rolled { out.name("rolled"); out.put(rolled) }
                        out.name("turned"); out.put(p.turned)
                    }
                }
            }
        case "CommittedBody":
            let parts = c.body?.frame.parts ?? [], settled = c.committed
            out.record { out in
                out.name("committedDirections")
                out.list(settled.directions.indices.filter { settled.directions[$0] != none }) { out, i in out.record { out in part(parts[i], &out, { $0.name("direction"); $0.put(self.name(self.rules.directions[settled.directions[i]].def)) }) } }
                out.name("committedJoins")
                out.list(settled.joins) { out, j in
                    let other = parts[j.other]
                    out.record { out in part(parts[j.one], &out, { $0.name("joinedAddress"); $0.put(other.address); $0.name("joinedBlock"); $0.put(self.name(other.block)); $0.name("joinedSide"); $0.put(other.side) }) }
                }
                out.name("committedMeasures")
                out.list(settled.measures.indices.filter { !settled.measures[$0].isNaN }) { out, at in
                    out.record { out in
                        part(parts[at / width], &out, { $0.name("channel"); $0.put(self.name(self.rules.channels[at % width].def)); $0.name("level"); $0.put(settled.measures[at]) }, { $0.name("suppressed"); $0.put(settled.suppressed[at]) })
                    }
                }
            }
        case "PushEffects":
            out.record { out in
                out.name("pushEffects")
                out.list(c.effects.sorted { ($0.influence, $0.source) < ($1.influence, $1.source) }) { out, one in
                    out.record { out in
                        out.name("amount"); out.put(one.amount); out.name("dimensionsUsed"); save(one.dimensions, &out); out.name("influence"); out.put(name(one.influence))
                        if one.source != nobody { out.name("source"); out.put(one.source) }
                        out.name("state"); out.put(name(rules.states[one.state].def))
                    }
                }
            }
        case "Impressions":
            out.record { out in
                out.name("impressions")
                out.list(c.row.pointee.known.all.items.sorted { $0.isBefore($1) }) { out, one in
                    out.record { out in
                        out.name("asPartner"); out.put(one.asPartner); out.name("badFading"); out.put(one.badFading); out.name("badLasting"); out.put(one.badLasting); out.name("cue"); save(one.cue, &out)
                        out.name("dimension"); out.put(name(rules.dimensions[one.dimension].def)); out.name("goodFading"); out.put(one.goodFading); out.name("goodLasting"); out.put(one.goodLasting)
                        out.name("how"); out.put(one.lived ? "Lived" : "Watched"); out.name("lastSecond"); out.put(one.last)
                        if one.sign != none { out.name("sign"); out.put(name(one.sign)) }
                        if one.signer != nobody { out.name("signer"); out.put(one.signer) }
                    }
                }
            }
        case "Experiences":
            out.record { out in
                out.name("firstExperiences"); out.list(c.first.sorted { $0.event < $1.event }) { save($1, &$0) }
                out.name("lateExperiences"); out.list(c.late.line.items.sorted { $0.serial < $1.serial }) { save($1, &$0) }
                out.name("sharedExperiences"); out.list(c.shared.sorted { $0.serial < $1.serial }) { save($1, &$0) }
            }
        case "Relations":
            out.record { out in
                out.name("relations")
                out.list(c.relations) { out, two in
                    out.record { out in
                        out.name("apartSecond"); out.put(two.apart)
                        if let turns = two.turns { out.name("bondTurns"); out.put(turns) }
                        if let bonds = two.bonds { out.name("bonds"); out.list(bonds) { out, b in out.record { if let ended = b.ended { $0.name("endedSecond"); $0.put(ended) }; $0.name("startSecond"); $0.put(b.start) } } }
                        if let day = two.day { out.name("localDay"); out.put(written(day: day)) }
                        out.name("metSecond"); out.put(two.met); out.name("togetherSecond"); out.put(two.together)
                        if let visits = two.visits { out.name("visitHours"); out.list(visits) { out, v in out.record { $0.name("awaited"); $0.put(v.awaited); $0.name("hour"); $0.put(v.hour); $0.name("lastSecond"); $0.put(v.last) } } }
                        out.name("withWhom"); out.put(two.whom)
                    }
                }
            }
        case "Traces":
            out.record { out in
                out.name("traces")
                out.list(c.traces.sorted { ($0.dimension, $0.source) < ($1.dimension, $1.source) }) { out, one in
                    out.record { out in
                        if one.action != none { out.name("action"); out.put(name(one.action)) }
                        out.name("badOutcome"); out.put(one.bad); if one.came { out.name("cameOfIt"); out.put(true) }; out.name("cues"); out.list(one.cues) { save($1, &$0) }
                        out.name("dimension"); out.put(name(rules.dimensions[one.dimension].def)); out.name("dose"); out.put(one.dose); out.name("firstSecond"); out.put(one.first); out.name("lastSecond"); out.put(one.last)
                        if one.partner != nobody { out.name("partner"); out.put(one.partner) }
                        if one.sign != none { out.name("sign"); out.put(name(one.sign)) }
                        if one.signal != none { out.name("signal"); out.put(name(rules.signals[one.signal])) }
                        if one.signer != nobody { out.name("signer"); out.put(one.signer) }
                        out.name("source"); out.put(one.source)
                    }
                }
            }
        case "Sightings":
            out.record { out in
                out.name("sightings")
                out.list(c.seen.map { ($0, true) } + c.sightings.map { ($0, false) }) { out, each in
                    let (one, isSomebody) = each
                    out.record { $0.name("lastSecond"); $0.put(one.last); $0.name("seenIn"); $0.put(one.place); $0.name(isSomebody ? "seenSomeone" : "seenThing"); $0.put(one.what) }
                }
            }
        case "Familiarity":
            out.record { out in
                out.name("familiarity")
                out.list(c.row.pointee.familiar.all.items.sorted { $0.cue < $1.cue }) { out, one in out.record { $0.name("familiarWith"); save(one.cue, &$0); $0.name("known"); $0.put(one.known); $0.name("lastSecond"); $0.put(one.last) } }
            }
        case "Weariness":
            out.record { out in
                let some = rules.events.indices.filter { !c.weary.isEmpty && !c.weary[$0].isNaN }
                out.name("wearinessLevels"); out.record { out in for a in some { out.name(name(rules.events[a])); out.put(c.weary[a]) } }
                out.name("wearinessSeconds"); out.record { out in for a in some { out.name(name(rules.events[a])); out.put(c.wearySince[a]) } }
            }
        case "Customs":
            out.record { out in
                out.name("customs")
                out.list(c.customs) { out, one in out.record { $0.name("action"); $0.put(self.name(one.action)); $0.name("after"); $0.put(self.name(one.after)); $0.name("customLevel"); $0.put(one.level) } }
            }
        case "Ailments":
            out.record { out in
                out.name("ailments")
                out.list(c.ailments) { out, one in
                    out.record { out in
                        if let ended = one.ended { out.name("endedSecond"); out.put(ended) }
                        out.name("illness"); out.put(name(one.illness)); out.name("onsetSecond"); out.put(one.onset)
                        if let saw = one.saw { out.name("playerSawSecond"); out.put(saw) }
                        out.name("serial"); out.put(one.serial)
                    }
                }
            }
        case "LastDays": out.record { if let near = c.near { $0.name("nearSecond"); $0.put(near) }; if let seen = c.nearSeen { $0.name("nearSeenSecond"); $0.put(seen) } }
        case "Death":
            out.record { out in
                guard let death = c.death else { return }
                out.name("death")
                out.record { out in
                    if let of = death.of { out.name("diedOf"); out.put(of) }
                    if let day = death.day { out.name("localDay"); out.put(written(day: day)) }
                    if death.ofOldAge { out.name("ofOldAge"); out.put(true) }
                    out.name("second"); out.put(death.second)
                }
            }
        default: saveKept(component, c.kept, &out)
        }
    }
}

extension Stepper {
    /// All of it, in one form only: the same world always gives the same.
    public var text: [UInt8] { world.text }
}
