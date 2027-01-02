// soft.exe <scenes.json> <folder> [gifts | lives | faces | beginnings]: draws them with the app's own code (app/Morrow/CreatureMoments.swift). soft.mjs makes PNGs of what comes out.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import MorrowCore
import MorrowStandIn
import Playing

func say(_ s: String) { print(s); fflush(stdout) }
let arguments = CommandLine.arguments
guard arguments.count > 2 else { say("soft <scenes.json> <folder>"); exit(2) }
/// soft.exe game <folder> <as>[:what is done after a while][&with whom][@place or country][+seconds][~hour][#who else is there][^what has come there] ...: moments of the game as somebody sees
/// them, without words. With who stands in for life (MorrowStandIn).
@MainActor func game(_ folder: String, _ moments: [String]) throws {
    let now: Second = 1_800_000_000, r = try Renderer(), bodies = Bodies(); var load: Load?
    for m in moments {
        func part(_ c: Character) -> String? { m.split(separator: c, maxSplits: 1).dropFirst().first.map { String($0.prefix { !":@+~&#^".contains($0) }) } }
        let who = String(m.prefix { !":@+~&#^".contains($0) }), hour = part("~").flatMap(Double.init) ?? 0, seconds = part("+").flatMap(Double.init) ?? 6, country = part("@").flatMap { p in Country.all.contains { $0.id == p } ? p : nil } ?? "wind"
        if load?.place.country.id != country { load = Load(country) }; try r.go(to: load!); var l = StandIn(now: now, as: who), seen = l.seen.there("wind"); if let p = part("@"), country == "wind" { seen.beings[0].place = "PlaceKind_" + p }
        if let w = part("^") { let o = Thing(id: 50, kind: "ThingKind_" + w, place: seen.beings[0].place); seen.things.append(o); l.adds(o) }; if who == "family" { for id in m.split(separator: "#").dropFirst().compactMap({ Int($0.prefix { $0.isNumber }) }) { seen.beings.append(Being(id: id, name: nil, stage: "LifeStage_Adult", hatched: now - 30 * 86400, place: seen.beings[0].place)) } }
        var s = Encounter(World(load!.place, hour: hour), seen); s.grow(by: l); var own = false, thumb: Thumb?, rest = seconds
        func live(_ t: Double) { if thumb != nil { var left = t; var since = 0.0; while left > 0 { for d in thumb!.step(1 / 60, &s) { ask(d) }; for r in s.asks(now: l.seen.now) { say("asks \(r.kind) \(r.act?.rawValue ?? "")"); l.ask(r) }; s.step(1 / 60); left -= 1 / 60; since += 1 / 60; if since >= 1 { since -= 1; l.live(until: l.seen.now + 1); s.tell(l.seen) } }; return }
             for _ in 0..<Int(t) { if !own { l.live(until: l.seen.now + 1); s.tell(l.seen) }; for _ in 0..<60 { s.step(1 / 60) } }; for _ in 0..<Int(t.truncatingRemainder(dividingBy: 1) * 60) { s.step(1 / 60) } }; func ask(_ d: Deed) { for r in s.act(d, now: l.seen.now) { if thumb != nil { say("asks \(r.kind) \(r.act?.rawValue ?? "")") }; l.ask(r) } }
        own = country == "wind" && part("@") != nil || seen.beings.count > 1 || part("^") != nil; live(3); if let d = part(":") { for w in d.split(separator: ",") { switch w { case "touch": ask(.touch); case let w where w.hasPrefix("tap."): if let p = Touched(rawValue: String(w.dropFirst(4))).flatMap({ s.sees($0) }) { s.point(p.x, p.y); for _ in 0..<6 { s.step(1 / 60) }; ask(.tap); s.pointsNowhere() }; case "stroke": if let f = s.figure { let e = s.world.eye, v = f.at + V3(sin(f.heading) * f.front * 0.5, f.tall * 0.62, cos(f.heading) * f.front * 0.5) - e.at; func dot(_ a: V3, _ b: V3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }; let d = -dot(v, e.back); s.point(dot(v, e.right) / (d * e.half * 0.46) / 2 + 0.5, 0.5 - dot(v, e.up) / (d * e.half) / 2); ask(.touch) }; case let w where w.hasPrefix("turn"): let n = Double(w.dropFirst(4)) ?? 0; for _ in 0..<20 { ask(.look(n / 20, 0)); s.step(1 / 60) }; for _ in 0..<60 { s.step(1 / 60) }; case "call": ask(.call(nil))
            case let w where w.hasPrefix("at"), let w where w.hasPrefix("find"): // at30x77: a finger taps there, in hundredths of the picture. findstone, findbark: on the first thing of that material or name
                s.world.fit(0.4615); let n = w.dropFirst(2).split(separator: "x").compactMap { Double($0) }; guard let p = w.hasPrefix("find") ? s.finds(String(w.dropFirst(4))) : n.count == 2 ? (x: n[0] / 100, y: n[1] / 100) : nil else { say("there is no \(w.dropFirst(4)) in the picture"); break }
                let u = s.under(p.x, p.y, finger: 26.0 / 852); var h = Hands(); s.point(p.x, p.y); for d in h.down(.init(1, p.x * 393, p.y * 852), at: 0, under: u) + h.up(1, at: 0.08, height: 852) { ask(d) }; s.pointsNowhere(); say("tapped \(w) at \(p.x) \(p.y)")
            case let w where w.hasPrefix("to"): s.world.fit(0.4615); if s.goes(to: "PlaceKind_" + w.dropFirst(2), now: l.seen.now).isEmpty { say("nobody goes to \(w.dropFirst(2)): there are \(s.world.ownPlaces)") } // toTarn: one walks there
            case let w where w.hasPrefix("look."): if let p = s.turn(toward: String(w.dropFirst(5))) { ask(.look(p, 0)) } // look.tide: toward the way that leads there
            case let w where w.hasPrefix("go.") || w.hasPrefix("with."): // go.tide+1: on the way into that country, so many seconds after one has set out; with.tide: somebody has come along, and comes in so many seconds after that
                let id = String(w.split(separator: ".")[1]), from = country; s.world.fit(0.4615); _ = s.leaves(to: id, place: Ring.entrance(id, from: from), now: l.seen.now, walking: true); var left = seconds, n = 0.0; seen = l.seen; seen.beings[0].next = .init(id: 0, action: "Action_ComeAlong", doer: 1, other: Seen.caretaker, began: seen.now + 20, ends: seen.now + 20); s.tell(seen)
                while s.isSettingOut, left > 0 || w.hasPrefix("with.") { s.step(1 / 60); left -= 1 / 60; n += 1 / 60 }; own = true; rest = 0
                if left > 0 || w.hasPrefix("with.") { say("one has walked for \(n) s, and comes into \(id)"); let there = Load(id); load = there; try r.go(to: there); var none = l.seen; none.beings = []; var e = Encounter(World(there.place, hour: hour), none, kept: s.kept); e.world.fit(0.4615); e.arrives(from: from, walking: true); s = e
                    if w.hasPrefix("with.") { for _ in 0..<480 { s.step(1 / 60) }; var all = l.seen; all.now += 8; all.beings[0].place = Ring.entrance(id, from: from); all.beings[0].activity = .init(id: 9, action: "Action_ComeAlong", doer: 1, other: Seen.caretaker, began: all.now, ends: all.now + 30); s.tell(all); s.grow(by: l); rest = seconds } else { rest = left } }
            case let w where w.hasPrefix("wait"): for _ in 0..<Int((Double(w.dropFirst(4)) ?? 0) * 60) { s.step(1 / 60) }
            case "ball": ask(.rollBall); case let w where w.contains(".") && Thumb.How(rawValue: String(w.split(separator: ".")[1])) != nil: let p = w.split(separator: "."); thumb = Thumb(s, String(p[0]), Thumb.How(rawValue: String(p[1]))!); if thumb == nil { say("there is no \(p[0])") }; case "give": s.open(true); case "knock": ask(.knock)
            case let w where w.hasPrefix("taps"): // taps7: so many taps with a finger, twice a second, all over the egg
                for i in 0..<(Int(w.dropFirst(4)) ?? 12) {
                    guard let egg = l.seen.beings.last(where: { $0.hatched == nil }), let f = s.figure(of: egg.id), !f.out else { break }; let p = s.seen(f.at + s.world.eye.right * (f.tall * 0.27 * sin(Double(i) * 2.4)) + V3(0, f.tall * (0.5 + 0.26 * cos(Double(i) * 2.1 + 0.4)), 0)), x = p.x, y = p.y; s.point(x, y); if !s.egg(.down(x, y)) { say("no egg there") }; for r in s.asks(now: l.seen.now) { l.ask(r) }; for _ in 0..<5 { s.step(1 / 60) }; s.egg(.up); s.pointsNowhere()
                    if i < (Int(w.dropFirst(4)) ?? 12) - 1 { for _ in 0..<25 { s.step(1 / 60) } }; l.live(until: l.seen.now + 1); s.tell(l.seen); s.grow(by: l)
                }
            default: if let g = Gift(rawValue: String(w)) { ask(.give(g)) } else { own = true; seen.now = l.seen.now; let a = "Action_" + w, other = part("&").flatMap { Int($0) }; seen.beings[0].activity = .init(id: 5, action: a, doer: Act.allCases.contains { $0.rawValue == a } ? Seen.caretaker : 1, other: other ?? 1, thing: seen.things.first { $0.kind == (["Action_BringForComfort", "Action_WrapUp"].contains(a) ? "ThingKind_Blanket" : ["Action_PlayCatch", "Action_Push", "Action_ChaseTogether"].contains(a) ? "ThingKind_Ball" : "") }?.id ?? (part("^") == nil ? nil : 50), began: seen.now, ends: seen.now + 99); s.tell(seen) } } } }; live(rest)
        let p = s.picture(0.4615), i = try r.image(p, try bodies.things(s.parts, r.creatures), width: 590, height: 1278), name = m.replacingOccurrences(of: ":", with: "-").replacingOccurrences(of: "~", with: "-h").replacingOccurrences(of: "@", with: "-in-").replacingOccurrences(of: ",", with: "-").replacingOccurrences(of: "&", with: "-with-").replacingOccurrences(of: "#", with: "-and-").replacingOccurrences(of: "^", with: "-at-")
        try i.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".bgra")); if let f = thumb?.at { say("finger \(name) \(Int(f.x)) \(Int(f.y))") }; say("picture \(name) \(i.width) \(i.height)")
    }
}
/// A thumb that takes something and does something with it, all by `Hands` as on glass. What: what it takes; how: what it does with that.
struct Thumb {
    enum How: String { case toss, hold, over, feint, hit, mouth, back, lay, off, drag, tug, bough }
    private var h = Hands(), t = 0.0, from: (x: Double, y: Double), how: How, side = 1.0, what: String, again = false
    /// Where it is now, in points, as long as it is down.
    private(set) var at: (x: Double, y: Double)?
    init?(_ s: Encounter, _ what: String, _ how: How) { guard let p = s.sees("ThingKind_" + what) else { return nil }; from = (p.x * 393, p.y * 852); self.how = how; self.what = what; let n = s.sees(.nose)?.x ?? 0.5; side = n < 0.5 ? 1 : -1; if !(0...1).contains(p.x) || !(0...1).contains(p.y) { say("\(what) is out of the picture: \(p)") } }
    private static func laid(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ f: (x: Double, y: Double), _ t: Double) -> (p: (x: Double, y: Double), up: Bool) { let k = min(1, max(0, (t - 0.2) / 1.2)), e = k * k * (3 - 2 * k); return ((a.x + ((b.x + f.x) / 2 - a.x) * e, a.y + (b.y - 78 - a.y) * e), t >= 2.2) }
    private func way(_ t: Double, _ s: Encounter) -> (p: (x: Double, y: Double), up: Bool) {
        typealias P = (x: Double, y: Double); func go(_ a: P, _ b: P, _ k: Double) -> P { let k = min(1, max(0, k)), e = k * k * (3 - 2 * k); return (a.x + (b.x - a.x) * e, a.y + (b.y - a.y) * e) }
        func on(_ w: Touched) -> P { let p = s.sees(w) ?? (0.5, 0.6); return (p.x * 393, p.y * 852) }
        let start = t < 0.2, up = (x: 110.0, y: 440.0), over = (x: 300.0, y: 430.0); if start { return (from, false) }
        switch how {
        case .toss: return (t < 0.9 ? go(from, up, (t - 0.2) / 0.7) : t < 2.2 ? go(up, over, (t - 0.9) / 1) : (over.x - 60 * max(0, t - 2.3) / 0.1, over.y - 170 * max(0, t - 2.3) / 0.1), t >= 2.4)
        case .hold: return (t < 0.9 ? go(from, up, (t - 0.2) / 0.7) : go(up, over, (t - 0.9) / 1), false)
        case .over: let c = on(.crown); return (go(from, (c.x, c.y - 74), (t - 0.2) / 0.8), false)
        case .feint: let u = max(0, t - 2) / 0.09; return (t < 0.9 ? go(from, (150, 440), (t - 0.2) / 0.7) : (150 + 150 * min(1, u), 440 - 60 * min(1, u)), false)
        case .hit: let b = on(.back), side = b.x < 196 ? 1.0 : -1, a = (x: b.x + side * 170, y: b.y - 20), u = max(0, t - 1.4) / 0.1; return (t < 1.4 ? go(from, a, (t - 0.2) / 0.8) : (a.x - side * 130 * u, a.y + 10 * u), t >= 1.5)
        case .mouth, .back: let n = on(.nose), a = (x: n.x, y: n.y + 30), p = go(from, a, (t - 0.2) / 1.2); return (how == .back && t > 6 ? go(p, (196 + side * 150, n.y + 20), (t - 6) / 0.35) : p, false)
        case .lay: let b = on(.back), f = on(.cheek); return (go(from, ((b.x + f.x) / 2, b.y - 78), (t - 0.2) / 1.2), t >= 2.2)
        case .off: if t < 6 { return Thumb.laid(from, on(.back), on(.cheek), t) }; let to = (x: from.x < 196 ? 350.0 : 43, y: 560.0); return (t < 6.2 ? from : t < 7.4 ? go(from, to, (t - 6.2) / 1.2) : go(to, (to.x, 690), (t - 7.4) / 0.5), t >= 8.4) // laid over them as with lay, and then pulled off again
        case .drag, .tug: let f = on(.foot).y + 22, x = 196 + 110 * sin(max(0, t - 1.2) * 1.3); let p = go(from, (x, f - 60), (t - 0.2) / 1); return (how == .tug && t > 5 ? go(p, (x < 196 ? 40 : 353, f - 110), (t - 5) / 1.2) : p, false)
        case .bough: return (t < 2 ? go(from, (200, 520), (t - 0.2) / 1) : go((200, 520), from, (t - 2) / 1), t >= 3.3)
        }
    }
    mutating func step(_ dt: Double, _ s: inout Encounter) -> [Deed] {
        if how == .off, t >= 6, !again, let q = s.sees("ThingKind_" + what) { again = true; from = (q.x * 393, q.y * 852); h = Hands() }; let first = t == 0 || again && h.quiet && at == nil && t < 6.1
        var d: [Deed] = []; let (p, up) = way(t, s)
        if first { d = h.down(.init(1, p.x, p.y), at: t, under: s.under(p.x / 393, p.y / 852, finger: 26 / 852)); s.point(p.x / 393, p.y / 852); at = p; if !d.contains(where: { if case .take = $0 { true } else { false } }) { say("the finger takes nothing there: \(s.under(p.x / 393, p.y / 852))") } } else if up { if !h.quiet { d = h.up(1, at: t, height: 852); s.pointsNowhere(); at = nil } } else { s.point(p.x / 393, p.y / 852); d = h.moved(.init(1, p.x, p.y), at: t); at = p }
        t += dt; return d
    }
}
/// soft.exe life <folder> <days> <seed> [<from>-<to>]: somebody real, with somebody who plays (app/Life/InGame, Playing): moments of their days as one sees them, what was
/// written in the sky and what was done, and at the end how it grew and what the pages say.
@MainActor func life(_ folder: String, _ days: Int, _ seed: Int, _ away: String) async throws {
    let saves = FileManager.default.temporaryDirectory.appending(path: "playing-\(UUID().uuidString)"); defer { try? FileManager.default.removeItem(at: saves) }
    let zone = TimeZone(identifier: "Europe/Berlin")!, begins: Second = 1_775_030_400, r = try Renderer(), bodies = Bodies(); var load = Load("wind"); try r.go(to: load); var drawn: [String: Int] = [:], last = "", since = 0, told = 0
    let p = Player(in: saves, zone: zone, seed: seed); func save(_ i: CGImage, _ n: String) throws { try i.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent(n + ".bgra")); say("picture \(n) \(i.width) \(i.height)") }
    // Nobody comes from one day to another, or with a + somebody only sees to it.
    let gap = away.split(whereSeparator: { "-+".contains($0) }).compactMap { Int($0) }, cared = away.contains("+")
    for d in 0..<days { if gap.count == 2, d >= gap[0], d < gap[1] { if d == gap[0], cared { try await p.cares(until: begins + Second(gap[1]) * 86400 - 3600) }; continue }; for (k, h) in [0, 10.5, 13].enumerated() where k != 1 || d % 2 == 0 {
        // In the morning, in the evening, and late, when it is dark.
        try await p.visit(.init(at: begins + Second(Double(d) * 86400 + h * 3600), seconds: 215)) { p, m in
            let c = "\(p.scene.chapter)".prefix { $0 != "(" }, what = c == "living" ? m.what.replacingOccurrences(of: "Action_", with: "") : String(c); if what != last { last = what; since = 0 } else { since += 1 }
            // Each thing as it is first to be seen, and now and then again, when it is where it does it.
            guard since == 4 || (c == "hatching" && since == 2), c != "living" || what.isEmpty || p.scene.isDoing, drawn[what, default: 0] < (c == "living" ? 2 : 1), (drawn[what] ?? -9) != d || c != "living" else { return }
            if load.place.country.id != p.country { load = Load(p.country); try r.go(to: load) } // where the egg lies life has drawn
            drawn[what, default: 0] += 1; var s = p.scene; let q = s.picture(0.4615); try save(try r.image(q, try bodies.things(s.parts, r.creatures), width: 590, height: 1278), String(format: "d%02d-%d-%03d-", d, k, m.second) + (what.isEmpty ? "nothing" : what)); say("      \(p.log.last?.says ?? "")")
        }
        for l in p.log[told...] { say("day \(d) \(String(format: "%3d", max(0, Int(l.at - begins) % 86400 % 36000))) \(l.says)") }; told = p.log.count; for c in p.calls { say("   the phone would say in \((c.at - p.seen.now) / 3600) h: \(c.title). \(c.text)") }
        for g in p.outside?.glimpses.prefix(4) ?? [] { say("   the widget in \((g.at - p.seen.now) / 3600) h: \(g.says) \(g.help ?? "") \(g.what)") }
    } }
    guard let b = p.being else { say("nobody is there any more"); return }
    let w = Pages.words, stills = try Stills(r.device); say("== \(b.name ?? "?"), \(w.age(b, now: p.seen.now)), \(b.stage), seen doing it for \(p.shownDoing) s and on the way for \(p.onTheWay) s, lost \(p.lost.count)"); for x in Words.all.become(b) { say("   \(x)") }; for (_, x) in w.close(b) { say("   close: \(x)") }; for x in w.can(b) { say("   can: \(x)") }
    for e in w.days(b, now: p.seen.now) { say("-- \(e.when)\n\(e.says)") }; say("states \(b.states.mapValues { ($0 * 100).rounded() / 100 }) signs \(b.signs)")
    for (l, x) in w.grew(b, now: p.seen.now) { if let f = await p.form(of: b.id, at: l.at) { try save(try stills.portrait(Outer(f), size: 590), "z-" + x.replacingOccurrences(of: " ", with: "-")) } }
}
/// soft.exe widgets <folder>: the pictures in the widgets, without the ground that lies over their lower edge.
@MainActor func widgets(_ folder: String) throws {
    let now: Second = 1_800_000_000, r = try Renderer(), load = Load("wind"); try r.go(to: load)
    for (who, size, hour) in [("known", 0, 0.0), ("starving", 0, 0.5), ("egg", 0, 0), ("gone", 1, 0), ("known", 1, 0.5), ("freezing", 2, 1), ("evening", 2, 0.5)] as [(String, Int, Double)] {
        let l = StandIn(now: now, as: who), z = Outside.sizes[size]; var s = Encounter(World(load.place, hour: hour), l.seen); s.grow(by: l); let g = Outside([l.seen], parted: [], country: "wind", light: { _ in hour }).glimpses[0], pose = Outside.pose(g.what), (p, parts) = s.portrait(pose.action, place: g.what == .asleep ? "PlaceKind_Den" : "PlaceKind_Clearing", hour: hour, aspect: Double(z.wide) / Double(z.high), signs: pose.signs, low: Outside.ground(z.name, bad: g.bad) / Double(z.high))
        let i = try r.image(p, try Bodies().things(parts, r.creatures), width: z.wide * 2, height: z.high * 2), n = "\(z.name)-\(who)"; try i.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent(n + ".bgra")); say("picture \(n) \(i.width) \(i.height)")
    }
}
/// soft.exe faces <folder> <id:day> ...: portraits for the pages.
@MainActor func faces(_ folder: String, _ who: [String]) throws {
    let stills = try Stills(MTLCreateSystemDefaultDevice()!), now: Second = 1_800_000_000, l = StandIn(now: now, as: "family")
    for w in who { let p = w.split(separator: ":"), id = Int(p[0])!, at = p.count > 1 ? Double(p[1]).map { now - 41 * 86400 - 99 + Second($0 * 86400) } : nil; if let f = l.form(of: id, at: at) { let i = try stills.portrait(Outer(f), asleep: p.count > 2, size: 300), n = w.replacingOccurrences(of: ":", with: "-"); try i.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent(n + ".bgra")); say("picture \(n) 300 300") } }
    let b = try stills.picture(ofGift: "ThingKind_Ball", size: 240); try b.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent("ball.bgra")); say("picture ball 240 240")
}

