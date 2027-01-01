// How everything it feels shows, on whatever body: maker/feel.js. The names and the gestures are the game's (ontology/samples/looks.jsonld,
// health.jsonld). For each there is one thing that is seen first, within two seconds, and that needs neither eyes nor legs:
//
//   hunger      the belly falls in, ribs show; it begs             listless    lies stretched out and limp, and doesn't get up
//   tiredness   the head sinks, and sinks, and starts up again      shivering   shakes, small and close, tips gone blue, its breath is seen
//   stress      small, low, everything on its head flat             cowering    another shape (Ask.swift), breathes fast, flinches
//   delight     wiggles all over                                    queasy      lies round its belly, which heaves; the face is green
//   nausea      the face goes pale and green, something comes up    sneezing    winds up, and all of it jumps; red nose, flecks
//   longing     tall, and looks far away from you                   limping     one foot (or a stretch of a snake) is red and held off the ground
//   sulking     lies flat with its back to you; peeks               fading      its colors have gone pale; it lies and looks at you
//   injury      a sore foot that trembles
//   and its character:  bold, careful, trusting, reserved
import Foundation

public enum Feeling: String, CaseIterable, Sendable {
    // From the gravest down.
    case cowering, listless, queasy, shivering, limping, sneezing, fading, sulking, nausea, injury, hunger, stress, tiredness, longing, delight, bold, careful, trusting, reserved
    /// Not among the game's states: it has noticed something; and rain that lays everything flat.
    case curious, flattened

    /// How still it keeps somebody, 0 to 1.
    var still: Double {
        switch self {
        case .cowering, .listless, .queasy, .sulking: 1
        case .shivering: 0.85
        case .fading: 0.8
        case .longing: 0.7
        case .nausea: 0.6
        case .limping: 0.56
        case .injury, .stress, .tiredness: 0.4
        case .sneezing: 0.3
        case .hunger: 0.2
        default: 0
        }
    }
    /// A warning sign, which means that somebody has to help.
    public var warns: Bool { switch self { case .cowering, .listless, .queasy, .shivering, .limping, .sneezing, .fading: true; default: false } }
}

/// What somebody feels, each from 0 to 1. Several may come together: the graver one decides how it lies, and the others still show where they can.
public struct Feelings: Sendable, Equatable, ExpressibleByDictionaryLiteral {
    private var l: [Double] = Array(repeating: 0, count: Feeling.allCases.count)
    private static let place = Dictionary(uniqueKeysWithValues: Feeling.allCases.enumerated().map { ($1, $0) })
    public init() {}
    public init(dictionaryLiteral all: (Feeling, Double)...) { for (f, x) in all { self[f] = x } }
    public subscript(_ f: Feeling) -> Double { get { l[Self.place[f]!] } set { l[Self.place[f]!] = newValue.isFinite ? clamp(newValue) : 0 } }
    /// How much all of it keeps somebody where it is, 0 to 1.
    public var stillness: Double { Feeling.allCases.reduce(0) { max($0, $1.still * smooth(0.3, 0.8, self[$1])) } }
}

private func pulse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { smooth(a, b, x) * (1 - smooth(c, d, x)) }

/// Something that comes out of its mouth.
enum Puff: Sendable { case breath, sigh, sneeze }

/// The clocks of its feelings, and what they make of a pose.
struct Senses: Sendable {
    /// Whom it is about.
    struct Who { var long: Bool, legless: Bool, one: Bool, ring: Bool, fierce: Bool, young: Double, aged: Double, moving: Bool, poked: Double, busy: Bool, S: Double, many: Bool }

    var r: Chance, side: Double, puffs: [Puff] = []
    private let h: Double
    private var t = 0.0, sneeze = -1.0, next = 1.1, again = false, flinch = 9.0, start = 1.4

    init(_ rand: Chance, heavy: Double) { r = rand; h = heavy; side = r.next() < 0.5 ? -1 : 1 }

