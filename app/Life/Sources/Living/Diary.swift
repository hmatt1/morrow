// simulation/diary.py: what happened to a pet on a day and how that showed, in a few plain words.
//
// It is made from what took place, from what could be seen on the pet while it did, and from how old it is. It never says a number and never asks
// what a pet expects of anybody. What it says is in a file (`Texts`). It only looks: a life is the same with a diary and without. Unlike Python's
// it can be saved, because an app is closed every few minutes.

/// What the diary says, as `tools/export_rules.py` writes it from `simulation/data/texts.json`.
public struct Texts: Sendable {
    let all: JSON
    /// From until which hour on it is what part of the day.
    let parts: [(until: Double, name: String)]
    /// What is looked at to find out what is only true of one (Marks.swift), in its order.
    let marks: [JSON]
    public init(reading bytes: [UInt8]) throws {
        all = try JSON(reading: bytes)
        parts = all["parts"].list.map { ($0.list.first?.number ?? 24, $0.list.last?.text ?? "") }
        marks = all["marks"].list.filter { $0["name"].text != nil }
        guard !parts.isEmpty, !all["did"].record.isEmpty else { throw Unreadable("these are no words for a diary") }
    }
    func options(_ group: String, _ name: String) -> [String]? { let found = all[group][name]; return found.isNull ? nil : found.texts }
}

/// How often something was, in the order in which each first came.
private struct Tally {
    var all: [(name: String, count: Int)] = []
    mutating func add(_ name: String, _ count: Int = 1) { if let i = all.firstIndex(where: { $0.name == name }) { all[i].count += count } else { all.append((name, count)) } }
    subscript(_ name: String) -> Int { all.first { $0.name == name }?.count ?? 0 }
    /// The most first, and of equals the one that came first.
    var mostFirst: [(name: String, count: Int)] { all.enumerated().sorted { $0.element.count != $1.element.count ? $0.element.count > $1.element.count : $0.offset < $1.offset }.map(\.element) }
    var saved: JSON { .list(all.map { .list([.text($0.name), .int($0.count)]) }) }
    init() {}
    init(_ saved: JSON) { all = saved.list.compactMap { one in one.list.count == 2 ? (one.list[0].text ?? "", one.list[1].int ?? 0) : nil } }
}

public final class Diary {
    /// One line of a day.
    public struct Line: Sendable, Equatable {
        /// The second of its world it tells of, and what took place then, by the ontology's name, if it was one thing.
        public var second: Int; public var event: String?; public var place: String?
        /// The part of the day, where that is another than in the line before, and what is said.
        public var part: String?; public var says: String
        /// There are no words for it, and so it says what the ontology says to whoever builds. Nobody who plays is to read that.
        public var isSummary = false
        /// As it is written in the diary.
        public var text: String { part.map { "\($0): \(says)" } ?? says }
    }
    public struct Day: Sendable, Equatable {
        /// The local day, as 2026-04-01.
        public var date: String, lines: [Line]
    }
    public private(set) var days: [Day] = []
    public let pet: Int

    private static let seenFrom = 0.35  // a gesture that is less than this isn't plain to see
    private static let worthTelling = 1.0
    private static let noticedFrom = 0.12  // how far something has to change, while it can be seen, for somebody to notice

