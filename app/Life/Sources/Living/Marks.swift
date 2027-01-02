// simulation/marks.py: what is only true of one life. What somebody does first in the morning, where it goes when it thunders, what it would rather eat.
//
// A mark is a habit that could be seen: of the last times something was so, it did the same most times. `marks` in the texts says what is looked at, how
// often and how clearly, and what is said of it. Each is told once, with since when it is so, and now and then it shows again. Like the diary it only
// looks, and is saved with it.

/// What is kept of it between two looks.
struct Marks {
    /// What it did, and with what or where. Of a mark with `answers` the spot that was tapped, and nothing else.
    struct Key: Hashable { var what: String, with: String? }
    private static let looksBack = 16
    /// Days between two that are told, and days before anything that has been told can have become something else.
    static let apart = 3, holds = 14

    /// By mark the last times, the latest last.
    var seen: [String: [Key]] = [:]
    /// By mark, since when it has done that then.
    var first: [String: [Key: Int]] = [:]
    /// By mark and by what it was, in the order in which they came: how glad of it that made somebody.
    var gains: [String: [(thing: String, all: [Double])]] = [:]
    /// When its player came, until they have done something, and the last thing that each of them began.
    var came: Int?, serials: [EntityID: EntityID] = [:]
    var told: [String: Key] = [:], toldOn: [String: Int] = [:], lastTold = -Marks.apart
    /// The day on which one of them last showed again.
    var shown = -1

    mutating func note(_ name: String, _ key: Key, _ now: Int) {
        seen[name, default: []].append(key)
        if seen[name]!.count > Self.looksBack { seen[name]!.removeFirst() }
        if first[name, default: [:]][key] == nil { first[name, default: [:]][key] = now }
    }
    mutating func gain(_ name: String, _ thing: String, _ glad: Double) {
        if let i = gains[name]?.firstIndex(where: { $0.thing == thing }) { gains[name]![i].all.append(glad) } else { gains[name, default: []].append((thing, [glad])) }
    }

    /// What it does most times, if that is plain enough by now.
    func settled(_ name: String, _ kind: JSON) -> Key? {
        let least = kind["atLeast"].int ?? 1, share = kind["share"].number ?? 1
        if !kind["gladder"].isNull {
            let means = (gains[name] ?? []).filter { $0.all.count >= least }.map { (thing: $0.thing, mean: $0.all.reduce(0.0, +) / Double($0.all.count)) }
            let all = means.enumerated().sorted { $0.element.mean != $1.element.mean ? $0.element.mean > $1.element.mean : $0.offset < $1.offset }.map(\.element)
            guard all.count > 1, all[0].mean - all.last!.mean >= share else { return nil }
            return Key(what: all[0].thing, with: all.last!.thing)
        }
        guard let times = seen[name], times.count >= least else { return nil }
        var best: (key: Key, count: Int)?
        for key in times { let count = times.reduce(0) { $0 + ($1 == key ? 1 : 0) }; if count > best?.count ?? 0 { best = (key, count) } }
        return Double(best!.count) >= share * Double(times.count) ? best!.key : nil
    }
}

extension Diary {
    // ---- Looking ----

    /// What it begins first after something else, and what its player begins first after coming.
    func lookForMarks(_ now: Int) {
        for agent in [pet] + world.caretakers.prefix(1).map(\.id) {
            guard let doing = world.creature(agent)?.doing ?? world.caretaker(agent)?.doing, marks.serials[agent] != doing.serial else { continue }
            marks.serials[agent] = doing.serial
            // Where it likes to be tapped, and where it doesn't: which spot it was as it begins to lean in, or to draw back.
            if agent == pet, doing.sign != none, let spot = spot(doing.sign) { for kind in texts.marks where kind["answers"].texts.contains(name(doing.action)) { note(kind, Marks.Key(what: spot, with: nil), now) } }
            if texts.all["does"][name(doing.action)].isNull { continue }
            var after = doing.firstAfter == none ? nil : name(doing.firstAfter)
            if agent != pet { after = marks.came.map { now - $0 <= hour / 2 } ?? false ? "you" : nil; marks.came = nil }
            guard let after else { continue }
            for kind in texts.marks where kind["after"].texts.contains(after) {
                note(kind, Marks.Key(what: name(doing.action), with: self.kind(of: doing.roles.thing != nobody ? doing.roles.thing : doing.roles.place)), now)
            }
        }
    }
    /// Marks that count something wherever it happens: what it was done with, or where and when.
    func count(_ event: String, _ second: Int, isIts: Bool, thing: String?, place: String?, part: String, felt: (String) -> Double) {
        for kind in texts.marks where kind["events"].texts.contains(event) {
            if let state = kind["gladder"].text { if let thing { marks.gain(kind["name"].text!, thing, felt(state)) } } else if isIts { note(kind, Marks.Key(what: part, with: place), second) }
        }
    }
    private func note(_ kind: JSON, _ key: Marks.Key, _ now: Int) {
        let name = kind["name"].text!
        marks.note(name, key, now)
        if marks.told[name] == key, !kind["again"].isNull, marks.shown != day, drawn(.number(world.seed), "diary", "again", .number(now)) < 0.3 {
            marks.shown = day
            sees(now, oneOf(kind["again"].texts, names(kind, key)))
        }
    }

