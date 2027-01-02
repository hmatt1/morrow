// simulation/stepper.py: takes a world from boundary to boundary and lets each system have its turn (section 6).

public final class Stepper {
    let world: World
    public let rules: Rules
    private let systems: [(system: System, look: Look)]
    private let kept: Kept
    /// Room for the pushes on one of them at a time.
    let pushes: Pushes
    let notes = Notes()
    /// The creatures the system that runs right now is handed: nobody who is set aside, and nobody in another phase.
    private(set) var handed: [Creature] = []
    /// How many boundaries there were since it was made.
    public private(set) var steps = 0
    /// Called after each boundary. They only look, and nothing depends on them.
    var watchers: [(Stepper) -> Void] = []
    /// How long each system took, while somebody measures.
    public var spent: [String: Duration]?

    init(_ world: World) {
        self.world = world; rules = world.rules
        systems = world.rules.systems.map { ($0, Look(world, $0.atStart)) }
        kept = world.rules.systems.reduce([]) { $0.union($1.atStart) }
        pushes = Pushes(world.rules)
    }

    // ---- Going on ----

    /// Whoever lives there, eggs too.
    public var pets: [Int] { world.living.map(\.id) }
    /// The last boundary whose first half is finished.
    public var now: Int? { world.now }

    /// What the app does with anything that is asked of a world: it puts it among the pending inputs. The same id twice does nothing.
    public func ask(_ asked: JSON, at second: Int, sequence: Int = 0, id: String) throws {
        // It is held as a save has it from the moment it is asked for.
        let asked = asked.held(rules.book), payload = try Payload(reading: asked, by: rules)
        switch payload { case .approvalArrives(let told): try Payload.isReadable(told, world); case .meet(let p), .thingBrought(let p), .visitEvent(let p), .bondTold(let p): try Payload.isWhole(p, rules.book); default: break }
        if world.inputs.contains(where: { $0.id == id }) || second < world.refusesBefore ?? .min { return }
        world.inputs.append(Input(id: id, second: second, sequence: sequence, asked: asked, payload: payload))
        world.waiting = nil
    }

    /// What the app does as it starts, before anything else: it is another run of it, and whatever visit was under way is over.
    func beginRun(_ run: String, at second: Int) {
        world.run = run
        for visit in world.visits where visit.ended == nil { try? ask(.record(["endsVisit": .text(visit.key)]), at: second, sequence: 0, id: "\(run)-ends-\(visit.key)") }
    }

    /// Lives up to a second and stops before it, because more could still be asked in that one. False when it waits for somebody to say that they
    /// really were away for so long.
    @discardableResult public func advance(to until: Int) -> Bool {
        if !mayCross(until) { return false }
        while true {
            let at = nextBoundary()
            if at >= until { return true }
            step(to: at)
        }
    }

    public func mayCross(_ until: Int) -> Bool {
        guard let now, Double(until - now) > rules.world.absence * Double(hour) else { return true }
        return world.inputs.contains { if case .confirmAbsence(let away) = $0.payload { away >= until - 1 } else { false } }
    }

    /// One step to a boundary, and that boundary.
    func step(to at: Int) {
        if let now {
            keepHowItWas()
            for (system, look) in systems where !system.atOnce { timed(system, look, now, at) }
        }
        for (system, look) in systems where system.atOnce { timed(system, look, at, at) }
        world.now = at
        steps += 1
        for watcher in watchers { watcher(self) }
    }

    /// What some system reads as it was when the step began.
    private func keepHowItWas() {
        let states = rules.states.count, traits = rules.traits.count
        for c in world.living {
            let row = c.row
            if kept.contains(.states) { row.pointee.statesBefore.update(from: row.pointee.states, count: states) }
            if kept.contains(.traits) { row.pointee.traitsBefore.update(from: row.pointee.traits, count: traits) }
            if kept.contains(.body) { c.body?.keep() }
            if kept.contains(.committed) { c.committedBefore = c.committed }
            if kept.contains(.hatching) { c.hatchedBefore = c.hatched }
        }
        for t in world.there { t.row.pointee.statesBefore.update(from: t.states, count: states) }
        for p in world.places { p.row.pointee.statesBefore.update(from: p.states, count: states) }
    }