    /// Changes the pose so far, and what else it does.
    mutating func apply(_ dt: Double, _ f: Feelings, _ p: inout Pose, _ o: inout Signs, _ who: Who) {
        t += dt; func w(_ n: Feeling, _ a: Double = 0.15, _ b: Double = 0.8) -> Double { smooth(a, b, f[n]) }
        let lie = who.one ? 0.0 : 1, moving = who.moving
        func slow(_ k: Double) { o.slow = min(o.slow, 1 - k) }

        // Its character, in how it holds itself.
        p[.headUp] += 0.45 * f[.bold]; p[.raise] += 0.25 * f[.bold]; p[.spread] -= 0.55 * f[.careful]; p.atLeast(.crouch, 0.16 * f[.careful])
        let wet = f[.flattened]; if wet > 0 { p.atLeast(.flatten, 0.75 * wet); p[.raise] *= 1 - wet; o.shut = max(o.shut, 0.3 * wet) }
        p.atLeast(.crouch, 0.34 * f[.reserved]); p[.headUp] -= 0.12 * f[.reserved]

        // Age. The new ones are mostly head, and it is heavy: they wobble, sit down all at once, and yawn. The old are bent and take their time.
        if who.young > 0 {
            let y = who.young, n = smooth(0.72, 1, y), c = t.truncatingRemainder(dividingBy: 7.5) / 7.5, yawn = pulse(c, 0.66, 0.71, 0.8, 0.86) * (moving ? 0 : 1), sit = moving ? 0 : max(0.72 * n, pulse(c, 0.1, 0.13, 0.5, 0.6) * 0.8 * y)
            p[.roll] += y * (moving ? 0.17 : 0.035) * sin(t * 4.1); p.atLeast(.crouch, sit); p.atLeast(.tuck, 0.5 * sit); p[.tilt] += 0.24 * y * sin(t * 0.9) * (moving ? 0.3 : 1); p[.headUp] += 0.3 * y * (moving ? 0 : 1) + 0.25 * yawn * y; p[.nod] -= 0.3 * yawn * y
            o.open = max(o.open, 1.25 * yawn * y); o.shut = max(o.shut, smooth(0.05, 0.3, yawn) * min(1, y * 1.6)); slow(0.4 * y)
        }
        if who.aged > 0 {
            let a = who.aged; p[.headUp] -= 0.42 * a; p[.arch] += 0.34 * a; p.atLeast(.crouch, 0.13 * a); p.atLeast(.droop, 0.42 * a); p[.raise] *= 1 - 0.6 * a; o.shut = max(o.shut, 0.24 * a); o.pale = max(o.pale, 0.34 * a); slow(0.5 * a)
        }

        // Delight is off the ground. What is heavy gets up on its hind legs, what has none throws its head up and swings.
        do {
            let k = smooth(0.5, 0.9, w(.delight)); if k > 0 && !who.busy && !moving {
                let T = mix(0.95, 1.7, h), u = t.truncatingRemainder(dividingBy: T) / T, air = u < 0.74 ? pow(max(0, sin((.pi * u) / 0.74)), 0.6) : 0, land = u < 0.74 ? 0 : sin((.pi * (u - 0.74)) / 0.26)
                p.atLeast(.sway, 0.8 * k); p[.wag] = 1; p[.raise] = mix(p[.raise], 1, k); p.atLeast(.spread, k * air); p.atLeast(.crouch, 0.5 * land * k); p[.headUp] += 0.7 * k; p[.droop] = 0
                if who.long { p.atLeast(.tall, 1.1 * k * (0.55 + 0.45 * air)); p[.bend] = 0.7 * sin(t * 5.2) * k } else if h > 0.55 { p[.pitch] = -0.75 * air * k }
                o.up = max(o.up, air * k * who.S * (who.legless ? 0.12 : mix(1.4, 0.25, h))); o.open = max(o.open, 0.85 * k); o.smile = max(o.smile, k); o.glad = k
            }
        }
        // Longing: as tall as it gets, looking to where somebody went, never at you. Then it lets go, and begins again.
        do {
            let k = w(.longing); if k > 0 {
                let up = pulse(t.truncatingRemainder(dividingBy: 6) / 6, 0, 0.12, 0.84, 0.95)
                p.blend(k, [.tall: mix(0.25, 1.5, up), .headUp: mix(-0.2, 1.25, up), .pitch: -0.8 * up * lie, .raise: 0.9 * up, .crouch: 0, .curl: 0, .droop: 0.35 * (1 - up), .wag: 0, .sway: 0, .nod: -0.12 * up, .tilt: 0, .away: 0])
                o.smile = mix(o.smile, -0.25, k); o.shut *= 1 - k; if k > 0.3 { o.far = true }
            }
        }
        // Hunger: a waist, ribs, and a mouth that asks.
        do {
            let k = w(.hunger, 0.1, 0.7); o.waist = k; o.ribs = k; if k > 0 {
                let c = t.truncatingRemainder(dividingBy: 2.6), ask = max(pulse(c, 0.1, 0.25, 0.45, 0.6), pulse(c, 0.7, 0.85, 1.05, 1.2)) * k
                p[.headUp] = mix(p[.headUp], -0.35, k) + 1.1 * ask; p[.nod] = mix(p[.nod], 0.12, k) - 0.35 * ask; p.atLeast(.crouch, 0.1 * k); p.atLeast(.droop, 0.5 * k); p[.raise] *= 1 - 0.7 * k; p[.wag] *= 1 - k
                o.open = max(o.open, 1.5 * ask); o.smile = mix(o.smile, -0.6, k); o.beg = k
            }
        }
        // Tiredness: the head goes down by itself, and is caught again.
        do {
            let k = w(.tiredness, 0.35, 0.9); if k > 0 {
                let T = mix(3.1, 4.4, h), c = t.truncatingRemainder(dividingBy: T) / T, sink = smooth(0, 0.8, c) * (1 - smooth(0.84, 0.92, c))
                p[.headUp] = mix(p[.headUp], -0.15 - 1.25 * sink, k); p[.nod] = mix(p[.nod], 0.1 + 0.55 * sink, k); p.atLeast(.droop, 0.85 * k); p.atLeast(.crouch, 0.16 * k); p[.raise] *= 1 - k; p[.look] *= 1 - 0.7 * k * sink; o.shut = max(o.shut, k * (0.38 + 0.6 * sink)); slow(0.55 * k)
            }
        }
        // Nausea: the face, and something that wants to come up.
        do {
            let k = w(.nausea, 0.1, 0.6); o.green = max(o.green, k); if k > 0 {
                let c = t.truncatingRemainder(dividingBy: 3), gulp = pulse(c, 1.7, 1.9, 2.2, 2.5); p[.tilt] = mix(p[.tilt], 0.2 * sin(t * 1.5), k); p[.bend] = mix(p[.bend], 0.16 * sin(t * 1.5 + 1), k); p[.headUp] = mix(p[.headUp], -0.45 + 0.7 * gulp, k); p[.nod] = mix(p[.nod], 0.3 - 0.35 * gulp, k)
                p.atLeast(.droop, 0.55 * k); p[.raise] *= 1 - k; p[.wag] *= 1 - k; if c > 1.1 && c < 2.4 { o.bulge = [(c - 1.1) / 1.3, k] }; o.shut = max(o.shut, 0.42 * k); o.smile = mix(o.smile, -1, k); o.open = max(o.open * (1 - k), 0.28 * gulp * k); slow(0.4 * k)
            }
        }
        // A wound: a foot that trembles. If it is worse it isn't stood on.
        // It is crooked: leans off the sore foot, which it puts out stiffly, hangs its head to that side, and one eye is shut tight.
        do {
            let k = w(.injury, 0.1, 0.6), l = max(w(.limping), 0.62 * k); o.sore = max(k, l); o.feet = 0.6 * k * (1 - l * 0.6); o.hurt = l; if l > 0 {
                let still = moving ? 0.35 : 1
                p.blend(l, [.crouch: max(p[.crouch], (who.legless ? 0.9 : who.long ? 0.1 : who.many ? 1 : 0.42) * still), .pitch: who.long ? 0 : 0.34 * still, .headUp: -0.95, .tilt: 0.42, .nod: 0.22, .tall: 0, .curl: 0, .wrap: 0, .flatten: 0, .arch: 0.25, .look: 0.55, .sway: 0])
                p[.raise] *= 1 - l; p.atLeast(.droop, 0.9 * l); o.shut = max(o.shut, 0.3 * l); o.worry = max(o.worry, l); p[.wag] *= 1 - l; o.smile = mix(o.smile, -0.7, l); slow(0.45 * l)
            }
        }
        // Stress: small, with everything on its head lying flat; teeth, if there are any.
        do {
            let k = w(.stress) * (1 - w(.cowering)); if k > 0 {
                p.blend(k, [.crouch: max(p[.crouch], 0.42), .curl: who.long ? 0 : 0.16, .flatten: 1, .headUp: -0.55, .raise: 0, .droop: 0, .wag: 0, .sway: 0, .tall: 0, .spread: -0.35, .wrap: 0.45])
                o.tremble = max(o.tremble, 0.35 * k); o.quick = max(o.quick, 0.5 * k); o.shut *= 1 - k; o.smile = mix(o.smile, -0.9, k); o.worry = k; if who.fierce { o.open = max(o.open, 0.5 * k) }
            }
        }
        // Fading: nothing is wrong. Pale, lying down, and glad that you are there.
        do {
            let k = w(.fading); o.pale = max(o.pale, k); if k > 0 {
                p.blend(k, [.crouch: 1, .tuck: 0.9, .curl: 0, .headUp: -0.12, .raise: 0.05, .droop: 0.5, .wag: 0.12, .flatten: 0.15, .tall: 0, .sway: 0, .pitch: 0, .splay: 0, .fly: 0])
                o.shut = max(o.shut, 0.4 * k); o.smile = mix(o.smile, 0.6, k); o.calm = max(o.calm, 0.5 * k); slow(0.6 * k)
            }
        }
        // Sulking: flat, and the other way. Now and then it looks whether you are still there.
        do {
            let k = w(.sulking); if k > 0 {
                let c = t.truncatingRemainder(dividingBy: 6.5), peek = pulse(c, 3.6, 3.9, 4.6, 4.9)
                p.blend(k, [.crouch: 1, .lie: lie, .splay: 0.75, .tuck: 0, .curl: 0, .flatten: 0.9, .droop: 0.9, .raise: 0, .wag: 0, .sway: 0, .headUp: -0.95 + 0.22 * peek, .nod: 0.1, .look: 0, .tall: 0, .pitch: 0, .wrap: 0, .fly: 0, .tilt: 0, .spread: 0, .away: side * mix(1, 0.3, peek)])
                o.smile = mix(o.smile, -1, k); o.shut = max(o.shut, k * mix(0.45, 0.05, peek)); o.sigh = pulse(c, 0.4, 1, 1.15, 1.7) * k; if c < dt * 1.5 + 1.2 && c >= 1.2 && k > 0.5 { puffs.append(.sigh) }; slow(k)
            }
        }
        // Shivering: in bursts, close together, its breath to be seen, all that sticks out gone blue.
        do {
            let k = w(.shivering); o.cold = max(o.cold, k); if k > 0 {
                let b = 0.45 + 0.55 * smooth(-0.3, 0.5, sin(t * 2.3))
                p.blend(k, [.crouch: who.long ? 0.6 : 0.5, .curl: who.long ? 0.97 : 0.24, .spread: -0.8, .wrap: 0.85, .flatten: 0.55, .headUp: -0.75, .raise: 0, .droop: 0, .wag: 0, .sway: 0, .tall: 0, .pitch: 0, .arch: 0.3, .fly: 0, .splay: 0])
                o.tremble = max(o.tremble, 3 * b * k); o.shut = max(o.shut, 0.3 * k); o.smile = mix(o.smile, -0.8, k); o.puffed = k; o.quick = max(o.quick, 0.3 * k); o.haze = k; slow(0.5 * k)
            }
        }
        // Queasy: round its belly, which heaves.
        do {
            let k = w(.queasy); o.green = max(o.green, k); if k > 0 {
                let c = t.truncatingRemainder(dividingBy: 2.7), heave = pulse(c, 1.5, 1.7, 1.95, 2.35)
                p.blend(k, [.crouch: 1, .curl: (who.one || who.ring ? 0.12 : 0.74) + 0.2 * heave, .tuck: 0.75, .roll: who.long ? 0 : 0.42, .lie: 0, .splay: 0, .flatten: 0.6, .droop: 0.5, .raise: 0, .wag: 0, .sway: 0, .headUp: -0.5 - 0.35 * heave, .nod: 0.3 + 0.3 * heave, .look: 0.25, .tall: 0, .pitch: 0, .wrap: 0.25, .fly: 0, .spread: 0])
                if c > 1.1 && c < 2.3 { o.bulge = [(c - 1.1) / 1.2, k] }; o.shut = max(o.shut, k * mix(0.5, 0.95, heave)); o.smile = mix(o.smile, -1, k); o.open = max(o.open * (1 - k), 0.5 * heave * k); o.side = true; slow(k)
            }
        }
        // Listless: fallen over on its side, legs out, ribs up, its color going. It sees you, and that is all.
        do {
            let k = w(.listless); if k > 0 {
                let seen = pulse(who.poked, 0.2, 0.6, 1.4, 2.4)
                p.blend(k, [.crouch: 1, .lie: lie, .fell: 1, .splay: 0, .tuck: 0, .curl: 0, .flatten: 0.2, .droop: 1.3, .raise: 0, .wag: 0, .sway: 0, .headUp: -1.1 + 0.35 * seen, .nod: 0.05, .tilt: 0, .look: 0.12, .tall: 0, .pitch: 0, .arch: 0, .wrap: 0, .fly: 0, .spread: 0, .roll: 0, .bend: 0.25 * side])
                o.waist = max(o.waist, 1.1 * k); o.ribs = max(o.ribs, 1.25 * k); o.pale = max(o.pale, 0.42 * k); o.shut = max(o.shut * (1 - k), k * mix(0.66, 0.35, seen)); o.smile = mix(o.smile, -0.35, k); o.open = mix(o.open, 0.12, k); o.calm = max(o.calm, 0.75 * k); o.up *= 1 - k; slow(k)
            }
        }
        // Sneezing: wind up, then all of it jumps. Often twice.
        do {
            let k = w(.sneezing); o.nose = max(o.nose, k); if k > 0 {
                next -= dt; if next <= 0 { sneeze = 0; again = !again && r.next() < 0.45; next = again ? 1.15 : r.next(1.9, 3) }
                if sneeze >= 0 {
                    let was = sneeze; sneeze += dt; let c = sneeze, wind = pulse(c, 0, 0.5, 0.56, 0.62), out = pulse(c, 0.56, 0.63, 0.8, 1.15)
                    p[.headUp] += (1.15 * wind - 1.5 * out) * k; p[.pitch] += (-0.35 * wind + 0.5 * out) * k; p[.nod] += (-0.55 * wind + 0.75 * out) * k; p.atLeast(.raise, out * k); p[.look] *= 1 - max(wind, out) * k
                    o.open = max(o.open, (0.45 * wind + 0.9 * out) * k); o.shut = max(o.shut, max(0.7 * wind, out) * k); if was < 0.58 && c >= 0.58 { puffs.append(.sneeze); o.kick = k }; if c > 1.3 { sneeze = -1 }
                } else { o.shut = max(o.shut, 0.25 * k); p[.headUp] -= 0.2 * k }
                o.smile = mix(o.smile, -0.4, k)
            }
        }
        // Cowering: its shape is made in Ask.swift. Here it flinches.
        do {
            let k = smooth(0.6, 0.95, f[.cowering]); flinch += dt; if k > 0 { start -= dt; if start <= 0 { start = r.next(1.5, 3); flinch = 0 }; o.flinch = pulse(flinch, 0, 0.05, 0.1, 0.45) * k; if flinch < dt { o.kick = max(o.kick, 0.45 * k) } }
        }
    }
}