/// A country as it lives, with somebody who stands in: what app/tools/lives.mjs says step by step.
struct Lives: Decodable {
    struct Step: Decodable { let place, action, name: String?, signs: [String]?, hour, happen, seconds: Double?, hear: [String: Double]? }
    let country: String, steps: [Step]
    @MainActor func draw(_ save: (CGImage, String) throws -> Void) throws {
        let load = Load(country), renderer = try Renderer(); try renderer.go(to: load); let life = StandIn(now: 1_800_000_000); var seen = life.seen, scene = Encounter(World(load.place, hour: steps.first?.hour ?? 0), seen), n = 100; scene.grow(by: life); let bodies = Bodies()
        for s in steps {
            var b = seen.beings[0]; if let p = s.place { b.place = p }; if let g = s.signs { b.signs = g }; n += 1; if s.place != nil || s.action != nil { b.activity = s.action.map { Activity(id: n, action: $0, doer: b.id, began: seen.now, ends: seen.now + 9999) } }
            seen.beings[0] = b; if let h = s.hour { scene.world.wantedHour = h }; scene.tell(seen); for (n, l) in s.hear ?? [:] { scene.world.hear(n, l) }; if let w = s.happen { _ = scene.act(.happen(w), now: seen.now) }
            for _ in 0..<Int((s.seconds ?? 0) * 60) { scene.step(1 / 60) }
            if let name = s.name { try save(renderer.image(scene.picture(1179.0 / 2556), try bodies.things(scene.parts, renderer.creatures), width: 1179, height: 2556), name) }
        }
    }
}

