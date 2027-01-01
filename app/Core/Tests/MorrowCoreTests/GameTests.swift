// The game between hands and life: what is asked for, what is seen of it, and that nobody is left out.
import Foundation
import Testing
@testable import MorrowCore

private let now: Second = 1_800_000_000
private func scene(_ life: StandIn = StandIn(now: now)) -> Encounter { var s = Encounter(World(wind), life.seen); for _ in 0..<60 { s.step(1 / 60) }; _ = s.picture(0.46); return s }
private func acts(_ r: [Request]) -> [Act] { r.compactMap { if case .act(let a, _, _, _) = $0.what { a } else { nil } } }

@Suite struct Border {
    /// Every act is one of the ontology's for a caretaker, but for those the ontology doesn't have yet.
    @Test func actsAreTheOntologys() throws {
        struct Action: Decodable { let id: String, by: String?; enum CodingKeys: String, CodingKey { case id = "@id", by = "performedBy" } }
        struct File: Decodable { let graph: [Action]; enum CodingKeys: String, CodingKey { case graph = "@graph" } }
        let samples = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../ontology/samples")
        let all = try ["behavior", "health", "family"].flatMap { try JSONDecoder().decode(File.self, from: Data(contentsOf: samples.appending(path: $0 + ".jsonld"))).graph }.filter { $0.by == "Caretaker" }.map { $0.id.replacingOccurrences(of: "life:", with: "") }
        for a in Act.allCases { #expect(all.contains(a.rawValue) != Act.notInTheOntology.contains(a), "\(a.rawValue)") }
    }
    /// What happened, second by second: said whenever one of these fails, because it may only fail somewhere else.
    private func told(_ l: StandIn) -> Comment {
        let a = l.seen.beings[0].activity
        return "now +\(l.seen.now - now), \(a.map { "\($0.action) \($0.id) from +\($0.began - now) to +\($0.ends - now)" } ?? "nothing"), over: \(l.seen.outcomes.map { "\($0.action) \($0.id) \($0.end) at +\($0.at - now)" }), applied \(l.seen.applied.count)"
    }
    private func cuddle(at s: Second) -> Request { Request(.act(.cuddle, other: 1, thing: nil, howWell: nil), at: now + s) }
    /// It is the same on its way out of an array, a copy and a file as it was when it was made.
    @Test func aRequestIsntChangedOnItsWay() throws {
        for r in [cuddle(at: 1), Request(.stop(.cuddle), at: now + 1), Request(.name(1, "Pip"), at: now + 1), Request(.act(.playCatch, other: nil, thing: "ThingKind_Ball", howWell: 0.4), at: now + 2, spot: Spot(1, 2))] {
            let out = [r, r].sorted { $0.at < $1.at }[1]; #expect(out == r && out.at == r.at && out.id == r.id); #expect(try JSONDecoder().decode(Request.self, from: JSONEncoder().encode(r)) == r)
        }
        guard case .act(let a, let o, let t, let w) = cuddle(at: 1).what else { Issue.record("it isn't an act: \(cuddle(at: 1))"); return }; #expect(a == .cuddle && o == 1 && t == nil && w == nil)
    }
    @Test func aRequestIsTakenInItsSecond() {
        var l = StandIn(now: now); let r = cuddle(at: 1); l.ask(r); l.live(until: now + 1); #expect(l.seen.applied.isEmpty, told(l))
        l.live(until: now + 2); #expect(l.seen.applied == [r.id], told(l)); #expect(l.seen.beings[0].activity?.action == "Action_Cuddle", told(l)); #expect(l.seen.beings[0].activity?.began == now + 1, told(l))
        l.live(until: now + 3); #expect(l.seen.beings[0].activity?.action == "Action_Cuddle", told(l))
    }
    /// When the app was open changes nothing: many seconds at once are the same as one after the other.
    @Test func livingAtOnceIsTheSame() {
        for first in [0, 1, 7, 30] as [Second] {
            var a = StandIn(now: now), b = a; for (i, act) in [Act.call, .cuddle, .feed, .praise].enumerated() { let r = Request(.act(act, other: 1, thing: nil, howWell: nil), at: now + first + Second(i * 9)); a.ask(r); b.ask(r) }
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
            init(saved: Data) { seen = Seen(now: now); times = 0 }
            init(_ n: Int) { seen = Seen(now: now); times = n }
            func saved() -> Data { Data() }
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
        #expect(tap(.ground(Spot(1, 2))) == [.call(Spot(1, 2))]); #expect(tap(.sky).isEmpty); #expect(tap(.somebody) == [.touch, .letGo]); #expect(tap(.ball) == [.rollBall])
        #expect(tap(.ground(Spot(1, 2)), hold: 1) == [.raiseHand]); #expect(tap(.somebody, hold: 1) == [.touch, .letGo])
    }
    @Test func lookingIsSlowAndWindIsQuick() {
        let slow = drag(.sky, 200, 10, 0.8); var way = 0.0; for d in slow { if case .look(let x, _) = d { way += x } }; #expect(slow.allSatisfy { $0.kind == .look }); #expect(abs(way - 200) < 1)
        #expect(drag(.ground(Spot(0, 0)), 220, 5, 0.12) == [.happen(1)]); #expect(drag(.ground(Spot(0, 0)), -220, 5, 0.12) == [.happen(-1)])
    }
    @Test func strokingHoldsOn() { let d = drag(.somebody, 60, 0, 0.6); #expect(d.first == .touch && d.last == .letGo && d.dropFirst().dropLast().allSatisfy { $0.kind == .touch }) }
    @Test func flicking() { guard case .throwBall(let x, let y)? = drag(.ball, 40, -300, 0.15).last else { Issue.record("no throw"); return }; #expect(x > 0 && y < -2) }
    @Test func twoFingersComeNearer() {
        var h = Hands(); _ = h.down(.init(1, 100, 400), at: 0, under: .sky); _ = h.down(.init(2, 200, 400), at: 0.05, under: .sky)
        guard case .nearer(let k)? = h.moved(.init(2, 300, 400), at: 0.1).first else { Issue.record("no pinch"); return }; #expect(abs(k - 0.5) < 1e-9)
        #expect(h.up(2, at: 0.2, height: 850).isEmpty && h.up(1, at: 0.2, height: 850).isEmpty && h.quiet)
    }
    @Test func aCallLetsGo() { var h = Hands(); _ = h.down(.init(1, 1, 1), at: 0, under: .somebody); _ = h.wait(until: 1); #expect(h.taken() == [.letGo] && h.quiet) }
    /// Whatever a gesture can do, a word at the bottom edge can do as well.
    @Test func everyDeedHasAWord() {
        var s = scene(); var kinds = Set(s.offers(all: true).compactMap { $0.deed()?.kind }); _ = s.act(.touch, now: now); kinds.formUnion(s.offers(all: true).compactMap { $0.deed()?.kind })
        s.open(true); kinds.formUnion(s.offers(all: true).compactMap { $0.deed()?.kind }); #expect(kinds == Set(Deed.Kind.allCases))
        for w in s.offers(all: true) { #expect(Words.all.word(w, in: "wind") != "?" && !Words.all.aloud(w, in: "wind").isEmpty) }
    }
}

@Suite struct Seeing {
    @Test func deedsBecomeRequests() {
        var s = scene(); #expect(acts(s.act(.call(Spot(1, 0)), now: now)) == [.call]); #expect(s.act(.look(5, 0), now: now).isEmpty)
        let r = s.act(.give(.fruit), now: now)[0]; #expect(r.at == now && r.spot != nil); guard case .act(let a, let o, let k, _) = r.what else { Issue.record("no act"); return }; #expect(a == .feed && o == 1 && k == "ThingKind_Apple")
        #expect(acts(s.act(.touch, now: now)) == [.cuddle] && s.act(.touch, now: now).isEmpty); guard case .stop(.cuddle) = s.act(.letGo, now: now)[0].what else { Issue.record("no stop"); return }
        #expect(s.act(.letGo, now: now).isEmpty)
    }
    @Test func aGoodThrowIsWorthMore() {
        func well(_ x: Double, _ y: Double) -> Double { var s = scene(); guard case .act(_, _, _, let w) = s.act(.throwBall(x, y), now: now)[0].what else { return -1 }; return w ?? -1 }
        let all = stride(from: -3.0, through: 0, by: 0.25).map { well(0.4, $0) }; #expect(all.allSatisfy { $0 >= 0 && $0 <= 1 } && all.max()! > all.min()! + 0.3); #expect(well(2.5, -0.1) < all.max()!)
    }
    /// An hour with somebody: it goes where it is called, never leaves the ground or the picture, there is always sky, and its words are there.
    @Test func livesAnHour() {
        var l = StandIn(now: now), s = scene(l), said = Set<String>(), worst = 0.0
        for second in 1...3600 {
            if second % 47 == 0 { for r in s.act(.call(Spot(Double(second % 5) - 2, 0)), now: now + Second(second)) { l.ask(r) } }
            if second % 131 == 0 { for r in s.act(.throwBall(0.3, -1.5), now: now + Second(second)) { l.ask(r) } }
            l.live(until: now + Second(second)); s.tell(l.seen)
            for _ in 0..<20 { s.step(1 / 20) }
            let p = s.picture(0.46), b = p.frame.body, e = s.world.eye; #expect(b.x.isFinite && abs(Double(b.y) - wind.land.y(Double(b.x), Double(b.z))) < 0.3); #expect(p.items.contains { $0.surface == .body })
            let q = s.world.follow.seen(V3(Double(b.x), Double(b.y) + 0.4, Double(b.z))); #expect(q.far > 1 && q.far < 22, "\(second)"); if second > 5 { worst = max(worst, abs(q.x - 0.5)) }
            let down = tan(asin(-Double(p.frame.ahead.y))) / e.half / 2; #expect(0.5 - down > 0.06 && 0.5 - down < 0.48, "\(second): \(0.5 - down)"); let t = s.line!; said.insert(t.says); #expect(t.says.hasSuffix(".") && t.says.split(separator: " ").count <= 13 && t.says.rangeOfCharacter(from: .decimalDigits) == nil)
        }
        #expect(said.count > 8); #expect(worst < 0.75, "\(worst)")
    }
    @Test func comesWhenCalled() {
        var l = StandIn(now: now), s = scene(l), came = false
        for second in 1...400 where !came {
            if second % 20 == 0 { for r in s.act(.call(Spot(1.4, 0.6)), now: now + Second(second)) { l.ask(r) } }
            l.live(until: now + Second(second)); s.tell(l.seen); for _ in 0..<60 { s.step(1 / 60) }
            let b = s.picture(0.46).frame.body; came = abs(b.x - 1.4) < 0.4 && abs(b.z - 0.6) < 0.4 && s.offers().contains(.touch)
        }
        #expect(came)
    }
    @Test func fingersFindIt() {
        var s = scene(); let b = s.picture(0.46).frame.body, q = s.world.follow.seen(V3(Double(b.x), Double(b.y) + 0.5, Double(b.z)))
        #expect(s.under(q.x, q.y) == .somebody); #expect(s.under(0.5, 0.02) == .sky); guard case .ground(let g) = s.under(0.5, 0.95) else { Issue.record("no ground"); return }; #expect(abs(g.x) < 6)
    }
    @Test func helpComesFirst() {
        var l = StandIn(now: now).seen; l.beings[0].signs = ["WarningSign_Listless", "WarningSign_Sneezing"]; l.beings[0].states["State_Hunger"] = 0.8; let s = Encounter(World(wind), l)
        #expect(s.hand == [.broth, .medicine, .fruit, .cheese]); #expect(s.line!.says == "is too weak to get up, it is that hungry.")
    }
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
        let w = Words.all, lines = w.doing.values.flatMap { $0 } + w.here.values.flatMap { $0.values.flatMap { $0 } } + w.feels.values + w.declined.values + w.heard.values
        for l in lines { #expect(l.split(separator: " ").count <= 11 && !l.contains("!") && !l.hasSuffix(".") && l.rangeOfCharacter(from: .decimalDigits) == nil, "\(l)") }
    }
}
