// Who comes of whom: maker/breed.js, only so that tests can meet bodies nobody has thought up. The game breeds in its own core, by the same rules
// but with draws of its own.
import Foundation
@testable import MorrowBeasts

/// Chance that says what it is for: the same words always give the same number.
struct Words {
    private var h: UInt32 = 2_166_136_261, empty = true
    init(_ w: String...) { for s in w { add(s) } }
    private mutating func add(_ s: String) { if !empty { h = (h ^ 47) &* 16_777_619 }; empty = false; for b in s.utf8 { h = (h ^ UInt32(b)) &* 16_777_619 } }
    static func / (w: Words, s: String) -> Words { var w = w; w.add(s); return w }
    var draw: Double { var h = h; h ^= h >> 15; h = h &* 2_246_822_519; h ^= h >> 13; h = h &* 3_266_489_917; return Double(h ^ (h >> 16)) / 4_294_967_296 }
}

struct Genome {
    /// Where a part comes from, on what it sits, its measures and the ways it leans to.
    struct Sprout { var address: String, root: String, on: String, mirrored: Bool, places: [Place: Double], levels: [Body.Channel: Double], ways: [Body.Way: Double], starts: [Body.Channel: Double] }
    enum Place: String, CaseIterable { case along, around, leaning, turned, rolled }
    struct One { var traits: [String: Double], leaning: Double, turned = 0.0, core: [Body.Channel: Double], blocks: [String: [Sprout]] }
    var id: String, sets: [One], from: [String] = []
}

private let BLOCK = ["crown": "Crown", "brow": "Face", "muzzle": "Face", "back": "Back", "underside": "Legs"], FULLER = ["Crown": true, "Face": true, "Legs": true, "Back": false], BLOCKS = ["Back", "Crown", "Face", "Legs"]
private let CORE: [Body.Channel] = [.length, .width, .bend, .hue, .lightness, .pattern, .marking, .markHue, .head, .neck]
private let CHANCES: [String: (Double, Double)] = ["shift": (0.08, 0.25), "leap": (0.01, 0.9), "hue": (0.2, 0.3), "move": (0.05, 0.1), "wander": (0.01, 0.5), "copy": (0.05, 0.08), "extend": (0.05, 0), "graft": (0.05, 0.08), "lose": (0.065, 0)]
private func round_(_ k: String) -> Bool { ["hue", "markHue", "around", "turned", "rolled"].contains(k) }
/// Halfway between two: by the shorter way on a circle.
private func half(_ a: Double, _ b: Double, _ k: String) -> Double { round_(k) ? turn(min(a, b) + ((max(a, b) - min(a, b) + 0.5).truncatingRemainder(dividingBy: 1) - 0.5) / 2) : (a + b) / 2 }

/// An occurrence and all it is on, down to the region.
private func line(_ o: Genome.Sprout, _ list: [Genome.Sprout]) -> [Genome.Sprout] { var l = [o]; while BLOCK[l.last!.on] == nil, let n = list.first(where: { $0.address == l.last!.on }) { l.append(n) }; return l }
private func twice(_ o: Genome.Sprout, _ list: [Genome.Sprout]) -> Bool { line(o, list).contains(where: \.mirrored) }

