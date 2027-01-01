// What the two do with each other while a visit lasts, until both agree that it happened. Each phone asks its own pet, and neither ever says
// what its pet wanted or felt. The First writes the numbers, so that two who wish for something at once still come to one event after another.
//
// Nothing here is saved. What is agreed on comes out as `save`, and goes into `Home`. If the phones part before that, it never happened.

public struct Doings: Sendable, Equatable {
    public enum Now: Sendable, Equatable {
        case nothing
        /// Our pet has asked, and waits for the other.
        case asked(Wish)
        /// The other pet has asked, and ours hasn't decided.
        case isAsked(Wish)
        /// Ours said yes, and the First hasn't said that it begins.
        case agreed(Wish)
        case doing(Begun, ours: Over?, theirs: Over?)
        /// All is said about it, and the Second waits for the First to write it down.
        case told(Begun, ours: Over, theirs: Over)
    }

    /// What there is to do about something that was said or asked.
    public struct Step: Sendable, Equatable {
        /// To be told at once.
        public var say: [Message] = []
        /// To be given to `Home.hear` and saved. Then `sayOnceSaved`, and not before.
        public var save: [Said] = [], sayOnceSaved: [Message] = []
        /// What the game has to know.
        public var news: [News] = []
    }
    public enum News: Sendable, Equatable {
        /// Would our pet do this, as the Other of it? Life says, and then comes `answer`.
        case isAsked(Wish)
        /// The other didn't want to, or had something else in mind.
        case cameToNothing(Wish)
        /// From now on the two are doing it, on both screens.
        case begins(Begun)
        /// The other has stopped. Ours stops now, too, and then comes `over`.
        case otherIsDone(Over)
        /// The other phone doesn't keep to what both said. The visit had better end.
        case cheats
    }

    public let visitKey: String, side: Side
    /// By action: how much of a contest is luck, and which begin or end a bond. By the rules of the visit.
    let contests: [String: Double], bonds: [String: Rules.Bond]
    public private(set) var now = Now.nothing
    private var events = 0, things = 0
    /// Of the Second: what its pet didn't want, until the First has written that down.
    private var turnedDown: Wish?

    /// For a visit that has just begun.
    public init(_ meet: Meet, by book: Book = .standard) {
        visitKey = meet.visitKey; side = meet.ourSide
        let rules = book.rules[meet.commonRules]
        contests = rules?.contests ?? [:]; bonds = rules?.bonds ?? [:]
    }

    // ---- What is asked here ----

    /// Our pet would like to do something with its guest. Nothing comes of it while the two are at something already.
    public mutating func wish(_ action: String, withThing: Int? = nil) -> Step {
        guard now == .nothing, withThing.map({ 1...max(1, things) ~= $0 && things > 0 }) ?? true else { return Step() }
        let wish = Wish(action, doneBy: side, withThing: withThing)
        now = .asked(wish)
        return Step(say: [.wish(wish)])
    }

    /// Our pet says whether it would. `secondsIn` is how long the visit has lasted.
    public mutating func answer(_ isWilling: Bool, secondsIn: Int) -> Step {
        guard case .isAsked(let wish) = now else { return Step() }
        if side == .first { return settle(wish, isWilling, secondsIn) }
        now = isWilling ? .agreed(wish) : .nothing
        turnedDown = isWilling ? nil : wish
        return Step(say: [.answer(isWilling)])
    }

    /// It has ended for our pet: its time was up, or something came between.
    public mutating func over(_ over: Over, secondsIn: Int) -> Step {
        guard case .doing(let begun, nil, let theirs) = now else { return Step() }
        now = .doing(begun, ours: over, theirs: theirs)
        var step = Step(say: [.over(over)])
        finish(&step)
        return step
    }

    /// Our player shares a toy. Its number comes back as a thing to save, once the First has given it.
    public mutating func bring(_ kind: String, seenLevels: [SeenLevel] = []) -> Step {
        side == .first ? number(VisitThing(thingNumber: things + 1, broughtKind: kind, broughtBySide: .first, seenLevels: seenLevels)) : Step(say: [.brings(kind: kind, seenLevels: seenLevels)])
    }

    // ---- What the other phone says ----

