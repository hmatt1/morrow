// A friend who isn't there: plays a visit up to a moment, and lets it stand there. For the pictures of the workflow, and for whoever draws. All
// that the two tell each other goes through the same letters as between two phones.

public enum Rehearsal: String, Sendable, CaseIterable {
    case calling, long, forbidden, signs, many, theirs, ours, coming, here, romp, chase, race, tumble, won, nest, asked, half, full, agreed, egg, nothing, away
    case parted, lost, owed, nobody, older, newer, disturbed

    /// Ours at that moment. Nil if it never came to it, which would be a mistake. mind: of ours (0) and of the friend's (1), and both have to be eager.
    public func play(_ pet: Hosting.Pet, with friend: Hosting.Pet, mind: (Int) -> any Mind) -> Hosting? {
        /// Both pets are of the same two parents, when nothing is to come of them.
        func home(_ world: String, _ pet: Hosting.Pet) -> Home {
            let kin = self == .nothing ? Lineage(key: pet.parent.key, parents: ("rowan/1/1", "rowan/1/2"), geneticOrigin: "\(world)/origin") : Lineage(key: pet.parent.key, foundedIn: world)
            var home = Home(worldKey: world, secret: Sha256.digest(Array(world.utf8)), run: "\(world)-rehearses", lineages: [kin]); home.ours = [pet.parent.key]; return home
        }
        var us = Hosting(home("ours", pet), pet: pet, mind: mind(0), clock: 1_000_000), them = Hosting(home("theirs", friend), pet: friend, mind: mind(1), clock: 2_000_000)
        var toThem: [Message] = [], toUs: [Message] = [], now = 0.0, isDeaf = false
        func said(_ asks: [Hosting.Ask]) -> [Message] { asks.flatMap { ask -> [Message] in if case .say(let some) = ask { some.compactMap { try? Message(told: Json(reading: $0.json.canonical), by: .standard) } } else { [] } } }
        func tell() {
            while !toThem.isEmpty || !toUs.isEmpty {
                let a = toThem, b = toUs; toThem = []; toUs = []
                for one in a { toUs += said(them.hear(.told(one))) }
                if !isDeaf { for one in b { toThem += said(us.hear(.told(one))) } }
            }
        }
        /// Lets half a second pass, as often as it takes.
        func until(_ isThere: () -> Bool) -> Bool {
            for _ in 0..<1200 { if isThere() { return true }; now += 0.5; toThem += said(us.pass(to: now, clock: 1_000_000 + Int(now))); toUs += said(them.pass(to: now, clock: 2_000_000 + Int(now))); tell() }
            return false
        }
        func ends(_ why: Meeting.End) -> Hosting { _ = us.hear(.over(why)); return us }
        func found(_ n: Int, isTouched: Bool = false, hasTouched: Bool = false) -> [Meeting.Found] { (1...n).map { Meeting.Found(id: $0, signs: Signs(of: [UInt8($0 * 7)]), isTouched: isTouched && $0 == 1, hasTouched: hasTouched && $0 == 1) } }

        _ = us.call()
        switch self {
        case .calling: return us
        case .long: _ = us.pass(to: 30, clock: 1_000_030); return us
        case .forbidden: us.isNotAllowed(true); return us
        case .nobody: return ends(.nobody)
        case .older: return ends(.friendsIsOlder)
        case .newer: return ends(.oursIsOlder)
        case .signs: _ = us.hear(.signs(found(1))); return us
        case .many: _ = us.hear(.signs(found(3))); return us
        case .theirs: _ = us.hear(.signs(found(1, hasTouched: true))); return us
        case .ours: _ = us.hear(.signs(found(1, isTouched: true))); return us
        default: break
        }
        if self == .full { us.pet.hasRoom = false }
        toThem = said(us.hear(.met)); toUs = said(them.hear(.met)); tell()
        func isDoing(_ action: String) -> Hosting? { until { us.doing?.begun.wish.action == "Action_" + action } ? us : nil }
        func nest() -> Bool { until { us.nest == .begun && them.nest == .begun && us.moment == nil && us.doing == nil } }
        switch self {
        case .coming: return us
        case .here: return until { us.moment == nil } ? us : nil
        case .romp: return isDoing("Romp")
        case .chase: return isDoing("ChaseTogether")
        case .race: return isDoing("Race")
        case .tumble: return isDoing("Tumble")
        case .won: return until { if case .won = us.moment?.what { true } else { false } } ? us : nil
        case .away: guard until({ us.moment == nil }) else { return nil }; _ = us.hear(.away); return us
        case .parted: return ends(.parted)
        case .lost: return ends(.lost)
        case .disturbed: return ends(.disturbed)
        case .nest: return nest() ? us : nil
        case .full: guard until({ us.nest == .begun && us.moment == nil && us.doing == nil }) else { return nil }; _ = us.consent(); return us
        case .half: guard nest() else { return nil }; _ = us.consent(); return us
        case .asked: guard nest() else { return nil }; toUs += said(them.consent()); tell(); return us
        default:
            guard nest() else { return nil }
            toUs += said(them.consent()); tell(); toThem += said(us.consent()); isDeaf = self == .agreed || self == .owed; tell()
            return self == .owed ? ends(.lost) : us
        }
    }
}