func genome(_ d: Body, mutability: Double = 0.3) -> Genome { let s = set(d, mutability); return Genome(id: d.id, sets: [s, s]) }
private func set(_ d: Body, _ mutability: Double, ways: [String: [Body.Way: Double]] = [:]) -> Genome.One {
    func region(_ p: Body.Part) -> String { BLOCK[p.on] != nil ? p.on : region(d.parts.last { $0.id == p.on }!) }
    var s = Genome.One(traits: ["size": d.size, "coat": d.coat, "mutability": mutability], leaning: d.leaning, core: d.levels.filter { CORE.contains($0.key) }, blocks: Dictionary(uniqueKeysWithValues: BLOCKS.map { ($0, []) }))
    for p in d.parts { s.blocks[BLOCK[region(p)]!]!.append(.init(address: d.id + ":" + p.id, root: d.id + ":" + p.id, on: BLOCK[p.on] != nil ? p.on : d.id + ":" + p.on, mirrored: p.mirrored, places: [.along: p.along, .around: p.around, .leaning: p.leaning, .turned: p.turned, .rolled: p.rolled], levels: p.levels, ways: ways[p.id] ?? p.way.map { w in [.stretch: w == .stretch ? 0.7 : 0.25, .spread: w == .spread ? 0.7 : 0.25, .cover: w == .cover ? 0.7 : 0.25] } ?? [:], starts: p.starts)) }
    return s
}
/// A founder as the game draws one: each of its two sets by itself, a mean and a triangle around it.
func founded(_ name: String) -> Genome {
    let F = J.read("founding"); func level(_ v: J, _ w: Words) -> Double { clamp(v[0].v + v[1].v * ((w / "one").draw + (w / "two").draw - 1)) }
    func one(_ n: String) -> Genome.One {
        let w = Words(name, n); func trait(_ k: String, _ mean: Double, _ spread: Double) -> Double { clamp(mean + spread * ((w / k / "one").draw + (w / k / "two").draw - 1)) }
        var d = Body(); d.id = name; d.size = trait("size", 0.5, 0.4); d.coat = trait("coat", 0.5, 0.4); d.leaning = F["body"]["leaning"].v; for (k, v) in F["body"]["levels"].row { d.levels[Body.Channel(rawValue: k)!] = level(v, w / "body" / k) }; var ways: [String: [Body.Way: Double]] = [:]
        d.parts = F["parts"].list.map { p in
            var q = Body.Part(id: p["id"].text!, on: p["on"].text!); q.along = p["along"].v; q.around = p["around"].v; q.leaning = p["leaning"].v; q.turned = p["turned"].v; q.mirrored = p["mirrored"].yes; if !p["rolled"].isNone { q.rolled = p["rolled"].v }; for (k, v) in p["starts"].row { q.starts[Body.Channel(rawValue: k)!] = v.v }
            ways[q.id] = [:]; for (k, v) in p["levels"].row { let x = level(v, w / q.id / k); if let way = Body.Way(rawValue: k) { ways[q.id]![way] = x } else { q.levels[Body.Channel(rawValue: k)!] = x } }; return q
        }
        return set(d, trait("mutability", 0.3, 0.3), ways: ways)
    }
    return Genome(id: name, sets: [one("first"), one("second")])
}

/// What one parent hands on: of each block one of its two, whole, and then changed.
private func pass(_ g: Genome, _ name: String) -> Genome.One {
    let w = Words(name)
    func which(_ b: String) -> Genome.One { g.sets[(w / "which" / b).draw < 0.5 ? 0 : 1] }
    var was = which("Frame"); let core = which("Core"); was.core = core.core; was.leaning = core.leaning; was.turned = core.turned; for b in BLOCKS { was.blocks[b] = which(b).blocks[b] }; var now = was; let ready = (g.sets[0].traits["mutability"]! + g.sets[1].traits["mutability"]!) / 2
    /// All changes that fall on one level are added up, and it is clamped once.
    func shift(_ x: inout Double, _ k: String, _ kinds: [(String, Double, Double)], _ w: Words) { var d = 0.0; for (n, chance, size) in kinds where (w / k / n / "whether").draw < chance { d += ((w / k / n / "how far").draw * 2 - 1) * size }; if d != 0 { x = round_(k) ? turn(x + d) : clamp(x + d) } }
    func kinds(_ k: String) -> [(String, Double, Double)] { (k == "hue" ? ["shift", "leap", "hue"] : ["shift", "leap"]).map { ($0, CHANCES[$0]!.0, CHANCES[$0]!.1) } }
    func move(_ x: inout Double, _ k: String, _ w: Words) { var d = 0.0; for n in ["move", "wander"] where (w / n / "whether").draw < CHANCES[n]!.0 { d += ((w / n / k / "how far").draw * 2 - 1) * CHANCES[n]!.1 }; if d != 0 { x = round_(k) ? turn(x + d) : clamp(x + d) } }
    // 1. Shift and Move. Everything is looked at as it was received.
    for k in ["size", "coat", "mutability"] { shift(&now.traits[k]!, k, [("shift", 0.05 * ready, 0.15), ("leap", 0.01 * ready, 0.8)], w / "Frame") }
    for k in now.core.keys { shift(&now.core[k]!, k.rawValue, kinds(k.rawValue), w / "Core") }; move(&now.leaning, "leaning", w / "Core"); move(&now.turned, "turned", w / "Core")
    for b in BLOCKS { for i in now.blocks[b]!.indices {
        var o = now.blocks[b]![i]; let v = w / b / o.address; for k in o.levels.keys { shift(&o.levels[k]!, k.rawValue, kinds(k.rawValue), v) }; for k in o.ways.keys { shift(&o.ways[k]!, k.rawValue, kinds(k.rawValue), v) }; for k in Genome.Place.allCases { move(&o.places[k]!, k.rawValue, v) }; now.blocks[b]![i] = o
    } }
    // 2. What is added: one more in each block at most, and which is looked at first is drawn.
    var places: [(String, String)] = []; for b in BLOCKS { for a in was.blocks[b]!.map(\.address).sorted() { places.append((b, a)) } } // BLOCKS are in order already
    var tries: [(Double, String, String, String)] = [], gained: [String: Int] = [:]
    for b in BLOCKS { for o in was.blocks[b]! { for n in ["copy", "extend", "graft"] where (w / b / o.address / n / "whether").draw < CHANCES[n]!.0 { tries.append(((w / b / o.address / n / "when").draw, n, b, o.address)) } } }
    for (_, n, b, a) in tries.sorted(by: { $0.0 < $1.0 }) {
        let o = now.blocks[b]!.first { $0.address == a }!, pair = twice(o, now.blocks[b]!), v = w / b / a / n; var c = o, into = b; c.address = "\(name)/\(n)/\(n == "graft" ? b + "/" : "")\(a)"
        func beside(_ x: Genome.Sprout) { func far(_ k: String) -> Double { ((v / k / "which way").draw < 0.5 ? -1 : 1) * (CHANCES[n]!.1 / 2) * (1 + (v / k / "how far").draw) }; let d = far("along"), al = x.places[.along]! + d; c.places[.along] = clamp(al >= 0 && al <= 1 ? al : x.places[.along]! - d); c.places[.around] = turn(x.places[.around]! + far("around")) }
        if n == "copy" { beside(o) } else if n == "extend" { c.on = a; c.places[.along] = 1; c.mirrored = false } else {
            let (t, by) = places[Int((v / "by which").draw * Double(places.count))], others = now.blocks[t]!, x = others.first { $0.address == by }!, onPair = twice(x, others); into = t
            if (v / "beside or on").draw < 0.5 { let under = BLOCK[x.on] != nil ? nil : others.first { $0.address == x.on }; beside(x); c.on = x.on; c.mirrored = (pair || onPair) && !(under.map { twice($0, others) } ?? false) } else { c.on = by; c.places[.along] = (v / "along").draw; c.places[.around] = (v / "around").draw; c.mirrored = pair && !onPair }
        }
        if gained[into, default: 0] >= 1 || now.blocks[into]!.count >= 32 || line(c, now.blocks[into]!).count > 8 { continue }; gained[into, default: 0] += 1; now.blocks[into]!.append(c)
    }
    // 3. What is lost goes with all that is on it by now. If nothing would be left, nothing goes.
    for b in BLOCKS { let gone = Set(was.blocks[b]!.filter { (w / b / $0.address / "lose").draw < 0.065 }.map(\.address)), all = now.blocks[b]!, left = all.filter { !line($0, all).contains { gone.contains($0.address) } }; if !left.isEmpty { now.blocks[b] = left } }
    return now
}
func child(_ a: Genome, _ b: Genome, _ id: String) -> Genome { Genome(id: id, sets: [pass(a, id + "/first"), pass(b, id + "/second")], from: [a.id, b.id]) }