    public mutating func hear(_ message: Message, secondsIn: Int) -> Step {
        switch message {
        case .wish(let wish):
            guard wish.doneBy == side.other, wish.withThing.map({ things > 0 && 1...things ~= $0 }) ?? true else { return Step(news: [.cheats]) }
            switch now {
            case .nothing: now = .isAsked(wish); return Step(news: [.isAsked(wish)])
            // Both at once. The First's goes first, and both know that.
            case .asked(let ours) where side == .second: now = .isAsked(wish); return Step(news: [.cameToNothing(ours), .isAsked(wish)])
            default: return Step()
            }
        case .answer(let isWilling):
            guard side == .first, case .asked(let wish) = now else { return Step() }
            return settle(wish, isWilling, secondsIn)
        case .begins(let begun):
            guard side == .second, begun.eventNumber == events + 1 else { return Step(news: [.cheats]) }
            switch now {
            case .asked(let wish) where wish == begun.wish, .agreed(let wish) where wish == begun.wish:
                now = .doing(begun, ours: nil, theirs: nil)
                return Step(news: [.begins(begun)])
            default: return Step(news: [.cheats])
            }
        case .over(let over):
            guard case .doing(let begun, let ours, nil) = now else { return Step() }
            now = .doing(begun, ours: ours, theirs: over)
            var step = Step()
            if ours == nil { step.news.append(.otherIsDone(over)) }
            finish(&step)
            return step
        case .brings(let kind, let levels):
            guard side == .first else { return Step(news: [.cheats]) }
            return number(VisitThing(thingNumber: things + 1, broughtKind: kind, broughtBySide: .second, seenLevels: levels))
        case .said(.thing(visitKey, let thing)):
            guard side == .second, thing.thingNumber == things + 1 else { return Step(news: [.cheats]) }
            things += 1
            return Step(save: [.thing(visitKey: visitKey, thing)])
        case .said(.event(visitKey, let event)):
            return written(event)
        default:
            return Step()
        }
    }

    // ---- The First writes it down ----

    private mutating func number(_ thing: VisitThing) -> Step {
        things += 1
        let said = Said.thing(visitKey: visitKey, thing)
        return Step(save: [said], sayOnceSaved: [.said(said)])
    }

    private mutating func settle(_ wish: Wish, _ isWilling: Bool, _ secondsIn: Int) -> Step {
        let begun = Begun(wish: wish, eventNumber: events + 1, secondsIn: max(0, secondsIn))
        if isWilling {
            now = .doing(begun, ours: nil, theirs: nil)
            return Step(say: [.begins(begun)], news: [.begins(begun)])
        }
        return write(declined(wish, as: begun.eventNumber, secondsIn: begun.secondsIn), news: wish.doneBy == side ? [.cameToNothing(wish)] : [])
    }

    private mutating func write(_ event: SharedEvent, news: [News] = []) -> Step {
        events = event.eventNumber
        now = .nothing
        let said = Said.event(visitKey: visitKey, event)
        return Step(save: [said], sayOnceSaved: [.said(said)], news: news)
    }

    private mutating func finish(_ step: inout Step) {
        guard case .doing(let begun, let ours?, let theirs?) = now else { return }
        guard side == .first else { now = .told(begun, ours: ours, theirs: theirs); return }
        let written = write(event(begun, first: ours, second: theirs))
        step.save += written.save
        step.sayOnceSaved += written.sayOnceSaved
    }

    /// What both come to by what each of them said. It was Completed if it was for both.
    private func event(_ begun: Begun, first: Over, second: Over) -> SharedEvent {
        let action = begun.wish.action, isCompleted = first.outcome == .completed && second.outcome == .completed
        var event = SharedEvent(
            eventNumber: begun.eventNumber, played: action, doneBy: begun.wish.doneBy, outcome: isCompleted ? .completed : .interrupted, secondsIn: begun.secondsIn,
            lastedSeconds: min(first.lastedSeconds, second.lastedSeconds), withThing: begun.wish.withThing)
        guard isCompleted else { return event }
        let luck = contests[action], isContest = luck != nil && first.didWell != nil && second.didWell != nil
        event.howTheyDid = [(Side.first, first), (.second, second)].filter { isContest || $0.1.howWell != nil }.map { SideDid(whichSide: $0.0, howWell: $0.1.howWell, didWell: isContest ? $0.1.didWell : nil) }
        if isContest { event.didBetter = SharedEvent.better(visit: visitKey, event: begun.eventNumber, first: first.didWell!, second: second.didWell!, luck: luck!) }
        if let bond = bonds[action] { event.bondTurns = Bonds.next(begins: bond.begins, first.bondTurns ?? 0, second.bondTurns ?? 0) }
        return event
    }

    /// The First has written something down. The Second believes none of it: it works out the same, and the two have to be one letter for letter.
    private mutating func written(_ event: SharedEvent) -> Step {
        guard side == .second, event.eventNumber == events + 1 else { return Step(news: [.cheats]) }
        var news: [News] = []
        if case .told(let begun, let ours, let theirs) = now {
            guard event == self.event(begun, first: theirs, second: ours) else { return Step(news: [.cheats]) }
            now = .nothing
        } else {
            // Nothing was begun, so somebody was turned down: theirs by our pet, or ours by theirs.
            var wish = turnedDown
            if case .asked(let ours) = now, event.doneBy == side { wish = ours; news = [.cameToNothing(ours)]; now = .nothing } else { turnedDown = nil }
            guard let wish, event == declined(wish, as: event.eventNumber, secondsIn: event.secondsIn) else { return Step(news: [.cheats]) }
        }
        events = event.eventNumber
        return Step(save: [.event(visitKey: visitKey, event)], news: news)
    }

    private func declined(_ wish: Wish, as number: Int, secondsIn: Int) -> SharedEvent {
        SharedEvent(eventNumber: number, played: wish.action, doneBy: wish.doneBy, outcome: .declined, secondsIn: secondsIn, lastedSeconds: 0, withThing: wish.withThing)
    }
}
