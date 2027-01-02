// Who speaks with which voice. Seven throats were recorded, each with nine things to say, and anybody else gets the one that is nearest to their own, higher or lower by how large and how old they are. How
// that is reckoned is in tools/sounds/FOR-THE-APP.md, "Any body from the files". What that says of the throat itself beside its pitch isn't done yet.
import Foundation
import MorrowBeasts

struct Throats: Sendable {
    /// Which of them, and how much faster it is played.
    let which: Int, fast: Double

    /// As our own bodies of that name are, measured by `Grown.throat`; a test says so if they change.
    static let all: [(stem: String, of: Throat)] = [
        ("pip", Throat(size: 0.3, neck: 0.3, mouth: 0.12, age: 0.52)), ("umber", Throat(size: 1.3, neck: 0.2, mouth: 0.7, age: 0.52)), ("winkle", Throat(size: 0.29, neck: 0.14, mouth: 0.2, age: 0.52)), ("eddy", Throat(size: 0.47, neck: 0.14, mouth: 0.3, age: 0.52)),
        ("trestle", Throat(size: 0.69, neck: 0.21, mouth: 0.1, age: 0.52)), ("casement", Throat(size: 0.62, neck: 0.29, mouth: 0.14, age: 0.52)), ("newborn", Throat(size: 0.19, neck: 0.14, mouth: 0.3, age: 0.04)),
    ]
    private static func pitch(_ o: Throat) -> Double { clamp(578 * pow(o.size / 0.3, -0.72) * (1 + 0.18 * (0.53 - o.age)), 128, 894) }
    private static func hollow(_ o: Throat) -> Double { clamp(1.48 / (0.88 + 0.74 * o.neck + 0.31 * o.mouth + 0.18 * o.size), 0.59, 1.51) }
    init(_ o: Throat) {
        let p = Self.pitch(o), c = Self.hollow(o); func far(_ r: Throat) -> Double { let a = log2(p / Self.pitch(r)), b = log2(c / Self.hollow(r)), n = o.neck - r.neck, m = o.mouth - r.mouth, y = o.age - r.age; return 3 * a * a + 2 * b * b + n * n + m * m + y * y }
        which = Self.all.indices.min { far(Self.all[$0].of) < far(Self.all[$1].of) }!; fast = clamp(p / Self.pitch(Self.all[which].of), 0.72, 1.4)
    }
}