    /// Something that took place today and is worth a thought. Levels are those of `visible`, and not a number where it has no such state.
    private struct Event {
        var serial: EntityID; var event: String; var outcome: Outcome; var doer: EntityID; var other: EntityID; var start: Int?; var second: Int; var thing: String?; var place: String?
        var isHappening: Bool, new: Bool, before: [Double], after: [Double]
        var sort: String { event + (outcome == .completed || outcome == .interrupted ? "+" : "-") }
    }
    private unowned let life: Stepper
    private let rules: Rules, most: Int, visible: [Int]
    let texts: Texts
    private var events: [Event] = [], signs: [(second: Int, text: String)] = []
    private var noted: [EntityID] = [], began: [EntityID: [Double]] = [:]
    private var showed = Tally(), ever: [String: Int] = [:], did = Tally(), slept = Tally(), tricks = Tally(), usual: [String: Double] = [:]
    private var said: [String] = [], ailing: Set<String> = [], told: Set<String> = [], stage: String?, company = false
    /// Which caretakers are there, and since when; how often somebody has come whom it was waiting for; and today's looking out for them.
    private var there: [EntityID: Int] = [:], welcomes = 0, waited: [(second: Int, place: String?)] = []
    /// By what it did: who gave the sign that was an answer to. And where it slept lately.
    private var answered: [EntityID: EntityID] = [:], bed: String?
    /// By what it did as well: the tap that was an answer to, if it was one.
    private var tapped: [EntityID: String] = [:]
    /// The happenings of which something has got to it, by serial.
    private var reached: Set<EntityID> = []
    /// Whether it began with an egg.
    private var wasEgg = false
    private(set) var day = 0
    private var last = 0
    /// What is only true of this one, and how often a week it does what, by the last few weeks.
    var marks = Marks()
    private var lately: [String: Double] = [:]
    /// How often a week anybody does that in the country this world began in.
    private lazy var ordinary: [String: Double] = world.homes.first.map { texts.all["ordinary"][name($0.kind)].record.compactMapValues(\.number) } ?? [:]

    // It looks after every boundary, and hardly ever is there anything new. What tells it so isn't saved: then it looks once more, and finds the same.
    /// The names of what can be seen, and what it could still become and hasn't been told of yet.
    private lazy var shows = visible.map { name(rules.states[$0].def) }
    private lazy var becomes: [(trait: Int, isHigh: Bool, key: String, text: String)] = rules.traits.indices.flatMap { t in
        let e = rules.book[rules.traits[t].def], name = name(rules.traits[t].def)
        return [(true, e["playerSees"].text ?? e["playerSeesHigh"].text), (false, e["playerSeesLow"].text)].compactMap { isHigh, text in text.flatMap { $0.isEmpty ? nil : (trait: t, isHigh: isHigh, key: "\(name) \(isHigh ? "high" : "low")", text: $0) } }
    }.filter { !told.contains($0.key) }
    /// The next serial there was, its illnesses, and from which age to which its stage stays what it is.
    private var serials = -1, illnesses: [Ailment] = [], staysFrom = 0, staysUntil = 0

    var world: World { life.world }
    func name(_ d: Def) -> String { rules.book.names[d] }

    public init(_ life: Stepper, of pet: Int, _ texts: Texts, lines: Int = 6) {
        self.life = life; self.pet = pet; self.texts = texts; most = lines; rules = life.rules
        visible = life.rules.states.indices.filter { [states = life.rules.states] in states[$0].visible && states[$0].describes == .creature }
        day = today()
        wasEgg = isEgg
        if wasEgg { signs.append((life.world.now ?? 0, oneOf(texts.all["egg"]["found"].texts, placeNames(kind(of: world.place(of: pet)))))) }
        watch()
    }

    private var isEgg: Bool { world.creature(pet)?.hatched == nil }
    func kind(of id: EntityID) -> String? { let d = world.row(id)?.pointee.kind ?? world.stranger(id)?.kind ?? none; return d == none ? nil : name(d) }
    private func today() -> Int { localDay(world.createdAt, world.offset, world.now ?? 0) }

    // ---- Watching ----

    /// Looks at what there is to see after a boundary.
    func watch() {
        if today() != day { closeDay(); day = today() }
        guard let now = world.now, let c = world.creature(pet) else { return }
        if let death = c.death {
            if told.insert("died").inserted { signs.append((now, oneOf(texts.options("died", death.ofOldAge ? "old" : "ill") ?? []))) }
            return
        }
        for i in visible.indices where c.states[visible[i]] >= Self.seenFrom { showed.add(shows[i], now - last) }
        last = now
        lazy var seen = visible.map { c.states[$0] }
        // Whatever begins takes a serial.
        if serials != world.nextSerial {
            serials = world.nextSerial
            func begins(_ serial: EntityID) { if began[serial] == nil { began[serial] = seen } }
            for a in world.living { if let doing = a.doing { begins(doing.serial); if a === c && doing.sign != none { answered[doing.serial] = doing.signer; tapped[doing.serial] = spot(doing.sign) } } }
            for a in world.caretakers { if let doing = a.doing { begins(doing.serial) }; for one in a.emergencies { begins(one.serial) } }
            for one in world.underWay { begins(one.serial) }
        }
        for one in world.underWay where !reached.contains(one.serial) {
            let emits = rules.happening(one.happening).emits
            if c.exposures.contains(where: { got in got.level > 0.05 && emits.contains { rules.emissions[$0].signal == got.signal } }) { reached.insert(one.serial) }
        }
        for a in world.caretakers { if let since = a.came, there[a.id] != since { there[a.id] = since; somebodyCame(a.id, now); marks.came = now } }
        for one in world.occurrences.items.reversed() {
            if one.second < now { break }
            if noted.contains(one.serial) { continue }
            noted.append(one.serial)
            if noted.count > 400 { noted.removeFirst() }
            takeDown(one, seen)
        }
        lookForMarks(now)
        lookForSigns(c, now)
    }

