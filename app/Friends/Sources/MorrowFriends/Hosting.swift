// A visit from the first call to the goodbye, as the app goes through it: what the radio says goes in, and what the player does, and out comes what
// there is to do, in its order. Then there is what somebody would see and read. It is a value without a screen and without a radio, so whole visits
// are played in the tests by the very code that the app runs (HostingTests.swift). What a player goes through is in README.md.

/// What only life can say about our pet during a visit. `StandInMind` says it until app/Life does.
public protocol Mind: Sendable {
    /// What it would like to do with its guest, now that the two are at nothing. Nil: nothing just now.
    mutating func wants() -> String?
    /// Whether it joins in with what the guest would like, or its player.
    mutating func joins(_ action: String) -> Bool
    /// For how many seconds it does that, and how well in a contest.
    mutating func lasts(_ action: String) -> Int
    mutating func doesWell(_ action: String) -> Double
    /// What both agreed on has come to it.
    mutating func lived(_ event: SharedEvent)
    /// Whether all holds that the way of pairing asks of our pet and what it thinks of its guest.
    var wouldHaveYoung: Bool { get }
}

/// Stands in for life, as StandIn.swift does in the app. None of its numbers mean anything. Each of its pets likes its guest sooner or later.
public struct StandInMind: Mind, Equatable {
    private var chance: UInt64, romps = 0, done = 0
    /// For a picture or a trial: everything goes quickly, and nobody ever says no.
    private let isEager: Bool
    /// It does nothing new any more, so that a moment stays.
    public var isStill = false
    public init(seed: UInt64, isEager: Bool = false) { chance = seed; self.isEager = isEager }
    private mutating func draw() -> Double { chance = chance &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(chance >> 33) / 2_147_483_648 }

    public mutating func wants() -> String? {
        if isStill { return nil }
        if romps == 0 { return "Action_Romp" }
        return ["Action_ChaseTogether", "Action_Race", "Action_Romp", "Action_Tumble"][isEager ? done % 4 : Int(draw() * 4)]
    }
    public mutating func joins(_ action: String) -> Bool { isEager || done < 2 || draw() < 0.8 }
    public mutating func lasts(_ action: String) -> Int { if isStill { return 100_000 }; return isEager ? 3 : action == "Action_Tumble" ? 6 : action == "Action_Race" ? 14 : 20 + Int(draw() * 20) }
    public mutating func doesWell(_ action: String) -> Double { 0.3 + 0.6 * draw() }
    public mutating func lived(_ event: SharedEvent) { if event.outcome == .completed { done += 1; if event.played == "Action_Romp" { romps += 1 } } }
    public var wouldHaveYoung: Bool { romps > 0 && done > 1 }
}

public struct Hosting: Sendable {
    /// Who of ours meets the guest, as life has it. looks are an Appearance of the ontology.
    public struct Pet: Sendable {
        public var parent: Parent, homeKey: String, branch: String, looks: Json
        /// Whether its home has room for one more.
        public var hasRoom: Bool
        public init(_ parent: Parent, homeKey: String, branch: String, looks: Json, hasRoom: Bool = true) { self.parent = parent; self.homeKey = homeKey; self.branch = branch; self.looks = looks; self.hasRoom = hasRoom }
    }
    /// What there is to do, each after the one before it. `save`: `home` has changed and has to be on the disk before anything after it is done. If
    /// that fails nothing after it may be done: then it is as if the app had ended just there.
    public enum Ask: Sendable, Equatable { case look, touch(Meeting.Found), say([Message]), save, rest, wake, part }

    public enum Part: Sendable, Equatable {
        /// Nobody is there yet. Somebody is, and shows signs. Both have touched the same ones, and somebody is on their way.
        case calling, signs, coming
        case here
        case over(Meeting.End)
    }
    /// What lies between the two. Ours and theirs: whose player has laid a finger on it.
    public enum Nest: String, Sendable, CaseIterable {
        case none, begun, theirs, ours
        /// Our player would like to, and there is no room at home.
        case full
        /// Both have said yes, and our phone hasn't heard yet that the other knows.
        case agreed
        case egg
    }
    /// Something that is worth a word for a moment.
    public enum Glimpse: Sendable, Equatable { case arrives, isBack, declines(isOurs: Bool), won(isOurs: Bool), nothingComesOfIt }