/// Somebody's face on nothing, large: for the icon (app/tools/icon.mjs). from: from which side, 0 is from the front. reach: how many of its heads are in the picture each way.
struct Face: Decodable {
    let name, who: String, from, reach, size: Double, hour, up, aside: Double?, feel: [String: Double]?
    @MainActor func draw(_ stills: Stills) throws -> CGImage {
        let g = Grown(MorrowBeasts.Body.samples.first { $0.id == who }!), flat = MorrowBeasts.Ground { _, _ in 0 }; var b = Beast(g, flat), feelings = Feelings(); for (k, v) in feel ?? [:] { feelings[MorrowBeasts.Feeling(rawValue: k)!] = v }
        for i in 1...240 { var n = Now(.watch, feel: feelings, see: SIMD3(sin(from) * 6, 1.3, cos(from) * 6)); n.age = Double(i) / 60; b.step(1 / 60, Double(i) / 60, n, flat) }
        let s = Sight(b.seen, g.look), r = b.seen.bones[g.headBone], h = g.look.head, p = SIMD4<Float>(h.x, h.y, h.z, 1), at = SIMD3<Double>(Double((r.x * p).sum()), Double((r.y * p).sum()), Double((r.z * p).sum())), k = Double(h.w)
        return try stills.picture(of: [.somebody(try stills.creatures.body(of: g), s)], in: (at + SIMD3(cos(from) * (aside ?? 0) * k, (up ?? 0) * k, -sin(from) * (aside ?? 0) * k), reach * k), heading: from + 0.6, size: Int(size), hour: hour ?? 0)
    }
}

