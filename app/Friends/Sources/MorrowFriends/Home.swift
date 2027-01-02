// What one world keeps of its dealings with others, and the table in docs/SIMULATION.md, section 12, cell by cell. tools/tests/homes.py is the
// same in Python, and the tests here play the same stories and have to come to the same.
//
// Whoever calls this keeps to one thing: what comes back as an answer is only told once the changed Home is saved (section 6). It is a value,
// so an app that dies in between has neither changed anything nor told anybody.

/// What homes tell each other. What arrives is checked for its form before it becomes one of these.
public enum Said: Hashable, Codable, Sendable {
    /// Our player's yes.
    case offer(Offer)
    /// Our home's yes to what comes of two offers, with our seal, and theirs if we have it.
    case yes(Pairing, seal: String, returns: String?)
    /// Nothing can ever come of this offer of theirs here.
    case no(offerKey: String)
    case bond(BondTold)
    case event(visitKey: String, SharedEvent)
    case thing(visitKey: String, VisitThing)
}

public enum Became: String, Codable, Sendable { case final = "Final", refused = "Refused", withdrawn = "Withdrawn", ended = "Ended" }
/// What became of one offer of ours, for good.
public struct Settlement: Hashable, Codable, Sendable { public let offerKey: String, became: Became, second: Moment, seal: String? }

/// Who of this world goes along on a visit, as life has it at that moment.
public struct Parent: Sendable {
    public var key: String, species: String, firstSet: GeneSet, secondSet: GeneSet
    public init(key: String, species: String, firstSet: GeneSet, secondSet: GeneSet) { self.key = key; self.species = species; self.firstSet = firstSet; self.secondSet = secondSet }
}

public struct Home: Codable, Sendable, Equatable {
    public enum State: String, Sendable, CaseIterable { case open = "Open", offered = "Offered", approved = "Approved", final = "Final" }
    /// A place that is kept for the child of an offer, and in which home.
    public struct Reservation: Hashable, Codable, Sendable { public let offerKey: String, homeKey: String }
    public struct Delivery: Hashable, Codable, Sendable { public let childKey: String, claimedSecond: Moment }
    struct Early: Codable, Sendable, Equatable { let since: Moment, visitKey: String, said: Said }

    public let worldKey: String
    /// Makes the seals. Never told to anybody, and the same in every copy of this world.
    private let secret: [UInt8]
    /// Which run of the app this is. Drawn from true chance each time the world goes on from a save.
    public private(set) var run: String
    /// All of this world who live here or ever did, and who of them has died. Life says so before anything is asked.
    public var ours: [String] = [], dead: [String] = []

    public private(set) var visits: [Visit] = []
    /// Ours, and theirs that wait for our player.
    public private(set) var offers: [Offer] = []
    public private(set) var pairings: [Pairing] = [], settled: [Settlement] = []
    public private(set) var reservations: [Reservation] = [], deliveries: [Delivery] = []
    public private(set) var lineages: Lineages
    public private(set) var bonds = Bonds()
    /// What got here before its visit began.
    private var early: [Early] = []

    public init(worldKey: String, secret: [UInt8], run: String, lineages: [Lineage] = []) {
        self.worldKey = worldKey; self.secret = secret; self.run = run; self.lineages = Lineages(lineages)
    }

    // ---- What the table asks ----

    public func visit(_ key: String) -> Visit? { visits.first { $0.visitKey == key } }
    public func became(_ offerKey: String, _ what: Became) -> Bool { settled.contains { $0.offerKey == offerKey && $0.became == what } }
    private func isOurs(_ offer: Offer) -> Bool { offer.brings.worldKey == worldKey }
    public func ourOffer(in visit: String) -> Offer? { offers.first { $0.inVisit == visit && isOurs($0) } }
    /// Their yes, that waits for our player.
    public func theirOffer(in visit: String) -> Offer? { offers.first { $0.inVisit == visit && !isOurs($0) } }
    private func our(_ pairing: Pairing) -> Contribution { pairing.side(of: worldKey)! }
    private func pairing(_ key: String) -> Pairing? { pairings.first { $0.pairingKey == key } }