    private func takeDown(_ one: Occurrence, _ seen: [Double]) {
        let roles = one.roles, before = began.removeValue(forKey: one.serial) ?? seen
        let isHappening = rules.isHappening(one.event), here = world.place(of: pet)
        if isHappening && isEgg { return }  // an egg sees nothing of that
        let isPart = roles.doer == pet || world.isWith(roles, pet), got = reached.remove(one.serial) != nil
        if !isPart && !(isHappening && (one.place == nobody || one.place == here)) { return }
        if isHappening && !isPart && !got && !rules.happening(one.event).emits.isEmpty { return }  // it was somewhere else, or nothing of it got in
        var what = Event(serial: one.serial, event: name(one.event), outcome: one.outcome, doer: roles.doer, other: roles.other, start: one.start, second: one.second, thing: roles.thing == nobody ? nil : kind(of: roles.thing),
                         place: kind(of: roles.place != nobody ? roles.place : one.place), isHappening: isHappening, new: false, before: before, after: seen)
        what.new = ever[what.sort, default: 0] == 0
        ever[what.sort, default: 0] += 1
        // It looks out for somebody.
        if roles.doer == pet && texts.all["looking out"].texts.contains(what.event) { waited.append((what.second, what.place)) }
        events.append(what)
        if what.outcome == .completed || what.outcome == .interrupted {
            count(what.event, what.second, isIts: what.doer == pet, thing: what.thing, place: what.place, part: partOfDay(what.start == nil || what.start == 0 ? what.second : what.start!)) { state in
                felt(what).first { shows[$0.state] == state }?.far ?? 0.0
            }
        }
        company = company || (world.isCaretaker(roles.doer) && one.outcome != .failed)
    }

    /// Whoever it has been looking out for lately has come.
    private func somebodyCame(_ who: EntityID, _ now: Int) {
        guard let last = waited.last(where: { Double(now - $0.second) < 1.5 * Double(hour) }), who == world.caretakers.first?.id else { return }
        // Somebody who is waited for every day has read that often enough.
        welcomes += 1
        if drawn(.number(world.seed), "diary", "waited", .number(now)) < 1.5 / Double(welcomes) { signs.append((now, oneOf(texts.all["together"]["waited and came"].texts, placeNames(last.place)))) }
        waited = []
    }
    func placeNames(_ kind: String?) -> [(String, String)] { let place = called(kind); return [("place", place), ("where", kind.flatMap { texts.all["where"][$0].text } ?? "in " + place)] }

