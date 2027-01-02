// The game between hands and life: what is asked for, what is seen of it, and that nobody is left out.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

private let now: Second = 1_800_000_000
private func scene(_ life: StandIn = StandIn(now: now)) -> Encounter { var s = Encounter(World(wind), life.seen); s.grow(by: life); for _ in 0..<60 { s.step(1 / 60) }; _ = s.picture(0.46); return s }
/// Its body, once for all tests: growing one takes a while without optimizing.
private let pip = [1: Outer(StandIn(now: now).form(of: 1, at: nil)!)]
private extension World { func picture0() -> Picture { var w = self; return w.picture(0.46) } }
private func acts(_ r: [Request]) -> [Act] { r.compactMap { $0.kind == .act ? $0.act : nil } }

@Suite struct Border {
    /// Every act is one of the ontology's for a caretaker, but for those the ontology doesn't have yet.
    @Test func actsAreTheOntologys() throws {
        let soon = ["Action_Call", "Action_CallTheWind", "Action_WarmAStone", "Action_CallTheLights", "Action_SendTheLight", "Action_CallAWave", "Action_StirTheSky", "Action_CallTheRain", "Action_WakeTheEcho", "Action_CallTheCloud"] // written already, and on their way into this branch
        struct Action: Decodable { let id: String, by: String?; enum CodingKeys: String, CodingKey { case id = "@id", by = "performedBy" } }
        struct File: Decodable { let graph: [Action]; enum CodingKeys: String, CodingKey { case graph = "@graph" } }
        let samples = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../ontology/samples")
        let all = try ["behavior", "health", "family"].flatMap { try JSONDecoder().decode(File.self, from: Data(contentsOf: samples.appending(path: $0 + ".jsonld"))).graph }.filter { $0.by == "Caretaker" }.map { $0.id.replacingOccurrences(of: "life:", with: "") }
        for a in Act.allCases { #expect(all.contains(a.rawValue) || soon.contains(a.rawValue), "\(a.rawValue)") }
        for c in Country.all { #expect(all.contains(c.word.act.rawValue) || soon.contains(c.word.act.rawValue), "\(c.word.act.rawValue)") }
    }
    /// What happened, second by second: said whenever one of these fails, because it may only fail somewhere else.
    private func told(_ l: StandIn) -> Comment {
        let a = l.seen.beings[0].activity
        return "now +\(l.seen.now - now), \(a.map { "\($0.action) \($0.id) from +\($0.began - now) to +\($0.ends - now)" } ?? "nothing"), over: \(l.seen.outcomes.map { "\($0.action) \($0.id) \($0.end) at +\($0.at - now)" }), applied \(l.seen.applied.count)"
    }
    private func cuddle(at s: Second) -> Request { .act(.cuddle, other: 1, at: now + s) }
    /// It is the same on its way out of an array, a copy and a file as it was when it was made.
    @Test func aRequestIsntChangedOnItsWay() throws {
        for r in [cuddle(at: 1), .stop(.cuddle, other: 1, at: now + 1), .name("Pip", for: 1, at: now + 1), .act(.playCatch, other: nil, thing: "ThingKind_Ball", which: 2, howWell: 0.4, at: now + 2, spot: Spot(1, 2))] {
            let out = [r, r].sorted { $0.at < $1.at }[1]; #expect(out == r && out.at == r.at && out.id == r.id); #expect(try JSONDecoder().decode(Request.self, from: JSONEncoder().encode(r)) == r)
        }
        // Through life itself, each kind: what has a name inside must not come out as something else.
        var l = StandIn(now: now); l.ask(.name("Umbra", for: 1, at: now)); l.live(until: now + 1); #expect(l.seen.beings[0].name == "Umbra", told(l)); l.ask(.stop(.cuddle, other: 1, at: now + 1)); l.live(until: now + 2); #expect(l.seen.applied.count == 2 && l.seen.beings[0].activity?.action != "Action_Cuddle", told(l))
    }
    @Test func aRequestIsTakenInItsSecond() {
        var l = StandIn(now: now); let r = cuddle(at: 1); l.ask(r); l.live(until: now + 1); #expect(l.seen.applied.isEmpty, told(l))
        l.live(until: now + 2); #expect(l.seen.applied == [r.id], told(l)); #expect(l.seen.beings[0].activity?.action == "Action_Cuddle", told(l)); #expect(l.seen.beings[0].activity?.began == now + 1, told(l))
        l.live(until: now + 3); #expect(l.seen.beings[0].activity?.action == "Action_Cuddle", told(l))
    }
    /// When the app was open changes nothing: many seconds at once are the same as one after the other.
    @Test func livingAtOnceIsTheSame() {
        for first in [0, 1, 7, 30] as [Second] {
            var a = StandIn(now: now), b = a; for (i, act) in [Act.call, .cuddle, .feed, .praise].enumerated() { let r = Request.act(act, other: 1, at: now + first + Second(i * 9)); a.ask(r); b.ask(r) }
            a.live(until: now + 90); for s in 1...90 { b.live(until: now + Second(s)) }; #expect(a.seen == b.seen, told(a)); #expect(a.seen.applied.count == 4, told(b))
        }
    }
    @Test func theSameRequestTwiceDoesNothing() {
        var l = StandIn(now: now); let r = cuddle(at: 1); l.ask(r); l.ask(r); l.live(until: now + 3); let a = l.seen.beings[0].activity; #expect(a?.action == "Action_Cuddle", told(l))
        l.ask(r); l.live(until: now + 6); #expect(l.seen.beings[0].activity?.id == a?.id, told(l)); #expect(l.seen.applied == [r.id], told(l))
    }
    /// The worst that can happen here is that something asked for is gone and nobody notices.
    @Test func nothingIsLostSilently() async {
        struct Forgets: Life {
            var seen: Seen, times: Int, box: [Request] = []
            init(now: Second) { seen = Seen(now: now); times = 0 }
            init(saved: Data) { seen = Seen(now: now); times = 0 }
            init(_ n: Int) { seen = Seen(now: now); times = n }
            func saved() -> Data { Data() }
            func form(of id: EntityID, at: Second?) -> Form? { nil }
            mutating func ask(_ r: Request) { if times > 0 { times -= 1 } else { box.append(r) } }
            mutating func live(until s: Second) { seen.now = max(seen.now, s); for r in box { seen.applied.append(r.id) }; box = [] }
        }
        let r = cuddle(at: 1), once = Keeper(Forgets(1)), always = Keeper(Forgets(999)); await once.ask(r); await always.ask(r)
        #expect(await once.live(until: now + 2).applied.isEmpty); #expect(await once.live(until: now + 3).applied == [r.id]); #expect(await once.live(until: now + 4).applied == [r.id])
        for s in 2...9 { _ = await always.live(until: now + Second(s)) }; #expect(await always.lost == [r]); #expect(await once.lost.isEmpty)
    }
    @Test func goesOnFromWhatWasSaved() throws {
        var l = StandIn(now: now); l.live(until: now + 500); var m = try StandIn(saved: l.saved()); #expect(m.seen == l.seen); l.live(until: now + 900); m.live(until: now + 900); #expect(m.seen == l.seen)
        m.live(until: now); #expect(m.seen.now == now + 900); m.live(until: now + 400_000); #expect(m.seen.now == now + 400_000)
    }
    @Test func aKeeperLivesBeside() async { let k = Keeper(StandIn(now: now)); #expect(await k.live(until: now + 30).now == now + 30) }
}

@Suite struct Gestures {
    private func tap(_ u: Under, hold: Double = 0.1) -> [Deed] { var h = Hands(); var d = h.down(.init(1, 100, 400), at: 0, under: u); for i in 0...Int(hold * 60) { d += h.wait(until: Double(i) / 60) }; return d + h.up(1, at: hold, height: 850) }
    private func drag(_ u: Under, _ dx: Double, _ dy: Double, _ seconds: Double) -> [Deed] {
        var h = Hands(); var d = h.down(.init(1, 100, 400), at: 0, under: u); let n = max(2, Int(seconds * 60))
        for i in 1...n { let t = seconds * Double(i) / Double(n); d += h.wait(until: t); d += h.moved(.init(1, 100 + dx * Double(i) / Double(n), 400 + dy * Double(i) / Double(n)), at: t) }
        return d + h.up(1, at: seconds, height: 850)
    }
    @Test func taps() {
        #expect(tap(.ground(Spot(1, 2))) == [.call(Spot(1, 2))]); #expect(tap(.sky).isEmpty); #expect(tap(.somebody) == [.tap]); #expect(tap(.thing(2)) == [.take(2), .letFall])
        #expect(tap(.ground(Spot(1, 2)), hold: 1) == [.raiseHand]); #expect(tap(.somebody, hold: 1) == [.touch, .letGo])
    }
    @Test func whoeverDrawsLooks() {
        let slow = drag(.sky, 200, 10, 0.8); var way = 0.0; for d in slow { if case .look(let x, _) = d { way += x } }; #expect(slow.allSatisfy { $0.kind == .look }); #expect(abs(way - 200) < 1)
        for u in [Under.ground(Spot(0, 0)), .own(3), .sky] { let quick = drag(u, 220, 5, 0.12); #expect(quick.allSatisfy { $0.kind == .look } && quick.count > 3) }
        // Also after it has rested.
        var h = Hands(); _ = h.down(.init(1, 100, 400), at: 0, under: .ground(Spot(0, 0))); #expect(h.wait(until: 1) == [.raiseHand]); #expect(h.moved(.init(1, 140, 400), at: 1.1) == [.look(40, 0)] && h.moved(.init(1, 150, 400), at: 1.2) == [.look(10, 0)] && h.up(1, at: 1.3, height: 850).isEmpty)
    }
    @Test func strokingHoldsOn() { let d = drag(.somebody, 60, 0, 0.6); #expect(d.first == .touch && d.last == .letGo && d.dropFirst().dropLast().allSatisfy { $0.kind == .touch }) }
    @Test func flicking() {
        let d = drag(.thing(2), 40, -300, 0.15); guard d.count == 2, d[0] == .take(2), case .throwIt(let x, let y)? = d.last else { Issue.record("no throw: \(d)"); return }; #expect(x > 0 && y < -2)
        // Carried slowly it falls, and so it does if the finger stops before it lets go, or if a call comes in.
        #expect(drag(.thing(2), 40, -300, 1.5) == [.take(2), .letFall]); var h = Hands(); _ = h.down(.init(1, 100, 400), at: 0, under: .thing(2)); for i in 1...6 { _ = h.moved(.init(1, 100, 400 - Double(i) * 50), at: Double(i) / 60) }; #expect(h.up(1, at: 0.4, height: 850) == [.letFall])
        h = Hands(); _ = h.down(.init(1, 1, 1), at: 0, under: .thing(2)); #expect(h.taken() == [.letFall] && h.quiet)
    }
    @Test func twoFingersComeNearer() {
        var h = Hands(); _ = h.down(.init(1, 100, 400), at: 0, under: .sky); _ = h.down(.init(2, 200, 400), at: 0.05, under: .sky)
        guard case .nearer(let k)? = h.moved(.init(2, 300, 400), at: 0.1).first else { Issue.record("no pinch"); return }; #expect(abs(k - 0.5) < 1e-9)
        #expect(h.up(2, at: 0.2, height: 850).isEmpty && h.up(1, at: 0.2, height: 850).isEmpty && h.quiet)
    }
    @Test func aCallLetsGo() { var h = Hands(); _ = h.down(.init(1, 1, 1), at: 0, under: .somebody); _ = h.wait(until: 1); #expect(h.taken() == [.letGo] && h.quiet) }
    /// Whatever a gesture can do, a word at the bottom edge can do as well.
    @Test func everyDeedHasAWord() {
        var s = scene(); var kinds = Set(s.offers(all: true).compactMap { $0.deed()?.kind }); _ = s.act(.touch, now: now); kinds.formUnion(s.offers(all: true).compactMap { $0.deed()?.kind })
        s.open(true); kinds.formUnion(s.offers(all: true).compactMap { $0.deed()?.kind }); kinds.formUnion([Word.knock, .leave].compactMap { $0.deed()?.kind }); #expect(kinds == Set(Deed.Kind.allCases))
        for w in s.offers(all: true) { #expect(Words.all.word(w, in: "wind") != "?" && !Words.all.aloud(w, in: "wind").isEmpty) }
    }
}

@Suite struct Seeing {
    @Test func deedsBecomeRequests() {
        var s = scene(); #expect(acts(s.act(.call(Spot(1, 0)), now: now)) == [.call]); #expect(s.act(.look(5, 0), now: now).isEmpty)
        let r = s.act(.give(.fruit), now: now)[0]; #expect(r.at == now && r.spot != nil); #expect(r.act == .feed && r.other == 1 && r.thing == "ThingKind_Apple" && r.which == nil)
        #expect(acts(s.act(.touch, now: now)) == [.cuddle] && s.act(.touch, now: now).isEmpty); let o = s.act(.letGo, now: now)[0]; #expect(o.kind == .stop && o.act == .cuddle)
        #expect(s.act(.letGo, now: now).isEmpty)
    }
    /// Each country has an act of its own, and the ball says which one it is only if it was touched itself.
    @Test func whatIsAskedComesFromData() {
        var s = scene(); #expect(acts(s.act(.happen(1), now: now)) == [Act(rawValue: "Action_CallTheWind")]); #expect(Words.all.word(.country, in: "heath") == "Warmth")
        func which(_ d: Deed) -> EntityID? { s.act(d, now: now)[0].which }
        #expect(which(.rollBall) == 2 && which(.take(2)) == 2 && which(.throwIt(0.2, -1)) == 2 && which(Word.gift(.ball).deed()!) == nil)
    }
    @Test func aHandFeelsIt() {
        var l = StandIn(now: now), s = scene(l); _ = s.act(.touch, now: now); _ = s.act(.stroke(60), now: now); _ = s.act(.letGo, now: now); #expect(s.felt() == [.touched, .stroked] && s.felt().isEmpty); var answered = 0
        for second in 1...200 {
            if second % 20 == 0 { for r in s.act(.call(nil), now: now + Second(second)) { l.ask(r) } }
            l.live(until: now + Second(second)); s.tell(l.seen); answered += s.felt().filter { $0 == .answered }.count
        }
        #expect(answered > 2 && answered <= 10)
    }
    /// Its blanket hangs on the tree until somebody has it, and the birds come and go with how it feels.
    @Test func theSkyKnowsHowItFeels() {
        var l = StandIn(now: now).seen; func birds(_ change: (inout Being) -> Void, hour: Double = 0) -> [Double] {
            change(&l.beings[0]); var s = Encounter(World(wind, hour: hour), l, bodies: pip); for _ in 0..<900 { s.step(1 / 60) }
            let p = s.picture(0.46); #expect(p.items.contains { $0.surface == .cloth }); return stride(from: 0, to: p.birds.count, by: 3).map { i in let b = p.birds[i], c = s.figure!.at; return length(V3(Double(b.x), Double(b.y), Double(b.z)) - c) }
        }
        func sits(_ l: Seen) -> Bool { var m = l, n = 0; for signs in [[], ["WarningSign_Limping"]] { m.beings[0].signs = signs; var s = Encounter(World(wind), m, bodies: pip); for _ in 0..<900 { s.step(1 / 60) }; n = s.picture(0.46).items.filter { $0.surface == .prop }.count - n }; return n == 1 }
        let calm = birds { _ in }, glad = birds { $0.states["State_Delight"] = 1 }, sad = birds { $0.states["State_Delight"] = 0; $0.signs = ["WarningSign_Limping"] }, afraid = birds { $0.signs = ["WarningSign_Cowering"] }
        #expect(sits(l)); #expect(calm.count == 6 && calm.min()! > 4 && glad.max()! < 7 && sad[0] < 1.2 && sad[1] > 4 && afraid.min()! > 18, "\(calm) \(glad) \(sad) \(afraid)"); #expect(birds({ $0.signs = [] }, hour: 1).isEmpty)
        l.things[1].heldBy = 1; var s = Encounter(World(wind), l, bodies: pip); s.step(1 / 60); #expect(!s.picture(0.46).items.contains { $0.surface == .cloth })
    }
    @Test func aGoodThrowIsWorthMore() {
        func well(_ x: Double, _ y: Double) -> Double { var s = scene(); _ = s.act(.take(2), now: now); return s.act(.throwIt(x, y), now: now)[0].howWell ?? -1 }
        let all = stride(from: -3.0, through: 0, by: 0.25).map { well(0.4, $0) }; #expect(all.allSatisfy { $0 >= 0 && $0 <= 1 } && all.max()! > 0.9, "\(all)") // wherever they stand just then, one can throw it to them
        for (x, y) in [(0, 2.5), (-2.5, 0.2)] { #expect(well(x, y) < all.max()! - 0.2, "\(x) \(y): \(well(x, y))") } // and not toward ourselves, or to where nobody is
    }
    /// Half an hour with somebody: it goes where it is called, never leaves the ground or the picture, there is always sky, and its words are there.
    @Test func livesForAWhile() {
        var l = StandIn(now: now), s = scene(l), said = Set<String>(), worst = 0.0, cut = 0, walked = 0; s.world.cloth = nil // it has a test of its own, and takes long without optimizing
        for second in 1...1500 {
            if second % 47 == 0 { for r in s.act(.call(Spot(Double(second % 5) - 2, 0)), now: now + Second(second)) { l.ask(r) } }
            if second % 131 == 0 { for d in [Deed.take(2), .throwIt(0.3, -1.5)] { for r in s.act(d, now: now + Second(second)) { l.ask(r) } } }
            l.live(until: now + Second(second)); s.tell(l.seen)
            for _ in 0..<20 { s.step(1 / 20) }
            let p = s.picture(0.46), f = s.figure!, b = f.at, e = s.world.eye; walked += f.going ? 1 : 0; #expect(b.x.isFinite && f.tall > 0.3 && f.tall < 2.5, "\(second): \(f.tall)"); #expect(s.parts.count == 1)
            let q = s.world.follow.seen(f.middle); #expect(q.far > 1 && q.far < 22, "\(second)"); if second > 5 { worst = max(worst, abs(q.x - 0.5)); let r = e.right * f.wide(e.right), ends = [r, r * -1].map { s.world.follow.seen(f.middle + $0).x }; if ends.min()! < 0 || ends.max()! > 1 { cut += 1 } }
            let down = tan(asin(-Double(p.frame.ahead.y))) / e.half / 2; #expect(0.5 - down > (f.lies == nil ? 0.06 : 0.02) && 0.5 - down < 0.48, "\(second): \(0.5 - down), \(l.seen.beings[0].activity?.action ?? "-") at \(b.x) \(b.z), eye \(e.at)"); let t = s.line; said.insert(t.spoken); #expect(t.says.isEmpty && t.small.isEmpty && t.name == "Pip" && t.spoken.hasSuffix(".") && t.spoken.split(separator: " ").count <= 13 && t.spoken.rangeOfCharacter(from: .decimalDigits) == nil, "\(t)")
        }
        #expect(said.count > 8); #expect(worst < 0.75, "\(worst)"); #expect(cut < 65, "cut off for \(cut) seconds"); #expect(walked > 160, "\(walked)")
    }
    @Test func comesWhenCalled() {
        var l = StandIn(now: now), s = scene(l), came = false
        for second in 1...400 where !came {
            if second % 20 == 0 { for r in s.act(.call(Spot(1.4, 0.6)), now: now + Second(second)) { l.ask(r) } }
            l.live(until: now + Second(second)); s.tell(l.seen); for _ in 0..<60 { s.step(1 / 60) }
            let b = s.figure!.at; came = hypot(b.x - 1.4, b.z - 0.6) < s.figure!.front + 0.5 && s.offers().contains(.touch) // with its nose where the finger was
        }
        #expect(came)
    }
    @Test func fingersFindIt() {
        let s = scene(), q = s.world.follow.seen(s.figure!.middle)
        #expect(s.under(q.x, q.y) == .somebody); #expect(s.under(0.5, 0.02) == .sky); guard case .ground(let g) = s.under(0.5, 0.95) else { Issue.record("no ground"); return }; #expect(abs(g.x) < 6)
    }
    @Test func helpComesFirst() {
        var l = StandIn(now: now).seen; l.beings[0].signs = ["WarningSign_Listless", "WarningSign_Sneezing"]; l.beings[0].states["State_Hunger"] = 0.8; let s = Encounter(World(wind), l)
        #expect(s.hand == [.broth, .fruit, .medicine, .cheese]); #expect(s.line == .init(says: "Pip is starving", aloud: "Pip is starving. Give it broth."))
    }
}

/// Whoever lives here has a real body: app/Beasts grows it, and the game only says where it goes and what it does.
@Suite struct Bodies {
    private func being(_ id: EntityID, _ place: String = "Clearing", does: String? = nil, with other: EntityID? = nil, doer: EntityID? = nil) -> Being {
        Being(id: id, name: "N", stage: "LifeStage_Adult", hatched: now - 41 * 86400, place: "PlaceKind_" + place, activity: does.map { Activity(id: id * 10 + $0.count, action: "Action_" + $0, doer: doer ?? id, other: other, began: now - 5, ends: now + 900) })
    }
    private let all = StandIn(now: now, as: "family")
    /// Four of them, of four sizes: nobody stands in anybody, and the first one is in the picture with whoever is near.
    @Test func thereIsRoomForFour() {
        var l = all.seen; l.beings = [7, 1, 6, 5, 9].map { being($0) }; var s = Encounter(World(wind), l); #expect(s.needs.map(\.id) == [7, 1, 6, 5] && s.needs.allSatisfy { $0.few && !$0.hatches }); s.grow(by: all); #expect(s.needs.isEmpty); for _ in 0..<240 { s.step(1 / 30) }
        #expect(s.parts.count == 4); _ = s.picture(0.46); let at = s.parts.compactMap { p -> SIMD4<Float>? in if case .body(_, let b) = p { b.middle } else { nil } }; for i in at.indices { for j in 0..<i { let d = at[i] - at[j]; #expect((d.x * d.x + d.z * d.z).squareRoot() > 0.6, "\(i) \(j)") }; let q = s.world.follow.seen(V3(Double(at[i].x), Double(at[i].y), Double(at[i].z))); #expect(q.x > 0 && q.x < 1 && q.y > 0.2 && q.y < 0.95, "\(i): \(q)") }
        // One of them leaves. The others stay where they are, and have all of their triangles again only when they are alone.
        let was = s.figure!.at; l.beings = [being(7)]; l.now += 1; s.tell(l); #expect(s.figure!.at == was && s.needs.map(\.few) == [false])
    }
    /// Whoever snuggles up to somebody goes there, and a guest is somebody whom life doesn't know.
    @Test func withSomebodyElse() {
        var l = all.seen; l.beings = [being(1, "Den", does: "SnuggleUp", with: 7)]; var s = Encounter(World(wind), l); s.guests = [being(7)]; s.grow(by: all); #expect(s.who?.id == 1 && s.parts.count == 2); for _ in 0..<600 { s.step(1 / 30) }
        let b = s.parts.compactMap { p -> SIMD4<Float>? in if case .body(_, let b) = p { b.middle } else { nil } }; #expect(b.count == 2); let d = b[0] - b[1], far = (d.x * d.x + d.z * d.z).squareRoot(); #expect(far > 0.3 && far < 4, "\(far)"); s.guests = []; s.step(1 / 30); #expect(s.parts.count == 1)
    }
    /// Everybody is where they live, and only there.
    @Test func everybodyHasACountry() { let s = all.seen; #expect(s.there("wind").beings.map(\.id) == [1] && s.there("marsh").beings.map(\.id) == [9] && s.lives(in: "marsh") && !s.lives(in: "snow")); #expect(StandIn(now: now).seen.there("marsh", home: "marsh").beings.count == 1 && !StandIn(now: now).seen.lives(in: "marsh")); #expect(Set(Elsewhere.all.filter(\.isThere).map(\.id)) == Countries.whole && Countries.whole.isSuperset(of: ["marsh", "wind"])) }
    /// A newborn is small, somebody old is as large as it was, and after half an hour one sees that it has grown.
    @Test func itGrows() {
        func tall(_ day: Double) -> Double { var l = all.seen; l.beings = [being(1)]; var s = Encounter(World(wind), l, bodies: [1: Outer(Form(drawn: "pip", day: day)!)]); for _ in 0..<60 { s.step(1 / 30) }; return s.figure!.tall }
        #expect(tall(0) < tall(6) && tall(6) < tall(40) && tall(125) > tall(40) * 0.5); var l = StandIn(now: now), s = Encounter(World(wind), l.seen); s.grow(by: l); #expect(s.needs.isEmpty); l.live(until: now + 2000); s.tell(l.seen); #expect(s.needs.map(\.id) == [1]); let was = s.figure!.at; s.grow(by: l); #expect(s.needs.isEmpty && s.figure!.at == was)
    }
    /// The camera comes near to whoever is small, lies there or needs help, and the tree never hangs behind the words.
    @Test func theCameraComesNear() {
        func look(_ what: String, _ place: String? = nil) -> (Encounter, far: Double) { let l = StandIn(now: now, as: what); var q = l.seen; if let place { q.beings[0].place = "PlaceKind_" + place }; var s = Encounter(World(wind), q); s.grow(by: l); for _ in 0..<150 { s.step(1 / 30) }; _ = s.picture(0.46); return (s, s.world.follow.seen(s.figure!.middle).far) }
        let day = look("known"), ill = look("starving"), evening = look("evening"), egg = look("egg"), young = look("hatched"); #expect(ill.far < day.far * 0.9 && evening.far < day.far * 0.9 && egg.far < 4 && young.far < day.far * 0.6, "\(day.far) \(ill.far) \(evening.far) \(egg.far) \(young.far)")
        for w in ["known", "starving", "evening", "gone", "egg"] { for p in ["Clearing", "Den", "Thicket", "StreamBank"] { let s = look(w, p).0; #expect(s.behindWords < (p == "Den" ? 0.6 : 0.25), "\(w) \(p): \(s.behindWords)") } }
    }
}

@Suite struct Chapters {
    private func lived(_ what: String, kept: Kept = Kept()) -> (StandIn, Encounter) { let l = StandIn(now: now, as: what); var s = Encounter(World(wind), l.seen, kept: kept); s.grow(by: l); for _ in 0..<30 { s.step(1 / 60) }; return (l, s) }
    private func says(_ e: Encounter, _ key: String) -> Bool { let n = e.who?.name ?? "", p = Pages.words; return p.has(key) && e.line == .init(says: p.one(key, n), aloud: p.aloud(key, n)) }
    /// Nothing is written of an egg, and what is spoken goes by how far it is open. Only a tap does something.
    @Test func whatIsSaidOfAnEgg() {
        var (_, s) = lived("egg"); #expect(s.line.isEmpty && s.line.spoken == Beginning.of("wind").found[0] && s.offers() == [.knock]); #expect(s.act(.touch, now: now).isEmpty && s.act(.tap, now: now).isEmpty && s.act(.call(nil), now: now).isEmpty && s.chapter == .egg(0))
        for n in 1...12 { _ = s.act(.knock, now: now); for _ in 0..<20 { s.step(1 / 60) }; #expect(says(s, n < 8 ? "egg.cracked" : n < 12 ? "egg.looks" : "egg.opens"), "\(n): \(s.line)") }; #expect(s.offers().isEmpty); for _ in 0..<120 { s.step(1 / 20) }; #expect(says(s, "egg.opens")) // as long as life says that nobody has come out
    }
    /// It hatched while nobody was looking. Whoever looks again still has an egg, and is the first it sees.
    @Test func nobodyMissesTheHatching() {
        let kept = lived("egg").1.kept, young = StandIn(now: now, as: "hatched"); var s = Encounter(World(wind), young.seen, kept: kept); #expect(s.needs.map(\.hatches) == [true]); s.grow(by: young); #expect(says(s, "egg.looks") && s.chapter == .egg(11)); _ = s.act(.knock, now: now); s.step(1 / 60); #expect(says(s, "egg.opens") && s.offers().isEmpty)
        for _ in 0..<40 { s.step(1 / 20) }; #expect(s.line == .init() && s.figure!.out && s.parts.count > 4); for _ in 0..<90 { s.step(1 / 20) }; #expect(says(s, "egg.out") && s.offers() == [.nameIt]); s.met(); #expect(s.chapter == .living && s.kept.awaited.isEmpty && s.offers().contains(.nameIt))
        #expect(lived("hatched").1.chapter == .living) // nobody here has ever waited for this one
    }
    @Test func goodbyes() {
        var (_, s) = lived("gone"); #expect(s.chapter == .gone(old: true)); var l = s.line; #expect(l.says == "Pip has died." && l.small == "It lived for a hundred and thirty-one days, and you were there." && l.after.isEmpty && l.spoken.hasSuffix(Beginning.of("wind").stays[0])); #expect(s.offers() == [.days, .leave] && s.act(.touch, now: now).isEmpty && s.act(.call(nil), now: now).isEmpty); guard case .flowers(_, let f)? = s.parts.first else { Issue.record("no flowers"); return }; #expect(s.parts.count == 1 && f.mesh.corners.count > 10000 && f.mesh.corners.allSatisfy { abs(Double($0.x) - s.figure!.at.x) < 2.5 && abs(Double($0.z) - s.figure!.at.z) < 2.5 })
        _ = s.act(.part, now: now); #expect(s.chapter == .empty && s.kept.parted == [1] && s.line == .init() && s.offers().isEmpty); s.step(1 / 60); _ = s.picture(0.46)
        var next = StandIn(now: now, as: "egg").seen; next.beings[0] = Being(id: 2, name: nil, stage: "LifeStage_FreshEgg", hatched: nil, place: "PlaceKind_Clearing"); s.tell(next); #expect(s.line.isEmpty && s.line.spoken == Beginning.of("wind").next[0])
        let (_, lost) = lived("early"); let cloth = lost.world.picture0().cloth, land = wind.land; #expect(lost.parts.isEmpty && !cloth.isEmpty && cloth.allSatisfy { Double($0.y) - land.y(Double($0.x), Double($0.z)) < 0.25 }) // no flowers, and its blanket lies there
        l = lost.line; #expect(l.says == "Pip has died." && l.small.hasSuffix("It lived for nine days.") && l.small.contains("cold") && l.after.count == 2)
        #expect(says(lived("old").1, "old.near") && lived("old").1.offers().contains(.call)); #expect(says(lived("evening").1, "old.evening"))
    }
    /// Life only hears that a warning was seen if it is one, of whom and since when.
    @Test func warningsAreSeen() { var l = StandIn(now: now, as: "freezing"); let b = l.seen.beings[0], r = Request.saw(b.ails[0], of: b.id, at: now); #expect(r.illness == "Illness_Hypothermia" && r.since == b.ails[0].since && r.other == 1); l.ask(r); l.live(until: now + 2); #expect(l.seen.beings[0].ails[0].seen); #expect(Encounter(World(wind), l.seen).hand == [.warmth, .blanket]) }
}

@Suite struct Paging {
    private let p = Pages.words
    @Test func onlyWhatLifeKnows() {
        let b = StandIn(now: now).seen.beings[0]; #expect(p.close(b).isEmpty && p.can(b).isEmpty && p.grew(b, now: now).isEmpty)
        let k = StandIn(now: now, as: "known").seen.beings[0]; #expect(p.close(k).map(\.1) == ["Its blanket, when it thunders", "The water, when it is tired", "You"]); #expect(p.can(k) == ["When you raise your hand, it rolls over.", "When you call, it comes."]); #expect(p.grew(k, now: now).map(\.1) == ["Egg", "The first day", "The sixth day", "Now"]); #expect(p.age(k, now: now) == "Forty-one days old")
        var s = b; s.experiences = [.init(at: now - 99, event: "Action_Unheard", place: "", says: "Said by life.")] + s.experiences.prefix(1); #expect(p.days(s, now: now).map(\.says)[1] == "Said by life." && p.days(s, now: now).contains { $0.when == "The first day" })
    }
    @Test func daysHaveOrder() { #expect([1, 5, 20, 21, 30, 41, 100, 101, 112].map(Pages.ordinal) == ["first", "fifth", "twentieth", "twenty-first", "thirtieth", "forty-first", "a hundredth", "a hundred and first", "a hundred and twelfth"]) }
    /// Parents sit deeper than their children, everybody has a seat, and nobody sits on anybody.
    @Test func aFamilyHasRoots() {
        let f = StandIn(now: now, as: "family").seen.family, r = Roots(f); #expect(r.seats.count == 5 && r.roots.count == 4 && r.seats[0].kin.name == "Freckle"); #expect(r.roots.allSatisfy { r.seats[$0.parent].y > r.seats[$0.child].y + 100 })
        var big: [Kin] = []; for i in 0..<60 { big.append(Kin(id: i, name: nil, parents: i < 8 ? [] : [i / 2, i / 2 + 1], born: Second(i))) }; let b = Roots(big); #expect(b.seats.count == 60)
        for i in b.seats.indices { for j in 0..<i { let d = (b.seats[i].x - b.seats[j].x, b.seats[i].y - b.seats[j].y); #expect((d.0 * d.0 + d.1 * d.1).squareRoot() > 136) } }
        _ = Roots([Kin(id: 1, name: nil, parents: [2], born: 0), Kin(id: 2, name: nil, parents: [1], born: 0)]) // nonsense ends as well
    }
    /// The same shapes and colors as in the web version, by the sums that earth.js comes to.
    @Test func theEarthIsTheSame() {
        func sum(_ o: Outline) -> (Int, Double) { let l = o.numbers; return (l.count, l.enumerated().reduce(0) { $0 + $1.element * Double($1.offset % 97 + 1) } / Double(l.count)) }
        func same(_ o: Outline, _ n: Int, _ s: Double, _ what: String) { let (a, b) = sum(o); #expect(a == n && abs(b - s) < 3, "\(what): \(a) \(b), not \(n) \(s)") } // earth.js rounds to a tenth
        for (k, n, s) in [("grass", 240, 5420.2), ("sand", 104, 7468.8), ("reeds", 200, 6268.41), ("steps", 36, 3152.02), ("drift", 56, 5391.54), ("roots", 56, 4699.21), ("plates", 50, 4640.09), ("rice", 170, 5699.12), ("dune", 56, 5754.02), ("meadow", 240, 5501.99)] { same(Earth.edge(.init(rawValue: k)!, wide: 393, high: 46, y: 46, seed: 5, blade: 15), n, s, k) }
        same(Earth.layer(wide: 393, high: 26, deep: 31, seed: 3), 16, 1199.57, "layer"); same(Earth.cut(322, 219, seed: 3), 8, 699.28, "cut"); same(Earth.hollow(94, 86, 86, 78, seed: 1), 44, 1698.76, "hollow"); same(Earth.way([[110, 70], [110, 90], [282, 272], [112, 450], [112, 600]]), 26, 3689.58, "way"); same(Earth.root([150, -140], [136, 30], from: 10, to: 30), 16, 339.5, "root")
        let t = Earth.stone(33, 21, 54, 32, seed: 4); same(t.all, 14, 238.12, "stone"); same(t.low, 12, 219.28, "its dark side")
        for (c, h, s) in [("wind", 0.0, "#e5e4b1 #214742 #214742 #265148 #1d3e3c #234c45 #193738 #1d3e3c #163134 #122930 #326a58 #163134 #2e6152 #142c31"), ("wind", 0.5, "#efcfb5 #34354e #34354e #373751 #2c3046 #35364f #252b40 #2c3046 #20283a #192334 #3f3c58 #20283a #3c3a55 #1b2536"), ("heath", 1, "#c1b8ae #0f111e #0f111e #0f101e #0e1320 #0f111e #0e1421 #0e1320 #0d1622 #0c1723 #100f1d #0d1622 #100f1d #0d1623")] {
            let g = Soil(c, hour: h); #expect([g.faint, g.earth] + g.layers + [g.hollow, g.shade, g.tunnel, g.deep] == s.split(separator: " ").map { Tint(String($0)) }, "\(c) \(h)"); #expect(g.layers.allSatisfy { $0.against(g.paper) > 7 && $0.against(g.faint) > 4.5 })
        }
    }
    /// Everything on the pages is there, or is at least spoken, without digits and without telling anybody what to do, but for somebody in danger.
    @Test func inTheVoiceOfTheArtist() throws {
        let all = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/MorrowCore/Resources/pages.json"))); #expect(all.count > 90); for (k, l) in all { #expect(!l.last!.isEmpty && (l.count == 2 || !l[0].isEmpty), "\(k)"); for s in l { #expect(s.rangeOfCharacter(from: .decimalDigits) == nil && !s.contains("!") && !s.contains("'"), "\(k)") } }
        for a in ["Illness_Hypothermia", "Illness_Starvation", "Illness_Wounds"] { #expect(p.has("gone." + a) && p.has("know." + a)) }
        // Whatever the app asks for by name is there.
        let app = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Morrow").standardizedFileURL, key = try Regex("(?:words\\[|one\\(|aloud\\(|p\\[|text\\()\"([a-z]+(?:\\.[A-Za-z]+)*)\"", as: (Substring, Substring).self)
        // The visit has words of its own. Whoever only stands in says nothing to anybody.
        let visit = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: app.appending(path: "../Friends/Sources/MorrowFriends/Resources/visit.json"))); var asked = 0
        for f in try FileManager.default.contentsOfDirectory(atPath: app.path(percentEncoded: false)).map({ app.appending(path: $0) }) where f.pathExtension == "swift" && !f.lastPathComponent.hasPrefix("StandIn") {
            for m in try String(contentsOf: f, encoding: .utf8).matches(of: key) { let k = String(m.output.1); asked += 1; #expect(p.has(k) || (f.lastPathComponent.hasPrefix("Visit") && visit[k] != nil), "\(f.lastPathComponent): \(k)") }
        }
        #expect(asked > 20, "only \(asked) texts were looked for")
    }
}

@Suite struct Airs {
    @Test func aClothHangsAndBlows() {
        let l = wind.line!; var c = Cloth(from: l.0, to: l.1); for _ in 0..<600 { c.step(1 / 60, wind: (0, 0)) }; let still = c.middle; #expect(abs(c.fall - Cloth.side) < 0.12, "\(c.fall)")
        for _ in 0..<120 { c.step(1 / 60, wind: (2, 9)) }; #expect(c.middle.z > still.z + 0.15); for _ in 0..<2000 { c.step(1 / 60, wind: (0, 0)) }; #expect(length(c.middle - still) < 0.08, "\(length(c.middle - still))")
        #expect(c.corners.allSatisfy { abs(length($0.n) - 1) < 1e-4 } && c.corners.count == 169)
    }
    @Test func ringsOnlyOnWater() {
        var w = World(wind); w.ring(0, 0, 1); #expect(w.rings.allSatisfy { $0.w == 0 }); w.ring(14, -11, 1); #expect(w.rings[0].w == 1)
        var l = StandIn(now: now).seen; l.beings[0].place = "PlaceKind_StreamBank"; l.beings[0].activity = Activity(id: 9, action: "Action_Paddle", doer: 1, began: now, ends: now + 99)
        var s = Encounter(World(wind), l, bodies: pip); for _ in 0..<1800 { s.step(1 / 60) }; #expect(s.world.rings.filter { $0.w > 0.9 && $0.z < 3 }.count >= 5)
    }
    /// The wind in the ears is the one in the grass; birds sleep at night; nothing crackles, and nothing is there when it is off.
    @Test func whatOneHears() {
        func loud(_ set: (inout Bed.Air) -> Void, _ seconds: Int = 4, rate: Double = 24000) -> (all: Double, most: Double, step: Double) {
            var b = Bed(rate: rate); set(&b.air); let n = Int(rate); var sum = 0.0, most = 0.0, step = 0.0, last: Float = 0; let l = UnsafeMutablePointer<Float>.allocate(capacity: n), r = UnsafeMutablePointer<Float>.allocate(capacity: n); defer { l.deallocate(); r.deallocate() }
            for s in 0..<seconds { b.render(l, r, n); for i in 0..<n { let v = Double(l[i]); #expect(v.isFinite); most = max(most, abs(v), abs(Double(r[i]))); step = max(step, abs(Double(l[i] - last))); last = l[i]; if s > 1 { sum += v * v } } }
            return ((sum / Double(n * max(1, seconds - 2))).squareRoot(), most, step)
        }
        let calm = loud { $0.wind = 0.15 }, gust = loud { $0.wind = 1.1 }, walks = loud { $0.wind = 0.15; $0.grass = 1 }, off = loud { $0.loud = 0 }
        #expect(gust.all > calm.all * 2.5 && walks.all > calm.all * 1.05 && off.most == 0 && calm.all > 0.001, "\(calm) \(gust) \(walks)"); #expect(gust.most < 0.8 && gust.step < 0.5)
    }
}

@Suite struct Daylights {
    private func at(_ zone: String, _ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Double {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; let t = c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!; return Daylight(zone: zone, offset: 0).high(Second(t.timeIntervalSince1970))
    }
    /// Against the almanac: the sun's middle is 0.8 degrees under the horizon when it rises and sets.
    @Test func theSunRisesWhenItDoes() {
        #expect(abs(at("America/Chicago", 2026, 12, 31, 13, 18) + 0.8) < 0.5); #expect(abs(at("America/Chicago", 2026, 12, 31, 22, 30) + 0.8) < 0.6); #expect(abs(at("Europe/London", 2026, 6, 21, 3, 43) + 0.8) < 0.5)
        #expect(abs(at("Europe/London", 2026, 6, 21, 12, 2) - 61.9) < 0.3); #expect(at("Australia/Sydney", 2026, 12, 21, 2, 0) > 75); #expect(at("Asia/Calcutta", 2026, 3, 20, 6, 30) > 60)
    }
    @Test func aDayGoesRound() {
        for z in ["America/Chicago", "Europe/Berlin", "Asia/Tokyo", "America/Sao_Paulo", "Nowhere/AtAll"] {
            let d = Daylight(zone: z, offset: 3600), day = (0..<1440).map { d.hour(now + Second($0) * 60) }; #expect(day.contains(0) && day.contains(0.5) && day.contains(1), "\(z)"); #expect(zip(day, day.dropFirst()).allSatisfy { abs($0 - $1) < 0.05 })
        }
    }
}

@Suite struct Saving {
    private func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "beasts-\(UInt64.random(in: 0 ... .max))") }
    private func save(_ s: Second, _ life: String = "life\nwith lines\u{0}") -> Save { var c = Choices(); c.calm = true; return Save(written: s, country: "wind", choices: c, waiting: [.stop(.cuddle, other: 1, at: s)], life: Array(life.utf8), friends: Array("{\"of\":[1]}".utf8)) }
    @Test func comesBackAsItWas() throws {
        let f = folder(); defer { try? FileManager.default.removeItem(at: f) }; #expect(try Saves.read(in: f) { $0 } == nil); let s = save(now); try Saves.write(s, in: f); #expect(try Saves.read(in: f) { $0 } == s); #expect(try Save(s.bytes()) == s)
    }
    /// Life and what is kept of friends change in one step and lie in one save. What life can't read changes neither, and what would tear the file apart isn't written.
    @Test func friendsGoWithTheirLife() async throws {
        struct Hears: Life {
            var heard = 0, seen = Seen(now: 0)
            init(now: Second) {}; init(saved: Data) throws { heard = Int(String(decoding: saved, as: UTF8.self)) ?? -1 }
            func saved() -> Data { Data("\(heard)".utf8) }; func form(of id: EntityID, at: Second?) -> Form? { nil }; mutating func ask(_ r: Request) {}; mutating func live(until: Second) {}
            mutating func tell(_ m: [UInt8]) throws { if m.isEmpty { throw Save.Trouble.notWhole }; heard += 1 }
        }
        let f = folder(); defer { try? FileManager.default.removeItem(at: f) }; let k = Keeper(Hears(now: 0), friends: [1])
        func lies() throws -> String { let s = try #require(try Saves.read(in: f) { $0 }); return String(decoding: s.life, as: UTF8.self) + " \(s.friends)" }
        try await k.save(in: f, country: "wind", choices: Choices()); #expect(try lies() == "0 [1]")
        try await k.tell([7], friends: [2]); await #expect(throws: (any Error).self) { try await k.tell([], friends: [3]) }
        try await k.save(in: f, country: "wind", choices: Choices()); #expect(try lies() == "1 [2]")
        let no = await k.tell(all: [[7], [], [7]], friends: [4]); #expect(no.count == 1); try await k.save(in: f, country: "wind", choices: Choices()); #expect(try lies() == "3 [4]")
        #expect(throws: (any Error).self) { try Save(written: now, country: "wind", choices: Choices(), waiting: [], life: [], friends: [1, 10, 2]).bytes() }
        let none = Save(written: now, country: "wind", choices: Choices(), waiting: [], life: Array("\n\n".utf8)); #expect(try Save(none.bytes()) == none)
    }
    /// Wherever it is cut off, and whatever single byte is another one: it isn't taken for a whole one.
    @Test func wholeOrNotAtAll() throws {
        let b = try save(now).bytes(); for n in 0..<b.count { #expect(throws: (any Error).self) { try Save(Array(b[..<n])) } }; for i in b.indices { var c = b; c[i] ^= 4; #expect(throws: (any Error).self) { try Save(c) } }
    }
    @Test func theOneBeforeIsThere() throws {
        let f = folder(); defer { try? FileManager.default.removeItem(at: f) }; for i in 0..<20 { try Saves.write(save(now + Second(i) * 20000, "\(i)"), in: f) }
        var names = try FileManager.default.contentsOfDirectory(at: f, includingPropertiesForKeys: nil).map(\.lastPathComponent).sorted { Int($0.split(separator: "-")[1])! > Int($1.split(separator: "-")[1])! }; #expect(names.count >= 5 && names.count <= 7, "\(names)"); #expect(Set(names.map { $0.split(separator: "-")[2] }).count == 4)
        try Data("beasts half of".utf8).write(to: f.appending(path: names[0])); #expect(try Saves.read(in: f) { $0 }?.life == Array("18".utf8)) // the last one is broken
        #expect(try Saves.read(in: f) { s -> Save in if s.life == Array("18".utf8) { throw Save.Trouble.notWhole }; return s }?.life == Array("17".utf8)) // life can't open that one
        names = []
        // The clock has been set back: the newest is still the one that was written last.
        try Saves.write(save(now - 900_000, "back"), in: f); #expect(try Saves.read(in: f) { $0 }?.life == Array("back".utf8))
    }
    /// Of another version, newer or older, or nothing that could be opened: all of that game is put aside, and a new one begins. Nothing falls over, and nobody is told.
    @Test func whatIsOfAnotherVersion() throws {
        func old(_ v: Int) -> Data { let head = "{\"version\":\(v),\"somethingElse\":[1]}\nlife", h = head.utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }, s = String(h, radix: 16); return Data(("beasts " + String(repeating: "0", count: 16 - s.count) + s + "\n" + head).utf8) }
        for (i, last) in [old(Save.version - 1), old(Save.version + 1), Data("beasts half of".utf8), Data()].enumerated() {
            let f = folder(), before = Saves.aside(of: f); defer { for u in [f, before] { try? FileManager.default.removeItem(at: u) } }; if i == 0 { try Saves.write(save(now), in: f) } else { try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true) }
            try last.write(to: f.appending(path: "save-4-\(now / 86400)")); try Data("{}".utf8).write(to: f.appending(path: "friends.json")); #expect(try Saves.read(in: f) { $0 } == nil, "\(i)")
            let kept = try Data(contentsOf: before.appending(path: "save-4-\(now / 86400)")); #expect(!FileManager.default.fileExists(atPath: f.path) && kept == last && FileManager.default.fileExists(atPath: before.appending(path: "friends.json").path)); let new = save(now + 9, "new"); try Saves.write(new, in: f); #expect(try Saves.read(in: f) { $0 } == new)
            // And once more: of those put aside there is only the last one.
            try FileManager.default.removeItem(at: f); try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true); try last.write(to: f.appending(path: "save-5-\(now / 86400)")); #expect(try Saves.read(in: f) { $0 } == nil); #expect(try FileManager.default.contentsOfDirectory(atPath: before.path) == ["save-5-\(now / 86400)"])
        }
        // Life can't open any of them: the same.
        let f = folder(); defer { for u in [f, Saves.aside(of: f)] { try? FileManager.default.removeItem(at: u) } }; try Saves.write(save(now), in: f); #expect(try Saves.read(in: f) { _ -> Save in throw Save.Trouble.notWhole } == nil)
    }
    /// The app is closed for two days with something asked for and not done yet, and goes on.
    @Test func goesOnWhileNobodyLooks() async throws {
        let f = folder(); defer { try? FileManager.default.removeItem(at: f) }; let k = Keeper(StandIn(now: now)); _ = await k.live(until: now + 50); let r = Request.name("Umbra", for: 1, at: now + 50); await k.ask(r); try await k.save(in: f, country: "wind", choices: Choices())
        let (s, life) = try Saves.read(in: f) { ($0, try StandIn(saved: Data($0.life))) }!; #expect(s.written == now + 50 && life.seen.beings[0].name == "Pip"); let again = Keeper(life, waiting: s.waiting), seen = await again.live(until: now + 172_800)
        #expect(seen.now == now + 172_800 && seen.beings[0].name == "Umbra" && seen.applied == [r.id]); #expect(await again.lost.isEmpty)
    }
    /// The clock was set back. What is asked for waits, and isn't given up.
    @Test func aClockSetBackLosesNothing() async {
        let k = Keeper(StandIn(now: now + 100)), r = Request.name("Umbra", for: 1, at: now); await k.ask(r); for i in 0..<50 { #expect(await k.live(until: now + Second(i)).applied.isEmpty) }; #expect(await k.live(until: now + 101).applied == [r.id]); #expect(await k.lost.isEmpty)
    }
}

/// No type of the core may have a name that `Identifiable` gives to something else (README.md, "One trap"). A request was 32 bytes long in one file and 40
/// in the other, and a name that somebody gave came out as a cuddle.
@Test func nothingIsCalledID() throws {
    let here = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/MorrowCore").standardizedFileURL, files = try FileManager.default.contentsOfDirectory(at: here, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasSuffix(".swift") }
    #expect(files.count > 15, "\(here.path): \(files.count)"); let bad = try Regex("\\b(typealias|struct|enum|class|actor)\\s+ID\\b"); for f in files { #expect(try String(contentsOf: f, encoding: .utf8).firstMatch(of: bad) == nil, "\(f.lastPathComponent)") }
}

@Suite struct Pacing {
    @Test func goesDownSoonAndUpLate() {
        var p = Pace(); for _ in 0..<5 { p.second(.cool, saving: false, kept: 0.7) }; #expect(p.sharpness < 0.9 && p.rate == 60)
        for _ in 0..<60 { p.second(.cool, saving: false, kept: 1) }; #expect(p.sharpness < 0.9); for _ in 0..<70 { p.second(.cool, saving: false, kept: 1) }; #expect(p.sharpness == 1)
        for _ in 0..<99 { p.second(.warm, saving: false, kept: 0) }; #expect(p.sharpness >= 0.55)
    }
    @Test func sparesAWarmPhone() { var p = Pace(); p.second(.hot, saving: false, kept: 1); #expect(p.sharpness <= 0.8 && p.rate == 30); p = Pace(); p.second(.cool, saving: true, kept: 1); #expect(p.rate == 30 && p.sharpness == 1) }
}

@Suite struct Saying {
    @Test func numbersAreWords() { #expect(Words.number(12) == "twelve" && Words.number(47) == "forty-seven" && Words.number(103) == "a hundred and three") }
    @Test func inTheVoiceOfTheLook() throws {
        let w = Words.all, lines = w.doing.values.flatMap { $0 } + w.feels.values + w.why.values + w.declined.values + w.heard.values
        for l in lines { #expect(l.split(separator: " ").count <= 11 && !l.contains("!") && !l.hasSuffix(".") && l.rangeOfCharacter(from: .decimalDigits) == nil, "\(l)") }
    }
}
