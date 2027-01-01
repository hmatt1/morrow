// Somebody who plays, without a screen: for tests, and for app/tools/game.mjs, which draws moments of it. Not part of the app.
//
// They know nothing of life. They open the app two or three times a day, look at the words there are, and do what a hand would do: hold an egg, knock at it, think
// of a name, feed, stroke, raise a hand, praise, throw the ball, and help first if something is wrong. In between, the app is closed: what is there
// again the next time has come out of the folder with the saves. All of it goes the same way as in app/Morrow/Game.swift, by Encounter, Keeper and Saves.
import Foundation
import LivingInGame
import MorrowCore

public final class Player {
    /// What there was at a moment, for whoever looks on.
    public struct Moment { public let visit: Int, second: Int, now: Second, what: String }
    public struct Visit: Sendable { public var at: Second, seconds: Int; public init(at: Second, seconds: Int) { self.at = at; self.seconds = seconds } }

    private let folder: URL, daylight: Daylight, zone: TimeZone
    /// Where they are: in the country where the egg lies, and in another one if the next lies there.
    public var country: String { scene.world.place.country.id }
    private let calm: Bool, seed: Int
    private var keeper: Keeper, outbox: [Request] = [], saw: [Being.Ailing] = [], seeing = 0
    public private(set) var scene: Encounter
    public private(set) var seen = Seen(now: 0)
    /// Everything that was written in the sky, each time it changed, and what was done: second, what.
    public private(set) var log: [(at: Second, says: String)] = []
    public private(set) var visits = 0
    /// What the widget and the phone were given as the app was last left.
    public private(set) var outside: Outside?, calls: [Call] = []
    /// For how many seconds somebody was seen doing what life said, and for how many they were still on their way there.
    public private(set) var shownDoing = 0, onTheWay = 0
    /// Requests that life never took. There must be none.
    public private(set) var lost: [Request] = []
    private var plan: [(at: Int, does: (Player) -> Void)] = [], line = "", second = 0, touchedUntil: Int?, answered: EntityID?, thinking = 0

    public init(in folder: URL, zone: TimeZone, calm: Bool = false, seed: Int) {
        self.folder = folder; self.zone = zone; self.calm = calm; self.seed = seed
        daylight = Daylight(zone: zone.identifier, offset: zone.secondsFromGMT(for: Date(timeIntervalSince1970: 1_790_000_000)))
        let nobody = Seen(now: 0); scene = Encounter(World(Place.make("wind")), nobody); keeper = Keeper(Nobody())
    }
    /// Holds the place until the app is opened for the first time.
    private struct Nobody: Life {
        var seen = Seen(now: 0)
        init() {}; init(now: Second, calm: Bool) {}; init(saved: Data) {}
        func saved() -> Data { Data() }
        func form(of id: EntityID, at: Second?) -> Form? { nil }
        mutating func ask(_ r: Request) {}
        mutating func live(until: Second) {}
    }

    /// Opens the app, is there for a while, and closes it. `look` is called once a second.
    public func visit(_ v: Visit, isolation: isolated (any Actor)? = #isolation, _ look: (Player, Moment) throws -> Void = { _, _ in }) async throws {
        let found = try Saves.read(in: folder) { ($0, try Lived(saved: Data($0.life), zone: zone)) }, life = try found?.1 ?? Lived(now: v.at, calm: calm, zone: zone, seed: seed)
        let kept = found?.0.kept ?? Kept()
        keeper = Keeper(life, waiting: found?.0.waiting ?? []); seen = await keeper.catchUp(until: max(v.at, life.seen.now))
        await go(to: seen.goesOn(in: found?.0.country ?? country, parted: kept.parted), kept, v.at); outbox = [.comes(at: v.at)]; visits += 1; second = 0; saw = []; touchedUntil = nil; note(v.at, "-- opens the app")
        plan = [(6, { $0.does(.call(nil)) }), (22, { $0.feed() }), (62, { $0.does(.touch); $0.touchedUntil = 112 }), (70, { $0.does(.stroke(60)) }), (84, { $0.does(.stroke(60)) }), (130, { $0.does(.raiseHand) }), (150, { $0.does(.raiseHand) }), (172, { $0.does(.give(.ball)) }), (205, { $0.does(.happen(nil)) })]
        while second < v.seconds {
            let now = v.at + Second(second); for _ in 0..<20 { scene.step(1 / 20) }
            act(now); for r in outbox { await keeper.ask(r) }; outbox = []
            seen = await keeper.live(until: now + 1); scene.tell(seen.there(country)); await grow(); witness(now)
            let next = seen.goesOn(in: country, parted: scene.kept.parted); if next != country { await go(to: next, scene.kept, now); note(now, "-- goes to \(next)") }
            if let a = being?.activity, a.doer == being?.id { if scene.isDoing { shownDoing += 1 } else { onTheWay += 1 } }
            let l = scene.line, says = ([l.name + " " + l.says, l.small] + l.after).joined(separator: " | "); if says != line { line = says; note(now, says) }
            try look(self, Moment(visit: visits, second: second, now: now, what: being?.activity?.action ?? "")); second += 1
        }
        // The app goes away: everything is asked, written down, and put out for the widget.
        let end = v.at + Second(v.seconds); if touchedUntil != nil { does(.letGo, end) }; for r in outbox + [.goes(at: end)] { await keeper.ask(r) }; outbox = []
        seen = await keeper.catchUp(until: end + 1); scene.tell(seen.there(country)); try await keeper.save(in: folder, country: country, choices: Choices(), kept: scene.kept)
        let here = country, ahead = await keeper.ahead().map { $0.there(here) }, offset = zone; outside = Outside(ahead, parted: scene.kept.parted, awaited: scene.kept.awaited, country: country) { self.daylight.hour($0) < 0.3 ? 0 : self.daylight.hour($0) < 0.75 ? 0.5 : 1 }
        calls = Outside.calls(ahead, parted: scene.kept.parted, awaited: scene.kept.awaited) { offset.secondsFromGMT(for: Date(timeIntervalSince1970: Double($0))) }; lost += await keeper.lost
    }

