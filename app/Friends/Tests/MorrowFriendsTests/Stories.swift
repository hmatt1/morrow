// The random stories of tools/tests/homes.py, told of the real `Home`: three homes, messages that get lost, come twice, late, in another order
// or changed, apps that die in the middle, phones that go on from older saves, and two copies of one phone side by side. Each draw is the one
// Python makes for the same seed, and what comes of every boundary is compared with the model there. Everything a home is promised is looked
// for at every step, as homes.py does, so a story can go wrong here also where there is nothing to compare with.
import Foundation
@testable import MorrowFriends

struct Wrong: Error, CustomStringConvertible { let description: String; init(_ why: String) { description = why } }
func must(_ so: Bool, _ why: String) throws { if !so { throw Wrong(why) } }

private let within = 2, keptHours = [24, 72, 168], names = ["A", "B", "C"]

/// What a flawed app would do around a `Home` that does as it should. Each has to be caught.
enum Flaw: CaseIterable { case never, saysItBeforeItIsSaved, goesOnVisiting, neverSaysItAgain, losesRefusals, letsAnyEggIn, takesOldRequests, believesAnySeal, losesWhatComesEarly }

enum Told: Equatable {
    case meet(key: String, pet: String, guest: String, friend: String, side: Side, run: String, lineages: [Lineage])
    case said(Said)
    var kind: String { switch self { case .meet: "Meet"; case .said(.offer): "OfferArrives"; case .said(.yes): "ApprovalArrives"; default: "Refusal" } }
    /// Which visit an offer or a pairing is of.
    var visit: String { switch self { case .said(.offer(let o)): o.inVisit; case .said(.yes(let p, _, _)): p.inVisit; default: "" } }
}
struct Posted: Equatable { var to: String, told: Told, branch = "" }
struct Ask { let kind: String, id: String, hour: Int, about: String, offer: String }

/// One copy of one home, with all around it that life would have.
final class House {
    let name: String
    var branch: String, home: Home, pets: [String], most: Int, lodgers = 0
    var residents: Set<String> = [], eggs: [Offspring] = [], things: [String] = [], applied: [String: Int] = [:]
    var refusesBefore = 0, kept = 72, hour = 0, runs: () -> String
    // Only for the test: what really happened in the life of this copy
    var made: Set<String> = [], approved: Set<String> = [], givenUp: Set<String> = []
    var isLikeTheModel = false

    init(_ name: String, _ branch: String, pets: [String], knows: [Lineage], most: Int, runs: @escaping () -> String) {
        self.name = name; self.branch = branch; self.pets = pets; self.most = most; self.runs = runs
        home = Home(worldKey: name, secret: secret(name), run: runs(), lineages: knows)
    }
    func copy() -> House {
        let o = House(name, branch, pets: pets, knows: [], most: most, runs: runs)
        (o.home, o.lodgers, o.residents, o.eggs, o.things, o.applied) = (home, lodgers, residents, eggs, things, applied)
        (o.refusesBefore, o.kept, o.hour, o.made, o.approved, o.givenUp) = (refusesBefore, kept, hour, made, approved, givenUp)
        o.isLikeTheModel = isLikeTheModel
        return o
    }

    var heads: Int { lodgers + residents.count + home.reservations.count }
    var hasRoom: Bool { heads < most }
    func ours(_ p: Pairing) -> String { p.side(of: name)!.offerKey }
    func child(_ p: Pairing) -> Offspring { p.child(of: p.side(of: name)!.homeKey)! }
    var underWay: [String] { home.visits.filter(\.isUnderWay).map(\.visitKey) }
    func isSure(_ offer: String) -> Bool { home.became(offer, .final) && !home.became(offer, .withdrawn) }

