// A visit from the first call to the goodbye, as the app goes through it: what the radio says goes in, and what the player does, and out comes what
// there is to do, in its order. Then there is what somebody would see and read. It is a value without a screen and without a radio, so whole visits
// are played in the tests by the very code that the app runs (HostingTests.swift). What a player goes through is in README.md.

/// Something a pet would like to do with its guest, and with which kind of thing, if with any.
public struct Want: Hashable, Sendable {
    public let action: String, thing: String?
    public init(_ action: String, with thing: String? = nil) { self.action = action; self.thing = thing }
}

/// What only life can say about our pet during a visit.
public protocol Mind: Sendable {
    /// What it would like to do with its guest, now that the two are at nothing. Nil: nothing just now.
    mutating func wants() -> Want?
    /// Whether it joins in with what the guest would like. And whether it could do that with its guest, if its player wants it to.
    mutating func joins(_ action: String) -> Bool
    mutating func could(_ action: String) -> Bool
    /// For how many seconds it does that, and how well in a contest. isOurs: it was its own idea, or its player's.
    mutating func lasts(_ action: String, isOurs: Bool) -> Int
    mutating func doesWell(_ action: String, isOurs: Bool) -> Double
    /// What both agreed on has come to it.
    mutating func lived(_ event: SharedEvent)
    /// Whether all holds that the way of pairing asks of our pet and what it thinks of its guest.
    var wouldHaveYoung: Bool { get }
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

    /// What life is to be told of a visit, in this order (LIFE.md, part B): who has come, how it is between partners in two homes, what is shared, what the two did
    /// and how the guest looked to us then, and that it is over. An egg isn't among them: it lies in `eggs`.
    public enum Tells: Sendable, Equatable {
        case meets(Meet), bond(BondTold), brings(VisitThing, in: String, isOurs: Bool), did(SharedEvent, in: String, seenLevels: [SeenLevel]), ends(String)
    }

    public enum Part: Sendable, Equatable {
        /// Nobody is there yet. Somebody is, and shows signs. Both have touched the same ones, and somebody is on their way.
        case calling, signs, coming
        case here
        case over(Meeting.End)
    }
    /// What lies between the two. Nobody is asked anything: the two build, and whoever taps the nest helps. Ours and theirs: whose player has, and the other side is still open. No
    /// tap until the goodbye is a no.
    public enum Nest: String, Sendable, CaseIterable {
        case none, begun, theirs, ours
        /// Both have helped, and our phone hasn't heard yet that the other knows.
        case agreed
        case egg
    }
    /// Something that is worth a word for a moment.
    public enum Glimpse: Sendable, Equatable { case arrives, isBack, declines(isOurs: Bool), won(isOurs: Bool)
        /// Our player has tapped the nest, and there is no room for another at home.
        case noRoom
    }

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
    /// For how many more seconds ours is at it, by what it has in mind now. The other one can stop sooner.
    public var goesOnFor: Double? { doing.map { max(0, Double(until) - (time - $0.since)) } }
    public private(set) var moment: (what: Glimpse, since: Double)?
    /// Eggs that began on this visit, for life to take.
    public private(set) var eggs: [Offspring] = []
    /// What life hasn't been told yet. Whoever takes it tells it, and keeps it together with `home`.
    public private(set) var tells: [Tells] = []
    public mutating func takeTells() -> [Tells] { defer { tells = [] }; return tells }
    /// What ours shows the friend's phone, once a second.
    public var ours: (levels: [SeenLevel], signs: [String]) = ([], [])

