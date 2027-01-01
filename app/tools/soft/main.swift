// soft.exe <scenes.json> <folder>: draws them with the app's own code (app/Morrow/CreatureMoments.swift). soft.mjs makes PNGs of what comes out.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import MorrowCore

func say(_ s: String) { print(s); fflush(stdout) }
let arguments = CommandLine.arguments
guard arguments.count > 2 else { say("soft <scenes.json> <folder>"); exit(2) }
/// soft.exe game <folder> <as>[:what is done after a while][&with whom][@place or country][+seconds][~hour][#who else is there] ...: moments of the game as somebody sees
/// them, without words. With who stands in for life.
@MainActor func game(_ folder: String, _ moments: [String]) throws {
    let now: Second = 1_800_000_000, r = try Renderer(), bodies = Bodies(); var load: Load?
    for m in moments {
        func part(_ c: Character) -> String? { m.split(separator: c, maxSplits: 1).dropFirst().first.map { String($0.prefix { !":@+~&#".contains($0) }) } }
        let who = String(m.prefix { !":@+~&#".contains($0) }), hour = part("~").flatMap(Double.init) ?? 0, seconds = part("+").flatMap(Double.init) ?? 6, country = part("@").flatMap { p in Country.all.contains { $0.id == p } ? p : nil } ?? "wind"
        if load?.place.country.id != country { load = Load(country) }; try r.go(to: load!); var l = StandIn(now: now, as: who), seen = l.seen.there("wind"); if let p = part("@"), country == "wind" { seen.beings[0].place = "PlaceKind_" + p }
        if who == "family" { for id in m.split(separator: "#").dropFirst().compactMap({ Int($0.prefix { $0.isNumber }) }) { seen.beings.append(Being(id: id, name: nil, stage: "LifeStage_Adult", hatched: now - 30 * 86400, place: seen.beings[0].place)) } }
        var s = Encounter(World(load!.place, hour: hour), seen); s.grow(by: l); var own = false; func live(_ t: Double) { for _ in 0..<Int(t) { if !own { l.live(until: l.seen.now + 1); s.tell(l.seen) }; for _ in 0..<60 { s.step(1 / 60) } }; for _ in 0..<Int(t.truncatingRemainder(dividingBy: 1) * 60) { s.step(1 / 60) } }; func ask(_ d: Deed) { for r in s.act(d, now: l.seen.now) { l.ask(r) } }
        own = country == "wind" && part("@") != nil || seen.beings.count > 1; live(3); if let d = part(":") { for w in d.split(separator: ",") { switch w { case "touch": ask(.touch); case "call": ask(.call(nil)); case "ball": ask(.rollBall); case "give": s.open(true); case "knock": ask(.knock); ask(.knock)
            case "hatch": l = StandIn(now: now, as: "hatched"); s.tell(l.seen); s.grow(by: l); ask(.knock); ask(.knock)
            default: if let g = Gift(rawValue: String(w)) { ask(.give(g)) } else { own = true; seen.now = l.seen.now; let a = "Action_" + w, other = part("&").flatMap { Int($0) }; seen.beings[0].activity = .init(id: 5, action: a, doer: Act.allCases.contains { $0.rawValue == a } ? Seen.caretaker : 1, other: other ?? 1, began: seen.now, ends: seen.now + 99); s.tell(seen) } } } }; live(seconds)
        let p = s.picture(0.4615), i = try r.image(p, try bodies.things(s.parts, r.creatures), width: 590, height: 1278), name = m.replacingOccurrences(of: ":", with: "-").replacingOccurrences(of: "~", with: "-h").replacingOccurrences(of: "@", with: "-in-").replacingOccurrences(of: ",", with: "-").replacingOccurrences(of: "&", with: "-with-").replacingOccurrences(of: "#", with: "-and-")
        try i.bytes.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".bgra")); say("picture \(name) \(i.width) \(i.height)")
    }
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
do {
    if arguments[1] == "game" { try game(arguments[2], Array(arguments.dropFirst(3))); exit(0) }
    if arguments[1] == "widgets" { try widgets(arguments[2]); exit(0) }
    if arguments[1] == "faces" { try faces(arguments[2], Array(arguments.dropFirst(3))); exit(0) }
    try CreatureMoments.draw(URL(fileURLWithPath: arguments[1]), bare: true, say: say) { image, name in
        try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)")
    }
    // And everything that can be given, on nothing.
    let stills = try Stills(MTLCreateSystemDefaultDevice()!)
    for k in ["ThingKind_Apple", "ThingKind_Cheese", "ThingKind_Blanket", "ThingKind_Brush", "Gift_medicine", "Gift_broth", "Gift_dressing", "Gift_warmth"] where arguments.contains("gifts") { let i = try stills.picture(ofGift: k, size: 240); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(k + ".bgra")); say("picture \(k) 240 240") }
    for b in MorrowBeasts.Body.samples where arguments.contains("gifts") && ["pip", "umber", "casement", "late1", "cobble", "choir", "late4", "eddy"].contains(b.id) { let g = Grown(b), flat = Ground { _, _ in 0 }; var who = Beast(g, flat); for i in 1...90 { who.step(1 / 60, Double(i) / 60, Now(.watch), flat) }; let s = Sight(who.seen, g.look), i = try stills.picture(of: [.somebody(try stills.creatures.body(of: g), s)], in: s.box(g), size: 420); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent("still-" + b.id + ".bgra")); say("picture still-\(b.id) 420 420") }
    let s = strayed(); if s.times > 0 { say("\(s.times) times four neighbors didn't ask the same, last in \(s.in)") }
} catch { say("failed: \(error)"); exit(1) }