    private func note(_ before: Home, _ isAsked: Bool = false) {
        for p in home.pairings where !before.pairings.contains(where: { $0.pairingKey == p.pairingKey }) && (isAsked || before.offers.contains { $0.offerKey == ours(p) }) { approved.insert(p.pairingKey) }
    }
    func hear(_ told: Told, _ flaw: Flaw) -> [Said] {
        let before = home
        defer { note(before) }
        switch told {
        case .meet(let key, let pet, let guest, let friend, let side, let run, let lineages):
            let meet = Meet(
                visitKey: key, ourPet: pet, ourSide: side, ourHomeKey: "\(name)/1/2", ourRun: run, introduces: Introduction(key: guest, lineages: lineages, looks: nothingToSee),
                theirWorldKey: friend, theirBranch: "1", theirHomeKey: "\(friend)/1/2", commonRules: 1, canPair: true)
            let answers = home.begin(meet, at: hour, by: plain)
            return flaw == .neverSaysItAgain ? [] : answers
        case .said(let said):
            if case .yes(let p, let seal, let returns) = said, flaw == .believesAnySeal, returns != nil { return home.hear(.yes(p, seal: seal, returns: p.seal(with: secret(name))), at: hour, by: plain) }
            if case .no = said, flaw == .losesRefusals { return [] }
            if case .offer(let o) = said, flaw == .losesWhatComesEarly, home.visit(o.inVisit) == nil { return [] }
            return home.hear(said, at: hour, by: plain)
        }
    }
    func ask(_ r: Ask, _ flaw: Flaw) -> [Said] {
        guard flaw == .takesOldRequests || (applied[r.id] == nil && r.hour >= refusesBefore) else { return [] }
        applied[r.id] = hour
        switch r.kind {
        case "Consent":
            let before = home, pet = home.visit(r.about)?.ourPet
            // The model has no clock within a visit, and numbers what is asked. So each offer is made a second later than the last.
            let now = (home.visit(r.about)?.startSecond ?? 0) + (Int(r.id.dropFirst()) ?? 0)
            let said = home.consent(in: r.about, offerPart: r.offer, parent: pet.flatMap { pets.contains($0) ? parent($0) : nil }, hasRoom: hasRoom, at: now, by: plain)
            if home != before { made.insert("\(name)/1/2/\(r.offer)") }
            note(before, true)
            return said
        case "Withdraw":
            let before = home
            home.withdraw(r.about, at: hour)
            if home != before { givenUp.insert(r.about) }
        case "ClaimEgg":
            let knew = home.lineages
            if let egg = home.claim(r.about, hasRoom: hasRoom || flaw == .letsAnyEggIn, at: hour) { eggs.append(egg); residents.insert(egg.childKey) }
            // In the model an egg teaches nobody where its parents come from.
            if isLikeTheModel { home.lineages = knew }
        default: things.append(r.id)
        }
        return []
    }
    func passTime(_ hours: Int) {
        hour += hours
        refusesBefore = max(refusesBefore, hour - kept)
        applied = applied.filter { $0.value >= refusesBefore }
        home.forgetEarly(before: refusesBefore)
    }
    func goOn(_ flaw: Flaw) { if flaw != .goesOnVisiting { home.goOn(run: runs(), at: hour) } }
    func restored(_ branch: String, _ hour: Int, _ flaw: Flaw) -> House {
        let other = copy()
        other.branch = branch
        other.goOn(flaw)
        other.passTime(hour - other.hour)
        return other
    }
}

final class Story {
    var chance: PythonRandom, count = 0, hour = 0, came: [String: Int] = [:]
    var truth: [String: Lineage] = [:], truthOrder: [String] = []
    var lies = false, isCalm = false
    var living: [String: [House]] = [:], saves: [String: [House]] = [:]
    var onTheWay: [Posted] = [], sent: [Posted] = [], asked: [(String, Ask)] = []
    var told: [String: Offspring] = [:], yes: [String: Set<String>] = [:], noes: [String: [Set<String>]] = [:], dropped: Set<String> = []
    let flaw: Flaw
    /// A print of every boundary, to be compared with the one Python made. It costs as much as the story itself.
    var isTraced: Bool, trace: [UInt8] = []
    private var runs = 0