    public private(set) var home: Home, part = Part.calling
    public var mind: any Mind, pet: Pet
    public private(set) var found: [Meeting.Found] = [], isNotAllowed = false
    public private(set) var guest: Introduction?, visitKey: String?
    /// How the guest is by now, as its own phone says: visible states and warning signs. Only to be drawn.
    public private(set) var shows: (levels: [SeenLevel], signs: [String], doing: String?) = ([], [], nil)
    /// The friend's phone is put away or out of reach.
    public private(set) var isAway = false
    /// What the two are at, and since when.
    public private(set) var doing: (begun: Begun, since: Double)?
    public private(set) var moment: (what: Glimpse, since: Double)?
    /// Eggs that began on this visit, for life to take.
    public private(set) var eggs: [Offspring] = []
    /// What ours shows the friend's phone, once a second.
    public var ours: (levels: [SeenLevel], signs: [String]) = ([], [])

    private let book: Book
    private var doings: Doings?, arrival: Arrival?, time = 0.0, since = 0.0, began: Moment = 0, until = 0, rests = 0.0, told = 0.0
    private var hasBall = false, wantsBall = false, isFull = false, isOff = false, lay = (nest: Nest.none, since: 0.0), wasAgreed = false

    /// At the first call for a friend. A `home` has gone on since the app began (`goOn`).
    public init(_ home: Home, pet: Pet, mind: any Mind, clock: Moment, book: Book = .standard) { self.home = home; self.pet = pet; self.clock = clock; self.mind = mind; self.book = book }

    // ---- What one sees ----

    /// Nobody has come for a while, and something may be switched off.
    public var isLongGone: Bool { part == .calling && time - since > 20 }
    public var nest: Nest {
        guard part == .here, let visitKey else { return .none }
        switch home.state(of: visitKey) {
        case .final: return .egg
        case .approved: return .agreed
        case .offered: return .ours
        case .open:
            guard !isOff, time >= rests, canPair, mind.wouldHaveYoung else { return .none }
            return isFull && !pet.hasRoom ? .full : home.theirOffer(in: visitKey) == nil ? .begun : .theirs
        }
    }
    private var canPair: Bool { visitKey.flatMap { home.visit($0) }.map { $0.canPair && $0.theirWorldKey != home.worldKey } ?? false }
    /// Both had said yes as the phones lost each other, and ours doesn't know yet whether the other has heard. The egg comes when the two meet again.
    public var isOwed: Bool { if case .over = part { wasAgreed } else { false } }
    /// Which of the two we are: whoever shows them has to know who began.
    public var side: Side? { doings?.side }

    // ---- What the player does ----

    public mutating func call() -> [Ask] { since = time; return [.look] }
    /// The signs that both phones show.
    public mutating func touch(_ line: Meeting.Line) -> [Ask] { found.first { $0.id == line && !$0.isTouched }.map { [.touch($0)] } ?? [] }
    /// Something for both: the ball.
    public mutating func play(_ action: String) -> [Ask] { guard part == .here, !isAway, doings?.now == .nothing, mind.joins(action) else { return [] }; return wish(action) }
    /// The finger on the nest.
    public mutating func consent() -> [Ask] {
        guard let visitKey, [.begun, .theirs, .full].contains(nest) else { return [] }
        guard pet.hasRoom else { isFull = true; return [] }
        isFull = false
        let pet = pet, now = clock, book = book, key = Hosting.chance()
        return change { $0.consent(in: visitKey, offerPart: key, parent: pet.parent, hasRoom: true, at: now, by: book) }
    }
    /// And off it again. Only as long as the friend hasn't said yes, too.
    public mutating func withdraw() -> [Ask] {
        guard nest == .ours, let visitKey, let ours = home.ourOffer(in: visitKey) else { return [] }
        let now = clock
        rests = time + 6
        return change { $0.withdraw(ours.offerKey, at: now); return [] }
    }
    /// Goodbye, or nobody is called for any more.
    public mutating func goodbye() -> [Ask] { if case .over = part { return [] }; return [.part] }
    public mutating func rest() -> [Ask] { if case .over = part { return [] }; return [.rest] }
    public mutating func wake() -> [Ask] { if case .over = part { return [] }; since = time; return [.wake] }

