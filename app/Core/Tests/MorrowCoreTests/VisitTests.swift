// A guest in the land: they are one of those in the `Encounter`, and do what the visit says (Beside.swift), as ours does for as long as it lasts.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct VisitTests {
    private let now: Second = 1_800_000_000
    private static let guest = -1
    private func cue(_ x: Double, _ z: Double, from: (Double, Double, Double)? = nil, does: String? = nil) -> Beside.Cue { var c = Beside.Cue(); c.go = (x, z, 1); c.action = does; c.from = from.map { (x: $0.0, z: $0.1, heading: $0.2) }; return c }
    /// Ours at home, and somebody who comes in from seven meters to the right.
    private func comes() -> (Encounter, StandIn, (x: Double, z: Double, side: Double)) {
        let life = StandIn(now: now, as: "known"); var s = Encounter(World(Place.make("wind")), life.seen); s.grow(by: life); let c = s.clearing, edge = s.clear(c.x + 7 * cos(c.side), c.z - 7 * sin(c.side), 0.6)
        var b = Beside(); b.cues[life.seen.beings[0].id] = cue(c.x - 0.8, c.z); b.cues[Self.guest] = cue(c.x + 0.8, c.z, from: (edge.x, edge.z, c.side - 1.57)); s.beside = b
        s.guests = [Being(id: Self.guest, name: "Umber", stage: "LifeStage_Adult", hatched: now - 60 * 86400, place: "PlaceKind_Clearing")]
        for n in s.needs { if let f = n.id == Self.guest ? Form(drawn: "umber", day: 60) : life.form(of: n.id, at: nil) { s.grown(Outer(f, few: n.few), for: n.id) } }
        return (s, life, c)
    }
    private func far(_ s: Encounter) -> Double { let a = s.figure!.at, b = s.figure(of: Self.guest)!.at; return hypot(a.x - b.x, a.z - b.z) }

    @Test func aGuestWalksInFromTheEdge() {
        var (s, _, c) = comes(); let f = s.figure(of: Self.guest)!; #expect(hypot(f.at.x - c.x, f.at.z - c.z) > 5, "it stands where it comes from, and not in the middle"); s.step(1 / 30); #expect(s.needs.isEmpty && s.parts.count == 2)
        for _ in 0..<(25 * 30) { s.step(1 / 30) }; let g = s.figure(of: Self.guest)!; #expect(hypot(g.at.x - c.x - 0.8, g.at.z - c.z) < 1.2); #expect(far(s) > 0.5); #expect(!g.going)
        // Both are in the picture, all of them.
        for f in s.crowd { let p = s.seen(f.middle); #expect(p.x > 0.08 && p.x < 0.92 && p.y > 0.2 && p.y < 0.95, "\(p)") }
    }
    @Test func lifeIsHeardAgainOnceTheyAreGone() {
        var (s, life, _) = comes(); let mine = life.seen.beings[0].id; s.beside!.cues[mine]!.action = "Action_Race"; s.step(1 / 30); #expect(s.who?.activity?.action == "Action_Race" && s.who?.id == mine)
        var l = life.seen; l.beings[0].activity = .init(id: 77, action: "Action_Sleep", doer: mine, began: now, ends: now + 999); s.tell(l); s.step(1 / 30); #expect(s.who?.activity?.action == "Action_Race", "as long as the visit lasts it is for the visit to say")
        s.guests = []; s.beside = nil; s.step(1 / 30); #expect(s.who?.activity?.action == "Action_Sleep" && s.parts.count == 1)
    }
    /// One had walked away by oneself as a friend is called for. Then one is with them again, and life hears that, once.
    @Test func nobodyIsApartOnAVisit() throws {
        let life = StandIn(now: now, as: "known"); var s = Encounter(World(Place.make("wind")), life.seen); s.grow(by: life)
        let to = try #require(s.world.ownPlaces.first { p in var one = s; _ = one.act(.goTo(p), now: now); return one.isApart }); _ = s.act(.goTo(to), now: now); #expect(s.isApart)
        s.beside = Beside(); let asked = s.asks(now: now); #expect(!s.isApart && asked.map(\.kind) == [.walks] && asked.first?.place == life.seen.beings[0].place); let again = s.asks(now: now), leaves = s.act(.goTo(to), now: now)
        #expect(again.isEmpty && leaves.isEmpty, "and nobody leaves as long as somebody is here")
    }
    @Test func aGuestIsNeverLeftOutForOurOwn() {
        let life = StandIn(now: now, as: "family"); var l = life.seen; let b = l.beings[0]; l.beings = [b] + [7, 9, 11, 13].map { Being(id: $0, name: nil, stage: "LifeStage_Adult", hatched: now - 30 * 86400, place: b.place) }
        var s = Encounter(World(Place.make("wind")), l); s.guests = [Being(id: Self.guest, name: nil, stage: "LifeStage_Adult", hatched: 0, place: b.place)]; #expect(s.needs.count == Encounter.most); #expect(s.needs.contains { $0.id == Self.guest } && s.who?.id == b.id)
    }
    @Test func howAGuestFeelsDoesntMakeItSetOutAnew() {
        var (s, _, _) = comes(); for _ in 0..<60 { s.step(1 / 30) }; let was = s.figure(of: Self.guest)!.at; var g = s.guests[0]; g.states["State_Delight"] = 0.9; s.guests = [g]; let at = s.figure(of: Self.guest)!.at; #expect(was == at); s.step(1 / 30); #expect(s.figure(of: Self.guest)!.going)
    }
    /// A nest that nobody taps: a hand comes and shows it, there where it lies. What is heard of it is heard, and a tap is felt.
    @Test func aHandShowsTheNest() {
        var (s, _, c) = comes(); func live(_ seconds: Double, shows: Bool) -> Bool { var came = false; for _ in 0..<Int(seconds * 30) { var b = s.beside ?? Beside(); b.shows = shows ? V3(c.x, 0, c.z) : nil; s.beside = b; s.step(1 / 30); came = came || s.shown != nil }; return came }
        #expect(!live(9, shows: true)); #expect(live(3, shows: true)); let q = s.seen(V3(c.x, 0, c.z)); #expect(s.shown.map { abs($0.x - q.x) < 0.02 && abs($0.y - q.y) < 0.02 } == true); #expect(!live(15, shows: false))
        let was = s.hears.count; s.hear(EggNote(kind: .straw, loud: 0.5, felt: true)); #expect(s.hears.count == was + 1)
    }
    /// The egg that the two have built a nest for lies there as one of life's own, and nowhere else, also when the app is opened again. An egg that is found lies where it always did.
    @Test func anEggStaysInItsNest() {
        var (s, life, c) = comes(), l = life.seen; let egg = Being(id: 77, name: nil, stage: "LifeStage_Egg", hatched: nil, place: Beginning.of("wind").place), there = Spot(c.x + 0.05, c.z + 1)
        func lies(_ s: inout Encounter) -> Double { s.grown(Outer(Form(drawn: "umber", day: nil, ripe: 0.7)!), for: 77); for _ in 0..<30 { s.step(1 / 30) }; let p = s.figure(of: 77)!.at; return hypot(p.x - there.x, p.z - there.z) }
        var other = s; s.nest = there; #expect(s.nestled == 0); l.beings.append(egg); l.now += 1; s.tell(l); let far = lies(&s); #expect(far < 0.05 && s.nestled == 1, "\(far)")
        s.nest = nil; s.tell(l); #expect(s.nestled == 1); var again = Encounter(World(Place.make("wind")), l, kept: s.kept); let still = lies(&again); #expect(still < 0.05 && again.nestled == 1, "\(still)")
        other.tell(l); let found = lies(&other); #expect(found > 0.3 && other.nestled == 0, "\(found)")
    }
    @Test func signsAreSeenWithoutTheBall() {
        var (s, _, _) = comes(); s.guests = []; s.step(1 / 30); let n = s.picture(0.46).items.count; s.beside!.hidesBall = true; s.step(1 / 30); #expect(s.picture(0.46).items.count == n - 1)
    }
}
