// Several in one picture: what they do with each other. kit/company.js. The first is the pet of the house, the others are a friend on a visit, a
// child, an egg.
//
//   look     stand and take each other in; now and then one of them looks at you
//   play     by turns one jumps and the other ducks, and then it goes round and round
//   rest     lie side by side, touching, the small one against the large one
//   sulk     lie apart, back to back. One of them looks over, when the other doesn't
//   apart    the first of them isn't well: it stays where it is, and the others stand a little way off and look at it
//   family   the large one puts its nose to the small one, which looks up; an egg is kept warm
//
// Nobody is asked what body they have: how near they come and where a nose is, the body says itself. Company moves nobody. It says what each is
// to do and where to go (`Turn`), and whoever draws them passes that on.
import Foundation

public struct Company: Sendable {
    public enum Mode: String, CaseIterable, Sendable { case look, play, rest, sulk, family, apart
        fileprivate var time: (Double, Double) { switch self { case .look: (6, 9); case .play: (9, 13); case .rest: (14, 20); case .sulk: (12, 16); case .family: (9, 14); case .apart: (9, 9) } }
        fileprivate var gap: Double { switch self { case .look, .sulk: 0.5; case .play: 0.7; case .apart: 0.9; default: 0 } }
        fileprivate var deep: Double { switch self { case .rest, .family: 0.5; case .look: 0.35; case .play: 0.2; default: 0.3 } }
        fileprivate var lying: Bool { self == .rest || self == .family || self == .sulk }
    }
    /// What one of them is like, as far as the others have to know.
    public struct Member: Sendable {
        let egg: Bool, long: Bool, one: Bool, S: Double, R: Double, L: Double, headR: Double, coat: Double, leaning: Double, young: Double, size: Double, reach: Double, tips: Double
        /// How far it reaches from where it stands: ahead, behind, and to each side. The same lying flat. How far what is on its head sticks out
        /// ahead when it bows, and half as broad as it is rolled up asleep.
        let f: Double, b: Double, w: Double, lf: Double, lb: Double, horn: Double, ball: Double

        public init(_ b: Beast) {
            let P = b.grown.plan, rest = P.rest, shown = P.pool[P.parts].filter { $0.drawn && !$0.limb }, pts = shown.flatMap(\.pts), z0 = P.long ? rest.p[P.NT].z : 0, ahead = P.headC.z + P.headR + (P.snout?.long ?? 0) * 0.7 - z0
            let behind = P.long ? P.R * 6 : max(P.R, -min(rest.p.map(\.z).min()!, pts.map { $0.z * 0.85 }.min() ?? 1e9)), w = max(P.R * 1.1, min((ahead + behind) * 0.36, max(pts.map { abs($0.x) }.max() ?? 0, 0) * 0.5))
            let tail = shown.filter { $0.region == .back && $0.host == nil && $0.along < 0.3 }.map(\.len).max() ?? 0; func along(_ a: Double, _ e: Double) -> Double { P.len.enumerated().reduce(0) { s, l in let j = Double(l.offset); return s + l.element * max(0, min(j + 1, e) - max(j, a)) } }
            egg = false; long = P.long; one = P.one; S = P.S; R = P.R; L = P.L; headR = P.headR; coat = P.coat; leaning = P.leaning; young = P.age.young; size = b.grown.size; reach = b.reach; tips = shown.filter { $0.region != .back }.flatMap { $0.pts.map { abs($0.x) } }.max() ?? 0
            f = max(ahead, P.R); self.b = behind; self.w = w; lf = P.long ? ahead : along(P.anchor, Double(P.N)) + P.headR * 1.5; lb = P.long ? behind : along(0, P.anchor) + tail * 0.95
            horn = max(0, P.pool[P.parts].filter { $0.drawn && $0.region == .crown }.flatMap { $0.pts.map { $0.y - P.headC.y } }.max() ?? 0); ball = P.long ? w * 1.2 : P.one ? P.R * 1.05 : P.L * 0.4 + P.R * 0.85 + (P.coat > 0.5 ? P.S * 0.22 : 0)
        }
        public init(_ e: Egg) { let w = e.w, P = e.plan; egg = true; long = false; one = true; S = P.S; R = w; L = w * 2; headR = w * 0.6; coat = P.coat; leaning = P.leaning; young = 1; size = e.size; reach = e.h; tips = 0; f = w * 1.05; b = f; self.w = f; lf = f; lb = f; horn = 0; ball = w }
    }
    /// Where one of them is now.
    public struct Here: Sendable {
        var pos: V3, heading: Double, middle: V3, head: V3, goal: SIMD2<Double>?
        public init(_ b: Beast) { pos = b.at; heading = b.heading; middle = b.middle; head = b.head; goal = b.rig.goal.map { [$0.x, $0.z] } }
        public init(_ e: Egg) { pos = e.at; heading = e.heading; middle = e.middle; head = e.middle }
    }
    public enum Order: Sendable { case go(x: Double, z: Double, speed: Double, near: Double, face: Double?), stop, put(x: Double, z: Double, heading: Double) }
    /// What one of them is to do. Nobody tells the pet anything while it isn't well.
    public struct Turn: Sendable { public var doing: Doing?, age = 0.0, see: V3?, nose: V3?, feel = Feelings(), order: Order? }