    // ---- What happens ----

    private var clock: Moment
    /// Time passes: call it a few times a second. `now` are seconds that go on whatever the clock says, and `clock` is that of the world.
    public mutating func pass(to now: Double, clock: Moment) -> [Ask] {
        time = max(time, now); self.clock = clock
        if let m = moment, time - m.since > 5 { moment = nil }
        var out: [Ask] = claim()
        guard part == .here, !isAway else { return out }
        if time - told >= 1 { told = time; out.append(.say([.shows(seenLevels: ours.levels, signs: ours.signs, doing: doing?.begun.wish.action)])) }
        if let doing, case .doing(_, nil, _) = doings!.now, time - doing.since >= Double(until) { out += isOver(.completed) }
        // With a nest between them, the two stay by it for a while, and longest until both players have made up their minds.
        if nest != lay.nest { lay = (nest, time); if nest == .egg { moment = nil } }
        if doings!.now == .nothing, time > quiet, time - lay.since > (lay.nest == .none ? 0 : lay.nest == .egg ? 16 : 45) { quiet = time + 4; if let action = mind.wants() { out += wish(action) } }
        return out
    }
    /// The two look at each other before they begin something, and get their breath back after it.
    private var quiet = 0.0

    public mutating func isNotAllowed(_ no: Bool) { isNotAllowed = no }

    public mutating func hear(_ news: Meeting.News) -> [Ask] {
        switch news {
        case .signs(let some): found = some; if visitKey == nil { part = some.isEmpty ? .calling : .signs; if some.isEmpty { since = time } }
        case .met:
            part = .coming; found = []
            arrival = Arrival(introduces: home.introduce(pet.parent.key, looks: pet.looks), homeKey: pet.homeKey, worldKey: home.worldKey, branch: pet.branch, rules: book.versions, part: Hosting.chance())
            return [.say([.arrives(arrival!)])]
        case .told(.arrives(let theirs)):
            guard visitKey == nil, let arrival, let meet = try? Meet(ours: arrival, theirs: theirs, ourRun: home.run) else { return [.part] }
            doings = Doings(meet, by: book); visitKey = meet.visitKey; guest = meet.introduces; began = clock; part = .here; quiet = time + 9; say(.arrives)
            let now = clock, book = book
            return change { $0.begin(meet, at: now, by: book) }
        case .told(.said(.event)), .told(.said(.thing)), .told(.wish), .told(.answer), .told(.begins), .told(.over), .told(.brings):
            guard case .told(let message) = news, doings != nil else { return [] }
            return take(doings!.hear(message, secondsIn: clock - began))
        case .told(.said(let said)):
            let now = clock, book = book
            return change { $0.hear(said, at: now, by: book) }
        case .told(.shows(let levels, let signs, let what)): shows = (levels, signs, what)
        case .away: isAway = true
        case .back: isAway = false; say(.isBack)
        case .over(let why):
            wasAgreed = visitKey.map { home.state(of: $0) == .approved } ?? false
            part = .over(why); since = time; isAway = false; doing = nil; doings = nil; found = []
            guard let visitKey else { return [] }
            let now = clock
            return change { $0.end(visitKey, at: now); return [] }
        }
        return []
    }

    private mutating func say(_ what: Glimpse) { moment = (what, time) }
    private static func chance() -> String { (0..<16).map { _ in UInt8.random(in: 0...255) }.hex }