    public func state(of visit: String) -> State {
        if ourOffer(in: visit) != nil { return .offered }
        let agreed = pairings.filter { $0.inVisit == visit }
        return agreed.isEmpty ? .open : agreed.contains { became(our($0).offerKey, .final) } ? .final : .approved
    }
    /// Whether an offer of ours is in something approved here, and nobody has said yet what becomes of that.
    public func isWaiting(_ offerKey: String) -> Bool {
        pairings.contains { our($0).offerKey == offerKey } && !became(offerKey, .final) && !became(offerKey, .refused)
    }
    public func keepsPlace(for offerKey: String) -> Bool { reservations.contains { $0.offerKey == offerKey } }

    /// Children that can be claimed, and haven't been: eggs that are to come as soon as there is room.
    public var eggsToCome: [Offspring] {
        pairings.filter { became(our($0).offerKey, .final) && !became(our($0).offerKey, .withdrawn) }.compactMap { $0.child(of: our($0).homeKey) }
            .filter { child in !deliveries.contains { $0.childKey == child.childKey } }
    }

    /// What a life has to be told of an egg, before it may ask for it (LIFE.md): the whole pairing, the other home's seal and our own. With these any save of
    /// this world takes it, also one that has never heard of it. Nil as long as it isn't final.
    public func approval(of childKey: String) -> (approves: Pairing, seal: String, returnsSeal: String)? {
        guard let pairing = pairings.first(where: { $0.child(of: our($0).homeKey)?.childKey == childKey }),
            let theirs = settled.first(where: { $0.offerKey == our(pairing).offerKey && $0.became == .final })?.seal
        else { return nil }
        return (pairing, theirs, pairing.seal(with: secret))
    }

    /// Whether two can have young together: by what both bring and nothing else, because that is what stays for anybody to look at, and by all
    /// that is known here by now. And whether everything they carry can be read.
    private func fits(_ one: Offer, _ other: Offer, _ book: Book) -> Bool {
        guard one.inVisit == other.inVisit, one.pairedBy == other.pairedBy, one.rulesVersion == other.rulesVersion, one.brings.worldKey != other.brings.worldKey,
            let rules = book.rules[one.rulesVersion], let way = rules.pairings[one.pairedBy]
        else { return false }
        if let within = way.notWithin {
            var known = Lineages(one.brings.lineages + other.brings.lineages)
            guard known.relation(one.brings.parentKey, other.brings.parentKey, within: within) == .apart else { return false }
            known.learn(Array(lineages.known.values))
            guard known.relation(one.brings.parentKey, other.brings.parentKey, within: within) == .apart else { return false }
        }
        let most = [one, other].map { rules.species[$0.brings.species]?.mostOccurrences ?? 0 }
        return !most.contains(0) && [one, other].allSatisfy { rules.problem(with: $0.brings.firstSet, most: most.max()!) == nil && rules.problem(with: $0.brings.secondSet, most: most.max()!) == nil }
    }

    // ---- What the table does ----