    /// `isLikeTheModel` leaves out the one thing a `Home` does that homes.py doesn't, so that the two can be compared story by story.
    init(_ seed: Int, flaw: Flaw = .never, isTraced: Bool = false, isLikeTheModel: Bool = false) {
        chance = PythonRandom(seed)
        self.flaw = flaw; self.isTraced = isTraced
        var pets = family()
        lies = chance.random() < 0.15
        for name in names {
            let most = chance.choice([1, 2, 3, 99]), ours = pets.removeFirst(), branch = fresh(name)
            living[name] = [House(name, branch, pets: ours, knows: known(to: ours), most: most, runs: { [unowned self] in self.runs += 1; return "run-\(self.runs)" })]
        }
        for name in names { living[name]![0].isLikeTheModel = isLikeTheModel || isTraced; saves[name] = [living[name]![0].copy()] }
    }
    func add(_ what: String, _ n: Int = 1) { came[what, default: 0] += n }
    func fresh(_ of: String = "") -> String { count += 1; return "\(of)\(count)" }

    // ---- Who descends from whom ----

    private func say(_ key: String, _ parents: [String]) {
        truth[key] = parents.isEmpty ? founder(key) : Lineage(key: key, parents: (parents[0], parents[1]), geneticOrigin: "of-\(key)")
    }
    private func family() -> [[String]] {
        for i in 0..<8 { say("f\(i)", []) }
        var all = (0..<6).map { "p\($0)" }, founders = (0..<8).map { "f\($0)" }
        chance.shuffle(&all)
        chance.shuffle(&founders)
        for name in all {
            if chance.random() < 0.75 { say(name, []) } else {
                var parents: [String] = []
                for _ in 0..<2 {
                    if chance.random() < 0.3 {
                        let middle = "m\(truth.count)"
                        say(middle, chance.sample(Set(founders).sorted(), 2))
                        parents.append(middle)
                    } else { parents.append(founders.removeLast()) }
                }
                say(name, parents)
                founders += [String](repeating: chance.choice(truth.keys.sorted()), count: 2)
            }
        }
        return (0..<3).map { Array(all[(2 * $0)..<(2 * $0 + 2)]) }
    }
    private func known(to pets: [String]) -> [Lineage] {
        var found: [String: Lineage] = [:], frontier = pets
        while let key = frontier.popLast() {
            if pets.contains(key) || chance.random() < 0.9 { found[key] = truth[key]!; frontier += truth[key]!.parents! }
        }
        return Array(found.values)
    }

    // ---- What happens in a home ----

    var houses: [House] { names.flatMap { living[$0]! } }
    func anyone() -> House { chance.choice(houses) }

