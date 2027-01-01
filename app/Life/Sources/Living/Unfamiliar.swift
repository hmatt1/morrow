// SIMULATION.md section 14: what becomes of a living pet when the rules around it change. Python hasn't built that yet, so nothing here has a
// counterpart there. Nothing of it does anything as long as a save and the rules know the same.
//
// As a save is read, before any system runs:
// - what this version lacks the words for goes whole into the `Unfamiliar` of whoever has it, with where it was, and comes back as soon as a version
//   knows the word. So a save that was opened by another version has lost nothing;
// - whoever or whatever is itself of an unknown kind waits, whole: no system runs for it;
// - what an older save didn't have yet is filled in (`World.init(loading:)`);
// - whoever has no level yet for something that applies to it gets one (`catchUp`), when the save was made under other rules than these.

/// What the schema says of the fields of components and records, as far as it takes to find what is unknown.
struct Familiar {
    private let book: Book
    /// Fields that hold the name of a definition, wherever they are.
    private let names: Set<String>
    /// By the name of a field the component it is in.
    private let componentOf: [String: String]

    init(_ book: Book) {
        self.book = book
        var names: Set<String> = [], componentOf: [String: String] = [:]
        for (className, c) in book.classes {
            for (field, f) in c["fields"].record {
                if f["kind"].text == "reference" { names.insert(field) }
                if c["root"].text == "Component" { componentOf[field] = className }
            }
        }
        self.names = names; self.componentOf = componentOf
    }

    /// The first name in something that nobody knows here. Where an entity or a definition can be, an entity is a number.
    private func unknown(in value: JSON, _ field: String = "") -> String? {
        switch value {
        case .text(let name): return names.contains(field) && book.find(name) == nil ? name : nil
        case .list(let all): for one in all { if let found = unknown(in: one, field) { return found } }; return nil
        case .record(let r): for name in r.keys.sorted(by: before) { if let found = unknown(in: r[name]!, name) { return found } }; return nil
        default: return nil
        }
    }

    /// What one entity has, by component, with everything unknown put aside. Nothing, if it is itself of a kind that nobody knows.
    func sift(_ had: [String: JSON], version: Int) -> [String: JSON]? {
        var has = had
        var aside: [JSON] = []
        func put(_ name: String, in place: String?, _ content: JSON) {
            var text = Written()
            text.put(content)
            var one: [String: JSON] = ["unknownName": .text(name), "content": .text(String(decoding: text.bytes, as: UTF8.self)), "rulesVersion": .int(version)]
            if let place { one["unknownIn"] = .text(place) }
            aside.append(.record(one))
        }
        // First what was put aside once and is known by now goes back to where it was.
        for one in had["Unfamiliar"]?["unknowns"].list ?? [] {
            guard let name = one["unknownName"].text, let text = one["content"].text, let content = try? JSON(reading: Array(text.utf8)) else { aside.append(one); continue }
            guard let place = one["unknownIn"].text else {
                if book.classes[name] == nil { aside.append(one) } else { has[name] = content }
                continue
            }
            guard book.find(name) != nil, let component = componentOf[place], let f = book.classes[component]?["fields"][place] else { aside.append(one); continue }
            var fields = has[component]?.record ?? [:]
            if !f["keyedBy"].isNull { var table = fields[place]?.record ?? [:]; table[name] = content; fields[place] = .record(table) } else if f["many"].flag ?? false { fields[place] = .list((fields[place]?.list ?? []) + [content]) } else { fields[place] = content }
            has[component] = .record(fields)
        }
        // Then whatever names something unknown, by level, by record, or whole.
        for (component, value) in has.sorted(by: { before($0.key, $1.key) }) where component != "Unfamiliar" {
            guard let c = book.classes[component] else { put(component, in: nil, value); has[component] = nil; continue }
            var fields = value.record
            for (field, held) in value.record.sorted(by: { before($0.key, $1.key) }) {
                let f = c["fields"][field]
                if !f["keyedBy"].isNull {
                    let table = held.record, strange = table.keys.filter { book.find($0) == nil }.sorted(by: before)
                    if strange.isEmpty { continue }
                    for name in strange { put(name, in: field, table[name]!) }
                    fields[field] = .record(table.filter { book.find($0.key) != nil })
                } else if f["kind"].text == "nested", let name = unknown(in: held, field) {
                    // A body and a genome are only read together with everything in them, and travel as they are.
                    if ["Genome", "Body", "CommittedBody", "Scaffolds"].contains(component) { return nil }
                    if f["many"].flag ?? false {
                        for one in held.list { if let name = unknown(in: one, field) { put(name, in: field, one) } }
                        fields[field] = .list(held.list.filter { unknown(in: $0, field) == nil })
                    } else { put(name, in: field, held); fields[field] = nil }
                } else if unknown(in: held, field) != nil { return nil }
            }
            has[component] = .record(fields)
        }
        has["Unfamiliar"] = aside.isEmpty ? nil : .record(["unknowns": .list(aside)])
        return has
    }
}

