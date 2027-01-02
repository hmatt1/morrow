// What one hears of a country when nobody does anything: a crab, a rib that cools, an owl. One at a time, seldom, and only what is there: nothing flies or crawls for a sound that one can't see, and no bird
// sings in the rain. Six for each: near, in the middle and far, by day and by night. tools/sounds/FOR-THE-APP.md, "The ten countries".
import Foundation
import MorrowBeasts

struct Detail: Sendable {
    let country: String, file: String
    /// 0 to 2 by day, 3 to 5 by night: near, in the middle, far.
    let place: Int
    static let all: [Detail] = [
        ("wind", "field", "seed-fall butterfly meadow-call berry-drop cricket hedge-reply"), ("tide", "tide", "crab mussel gull rock-pool shell-drain breaker"), ("marsh", "marsh", "reed-dew stilt-bird bog-call lantern marsh-frog rushes"),
        ("canyon", "canyon", "lizard ledge ridge-call thorn dry-crack red-reply"), ("snow", "snow", "fir-shed snow-bird river-ice frost lake-bend sky-lights"), ("wood", "wood", "fern woodpecker canopy tree-drop old-trunk owl"),
        ("heath", "heath", "cinder vent lava-bowl lava-pop cooling-rock deep-heave"), ("rain", "rain", "leaf-tip terrace rain-bird leaf-cup pond spill"), ("high", "high", "bee pollen lark bent-stem hill-cricket below-cloud"),
        ("bones", "bones", "sand-slide desert-lizard rib-answer dry-pod rib-cools dry-thunder"),
    ].flatMap { c in c.2.split(separator: " ").enumerated().map { Detail(country: c.0, file: c.1 + "-" + $1, place: $0) } }
    static func index(_ file: String) -> Int { all.firstIndex { $0.file == file }! }
    /// What is tuned stays so; and the farther off, the darker, and the farther to a side.
    var fast: ClosedRange<Double> { ["marsh-lantern", "bones-rib-answer", "snow-sky-lights"].contains(file) ? 0.995...1.005 : 0.96...1.04 }
    var dull: ClosedRange<Double> { [5...7, 3...5, 2...3][place % 3] }
    var side: Double { [0.35, 0.5, 0.65][place % 3] }
}

extension World {
    /// Whether that is there now, and where, if one could say so. wet, hot: how long ago it last rained, and was hot.
    func has(_ d: Detail, wet: Double, hot: Double) -> (there: Bool, at: V3?) {
        let w = there.weather, s = theScenery, rain = (s as? Rain)?.raining ?? (s as? Bones).map { $0.fall > 0.1 } ?? (w.rain > 0.05), white = w.white > 0.2 || w.snow > 0.05, falls = rain || w.snow > 0.05 || ((s as? Snow)?.falls ?? 0) > 0.3
        func guest(_ k: String) -> (Bool, V3?) { let one = there.here("ThingKind_" + k); return (one != nil, one) }; func sings(_ x: (Bool, V3?) = (true, nil)) -> (Bool, V3?) { (x.0 && !falls, x.1) }
        switch d.file {
        case "field-seed-fall": let h = there.heads.all.first(where: \.full); return (h != nil && !white, h?.top)
        case "field-butterfly": let g = guest("Butterfly"); return (g.0 && !white && !falls, g.1)
        case "field-berry-drop": let g = guest("Berries"); return (g.0 && !white, g.1)
        case "field-cricket", "high-bee", "high-pollen", "high-hill-cricket": return (!falls && !white, nil)
        case "field-meadow-call", "field-hedge-reply", "tide-gull", "canyon-ridge-call", "wood-woodpecker", "wood-owl", "high-lark", "marsh-bog-call", "marsh-marsh-frog": return (!falls && !white, nil)
        case "tide-crab": let t = s as? Tide, c = t?.crabs.first { place.land.y($0.x, $0.z) > t!.level + 0.015 }; return (c != nil, c.map { V3($0.x, 0, $0.z) })
        case "tide-mussel": let g = guest("Mussels"); return ((s as? Tide).map { $0.level < -0.1 } ?? false, g.1)
        case "tide-rock-pool": return (true, nil)
        case "tide-shell-drain": return ((s as? Tide).map { $0.level > $0.low + 1e-3 } ?? false, nil)
        case "tide-breaker": return ((s as? Tide)?.comes ?? false, nil)
        case "marsh-reed-dew", "canyon-ledge", "canyon-dry-crack", "wood-old-trunk": return (!rain, nil)
        case "marsh-stilt-bird", "snow-snow-bird": return sings(guest("Bird"))
        case "marsh-lantern": return ((s as? Marsh)?.gathers ?? false, nil)
        case "canyon-lizard", "bones-desert-lizard": return guest("Lizard")
        case "canyon-thorn", "bones-dry-pod": return guest("ThornFruit")
        case "canyon-red-reply": return ((s as? Canyon)?.echoes ?? false, nil)
        case "snow-sky-lights": return ((s as? Snow)?.lit ?? false, nil)
        case "wood-canopy": return ((s as? Wood)?.sunlit ?? false && !falls, nil)
        case "wood-tree-drop": return (rain || wet < 600, nil)
        case "heath-vent": return (rain, nil)
        case "heath-lava-bowl", "heath-lava-pop", "heath-deep-heave": return (hot < 1, nil)
        case "heath-cooling-rock": return (hot >= 1, nil) // the ground is always warm there, and cools by night
        case "rain-terrace", "rain-spill": return (rain, nil)
        case "rain-leaf-tip", "rain-leaf-cup": return (rain || wet < 180, nil)
        case "rain-rain-bird": return (!rain, nil)
        case "high-below-cloud": return ((s as? High).map { $0.mist > 0.2 } ?? false, nil)
        case "bones-dry-thunder": return (rain, nil)
        default: return (true, nil)
        }
    }
    /// What a foot comes down on there.
    func sole(_ p: V3) -> Tone {
        let y = place.land.y(p.x, p.z), id = place.country.id, s = theScenery; if let w = water(p.x, p.z) ?? there.dwelling.water(p.x, p.z), w > y + 0.02 { return .stepWater }
        func near(_ a: V3, _ b: V3) -> Double { let d = V3(b.x - a.x, 0, b.z - a.z), q = V3(p.x - a.x, 0, p.z - a.z), l = dot(d, d); return length(q - d * (l > 1e-9 ? clamp(dot(q, d) / l) : 0)) }
        if id == "snow" { return Place.river(p.x, p.z) < 0 ? .stepIce : .stepSnow }; if there.weather.white > 0.35 { return .stepSnow }
        switch id {
        case "marsh": return .stepMoss
        case "wood": if Place.roots.contains(where: { r in zip(r.at, r.at.dropFirst()).contains { near($0, $1) < mix(r.from, r.to, 0.5) * 0.9 } }) { return .stepWood }; if let b = (s as? Wood)?.shafts.first, hypot(p.x - b.x, p.z - b.z) < b.r + 0.6 { return .stepMoss }; return .stepLeaf
        case "tide": return hypot(p.x - Tide.dry.x, p.z - Tide.dry.z) < Tide.dry.r * 0.9 ? .stepStone : .stepSand
        case "canyon": return .stepStone
        case "heath": return Heath.stones.contains { hypot(p.x - $0.x, p.z - $0.y) < $0.z } ? .stepStone : .stepEmber
        case "bones": return Rib.all.contains { hypot(p.x - $0.point(0).at.x, p.z - $0.point(0).at.z) < 0.25 } ? .stepBone : .stepSand
        default: return .stepGrass
        }
    }
}