    public private(set) var mode: Mode?
    /// How much further off one has to be than for just standing there; how broad they are together; where the middle of all of them is.
    public private(set) var more = 1.0, middle = SIMD2<Double>.zero
    public let breadth: Double
    /// With a tiny child the grown one lies behind it: how far off one has to be to see both, if that is so.
    public private(set) var need: Double?

    private let all: [Member], home: SIMD2<Double>, dry: SIMD2<Double>?, free: @Sendable (Double, Double, Double) -> Bool, small: Double, family: Bool, hasEgg: Bool, rank: [Int]
    private var rand: Chance, turns: [Turn], clock: [Double?], there: [Bool], laid: [Bool], age = 0.0, left = 0.0, count = 0, yaw: Double?, mid = SIMD2<Double>.zero, beside = SIMD2<Double>.zero

    /// home: about where they meet. dry: where they can lie, if that is somewhere else. free: whether one can stand at x, z with so much room.
    public init(_ all: [Member], home: SIMD2<Double>, dry: SIMD2<Double>? = nil, seed: UInt32, free: @escaping @Sendable (Double, Double, Double) -> Bool) {
        self.all = all; self.home = home; self.dry = dry; self.free = free; rand = Chance(seed); small = all.map(\.size).min()!; hasEgg = all.contains(where: \.egg); family = all.dropFirst().contains { $0.egg || $0.young > 0.25 } || all[0].young > 0.25; rank = all.indices.smallestFirst { all[$0].size }
        turns = all.map { _ in Turn() }; clock = all.map { _ in nil }; there = all.map { _ in false }; laid = there; var l = 0.0, r = 0.0; for (i, m) in all.enumerated() { if i % 2 == 1 { r = max(r, m.f + m.b) } else { l = max(l, m.f + m.b) } }; breadth = (l + r) * 0.86 + small * 0.7
    }

    private mutating func begin(_ m: Mode, for seconds: Double? = nil) {
        mode = m; age = 0; left = seconds ?? rand.next(m.time.0, m.time.1); count += 1; if let dry, m.lying || hasEgg { mid = dry; return }
        for i in 0..<24 { let a = rand.next(0, 6.28), d = i > 0 ? rand.next(0, 1.6) : 0, x = home.x + sin(a) * d, z = home.y + cos(a) * d; if free(x, z, 1.2) { mid = [x, z]; return } }; mid = home
    }