    @discardableResult func happen(_ house: House, _ what: (House) -> [Said]) throws -> House {
        let after = house.copy(), said = what(after)
        let dies = isCalm || chance.random() > 0.04 ? "" : chance.choice(["before", "while", "after"])
        var saved = after
        if dies != "" {
            add("apps died")
            saved = (dies == "after" ? after : house).copy()
            saved.goOn(flaw)
        }
        living[house.name]![living[house.name]!.firstIndex { $0 === house }!] = saved
        var posted: [Posted] = []
        if dies == "" || (dies != "after" && flaw == .saysItBeforeItIsSaved) {
            posted = said.map { Posted(to: address($0, from: house.name), told: .said($0)) }
            onTheWay += posted
            sent += posted
            for case .no(let offer) in said { noes[offer, default: []].append(after.approved) }
        }
        try lookAt(house, saved)
        if isTraced { note(saved, posted) }
        return saved
    }
    private func address(_ said: Said, from: String) -> String {
        switch said {
        case .offer(let o): living[from]!.lazy.compactMap { $0.home.visit(o.inVisit) }.first.map(\.theirWorldKey) ?? sent.lazy.compactMap { if case .meet(o.inVisit, _, _, let friend, _, _, _) = $0.told, $0.to == from { friend } else { nil } }.first!
        case .yes(let p, _, _): p.besides(from).worldKey
        case .no(let key): String(key.split(separator: "/")[0])
        default: ""
        }
    }
    private func note(_ h: House, _ posted: [Posted]) {
        func bare(_ key: String) -> String { key.split(separator: "+").map { Home.bare(String($0)) }.joined(separator: "+") }
        let children = h.home.deliveries.map { d in let parts = d.childKey.components(separatedBy: "/child/"); return bare(parts[0]) + "/child/" + parts[1] }.sorted()
        let words = posted.map { one -> String in
            switch one.told {
            case .said(.offer(let o)): "OfferArrives:\(bare(o.offerKey))"
            case .said(.yes(let p, _, let returns)): "ApprovalArrives:\(bare(p.pairingKey))\(returns == nil ? "" : "*")"
            case .said(.no(let key)): "Refusal:\(bare(key))"
            default: ""
            }
        }
        let line = [
            h.name, h.branch, h.home.settled.map { (bare($0.offerKey), $0.became.rawValue) }.sorted { $0 < $1 }.map { "\($0.0):\($0.1)" }.joined(separator: ","),
            h.home.pairings.map { bare($0.pairingKey) }.joined(separator: ","), h.home.offers.map { bare($0.offerKey) }.joined(separator: ","),
            h.home.reservations.map { bare($0.offerKey) }.sorted().joined(separator: ","), children.joined(separator: ","),
            h.home.visits.map { "\($0.visitKey)\($0.isUnderWay ? "+" : "-")" }.joined(separator: ","), words.joined(separator: ","),
        ].joined(separator: "|")
        trace += Array(line.utf8) + [10]
    }

    /// What must be so of a copy at every moment, whether or not it was ever restored.
    private func lookAt(_ before: House, _ now: House) throws {
        let name = now.name, home = now.home
        try must(now.heads <= max(now.most, before.heads), "more are let in than there is room for")
        try must(now.things.count == Set(now.things).count, "one request was done twice")
        try must(now.eggs.count == Set(now.eggs.map(\.childKey)).count, "one egg came twice")
        for key in now.approved.subtracting(before.approved) {
            let p = home.pairings.first { $0.pairingKey == key }!, theirs = p.besides(name)
            yes[key, default: []].insert(name)
            try must(now.made.contains(now.ours(p)), "a home said yes to what its player never did")
            var known = Lineages(p.firstSide.lineages + p.secondSide.lineages)
            try must(known.relation(p.firstSide.parentKey, p.secondSide.parentKey, within: within) == .apart, "nobody can see from what was agreed that they weren't related")
            known.learn(Array(home.lineages.known.values))
            try must(known.relation(p.firstSide.parentKey, p.secondSide.parentKey, within: within) == .apart, "relatives have paired")
            try must(lies || Lineages(Array(truth.values)).relation(p.side(of: name)!.parentKey, theirs.parentKey, within: within) != .related, "relatives have paired")
        }
        dropped.formUnion(now.givenUp.subtracting(before.givenUp).filter { offer in !now.approved.contains { $0.split(separator: "+").contains(Substring(offer)) } })
        let spent = home.pairings.filter { now.approved.contains($0.pairingKey) }.map(now.ours)
        try must(spent.count == Set(spent).count, "one yes went into two pairings")
        for s in home.settled where s.became == .refused && !before.home.became(s.offerKey, .refused) {
            let ours = now.approved.filter { $0.split(separator: "+").contains(Substring(s.offerKey)) }
            try must((noes[s.offerKey] ?? []).contains { ours.isDisjoint(with: $0) }, "a place was given back though nobody turned that egg down")
        }
        let lost = before.home.reservations.filter { !home.keepsPlace(for: $0.offerKey) && before.isSure($0.offerKey) }
        try must(lost.isEmpty || lost.count == now.eggs.count - before.eggs.count, "an egg that was sure to come lost its place")
        var finals: [String: Int] = [:], kept = Set(home.offers.filter { $0.brings.worldKey == name && home.visit($0.inVisit)!.isUnderWay }.map(\.offerKey))
        for p in home.pairings {
            let ours = now.ours(p), child = now.child(p)
            for one in p.children {
                try must(told[one.childKey, default: one] == one, "a child is told two ways")
                told[one.childKey] = one
            }
            try must(!dropped.contains(ours), "a home said yes to what its player had taken back")
            if home.became(ours, .final) {
                try must(came["phones restored", default: 0] > 0 || !home.became(ours, .refused), "an old no took the place of an egg that comes")
                try must(yes[p.pairingKey] == [p.firstSide.worldKey, p.secondSide.worldKey], "a yes counts that nobody gave")
                finals[p.inVisit, default: 0] += 1
            }
            let hasCome = now.eggs.contains(child)
            try must(!(now.givenUp.contains(ours) && hasCome), "a child came that was given up")
            if !hasCome, !now.givenUp.contains(ours), home.became(ours, .final) || home.isWaiting(ours) { kept.insert(ours) }
        }
        try must(home.reservations.allSatisfy { kept.contains($0.offerKey) }, "a place is kept for nothing")
        try must((finals.values.max() ?? 0) <= 1, "one visit brought a home two eggs")
    }