    private func lookForSigns(_ c: Creature, _ now: Int) {
        func warn(_ sign: Def?) -> String { let e = sign.map { rules.book[$0] } ?? .null; return (e["playerSees"].text ?? "") + " " + (e["playerHint"].text ?? "") }
        if c.ailments != illnesses { illnesses = c.ailments; for ailment in c.ailments {
            let key = "\(name(ailment.illness)) \(ailment.onset)"
            if ailment.ended == nil {
                if ailing.insert(key).inserted {
                    let e = rules.illness(ailment.illness).signs.first.map { rules.book[$0] } ?? .null
                    signs.append((now, replaced(texts.all["warned"].text ?? "{sees}", [("sees", e["playerSees"].text ?? "")]) + " " + (e["playerHint"].text ?? "")))
                }
            } else if ailing.remove(key) != nil { signs.append((now, oneOf(texts.all["well_again"].texts))) }
        } }
        if let hatched = c.hatched, now - hatched < staysFrom || now - hatched >= staysUntil {
            (staysFrom, staysUntil) = rules.stays(.hatching, now - hatched)
            for one in rules.stages where one.since == .hatching && now - hatched >= one.starts && now - hatched < one.ends && name(one.def) != stage {
                let first = stage == nil && wasEgg
                stage = name(one.def)
                signs.append((now, oneOf(first ? texts.all["egg"]["hatches"].texts : texts.options("grown", stage!) ?? [rules.book[one.def]["summary"].text ?? ""])))
            }
        }
        if c.near != nil && told.insert("near").inserted { signs.append((now, warn(rules.species(c.kind).oldAge?.signs.first))) }
        // What it has become is told once, when it has plainly gone one way from where everybody starts.
        var any = false
        for one in becomes {
            let far = c.traits[one.trait] - rules.traits[one.trait].starting
            if (one.isHigh ? far : -far) >= 0.2, told.insert(one.key).inserted { signs.append((now, one.text)); any = true }
        }
        if any { becomes.removeAll { told.contains($0.key) } }
    }

    // ---- Writing ----

    /// One of several ways to say something, if possible one that wasn't used lately.
    func sees(_ second: Int, _ text: String) { signs.append((second, text)) }
    func oneOf(_ options: [String], _ names: [(String, String)] = []) -> String {
        guard let first = options.first else { return "" }
        let unused = options.filter { !said.contains($0) }, fresh = unused.isEmpty ? options : unused
        let text = fresh[whole(drawn(.number(world.seed), "diary", .number(world.now ?? 0), .number(said.count), .word(first)) * Double(fresh.count))]
        said.append(text)
        if said.count > 60 { said.removeFirst() }
        return fill(text, names)
    }

    /// The name of a sign, if that is a tap on one of the spots there are.
    func spot(_ sign: Def) -> String? { let name = name(sign); return texts.all["spots"][name].isNull ? nil : name }
    private func name(of id: EntityID) -> String {
        if id == nobody { return "nobody" }
        if world.isCaretaker(id) { return id == world.caretakers.first?.id ? "you" : "somebody else" }
        // A guest is called what it was when it was last here.
        let called = world.creature(id)?.name ?? world.stranger(id)?.nameShown ?? ""
        return called.isEmpty ? id == pet ? "somebody" : "another" : called
    }
    func called(_ kind: String?) -> String {
        guard let kind else { return "something" }
        if let name = texts.all["names"][kind].text, !name.isEmpty { return name }
        return "the " + (kind.split(separator: "_", maxSplits: 1).last.map(String.init) ?? kind).lowercased()
    }
    private func replaced(_ text: String, _ names: [(String, String)]) -> String {
        var text = text
        for (key, value) in names {
            let wanted = "{" + key + "}"
            var out = "", rest = text[...]
            while let at = rest.firstRange(of: wanted) { out += rest[..<at.lowerBound] + value; rest = rest[at.upperBound...] }
            text = out + rest
        }
        return text
    }
    func fill(_ text: String, _ names: [(String, String)], large isFirstLarge: Bool = true) -> String {
        // Whatever a sentence begins with is written large.
        var out = "", large = isFirstLarge
        for letter in replaced(text, (names.first?.0 == "pet" ? [] : [("pet", name(of: pet))]) + names).unicodeScalars {
            let isLetter: Bool
            switch letter.properties.generalCategory { case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: isLetter = true; default: isLetter = false }
            if large && isLetter { out += letter.properties.uppercaseMapping } else { out.unicodeScalars.append(letter) }
            large = letter == "." || letter == "!" || letter == "?" || (large && !isLetter)
        }
        return out
    }