    private mutating func drop(_ offerKey: String, _ what: Became, _ now: Moment) {
        if !became(offerKey, what) { settled.append(Settlement(offerKey: offerKey, became: what, second: now, seal: nil)) }
        offers.removeAll { $0.offerKey == offerKey }
        reservations.removeAll { $0.offerKey == offerKey }
    }
    private mutating func refuse(_ theirs: String) -> [Said] {
        let world = worldKey
        offers.removeAll { $0.offerKey == theirs && $0.brings.worldKey != world }
        return [.no(offerKey: theirs)]
    }
    /// Both offers are here: approved, or ours has ended.
    private mutating func lookAt(_ ours: Offer, _ theirs: Offer, _ now: Moment, _ book: Book) -> Pairing? {
        guard fits(ours, theirs, book), let pairing = Pairing(ours, theirs, by: book) else { drop(ours.offerKey, .ended, now); return nil }
        pairings.append(pairing)
        offers.removeAll { pairing.has($0.offerKey) }
        return pairing
    }
    private func ourYes(_ pairing: Pairing) -> Said {
        let theirs = settled.first { $0.offerKey == our(pairing).offerKey && $0.became == .final }?.seal
        return .yes(pairing, seal: pairing.seal(with: secret), returns: theirs)
    }
    private mutating func makeFinal(_ pairing: Pairing, _ seal: String, _ now: Moment) {
        let key = our(pairing).offerKey
        if !became(key, .final) { settled.append(Settlement(offerKey: key, became: .final, second: now, seal: seal)) }
    }
    private func isOurSeal(_ seal: String?, of pairing: Pairing) -> Bool { seal.map { Array(pairing.seal(with: secret).utf8).isSame(as: Array($0.utf8)) } ?? false }

    // ---- What comes ----

    /// `Meet`: a visit begins. Every yes that world was ever given is said again, and how it is between every two who ever were partners.
    public mutating func begin(_ meet: Meet, at now: Moment, by book: Book = .standard) -> [Said] {
        guard meet.ourRun == run, visit(meet.visitKey) == nil else { return [] }
        let visit = Visit(meet, serial: (visits.last?.serial ?? 0) + 1, at: now)
        visits.append(visit)
        lineages.learn(meet.introduces.lineages)
        bonds.comes(visit.guest, on: visit.serial, at: now, dead: Set(dead), atOnce: book.newest.partnersAtOnce)
        var answers = pairings.filter { $0.besides(worldKey).worldKey == meet.theirWorldKey }.map(ourYes)
        if visit.theirWorldKey != worldKey { answers += bonds.says(to: visit.theirWorldKey, on: visit.visitKey, dead: Set(dead)).map(Said.bond) }
        let waited = early.filter { $0.visitKey == meet.visitKey }
        early.removeAll { $0.visitKey == meet.visitKey }
        for one in waited { answers += hear(one.said, at: now, by: book) }
        return answers
    }

    public mutating func hear(_ said: Said, at now: Moment, by book: Book = .standard) -> [Said] {
        switch said {
        case .offer(let theirs): return hear(theirs, now, book)
        case .yes(let pairing, let seal, let returns): return hear(pairing, seal, returns, now, book)
        case .no(let ours):
            if offers.contains(where: { $0.offerKey == ours && isOurs($0) }) || isWaiting(ours) { drop(ours, .refused, now) }
        case .bond(let told):
            guard let visit = visit(told.visitKey) else { early.append(Early(since: now, visitKey: told.visitKey, said: said)); return [] }
            let rules = book.newest, isKin = lineages.relation(told.bondOf, told.bondWith, within: rules.bonds.values.filter(\.begins).compactMap(\.notWithin).max() ?? 1) == .related
            return bonds.hear(told, on: visit, at: now, ours: Set(ours), dead: Set(dead), atOnce: rules.partnersAtOnce, isKin: isKin).map { [.bond($0)] } ?? []
        case .event(let key, let event):
            guard let i = visits.firstIndex(where: { $0.visitKey == key }) else { early.append(Early(since: now, visitKey: key, said: said)); return [] }
            if !visits[i].events.contains(where: { $0.eventNumber == event.eventNumber }) {
                visits[i].events.append(event)
                visits[i].events.sort { $0.eventNumber < $1.eventNumber }
            }
        case .thing(let key, let thing):
            guard let i = visits.firstIndex(where: { $0.visitKey == key }) else { early.append(Early(since: now, visitKey: key, said: said)); return [] }
            if !visits[i].things.contains(where: { $0.thingNumber == thing.thingNumber }) { visits[i].things.append(thing) }
        }
        return []
    }

