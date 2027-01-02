// The hand that shows how. An egg has no name, no button and nothing written about it. If nobody has touched it for a while, a paper hand comes up from the lower
// edge, does once what one can do with it, and goes. It only shows that: nothing of it reaches life, and the egg takes no notice. Morrow/MorrowApp.swift draws it.

/// When the hand comes, and what it does then. It never comes while a finger is down.
struct Hint: Sendable {
    /// hold: it lies on the egg for two seconds. knock: it knocks twice.
    enum Way: Sendable { case hold, knock
        var long: Double { self == .hold ? 3.6 : 3 }
    }
    /// For how long nobody has touched anything, when it comes next, and for how long it has been there.
    private var still = 0.0, next: Double?, way: Way?
    private(set) var age: Double?
    /// Until it comes again, if nobody has done it meanwhile.
    static let again = 20.0

    /// after: how long it waits the first time. Nil: there is nothing to show. busy: somebody is touching something.
    mutating func step(_ dt: Double, _ w: Way?, after: Double, busy: Bool) {
        guard let w, !busy else { self = Hint(); return }; if w != way { self = Hint(); way = w }
        if let a = age { age = a + dt; if a + dt >= w.long { age = nil; still = 0; next = Self.again } } else { still += dt; if still >= next ?? after { age = 0 } }
    }
    /// 0 below the lower edge, 1 on the egg.
    var come: Double { guard let a = age, let w = way else { return 0 }; return smooth(0, 0.8, a) * (1 - smooth(w.long - 0.8, w.long, a)) }
    /// The light round it, as round a hand that really holds the egg.
    var light: Double { guard let a = age, way == .hold else { return 0 }; return smooth(0.7, 1.1, a) * (1 - smooth(2.5, 2.9, a)) }
    /// How far it has come down for a knock.
    var knock: Double { guard let a = age, way == .knock else { return 0 }; return [1.05, 1.5].map { max(0, 1 - abs(a - $0) / 0.16) }.max()! }
}

extension Encounter {
    /// The hand that shows how, and where the egg is: 0 to 1 from the left and the top of the picture.
    public struct Shown: Sendable, Equatable { public let x, y, come, light, knock: Double }
    /// For a moment with an egg: what the hand would show, and after how many seconds.
    static func shows(_ c: Chapter) -> (way: Hint.Way?, after: Double) {
        switch c { case .egg(.found): (.hold, 15); case .egg(.later): (.hold, 10); case .ripe(let k) where k < 2: (.knock, 15); default: (nil, 0) }
    }
}
