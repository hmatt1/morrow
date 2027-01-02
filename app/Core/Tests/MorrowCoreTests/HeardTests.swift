// What one hears (Sounds/). Nobody can listen here, so it is measured: that each moment has one sound and the right one, that nothing clips, crackles or goes on, how loud a minute of play is in each country,
// and how long the loudspeaker's thread is busy.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

private let bank = Bank(rate: 48000)!

@Suite struct WhatOneHears {
    private static let now: Second = 1_800_000_000
    /// Somebody, a country, a thumb, and a loudspeaker.
    private struct Play {
        var l: StandIn, s: Encounter, h = Hands(), t = 0.0, n = 0, mixer = Mixer(rate: 48000), left: [Float] = [], right: [Float] = [], felt: [Felt] = [], log: [(at: Double, what: Tone, ping: Ping)] = [], records = false, slow = 0.0, most = 0, hour: Double?, lives = true
        init(_ country: String, _ who: String = "known") { l = StandIn(now: WhatOneHears.now, as: who); s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); n = s.hears.count; mixer.bank = bank; run(1) }
        /// What has been heard since this was last asked.
        mutating func heard() -> [Tone] { defer { log = [] }; return log.map(\.what) }
        mutating func act(_ d: [Deed]) { for d in d { for r in s.act(d, now: l.seen.now) { l.ask(r) } } }
        mutating func run(_ seconds: Double) {
            var a = [Float](repeating: 0, count: 800), b = a
            for _ in 0..<Int((seconds * 60).rounded()) {
                let was = Int(t); act(h.wait(until: t)); if let hour { s.world.at(hour) }; s.step(1 / 60); felt += s.felt(); t += 1 / 60; if lives, Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen); s.grow(by: l); for r in s.asks(now: l.seen.now) { l.ask(r) } }
                let c = s.hears; while n < c.count { let p = c[n]; if p.take >= 0 { log.append((t, Tone.of(p.take), p)) }; n += 1 }
                if records { mixer.cued = c; let from = DispatchTime.now().uptimeNanoseconds; mixer.render(&a, &b, 800); slow = max(slow, Double(DispatchTime.now().uptimeNanoseconds - from) / 1e6); most = max(most, mixer.playing); left += a; right += b }
            }
        }
        mutating func tap(_ x: Double, _ y: Double) { down(x * 393, y * 852); run(0.05); up() }
        mutating func down(_ x: Double, _ y: Double) { let u = s.under(x / 393, y / 852, finger: 26 / 852); s.point(x / 393, y / 852); act(h.down(.init(1, x, y), at: t, under: u)) }
        mutating func up() { act(h.up(1, at: t, height: 852)); s.pointsNowhere() }
        mutating func drag(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ seconds: Double) { let n = max(1, Int(seconds * 60)); for i in 1...n { let k = Double(i) / Double(n), x = a.x + (b.x - a.x) * k, y = a.y + (b.y - a.y) * k; s.point(x / 393, y / 852); act(h.moved(.init(1, x, y), at: t)); run(1 / 60) } }
        mutating func toss(_ dx: Double, _ dy: Double) { let q = s.world.follow.seen(s.ballAt!), p = (x: q.x * 393, y: q.y * 852), m = (x: 200.0, y: 470.0); down(p.x, p.y); drag(p, m, 0.5); run(0.4); drag(m, (m.x + dx, m.y + dy), 0.1); up() }
    }
    private static let all = Countries.all.map(\.id) + (Countries.all.contains { $0.id == "wind" } ? [] : ["wind"])

    /// Every file is there, is heard at once and ends softly; and the ribs are in tune, from low to high, and none of them short.
    @Test func allOfThemAreThere() {
        #expect(Tone.allCases.map(\.files.count).reduce(0, +) == Tone.count && Set(Tone.allCases.flatMap(\.files)).count == Tone.count && Tone.count == 345); for t in Tone.allCases { #expect(t.files.count == t.way.takes, "\(t)") };  var all = 0.0
        for t in Tone.allCases { for k in 0..<t.way.takes { let s = bank.sound(t.first + k).map { abs(Double($0)) / 32768 }, top = s.max()!; all += Double(s.count) / 48000; #expect(Tone.of(t.first + k) == t); #expect(top > 0.004 && top < 0.45, "\(t) \(k): \(top)"); #expect(s.last! < 0.004 && s.first! < 0.012, "\(t) \(k)"); #expect(Double(s.firstIndex { $0 > top * 0.25 }!) / 48000 < 0.35, "\(t) \(k) is late") } }
        for i in 0..<Tone.ribs { let s = bank.sound(Tone.count + i * 3).map(Double.init), f = 261.626 * Tone.high(rib: i); func much(_ f: Double) -> Double { var a = 0.0, b = 0.0; for k in 1600..<9600 { let x = 2 * .pi * f * Double(k) / 48000; a += s[k] * cos(x); b += s[k] * sin(x) }; return hypot(a, b) }; #expect(s.count > 27800 && much(f) > 3 * much(f * 1.1) && much(f) > 3 * much(f * 0.9), "\(i)"); #expect(Tone.rib(Tone.high(rib: i)) == i) }
        print("HEARD \(Tone.count) sounds and \(Tone.ribs * 3) of ribs, \(Int(all)) s, \(bank.bytes / 1000) kB in memory")
    }
    /// It is read for any headphones, soon enough, and then sounds the same.
    @Test(arguments: [8000.0, 16000, 22050, 24000, 44100, 48000, 96000]) func forAnyHeadphones(_ rate: Double) throws {
        let from = Date(), b = try #require(Bank(rate: rate)); print("HEARD reads \(Int(rate)) in \(Int(Date().timeIntervalSince(from) * 1000)) ms, \(b.bytes / 1000) kB"); var m = Mixer(rate: rate), c = Cued(), l = [Float](repeating: 0, count: Int(rate / 50)), r = l, x = Ears(); m.bank = b; m.render(&l, &r, l.count)
        for t in Tone.allCases where t != .roll { x.play(t, seat: t.way.seat == .voice ? .contact : nil); c = x.cued; m.cued = c; var sum = 0.0, most: Float = 0, step: Float = 0, last: Float = 0; for _ in 0..<150 { m.render(&l, &r, l.count); for v in l { sum += Double(v * v); most = max(most, v.isFinite ? abs(v) : 99); step = max(step, abs(v - last)); last = v } }; #expect(sum > 0 && most < Mixer.ceiling && step < most * 1.3, "\(t) \(most) \(step)"); #expect(m.playing == 0, "\(t) doesn't end") }
        m.render(&l, &r, l.count); #expect(l.allSatisfy { $0 == 0 })
        // As loud as it was written.
        if rate >= 44100 { let a = b.sound(Tone.hello.first), o = bank.sound(Tone.hello.first); func rms(_ s: UnsafeBufferPointer<Int16>) -> Double { (s.reduce(0) { $0 + Double($1) * Double($1) } / Double(s.count)).squareRoot() }; #expect(abs(rms(a) / rms(o) - 1) < 0.03, "\(rms(a)) \(rms(o))") }
    }
    /// However much comes together, it never gets louder than it may, nobody is cut off with a click, and an egg that opens is never pushed out.
    @Test func neverTooLoud() {
        var m = Mixer(rate: 48000), x = Ears(), l = [Float](repeating: 0, count: 480), r = l, most: Float = 0, step: Float = 0, last: Float = 0; m.bank = bank; m.render(&l, &r, 480)
        for i in 0..<300 { for t in [Tone.burst, .egg, .stone, .rib, .bite, .hello] where i % 3 == 0 { x.play(t, 3, rib: t == .rib ? i % 19 : nil, over: true) }; m.cued = x.cued; m.render(&l, &r, 480); #expect(i < 2 || m.plays(.burst)); for k in 0..<480 { most = max(most, abs(l[k]), abs(r[k])); step = max(step, abs(l[k] - last)); last = l[k] } }; #expect(most <= Mixer.ceiling * 1.0001 && most > Mixer.ceiling * 0.9 && step < 0.25, "\(most) \(step)")
        // Four contacts, two shells, one voice; who is pushed out is gone after 12 thousandths of a second.
        m = Mixer(rate: 48000); m.bank = bank; x = Ears(); m.render(&l, &r, 480); for _ in 0..<9 { x.play(.bounce); x.play(.egg, take: 11); x.play(.pet) }; m.cued = x.cued; m.render(&l, &r, 480); for _ in 0..<2 { m.render(&l, &r, 480) }; #expect(m.playing <= 7, "\(m.playing)")
    }
    /// Every take has its turn, and never the same twice. None is heard because one looks at it again later.
    @Test func neverTheSameTwice() {
        var x = Ears(), l: [Int] = []; for _ in 0..<300 { let n = x.cued.count; x.play(.grass); l.append(x.cued[n].take) }; #expect(zip(l, l.dropFirst()).allSatisfy { $0 != $1 } && Set(l).count == 3); for i in stride(from: 0, to: 300, by: 3) { #expect(Set(l[i..<(i + 3)]).count == 3) }
        var m = Mixer(rate: 48000), a = [Float](repeating: 0, count: 480), b = a; m.bank = bank; m.cued = x.cued; m.render(&a, &b, 480); #expect(m.playing == 0)
    }

    /// A tap on the ground of each country: one sound, its own, and felt once.
    @Test(arguments: all) func theGround(_ id: String) throws {
        var p = Play(id, "evening"); let own = Tone(Turf.of(id).kind, in: id); _ = p.heard(); var n = 0
        for i in 0..<60 where n < 103 { let x = 0.08 + 0.12 * Double(i * 3 % 8), y = 0.88 - 0.05 * Double(i / 8); guard case .ground = p.s.under(x, y) else { continue }; p.felt = []; let taps = p.s.world.sounds.taps; p.tap(x, y); p.run(0.5); let h = p.heard().filter { ![.foot, .country].contains($0.way.seat) && ![.splash, .strokeFur, .strokeSkin, .strokeFeather, .strokePlate].contains($0) }; guard p.s.world.sounds.taps == taps + 1 else { #expect(h.isEmpty, "\(h)"); continue }; n += 1
            let o = p.s.world.sounds, is_ = o.matter.flatMap { Tone(matter: $0, name: o.name, size: o.size, night: o.night) } ?? Tone(Turf.Kind(rawValue: o.struck)!, in: id, upright: o.upright); #expect(h == [is_] || id == "canyon" && h == [is_, is_], "\(id): \(h)"); #expect(p.felt.filter { if case .met = $0 { true } else { false } }.count == (is_.way.feel == nil ? 0 : 1), "\(p.felt)"); if is_ == own { n += 100 } }
        #expect(n > (id == "rain" ? 2 : 100), "\(id): nobody has touched \(own) \(n)")
    }
    /// Twelve taps: each its own, in order; from the third on something falls down; with the eighth somebody looks out; and then all of it breaks, once. Quick or slow.
    @Test(arguments: [0.35, 1.3]) func anEgg(_ wait: Double) {
        var p = Play("wind", "egg"), all: [(Tone, Int)] = []; p.log = []
        for i in 0..<12 { let f = p.s.figure!, q = p.s.world.follow.seen(f.at + V3(0, f.tall * 0.5, 0)); let did = p.s.egg(.down(q.x + (i % 2 == 0 ? 0.01 : -0.01), q.y)); #expect(did); p.run(0.08); _ = p.s.egg(.up); p.run(wait - 0.08); #expect(p.log.filter { $0.what == .egg }.map { $0.ping.take - Tone.egg.first } == [i], "\(i)"); all += p.log.map { ($0.what, i) }; p.log = [] }
        p.run(3); all += p.log.map { ($0.what, 12) }; func many(_ t: Tone) -> Int { all.filter { $0.0 == t }.count }; #expect(many(.burst) == 1 && all.allSatisfy { [.egg, .flake, .knock, .eye, .burst, .hello].contains($0.0) || [.foot, .country].contains($0.0.way.seat) }, "\(all)"); if wait > 1 { #expect(many(.eye) == 1 && many(.flake) >= 8 && many(.flake) <= 10 && many(.knock) > 2, "\(all)") } else { #expect(many(.eye) <= 1) }
    }
    /// The three buttons, and what comes of them.
    @Test func theButtons() {
        var p = Play("wind"); _ = p.heard(); p.act([.call(nil)]); p.run(0.4); #expect(p.heard().filter { $0 == .call || $0 == .whistle } == [.call, .whistle]); p.run(8); _ = p.heard()
        for r in p.s.falls(.fruit, now: p.l.seen.now) { p.l.ask(r) }; p.run(1.6); var h = p.heard(); #expect(h.first == .feed && h.filter { $0 == .fall }.count == 1 && !h.contains(.bounce), "\(h)"); p.run(25); h = p.heard(); #expect(h.contains(.bite) && h.contains(.chew) && !h.contains(.cheese) && h.filter { $0 == .fall }.isEmpty, "\(h)"); print("HEARD a meal: \(h)")
        p = Play("wind"); _ = p.heard(); p.act([.give(.ball)]); p.run(3); h = p.heard(); #expect(h.first == .play && h.contains(.roll), "\(h)")
    }
    /// The ball: it is caught, it comes down, it rolls and then it is quiet.
    @Test(arguments: ["wind", "canyon", "snow"]) func theBall(_ id: String) {
        var p = Play(id, "evening"); guard p.s.ballAt != nil else { return }; _ = p.heard(); p.toss(70, -130); p.run(0.02); var h = p.heard(); #expect(h == [.caught], "\(h)"); p.run(6); let l = p.log; h = p.heard(); #expect(h.contains { $0 == .bounce || $0 == .water }, "\(h)"); #expect(!zip(l.filter { $0.what == .bounce }, l.filter { $0.what == .bounce }.dropFirst()).contains { $1.at - $0.at < 0.06 }); p.run(30); _ = p.heard(); p.run(10); h = p.heard(); #expect(!h.contains(.roll) && p.s.hears.rolls == 0, "\(h)")
    }
    /// What somebody says, and how high: who is large is deep.
    @Test func voices() {
        var p = Play("wind"); _ = p.heard(); p.act([.touch]); for _ in 0..<40 { p.act([.stroke(30)]); p.run(0.25) }; let l = p.log; #expect(l.contains { $0.what == .pet }, "\(l.map(\.what))"); let pets = l.filter { $0.what == .pet }; #expect(!zip(pets, pets.dropFirst()).contains { $1.at - $0.at < 1.29 })
        // Everybody who was recorded speaks as they were, and nobody of the others like all the others.
        func grown(_ id: String, _ day: Double? = nil) -> Throat { Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.3).throat }
        for (i, o) in Throats.all.enumerated() { let now = o.stem == "newborn" ? grown("pip", 0) : grown(o.stem), v = Throats(now); print(String(format: "THROAT (\"%@\", Throat(size: %.2f, neck: %.2f, mouth: %.2f, age: %.2f))", o.stem, now.size, now.neck, now.mouth, now.age)); #expect(v.which == i && abs(v.fast - 1) < 0.03, "\(o.stem) speaks as \(Throats.all[v.which].stem), \(v.fast)") }
        let all = Body.samples.map { Throats(grown($0.id)) }, by = Dictionary(grouping: all, by: \.which).mapValues(\.count); print("HEARD \(all.count) bodies speak as \(by.map { "\(Throats.all[$0.key].stem) \($0.value)" }.sorted()), at \(Set(all.map { Int($0.fast * 50) }).count) heights"); #expect(by.count >= 5 && by.values.max()! < all.count / 2 && all.filter { $0.fast < 0.73 || $0.fast > 1.39 }.count < all.count / 6, "\(by) \(all.map(\.fast))")
    }

    /// Nobody does anything for some minutes (ALONE=1: for a quarter of an hour): the country says something now and then, one thing at a time, only what is there, and mostly it is still.
    @Test(arguments: all, [0.0, 1]) func aloneWithACountry(_ id: String, _ hour: Double) {
        var p = Play(id), all: [String] = [], at: [Double] = []; p.hour = hour; p.lives = false; let long = ProcessInfo.processInfo.environment["ALONE"] != nil; p.run(long ? 900 : 240); let l = p.log.filter { $0.what == .detail && $0.ping.loud == 1 }; all = l.map { Detail.all[$0.ping.take - Tone.detail.first].file }; at = l.map(\.at); let gaps = zip(at, at.dropFirst()).map { $1 - $0 }, signs = p.log.filter { $0.ping.seat == .country && $0.what != .detail }.count, feet = p.log.filter { $0.what.way.seat == .foot }.count
        print("HEARD alone in \(id) by \(hour > 0.5 ? "night" : "day"): \(Dictionary(grouping: all, by: { $0 }).map { "\($0.key) \($0.value.count)" }.sorted()), signs \(signs), feet \(feet), else \(Dictionary(grouping: p.log.filter { $0.what.way.seat != .foot && $0.what.way.seat != .country }, by: \.what).map { "\($0.key) \($0.value.count)" }.sorted())")
        #expect((long ? l.count : l.count + signs) >= 4 && l.count <= (long ? 45 : 12), "\(id): \(l.count)"); #expect(!zip(zip(all, all.dropFirst()), gaps).contains { $0.0 == $0.1 && $1 < 30 }, "\(all)"); #expect(gaps.allSatisfy { $0 > 6.5 }, "\(gaps.min() ?? 0)"); #expect(l.allSatisfy { o in Detail.all[o.ping.take - Tone.detail.first].country == id && !p.log.contains { $0.what.way.seat == .voice && $0.at <= o.at && o.at - $0.at < 1 } })
    }
    /// It rains: no bird sings, and no cricket. Nothing is heard of what isn't there.
    @Test func onlyWhatIsThere() {
        func has(_ id: String, _ file: String, _ set: (inout World) -> Void = { _ in }) -> Bool { var w = World(Place.make(id), hour: file == "tide-breaker" ? 1 : 0); var s = StandIn(now: Self.now, as: "known").seen; s.things = []; w.tell(s, anew: true); set(&w); for _ in 0..<300 { w.step(1 / 30, Cast()) }; return w.has(Detail.all[Detail.index(file)], wet: 1e9, hot: 1e9).there }
        for f in ["field-meadow-call", "field-cricket", "wood-owl", "high-lark", "marsh-marsh-frog"] { let id = Detail.all[Detail.index(f)].country; #expect(has(id, f), "\(f)"); #expect(!has(id, f) { $0.hear("Signal_Rain", 1) } || id == "high", "\(f) in the rain") }
        #expect(!has("canyon", "canyon-lizard") && !has("canyon", "canyon-red-reply") && !has("snow", "snow-sky-lights") && !has("bones", "bones-dry-thunder") && !has("rain", "rain-spill") && !has("wind", "field-butterfly") && !has("heath", "heath-lava-bowl")); #expect(has("canyon", "canyon-red-reply") { $0.hear("Signal_Echo", 1) } && has("marsh", "marsh-lantern") { $0.hear("Signal_Fireflies", 1) } && has("rain", "rain-spill") { $0.hear("Signal_WarmRain", 1) } && has("tide", "tide-breaker") { $0.hear("Signal_Tide", 0); $0.hear("Signal_Tide", 1) })
    }
    /// A foot sounds like what it comes down on, and who is heavy is lower.
    @Test func feet() {
        func sole(_ id: String, _ x: Double, _ z: Double, _ set: (inout World) -> Void = { _ in }) -> Tone { var w = World(Place.make(id)); set(&w); return w.sole(V3(x, w.place.land.y(x, z), z)) }
        let w = Place.make("wind"), s = w.spots["PlaceKind_Tarn"]!; #expect(sole("wind", 0, 0) == .stepGrass && sole("wind", s.x + 2, s.z - 0.5) == .stepWater && sole("canyon", 0, 0) == .stepStone && sole("tide", 0, 2) == .stepSand && sole("bones", 0, 2) == .stepSand); #expect(sole("snow", 0.5 + 2.3 * cos(-3 * 0.21 - 0.1), -3) == .stepIce && sole("snow", -3, 0) == .stepSnow); #expect(Set((0..<400).map { sole("wood", Double($0 % 20) * 0.5 - 5, Double($0 / 20) * 0.5 - 6) }).isSuperset(of: [.stepLeaf, .stepMoss, .stepWood]))
    }
    /// Every material that a finger can find has a sound, each its own.
    @Test func materials() {
        for m in Matter.allCases { #expect((Tone(matter: m.rawValue) == nil) == (m == .hill), "\(m)") }; let l = [("wood", 3.0), ("wood", 0.2), ("stone", 2), ("stone", 0.1), ("leaf", 0.2), ("leaf", 3), ("flower", 1), ("reed", 1), ("mushroom", 1), ("shell", 1), ("ice", 1), ("ember", 1), ("steam", 1), ("bone", 1), ("water", 1), ("cloud", 1), ("star", 1), ("disc", 1), ("snow", 1), ("sand", 1), ("earth", 1), ("beast", 1)].map { Tone(matter: $0.0, size: $0.1) }; #expect(!l.contains(nil) && Set(l).count == l.count && Tone(matter: "hill") == nil && Tone(matter: "disc", night: true) == .moon)
    }
    /// A hand that strokes is heard as it sets out and as it turns round, and not while it rests.
    @Test func aHandOverThem() {
        var p = Play("wind"); let q = p.s.world.follow.seen(p.s.figure!.middle), m = (x: q.x * 393, y: q.y * 852); p.down(m.x, m.y); p.run(0.6); _ = p.heard(); p.felt = []; for i in 0..<6 { let s = i % 2 == 0 ? 1.0 : -1; p.drag((m.x - 25 * s, m.y), (m.x + 25 * s, m.y), 0.6) }; var h = p.heard().filter { [.strokeFur, .strokeFeather, .strokePlate, .strokeSkin].contains($0) }; #expect(h.count >= 4 && h.count <= 7, "\(h)"); #expect(p.felt.filter { if case .met = $0 { true } else { false } }.count == h.count); p.run(5); h = p.heard(); #expect(!h.contains(.strokeFur) && !h.contains(.strokeSkin), "\(h)")
    }
    /// The blanket: taken, drawn along, let go of.
    @Test func theBlanket() {
        var p = Play("wind"); guard let q = p.s.sees("ThingKind_Blanket") else { Issue.record("no blanket"); return }; let m = (x: q.x * 393, y: q.y * 852); _ = p.heard(); p.down(m.x, m.y); p.run(0.1); #expect(p.heard().contains(.blanketTake)); p.drag(m, (200, 560), 0.8); p.run(0.3); #expect(p.heard().contains(.blanketDraw)); p.up(); p.run(0.5); #expect(p.heard().contains(.blanketLay))
    }

    /// A minute of play in each country: as loud as it may be, mostly quiet, and nobody waits for the loudspeaker.
    @Test(arguments: all) func aMinuteOfPlay(_ id: String) {
        var p = Play(id); p.run(1); p.log = []; p.records = true; let from = p.t; func wait(_ s: Double) { p.run(max(0, from + s - p.t)) }
        for (i, x) in [(0.12, 0.8), (0.9, 0.78), (0.15, 0.68), (0.85, 0.66), (0.5, 0.86)].enumerated() { wait(1 + Double(i) * 0.8); p.tap(x.0, x.1) }
        wait(7); p.act([.call(nil)]); wait(13); for r in p.s.falls(.fruit, now: p.l.seen.now) { p.l.ask(r) }; wait(36); p.act([.touch]); for _ in 0..<16 { p.act([.stroke(30)]); p.run(0.25) }; p.act([.letGo]); wait(42); if p.s.ballAt != nil { p.toss(60, -120) }; wait(50); p.act([.give(.ball)]); wait(60)
        let n = p.left.count, top = zip(p.left, p.right).map { max(abs($0), abs($1)) }.max()!, parts = stride(from: 0, to: n - 4800, by: 4800).map { i in zip(p.left[i..<(i + 4800)], p.right[i..<(i + 4800)]).allSatisfy { abs($0) < 0.0006 && abs($1) < 0.0006 } }, quiet = Double(parts.filter { $0 }.count) / Double(parts.count), loud = Self.loudness(p.left, p.right), kinds = Dictionary(grouping: p.log, by: \.what).mapValues(\.count)
        print(String(format: "HEARD %@: %.1f LUFS, peak %.1f dB, quiet %.0f%%, slowest 16.7 ms in %.2f ms, at most %d at once, ", id, loud, 20 * log10(Double(top)), quiet * 100, p.slow, p.most) + kinds.map { "\($0.key) \($0.value)" }.sorted().joined(separator: ", "))
        // For ears: WAVES=<folder> writes it down.
        if let to = ProcessInfo.processInfo.environment["WAVES"] { var d = Data(); func put(_ v: Int, _ n: Int) { for i in 0..<n { d.append(UInt8(v >> (8 * i) & 255)) } }; d.append(contentsOf: "RIFF".utf8); put(36 + n * 4, 4); d.append(contentsOf: "WAVEfmt ".utf8); put(16, 4); put(1, 2); put(2, 2); put(48000, 4); put(192_000, 4); put(4, 2); put(16, 2); d.append(contentsOf: "data".utf8); put(n * 4, 4); for i in 0..<n { put(Int(p.left[i] * 32767) & 0xffff, 2); put(Int(p.right[i] * 32767) & 0xffff, 2) }; try? d.write(to: URL(fileURLWithPath: to + "/minute-" + id + ".wav")) }
        #expect(top < 0.25 && loud < -28 && loud > -50 && quiet > 0.3, "\(id): \(top) \(loud) \(quiet)"); #expect(p.log.count > 12 && kinds[.fall] == 1, "\(id): \(kinds)")
    }
    /// The most there can ever be at once, for the thread that may not be late.
    @Test func neverLate() {
        var m = Mixer(rate: 48000), x = Ears(), l = [Float](repeating: 0, count: 480), r = l, all = 0.0; m.bank = bank; m.render(&l, &r, 480); x.rolls(2, side: 0)
        for _ in 0..<600 { for t in [Tone.burst, .egg, .egg, .stone, .rib, .roll, .bite, .hello] { x.play(t, over: true) }; m.cued = x.cued; let from = DispatchTime.now().uptimeNanoseconds; m.render(&l, &r, 480); all += Double(DispatchTime.now().uptimeNanoseconds - from) / 1e6 }; print(String(format: "HEARD 10 ms with all places taken: %.3f ms", all / 600)); #if !DEBUG
        #expect(all / 600 < 2)
        #endif
    }

    /// As it is measured for broadcasting (BS.1770): filtered as ears hear, in parts of 0.4 s, and what is quiet doesn't count.
    private static func loudness(_ l: [Float], _ r: [Float]) -> Double {
        func heard(_ x: [Float]) -> [Double] { var y = x.map(Double.init); for (b, a) in [([1.53512485958697, -2.69169618940638, 1.19839281085285], [-1.69065929318241, 0.73248077421585]), ([1.0, -2, 1], [-1.99004745483398, 0.99007225036621])] { var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0; for i in y.indices { let v = y[i], o = b[0] * v + b[1] * x1 + b[2] * x2 - a[0] * y1 - a[1] * y2; x2 = x1; x1 = v; y2 = y1; y1 = o; y[i] = o } }; return y }
        let a = heard(l), b = heard(r), e = stride(from: 0, to: a.count - 19200, by: 4800).map { i -> Double in var s = 0.0; for k in i..<(i + 19200) { s += a[k] * a[k] + b[k] * b[k] }; return s / 19200 }; func lufs(_ x: Double) -> Double { -0.691 + 10 * log10(max(x, 1e-12)) }; func mean(_ l: [Double]) -> Double { l.isEmpty ? 0 : l.reduce(0, +) / Double(l.count) }
        let one = e.filter { lufs($0) > -70 }, gate = lufs(mean(one)) - 10; return lufs(mean(one.filter { lufs($0) > gate }))
    }
}