    private mutating func hear(_ theirs: Offer, _ now: Moment, _ book: Book) -> [Said] {
        guard let visit = visit(theirs.inVisit) else { early.append(Early(since: now, visitKey: theirs.inVisit, said: .offer(theirs))); return [] }
        guard visit.isUnderWay, isOfGuest(theirs.brings, visit), !pairings.contains(where: { $0.has(theirs.offerKey) }), !isKeyOfOurs(theirs.offerKey) else { return [] }
        if [.approved, .final].contains(state(of: theirs.inVisit)) { return refuse(theirs.offerKey) }
        if let ours = ourOffer(in: theirs.inVisit), let pairing = lookAt(ours, theirs, now, book) { return [ourYes(pairing)] }
        // It waits for our player. Of several the one that was made last counts.
        let before = theirOffer(in: theirs.inVisit)
        if before.map({ $0.secondsIn <= theirs.secondsIn }) ?? true {
            offers.removeAll { $0.offerKey == before?.offerKey }
            offers.append(theirs)
        }
        return []
    }
    /// Whether it speaks for the guest of that visit, of the home and world it came from. Nobody makes an offer for anybody else.
    private func isOfGuest(_ side: Contribution, _ visit: Visit) -> Bool {
        side.parentKey == visit.guest && side.homeKey == visit.theirHomeKey && side.worldKey == visit.theirWorldKey && side.worldKey != worldKey
            && side.offerKey.hasPrefix(side.homeKey + "/")
    }
    private func isKeyOfOurs(_ offerKey: String) -> Bool { offers.contains { $0.offerKey == offerKey && isOurs($0) } || settled.contains { $0.offerKey == offerKey } }

    private mutating func hear(_ told: Pairing, _ seal: String, _ returns: String?, _ now: Moment, _ book: Book) -> [Said] {
        guard let ours = told.side(of: worldKey) else { return [] }
        let theirs = told.besides(worldKey)
        if let known = pairing(told.pairingKey) {
            if known == told { makeFinal(told, seal, now) }
        } else if let open = offers.first(where: { $0.offerKey == ours.offerKey && isOurs($0) }) {
            // Letter for letter what we would write ourselves of our open offer, or it counts for nothing.
            guard ours == open.brings, told.inVisit == open.inVisit, let visit = visit(open.inVisit), isOfGuest(theirs, visit), told.holdsTogether(by: book) else { return [] }
            guard lookAt(open, told.offers.first { $0.offerKey == theirs.offerKey }!, now, book) != nil else { return refuse(theirs.offerKey) }
            makeFinal(told, seal, now)
            return [ourYes(told)]
        } else if isOurSeal(returns, of: told) {
            // This home has agreed to just that, and has forgotten it since.
            pairings.append(told)
            makeFinal(told, seal, now)
        } else if told.holdsTogether(by: book) {
            return refuse(theirs.offerKey)
        }
        return []
    }

    /// `VisitEnds`: the players parted, or the phones lost each other. A visit is over for good.
    public mutating func end(_ key: String, at now: Moment) {
        guard let i = visits.firstIndex(where: { $0.visitKey == key }) else { return }
        if visits[i].isUnderWay { visits[i].endedSecond = now }
        if let ours = ourOffer(in: key) { drop(ours.offerKey, .ended, now) }
        if let theirs = theirOffer(in: key) { offers.removeAll { $0.offerKey == theirs.offerKey } }
    }

    // ---- What the player asks ----