    // ---- Events ----

    private func meet() {
        let pair = chance.sample(names, 2)
        let one = chance.choice(living[pair[0]]!), other = chance.choice(living[pair[1]]!)
        begin(one, other, chance.choice(one.pets.sorted()), chance.choice(other.pets.sorted()))
    }
    @discardableResult func begin(_ one: House, _ other: House, _ pet: String, _ guest: String) -> String {
        let visit = fresh("v")
        for (house, ours, friend, theirs, side) in [(one, pet, other, guest, Side.first), (other, guest, one, pet, .second)] {
            let lineages = friend.home.lineages.told(of: theirs, within: within).map(asTold)
            let posted = Posted(to: house.name, told: .meet(key: visit, pet: ours, guest: theirs, friend: friend.name, side: side, run: house.home.run, lineages: lineages), branch: house.branch)
            onTheWay.append(posted)
            sent.append(posted)
        }
        return visit
    }
    private func asTold(_ known: Lineage) -> Lineage {
        if lies, !isCalm, known.key.hasPrefix("f") || known.key.hasPrefix("m"), chance.random() < 0.3 {
            add("ancestors told another way")
            return Lineage(key: known.key, parents: ("x", "y"), geneticOrigin: "another-\(known.key)")
        }
        return known
    }
    private func deliver() throws {
        guard !onTheWay.isEmpty else { return }
        let message = onTheWay[chance.below(onTheWay.count)]
        if chance.random() >= 0.2 { onTheWay.remove(at: onTheWay.firstIndex(of: message)!) }
        let there = living[message.to]!.filter { message.branch == "" || message.branch == $0.branch }
        if !there.isEmpty { try happen(chance.choice(there)) { $0.hear(message.told, self.flaw) } }
    }
    private func hearAgain() throws {
        guard !sent.isEmpty else { return }
        let message = chance.choice(sent)
        var all = [message]
        if case .meet(let key, _, _, _, _, _, _) = message.told { all += sent.filter { $0.told.visit == key } }
        for one in all where one.to == message.to && !living[one.to]!.isEmpty { try happen(chance.choice(living[one.to]!)) { $0.hear(one.told, self.flaw) } }
    }
    private func lose() { if !onTheWay.isEmpty { onTheWay.remove(at: chance.below(onTheWay.count)) } }