    // ---- Saying ----

    /// At the end of a day: one that is so by now and hasn't been told, or one that isn't so any more.
    func newMark() -> String? {
        if day - marks.lastTold < Marks.apart { return nil }
        for (_, kind) in texts.marks.enumerated().sorted(by: { a, b in
            let x = marks.seen[a.element["name"].text!]?.count ?? 0, y = marks.seen[b.element["name"].text!]?.count ?? 0
            return x != y ? x > y : a.offset < b.offset
        }) {
            let name = kind["name"].text!, before = marks.told[name]
            guard let key = marks.settled(name, kind), key != before, day - (marks.toldOn[name] ?? -Marks.holds) >= Marks.holds else { continue }
            var text = oneOf((before == nil || kind["changed"].isNull ? kind["says"] : kind["changed"]).texts, names(kind, key))
            if before == nil { let since = since(name, key); if !since.isEmpty { text += " " + since } }
            marks.told[name] = key; marks.toldOn[name] = day; marks.lastTold = day
            return text
        }
        return nil
    }
    private func names(_ kind: JSON, _ key: Marks.Key) -> [(String, String)] {
        if !kind["gladder"].isNull { return [("thing", called(key.what)), ("other_thing", called(key.with))] }
        if !kind["answers"].isNull { return [("spot", texts.all["spots"][key.what].text ?? "")] }
        let place = [("thing", called(key.with))] + placeNames(key.with)
        if !kind["events"].isNull { return [("part", key.what.prefix(1).lowercased() + key.what.dropFirst())] + place }
        return [("does", fill(texts.all["does"][key.what].text ?? "", place, large: false))]
    }
    private func since(_ name: String, _ key: Marks.Key) -> String {
        guard let began = marks.first[name]?[key] else { return "" }
        if began - (world.creature(pet)?.hatched ?? 0) < 7 * 86_400 { return oneOf(texts.all["since"]["first week"].texts) }
        let month = written(day: floorDivide(world.createdAt + began, 86_400)).prefix(7)
        if month == written(day: day).prefix(7) { return "" }
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return oneOf(texts.all["since"]["month"].texts, [("month", months[(Int(month.suffix(2)) ?? 1) - 1])])
    }
}

// ---- Saving ----

extension Marks {
    private static func put(_ key: Key) -> JSON { .list([.text(key.what), key.with.map(JSON.text) ?? .null]) }
    private static func key(_ r: JSON) -> Key { Key(what: r.list.first?.text ?? "", with: r.list.count > 1 ? r.list[1].text : nil) }
    var saved: JSON {
        .record([
            "seen": .record(seen.mapValues { .list($0.map(Self.put)) }),
            "first": .record(first.mapValues { all in .list(all.sorted { ($0.value, $0.key.what, $0.key.with ?? "") < ($1.value, $1.key.what, $1.key.with ?? "") }.map { .list([Self.put($0.key), .int($0.value)]) }) }),
            "gains": .record(gains.mapValues { .list($0.map { .list([.text($0.thing), .list($0.all.map(JSON.number))]) }) }),
            "came": came.map(JSON.int) ?? .null, "serials": .record(Dictionary(uniqueKeysWithValues: serials.map { (String($0.key), .int($0.value)) })),
            "told": .record(told.mapValues(Self.put)), "toldOn": .record(toldOn.mapValues(JSON.int)), "lastTold": .int(lastTold), "shown": .int(shown),
        ])
    }
    /// An older save has none of it.
    init(_ r: JSON) {
        if r.isNull { return }
        seen = r["seen"].record.mapValues { $0.list.map(Self.key) }
        first = r["first"].record.mapValues { Dictionary($0.list.filter { $0.list.count == 2 }.map { (Self.key($0.list[0]), $0.list[1].int ?? 0) }) { one, _ in one } }
        gains = r["gains"].record.mapValues { $0.list.filter { $0.list.count == 2 }.map { ($0.list[0].text ?? "", $0.list[1].list.compactMap(\.number)) } }
        came = r["came"].int; serials = Dictionary(uniqueKeysWithValues: r["serials"].record.compactMap { id, n in Int(id).flatMap { id in n.int.map { (id, $0) } } })
        told = r["told"].record.mapValues(Self.key); toldOn = r["toldOn"].record.compactMapValues(\.int); lastTold = r["lastTold"].int ?? -Self.apart; shown = r["shown"].int ?? -1
    }
}
