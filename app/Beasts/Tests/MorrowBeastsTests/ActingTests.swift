// Every feeling and everything somebody can do, company, and a pet's own wishes, against more.json, which tools/web.mjs takes from the web version.
import Foundation
import Testing
@testable import MorrowBeasts

private func data(_ name: String) -> Body { Body.samples.first { $0.id == name } ?? bodies["far descendant, grown"]! }
private let eye = V3(2, 1.5, 6)

/// One of the acts: what it is told.
private struct Act {
    var doing: Doing?, feel = Feelings(), nose: V3?, touched = false, go: ((inout Beast) -> Void)?, blocks: [Block] = [], water: Double?
    init(_ name: String) {
        if name.hasPrefix("to ") { doing = Doing(rawValue: String(name.dropFirst(3)))!; if [.drink, .graze, .nuzzle, .sniff].contains(doing!) { nose = V3(0.4, 0.05, 0.6) }; return }
        switch name {
        case "half hurt and hungry": feel = [.limping: 0.5, .hunger: 0.7, .tiredness: 0.6]
        case "trusting, asleep": doing = .nap; feel = [.trusting: 1]
        case "touched": touched = true
        case "on its way, and hurt": go = { $0.go(1.5, 2, speed: 1) }; feel = [.limping: 1]
        case "round a stone": go = { $0.go(0.8, 3, speed: 1.2, face: 1) }; blocks = [Block(x: 0.4, z: 1.6, r: 0.3)]
        case "in deep water": go = { $0.go(1.5, 2, speed: 1) }; water = 1.2
        default: feel[name == "flatten" ? .flattened : Feeling(rawValue: name)!] = 1
        }
    }
}