    private func timed(_ system: System, _ look: Look, _ start: Int, _ end: Int) {
        if spent == nil { run(system, look, start, end); return }
        let began = ContinuousClock.now
        run(system, look, start, end)
        spent![system.does.rawValue, default: .zero] += ContinuousClock.now - began
    }

    private func run(_ system: System, _ look: Look, _ start: Int, _ end: Int) {
        handed = system.during == .both || !world.living.contains { !system.during.holds($0.phase) } ? world.living : world.living.filter { system.during.holds($0.phase) }
        look.second = start
        switch system.does {
        case .receiving: Receiving(world: world, rules: rules, look: look, second: start).run()
        case .starting: starting(start)
        case .resolving: Resolving(world: world, rules: rules, look: look, second: start).run()
        case .dying: dying(look, start)
        case .portraying: break  // not built in Python either
        case .surrounding: Surrounding(world: world, rules: rules, look: look, second: start).run()
        case .deciding: deciding(look, start)
        case .physiology: physiology(look, end - start)
        case .wearing: wearing(look, end, end - start)
        case .development: development(look, end - start)
        case .committing: committing(start, end)
        case .hatching: look.second = end; hatching(look, end)
        case .aging: look.second = end; aging(look, end)
        case .sickening: look.second = end; sickening(look, end)
        case .learning: learning(look, start, end)
        }
    }

    // ---- What is due ----

    /// The next second at which something is due (section 6).
    func nextBoundary() -> Int {
        guard let now = world.now else { return 0 }  // the first inputs are those of second 0
        let every = rules.world.stepSeconds, chance = rules.world.chanceEvery
        var soonest = min((now / every + 1) * every, (now / chance + 1) * chance)
        func due(_ second: Int) { if second > now && second < soonest { soonest = second } }
        for one in world.waitingInputs().seconds { due(max(one, now + 1)) }
        for one in world.underWay { due(one.end) }
        for one in world.afterEffects { due(one.end) }
        if let playing = world.playing { due(playing.activity.end) }
        for c in world.caretakers {
            if let doing = c.doing { due(doing.end) }
            if let wants = c.intent { due(wants.settles) }
            for one in c.emergencies { due(one.end) }
        }
        for c in world.living {
            if let doing = c.doing { due(doing.end) }
            if let wants = c.intent { due(wants.settles) }
            if let began = c.began, let next = next(rules.agesFromBeginning, after: now - began) { due(began + next) }
            if let hatched = c.hatched, let next = next(rules.agesFromHatching, after: now - hatched) { due(hatched + next) }
            for one in c.ailments { if let by = rules.deadline(one, isPet: c.isPet != false) { due(by) } }
            if c.traces.isEmpty { continue }
            let look = Look(world, [], now)
            /// Its own pace, which is the same for all of a dimension.
            var pace: (dimension: Int, share: Double?) = (none, nil)
            for one in c.traces {
                if pace.dimension != one.dimension {
                    let scaled = rules.dimensions[one.dimension].delay!.scaled
                    pace = (one.dimension, scaled.isEmpty ? nil : look.product(scaled, c.id))
                }
                let seconds = rules.paysOff(one)
                due(one.last + ceiling(pace.share.map { seconds * $0 } ?? seconds))
            }
        }
        return soonest
    }
    private func next(_ ages: [Int], after age: Int) -> Int? { ages.first { $0 > age } }
}

/// What a new world begins with. All of it is drawn by the app from true chance, except when a life is to be lived again.
public struct Beginning: Sendable {
    public var seed: Int, createdAt: Int, offset: Int, worldKey: String, secret: String, branch: String, run: String
    public init(seed: Int, createdAt: Int, offset: Int = 0, worldKey: String, secret: String, branch: String = "1", run: String = "1") {
        self.seed = seed; self.createdAt = createdAt; self.offset = offset; self.worldKey = worldKey; self.secret = secret; self.branch = branch; self.run = run
    }
}

extension Stepper {
    /// An empty world, as an app creates one.
    public convenience init(_ rules: Rules, _ b: Beginning) {
        let world = World(rules)
        world.seed = b.seed; world.createdAt = b.createdAt; world.offset = b.offset; world.worldKey = b.worldKey; world.secret = b.secret; world.branch = b.branch; world.run = b.run
        self.init(world)
    }
}