extension JSON {
    /// The same with other names, also where a name is what something is found by.
    func renamed(_ names: [String: String]) -> JSON {
        if names.isEmpty { return self }
        switch self {
        case .text(let t): return names[t].map(JSON.text) ?? self
        case .list(let l): return .list(l.map { $0.renamed(names) })
        case .record(let r): return .record(Dictionary(r.map { (names[$0.key] ?? $0.key, $0.value.renamed(names)) }) { first, _ in first })
        default: return self
        }
    }
}

extension World {
    /// Gives whoever and whatever lives already what newer rules add. A gene, a block or a channel it doesn't get, because it isn't in its genome.
    func catchUp() {
        guard let now else { return }
        for c in living where !c.isNew {
            let species = rules.species(c.kind)
            for (s, level) in rules.startingStates(species, c.phase).enumerated() where c.states[s].isNaN && !level.isNaN { c.states[s] = level }
            for (t, level) in rules.startingTraits(species).enumerated() where c.traits[t].isNaN && !level.isNaN { c.traits[t] = grownByGenes(c, t, level, now) }
        }
        for one in (there as [Receptive]) + (places as [Receptive]) {
            for i in rules.kind(one.kind).starts { let start = rules.starts[i]; if one.states[start.state].isNaN { one.states[start.state] = start.level } }
        }
    }

    /// Where a trait begins for somebody who lived before it was there: at its start, and if its window has closed already, at the level that its
    /// genes alone would have grown it to over that window, looked at hour by hour.
    private func grownByGenes(_ c: Creature, _ trait: Int, _ start: Double, _ now: Int) -> Double {
        let e = rules.traits[trait], w = rules.windows[e.window]
        guard let began = w.since == .hatching ? c.hatched : c.began, let closes = w.closes, now - began >= secondsIn(closes) else { return start }
        let look = Look(self, [], now)
        var force = 0.0, level = start
        for i in rules.onTraits.steady(c.phase) where rules.influences[i].effect == trait && rules.influences[i].cause.sort == .gene {
            let one = rules.influences[i], gene = look.quantity(c.id, one.cause)
            if !gene.isNaN && one.tests.isEmpty { force += one.rate * one.curve(gene) * look.product(one.factors, c.id) }
        }
        for age in stride(from: secondsIn(w.opens / Double(day)), to: secondsIn(closes), by: hour) {
            let seconds = Double(min(hour, secondsIn(closes) - age)), open = rules.plasticity(e.window, Double(age) + seconds / 2.0)
            level = clamp(e.half.isNaN ? level + force * open * seconds : move(level, e.rest, e.half, force * open, seconds, exp2(-seconds / e.half)))
        }
        if w.locks { c.committedTraits[trait] = level }
        return level
    }
}
