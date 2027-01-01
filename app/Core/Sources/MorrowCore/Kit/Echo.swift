// Somebody of the same shape who isn't alive: it does what has just been done, as late as an echo is, and mirrored, as if it looked over to us. Only fear it
// doesn't repeat. Then it stands, looks over, and calls. wild/countries/canyon/echo.js of the web version.
//
// It is a second `Figure`, made by whoever makes the first one. So it has the right shape whatever that is, and nobody has to know how it is drawn: whoever
// draws the first draws this one with the other frame (`Setting.Drawn.other`), in which it stands elsewhere and is of stone (`statue` in Look.h).
import Foundation

public struct Echo: Sendable {
    /// Where it stands, as its country says. at: the middle of the flat top. home: the place that lies over there as `at` does here. calls: how often it has
    /// called by itself. lit, dim: its two tones, by their names among the country's colors.
    public struct Stand: Sendable { var at: V3, reach: Double, home: Spot, late = 2.4, calls = 0, lit = "echo", dim = "echo2" }
    private struct Was: Sendable { let t: Double, s: Showing, x, z, heading: Double }

    public private(set) var figure: any Figure
    /// A world of its own: nothing but the top of its tower.
    private let world: World
    private var was: [Was] = [], calls: Int, calling = 0.0

    init(_ f: any Figure, _ s: Stand, _ c: Country, heading: Double) {
        figure = f; calls = s.calls; world = World(Place(c, Land(size: 400, cells: 2) { _, _ in s.at.y })); figure.put(s.at.x, s.at.z, heading: heading, world.place.land)
    }
    /// How it is drawn by the country's own renderer.
    var body: Cast.Body? { var c = Cast(); figure.show(&c); return c.body }

    /// s, f: what whoever lives here shows now, and how they stand.
    mutating func step(_ dt: Double, _ t: Double, _ d: Stand, _ s: Showing, _ f: any Figure, afraid: Double) {
        if was.last.map({ t - $0.t >= 0.1 }) ?? true { was.append(Was(t: t, s: s, x: f.at.x, z: f.at.z, heading: f.heading)) }
        while was.count > 1, was[1].t <= t - d.late { was.removeFirst() }
        if calls != d.calls { calls = d.calls; calling = 2.6 }; calling = max(0, calling - dt)
        let w = was[0], alone = afraid > 0.3 || w.s.being.signs.contains("WarningSign_Cowering"); var n = w.s; n.now = s.now; n.being.signs = []; n.see = f.at + V3(0, f.tall * 0.8, 0); n.touched = false; n.listening = calling > 0 || w.s.listening
        // It has nothing to drink there, and no ball.
        if alone || calling > 0 || ["Action_Paddle", "Action_Eat", "Action_Feed", "Action_PlayCatch", "Action_Push"].contains(n.action ?? "") { n.being.activity = nil }
        let dx = (w.x - d.home.x) * 0.22, dz = (d.home.z - w.z) * 0.22, k = max(1, (dx * dx + dz * dz).squareRoot() / d.reach), x = d.at.x + dx / k, z = d.at.z + dz / k, to = alone ? atan2(f.at.x - figure.at.x, f.at.z - figure.at.z) : .pi - w.heading
        if !alone, calling == 0, !figure.going, length(V3(x - figure.at.x, 0, z - figure.at.z)) > d.reach * 0.45 { figure.go(x, z, quick: false, near: d.reach * 0.1, face: to) } else if !figure.going { figure.turn(to) }
        figure.step(dt, n, in: world)
    }
}