    /// Days in which they look in and see to it that it has what it needs, without anybody looking on: a meal and a while of holding, twice a day.
    public func cares(until end: Second, isolation: isolated (any Actor)? = #isolation) async throws {
        guard let (save, life) = try Saves.read(in: folder, { ($0, try Lived(saved: Data($0.life), zone: zone)) }) else { return }
        keeper = Keeper(life, waiting: save.waiting); seen = life.seen; var t = seen.now + 60
        while t < end, let b = being, b.death == nil {
            for r in [.comes(at: t), .act(.feed, other: b.id, thing: "ThingKind_Apple", at: t + 2), .act(.cuddle, other: b.id, at: t + 260), .goes(at: t + 700)] as [Request] { await keeper.ask(r) }
            for a in b.ails where !a.seen { await keeper.ask(.saw(a, of: b.id, at: t + 5)) }
            seen = await keeper.catchUp(until: min(end, t + 43_200)); t += 43_200
        }
        try await keeper.save(in: folder, country: save.country, choices: Choices(), kept: save.kept)
    }

    private func go(to id: String, _ kept: Kept, _ at: Second, isolation: isolated (any Actor)? = #isolation) async {
        scene = Encounter(World(id == country ? scene.world.place : Place.make(id), hour: daylight.hour(at)), seen.there(id), kept: kept); await grow()
    }
    public var being: Being? { seen.there(country).beings.first { !scene.kept.parted.contains($0.id) } }
    /// What somebody looks like, or looked like then.
    public func form(of id: EntityID, at: Second? = nil, isolation: isolated (any Actor)? = #isolation) async -> Form? { await keeper.form(of: id, at: at) }

    private func note(_ at: Second, _ says: String) { log.append((at, says)) }
    private func grow(isolation: isolated (any Actor)? = #isolation) async { for n in scene.needs { if let f = await keeper.form(of: n.id) { scene.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } } }
    private func does(_ d: Deed, _ at: Second? = nil) { let now = at ?? seen.now; note(now, "   \(d)"); outbox += scene.act(d, now: now) }

    /// What a hand does in this second. Only what there is a word for.
    private func act(_ now: Second) {
        let words = scene.offers(all: true)
        if words.contains(.knock) { if second % 4 == 3 { does(.knock) }; return }
        // An egg wants nothing but hands, and those stay on it for as long as it takes, or as somebody is there.
        if words.contains(.hold) { if second >= 5 { does(.touch); touchedUntil = .max }; return }
        if case .egg = scene.chapter { return }
        if case .hatching = scene.chapter { return }
        if words.contains(.nameIt), let b = being { thinking += 1; if thinking < 5 { return }; scene.met(); note(now, "   it is called Moss"); outbox.append(.name("Moss", for: b.id, at: now)); touchedUntil = nil; return }
        if words.contains(.leave) { if second == 20 { does(.part) }; return }
        // Somebody who needs help gets that first, and then it is held.
        if being?.signs.contains(where: { $0 != "WarningSign_Fading" }) == true {
            if second % 45 == 8, touchedUntil == nil { scene.open(true); if let g = scene.hand.first { does(.give(g)) }; scene.open(false) }
            return
        }
        for p in plan where p.at == second { p.does(self) }
        if let u = touchedUntil, second >= u { touchedUntil = nil; does(.letGo) }
        // It has done something for a raised hand, or has come.
        if let a = being?.activity, a.answers != nil, a.id != answered, now - a.began >= 3 { answered = a.id; does(.praise) }
    }
    private func feed() { scene.open(true); let h = scene.hand; if let g = h.first(where: { $0 == (visits % 3 == 0 ? .cheese : .fruit) }) ?? h.first { does(.give(g)) }; scene.open(false) }
    /// A warning only counts as seen if its words have been there for a while.
    private func witness(_ now: Second) {
        guard let b = being else { seeing = 0; return }; let new = b.ails.filter { a in !a.seen && !saw.contains { $0.illness == a.illness && $0.since == a.since } }
        if new.isEmpty { seeing = 0; return }; seeing += 1; if seeing > 2 { for a in new { outbox.append(.saw(a, of: b.id, at: now)) }; saw += new; seeing = 0 }
    }
}