/// The body a genome gives: the core halfway between both sets; of head, face and legs the fuller set, of the back the sparer one.
func show(_ g: Genome) -> Body {
    let (a, b) = (g.sets[0], g.sets[1]); var d = Body(), found: [(Int, String, Genome.Sprout, Bool)] = []; d.id = g.id; d.name = g.id; d.size = (a.traits["size"]! + b.traits["size"]!) / 2; d.coat = (a.traits["coat"]! + b.traits["coat"]!) / 2; d.leaning = (a.leaning + b.leaning) / 2
    for k in CORE { if let x = a.core[k], let y = b.core[k] { d.levels[k] = half(x, y, k.rawValue) } else if let x = a.core[k] ?? b.core[k] { d.levels[k] = x } }
    for n in BLOCKS { let more = a.blocks[n]!.count - b.blocks[n]!.count, i = more == 0 ? ((Words(g.id, "showing", n)).draw < 0.5 ? 0 : 1) : (more > 0) == FULLER[n]! ? 0 : 1, l = g.sets[i].blocks[n]!; for o in l { found.append((line(o, l).count, n, o, twice(o, l))) } }
    found.sort { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 != $1.1 ? $0.1 < $1.1 : $0.2.address < $1.2.address }; var room = 128
    for (_, _, o, pair) in found { room -= pair ? 2 : 1; if room < 0 { break }; var p = Body.Part(id: o.address, on: o.on); p.along = o.places[.along]!; p.around = o.places[.around]!; p.leaning = o.places[.leaning]!; p.turned = o.places[.turned]!; p.rolled = o.places[.rolled]!; p.mirrored = o.mirrored; p.levels = o.levels; p.starts = o.starts; p.way = o.ways.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }.first?.key; d.parts.append(p) }
    return d
}
/// A valley where nobody chooses: everybody finds somebody, by chance, for so many generations.
func valley(_ founders: [Genome], generations: Int, many: Int, _ name: String) -> [Genome] {
    var all = founders; for t in 1...generations { all = (0..<many).map { i in let w = Words(name, "\(t)", "\(i)"), p = Int((w / "mother").draw * Double(all.count)), q = (p + 1 + Int((w / "father").draw * Double(all.count - 1))) % all.count; return child(all[p], all[q], "\(name).\(t).\(i)") } }; return all
}