    private func changeOnTheWay() {
        let some = onTheWay.filter { $0.told.kind == "ApprovalArrives" }
        guard !some.isEmpty else { return }
        let message = chance.choice(some), home = message.to
        guard case .said(.yes(let pairing, let seal, let returns)) = message.told else { return }
        _ = anyone()
        guard pairing.holdsTogether(by: plain) else { return }
        let at = onTheWay.firstIndex(of: message)!, what = chance.random()
        func post(_ p: Pairing, _ returns: String?) { onTheWay[at] = Posted(to: home, told: .said(.yes(p, seal: seal, returns: returns)), branch: message.branch) }
        var changed = pairing
        if what < 0.3 { return post(pairing, String(repeating: "0", count: 64)) }
        if what < 0.45 {
            let key = "\(home)/1/2/\(fresh(home))"
            if pairing.firstSide.worldKey == home { changed.firstSide.offerKey = key } else { changed.secondSide.offerKey = key }
        } else if what < 0.7 {
            if pairing.firstSide.worldKey == home { changed.firstSide.firstSet = genes("other-genes") } else { changed.secondSide.firstSet = genes("other-genes") }
            _ = anyone()
            changed = Pairing(changed.offers[0], changed.offers[1], by: plain)!
        } else { for i in changed.children.indices { changed.children[i].firstSet = genes("something-else") } }
        post(changed, returns)
    }

    @discardableResult func ask(_ house: House, _ kind: String, _ about: String, offer: String = "") throws -> House {
        let request = Ask(kind: kind, id: fresh("r"), hour: hour, about: about, offer: offer)
        asked.append((house.name, request))
        return try happen(house) { $0.ask(request, self.flaw) }
    }
    private func consent() throws {
        let house = anyone()
        if !house.underWay.isEmpty { let visit = chance.choice(house.underWay); try ask(house, "Consent", visit, offer: fresh(house.name)) }
    }
    private func bothConsent() throws {
        let house = anyone()
        guard let visit = house.underWay.first else { return }
        for other in houses.filter({ $0.underWay.contains(visit) }) { try ask(other, "Consent", visit, offer: fresh(other.name)) }
    }
    private func withdraw() throws {
        let house = anyone()
        // In the order of the names the stories have for them.
        if !house.home.reservations.isEmpty { try ask(house, "Withdraw", chance.choice(house.home.reservations.map(\.offerKey).sorted())) }
    }
    private func claim() throws {
        let house = anyone()
        if !house.home.pairings.isEmpty { try ask(house, "ClaimEgg", chance.choice(house.home.pairings.map { house.child($0).childKey })) }
    }
    private func askAgain() throws {
        guard !asked.isEmpty else { return }
        let (name, request) = chance.choice(asked)
        try happen(chance.choice(living[name]!)) { $0.ask(request, self.flaw) }
    }
    private func part() throws {
        let house = anyone()
        if !house.home.visits.isEmpty { let visit = chance.choice(house.home.visits.map(\.visitKey)); try happen(house) { $0.home.end(visit, at: $0.hour); return [] } }
    }
    private func passTime() {
        let hours = chance.choice([1, 20, 100])
        hour += hours
        for house in houses { house.passTime(hours) }
    }
    private func move() {
        let house = anyone(), what = chance.random()
        if what < 0.2 { house.most = chance.choice([1, 2, 3]) }
        else if !house.residents.isEmpty, what < 0.5 { house.residents.remove(chance.choice(house.residents.sorted())) }
        else if house.lodgers > 0, what < 0.75 { house.lodgers -= 1 }
        else if house.hasRoom { house.lodgers = house.most - house.residents.count - house.home.reservations.count }
    }
    private func growUp() {
        let house = anyone(), name = fresh(chance.choice(["o", "q"]))
        say(name, chance.random() < 0.2 ? chance.sample(truth.keys.sorted(), 2) : [])
        house.pets.append(name)
        house.home.learn(known(to: [name]))
    }
    private func restore() {
        let name = chance.choice(names), old = chance.choice(saves[name]!), restored = old.restored(fresh(name), hour, flaw)
        if living[name]!.count > 1 || chance.random() < 0.7 { living[name]!.remove(at: chance.below(living[name]!.count)) }
        living[name]!.append(restored)
        add("phones restored")
    }

