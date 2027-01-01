// The game between hands and life: what is asked for, what is seen of it, and that nobody is left out.
import Foundation
import Testing
@testable import MorrowCore

private let now: Second = 1_800_000_000
private func scene(_ life: StandIn = StandIn(now: now)) -> Encounter { var s = Encounter(World(wind), life.seen); for _ in 0..<60 { s.step(1 / 60) }; _ = s.picture(0.46); return s }
private func acts(_ r: [Request]) -> [Act] { r.compactMap { $0.kind == .act ? $0.act : nil } }

@Suite struct Border {
    /// Every act is one of the ontology's for a caretaker, but for those the ontology doesn't have yet.
    @Test func actsAreTheOntologys() throws {
        let soon = ["Action_Call", "Action_CallTheWind", "Action_WarmAStone", "Action_CallTheLights"] // written already, and on their way into this branch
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
        let r = s.act(.give(.fruit), now: now)[0]; #expect(r.at == now && r.spot != nil); #expect(r.act == .feed && r.other == 1 && r.thing == "ThingKind_Apple" && r.which == nil)
        #expect(acts(s.act(.touch, now: now)) == [.cuddle] && s.act(.touch, now: now).isEmpty); let o = s.act(.letGo, now: now)[0]; #expect(o.kind == .stop && o.act == .cuddle)
        #expect(s.act(.letGo, now: now).isEmpty)
    }
    /// Each country has an act of its own, and the ball says which one it is only if it was touched itself.
    @Test func whatIsAskedComesFromData() {
        var s = scene(); #expect(acts(s.act(.happen(1), now: now)) == [Act(rawValue: "Action_CallTheWind")]); #expect(Words.all.word(.country, in: "heath") == "Warmth")
        func which(_ d: Deed) -> EntityID? { s.act(d, now: now)[0].which }
        #expect(which(.rollBall) == 2 && which(.throwBall(0.2, -1)) == 2 && which(Word.gift(.ball).deed()!) == nil)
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
            change(&l.beings[0]); var s = Encounter(World(wind, hour: hour), l); for _ in 0..<900 { s.step(1 / 60) }
            let p = s.picture(0.46); #expect(p.items.contains { $0.surface == .cloth }); return stride(from: 0, to: p.birds.count, by: 3).map { i in let b = p.birds[i], c = p.frame.body; return Double(((b.x - c.x) * (b.x - c.x) + (b.y - c.y) * (b.y - c.y) + (b.z - c.z) * (b.z - c.z)).squareRoot()) }
        }
        func sits(_ l: Seen) -> Bool { var m = l, n = 0; for signs in [[], ["WarningSign_Limping"]] { m.beings[0].signs = signs; var s = Encounter(World(wind), m); for _ in 0..<900 { s.step(1 / 60) }; n = s.picture(0.46).items.filter { $0.surface == .prop }.count - n }; return n == 1 }
        let calm = birds { _ in }, glad = birds { $0.states["State_Delight"] = 1 }, sad = birds { $0.states["State_Delight"] = 0; $0.signs = ["WarningSign_Limping"] }, afraid = birds { $0.signs = ["WarningSign_Cowering"] }
        #expect(sits(l)); #expect(calm.count == 6 && calm.min()! > 4 && glad.max()! < 7 && sad[0] < 1.2 && sad[1] > 4 && afraid.min()! > 18, "\(calm) \(glad) \(sad) \(afraid)"); #expect(birds({ $0.signs = [] }, hour: 1).isEmpty)
        l.things[1].heldBy = 1; var s = Encounter(World(wind), l); s.step(1 / 60); #expect(!s.picture(0.46).items.contains { $0.surface == .cloth })
    }
    @Test func aGoodThrowIsWorthMore() {
        func well(_ x: Double, _ y: Double) -> Double { var s = scene(); return s.act(.throwBall(x, y), now: now)[0].howWell ?? -1 }
        let all = stride(from: -3.0, through: 0, by: 0.25).map { well(0.4, $0) }; #expect(all.allSatisfy { $0 >= 0 && $0 <= 1 } && all.max()! > all.min()! + 0.3); #expect(well(2.5, -0.1) < all.max()!)
    }
    /// An hour with somebody: it goes where it is called, never leaves the ground or the picture, there is always sky, and its words are there.
    @Test func livesAnHour() {
        var l = StandIn(now: now), s = scene(l), said = Set<String>(), worst = 0.0; s.world.cloth = nil // it has a test of its own, and takes long without optimizing
        for second in 1...3600 {
            if second % 47 == 0 { for r in s.act(.call(Spot(Double(second % 5) - 2, 0)), now: now + Second(second)) { l.ask(r) } }
            if second % 131 == 0 { for r in s.act(.throwBall(0.3, -1.5), now: now + Second(second)) { l.ask(r) } }
            l.live(until: now + Second(second)); s.tell(l.seen)
            for _ in 0..<20 { s.step(1 / 20) }
            let p = s.picture(0.46), b = p.frame.body, e = s.world.eye; #expect(b.x.isFinite && abs(Double(b.y) - wind.land.y(Double(b.x), Double(b.z))) < 0.3); #expect(p.items.contains { $0.surface == .body })
            let q = s.world.follow.seen(V3(Double(b.x), Double(b.y) + 0.4, Double(b.z))); #expect(q.far > 1 && q.far < 22, "\(second)"); if second > 5 { worst = max(worst, abs(q.x - 0.5)) }
            let down = tan(asin(-Double(p.frame.ahead.y))) / e.half / 2; #expect(0.5 - down > 0.06 && 0.5 - down < 0.48, "\(second): \(0.5 - down), \(l.seen.beings[0].activity?.action ?? "-") at \(b.x) \(b.z), eye \(e.at)"); let t = s.line!; said.insert(t.says); #expect(t.says.hasSuffix(".") && t.says.split(separator: " ").count <= 13 && t.says.rangeOfCharacter(from: .decimalDigits) == nil)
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

@Suite struct Airs {
    @Test func aClothHangsAndBlows() {
        let l = wind.line!; var c = Cloth(from: l.0, to: l.1); for _ in 0..<600 { c.step(1 / 60, wind: (0, 0)) }; let still = c.middle; #expect(abs(c.fall - Cloth.side) < 0.12, "\(c.fall)")
        for _ in 0..<120 { c.step(1 / 60, wind: (2, 9)) }; #expect(c.middle.z > still.z + 0.15); for _ in 0..<2000 { c.step(1 / 60, wind: (0, 0)) }; #expect(length(c.middle - still) < 0.08, "\(length(c.middle - still))")
        #expect(c.corners.allSatisfy { abs(length($0.n) - 1) < 1e-4 } && c.corners.count == 169)
    }
    @Test func ringsOnlyOnWater() {
        var w = World(wind); w.ring(0, 0, 1); #expect(w.rings.allSatisfy { $0.w == 0 }); w.ring(14, -11, 1); #expect(w.rings[0].w == 1)
        var l = StandIn(now: now).seen; l.beings[0].place = "PlaceKind_StreamBank"; l.beings[0].activity = Activity(id: 9, action: "Action_Paddle", doer: 1, began: now, ends: now + 99)
        var s = Encounter(World(wind), l); for _ in 0..<1800 { s.step(1 / 60) }; #expect(s.world.rings.filter { $0.w > 0.9 && $0.z < 3 }.count >= 5)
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
    private func save(_ s: Second, _ life: String = "life\nwith lines\u{0}") -> Save { var c = Choices(); c.calm = true; return Save(written: s, country: "wind", choices: c, waiting: [.stop(.cuddle, other: 1, at: s)], life: Array(life.utf8)) }
    @Test func comesBackAsItWas() throws {
        let f = folder(); defer { try? FileManager.default.removeItem(at: f) }; #expect(try Saves.read(in: f) { $0 } == nil); let s = save(now); try Saves.write(s, in: f); #expect(try Saves.read(in: f) { $0 } == s); #expect(try Save(s.bytes()) == s)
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
        #expect(throws: (any Error).self) { try Saves.read(in: f) { _ -> Save in throw Save.Trouble.notWhole } }; names = []
        // The clock has been set back: the newest is still the one that was written last.
        try Saves.write(save(now - 900_000, "back"), in: f); #expect(try Saves.read(in: f) { $0 }?.life == Array("back".utf8))
    }
    /// A save of every version there ever was. Never change one; add one when the version goes up.
    @Test func olderOnesOpen() throws {
        let one = "beasts f81caf0e615f56ff\n{\"choices\":{\"calm\":true},\"country\":\"wind\",\"version\":1,\"waiting\":[{\"act\":\"Action_Cuddle\",\"at\":1800000000,\"id\":{\"a\":18446744073709551615,\"b\":7},\"kind\":\"act\",\"other\":1}],\"written\":1800000000}\nlife"
        let s = try Save(Array(one.utf8)); #expect(s.choices.calm && s.choices.sound && s.life == Array("life".utf8) && s.waiting[0].id.a == .max && s.waiting[0].act == .cuddle && s.waiting[0].other == 1)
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
        let w = Words.all, lines = w.doing.values.flatMap { $0 } + w.here.values.flatMap { $0.values.flatMap { $0 } } + w.feels.values + w.declined.values + w.heard.values
        for l in lines { #expect(l.split(separator: " ").count <= 11 && !l.contains("!") && !l.hasSuffix(".") && l.rangeOfCharacter(from: .decimalDigits) == nil, "\(l)") }
    }
}