    /// `Consent`: our player says yes. `offerPart` is drawn from true chance, and never twice. `parent` is our pet when all that the way of
    /// pairing asks of it holds, and nil when it won't or isn't there. Whether there is room the policy of its home says.
    public mutating func consent(in key: String, offerPart: String, parent: Parent?, hasRoom: Bool, at now: Moment, by book: Book = .standard) -> [Said] {
        guard let visit = visit(key), visit.isUnderWay, visit.canPair, state(of: key) == .open, hasRoom, let parent, parent.key == visit.ourPet,
            visit.theirWorldKey != worldKey, let rules = book.rules[visit.commonRules], let (name, way) = rules.pairings.min(by: { $0.key < $1.key }),
            let first = rules.written(parent.firstSet, by: book.newest), let second = rules.written(parent.secondSet, by: book.newest)
        else { return [] }
        let brings = Contribution(
            offerKey: "\(visit.ourHomeKey)/\(offerPart)", parentKey: parent.key, homeKey: visit.ourHomeKey, worldKey: worldKey, species: parent.species,
            lineages: lineages.told(of: parent.key, within: way.notWithin ?? 0), firstSet: first, secondSet: second)
        guard !offers.contains(where: { $0.offerKey == brings.offerKey }), !isKeyOfOurs(brings.offerKey) else { return [] }
        let ours = Offer(brings, inVisit: key, pairedBy: name, rulesVersion: rules.version, secondsIn: max(0, now - visit.startSecond))
        let theirs = theirOffer(in: key)
        offers.append(ours)
        reservations.append(Reservation(offerKey: ours.offerKey, homeKey: visit.ourHomeKey))
        guard let theirs else { return [.offer(ours)] }
        return lookAt(ours, theirs, now, book).map { [ourYes($0)] } ?? []
    }

    /// `Withdraw`: the player gives up an offer that isn't final.
    public mutating func withdraw(_ offerKey: String, at now: Moment) {
        if offers.contains(where: { $0.offerKey == offerKey && isOurs($0) }) || (isWaiting(offerKey) && !became(offerKey, .withdrawn)) { drop(offerKey, .withdrawn, now) }
    }

    /// `ClaimEgg`: the egg begins, once. What is given back is who it is and all it inherits. Whether there is room is only asked of one whose
    /// place was given back.
    public mutating func claim(_ childKey: String, hasRoom: Bool, at now: Moment) -> Offspring? {
        guard let child = eggsToCome.first(where: { $0.childKey == childKey }), let pairing = pairings.first(where: { $0.children.contains { $0.childKey == childKey } }) else { return nil }
        let offer = our(pairing).offerKey
        guard keepsPlace(for: offer) || hasRoom else { return nil }
        reservations.removeAll { $0.offerKey == offer }
        deliveries.append(Delivery(childKey: childKey, claimedSecond: now))
        // Of whoever lives here all of it is known, also when this save had never heard of the child's parents.
        lineages.learn(pairing.firstSide.lineages + pairing.secondSide.lineages)
        lineages.learn([Lineage(key: childKey, parents: (pairing.firstSide.parentKey, pairing.secondSide.parentKey), geneticOrigin: child.geneticOrigin)])
        return child
    }

    // ---- What two have done ----

    /// The next thing two did that is to be lived here, and with what: the first that hasn't been begun, once those before it are here and what
    /// it was done with is, too. A world plays one at a time, so it is asked for when the last is over.
    public func nextToPlay() -> (visitKey: String, event: SharedEvent, thing: VisitThing?)? {
        for visit in visits {
            guard let event = visit.events.first(where: { $0.eventNumber == visit.eventsPlayed + 1 }) else { continue }
            let thing = event.withThing.flatMap { number in visit.things.first { $0.thingNumber == number } }
            if event.withThing == nil || thing != nil { return (visit.visitKey, event, thing) }
        }
        return nil
    }
    /// It has been begun. What it does to our pet is for life to say. A bond it comes to is written here.
    public mutating func begun(_ event: SharedEvent, in key: String, at now: Moment, by book: Book = .standard) {
        guard let i = visits.firstIndex(where: { $0.visitKey == key }), visits[i].eventsPlayed + 1 == event.eventNumber else { return }
        visits[i].eventsPlayed += 1
        if event.outcome == .completed, let turns = event.bondTurns { bonds.agree(visits[i].ourPet, visits[i].guest, of: visits[i].theirWorldKey, on: turns, at: now) }
    }
    /// Two who live here have agreed on it, by an action at home.
    public mutating func agreeAtHome(_ one: String, _ other: String, begins: Bool, at now: Moment) {
        let turns = bonds.turns(one, other)
        if (turns % 2 == 1) != begins { bonds.agree(one, other, of: nil, on: turns + 1, at: now) }
    }
    public mutating func passTime(to now: Moment, by book: Book = .standard) { bonds.pass(to: now, keptSeconds: Moment(book.newest.bondsKeptDays * 86_400), dead: Set(dead)) }