    private mutating func change(_ what: (inout Home) -> [Said]) -> [Ask] {
        let was = visitKey.map { home.state(of: $0) }, before = home, answers = what(&home)
        // Both had said yes, and nothing can come of these two: they are family, or can't read each other's genes.
        if let visitKey, was == .open || was == .offered, let ours = before.ourOffer(in: visitKey)?.offerKey ?? home.settled.last?.offerKey, home.became(ours, .ended), !before.became(ours, .ended), home.visit(visitKey)?.isUnderWay == true { isOff = true; say(.nothingComesOfIt) }
        if home == before, answers.isEmpty { return [] }
        return [.save] + (answers.isEmpty ? [] : [.say(answers.map { .said($0) })]) + claim()
    }
    /// An egg begins as soon as it may.
    private mutating func claim() -> [Ask] {
        var any = false
        for child in home.eggsToCome { if let egg = home.claim(child.childKey, hasRoom: pet.hasRoom, at: clock) { eggs.append(egg); any = true } }
        return any ? [.save] : []
    }

    // ---- What the two do ----

    private mutating func wish(_ action: String) -> [Ask] {
        guard action == "Action_ChaseTogether" else { return take(doings!.wish(action)) }
        // The ball is brought first, and has to have its number before anybody can run after it.
        if let visitKey, let ball = home.visit(visitKey)?.things.first(where: { $0.broughtKind == "ThingKind_Ball" }) { return take(doings!.wish(action, withThing: ball.thingNumber)) }
        wantsBall = true
        guard !hasBall else { return [] }
        hasBall = true
        return take(doings!.bring("ThingKind_Ball"))
    }
    private mutating func isOver(_ outcome: Outcome) -> [Ask] {
        guard let doing else { return [] }
        let action = doing.begun.wish.action, lasted = max(0, Int(time - doing.since))
        return take(doings!.over(Over(outcome, lastedSeconds: lasted, didWell: book.newest.contests[action] == nil ? nil : mind.doesWell(action)), secondsIn: clock - began))
    }
    private mutating func take(_ step: Doings.Step) -> [Ask] {
        var out: [Ask] = step.say.isEmpty ? [] : [.say(step.say)]
        for said in step.save { let now = clock, book = book; out += change { $0.hear(said, at: now, by: book) } }
        if !step.sayOnceSaved.isEmpty { out.append(.say(step.sayOnceSaved)) }
        for news in step.news {
            switch news {
            case .isAsked(let wish): let joins = mind.joins(wish.action); if !joins { say(.declines(isOurs: true)) }; out += take(doings!.answer(joins, secondsIn: clock - began))
            // Both had asked at once, and the other one's goes first: that is no no.
            case .cameToNothing(let wish): if wish.doneBy == doings!.side, !step.news.contains(where: { if case .isAsked = $0 { true } else { false } }) { say(.declines(isOurs: false)) }; quiet = time + 6
            case .begins(let begun): doing = (begun, time); until = mind.lasts(begun.wish.action); moment = nil
            case .otherIsDone(let theirs): out += isOver(theirs.outcome)
            case .cheats: out.append(.part)
            }
        }
        // Life plays what was agreed on, one after the other.
        while let next = home.nextToPlay() {
            mind.lived(next.event)
            let now = clock, book = book
            out += change { $0.begun(next.event, in: next.visitKey, at: now, by: book); return [] }
            if let better = next.event.didBetter, next.visitKey == visitKey { say(.won(isOurs: better == doings?.side)) }
        }
        if doings?.now == .nothing, let was = doing { doing = nil; quiet = time + 5; if lay.since > was.since { lay.since = time } } // what came about meanwhile hasn't been looked at yet
        if wantsBall, doings?.now == .nothing, let visitKey, home.visit(visitKey)?.things.contains(where: { $0.broughtKind == "ThingKind_Ball" }) == true { wantsBall = false; out += wish("Action_ChaseTogether") }
        return out
    }
}