    private func tell(_ what: Event) -> (says: String, isSummary: Bool) {
        let summary = rules.book.find(what.event).flatMap { rules.book[$0]["summary"].text } ?? ""
        if what.isHappening { let all = texts.options("happened", what.event); return (oneOf(all ?? [summary], placeNames(what.place)), all == nil) }
        // Whoever does something is told of as the one who does it, and whoever says no as the one who says it. What two do together is told from its own side.
        let me = what.outcome == .declined && what.other != nobody ? what.other : world.isCaretaker(what.doer) || texts.all["both"].texts.contains(what.event) ? pet : what.doer
        let people = world.caretakers.first?.id ?? -1, whom = what.doer == me ? what.other : what.doer, thing = called(what.thing), isMany = what.thing.map { texts.all["many"].texts.contains($0) } ?? false
        let spot = tapped[what.serial].flatMap { texts.all["spots"][$0].text } ?? "one spot"
        let names = [
            ("pet", name(of: me)), ("other", name(of: whom)), ("has", whom == people ? "have" : "has"), ("is", whom == people ? "are" : "is"), ("others", whom == people ? "your" : "\(name(of: whom))'s"), ("whom", name(of: whom)),
            ("who", what.doer == people ? "you" : "others"), ("whose", what.doer == people ? "your" : "somebody's"), ("thing", thing), ("thing_bare", thing.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false).last.map(String.init) ?? thing),
            ("was", isMany ? "were" : "was"), ("it_can", isMany ? "they can" : "it can"), ("far", called(what.place)),
        ] + placeNames(what.place) + [("spot", spot)]
        let sort = what.outcome == .failed ? "missed" : what.outcome == .declined ? "declined" : "did"
        if sort == "did" && what.doer == pet, let told = asAnAnswer(what, names) { return (told, false) }
        func some(_ name: String) -> [String]? { texts.options(sort, name).flatMap { $0.isEmpty ? nil : $0 } }
        let all = some(what.event) ?? some("any"), again = sort == "did" && !what.new ? texts.all["did before"][what.event].texts : []; var every = (all ?? [summary]) + again
        if me != pet { let named = every.filter { $0.contains("{pet}") }; if !named.isEmpty { every = named } } // a line without a name would be read as being about its own
        let text = oneOf(every, names); if sort == "did" && me == pet { let reaction = reaction(what, names); if !reaction.isEmpty { return ("\(text) \(reaction)", all == nil) } }
        return (text, all == nil)
    }

    /// What it did because somebody raised a hand, if there is something to say of that as its trick.
    private func asAnAnswer(_ what: Event, _ names: [(String, String)]) -> String? {
        guard let signer = answered.removeValue(forKey: what.serial), signer == world.caretakers.first?.id else { return nil }
        let kind = texts.all["together"]["trick \(what.event)"]
        if kind.isNull { return nil }
        tricks.add(what.event)
        return oneOf(kind[tricks[what.event] == 1 ? "first" : "again"].texts, names)
    }

    /// How far each of what can be seen changed meanwhile, where both is known.
    private func felt(_ what: Event) -> [(state: Int, far: Double)] { what.before.indices.compactMap { i in what.before[i].isNaN || what.after[i].isNaN ? nil : (i, what.after[i] - what.before[i]) } }

    /// How it took that, if anything about it changed while it could be seen.
    private func reaction(_ what: Event, _ names: [(String, String)]) -> String {
        var most = Self.noticedFrom, says: [String] = []
        for (state, far) in felt(what) where abs(far) > most { if let options = telling(what, state, far) { most = abs(far); says = options } }
        return oneOf(says, names)
    }
    /// What there is to say of a change in how it is, if that could be seen and is anything to speak of.
    private func telling(_ what: Event, _ state: Int, _ far: Double) -> [String]? {
        let level = max(what.before[state].isNaN ? 0.0 : what.before[state], what.after[state].isNaN ? 0.0 : what.after[state])
        let options = texts.all["felt"][name(rules.states[visible[state]].def)][far > 0 ? "up" : "down"].texts
        return level >= Self.seenFrom && !options.isEmpty ? options : nil
    }

    /// How much something is worth telling: what is new, what is rare, what others had a part in and what it felt.
    private func worth(_ what: Event) -> Double {
        let often = Double(ever[what.sort, default: 0])
        var worth = what.new ? 3.0 : 1.6 / (1.0 + often / 6.0)
        worth += texts.all["weight"][what.event].number ?? 0.0
        if what.doer == pet { worth += 0.8 * itsOwn(what.event) }
        if texts.all["did"][what.event].texts.allSatisfy(said.contains) { worth -= 0.6 }  // everything there is to say about it has been said lately
        if what.other != nobody { worth += 0.5 }
        var most = 0.0
        for (state, far) in felt(what) where telling(what, state, far) != nil { most = max(most, abs(far)) }
        worth += most > Self.noticedFrom ? 2.5 * most : 0.0
        if what.outcome == .failed || what.outcome == .declined { worth *= 0.5 }
        return worth + 0.5 * drawn(.number(world.seed), "diary", .number(what.serial))
    }

    /// How much more than others it does that, in doublings: below 0 when it is less. What others do is known by country.
    private func itsOwn(_ event: String) -> Double {
        guard let usually = ordinary[event], !lately.isEmpty else { return 0.0 }
        return max(-1.0, min(1.5, ln((lately[event, default: 0.0] + 3.0) / (usually + 3.0)) / ln2))
    }

    private func partOfDay(_ second: Int) -> String {
        let into = world.createdAt + world.offset + second, hours = Double(into - floorDivide(into, 86400) * 86400) / Double(hour)
        return texts.parts.first { hours < $0.until }?.name ?? ""
    }

    /// Writes down a day that is over: the few things worth it, in the order they came. A day with little in it is a short one.
    private func closeDay() {
        let now = world.now ?? 0, died = told.contains("died")
        var chosen: [Event] = [], visited: Set<String> = []
        let room = most - min(3, signs.count), least = days.count < 14 ? 2 : 1
        for (_, worth, what) in events.enumerated().map({ ($0.offset, self.worth($0.element), $0.element) }).sorted(by: { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }) {
            if chosen.count >= room || (chosen.count >= least && worth < Self.worthTelling) { break }
            if world.isCaretaker(what.doer) {
                // Of all that somebody did on one visit the best is enough.
                if !visited.insert(partOfDay(what.second)).inserted { continue }
            } else if chosen.contains(where: { $0.event == what.event }) { continue }
            chosen.append(what)
        }
        let midnight = day * 86_400 - world.createdAt - world.offset
        var lines: [(second: Int, event: String?, place: String?, says: String, isSummary: Bool)] = chosen.map { let told = tell($0); return (max(midnight, $0.start == nil || $0.start == 0 ? $0.second : $0.start!), $0.event, $0.place, told.says, told.isSummary) }
        lines += signs.map { ($0.second, nil, nil, $0.text, false) }
        // How it was is only worth a word when that isn't how it usually is.
        let unusual = showed.all.filter { $0.count >= 3 * hour }.map { (name: $0.name, by: Double($0.count) / (Double(hour) + usual[$0.name, default: 0.0])) }
        if let first = unusual.enumerated().min(by: { $0.element.by != $1.element.by ? $0.element.by > $1.element.by : $0.offset < $1.offset })?.element, first.by > 1.6, lines.count < most, !died, let options = texts.options("shows", first.name) {
            lines.append((now, nil, nil, oneOf(options), false))
        }
        for name in Set(usual.keys).union(showed.all.map(\.name)) { usual[name] = 0.8 * usual[name, default: 0.0] + 0.2 * Double(showed[name]) }
        var written: [Line] = [], part = ""
        for (_, line) in lines.enumerated().sorted(by: { ($0.element.second, $0.offset) < ($1.element.second, $1.offset) }) {
            let when = partOfDay(min(line.second, now - 1))
            written.append(Line(second: line.second, event: line.event, place: line.place, part: when != part ? when : nil, says: line.says, isSummary: line.isSummary))
            part = when
        }
        func add(_ says: String) { written.append(Line(second: now - 1, event: nil, place: nil, part: nil, says: says)) }
        let egg = isEgg
        if egg && written.isEmpty { add(oneOf(texts.all["egg"]["waits"].texts)) }
        if !egg && chosen.isEmpty && signs.isEmpty && !died { add(oneOf(texts.all["quiet"].texts)) }
        if !egg && !company && !world.caretakers.isEmpty && !died { add(oneOf((waited.isEmpty ? texts.all["nobody_came"] : texts.all["together"]["waited in vain"]).texts, waited.last.map { placeNames($0.place) } ?? [])) }
        if !died && !egg { let weekly = habits(); for one in newMark().map({ [$0] }) ?? weekly { add(one) } }
        if !written.isEmpty { days.append(Day(date: Living.written(day: day), lines: written)) }
        for what in events { answered[what.serial] = nil; tapped[what.serial] = nil }
        events = []; signs = []; company = false; waited = []
        showed = Tally()
    }

    /// Once a week, what one only sees over several days: what it did most, where it sleeps, and what there is a lot of by now.
    private func habits() -> [String] {
        for what in events where what.doer == pet {
            guard let start = what.start else { continue }
            if let d = rules.book.find(what.event), rules.actionAt(d) >= 0, rules.action(d).dulls != 0.0 { slept.add(what.place ?? "", what.second - start) } else { did.add(what.event) }
        }
        if days.count % 7 != 6 { return [] }
        var found: [String] = []
        let says = texts.all["habits"]
        for event in Set(lately.keys).union(did.all.map(\.name)) { let had = lately[event, default: 0.0], now = Double(did[event]); lately[event] = had != 0.0 ? 0.5 * had + 0.5 * now : now }
        // Not what it did most, as that is much the same for everybody, but what it did more than others do.
        let own = says["most"].record.keys.filter { did[$0] >= 5 }.map { (event: $0, by: itsOwn($0)) }.min { $0.by != $1.by ? $0.by > $1.by : before($0.event, $1.event) }
        if let own, own.by >= 0.25 { found.append(oneOf(says["most"][own.event].texts)) }
        let total = slept.all.reduce(0) { $0 + $1.count }
        if let (place, seconds) = slept.mostFirst.first, Double(seconds) > 0.7 * Double(total), place != bed {
            let names = placeNames(place.isEmpty ? nil : place)
            if let bed {
                let before = placeNames(bed.isEmpty ? nil : bed)
                found.append(oneOf(says["moved"].texts, [("before", before[1].1), ("before_bare", before[0].1), ("bare", names[0].1)] + names))
            } else { found.append(oneOf(says["slept_in"].texts, names)) }
            bed = place
        }
        for one in says["lots"].list {
            guard let kind = one["kind"].text.flatMap(rules.book.find) else { continue }
            if world.there.filter({ $0.kind == kind }).count >= 6 { found.append(oneOf(one["says"].texts)) }
        }
        did = Tally(); slept = Tally()
        return Array(found.prefix(2))
    }

    // ---- Saving ----

    private func levels(_ all: [Double]) -> JSON { .record(Dictionary(uniqueKeysWithValues: all.indices.filter { !all[$0].isNaN }.map { (name(rules.states[visible[$0]].def), .number(all[$0])) })) }

    public var saved: JSON {
        func maybe(_ n: Int?) -> JSON { n.map(JSON.int) ?? .null }
        func word(_ s: String?) -> JSON { s.map(JSON.text) ?? .null }
        func ids(_ all: [EntityID: Int]) -> JSON { .record(Dictionary(uniqueKeysWithValues: all.map { (String($0.key), .int($0.value)) })) }
        return .record([
            "pet": .int(pet), "day": .int(day), "last": .int(last), "company": .flag(company), "stage": word(stage), "wasEgg": .flag(wasEgg),
            "days": .list(days.map { d in .record(["date": .text(d.date), "lines": .list(d.lines.map { .record(["second": .int($0.second), "event": word($0.event), "place": word($0.place), "part": word($0.part), "says": .text($0.says), "isSummary": .flag($0.isSummary)]) })]) }),
            "events": .list(events.map { e in
                .record(["serial": .int(e.serial), "event": .text(e.event), "outcome": .text(e.outcome.rawValue), "doer": .int(e.doer), "other": .int(e.other), "start": maybe(e.start), "second": .int(e.second), "thing": word(e.thing), "place": word(e.place),
                         "isHappening": .flag(e.isHappening), "new": .flag(e.new), "before": levels(e.before), "after": levels(e.after)])
            }),
            "signs": .list(signs.map { .list([.int($0.second), .text($0.text)]) }), "noted": .list(noted.map(JSON.int)), "began": .record(Dictionary(uniqueKeysWithValues: began.map { (String($0.key), levels($0.value)) })),
            "showed": showed.saved, "did": did.saved, "slept": slept.saved, "ever": .record(ever.mapValues(JSON.int)), "usual": .record(usual.mapValues(JSON.number)), "said": .list(said.map(JSON.text)),
            "ailing": .list(ailing.sorted().map(JSON.text)), "told": .list(told.sorted().map(JSON.text)), "there": ids(there), "answered": ids(answered), "tapped": .record(Dictionary(uniqueKeysWithValues: tapped.map { (String($0.key), .text($0.value)) })), "welcomes": .int(welcomes), "tricks": tricks.saved, "bed": word(bed), "reached": .list(reached.sorted().map(JSON.int)),
            "waited": .list(waited.map { .list([.int($0.second), word($0.place)]) }), "marks": marks.saved, "lately": .record(lately.mapValues(JSON.number)),
        ])
    }

    /// Goes on with a diary that was saved with its world. What newer rules no longer know in it is left as it was written.
    public init(_ life: Stepper, _ texts: Texts, saved: JSON, lines: Int = 6) {
        self.life = life; self.texts = texts; most = lines; rules = life.rules; pet = saved["pet"].int ?? nobody
        visible = life.rules.states.indices.filter { [states = life.rules.states] in states[$0].visible && states[$0].describes == .creature }
        let names = visible.map { life.rules.book.names[life.rules.states[$0].def] }
        func levels(_ r: JSON) -> [Double] { names.map { r[$0].number ?? .nan } }
        day = saved["day"].int ?? 0; last = saved["last"].int ?? 0; company = saved["company"].flag ?? false; stage = saved["stage"].text; wasEgg = saved["wasEgg"].flag ?? false
        days = saved["days"].list.map { d in Day(date: d["date"].text ?? "", lines: d["lines"].list.map { Line(second: $0["second"].int ?? 0, event: $0["event"].text, place: $0["place"].text, part: $0["part"].text, says: $0["says"].text ?? "", isSummary: $0["isSummary"].flag ?? false) }) }
        events = saved["events"].list.map { e in
            Event(serial: e["serial"].int ?? 0, event: e["event"].text ?? "", outcome: Outcome(rawValue: e["outcome"].text ?? "") ?? .completed, doer: e["doer"].int ?? 0, other: e["other"].int ?? 0, start: e["start"].int, second: e["second"].int ?? 0,
                  thing: e["thing"].text, place: e["place"].text, isHappening: e["isHappening"].flag ?? false, new: e["new"].flag ?? false, before: levels(e["before"]), after: levels(e["after"]))
        }
        signs = saved["signs"].list.map { ($0.list.first?.int ?? 0, $0.list.last?.text ?? "") }
        noted = saved["noted"].list.compactMap(\.int)
        for (id, one) in saved["began"].record { if let id = Int(id) { began[id] = levels(one) } }
        showed = Tally(saved["showed"]); did = Tally(saved["did"]); slept = Tally(saved["slept"])
        ever = saved["ever"].record.compactMapValues(\.int); usual = saved["usual"].record.compactMapValues(\.number); said = saved["said"].texts
        ailing = Set(saved["ailing"].texts); told = Set(saved["told"].texts)
        func ids(_ name: String) -> [EntityID: Int] { Dictionary(uniqueKeysWithValues: saved[name].record.compactMap { id, n in Int(id).flatMap { id in n.int.map { (id, $0) } } }) }
        there = ids("there"); answered = ids("answered"); welcomes = saved["welcomes"].int ?? 0; tricks = Tally(saved["tricks"]); bed = saved["bed"].text; reached = Set(saved["reached"].list.compactMap(\.int))
        for (id, one) in saved["tapped"].record { if let id = Int(id) { tapped[id] = one.text } }
        waited = saved["waited"].list.map { ($0.list.first?.int ?? 0, $0.list.last?.text) }
        marks = Marks(saved["marks"]); lately = saved["lately"].record.compactMapValues(\.number)
    }
}

extension Stepper {
    /// Lets a diary watch from now on.
    public func write(_ diary: Diary) { watchers.append { _ in diary.watch() } }
}
