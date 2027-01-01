// The same body at another age: maker/grow.js. Day 0 is when it hatches, 120 is a full life.
//
// By the game's own numbers (ontology/samples/bodies.jsonld, time.jsonld): parts are all there from the start, and their measures go from a
// starting level to what its genes say, half of the way in 56 hours, fastest at first, until day 10. The body grows until day 13, fastest in
// the middle. Color, marks, glow and clearness are settled in the egg. Down goes on for life.
//
// What says itself where it begins (`starts`) begins there. Two things are drawn otherwise than measured, because a newborn has to be somebody:
// eyes that say nothing have their full measure from the start, and no other part is less than a quarter of itself.
import Foundation

/// How old somebody looks.
struct Age: Sendable {
    /// 1 is just hatched, and it is 0 from day 12 on. `aged` goes from 0 to 1 between days 92 and 116.
    var young = 0.0, aged = 0.0
    /// It still wears a piece of its shell.
    var shell = false

    init() {}
    init(day: Double) { young = pow(clamp(1 - day / 12), 1.15); aged = clamp((day - 92) / 24); shell = day < 0.6 }
    var grown: Bool { young == 0 && aged == 0 }
}

private let START: [(Body.Channel, Double)] = [(.length, 0.05), (.width, 0.1), (.flatness, 0.1), (.joining, 0), (.bend, 0), (.hardness, 0)]
/// What is quicker, and begins elsewhere: a newborn is mostly head, has no neck yet, and its pupils fill its eyes.
private let FIRST: [(Body.Channel, from: Double, soon: Bool)] = [(.pupil, 1, true), (.white, 0, false), (.head, 1, true), (.neck, 0, false)]

/// How far a part has come, 0..1: the sum of what its window lets it grow.
private func come(_ day: Double, half: Double = 56.0 / 24) -> Double {
    let opens = 0.5, closes = 10.0
    func grown(_ d: Double) -> Double { let u = clamp((d - opens) / (closes - opens)); return 1 - pow(2, -((closes - opens) * (u - (u * u) / 2)) / half) }
    return clamp(grown(day) / grown(closes))
}

/// What grows before a face without being its mouth, such as jaws or a fringe, and whatever grows on that. A newborn isn't drawn with more of it than there is, or it would hide its eyes.
/// One hard thing in the middle of whoever has no mouth is a bill, and that is its mouth.
private func beforeTheFace(_ b: Body) -> Set<String> {
    let there = b.parts.filter { $0.on == "muzzle" }; func opens(_ p: Body.Part) -> Bool { p.levels[.opening, default: 0] >= 0.12 && p.levels[.hardness, default: 0] < 0.5 }; let none = !there.contains(where: opens)
    var all = Set(there.filter { !opens($0) && !(none && !$0.mirrored && $0.levels[.hardness, default: 0] >= 0.5) }.map(\.id)), n = -1
    while n != all.count { n = all.count; for p in b.parts where all.contains(p.on) { all.insert(p.id) } }; return all
}

/// The same from the other side: the body a creature of the game really has on that day, as it is to be drawn. What has grown is the truth, with
/// all that food, warmth and play have made of it. Added is only what `grown` draws otherwise than measured, and by day 10 that has come to nothing,
/// but for down, which takes longer. On somebody whom nothing has pushed the two come to the same until day 12. Then `grown` has all of its down at
/// once, and here it goes on coming.
func drawn(_ now: Body, toward: Body, day: Double) -> Body {
    let left = 1 - come(day), ref = Plan(toward), u = clamp(day / 13), w = u < 0.5 ? 2 * u * u : 1 - 2 * (1 - u) * (1 - u); var b = now
    let before = beforeTheFace(toward)
    b.parts = zip(now.parts, toward.parts).map { p, to in
        var q = p; let see = to.levels[.seeing, default: 0] >= 0.3
        func add(_ k: Body.Channel, _ much: Double) { if let x = p.levels[k] { q.levels[k] = clamp(x + much) } }
        for (k, start) in START + [(.opening, 0.1), (.seeing, 0.3)] {
            guard left > 0, let goal = to.levels[k], p.starts[k] == nil else { continue }; let whole = k == .opening || k == .seeing || (k == .width && (see || p.on == "muzzle" && !before.contains(p.id)))
            let least: Double = switch k { case .length: ref.legIds.contains(p.id) || before.contains(p.id) ? 0 : ref.limbIds.contains(p.id) ? 0.5 : 0.24; case .width: before.contains(p.id) ? 0 : 0.42; case .flatness: before.contains(p.id) ? 0 : 0.6; default: 0 }
            add(k, ((whole ? goal : min(goal, max(min(start, goal), goal * least))) - start) * left)
        }
        if let down = to.levels[.down] { add(.down, down * 0.75 * pow(2, -day / 5)) }; return q
    }
    if Age(day: day).young > 0 { b.coat = mix(max(0.24, min(0.42, now.coat)), now.coat, w); if let x = now.levels[.width], left > 0 { b.levels[.width] = clamp(x + 0.14 * left) } }
    return b
}

/// The body on that day. `ref` is the plan of who it is when grown, which decides what its legs are.
func grown(_ data: Body, day: Double, ref: Plan) -> Body {
    let age = Age(day: day); if age.grown { return data }
    let g = come(day), g2 = come(day, half: 28.0 / 24), u = clamp(day / 13), w = u < 0.5 ? 2 * u * u : 1 - 2 * (1 - u) * (1 - u)
    func first(_ l: inout [Body.Channel: Double], _ which: [Body.Channel]) { for (k, from, soon) in FIRST where which.contains(k) { if let to = l[k] { l[k] = mix(from, to, soon ? g2 : g) } } }
    var b = data; let before = beforeTheFace(data)
    b.parts = data.parts.map { p in
        var q = p; let see = p.levels[.seeing, default: 0] >= 0.3; first(&q.levels, [.pupil, .white])
        for (k, from) in p.starts { if let to = p.levels[k] { q.levels[k] = mix(from, to, g) } }
        for (k, start) in START {
            guard let to = p.levels[k], p.starts[k] == nil, !(k == .width && (see || p.on == "muzzle" && !before.contains(p.id))) else { continue }
            let least: Double = switch k { case .length: ref.legIds.contains(p.id) || before.contains(p.id) ? 0 : ref.limbIds.contains(p.id) ? 0.5 : 0.24; case .width: before.contains(p.id) ? 0 : 0.42; case .flatness: before.contains(p.id) ? 0 : 0.6; default: 0 }
            q.levels[k] = to == 0 ? 0 : mix(min(max(min(start, to), to * least), to), to, g)
        }
        if let down = p.levels[.down], down != 0 { q.levels[.down] = down * mix(0.75, 1, 1 - pow(2, -day / 5)) }
        return q
    }
    if age.young > 0 {
        b.size = mix(min(0.1, data.size * 0.5), data.size, w); b.coat = mix(max(0.24, min(0.42, data.coat)), data.coat, w)
        b.levels[.length] = mix(0.05, data.levels[.length] ?? 0.4, g); b.levels[.width] = mix(0.24, data.levels[.width] ?? 0.5, g); b.levels[.bend] = (data.levels[.bend] ?? 0.1) * g
        first(&b.levels, [.head, .neck])
    }
    return b
}