    private let book: Book
    private var doings: Doings?, arrival: Arrival?, time = 0.0, since = 0.0, began: Moment = 0, until = 0, told = 0.0
    /// Kinds of things that ours has brought, and what it will do as soon as its thing has a number.
    private var brought: Set<String> = [], awaits: Want?
    private var couldHaveYoung = false, lay = (nest: Nest.none, since: 0.0), wasAgreed = false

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
            guard couldHaveYoung, mind.wouldHaveYoung else { return .none }
            return home.theirOffer(in: visitKey) == nil ? .begun : .theirs
        }
    }
    /// Both had helped as the phones lost each other, and ours doesn't know yet whether the other has heard. The egg comes when the two meet again.
    public var isOwed: Bool { if case .over = part { wasAgreed } else { false } }
    /// Our side of the nest is still open, so our player can help. Also while the two are at something else.
    public var canHelp: Bool { !isAway && [.begun, .theirs].contains(nest) }
    /// Which of the two we are: whoever shows them has to know who began.
    public var side: Side? { doings?.side }

    // ---- What the player does ----

    public mutating func call() -> [Ask] { since = time; return [.look] }
    /// The signs that both phones show.
    public mutating func touch(_ line: Meeting.Line) -> [Ask] { found.first { $0.id == line && !$0.isTouched }.map { [.touch($0)] } ?? [] }
    /// Something for both, such as the ball.
    public mutating func play(_ action: String, with thing: String? = nil) -> [Ask] { guard part == .here, !isAway, doings?.now == .nothing, mind.could(action) else { return [] }; return wish(Want(action, with: thing)) }
    /// The nest has been tapped. That is the yes to an egg, and it can't be taken back. Whoever goes on tapping only lays more straw.
    public mutating func help() -> [Ask] {
        guard let visitKey, canHelp else { return [] }
        guard pet.hasRoom else { say(.noRoom); return [] }
        let pet = pet, now = clock, book = book, key = Hosting.chance()
        return change { $0.consent(in: visitKey, offerPart: key, parent: pet.parent, hasRoom: true, at: now, by: book) }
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
        // With a nest between them, the two build at it for a while, and then they go on with the visit. It stays there, and can be helped with all the time.
        if nest != lay.nest { lay = (nest, time); if nest == .egg { moment = nil } }
        if doings!.now == .nothing, time > quiet, time - lay.since > (lay.nest == .none ? 0 : lay.nest == .egg ? 16 : 30) { quiet = time + 4; if let want = mind.wants() { out += wish(want) } }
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
            let asks = change { $0.begin(meet, at: now, by: book) }
            couldHaveYoung = home.couldHaveYoung(in: meet.visitKey, by: book); tells.append(.meets(meet)); return asks
        case .told(.said(.event)), .told(.said(.thing)), .told(.wish), .told(.answer), .told(.begins), .told(.over), .told(.brings):
            guard case .told(let message) = news, doings != nil else { return [] }
            return take(doings!.hear(message, secondsIn: clock - began))
        case .told(.said(let said)):
            let now = clock, book = book, before = home
            let asks = change { $0.hear(said, at: now, by: book) }
            // What is no news to our home is none to life either.
            if case .bond(let told) = said, home != before { tells.append(.bond(told)) }
            return asks
        case .told(.shows(let levels, let signs, let what)): shows = (levels, signs, what)
        case .away: isAway = true
        case .back: isAway = false; say(.isBack)
        case .over(let why):
            wasAgreed = visitKey.map { home.state(of: $0) == .approved } ?? false
            part = .over(why); since = time; isAway = false; doing = nil; doings = nil; found = []
            guard let visitKey else { return [] }
            let now = clock; tells.append(.ends(visitKey))
            return change { $0.end(visitKey, at: now); return [] }
        }
        return []
    }

    private mutating func say(_ what: Glimpse) { moment = (what, time) }
    private static func chance() -> String { (0..<16).map { _ in UInt8.random(in: 0...255) }.hex }

    private mutating func change(_ what: (inout Home) -> [Said]) -> [Ask] {
        let before = home, answers = what(&home)
        // Both have helped, and it came to nothing, because one can't read what the other carries: then they don't build on.
        if let visitKey, let ours = before.ourOffer(in: visitKey)?.offerKey ?? home.settled.last?.offerKey, home.became(ours, .ended), !before.became(ours, .ended), home.visit(visitKey)?.isUnderWay == true { couldHaveYoung = false }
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

    private mutating func wish(_ want: Want) -> [Ask] {
        guard mayBond(want.action) else { return [] }
        guard let kind = want.thing else { return take(doings!.wish(want.action)) }
        // A thing is brought first, and has to have its number before anybody can do something with it.
        if let visitKey, let thing = home.visit(visitKey)?.things.first(where: { $0.broughtKind == kind }) { return take(doings!.wish(want.action, withThing: thing.thingNumber)) }
        awaits = want
        guard brought.insert(kind).inserted else { return [] }
        return take(doings!.bring(kind))
    }
    /// Whoever would begin a bond has none already, and is no close relative, by all that is known at home of both (SIMULATION.md, section 9). Anything else is free to do.
    private func mayBond(_ action: String) -> Bool {
        guard let visitKey, book.newest.bonds[action]?.begins == true else { return true }
        return home.canBond(in: visitKey, by: book)
    }
    private mutating func isOver(_ outcome: Outcome) -> [Ask] {
        guard let doing else { return [] }
        let action = doing.begun.wish.action, isOurs = doing.begun.wish.doneBy == doings!.side, lasted = max(0, Int(time - doing.since))
        let well = book.newest.contests[action] == nil ? nil : mind.doesWell(action, isOurs: isOurs)
        // Of a bond each home says which turn it was at. What both come to is the next above either.
        let turns = book.newest.bonds[action] == nil ? nil : guest.map { home.bonds.turns(pet.parent.key, $0.key) }
        return take(doings!.over(Over(outcome, lastedSeconds: lasted, didWell: well, bondTurns: turns), secondsIn: clock - began))
    }
    private mutating func take(_ step: Doings.Step) -> [Ask] {
        var out: [Ask] = step.say.isEmpty ? [] : [.say(step.say)]
        for said in step.save {
            let now = clock, book = book; out += change { $0.hear(said, at: now, by: book) }
            switch said {
            case .thing(let key, let thing): tells.append(.brings(thing, in: key, isOurs: thing.broughtBySide == doings!.side))
            case .event(let key, let event): tells.append(.did(event, in: key, seenLevels: shows.levels))
            default: break
            }
        }
        if !step.sayOnceSaved.isEmpty { out.append(.say(step.sayOnceSaved)) }
        for news in step.news {
            switch news {
            case .isAsked(let wish): let joins = mayBond(wish.action) && mind.joins(wish.action); if !joins { say(.declines(isOurs: true)) }; out += take(doings!.answer(joins, secondsIn: clock - began))
            // Both had asked at once, and the other one's goes first: that is no no.
            case .cameToNothing(let wish): if wish.doneBy == doings!.side, !step.news.contains(where: { if case .isAsked = $0 { true } else { false } }) { say(.declines(isOurs: false)) }; quiet = time + 6
            case .begins(let begun): doing = (begun, time); until = mind.lasts(begun.wish.action, isOurs: begun.wish.doneBy == doings!.side); moment = nil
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
        if let want = awaits, doings?.now == .nothing, let visitKey, home.visit(visitKey)?.things.contains(where: { $0.broughtKind == want.thing }) == true { awaits = nil; out += wish(want) }
        return out
    }
}