    /// wish: one of the modes, or nil for whatever comes. yaw: from where we see it, and eye is where we are. apart: the first of them isn't well.
    public mutating func step(_ dt: Double, _ here: [Here], wish want: Mode? = nil, yaw from: Double, eye: V3, afraid: Bool = false, apart: Bool = false, _ ground: Ground) -> [Turn] {
        var now = here; let wish = apart ? .apart : want; if !apart && mode == .apart { mode = nil }
        let us = (yaw ?? from) + angle(from - (yaw ?? from)) * (1 - exp(-dt * 0.3)); yaw = us; if mode == nil || (wish != nil && wish != mode) { begin(wish ?? (family ? .family : .look), for: wish != nil ? 1e9 : nil) }; age += dt; left -= dt
        if wish == nil && left < 0 { let l: [Mode] = family ? [.family, .family, .rest, hasEgg ? .rest : .play] : [Mode.look, .play, .play, .rest, .sulk].filter { $0 != mode }; begin(l[Int(rand.next() * Double(l.count))]) }; if wish != nil { left = 9 }
        // With more than two the smaller ones get the front row. A family stays as it is: parent and child side by side.
        let mode = mode!, n = all.count, all = all, rows = mode != .apart && n > 2 && !family, rank = rank; func slot(_ i: Int) -> Int { rows ? rank.firstIndex(of: i)! : i }; func at(_ s: Int) -> Int { rows ? rank[s] : s }
        let right = SIMD2(cos(us), -sin(us)), near = SIMD2(sin(us), cos(us)), rest = mode == .rest, gap = mode.gap * (small * 1.4 + 0.3) + (rest && n == 3 ? all[at(2)].ball * 1.1 : 0), C = rest ? 1 : 0.82 // they stand at a slant, half to each other and half to us
        // To the left whoever is even, to the right whoever is odd; the second row further back.
        func largest(_ by: (Member) -> Double) -> Int { all.indices.reduce(0) { by(all[$1]) > by(all[$0]) ? $1 : $0 } }
        let biggest = largest(\.size), heavy = rest ? largest(\.ball) : biggest, H = all[heavy], broad = all.map(\.w).max()!
        func inner(_ i: Int) -> Double { let m = all[i]; return (mode == .sulk ? m.lb : rest ? m.ball * 0.84 : mode == .family && i == heavy ? (m.leaning < 0.45 ? m.reach * 0.95 : m.f * 1.12) : m.f) * C }
        func outer(_ i: Int) -> Double { let m = all[i]; return (mode == .sulk ? m.lf : rest ? m.ball : m.b) * C }
        let L0 = at(0), R0 = at(1), total = outer(L0) + inner(L0) + gap + inner(R0) + outer(R0), seam = -total / 2 + outer(L0) + inner(L0)
        // Asleep, somebody much smaller lies before the belly of the large one. Of two large ones each keeps its own place, so that one sees two and
        // not a heap: head to head, or back to back if they have horns that would cross.
        let nest = rest && n == 2 && min(all[0].ball, all[1].ball) < 0.56 * max(all[0].ball, all[1].ball), horned = all[0].horn + all[1].horn > 0.9 * (all[0].headR + all[1].headR) * 2
        // How much further off one has to be than for just standing there, and to which side.
        do { let horn = mode == .family ? max(0, H.horn * 0.8 - all[heavy > 0 ? 0 : 1].b) : mode == .apart ? H.horn * 0.9 : 0, head = rest && !nest ? (all[L0].horn + all[R0].horn) * 0.75 : 0; more = clamp((total + horn + head + (mode == .family ? H.size * 0.3 : small * 0.4)) / breadth, 1, 1.6); beside = right * (horn * 0.5 * (heavy % 2 == 1 ? -1 : 1)) }
        // With a child that is tiny beside it, the grown one lies down behind it, facing us, and the children are in front of it, where one sees them.
        let kids = all.indices.filter { $0 != heavy }, close = mode == .family && !H.long && kids.allSatisfy { all[$0].size < 0.6 * H.size }, up = H.leaning < 0.45, big = kids.map { all[$0].w }.max() ?? 0
        let ahead = close ? max(H.f * (up ? 1 : 0.94), H.R * 1.3) + big * 1.15 + (H.coat > 0.5 ? H.S * 0.25 : 0) : 0, gapForFace = H.headR * (kids.count > 1 ? 1.5 : 0), row = kids.reduce(0) { $0 + all[$1].w * 2.5 } + gapForFace; need = nil
        if close { let high = (up ? H.L * 0.6 + H.headR * 1.6 : H.R * 2 + H.headR * 2.2) + H.horn * 0.9; need = max(max(H.R * 3.2, H.tips * 2 + H.R * 0.4, row + H.R) / 0.262, high / 0.4, 2.6) + ahead * 0.45; beside = .zero }
        func place(_ i: Int) -> SIMD2<Double> {
            let m = all[i]
            if close {
                if i == heavy { return near * (-ahead * 0.5) }
                let k = kids.firstIndex(of: i)!; var x = kids[..<k].reduce(k >= (kids.count + 1) / 2 ? gapForFace : 0) { $0 + all[$1].w * 2.5 }; x += m.w * 1.25 - row / 2 + (kids.count == 1 ? (heavy % 2 == 1 ? -1 : 1) * (H.headR * 0.95 + m.w * 0.6) : 0); return right * x + near * (ahead * 0.5)
            }
            if nest { return i == heavy ? .zero : right * (H.f * 0.16) + near * (H.R * 1.25 + m.w * 0.9 + (H.coat > 0.5 ? H.S * 0.4 : 0)) }
            if mode == .family && i > 1 { return right * (seam - m.w * (i == 2 ? 1.5 : -1.5)) + near * (broad * 0.5 + m.w * 1.3 + 0.1) }
            let s = slot(i), left = s % 2 == 0, second = s >> 1 > 0, off = rest && second && n == 3 ? 0 : left ? seam - inner(i) : seam + gap + inner(i); return right * off + near * ((left ? 0.12 : -0.12) * small + (broad - m.w) * mode.deep - (second ? m.w + all[at(s - 2)].w + 0.35 : 0))
        }
        // On an island it is the smallest that lies on dry ground. The others can stand a little water.
        if let dry, hasEgg || mode.lying { mid = dry - place(all.indices.reduce(0) { all[$1].size < all[$0].size ? $1 : $0 }) }; if mode == .apart { mid = SIMD2(now[0].pos.x, now[0].pos.z) - place(0) }
        for i in all.indices {
            turns[i].order = nil; if mode == .apart && i == 0 { turns[0].doing = nil; there[0] = false; continue }
            let m = all[i], other = mode == .apart ? 0 : at(slot(i) > 0 ? 0 : 1), left = slot(i) % 2 == 0; var p = mid + place(i); if m.egg && !laid[i] { laid[i] = true; turns[i].order = .put(x: p.x, z: p.y, heading: now[i].heading); now[i].pos = V3(p.x, 0, p.y); now[i].middle = V3(p.x, ground.y(p.x, p.y) + m.size / 0.75 * 0.5, p.y); now[i].head = now[i].middle }
            let me = now[i], toward = atan2(now[other].middle.x - me.pos.x, now[other].middle.z - me.pos.z); var face: Double? = toward + angle(us - toward) * 0.36, doing: Doing?, see: V3? = now[other].head, nose: V3?, feel = Feelings(), pace = 1.0
            switch mode {
            case .look: let c = (age + Double(i) * 2.6).truncatingRemainder(dividingBy: 7.8) > 5.6; if c { see = eye }; doing = c ? .greet : .watch; feel[.curious] = 0.9
            case .play:
                let T = 2.5, turn = Int((age / T).rounded(.down)), u = age.truncatingRemainder(dividingBy: T)
                if age.truncatingRemainder(dividingBy: 15) > 9.4 { let a = age * 1.25 * (count % 2 == 1 ? 1 : -1) + (Double(i) / Double(n)) * 6.283, r = max(1.1, total * 0.3); p = mid + SIMD2(sin(a), cos(a)) * r; face = nil; pace = 2.1; feel[.delight] = 1; see = nil } else { doing = turn % n == i ? .play : .bow; clock[i] = u; feel[.delight] = turn % n == i ? 1 : 0.7 }
            case .rest: face = nest ? us + (i == heavy ? 1.3 : 0.75) : us + (left == horned ? -1 : 1) * (m.one ? 0.4 : 0.95); doing = .nap; see = nil
            case .sulk: let back = toward + .pi; face = back + angle(us - back) * 0.36; let look = smooth(0, 0.3, sin((age + Double(i) * 4.1) * 0.75) - 0.8); feel[.sulking] = there[i] ? 1 - 0.55 * look * Double(i) : 0; doing = .watch; if look < 0.5 { see = nil }
            case .apart: face = toward + angle(us - toward) * 0.2; doing = .watch; feel[.careful] = 0.7
            case .family where close:
                feel[.delight] = 0.6; if i == heavy { doing = .mind; face = us + (heavy % 2 == 1 ? -1 : 1) * 0.34; see = (age + 1).truncatingRemainder(dividingBy: 9) > 5.4 ? eye : now[kids[Int(age / 9) % kids.count]].head } else {
                    let c = (age + Double(i) * 3.1).truncatingRemainder(dividingBy: 7.5); face = us + (i % 2 == 1 ? 0.5 : -0.5) * (kids.count == 1 && heavy % 2 == 0 ? -1 : 1); doing = c > 5.2 && !m.egg ? .play : .watch; clock[i] = c - 5.2; see = c < 2 ? now[heavy].head : eye; feel[.curious] = 1
                }
            case .family:
                if i == biggest { let kid = all.indices.first { $0 != biggest }; if let kid, (age + 1).truncatingRemainder(dividingBy: 8.5) < 5.2 { let q = now[kid]; nose = V3(q.head.x, q.middle.y + all[kid].size * (all[kid].egg ? 0.62 : 0.72), q.head.z); doing = .nuzzle } else { doing = .greet; see = eye }; feel[.delight] = 0.6 } else {
                    let c = (age + Double(i)).truncatingRemainder(dividingBy: 11); doing = c > 6.5 && !m.egg ? .play : .watch; clock[i] = c - 6.5; see = now[biggest].head; feel[.delight] = 0.5; feel[.curious] = 1
                }
                face = toward + angle(us - toward) * (i == biggest ? 0.34 : 0.3)
            }
            // Go there, if it isn't there yet.
            let far = hypot(p.x - me.pos.x, p.y - me.pos.z), round = face == nil, turned = face.map { abs(angle($0 - me.heading)) } ?? 0
            if !m.egg {
                if round || far > (there[i] ? 0.5 : 0.2) + m.w * 0.3 || (!m.long && turned > (there[i] ? 0.6 : 0.2)) { if round || me.goal.map({ hypot($0.x - p.x, $0.y - p.y) > 0.3 }) ?? true { turns[i].order = .go(x: p.x, z: p.y, speed: pace, near: 0.12, face: m.long ? nil : face) }; there[i] = false } else { if me.goal != nil && far < 0.25 { turns[i].order = .stop }; there[i] = true }
            }
            let d = there[i] || m.egg || far < 0.35 + m.w * 0.4 || round ? doing : nil; if d != turns[i].doing { turns[i].doing = d; turns[i].age = 0 }; turns[i].age += dt; if let c = clock[i], d == .play || d == .bow { turns[i].age = max(0, c) }
            turns[i].see = afraid ? nil : see; turns[i].nose = nose; turns[i].feel = feel
        }
        middle = mid + beside; return turns
    }
}

extension Beast {
    /// Does what company asks of it.
    public mutating func take(_ o: Company.Order?, _ ground: Ground) { switch o { case .go(let x, let z, let speed, let near, let face): go(x, z, speed: speed, near: near, face: face); case .stop: stop(); case .put(let x, let z, let h): put(x, z, heading: h, ground); case nil: break } }
}
extension Egg {
    public mutating func take(_ o: Company.Order?, _ ground: Ground) { if case .put(let x, let z, let h) = o { put(x, z, heading: h, ground) } }
}