/// An egg as the game has it: found, tapped, opening; or the place where somebody lay (app/tools/beginnings.mjs). All of it is the game's own `Encounter`.
struct Start: Decodable {
    /// tapped: so many seconds after five taps. food: so many seconds after it has been given some, when it has a name. far: how far the egg has come, 0 to 1. tap: so many seconds after a finger tapped it at its
    /// left. rock: how far it is pulled, in shares of the picture's breadth; and then `swing` seconds after it has been let go of.
    let name, country, who: String, hour: Double, tapped, open: Double?, gone: Bool?, food, far, tap, rock, swing: Double?
    @MainActor func draw(_ load: Load, _ renderer: Renderer) throws -> CGImage {
        var life = StandIn(now: 1_800_000_000, as: gone == true ? "gone" : "egg").seen; life.things = []; life.beings[0].place = Beginning.of(country).place; if let far { life.beings[0].states["State_Incubation"] = far }; try renderer.go(to: load)
        var s = Encounter(World(load.place, hour: hour), life); func live(_ t: Double) { for _ in 0..<Int(t * 60) { s.step(1 / 60) } }
        func grow() { for n in s.needs { s.grown(Outer(Form(drawn: who, day: life.beings[0].hatched == nil ? nil : n.lies ? 131 : 0, ripe: 1)!, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } }
        grow(); live(6); if tap != nil || rock != nil, let f = s.figure {
            let p = s.seen(f.at + V3(0, f.tall * 0.6, 0)); s.egg(.down(p.x - (tap == nil ? 0 : 0.06), p.y)); if let tap { live(min(tap, 0.08)); s.egg(.up); live(max(0, tap - 0.08)) }
if let rock { live(0.5); for i in 1...30 { s.egg(.moved(p.x + rock * Double(i) / 30, p.y)); live(1.0 / 60) }; live(0.6); if let swing { s.egg(.up); live(swing) } }
        }; if let tapped { for _ in 0..<5 { _ = s.act(.knock, now: life.now); live(0.5) }; live(tapped) }
        if let open { life.beings[0].hatched = life.now; life.beings[0].stage = "LifeStage_Newborn"; s.tell(life); grow(); _ = s.act(.knock, now: life.now); live(open) }
        if let food { s.met(); _ = s.act(.give(.fruit), now: life.now); life.beings[0].activity = MorrowCore.Activity(id: 7, action: "Action_Feed", doer: MorrowCore.Seen.caretaker, other: life.beings[0].id, began: life.now, ends: life.now + 30); s.tell(life); live(food) }
        var p = s.picture(1179.0 / 2556); p.shade = true; return try renderer.image(p, try Bodies().things(s.parts, renderer.creatures), width: 1179, height: 2556)
    }
}

/// What somebody does, moment by moment, and where on the screen that is: for app/CLEAR.md, which is drawn over it. Nobody lives here: each step says what life says.
struct Deeds: Decodable {
    /// yours: the activity is ours, with them. declined: life has just said no to that act. seconds: how long it goes on before the picture. from: where the buttons begin.
    struct Step: Decodable { let name, place, action, deed, declined: String?, yours, open: Bool?, thing: Int?, states: [String: Double]?, signs: [String]?, seconds, from: Double? }
    let country: String?, hour: Double?, who: String?, steps: [Step]
    @MainActor func draw(_ save: (CGImage, String) throws -> Void) throws {
        let load = Load(country ?? "wind"), renderer = try Renderer(), bodies = Bodies(); try renderer.go(to: load); let life = StandIn(now: 1_800_000_000, as: who ?? "pip"); var seen = life.seen, n = 100, left = 0.0
        var s = Encounter(World(load.place, hour: hour ?? 0), seen); s.buttonsFrom = 0.81; s.grow(by: life) // as with the buttons of an iPhone 15
        func live(_ t: Double) { for _ in 0..<Int((t * 60).rounded()) { s.step(1 / 60); left += 1 / 60; if left >= 1 { left -= 1; seen.now += 1; s.tell(seen) } } }
        for q in steps {
            n += 1; if q.deed == "named" { s.isNamed() } else if q.deed == "feed" { _ = s.falls(.fruit, now: seen.now) } else if let d = q.deed { let deed: Deed? = switch d { case "call": .call(nil); case "touch": .touch; case "letGo": .letGo; case "knock": .knock; case "wind": .happen(1); case "hand": .raiseHand; case "praise": .praise; case "ball": .rollBall; case "part": .part; default: Gift(rawValue: d).map { .give($0) } }; if let deed { _ = s.act(deed, now: seen.now) } }
            if let f = q.from { s.buttonsFrom = f }; if let o = q.open { s.open(o) }; if let p = q.place { seen.beings[0].place = p }; if let x = q.states { seen.beings[0].states.merge(x) { $1 } }; if let g = q.signs { seen.beings[0].signs = g }
            if let a = q.action { seen.beings[0].activity = a.isEmpty ? nil : Activity(id: n, action: a, doer: q.yours == true ? Seen.caretaker : 1, other: q.yours == true ? 1 : nil, thing: q.thing, began: seen.now, ends: seen.now + 24) }
            if let d = q.declined { seen.beings[0].activity = nil; seen.outcomes.append(Outcome(id: n, action: d, other: 1, at: seen.now, end: .declined)) }; s.tell(seen); live(q.seconds ?? 0)
            guard let name = q.name else { continue }; try save(renderer.image(s.picture(393.0 / 852), try bodies.things(s.parts, renderer.creatures), width: 786, height: 1704), name)
            if let f = s.figure { func at(_ p: V3) -> String { let q = s.seen(p); return String(format: "[%.4f,%.4f]", q.x, q.y) }; let up = V3(0, f.tall * 0.5, 0); say("at \(name) {\"feet\":\(at(f.at)),\"head\":\(at(f.head)),\"middle\":\(at(f.at + up)),\"ball\":\(s.ballAt.map(at) ?? "null"),\"hand\":\(s.shown.map { "[\($0.x),\($0.y),\($0.come),\($0.knock)]" } ?? "null"),\"small\":\"\(s.line.says)\"}") }
        }
    }
}

do {
    if arguments.contains("deeds") { for d in try JSONDecoder().decode([Deeds].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))) { try d.draw { i, n in try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(n + ".bgra")); say("picture \(n) \(i.width) \(i.height)") } }; exit(0) }
    if arguments.contains("beginnings") {
        let renderer = try Renderer(); var load: Load?; for s in try JSONDecoder().decode([Start].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))) { if load?.place.country.id != s.country { load = Load(s.country) }; let i = try s.draw(load!, renderer); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(s.name + ".bgra")); say("picture \(s.name) \(i.width) \(i.height)") }; exit(0)
    }
    if arguments[1] == "life" { try await life(arguments[2], Int(arguments[3]) ?? 14, arguments.count > 4 ? Int(arguments[4]) ?? 5 : 5, arguments.count > 5 ? arguments[5] : ""); exit(0) }
    if arguments[1] == "game" { try game(arguments[2], Array(arguments.dropFirst(3))); exit(0) }
    if arguments[1] == "widgets" { try widgets(arguments[2]); exit(0) }
    if arguments[1] == "faces" { try faces(arguments[2], Array(arguments.dropFirst(3))); exit(0) }
    if arguments.contains("faces") { let stills = try Stills(MTLCreateSystemDefaultDevice()!); for f in try JSONDecoder().decode([Face].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))) { let i = try f.draw(stills); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(f.name + ".bgra")); say("picture \(f.name) \(i.width) \(i.height)") }; exit(0) }
    if arguments.contains("lives") { try JSONDecoder().decode(Lives.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))).draw { image, name in try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)") }; exit(0) }
    func keep(_ image: CGImage, _ name: String) throws { try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)") }
    if arguments[1] == "visits" { try VisitMoments.draw(arguments[3].split(separator: ",").map(String.init), hour: Double(arguments[4]) ?? 0, country: arguments.count > 5 ? arguments[5] : "wind", say: say, save: keep); exit(0) } // app/tools/visit.mjs
    try CreatureMoments.draw(URL(fileURLWithPath: arguments[1]), bare: true, say: say) { image, name in
        try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)")
    }
    // And everything that can be given, on nothing.
    let stills = try Stills(MTLCreateSystemDefaultDevice()!)
    for k in ["ThingKind_Apple", "ThingKind_Cheese", "ThingKind_Blanket", "ThingKind_Brush", "Gift_medicine", "Gift_broth", "Gift_dressing", "Gift_warmth"] where arguments.contains("gifts") { let i = try stills.picture(ofGift: k, size: 240); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(k + ".bgra")); say("picture \(k) 240 240") }
    for b in MorrowBeasts.Body.samples where arguments.contains("gifts") && ["pip", "umber", "casement", "late1", "cobble", "choir", "late4", "eddy"].contains(b.id) { let g = Grown(b), flat = MorrowBeasts.Ground { _, _ in 0 }; var who = Beast(g, flat); for i in 1...90 { who.step(1 / 60, Double(i) / 60, Now(.watch), flat) }; let s = Sight(who.seen, g.look), i = try stills.picture(of: [.somebody(try stills.creatures.body(of: g), s)], in: s.box(g), size: 420); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent("still-" + b.id + ".bgra")); say("picture still-\(b.id) 420 420") }
    let s = strayed(); if s.times > 0 { say("\(s.times) times four neighbors didn't ask the same, last in \(s.in)") }
} catch { say("failed: \(error)"); exit(1) }