    /// Whether the two of a visit could have young together, by what both phones were told as it began: they understand each other's genes, and aren't close relatives.
    /// So nobody builds a nest in which nothing could ever lie.
    public func couldHaveYoung(in key: String, by book: Book = .standard) -> Bool {
        guard let visit = visit(key), visit.canPair, visit.theirWorldKey != worldKey, let way = book.rules[visit.commonRules]?.pairings.min(by: { $0.key < $1.key })?.value else { return false }
        return way.notWithin.map { lineages.relation(visit.ourPet, visit.guest, within: $0) == .apart } ?? true
    }
    /// Whether our pet may become the partner of its guest, by what is known here: neither has one already, and they aren't close relatives.
    public func canBond(in key: String, by book: Book = .standard) -> Bool {
        guard let visit = visit(key) else { return false }
        let rules = book.newest, gone = Set(dead), within = rules.bonds.values.filter(\.begins).compactMap(\.notWithin).max() ?? 1
        return bonds.partners(of: visit.ourPet, dead: gone).count < rules.partnersAtOnce && lineages.relation(visit.ourPet, visit.guest, within: within) == .apart
    }

    // ---- Going on ----

    /// Goes on from a save, whichever that is, as the app starts: in a new run, and whatever visit was under way is over.
    public mutating func goOn(run: String, at now: Moment) {
        self.run = run
        for visit in visits where visit.isUnderWay { end(visit.visitKey, at: now) }
    }
    /// Forgets what came for a visit that never began, as Receiving forgets inputs (`inputsKeptHours`).
    public mutating func forgetEarly(before second: Moment) { early.removeAll { $0.since < second } }
    /// What life knows of where its own come from: whoever is founded here. Children are known as they are claimed.
    public mutating func learn(_ some: [Lineage]) { lineages.learn(some) }
    /// How it is between one of ours and somebody, as our own life has it: partners at home are told by nobody else, and a bond can have ended there by time. Only a higher number counts, as
    /// always. Of somebody from elsewhere whom this home has never heard of in that way it says nothing.
    public mutating func lived(_ one: String, _ other: String, turns: Int, together: Moment, apart: Moment, at now: Moment) {
        guard ours.contains(one), ours.contains(other) || bonds.turns(one, other) > 0 else { return }
        bonds.agree(one, other, of: nil, on: turns, at: now)
        if bonds.turns(one, other) == turns { bonds.met(one, other, at: together, apartSecond: apart) }
    }
    /// Time with company, as Learning writes it.
    public mutating func together(_ one: String, _ other: String, at now: Moment, apartSecond: Moment) { bonds.met(one, other, at: now, apartSecond: apartSecond) }

    /// What a visit's guest is told of ours: all that is known, nearest first, as far as a message should carry it.
    public func introduce(_ key: String, looks: Json, portraits: [Json] = []) -> Introduction {
        Introduction(key: key, lineages: lineages.told(of: key, within: Home.toldGenerations), looks: looks, showsPortraits: portraits)
    }
    /// How many generations back a guest is introduced. The page says as far as is known, which could be a hundred thousand people.
    static let toldGenerations = 8
}

extension Bonds {
    mutating func met(_ one: String, _ other: String, at now: Moment, apartSecond: Moment) {
        guard let i = between.firstIndex(where: { $0.isOf(one, other) }) else { return }
        write(i, together: now, apart: min(now, apartSecond))
    }
}