@Suite struct Acting {
    @Test(arguments: ["pip, grown", "eddy, grown", "umber, grown", "shingle, grown", "hark, grown", "cobble, 0", "casement, 116", "far descendant, 4"]) func everyFeelingAndEveryAct(_ who: String) {
        let p = who.components(separatedBy: ", "), g = Grown(data(p[0]), day: Double(p[1])), acts = more["acts"][who].row; #expect(acts.count == 41)
        for (name, w) in acts {
            let act = Act(name); var ground = bumpy; if let h = act.water { ground.water = { _, _ in h } }; var b = Beast(g, ground), n = 0; b.put(0.2, 0.1, heading: 0.6, ground); act.go?(&b)
            for i in 0..<180 {
                if act.touched && i == 30 { b.touch() }
                let t = Double(i) / 60, now = Now(act.doing, age: t, feel: act.feel, see: eye, nose: act.nose, wind: [0.3, 0.1], blocks: act.blocks), (asked, mood) = b.ask(1 / 60, t, now, ground); b.rig.step(1 / 60, t, asked, ground); b.show(1 / 60, t, now, asked.signs, mood, ground)
                if i == 69 || i == 179 { check(b, asked, w[n], "\(who), \(name), \(n): "); n += 1 }
            }
        }
    }
    private func check(_ b: Beast, _ asked: Asked, _ w: J, _ n: String) {
        let s = b.seen, k = s.skin; func sixteen(_ r: Rows) -> [Double] { [r.x, r.y, r.z].reduce(into: [[Double]](repeating: [], count: 4)) { c, r in for i in 0..<4 { c[i].append(Double(r[i])) } }.enumerated().flatMap { $0.element + [$0.offset == 3 ? 1 : 0] } }
        same(sum(Move.allCases.map { asked.pose[$0] } + [asked.pose.up]), w["asked"], n + "asked"); same([asked.breath, asked.tremble, asked.slow], w["rest"].l, n + "breath, tremble, slow")
        same(sum(b.rig.bones.flatMap(MorrowBeastsTests.sixteen)), w["bones"], n + "bones", 5e-4); same(b.rig.head, w["head"], n + "head"); same(b.rig.mid, w["mid"], n + "middle")
        same([k.fade, k.green, k.cold, k.sneeze, k.ribs, k.torn, k.sore, k.soreLeg, k.snow].map(Double.init), w["paint"].l, n + "paint"); same(sum(sixteen(k.wound)), w["wound"], n + "wounds", 5e-4); same([Double(k.mouth.x), Double(k.mouth.y), Double(k.mouth.z), 0], w["mouth"].l, n + "mouth")
        if !s.eyes.isEmpty { same([sum(s.eyes.flatMap { four($0.lid) }), sum(s.eyes.flatMap { four($0.gaze) })] + [\EyeNow.x, \.y, \.z, \.at].map { p in sum(s.eyes.flatMap { four($0[keyPath: p]).prefix(3) }) }, w["eyes"].l, n + "eyes") }
        same([Double(s.puffs.count), sum(s.puffs.flatMap(four))], w["puffs"].l, n + "puffs")
        if let h = b.hair { same([sum(h.p.map(Double.init)), sum(h.at.flatMap { [Double($0.x), Double($0.y), Double($0.z)] }), sum(h.out.flatMap { [Double($0.x), Double($0.y), Double($0.z)] })], w["hair"].l, n + "hair", 5e-4) } else { #expect(w["hair"].isNone) }
        if !b.webs.isEmpty { same([sum(b.webs.flatMap { $0.at.flatMap { [Double($0.x), Double($0.y), Double($0.z)] } }), sum(b.webs.flatMap { $0.out.flatMap { [Double($0.x), Double($0.y), Double($0.z)] } })], w["webs"].l, n + "webs", 5e-4) }
    }

    @Test(arguments: ["play", "look", "rest", "rest, both large", "sulk", "three", "parent and child", "tall parent and two", "parent and egg", "one of them is ill"]) func company(_ name: String) {
        enum One { case beast(Beast), egg(Egg) }
        let w = more["company"][name]; var all: [One] = w["who"].list.enumerated().map { i, v in
            let id = v.text ?? v[0].text!, x = Double(i) * 1.2 - 0.6, z = 0.4 * Double(i), h = 0.3 * Double(i)
            if v[1].text == "egg" { var e = Egg(data(id)); e.put(x, z, heading: h, bumpy); return .egg(e) }; var b = Beast(Grown(data(id), day: v[1].isNone ? nil : v[1].v), bumpy); b.put(x, z, heading: h, bumpy); return .beast(b)
        }
        var c = Company(all.map { switch $0 { case .beast(let b): .init(b); case .egg(let e): .init(e) } }, home: .zero, seed: 11) { _, _, _ in true }; let apart = w["wish"].text == "apart", wish = apart ? nil : w["wish"].text.flatMap(Company.Mode.init); var n = 0
        for i in 0..<1800 {
            let t = Double(i) / 60, turns = c.step(1 / 60, all.map { switch $0 { case .beast(let b): .init(b); case .egg(let e): .init(e) } }, wish: wish, yaw: 0.2, eye: eye, apart: apart, bumpy)
            for (k, o) in turns.enumerated() { switch all[k] { case .beast(var b): b.take(o.order, bumpy); b.step(1 / 60, t, Now(o.doing, age: o.age, feel: o.feel, see: o.see, nose: o.nose, wind: [0.1, 0]), bumpy); all[k] = .beast(b); case .egg(var e): e.take(o.order, bumpy); e.step(1 / 60, t, feel: o.feel, bumpy); all[k] = .egg(e) } }
            guard i % 300 == 299 else { continue }; let v = w["log"][n], at = "\(name), \(n): "; n += 1
            #expect(c.mode?.rawValue == v["mode"].text, "\(at)"); #expect(turns.map { $0.doing?.rawValue } == v["doing"].list.map(\.text), "\(at)"); same(turns.map(\.age), v["age"].l, at + "for how long", 1e-3); same([c.more, c.breadth], v["room"].l, at + "room")
            same(all.flatMap { o -> [Double] in switch o { case .beast(let b): [b.at.x, b.at.z, b.heading]; case .egg(let e): [e.at.x, e.at.z, e.heading] } }, v["at"].l, at + "where", 1e-3); same(xyz(turns.compactMap(\.see)), v["see"].l, at + "what they see", 1e-3)
        }
        #expect(n == 6)
    }

    private struct Nobody: Walker { var left = 0.0, going = false; mutating func go(_ x: Double, _ z: Double, speed: Double, near: Double, face: Double?) { going = true; left = 1 }; mutating func stop() { going = false } }
    @Test func wishes() {
        let watch = Life.Wish("watch", time: 2...4) { _ in 1 }, drink = Life.Wish("drink", time: 3...5, eases: [.thirst: 1], at: { .init(x: 1, z: 1) }) { 3 * $0.need[.thirst]! * $0.need[.thirst]! }, nap = Life.Wish("nap", time: 5...9, eases: [.sleep: 1]) { 5 * $0.need[.sleep]! * $0.need[.sleep]! }, hide = Life.Wish("hide", time: 3...4) { _ in 0 }
        func live(_ wishes: [Life.Wish], _ steps: Int, hide: String?) -> Life { var who = Nobody(), l = Life(wishes, first: "watch", seed: 5, &who); for i in 0..<steps { if who.going { who.left -= 1 / 60; if who.left < 0 { who.going = false } }; l.step(1 / 60, afraid: hide != nil && i > 3000 && i < 3400, hide: hide, &who) }; return l }
        #expect(live([watch, drink, nap], 3600, hide: nil).told.filter { $0.1 == .doing }.map(\.0) == numbers["a minute of behavior"].list.map { $0.text! })
        let l = live([watch, drink, nap, hide], 7200, hide: "hide"), w = more["life"]; #expect(Array(l.told.dropFirst()).map { "\($0.0) \($0.1.rawValue)" } == w["log"].list.map { $0.text! }); same(Life.Need.allCases.map { l.need[$0]! }, w["need"].l, "needs"); same([l.fear, l.joy], [w["fear"].v, w["joy"].v], "fear, joy")
    }

    @Test(arguments: ["pip", "umber"]) func egg(_ who: String) {
        let w = more["eggs"][who]; var e = Egg(data(who), ripe: w["age"].text == "ripe" ? 1 : 0.7), n = 0; let s = e.shell; same([Double(s.high), Double(s.crack), Double(s.seed), Double(s.much)], [w["high"].v, w["crack"].v, w["seed"].v, w["much"].v], "shell"); same(Array(four(s.blot).prefix(3)), w["lit"].l, "blots"); same(Array(four(s.blotDim).prefix(3)), w["dim"].l, "blots")
        same([Double(e.corners.count), Double(e.indices.count / 3)], [w["corners"].v, w["triangles"].v], "mesh"); same(sum(e.corners.flatMap { [Double($0.x), Double($0.y), Double($0.z)] }), w["position"], "corners"); same(sum(e.corners.flatMap { [Double($0.nx), Double($0.ny), Double($0.nz)] }), w["normal"], "which way they look")
        e.put(0.3, 0.2, heading: 0.5, bumpy); for i in 0..<360 {
            if i == 200 { e.touch() }; e.step(1 / 60, Double(i) / 60, bumpy); guard i % 90 == 89 else { continue }; let v = w["steps"][n], b = e.bone, k = v["large"].v; n += 1; same(b.at, v["at"], "where"); same([length(b.x), length(b.y), length(b.z)], [k, k, k], "how large")
            same([atan2(-b.z.y, b.z.z), asin(clamp(b.z.x / k, -1, 1)), atan2(-b.y.x, b.x.x)], v["turned"].l, "how it lies")
        }
    }
}