    func live(events: Int = 60) throws {
        let likely: [(() throws -> Void, Int)] = [
            (meet, 4), (deliver, 30), (lose, 2), (consent, 6), (bothConsent, 6), (withdraw, 2), (claim, 3), (part, 2), (askAgain, 4), (passTime, 2),
            ({ let hours = self.chance.choice(keptHours); self.anyone().kept = hours }, 2), (move, 2), ({ let house = self.anyone(); self.saves[house.name]!.append(house.copy()) }, 2), (restore, 1),
            ({ try self.ask(self.anyone(), "AddThing", "ball") }, 2), (changeOnTheWay, 1), (growUp, 1), (hearAgain, 2),
        ]
        for event in chance.choices(likely, events) { try event() }
    }

    // ---- In the end ----

    private func comeToRest() throws {
        onTheWay = []
        isCalm = true
        if chance.random() < 0.1 { living[chance.choice(names)] = []; add("homes that never came back") }
        for house in houses { house.goOn(flaw) }
        func state() -> [[String]] { houses.map { h in h.home.settled.map { "\($0.offerKey) \($0.became)" }.sorted() + h.home.pairings.map(\.pairingKey).sorted() + h.home.reservations.map(\.offerKey).sorted() } }
        for _ in 0..<8 {
            let before = state()
            for (one, other) in [("A", "B"), ("A", "C"), ("B", "C")] {
                for i in living[one]!.indices { for j in living[other]!.indices { try onlyMeet(living[one]![i], living[other]![j]) } }
            }
            if state() == before { return }
        }
        throw Wrong("they never come to rest")
    }
    private func onlyMeet(_ one: House, _ other: House) throws {
        let visit = begin(one, other, one.pets.min()!, other.pets.min()!)
        try talk([one.name: one.branch, other.name: other.branch])
        for house in houses where house.branch == one.branch || house.branch == other.branch { try happen(house) { $0.home.end(visit, at: $0.hour); return [] } }
    }
    func talk(_ branches: [String: String]) throws {
        while !onTheWay.isEmpty {
            let message = onTheWay.remove(at: chance.below(onTheWay.count)), branch = message.branch == "" ? branches[message.to]! : message.branch
            try happen(houses.first { $0.branch == branch }!) { $0.hear(message.told, self.flaw) }
        }
    }
    func check() throws {
        var agreed = Set(yes.filter { $0.value.count == 2 }.keys)
        try comeToRest()
        add("agreed on while all that went on", agreed.count)
        let known = Set(houses.flatMap { h in h.home.pairings.filter { h.home.became(h.ours($0), .final) }.map(\.pairingKey) })
        add("agreed on, and then no phone was left that knew", agreed.subtracting(known).count)
        for h in houses { for p in h.home.pairings where !h.home.became(h.ours(p), .final) {
            try must(!living[p.besides(h.name).worldKey]!.contains { $0.home.pairings.contains { $0.pairingKey == p.pairingKey } }, "both homes agreed on an egg, and one doesn't know")
        } }
        for name in names {
            agreed = []
            var all: [Pairing] = []
            for h in houses { for p in h.home.pairings where h.home.became(h.ours(p), .final) && agreed.insert(p.pairingKey).inserted { all.append(p) } }
            for i in living[name]!.indices {
                let house = living[name]![i]
                let ours = all.filter { $0.side(of: name) != nil && (house.home.became(house.ours($0), .final) || !living[$0.besides(name).worldKey]!.isEmpty) }
                try claimAll(house, ours.filter { house.home.keepsPlace(for: house.ours($0)) } + ours.filter { !house.home.keepsPlace(for: house.ours($0)) })
            }
        }
        try sayYesOnceMore()
        add("eggs that came", Set(houses.flatMap { $0.eggs.map(\.childKey) }).count)
        add("offers that were refused", noes.count)
    }
    private func claimAll(_ first: House, _ agreed: [Pairing]) throws {
        var house = first
        for offer in house.home.reservations.map(\.offerKey).sorted() where house.home.isWaiting(offer) {
            let friend = house.home.pairings.first { house.ours($0) == offer }!.besides(house.name).worldKey
            try must(living[friend]!.isEmpty, "a place is kept for nothing")
            house = try ask(house, "Withdraw", offer)
        }
        for p in agreed {
            let ours = house.ours(p), child = house.child(p)
            try must(house.home.became(ours, .final), "both homes agreed on an egg, and one doesn't know")
            if house.givenUp.contains(ours) { continue }
            house = try ask(house, "ClaimEgg", child.childKey)
            if !house.eggs.contains(child) {
                add("eggs that had to wait for room")
                house.lodgers = 0; house.residents = []
                try must(house.home.reservations.count < house.most || house.home.keepsPlace(for: ours), "a place is kept for nothing")
                house = try ask(house, "ClaimEgg", child.childKey)
            }
            try must(house.eggs.contains(child), "both homes agreed on an egg, and one can't have it")
            house.residents.remove(child.childKey)
        }
        try must(house.home.reservations.isEmpty, "a place is kept for nothing")
    }
    private func now(_ house: House) -> House { houses.first { $0.branch == house.branch }! }
    private func sayYesOnceMore() throws {
        let pair = chance.sample(names.filter { !living[$0]!.isEmpty }, 2)
        var one = living[pair[0]]!.last!, other = living[pair[1]]!.last!
        let pet = chance.choice(one.pets.sorted()), guest = chance.choice(other.pets.sorted()), branches = [one.name: one.branch, other.name: other.branch]
        let isFull = chance.random() < 0.2, isAtOnce = chance.random() < 0.5
        one.lodgers = 0; one.residents = []; other.lodgers = isFull ? other.most : 0; other.residents = []
        let visit = begin(one, other, pet, guest)
        try saysYes(one, visit)
        if !isAtOnce {
            try talk(branches)
            try must(now(other).home.theirOffer(in: visit) != nil, "a player never hears that the friend said yes")
        }
        try saysYes(other, visit)
        try talk(branches)
        one = now(one); other = now(other)
        let brings = one.home.lineages.told(of: pet, within: within) + other.home.lineages.told(of: guest, within: within)
        let canTell = ([[]] + [one, other].map { Array($0.home.lineages.known.values) }).allSatisfy { knows in
            var all = Lineages(brings)
            all.learn(knows)
            return all.relation(pet, guest, within: within) == .apart
        }
        if !isFull, canTell {
            try must(one.home.state(of: visit) == .final && other.home.state(of: visit) == .final, "two said yes with nothing in the way, and no egg came of it")
            add("said yes once more")
        } else {
            for house in [one, other] {
                let after = try happen(house) { $0.home.end(visit, at: $0.hour); return [] }
                try must(after.home.reservations.isEmpty, "a player waits for an answer that never comes")
            }
        }
    }
    private func saysYes(_ house: House, _ visit: String) throws {
        for meet in onTheWay.filter({ $0.branch == house.branch }) {
            onTheWay.remove(at: onTheWay.firstIndex(of: meet)!)
            try happen(now(house)) { $0.hear(meet.told, self.flaw) }
        }
        try ask(now(house), "Consent", visit, offer: fresh(house.name))
    }

    /// What goes wrong first in one story, if anything does.
    static func play(_ seed: Int, flaw: Flaw = .never, isTraced: Bool = false, isLikeTheModel: Bool = false) -> (wrong: String?, story: Story) {
        let story = Story(seed, flaw: flaw, isTraced: isTraced, isLikeTheModel: isLikeTheModel)
        do { try story.live(); try story.check() } catch { return ("\(error)", story) }
        return (nil, story)
    }
}
